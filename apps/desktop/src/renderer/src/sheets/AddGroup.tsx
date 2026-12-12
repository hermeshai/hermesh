import { useEffect, useState, type FormEvent, type ReactNode } from "react";
import { useTranslation } from "react-i18next";
import { Workspace } from "@hermesh/proto/identity";
import type { Machine } from "@hermesh/proto/local";
import { folderName, isAbsolutePath, isProjectGroup, machineCan, memberProjectId, projectIdFromFolder } from "@hermesh/core";
import { local } from "../api";
import { Icon } from "../icons";
import { forgetWorktree } from "../session/choices";
import { errorText, useStore } from "../store";
import { FolderBrowser } from "./Add";
import { ErrorLine, useAction } from "./common";

/** A repository the group can have: a project of the machine already, or one added with the group. */
interface Candidate {
  path: string;
  projectId: string;
  existing: boolean;
  branch: string;
  on: boolean;
}

/** Whether path is in folder (or is it), on either kind of separator. */
export function inFolder(path: string, folder: string): boolean {
  const norm = (p: string) => p.replace(/[\\/]+$/, "");
  const f = norm(folder);
  return f !== "" && (norm(path) === f || path.startsWith(f + "/") || path.startsWith(f + "\\"));
}

/**
 * Add Project's other type, a project group (docs/project-groups.md §3.2): its root folder (if any), its name, and
 * the repositories it has. With a root, the repositories found in it, all ticked; without one, the machine's Git
 * projects, none ticked. Repositories that aren't projects yet are added as worktree projects first, named after the
 * root and their folder. root and id start it filled in; fixedId turns an in-place project of that folder into
 * this group (§4.7).
 */
export function AddGroupForm({
  head,
  machine,
  root: startRoot = "",
  id: startId = "",
  fixedId = false,
  then,
}: {
  head: ReactNode;
  machine?: Machine;
  root?: string;
  id?: string;
  fixedId?: boolean;
  then?: (projectId: string, worktree: boolean) => void;
}) {
  const { t } = useTranslation("sheets");
  const st = useStore();
  const mid = machine?.machineId ?? "";
  const here = machine?.local ?? false;
  const platform = machine?.status?.platform ?? "";
  const withRoot = machineCan(machine, "project_group_root");
  const [root, setRoot] = useState(startRoot);
  const [id, setId] = useState(startId);
  const [found, setFound] = useState<Candidate[] | null>(null);
  const [findError, setFindError] = useState("");
  const [extra, setExtra] = useState<Candidate[]>([]);
  const [browsing, setBrowsing] = useState<"root" | "extra" | null>(null);
  const [extraError, setExtraError] = useState("");
  const act = useAction();
  const mine = st.projects.filter((p) => p.machineId === mid);
  const rootAt = root.trim();
  const rootOk = rootAt !== "" && isAbsolutePath(rootAt, platform);

  // The list: the repositories in the root, or the machine's Git projects.
  useEffect(() => {
    let gone = false;
    setFindError("");
    if (!mid) return;
    if (!rootAt) {
      setFound(
        st.projects
          .filter((p) => p.machineId === mid && p.repo && !isProjectGroup(p))
          .map((p) => ({ path: p.path, projectId: p.projectId, existing: true, branch: p.defaultBaseRef === "HEAD" ? "" : p.defaultBaseRef, on: false })),
      );
      return;
    }
    setFound(null);
    if (!rootOk) return;
    const timer = setTimeout(() => {
      local.listMachineRepos({ machineId: mid, under: rootAt }).then(
        (r) => {
          if (gone) return;
          const taken = new Set([...st.projects.filter((p) => p.machineId === mid).map((p) => p.projectId), id.trim()]);
          setFound(
            r.repos.map((repo) => {
              const known = st.projects.find((p) => p.machineId === mid && p.path === repo.path && !isProjectGroup(p));
              const projectId = known?.projectId ?? memberProjectId(rootAt, repo.path, taken);
              taken.add(projectId);
              return { path: repo.path, projectId, existing: !!known, branch: repo.branch, on: true };
            }),
          );
        },
        (e) => !gone && (setFound([]), setFindError(errorText(e))),
      );
    }, 300);
    return () => {
      gone = true;
      clearTimeout(timer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps -- the projects and the name are read when the root changes, not followed
  }, [mid, rootAt, rootOk]);

  const list = [...(found ?? []), ...extra.filter((x) => !found?.some((f) => f.path === x.path))];
  const picked = list.filter((c) => c.on);
  const toggle = (path: string) => {
    setFound((f) => f?.map((c) => (c.path === path ? { ...c, on: !c.on } : c)) ?? f);
    setExtra((x) => x.map((c) => (c.path === path ? { ...c, on: !c.on } : c)));
  };

  const chooseRoot = (p: string) => {
    setRoot(p);
    if (!fixedId) {
      const leaf = folderName(p);
      setId(leaf ? projectIdFromFolder(leaf, new Set(mine.map((x) => x.projectId))) : "");
    }
  };
  // Another repository, wherever it is (in the root, when there is one).
  const addOther = (p: string) => {
    setExtraError("");
    if (rootAt && !inFolder(p, rootAt)) return setExtraError(t("addGroup.outsideRoot", { root: rootAt }));
    if (list.some((c) => c.path === p)) {
      setFound((f) => f?.map((c) => (c.path === p ? { ...c, on: true } : c)) ?? f);
      setExtra((x) => x.map((c) => (c.path === p ? { ...c, on: true } : c)));
      return;
    }
    const known = mine.find((x) => x.path === p && !isProjectGroup(x));
    const taken = new Set([...mine.map((x) => x.projectId), ...list.map((c) => c.projectId), id.trim()]);
    const projectId = known?.projectId ?? (rootAt ? memberProjectId(rootAt, p, taken) : projectIdFromFolder(folderName(p), taken));
    setExtra((x) => [...x, { path: p, projectId, existing: !!known, branch: known && known.defaultBaseRef !== "HEAD" ? known.defaultBaseRef : "", on: true }]);
  };
  const pickOther = async () => {
    if (!here) return setBrowsing("extra");
    const p = await window.hermesh?.pickDirectory();
    if (p) addOther(p);
  };
  const pickRoot = async () => {
    if (!here) return setBrowsing("root");
    const p = await window.hermesh?.pickDirectory();
    if (p) chooseRoot(p);
  };

  const add = async (e: FormEvent) => {
    e.preventDefault();
    const groupId = id.trim();
    const ok = await act.go(async () => {
      for (const c of picked.filter((c) => !c.existing)) {
        await local.addProject({ machineId: mid, projectId: c.projectId, path: c.path, workspace: Workspace.WORKTREE });
        forgetWorktree(mid, c.projectId);
      }
      await local.setProjectGroup({
        machineId: mid,
        group: { projectId: groupId, rootPath: rootAt, members: picked.map((c) => ({ projectId: c.projectId })) },
      });
    });
    if (ok) {
      forgetWorktree(mid, groupId);
      st.set({ sheet: null });
      st.show(t("addGroup.added", { name: groupId }));
      void st.refresh();
      then?.(groupId, true);
    } else void st.refresh();
  };

  if (browsing && machine)
    return (
      <FolderBrowser
        machine={machine.machineId}
        machineName={machine.machineName}
        start={browsing === "root" ? rootAt || "~" : rootAt || "~"}
        onBack={() => setBrowsing(null)}
        onChoose={(p) => {
          setBrowsing(null);
          if (browsing === "root") chooseRoot(p);
          else addOther(p);
        }}
      />
    );

  return (
    <form onSubmit={(e) => void add(e)}>
      {head}
      <div className="fgroup">
        {withRoot && (
          <div className="frow">
            <label className="fl" htmlFor="pg-root">{t("addGroup.root")}</label>
            <span className="fv">
              <input
                id="pg-root"
                className="field mono"
                style={{ width: 260 }}
                placeholder={t("addGroup.rootPlaceholder")}
                value={root}
                disabled={fixedId}
                onChange={(e) => chooseRoot(e.target.value)}
              />
            </span>
            {!fixedId && (
              <button type="button" className="btn sm" onClick={() => void pickRoot()}>{t(here ? "addProject.choose" : "addProject.browse")}</button>
            )}
          </div>
        )}
        <div className="frow">
          <label className="fl" htmlFor="pg-id">{t("addProject.name")}</label>
          <span className="fv">
            <input id="pg-id" className="field mono" style={{ width: 260 }} value={id} disabled={fixedId} onChange={(e) => setId(e.target.value)} />
          </span>
        </div>
      </div>
      <div className="pj-sec pg-sec">
        <span>{t("addGroup.repos")}</span>
        {list.length > 0 && <span>{t("addGroup.picked", { n: picked.length, total: list.length })}</span>}
      </div>
      <div className="pj-box pg-list" data-testid="add-group-repos">
        {found === null ? (
          rootAt && <div className="pj-empty">{rootOk ? t("addProject.finding") : t("addGroup.fullPath")}</div>
        ) : list.length === 0 ? (
          <div className="pj-empty">{findError || t(rootAt ? "addGroup.noneInRoot" : "addGroup.noProjects")}</div>
        ) : (
          list.map((c) => (
            <label key={c.path} className="pj-row pg-row" data-testid={`add-group-repo-${c.projectId}`}>
              <input type="checkbox" checked={c.on} onChange={() => toggle(c.path)} />
              <span className="pg-name">
                <span>{c.projectId}</span>
                <span className="pj-path" title={c.path}>{c.path}</span>
              </span>
              <span className="pj-val">
                {!c.existing && <span className="pg-new">{t("addGroup.new")}</span>}
                {c.branch && (
                  <>
                    <Icon name="branch" className="sm" />
                    {c.branch}
                  </>
                )}
              </span>
            </label>
          ))
        )}
        <button type="button" className="pj-row" onClick={() => void pickOther()}>
          <Icon name="plus" />
          <span>{t("addGroup.addOther")}</span>
        </button>
      </div>
      <p className="sub" style={{ margin: "10px 0 0" }}>
        {t("addGroup.hint")}
        {picked.some((c) => !c.existing) && ` ${t("addGroup.hintNew")}`}
      </p>
      <ErrorLine text={extraError || act.error} />
      <div className="sheet-foot">
        <button type="button" className="btn" onClick={() => st.set({ sheet: null })}>{t("cancel")}</button>
        <button type="submit" className="btn primary" disabled={act.busy || !mid || !id.trim() || picked.length < 2 || (rootAt !== "" && !rootOk)}>
          {act.busy ? t("addProject.adding") : t("addProject.add")}
        </button>
      </div>
    </form>
  );
}
