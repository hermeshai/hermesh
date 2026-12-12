package e2e

import (
	"context"
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"

	localv1 "github.com/hermeshai/hermesh/gen/go/hermesh/local/v1"
)

// TestProjectGroup: a machine's owner makes a project group of two of its projects with
// hermeshd; an agent sees it in its project list with its members, starts a session in it,
// which works in a worktree of each, and reads one member's changes (docs/project-groups.md,
// P1). A group never works in place.
func TestProjectGroup(t *testing.T) {
	if testing.Short() {
		t.Skip("e2e")
	}
	env := []string{"HERMESH_FAKE_PROVIDERS=1"}
	w := newOwnerMac(t, env, &localv1.GrantSpec{})
	ctx := context.Background()

	home := t.TempDir()
	for _, name := range []string{"api", "web"} {
		gitRepoAt(t, filepath.Join(home, "code", name), map[string]string{"README.md": "# " + name + "\n", "AGENTS.md": "Run the tests of " + name + ".\n"})
	}
	vpsEnv := append(homeEnv(home), env...)
	daemon := filepath.Join(w.bin, "hermeshd")
	data := filepath.Join(w.tmp, "vps-1")
	pair := start(t, "pair", vpsEnv, daemon, "pair", w.addr, "--name", "vps-1", "--no-service", "--data-dir", data)
	if _, err := w.app.client.ApproveMachinePairing(ctx, &localv1.ApproveMachinePairingRequest{Code: pair.pairingCode(t), MachineName: "vps-1"}); err != nil {
		t.Fatal(err)
	}
	if c := pair.wait(t, 30*time.Second); c != 0 {
		t.Fatalf("pair: %s", pair.output())
	}
	w.logs = append(w.logs, start(t, "vps-1", vpsEnv, daemon, "run", "--data-dir", data))
	eventually(t, 30*time.Second, "vps-1 online", func() bool {
		res, err := w.app.client.ListMachines(ctx, &localv1.ListMachinesRequest{})
		return err == nil && slices.ContainsFunc(res.GetMachines(), func(m *localv1.Machine) bool { return m.MachineName == "vps-1" && m.Online })
	})
	for _, name := range []string{"api", "web"} {
		if r := run(t, vpsEnv, 30*time.Second, daemon, "project", "add", "~/code/"+name, "--data-dir", data); r.code != 0 {
			t.Fatalf("project add %s: %+v", name, r)
		}
	}
	if r := run(t, vpsEnv, 30*time.Second, daemon, "project", "group", "shop", "api", "web", "--description", "the shop", "--data-dir", data); r.code != 0 {
		t.Fatalf("project group: %+v", r)
	}
	if r := run(t, vpsEnv, 30*time.Second, daemon, "project", "list", "--data-dir", data); !strings.Contains(r.stdout, "group: api, web") {
		t.Fatalf("hermeshd project list: %+v", r)
	}

	var shop struct {
		Workspace string   `json:"workspace"`
		Repo      bool     `json:"repo"`
		Members   []string `json:"members"`
	}
	eventually(t, 30*time.Second, "the group in the agent's project list", func() bool {
		var doc struct {
			Projects []json.RawMessage `json:"projects"`
		}
		r := w.cli(30*time.Second, "project", "list", "-o", "json")
		if json.Unmarshal([]byte(r.stdout), &doc) != nil {
			return false
		}
		for _, p := range doc.Projects {
			var head struct{ Project string }
			if json.Unmarshal(p, &head) == nil && head.Project == "vps-1/shop" {
				return json.Unmarshal(p, &shop) == nil
			}
		}
		return false
	})
	if shop.Workspace != "worktree" || !shop.Repo || !slices.Equal(shop.Members, []string{"api", "web"}) {
		t.Fatalf("listed: %+v", shop)
	}

	if s, r := w.startSession(time.Minute, "--project", "vps-1/shop", "--agent", "claude", "--workspace", "in_place", "--prompt", "say no"); r.code == 0 || !strings.Contains(r.stdout+r.stderr, "project group") {
		t.Fatalf("in place on a group: %+v %+v", s, r)
	}

	s, r := w.startSession(time.Minute, "--project", "vps-1/shop", "--agent", "claude", "--wait", "--prompt", "write web/coupon.txt|ten off\nwrite api/coupon.txt|check it\ninspect system")
	if r.code != 0 || s.Status != "idle" {
		t.Fatalf("session: %+v", r)
	}
	for _, want := range []string{"api/AGENTS.md", "web/ is the project web", "hermesh/" + s.SessionID} {
		if !strings.Contains(s.Result, want) {
			t.Errorf("the agent was not told %q:\n%s", want, s.Result)
		}
	}
	// The repositories' own folders hold no session work: it is in worktrees beside each other.
	for _, name := range []string{"api", "web"} {
		if _, err := os.Stat(filepath.Join(home, "code", name, "coupon.txt")); !os.IsNotExist(err) {
			t.Errorf("%s's own folder was written: %v", name, err)
		}
	}

	all := w.cli(time.Minute, "session", "diff", s.SessionID)
	if all.code != 0 || !strings.Contains(all.stdout, "+++ b/web/coupon.txt") || !strings.Contains(all.stdout, "+++ b/api/coupon.txt") {
		t.Fatalf("diff: %+v", all)
	}
	web := w.cli(time.Minute, "session", "diff", s.SessionID, "--repo", "web")
	if web.code != 0 || !strings.Contains(web.stdout, "+ten off") || strings.Contains(web.stdout, "api/") {
		t.Fatalf("web's diff: %+v", web)
	}
}
