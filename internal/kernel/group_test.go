package kernel

import (
	"context"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	identityv1 "github.com/hermeshai/hermesh/gen/go/hermesh/identity/v1"
	sessionv1 "github.com/hermeshai/hermesh/gen/go/hermesh/session/v1"
)

// groupRepo makes a Git repository at dir/name with one commit; extra branches given.
func groupRepo(t *testing.T, dir, name string, branches ...string) string {
	t.Helper()
	repo := filepath.Join(dir, name)
	if err := os.MkdirAll(repo, 0o755); err != nil {
		t.Fatal(err)
	}
	git := func(args ...string) {
		t.Helper()
		cmd := exec.Command("git", args...)
		cmd.Dir = repo
		if out, err := cmd.CombinedOutput(); err != nil {
			t.Fatalf("git %v: %v\n%s", args, err, out)
		}
	}
	git("init", "-q", "-b", "main")
	git("config", "user.name", "Test")
	git("config", "user.email", "test@hermesh.local")
	_ = os.WriteFile(filepath.Join(repo, "README.md"), []byte(name+"\n"), 0o644)
	_ = os.WriteFile(filepath.Join(repo, "AGENTS.md"), []byte("rules of "+name+"\n"), 0o644)
	git("add", ".")
	git("commit", "-q", "-m", "init")
	for _, b := range branches {
		git("branch", b)
	}
	return repo
}

func gitOut(t *testing.T, dir string, args ...string) string {
	t.Helper()
	out, err := exec.Command("git", append([]string{"-C", dir}, args...)...).CombinedOutput()
	if err != nil {
		t.Fatalf("git %v in %s: %v\n%s", args, dir, err, out)
	}
	return strings.TrimSpace(string(out))
}

func TestGroupSessionWorkspace(t *testing.T) {
	ctx := context.Background()
	eng, _, _ := openTestEngine(t, t.TempDir(), time.Minute)
	defer eng.Close()
	code := t.TempDir()
	// Two folders named api: the second goes in under its project's name.
	api := groupRepo(t, filepath.Join(code, "a"), "api", "feature")
	api2 := groupRepo(t, filepath.Join(code, "b"), "api")
	web := groupRepo(t, code, "web")
	for id, path := range map[string]string{"api": api, "api-v2": api2, "web": web} {
		if err := eng.SyncWorkspace(id, path, "main", identityv1.Workspace_WORKSPACE_WORKTREE, "", nil); err != nil {
			t.Fatal(err)
		}
	}
	if err := eng.SyncGroup("shop", "", []string{"api", "api-v2", "web"}); err != nil {
		t.Fatal(err)
	}
	owner := OwnerPrincipal("dev_owner", "Owner")

	if _, err := eng.StartSession(ctx, owner, &sessionv1.StartSessionRequest{
		ProjectId: "shop",
		Workspace: &sessionv1.WorkspaceStrategy{Mode: identityv1.Workspace_WORKSPACE_IN_PLACE},
	}); err == nil || !strings.Contains(err.Error(), "project group") {
		t.Fatalf("in place on a group: %v", err)
	}

	res, err := eng.StartSession(ctx, owner, &sessionv1.StartSessionRequest{
		ProjectId:     "shop",
		RuntimeMode:   identityv1.RuntimeMode_RUNTIME_MODE_FULL_ACCESS,
		Workspace:     &sessionv1.WorkspaceStrategy{BaseRef: "feature"},
		InitialPrompt: "write web/page.txt|hello\ninspect system",
	})
	if err != nil {
		t.Fatal(err)
	}
	sid := res.Session.SessionId
	p := waitForSessionStatus(t, eng, owner, sid, sessionv1.SessionStatus_SESSION_STATUS_IDLE)
	strat := p.Session.GetWorkspaceStrategy()
	root := strat.GetWorktreePath()
	if root == "" || strat.GetBranch() != "hermesh/"+sid {
		t.Fatalf("strategy: %v", strat)
	}
	want := map[string]struct {
		mount, base string
		fell        bool
	}{
		"api":    {"api", "feature", false},
		"api-v2": {"api-v2", "main", true},
		"web":    {"web", "main", true},
	}
	if len(strat.GetMembers()) != 3 {
		t.Fatalf("members: %v", strat.GetMembers())
	}
	for _, m := range strat.GetMembers() {
		w := want[m.ProjectId]
		if m.Mount != w.mount || m.BaseRef != w.base || m.BaseFellBack != w.fell {
			t.Errorf("member %s: %v, want %+v", m.ProjectId, m, w)
		}
		dir := filepath.Join(root, m.Mount)
		if got := gitOut(t, dir, "branch", "--show-current"); got != "hermesh/"+sid {
			t.Errorf("%s is on %q", dir, got)
		}
	}
	if _, err := os.Stat(filepath.Join(root, ".git")); err == nil {
		t.Error("the workspace itself is a repository")
	}
	if b, err := os.ReadFile(filepath.Join(root, "web", "page.txt")); err != nil || string(b) != "hello" {
		t.Errorf("the agent's file: %q %v", b, err)
	}
	for _, s := range []string{"project group \"shop\"", "api/AGENTS.md", "api-v2/ is the project api-v2", "not a repository"} {
		if !strings.Contains(p.Session.Result, s) {
			t.Errorf("layout note lacks %q:\n%s", s, p.Session.Result)
		}
	}

	// Released, then found again at the next turn, with the agent's file.
	sess, _ := eng.st.Session(sid)
	eng.sup.Detach(sess.ActiveProviderSessionId, false)
	if err := eng.RemoveGroupWorkspace(ctx, sess); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(root); !os.IsNotExist(err) {
		t.Fatalf("workspace left after release: %v", err)
	}
	if _, err := eng.DispatchMessage(ctx, owner, &sessionv1.DispatchMessageRequest{SessionId: sid, Text: "say again"}); err != nil {
		t.Fatal(err)
	}
	waitForSessionStatus(t, eng, owner, sid, sessionv1.SessionStatus_SESSION_STATUS_IDLE)
	for _, m := range []string{"api", "api-v2", "web"} {
		if got := gitOut(t, filepath.Join(root, m), "branch", "--show-current"); got != "hermesh/"+sid {
			t.Errorf("restored %s is on %q", m, got)
		}
	}
}

// A member whose worktree cannot be made fails the turn, naming it, and takes back the
// worktrees and branches made before it.
func TestGroupSessionRollsBack(t *testing.T) {
	ctx := context.Background()
	eng, _, _ := openTestEngine(t, t.TempDir(), time.Minute)
	defer eng.Close()
	code := t.TempDir()
	api := groupRepo(t, code, "api")
	web := groupRepo(t, code, "web")
	for id, path := range map[string]string{"api": api, "web": web} {
		if err := eng.SyncWorkspace(id, path, "main", identityv1.Workspace_WORKSPACE_WORKTREE, "", nil); err != nil {
			t.Fatal(err)
		}
	}
	if err := eng.SyncGroup("shop", "", []string{"api", "web"}); err != nil {
		t.Fatal(err)
	}
	// web's branch is checked out elsewhere already: its worktree cannot be made.
	gitOut(t, web, "worktree", "add", "-q", "-b", "feat/x", filepath.Join(code, "elsewhere"))
	owner := OwnerPrincipal("dev_owner", "Owner")
	res, err := eng.StartSession(ctx, owner, &sessionv1.StartSessionRequest{
		ProjectId:     "shop",
		RuntimeMode:   identityv1.RuntimeMode_RUNTIME_MODE_FULL_ACCESS,
		Workspace:     &sessionv1.WorkspaceStrategy{Mode: identityv1.Workspace_WORKSPACE_WORKTREE, Branch: "feat/x"},
		InitialPrompt: "say hi",
	})
	if err != nil {
		t.Fatal(err)
	}
	sid := res.Session.SessionId
	p := waitForSessionStatus(t, eng, owner, sid, sessionv1.SessionStatus_SESSION_STATUS_CRASHED)
	last := p.Runs[len(p.Runs)-1]
	if last.Status != sessionv1.RunStatus_RUN_STATUS_FAILED || !strings.Contains(last.GetFailure().GetMessage(), "web") {
		t.Fatalf("run: %v %v", last.Status, last.GetFailure())
	}
	if out := gitOut(t, api, "branch", "--list", "feat/x"); out != "" {
		t.Errorf("api kept the branch %q", out)
	}
	if root := p.Session.GetWorkspaceStrategy().GetWorktreePath(); root != "" {
		if _, err := os.Stat(filepath.Join(root, "api")); !os.IsNotExist(err) {
			t.Errorf("api's worktree left: %v", err)
		}
	}
}
