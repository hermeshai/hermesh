package kernel

// A project group's sessions (docs/project-groups.md §4.3): one folder, the session's
// workspace, holding a worktree of each member side by side, all on the session's branch.
// The agent works in the folder; checkpoints, changes and Git status are each member's.

import (
	"cmp"
	"context"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"connectrpc.com/connect"
	"google.golang.org/protobuf/proto"

	identityv1 "github.com/hermeshai/hermesh/gen/go/hermesh/identity/v1"
	sessionv1 "github.com/hermeshai/hermesh/gen/go/hermesh/session/v1"
	"github.com/hermeshai/hermesh/internal/kernel/store"
	"github.com/hermeshai/hermesh/internal/kernel/vcs"
	"github.com/hermeshai/hermesh/internal/runtime"
)

// GroupMember is one member of a project group's session.
type GroupMember struct {
	ProjectID string
	// The member project's folder: its repository's main checkout.
	Repo string
	// Its worktree in the session's workspace, and that folder relative to the workspace.
	Dir, Mount string
	// What its worktree started from, and whether that is its own default because the
	// session's base ref is not in it.
	BaseRef      string
	BaseFellBack bool
}

// IsGroupSession: the session is a project group's.
func IsGroupSession(sess *sessionv1.Session) bool {
	return len(sess.GetWorkspaceStrategy().GetMembers()) > 0
}

// planGroup names a new session's members in a project group and where each goes in its
// workspace: its folder's name, or its project's when two folders share one.
func (e *Engine) planGroup(ctx context.Context, groupID string, members []string) ([]*sessionv1.MemberWorktree, string, error) {
	var out []*sessionv1.MemberWorktree
	first := ""
	taken := map[string]bool{}
	for _, id := range members {
		ws, err := e.st.Workspace(id)
		if err != nil || !vcs.IsGitRepo(ctx, ws.Path) {
			return nil, "", connect.NewError(connect.CodeFailedPrecondition, fmt.Errorf("project %q of the project group %q is not a Git repository on this machine now", id, groupID))
		}
		if first == "" {
			first = ws.Path
		}
		mount := filepath.Base(ws.Path)
		if taken[mount] {
			mount = id
		}
		taken[mount] = true
		out = append(out, &sessionv1.MemberWorktree{ProjectId: id, Mount: mount})
	}
	return out, first, nil
}

// groupWorkspaceDir is where a group session's workspace is: as recorded, else where it is
// made, on the disk of its first member (vcs.WorktreePathForRepo).
func (e *Engine) groupWorkspaceDir(sess *sessionv1.Session) string {
	if wt := sess.GetWorkspaceStrategy().GetWorktreePath(); wt != "" {
		return wt
	}
	first := ""
	if ms := sess.GetWorkspaceStrategy().GetMembers(); len(ms) > 0 {
		if ws, err := e.st.Workspace(ms[0].ProjectId); err == nil {
			first = ws.Path
		}
	}
	return e.vcs.WorktreePathForRepo(first, sess.SessionId)
}

// GroupMembers is a group session's members, each with its repository and its worktree.
func (e *Engine) GroupMembers(sess *sessionv1.Session) ([]GroupMember, error) {
	root := e.groupWorkspaceDir(sess)
	var out []GroupMember
	for _, m := range sess.GetWorkspaceStrategy().GetMembers() {
		ws, err := e.st.Workspace(m.ProjectId)
		if err != nil {
			return nil, fmt.Errorf("project %q of this session's project group is no longer on this machine", m.ProjectId)
		}
		out = append(out, GroupMember{
			ProjectID: m.ProjectId, Repo: ws.Path, Mount: m.Mount,
			Dir:     filepath.Join(root, filepath.FromSlash(m.Mount)),
			BaseRef: m.BaseRef, BaseFellBack: m.BaseFellBack,
		})
	}
	return out, nil
}

// groupStrategy sets a new group session's strategy: worktrees, all its members (P1), its
// branch named; the base ref is what was asked, each member's own default when empty.
func (e *Engine) groupStrategy(ctx context.Context, projectID string, ws store.WorkspaceRow, req *sessionv1.WorkspaceStrategy) (*sessionv1.WorkspaceStrategy, string, error) {
	if req.GetMode() == identityv1.Workspace_WORKSPACE_IN_PLACE {
		return nil, "", connect.NewError(connect.CodeInvalidArgument, fmt.Errorf("project %q is a project group: its sessions work in worktrees of its projects; start it with workspace worktree, or in one of its projects in place", projectID))
	}
	members, first, err := e.planGroup(ctx, projectID, ws.Members)
	if err != nil {
		return nil, "", err
	}
	s := &sessionv1.WorkspaceStrategy{
		Mode:       identityv1.Workspace_WORKSPACE_WORKTREE,
		BaseRef:    req.GetBaseRef(),
		Branch:     req.GetBranch(),
		FromRemote: req.GetFromRemote(),
		Members:    members,
	}
	return s, first, nil
}

// groupBase is where a member's worktree starts: the session's base ref when the member has
// it (fetched first when asked, or when it is only on a remote), else the member's own.
func (e *Engine) groupBase(ctx context.Context, strat *sessionv1.WorkspaceStrategy, m GroupMember, memberDefault string) (string, bool, error) {
	resolve := func(ref string) (string, bool) {
		if strat.GetFromRemote() && ref != "HEAD" && !strings.HasPrefix(ref, "origin/") {
			if fetched, err := e.vcs.FetchBase(ctx, m.Repo, ref); err == nil {
				return fetched, true
			}
			return "", false
		}
		if vcs.IsCommit(ctx, m.Repo, ref) {
			return ref, true
		}
		if local, _, err := e.vcs.FetchRef(ctx, m.Repo, ref); err == nil {
			return local, true
		}
		return "", false
	}
	if want := strat.GetBaseRef(); want != "" {
		if base, ok := resolve(want); ok {
			return base, false, nil
		}
	}
	def := cmp.Or(memberDefault, "HEAD")
	if base, ok := resolve(def); ok {
		return base, strat.GetBaseRef() != "", nil
	}
	return "", false, runtime.Fail(sessionv1.FailureKind_FAILURE_KIND_BASE_REF_UNAVAILABLE,
		fmt.Sprintf("Cannot create the worktree of %q: neither %q nor its own base ref %q resolves to a commit in %q.", m.ProjectID, strat.GetBaseRef(), def, m.Repo))
}

// prepareGroup makes a group session's workspace at its first turn: each member's start
// worked out and written down first, then its worktrees made one by one. If one fails, the
// ones made here and the branches made here are removed, and the failure names the member.
func (e *Engine) prepareGroup(ctx context.Context, sess *sessionv1.Session, step *sessionv1.WorkspaceStep, put func(string), fail func(error) (string, bool, error)) (string, bool, error) {
	strat := sess.GetWorkspaceStrategy()
	members, err := e.GroupMembers(sess)
	if err != nil {
		return fail(err)
	}
	root := e.groupWorkspaceDir(sess)
	branch := cmp.Or(strat.GetBranch(), "hermesh/"+sess.SessionId)
	step.Action, step.Branch, step.Path = sessionv1.WorkspaceAction_WORKSPACE_ACTION_CREATE, branch, root
	put("running")

	plan := make([]*sessionv1.MemberWorktree, len(members))
	for i := range members {
		def := ""
		if ws, err := e.st.Workspace(members[i].ProjectID); err == nil {
			def = ws.DefaultBaseRef
		}
		base, fell, err := e.groupBase(ctx, strat, members[i], def)
		if err != nil {
			return fail(err)
		}
		members[i].BaseRef, members[i].BaseFellBack = base, fell
		plan[i] = &sessionv1.MemberWorktree{ProjectId: members[i].ProjectID, Mount: members[i].Mount, BaseRef: base, BaseFellBack: fell}
	}
	step.Members = plan
	if err := e.recordGroupWorkspace(sess.SessionId, root, branch, plan); err != nil {
		return fail(err)
	}
	if err := os.MkdirAll(root, 0o755); err != nil {
		return fail(err)
	}
	type made struct {
		m         GroupMember
		newBranch bool
	}
	var done []made
	for _, m := range members {
		hadBranch := vcs.HasLocalBranch(ctx, m.Repo, branch)
		if _, _, _, err := e.vcs.PrepareWorktreeAt(ctx, m.Repo, m.Dir, sess.SessionId, m.BaseRef, branch); err != nil {
			bg := context.WithoutCancel(ctx)
			for _, d := range done {
				_ = e.vcs.RemoveWorktree(bg, d.m.Repo, d.m.Dir)
				if d.newBranch {
					_ = e.vcs.DeleteBranch(bg, d.m.Repo, branch)
				}
			}
			_ = os.Remove(root) // only when nothing else is in it
			return fail(fmt.Errorf("%s: %w", m.ProjectID, err))
		}
		done = append(done, made{m, !hadBranch})
	}
	put("completed")
	return root, true, nil
}

// recordGroupWorkspace writes down a group session's workspace, branch and members.
func (e *Engine) recordGroupWorkspace(sessionID, root, branch string, members []*sessionv1.MemberWorktree) error {
	_, err := e.st.Mutate(func(tx *store.Tx) error {
		sNow, err := tx.GetSession(sessionID)
		if err != nil {
			return err
		}
		if sNow.WorkspaceStrategy == nil {
			sNow.WorkspaceStrategy = &sessionv1.WorkspaceStrategy{Mode: identityv1.Workspace_WORKSPACE_WORKTREE}
		}
		sNow.WorkspaceStrategy.WorktreePath = root
		sNow.WorkspaceStrategy.Branch = branch
		sNow.WorkspaceStrategy.Members = cloneMembers(members)
		return putSessionSynced(tx, sNow)
	})
	return err
}

func cloneMembers(ms []*sessionv1.MemberWorktree) []*sessionv1.MemberWorktree {
	out := make([]*sessionv1.MemberWorktree, len(ms))
	for i, m := range ms {
		out[i] = proto.Clone(m).(*sessionv1.MemberWorktree)
	}
	return out
}

// restoreGroup finds a group session's workspace at a later turn: each member's worktree
// checked out again on the session's branch where it was released, with the files of its
// latest checkpoint. A member whose project is gone fails the turn.
func (e *Engine) restoreGroup(ctx context.Context, sess *sessionv1.Session) (string, error) {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return "", runtime.Fail(sessionv1.FailureKind_FAILURE_KIND_WORKSPACE, err.Error())
	}
	root := e.groupWorkspaceDir(sess)
	branch := cmp.Or(sess.GetWorkspaceStrategy().GetBranch(), "hermesh/"+sess.SessionId)
	var latest *sessionv1.Checkpoint
	if ckpts, cErr := e.st.Checkpoints(sess.SessionId); cErr == nil && len(ckpts) > 0 {
		latest = ckpts[len(ckpts)-1]
	}
	for _, m := range members {
		if st, err := os.Stat(m.Dir); err == nil && st.IsDir() && vcs.IsGitRepo(ctx, m.Dir) {
			continue
		}
		if _, _, _, err := e.vcs.PrepareWorktreeAt(ctx, m.Repo, m.Dir, sess.SessionId, m.BaseRef, branch); err != nil {
			return "", fmt.Errorf("%s: %w", m.ProjectID, err)
		}
		if tree := MemberCheckpointOf(latest, m.ProjectID).GetGitTreeOid(); tree != "" {
			if rErr := e.vcs.RestoreTree(ctx, m.Dir, tree); rErr != nil {
				e.log.Warn("restore member checkpoint failed", "session", sess.SessionId, "member", m.ProjectID, "err", rErr)
			}
		}
	}
	if sess.GetWorkspaceStrategy().GetWorktreePath() == "" {
		_ = e.recordGroupWorkspace(sess.SessionId, root, branch, sess.GetWorkspaceStrategy().GetMembers())
	}
	return root, nil
}

// MemberCheckpointOf is a member's part of a group session's checkpoint, nil when it has none.
func MemberCheckpointOf(cp *sessionv1.Checkpoint, projectID string) *sessionv1.MemberCheckpoint {
	for _, m := range cp.GetMembers() {
		if m.ProjectId == projectID {
			return m
		}
	}
	return nil
}

// RemoveGroupWorkspace removes a group session's worktrees, then its folder when nothing else
// is left in it; the branches stay.
func (e *Engine) RemoveGroupWorkspace(ctx context.Context, sess *sessionv1.Session) error {
	members, err := e.GroupMembers(sess)
	var errs []error
	if err != nil {
		errs = append(errs, err)
	}
	for _, m := range members {
		if err := e.vcs.RemoveWorktree(ctx, m.Repo, m.Dir); err != nil {
			errs = append(errs, fmt.Errorf("%s: %w", m.ProjectID, err))
		}
	}
	root := e.groupWorkspaceDir(sess)
	if err := os.Remove(root); err != nil && !os.IsNotExist(err) {
		errs = append(errs, err)
	}
	return errors.Join(errs...)
}

// instructionFiles are the files at a repository's top level that tell agents how to work
// in it; an agent started above the repositories does not read them by itself.
var instructionFiles = []string{"AGENTS.md", "CLAUDE.md", "GEMINI.md"}

// groupLayoutNote tells the agent of a group session how its folder is laid out: without it,
// a third of the runs in the experiments ignored the members' own instructions
// (docs/project-groups.md §4.4, §6.1). Empty for any other session.
func (e *Engine) groupLayoutNote(sessionID string) string {
	sess, err := e.st.Session(sessionID)
	if err != nil || !IsGroupSession(sess) {
		return ""
	}
	members, err := e.GroupMembers(sess)
	if err != nil {
		return ""
	}
	branch := cmp.Or(sess.GetWorkspaceStrategy().GetBranch(), "hermesh/"+sessionID)
	var b strings.Builder
	fmt.Fprintf(&b, "This session works in the project group %q: the working folder holds a Git worktree of each of its repositories, side by side, all on the branch %s.\n", sess.ProjectId, branch)
	for _, m := range members {
		fmt.Fprintf(&b, "- %s/ is the project %s", m.Mount, m.ProjectID)
		if m.BaseRef != "" {
			fmt.Fprintf(&b, ", started from %s", m.BaseRef)
		}
		var files []string
		for _, f := range instructionFiles {
			if _, err := os.Stat(filepath.Join(m.Repo, f)); err == nil {
				files = append(files, m.Mount+"/"+f)
			}
		}
		if len(files) > 0 {
			fmt.Fprintf(&b, ". Before changing anything in it, read %s and follow it", strings.Join(files, " and "))
		}
		b.WriteString(".\n")
	}
	b.WriteString("Each of these folders is its own Git repository: commit, push and open pull requests in each one separately, from inside it. " +
		"The working folder itself is not a repository: do not run git init there. Files at its top level belong to no repository and are not kept; put what you deliver in one of the repositories.")
	return b.String()
}
