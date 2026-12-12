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
	"time"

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

// captureGroupCheckpoint is a group session's checkpoint: each member's worktree snapshot
// pinned in its own repository, the files changed listed together under their members'
// mounts (docs/project-groups.md §4.5). fresh: the worktrees were just made, so their trees
// are their commits'. Nil when no member could be read.
func (e *Engine) captureGroupCheckpoint(ctx context.Context, sess *sessionv1.Session, checkpointID, runID string, ordinal uint32, fresh bool) *sessionv1.Checkpoint {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return nil
	}
	var prev *sessionv1.Checkpoint
	if ckpts, _ := e.st.Checkpoints(sess.SessionId); len(ckpts) > 0 {
		prev = ckpts[len(ckpts)-1]
	}
	cp := &sessionv1.Checkpoint{CheckpointId: checkpointID, SessionId: sess.SessionId, RunId: runID, RunOrdinal: ordinal}
	for _, m := range members {
		var mc *sessionv1.Checkpoint
		if fresh {
			mc, err = e.vcs.CaptureNewWorktreeCheckpoint(ctx, m.Dir, checkpointID, sess.SessionId)
		} else {
			pm := MemberCheckpointOf(prev, m.ProjectID)
			mc, err = e.vcs.CaptureCheckpointFromPrev(ctx, m.Dir, checkpointID, sess.SessionId, runID, ordinal, pm.GetGitTreeOid(), pm.GetHeadOid())
		}
		if err != nil || mc == nil {
			e.log.Warn("member checkpoint failed", "session", sess.SessionId, "member", m.ProjectID, "err", err)
			continue
		}
		cp.Members = append(cp.Members, &sessionv1.MemberCheckpoint{ProjectId: m.ProjectID, GitTreeOid: mc.GitTreeOid, HeadOid: mc.HeadOid})
		cp.Files = append(cp.Files, inMount(mc.Files, m)...)
	}
	if len(cp.Members) == 0 {
		return nil
	}
	return cp
}

// inMount has a member's files say which member they are in, their paths under its mount.
func inMount(files []*sessionv1.CheckpointFile, m GroupMember) []*sessionv1.CheckpointFile {
	for _, f := range files {
		f.Path = m.Mount + "/" + f.Path
		f.ProjectId = m.ProjectID
	}
	return files
}

// groupChangedSince is what changed in each member from the session's first checkpoint to cp.
func (e *Engine) groupChangedSince(ctx context.Context, sess *sessionv1.Session, first, cp *sessionv1.Checkpoint) *sessionv1.DiffStat {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return nil
	}
	var files []*sessionv1.CheckpointFile
	for _, m := range members {
		base, cur := MemberCheckpointOf(first, m.ProjectID).GetGitTreeOid(), MemberCheckpointOf(cp, m.ProjectID).GetGitTreeOid()
		if base == "" || cur == "" || base == cur {
			continue
		}
		if _, fs, err := e.vcs.DiffTreesAt(ctx, m.Dir, base, cur, "", true); err == nil {
			files = append(files, fs...)
		}
	}
	return summarizeDiffFiles(files)
}

// groupDiff is GetDiff of a group session: each member's patch with its paths under its
// mount, one after another; projectID, or a path under a member's mount, takes one member's.
func (e *Engine) groupDiff(ctx context.Context, sess *sessionv1.Session, req *sessionv1.GetDiffRequest, ckpts []*sessionv1.Checkpoint) (string, []*sessionv1.CheckpointFile, error) {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return "", nil, connect.NewError(connect.CodeFailedPrecondition, err)
	}
	var prevCp, turnCp, baseCp *sessionv1.Checkpoint
	if req.Turn > 0 {
		for _, c := range ckpts {
			if c.RunOrdinal < req.Turn {
				prevCp = c
			}
			if c.RunOrdinal == req.Turn {
				turnCp = c
				break
			}
		}
		if turnCp == nil {
			return "", nil, nil
		}
	} else if req.CheckpointId != "" {
		for _, c := range ckpts {
			if c.CheckpointId == req.CheckpointId {
				baseCp = c
			}
		}
	} else if len(ckpts) > 0 && ckpts[0].RunOrdinal == 0 {
		baseCp = ckpts[0]
	}
	var full strings.Builder
	var files []*sessionv1.CheckpointFile
	found := req.ProjectId == ""
	for _, m := range members {
		if req.ProjectId != "" && req.ProjectId != m.ProjectID {
			continue
		}
		found = true
		filter := req.Path
		if filter != "" {
			rest, ok := strings.CutPrefix(filter, m.Mount+"/")
			if !ok && filter != m.Mount {
				continue
			}
			filter = rest
		}
		var patch string
		var fs []*sessionv1.CheckpointFile
		var dErr error
		if turnCp != nil {
			tm := MemberCheckpointOf(turnCp, m.ProjectID)
			if tm == nil {
				continue
			}
			pm := MemberCheckpointOf(prevCp, m.ProjectID)
			base := e.vcs.TurnCompareBaseTree(ctx, m.Dir, pm.GetGitTreeOid(), pm.GetHeadOid(), tm.HeadOid)
			if base == "" {
				continue
			}
			patch, fs, dErr = e.vcs.DiffTreesAt(ctx, m.Dir, base, tm.GitTreeOid, filter, req.StatOnly)
		} else {
			if !vcs.IsGitRepo(ctx, m.Dir) {
				continue
			}
			patch, fs, dErr = e.vcs.DiffWorkingTreeAt(ctx, m.Dir, MemberCheckpointOf(baseCp, m.ProjectID).GetGitTreeOid(), filter, req.StatOnly)
		}
		if dErr != nil {
			return "", nil, connect.NewError(connect.CodeInvalidArgument, fmt.Errorf("%s: %w", m.ProjectID, dErr))
		}
		files = append(files, inMount(fs, m)...)
		full.WriteString(underMount(patch, m.Mount))
	}
	if !found {
		return "", nil, connect.NewError(connect.CodeInvalidArgument, fmt.Errorf("project %q is not in this session's project group", req.ProjectId))
	}
	return full.String(), files, nil
}

// underMount puts a patch's paths under mount: a/x and b/x become a/<mount>/x, b/<mount>/x.
func underMount(patch, mount string) string {
	if patch == "" {
		return ""
	}
	lines := strings.SplitAfter(patch, "\n")
	for i, l := range lines {
		if rest, ok := strings.CutPrefix(l, "diff --git a/"); ok {
			lines[i] = "diff --git a/" + mount + "/" + strings.Replace(rest, " b/", " b/"+mount+"/", 1)
			continue
		}
		for _, pre := range []string{"--- a/", "+++ b/", "rename from ", "rename to ", "copy from ", "copy to "} {
			if rest, ok := strings.CutPrefix(l, pre); ok {
				lines[i] = pre + mount + "/" + rest
				break
			}
		}
	}
	return strings.Join(lines, "")
}

// restoreGroupCheckpoint puts each member back to its tree in target. Members it has no tree
// of stay as they are; one that fails is named in the error, the others are restored still.
func (e *Engine) restoreGroupCheckpoint(ctx context.Context, sess *sessionv1.Session, target *sessionv1.Checkpoint) error {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return err
	}
	branch := sess.GetWorkspaceStrategy().GetBranch()
	var errs []error
	for _, m := range members {
		mc := MemberCheckpointOf(target, m.ProjectID)
		if mc.GetGitTreeOid() == "" {
			continue
		}
		if mc.HeadOid != "" {
			_ = e.vcs.ResetWorktreeHeadIfUnpushed(ctx, m.Dir, branch, mc.HeadOid)
		}
		if err := e.vcs.RestoreTree(ctx, m.Dir, mc.GitTreeOid); err != nil {
			errs = append(errs, fmt.Errorf("%s: %w", m.ProjectID, err))
		}
	}
	return errors.Join(errs...)
}

// gitStateRank orders states by how much they want looking at: the rolled-up state of a group
// session's is its members' highest.
var gitStateRank = map[sessionv1.GitState]int{
	sessionv1.GitState_GIT_STATE_DIRTY:    5,
	sessionv1.GitState_GIT_STATE_UNPUSHED: 4,
	sessionv1.GitState_GIT_STATE_PUSHED:   3,
	sessionv1.GitState_GIT_STATE_MERGED:   2,
	sessionv1.GitState_GIT_STATE_CLEAN:    1,
}

// groupGitStatus is a group session's Git status: each member's, as a session's in its own
// worktree, and their roll-up (docs/project-groups.md §4.6).
func (e *Engine) groupGitStatus(ctx context.Context, sess *sessionv1.Session, batch *vcs.BatchCache, hosts map[string]bool) *sessionv1.GitStatus {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return nil
	}
	var first *sessionv1.Checkpoint
	if ckpts, _ := e.st.Checkpoints(sess.SessionId); len(ckpts) > 0 && ckpts[0].RunOrdinal == 0 {
		first = ckpts[0]
	}
	branch := cmp.Or(sess.GetWorkspaceStrategy().GetBranch(), sess.Branch)
	out := &sessionv1.GitStatus{State: sessionv1.GitState_GIT_STATE_CLEAN, Branch: branch}
	for _, m := range members {
		bc := MemberCheckpointOf(first, m.ProjectID)
		dirty := map[string]bool{}
		for _, f := range first.GetFiles() {
			if f.ProjectId == m.ProjectID {
				dirty[strings.TrimPrefix(f.Path, m.Mount+"/")] = true
			}
		}
		base := m.BaseRef
		if base == "" {
			if ws, err := e.st.Workspace(m.ProjectID); err == nil {
				base = ws.DefaultBaseRef
			}
		}
		gCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
		gs := e.vcs.InspectGitStatus(gCtx, vcs.GitStatusInput{
			Workdir: m.Dir, RepoPath: m.Repo, SessionBranch: branch, BaseRef: base,
			InitialHeadOID: bc.GetHeadOid(), InitialTreeOID: bc.GetGitTreeOid(), PreExistingDirty: dirty,
			HasChangesHint: true, KnownGitHubHosts: hosts, Batch: batch,
		})
		cancel()
		if gs == nil {
			gs = &sessionv1.GitStatus{State: sessionv1.GitState_GIT_STATE_CLEAN}
		}
		out.Members = append(out.Members, &sessionv1.MemberGitStatus{ProjectId: m.ProjectID, Status: gs})
		out.DirtyFiles += gs.DirtyFiles
		out.CommitsAhead += gs.CommitsAhead
	}
	return out
}

// carryMemberPRs keeps each member's pull request from its previous status, as a session's
// is kept from one refresh to the next.
func carryMemberPRs(gs, prev *sessionv1.GitStatus) {
	for _, m := range gs.Members {
		for _, p := range prev.GetMembers() {
			if ps := p.GetStatus(); p.ProjectId == m.ProjectId && ps.GetPrUrl() != "" {
				m.Status = mergePRIntoGitStatus(m.Status, ps.PrUrl, ps.PrNumber, ps.PrState, ps.TargetRef, ps.Branch)
				m.Status.PrTitle = ps.PrTitle
			}
		}
	}
}

// attachMemberPR gives a pull request the agent opened to the member whose remote it is in.
func attachMemberPR(gs *sessionv1.GitStatus, prURL string, prNum uint32) {
	ref, ok := vcs.ParseGitHubPRURL(prURL)
	if !ok {
		return
	}
	for _, m := range gs.Members {
		if strings.EqualFold(m.Status.GetRepoUrl(), ref.Repo.WebURL()) && m.Status.GetPrUrl() != prURL {
			m.Status = mergePRIntoGitStatus(m.Status, prURL, prNum, sessionv1.PullRequestState_PULL_REQUEST_STATE_OPEN, "", "")
			m.Status.PrTitle = ""
		}
	}
}

// memberPRKeySep joins a group session's id and a member's in a pull request lookup's key.
const memberPRKeySep = "\x00"

// memberPRLookups are a group session's pull request lookups: each member's to follow, in its
// own remote, by number or by the session's branch (§4.6).
func (e *Engine) memberPRLookups(ctx context.Context, sess *sessionv1.Session, hosts map[string]bool) []vcs.PRLookup {
	members, err := e.GroupMembers(sess)
	if err != nil {
		return nil
	}
	var out []vcs.PRLookup
	for _, ms := range sess.GetGitStatus().GetMembers() {
		gs := ms.GetStatus()
		if !prSyncWanted(gs) {
			continue
		}
		key := sess.SessionId + memberPRKeySep + ms.ProjectId
		if ref, ok := vcs.ParseGitHubPRURL(gs.GetPrUrl()); ok {
			if isAllowedPRHost(ref.Repo.Host, hosts) {
				out = append(out, vcs.PRLookup{Key: key, Repo: ref.Repo, Number: ref.Number})
			}
			continue
		}
		if gs.GetBranch() == gs.GetTargetRef() {
			continue
		}
		for _, m := range members {
			if m.ProjectID != ms.ProjectId {
				continue
			}
			if repo, ok := vcs.OriginGitHubRepo(ctx, m.Repo, hosts); ok {
				out = append(out, vcs.PRLookup{Key: key, Repo: repo, Branch: gs.GetBranch()})
			}
		}
	}
	return out
}

// applyMemberPRs puts pull requests found for a group session's members on their statuses and
// rolls them up again.
func applyMemberPRs(gs *sessionv1.GitStatus, infos map[string]vcs.PRInfo) *sessionv1.GitStatus {
	next := proto.Clone(gs).(*sessionv1.GitStatus)
	for _, m := range next.Members {
		info, ok := infos[m.ProjectId]
		if !ok {
			continue
		}
		title := m.Status.GetPrTitle()
		if m.Status.GetPrUrl() != info.URL {
			title = ""
		}
		m.Status = mergePRIntoGitStatus(m.Status, info.URL, info.Number, info.State, info.BaseRefName, info.HeadRefName)
		m.Status.PrTitle = cmp.Or(info.Title, title)
	}
	rollUpGroup(next)
	return next
}

// rollUpGroup sets a group session's state from its members' and, when exactly one member has
// a pull request, that one on the roll-up; with more, the members show them (§4.6).
func rollUpGroup(gs *sessionv1.GitStatus) {
	gs.State = sessionv1.GitState_GIT_STATE_CLEAN
	var withPR []*sessionv1.GitStatus
	for _, m := range gs.Members {
		if gitStateRank[m.Status.GetState()] > gitStateRank[gs.State] {
			gs.State = m.Status.GetState()
		}
		if m.Status.GetPrUrl() != "" {
			withPR = append(withPR, m.Status)
		}
	}
	gs.PrUrl, gs.PrNumber, gs.PrState, gs.PrTitle, gs.RepoUrl = "", 0, sessionv1.PullRequestState_PULL_REQUEST_STATE_UNSPECIFIED, "", ""
	if len(withPR) == 1 {
		p := withPR[0]
		gs.PrUrl, gs.PrNumber, gs.PrState, gs.PrTitle, gs.RepoUrl = p.PrUrl, p.PrNumber, p.PrState, p.PrTitle, p.RepoUrl
	}
}
