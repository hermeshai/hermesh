import { expect, test, type ElectronApplication, type Page } from "@playwright/test";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { launch, pickFrom, snap, thisComputer } from "./app";

// Project groups on the desktop (docs/project-groups.md §3): a folder of three repositories made a group from Add
// a Project, one of them left out of new sessions in its settings, a session on the other two (both changed, the
// changes under each repository, the hover card listing them), the third added while the session is idle, and the
// root folder's loose file shown as the session's own copy.

const gitEnv = { ...process.env, GIT_AUTHOR_NAME: "t", GIT_AUTHOR_EMAIL: "t@t", GIT_COMMITTER_NAME: "t", GIT_COMMITTER_EMAIL: "t@t" };

/** A folder (no repository) with the repositories named in it, and a loose file of its own. */
function shopRoot(...repos: string[]): string {
  const root = path.join(fs.realpathSync.native(fs.mkdtempSync(path.join(os.tmpdir(), "hmgroup-"))), "shop");
  for (const r of repos) {
    const dir = path.join(root, r);
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(path.join(dir, "README.md"), `# ${r}\n`);
    for (const args of [["init", "-q", "-b", "main"], ["add", "-A"], ["commit", "-q", "-m", "init"]]) execFileSync("git", args, { cwd: dir, env: gitEnv });
  }
  fs.writeFileSync(path.join(root, "AGENTS.md"), "# shop\n");
  return root;
}

async function openSettings(app: ElectronApplication, page: Page, tab?: string): Promise<Page> {
  const [win] = await Promise.all([app.waitForEvent("window"), page.evaluate((t) => window.hermesh?.openSettings(t), tab)]);
  await win.waitForLoadState();
  return win;
}

test("a project group: made from a folder of repositories, one left out by default, a session on the others, changes by repository, and one added while idle", async () => {
  test.setTimeout(180_000);
  const root = shopRoot("api", "web", "infra");
  const { app, page } = await launch();
  try {
    await page.getByTestId("nav-new-thread").click();
    await pickFrom(page.getByRole("button", { name: "环境" }), page.getByTestId("machine-item-owner-mac"));

    // Add a Project, as a project group: the root folder's repositories, all ticked, each to be added as a project.
    await pickFrom(page.getByRole("button", { name: "项目" }), page.getByTestId("project-add"));
    const sheet = page.getByRole("dialog", { name: "添加项目" });
    await sheet.getByTestId("add-type-group").click();
    await sheet.getByLabel("根目录").fill(root);
    await expect(sheet.getByLabel("项目名")).toHaveValue("shop");
    const repos = sheet.getByTestId("add-group-repos");
    for (const id of ["shop-api", "shop-web", "shop-infra"]) {
      await expect(repos.getByTestId(`add-group-repo-${id}`)).toContainText("新项目");
      await expect(repos.getByTestId(`add-group-repo-${id}`).getByRole("checkbox")).toBeChecked();
    }
    await expect(sheet).toContainText("已选 3/3");
    await snap(page, "group-add");
    await sheet.getByRole("button", { name: "添加", exact: true }).click();
    await expect(sheet).toBeHidden();
    await expect(page.getByTestId("launch-project-chip")).toHaveText("shop");
    await expect(page.getByTestId("group-place")).toContainText("仓库 3/3");

    // Its settings: infra left out of new sessions; the change is saved as it is made.
    const settings = await openSettings(app, page, "env");
    await settings.getByRole("main", { name: thisComputer }).getByRole("list", { name: "owner-mac" }).getByRole("listitem", { name: "项目" }).click();
    const list = settings.getByRole("main", { name: "项目" }).getByRole("listbox", { name: "项目" });
    await expect(list.getByRole("option", { name: "shop", exact: true })).toContainText("3 个仓库");
    await list.getByTestId("project-group-shop").click();
    const edit = settings.getByRole("dialog", { name: "shop" });
    await expect(edit).toContainText(root);
    await expect(edit.getByTestId("group-members").getByRole("switch")).toHaveCount(3);
    await edit.getByRole("switch", { name: "新会话默认带上 shop-infra" }).click();
    await expect(edit.getByRole("switch", { name: "新会话默认带上 shop-infra" })).toHaveAttribute("aria-checked", "false");
    await snap(settings, "group-edit", "disabled");
    await edit.getByRole("button", { name: "完成" }).click();
    await settings.close();

    // A new session on the group: two of three, each from its own default branch.
    await page.getByTestId("nav-new-thread").click();
    await pickFrom(page.getByRole("button", { name: "项目" }), page.getByTestId("project-item-shop"));
    const place = page.getByTestId("group-place");
    await expect(place).toContainText("仓库 2/3", { timeout: 15_000 });
    await expect(page.getByTestId("branch-trigger")).toHaveText("基于 默认分支");
    await page.getByTestId("group-repos").click();
    await expect(page.getByTestId("group-repo-shop-infra")).toHaveAttribute("aria-checked", "false");
    await page.keyboard.press("Escape");
    await page.getByRole("button", { name: "基于分支" }).click();
    await expect(page.getByTestId("branch-group-note")).toHaveText("没有这个分支的仓库从自己的默认基准分支开始。");
    await expect(page.getByTestId("branch-item-main")).toBeVisible();
    await snap(page, "group-branches");
    await page.keyboard.press("Escape");

    const input = page.getByTestId("thread-composer-input");
    await input.click();
    await page.getByTestId("composer-bar").getByRole("button", { name: "模型" }).click();
    await page.getByTestId("model-traits-popover").getByTestId("picker-model-scripted-fast").click();
    await input.fill("write api/order.txt 备注字段\nwrite web/form.txt 备注输入框\nsay 改好了");
    await page.getByTestId("composer-submit-btn").click();
    const log = page.getByRole("log", { name: "对话" });
    await expect(log.locator(".md", { hasText: /^改好了$/ })).toBeVisible({ timeout: 60_000 });

    // The workspace: a branch in two repositories, each listed with where it started.
    const ws = log.getByTestId("thread-workspace");
    await expect(ws).toContainText("在 2 个仓库里新建了分支");
    await ws.getByRole("button").first().click();
    await expect(ws).toContainText("shop-api");
    await expect(ws).toContainText("api · 基于 main");
    await expect(ws).not.toContainText("shop-infra");

    // Its changes, under each repository.
    await page.getByTestId("turn-changes-btn").last().click();
    const panel = page.getByTestId("side-panel");
    await expect(panel.locator(".sfp-tab.on")).toHaveText("改动");
    await expect(panel.getByTestId("changes-repo")).toHaveText([/shop-api/, /shop-web/], { timeout: 20_000 });
    await expect(panel.getByTestId("changes-list")).toContainText("order.txt");
    await snap(page, "group-changes");

    // The hover card: each repository and its own state; the one branch once.
    const row = page.locator(".srow[data-session-id]").filter({ hasText: "write api/order.txt" });
    await row.hover();
    const card = page.locator(".shover-card").getByTestId("hover-group-git");
    await expect(card).toContainText("shop-api", { timeout: 30_000 });
    await expect(card).toContainText("shop-web");
    await expect(card.locator(".shover-row-branch")).toHaveCount(1);
    await snap(page, "group-hover");
    await page.locator(".side-h").hover();

    // infra, added while the session is idle: the next turn can change it.
    await page.getByTestId("toolbar-more-btn").click();
    await page.getByRole("menu", { name: "更多操作" }).getByRole("menuitem", { name: "添加仓库" }).click();
    await page.getByRole("menuitem", { name: "shop-infra" }).click();
    await expect(page.getByText("已添加 shop-infra，agent 下一轮会收到说明")).toBeVisible();
    await input.fill("write infra/deploy.txt 端口\nsay 也改好了");
    await page.getByTestId("composer-submit-btn").click();
    await expect(log.locator(".md", { hasText: /^也改好了$/ })).toBeVisible({ timeout: 60_000 });
    await panel.getByTestId("changes-scope-all").click();
    await expect(panel.getByTestId("changes-repo")).toHaveText([/shop-api/, /shop-web/, /shop-infra/], { timeout: 20_000 });
    await snap(page, "group-changes-all");
    expect(fs.existsSync(path.join(root, "infra", "deploy.txt"))).toBe(false);
  } finally {
    await app.close();
  }
});
