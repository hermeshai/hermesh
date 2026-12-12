package machine

import (
	"context"
	"strings"
	"testing"

	"connectrpc.com/connect"

	identityv1 "github.com/hermeshai/hermesh/gen/go/hermesh/identity/v1"
	machinev1 "github.com/hermeshai/hermesh/gen/go/hermesh/machine/v1"
)

func setGroup(n *Machine, id string, members ...string) error {
	g := &identityv1.SetProjectGroup{ProjectId: id}
	for _, m := range members {
		g.Members = append(g.Members, &identityv1.ProjectGroupMember{ProjectId: m})
	}
	_, err := n.execAdmin(context.Background(), &identityv1.AdminCommand{Command: &identityv1.AdminCommand_SetProjectGroup{SetProjectGroup: g}})
	return err
}

func removeProject(n *Machine, id string) error {
	_, err := n.execAdmin(context.Background(), &identityv1.AdminCommand{Command: &identityv1.AdminCommand_RemoveProject{RemoveProject: &identityv1.RemoveProject{ProjectId: id}}})
	return err
}

// A project group is made of two or more of the machine's Git projects; it shares their
// namespace, is listed with them as a worktree project with no folder, and keeps its
// members from being removed (docs/project-groups.md §4.1.1, §4.10).
func TestProjectGroupRules(t *testing.T) {
	n, err := Open(Config{DataDir: t.TempDir(), Discoverers: map[string]AgentDiscoverer{}})
	if err != nil {
		t.Fatal(err)
	}
	defer n.Close()
	api, web := testRepo(t), testRepo(t)
	for id, dir := range map[string]string{"api": api, "web": web} {
		if err := addProject(n, &identityv1.AddProject{ProjectId: id, Path: dir}); err != nil {
			t.Fatal(err)
		}
	}
	if err := addProject(n, &identityv1.AddProject{ProjectId: "notes", Path: t.TempDir(), Workspace: identityv1.Workspace_WORKSPACE_IN_PLACE}); err != nil {
		t.Fatal(err)
	}

	for _, c := range []struct {
		name    string
		id      string
		members []string
		code    connect.Code
		says    string
	}{
		{"one member", "shop", []string{"api"}, connect.CodeInvalidArgument, "at least two"},
		{"twice", "shop", []string{"api", "api"}, connect.CodeInvalidArgument, "twice"},
		{"unknown", "shop", []string{"api", "nope"}, connect.CodeInvalidArgument, `no project "nope"`},
		{"not a repository", "shop", []string{"api", "notes"}, connect.CodeInvalidArgument, "not a Git repository"},
		{"itself", "shop", []string{"api", "shop"}, connect.CodeInvalidArgument, "its own member"},
		{"a project's name", "api", []string{"web", "notes"}, connect.CodeAlreadyExists, "is a project"},
		{"bad name", "Shop!", []string{"api", "web"}, connect.CodeInvalidArgument, "lowercase"},
	} {
		if err := setGroup(n, c.id, c.members...); connect.CodeOf(err) != c.code || !strings.Contains(err.Error(), c.says) {
			t.Errorf("%s: %v", c.name, err)
		}
	}

	if err := setGroup(n, "shop", "api", "web"); err != nil {
		t.Fatal(err)
	}
	if err := setGroup(n, "outer", "shop", "api"); connect.CodeOf(err) != connect.CodeInvalidArgument || !strings.Contains(err.Error(), "is a project group") {
		t.Fatalf("a group in a group: %v", err)
	}

	// Listed with the projects: a worktree project with no folder, its members named.
	res, err := (&machineService{n: n}).projects(context.Background(), &Principal{Kind: PrincipalOwner}, true)
	if err != nil {
		t.Fatal(err)
	}
	var shop *machinev1.Project
	for _, p := range res.Projects {
		if p.ProjectId == "shop" {
			shop = p
		}
	}
	if shop == nil || shop.Path != "" || !shop.Repo || shop.Workspace != identityv1.Workspace_WORKSPACE_WORKTREE ||
		len(shop.Members) != 2 || shop.Members[0].ProjectId != "api" || shop.Members[1].ProjectId != "web" {
		t.Fatalf("the group as listed: %v", shop)
	}
	if ws, err := n.sessions.Store().Workspace("shop"); err != nil || strings.Join(ws.Members, ",") != "api,web" {
		t.Fatalf("the sessions' workspace: %+v %v", ws, err)
	}

	// An app from before groups edits a project by adding it again: refused on a group.
	if err := addProject(n, &identityv1.AddProject{ProjectId: "shop", Path: api}); connect.CodeOf(err) != connect.CodeFailedPrecondition || !strings.Contains(err.Error(), "project group") {
		t.Fatalf("AddProject on a group: %v", err)
	}
	if p, _ := n.st.Project("shop"); p == nil || !p.Group() {
		t.Fatalf("the group became %+v", p)
	}

	// A member stays while it is in a group; the group goes without its members.
	if err := removeProject(n, "web"); connect.CodeOf(err) != connect.CodeFailedPrecondition || !strings.Contains(err.Error(), `"shop"`) {
		t.Fatalf("removing a member: %v", err)
	}
	if err := removeProject(n, "shop"); err != nil {
		t.Fatal(err)
	}
	if p, _ := n.st.Project("web"); p == nil {
		t.Fatal("removing the group removed its member")
	}
	if err := removeProject(n, "web"); err != nil {
		t.Fatalf("removing a former member: %v", err)
	}
}
