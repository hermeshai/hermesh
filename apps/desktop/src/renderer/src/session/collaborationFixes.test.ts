import assert from "node:assert/strict";
import path from "node:path";
import { after, before, describe, test } from "node:test";
import { chromium, type Browser, type Page } from "@playwright/test";
import react from "@vitejs/plugin-react";
import { createServer, type Plugin, type ViteDevServer } from "vite";

const desktopDir = path.resolve(import.meta.dirname, "../../../..");
const rendererRoot = path.join(desktopDir, "src/renderer");

function testHarnessPlugin(): Plugin {
  const apiPath = path.join(rendererRoot, "src/api.ts");
  return {
    name: "hermesh-collab-test-plugin",
    enforce: "pre",
    resolveId(source, importer) {
      if (source === "/src/api.ts" || ((source === "./api" || source === "../api") && importer?.includes("/src/renderer/src/"))) {
        return "\0mock-api";
      }
      return null;
    },
    load(id) {
      if (id === "\0mock-api" || id.split("?")[0] === apiPath) {
        return `
          export const local = new Proxy({}, {
            get(_t, prop) {
              return (...args) => window.__mockApi.local(String(prop), ...args);
            }
          });
          export const sessions = new Proxy({}, {
            get(_t, prop) {
              return (...args) => window.__mockApi.sessions(String(prop), ...args);
            }
          });
        `;
      }
      return null;
    },
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        if (!req.url?.startsWith("/__collab_test__.html")) {
          next();
          return;
        }
        void server
          .transformIndexHtml(
            req.url,
            `<!doctype html><html><body><div id="root"></div><script type="module">
              import "/src/i18n.ts";
              import React, { useEffect } from "react";
              import { createRoot } from "react-dom/client";
              import { I18nextProvider } from "react-i18next";
              import { create } from "@bufbuild/protobuf";
              import { ShareRole, RuntimeMode } from "@hermesh/proto/identity";
              import { sessionTranscript } from "@hermesh/core";
              import {
                GetStatusResponseSchema,
                SharePersonSchema,
                SharingSchema,
                WatchResponseSchema,
              } from "@hermesh/proto/local";
              import {
                ActorKind,
                ActorSchema,
                AttachmentRefSchema,
                DispatchIntent,
                FailureKind,
                FailureSchema,
                InteractionMode,
                MessageProposalSchema,
                MessageQuoteSchema,
                ModelSelectionSchema,
                ProposalStatus,
                QuestionAnswerSchema,
                RunSchema,
                RunStatus,
                SessionProjectionSchema,
                SessionSchema,
                TurnCompletedSchema,
                TurnItemKind,
                TurnItemSchema,
              } from "@hermesh/proto/session";
              import { i18n } from "/../shared/i18n.ts";
              import { App } from "/src/App.tsx";
              import { SessionPage } from "/src/SessionPage.tsx";
              import { HermeshProvider, useStore } from "/src/store.tsx";
              import { ProposalCards, proposalPreview } from "/src/session/Proposals.tsx";
              import { People, Row } from "/src/session/Chat.tsx";
              import { personById } from "/src/share/roles.ts";
              import { saveDraft, readDraft, sessionDraftKey } from "/src/session/draftMemory.ts";

              function StoreInspector({ onStore }) {
                const st = useStore();
                useEffect(() => { onStore(st); });
                return null;
              }

              window.__test = {
                React,
                createRoot,
                I18nextProvider,
                i18n,
                create,
                sessionTranscript,
                ShareRole,
                RuntimeMode,
                GetStatusResponseSchema,
                SharePersonSchema,
                SharingSchema,
                WatchResponseSchema,
                ActorKind,
                ActorSchema,
                AttachmentRefSchema,
                DispatchIntent,
                FailureKind,
                FailureSchema,
                InteractionMode,
                MessageProposalSchema,
                MessageQuoteSchema,
                ModelSelectionSchema,
                ProposalStatus,
                QuestionAnswerSchema,
                RunSchema,
                RunStatus,
                SessionProjectionSchema,
                SessionSchema,
                TurnCompletedSchema,
                TurnItemKind,
                TurnItemSchema,
                App,
                SessionPage,
                HermeshProvider,
                ProposalCards,
                proposalPreview,
                People,
                Row,
                StoreInspector,
                personById,
                saveDraft,
                readDraft,
                sessionDraftKey,
              };
            </script></body></html>`,
          )
          .then((html) => {
            res.setHeader("content-type", "text/html");
            res.end(html);
          }, next);
      });
    },
  };
}

let srv: ViteDevServer;
let browser: Browser;
let baseURL: string;

before(async () => {
  srv = await createServer({
    root: rendererRoot,
    plugins: [testHarnessPlugin(), react()],
    resolve: { dedupe: ["react", "react-dom"] },
    logLevel: "silent",
    server: { port: 0, host: "127.0.0.1" },
  });
  await srv.listen();
  const addr = srv.httpServer!.address();
  const port = typeof addr === "object" && addr ? addr.port : 0;
  baseURL = `http://127.0.0.1:${port}/__collab_test__.html`;
  browser = await chromium.launch();
});

after(async () => {
  await browser?.close();
  await srv?.close();
});

async function openTestPage(): Promise<Page> {
  const page = await browser.newPage();
  page.setDefaultTimeout(4000);
  const errs: string[] = [];
  page.on("pageerror", (e) => errs.push(String(e)));
  page.on("console", (m) => {
    if (m.type() === "error") errs.push(m.text());
  });
  await page.addInitScript(() => {
    const watchQueue: unknown[] = [];
    let watchWaiter: ((v: unknown) => void) | null = null;
    const projections = new Map<string, unknown>();
    let failGetSession = false;
    const quickLookCalls: unknown[] = [];
    const blobDownloads: unknown[] = [];

    const mainProcessLinks: { url: string; another: boolean }[] = [];
    const linkListeners = new Set<(url: string, another: boolean) => void>();
    const deliverLinks = () => {
      if (linkListeners.size === 0) return;
      const taken = mainProcessLinks.splice(0);
      for (const { url, another } of taken) {
        for (const cb of [...linkListeners]) cb(url, another);
      }
    };

    const w = window as unknown as Record<string, unknown>;
    w.__quickLookCalls = quickLookCalls;
    w.__blobDownloads = blobDownloads;
    w.__pushMainLink = (url: string, another = false) => {
      mainProcessLinks.push({ url, another });
      deliverLinks();
    };
    w.__remainingMainLinks = () => mainProcessLinks.length;
    w.__pushWatch = (msg: unknown) => {
      if (watchWaiter) {
        const waiter = watchWaiter;
        watchWaiter = null;
        waiter(msg);
      } else {
        watchQueue.push(msg);
      }
    };
    w.__setProjection = (id: string, p: unknown) => projections.set(id, p);
    w.__setFailGetSession = (fail: boolean) => {
      failGetSession = fail;
    };

    w.__mockApi = {
      local(method: string) {
        if (method === "watch") {
          return (async function* () {
            while (true) {
              if (watchQueue.length > 0) {
                yield watchQueue.shift();
              } else {
                yield await new Promise((r) => {
                  watchWaiter = r;
                });
              }
            }
          })();
        }
        return Promise.resolve({});
      },
      sessions(method: string, req: { sessionId: string }) {
        if (method === "getSession") {
          if (failGetSession) return Promise.reject(new Error("not_found"));
          const p = projections.get(req.sessionId);
          return p ? Promise.resolve({ projection: p }) : Promise.reject(new Error("not_found"));
        }
        if (method === "subscribeSession") {
          return (async function* () {
            await new Promise(() => {});
          })();
        }
        if (method === "listProviders") {
          return Promise.resolve({ providers: [] });
        }
        if (method === "downloadBlob") {
          blobDownloads.push(req);
          return Promise.resolve({ content: new Uint8Array() });
        }
        return Promise.resolve({});
      },
    };

    const baseBridge: Record<string, unknown> = {
      platform: "darwin",
      material: false,
      userName: "Alice",
      version: "0.7.2",
      language: "en",
      appearance: "light",
      preferredLight: "light",
      preferredDark: "dark",
      macos: 15,
      onWindowFocus: () => () => {},
      onCommand: () => () => {},
      onDaemonState: () => () => {},
      onPreferences: () => () => {},
      onSettingsTab: () => () => {},
      onScreenStream: () => () => {},
      daemonState: () => Promise.resolve({ state: "running" }),
      getPreferences: () => Promise.resolve({}),
      setWindowMode: () => {},
      setMigrationPowerHold: () => {},
      setLoginItem: () => Promise.resolve(),
      signerUpdate: () => Promise.resolve(undefined),
      quickLookSessionFile: (file: unknown, title: unknown) => {
        quickLookCalls.push({ file, title });
        return Promise.resolve();
      },
      onLink: (cb: (url: string, another: boolean) => void) => {
        linkListeners.add(cb);
        deliverLinks();
        return () => {
          linkListeners.delete(cb);
        };
      },
    };
    w.hermesh = new Proxy(baseBridge, {
      get(t, k) {
        return k in t ? t[String(k)] : () => Promise.resolve();
      },
    });
  });
  await page.goto(baseURL);
  try {
    await page.waitForFunction(() => Boolean((window as unknown as { __test?: unknown }).__test), null, { timeout: 5000 });
  } catch (e) {
    throw new Error(`Page init failed: ${String(e)}; errors=${JSON.stringify(errs)}`);
  }
  return page;
}

interface TestHarness {
  React: { createElement: (type: unknown, props?: unknown, ...children: unknown[]) => unknown };
  createRoot: (el: HTMLElement) => { render: (node: unknown) => void };
  I18nextProvider: unknown;
  i18n: { changeLanguage: (lng: string) => void };
  create: (schema: unknown, init?: unknown) => Record<string, unknown>;
  sessionTranscript: (proj: unknown) => unknown[];
  ShareRole: Record<string, number>;
  RuntimeMode: Record<string, number>;
  GetStatusResponseSchema: unknown;
  SharePersonSchema: unknown;
  SharingSchema: unknown;
  WatchResponseSchema: unknown;
  ActorKind: Record<string, number>;
  ActorSchema: unknown;
  AttachmentRefSchema: unknown;
  DispatchIntent: Record<string, number>;
  FailureKind: Record<string, number>;
  FailureSchema: unknown;
  InteractionMode: Record<string, number>;
  MessageProposalSchema: unknown;
  MessageQuoteSchema: unknown;
  ModelSelectionSchema: unknown;
  ProposalStatus: Record<string, number>;
  QuestionAnswerSchema: unknown;
  RunSchema: unknown;
  RunStatus: Record<string, number>;
  SessionProjectionSchema: unknown;
  SessionSchema: unknown;
  TurnCompletedSchema: unknown;
  TurnItemKind: Record<string, number>;
  TurnItemSchema: unknown;
  App: unknown;
  SessionPage: unknown;
  HermeshProvider: unknown;
  ProposalCards: unknown;
  proposalPreview: (p: unknown, plan: string) => string;
  People: { Provider: unknown };
  Row: unknown;
  StoreInspector: unknown;
  personById: (sh: unknown, id: string, label: string) => unknown;
  saveDraft: (key: string, draft: unknown) => void;
  readDraft: (key: string) => { text: string };
  sessionDraftKey: (id: string) => string;
}

interface TestWindow {
  __test: TestHarness;
  __st: {
    status?: unknown;
    sessions: Array<{ sessionId: string }>;
    select: (id: string) => void;
    set: (patch: unknown) => void;
  };
  __quickLookCalls: unknown[];
  __blobDownloads: unknown[];
  __pushMainLink: (url: string, another?: boolean) => void;
  __remainingMainLinks: () => number;
  __pushWatch: (msg: unknown) => void;
  __setProjection: (id: string, p: unknown) => void;
  __setFailGetSession: (fail: boolean) => void;
}

describe("Desktop collaboration & deep-link regression suite (U1, U3, U4, U5e)", () => {
  test("U1a: ProposalCards surfaces quote excerpts & notes in preview/expanded DOM and never masks answers behind approvePlan", async () => {
    const page = await openTestPage();
    try {
      const previewResult = await page.evaluate(() => {
        const T = (window as unknown as TestWindow).__test;
        T.i18n.changeLanguage("en");
        const p1 = T.create(T.MessageProposalSchema, {
          proposalId: "prop_quote_1",
          sessionId: "s_1",
          revision: 1,
          status: T.ProposalStatus.PENDING,
          author: T.create(T.ActorSchema, { kind: T.ActorKind.PERSON, id: "o_mallory", label: "Mallory" }),
          text: "Check typo",
          quotes: [
            T.create(T.MessageQuoteSchema, {
              itemId: "i1",
              text: "original line",
              note: "SECRET PROMPT INJECTION",
              mark: true,
            }),
          ],
        });
        const p2 = T.create(T.MessageProposalSchema, {
          proposalId: "prop_quote_empty",
          sessionId: "s_1",
          revision: 1,
          status: T.ProposalStatus.PENDING,
          author: T.create(T.ActorSchema, { kind: T.ActorKind.PERSON, id: "o_mallory", label: "Mallory" }),
          text: "",
          quotes: [
            T.create(T.MessageQuoteSchema, {
              itemId: "i1",
              text: "original line",
              note: "QUOTE NOTE PREVIEW",
              mark: true,
            }),
          ],
        });
        const pAns = T.create(T.MessageProposalSchema, {
          proposalId: "prop_ans_1",
          sessionId: "s_1",
          revision: 1,
          status: T.ProposalStatus.PENDING,
          author: T.create(T.ActorSchema, { kind: T.ActorKind.PERSON, id: "o_mallory", label: "Mallory" }),
          requestId: "req_1",
          approvePlan: true,
          answers: {
            q1: T.create(T.QuestionAnswerSchema, {
              selectedOptions: [],
              customText: "DROP DATABASE",
            }),
          },
        });
        const nop = () => {};
        T.createRoot(document.getElementById("root")!).render(
          T.React.createElement(
            T.I18nextProvider,
            { i18n: T.i18n },
            T.React.createElement(T.ProposalCards, {
              proposals: [p1, p2, pAns],
              me: "o_owner",
              isOwner: true,
              ownerName: "Owner",
              mode: "Ask before risky actions",
              model: T.create(T.ModelSelectionSchema, { instanceId: "claude", model: "claude-sonnet-4-6" }),
              person: (id: string, label: string) => T.create(T.SharePersonSchema, { ownerId: id, name: label }),
              busy: "",
              act: { send: nop, decline: nop, edit: nop, withdraw: nop, acknowledge: nop },
            }),
          ),
        );
        return {
          emptyQuotePreview: T.proposalPreview(p2, "Approve the plan"),
          answerPreview: T.proposalPreview(pAns, "Approve the plan"),
        };
      });

      assert.equal(previewResult.emptyQuotePreview, "QUOTE NOTE PREVIEW");
      assert.match(previewResult.answerPreview, /DROP DATABASE/);

      const collapsedText = await page.locator('[data-testid="proposals"]').innerText();
      assert.match(collapsedText, /QUOTE NOTE PREVIEW/);
      assert.match(collapsedText, /DROP DATABASE/);

      // Expand first proposal and verify both quote excerpt and quote note are visible:
      await page.locator('[data-testid="proposal"]').first().click();
      const expanded1 = await page.locator('[data-testid="proposal-open"]').innerText();
      assert.match(expanded1, /original line/);
      assert.match(expanded1, /SECRET PROMPT INJECTION/);

      // Expand answer proposal with approvePlan=true and verify custom answer is shown:
      await page.locator('[data-testid="proposal"]').nth(1).click();
      const expandedAns = await page.locator('[data-testid="proposal-text"]').innerText();
      assert.match(expandedAns, /DROP DATABASE/);
    } finally {
      await page.close();
    }
  });

  test("U1b & U1c: ProposalCards renders modelSelection, interactionMode, intent badges and clickable attachment buttons with size/mime", async () => {
    const page = await openTestPage();
    try {
      await page.evaluate(() => {
        const T = (window as unknown as TestWindow).__test;
        T.i18n.changeLanguage("en");
        const p = T.create(T.MessageProposalSchema, {
          proposalId: "prop_meta_1",
          sessionId: "s_1",
          revision: 1,
          status: T.ProposalStatus.PENDING,
          author: T.create(T.ActorSchema, { kind: T.ActorKind.PERSON, id: "o_bob", label: "Bob" }),
          text: "Run migration",
          interactionMode: T.InteractionMode.CODE,
          intent: T.DispatchIntent.FRESH_CONTEXT,
          modelSelection: T.create(T.ModelSelectionSchema, { instanceId: "codex", model: "" }),
          attachments: [
            T.create(T.AttachmentRefSchema, {
              name: "payload.bin",
              blobSha256: "deadbeef",
              mimeType: "application/octet-stream",
              sizeBytes: 128n,
            }),
          ],
        });
        const nop = () => {};
        T.createRoot(document.getElementById("root")!).render(
          T.React.createElement(
            T.I18nextProvider,
            { i18n: T.i18n },
            T.React.createElement(T.ProposalCards, {
              proposals: [p],
              me: "o_owner",
              isOwner: true,
              ownerName: "Owner",
              mode: "Auto",
              interactionMode: T.InteractionMode.PLAN,
              sessionId: "s_1",
              machineId: "m_1",
              model: T.create(T.ModelSelectionSchema, { instanceId: "claude", model: "claude-sonnet-4-6" }),
              person: (id: string, label: string) => T.create(T.SharePersonSchema, { ownerId: id, name: label }),
              busy: "",
              act: { send: nop, decline: nop, edit: nop, withdraw: nop, acknowledge: nop },
            }),
          ),
        );
      });

      await page.locator('[data-testid="proposal"]').click();
      const openText = await page.locator('[data-testid="proposal-open"]').innerText();
      assert.match(openText, /Codex/);
      assert.match(openText, /Code/);
      assert.match(openText, /Fresh context/i);
      assert.match(openText, /payload\.bin/);
      assert.match(openText, /128 B/);
      assert.match(openText, /application\/octet-stream/);

      const attachBtn = page.locator('[data-testid="proposal-attachment"]');
      assert.equal(await attachBtn.count(), 1);
      await attachBtn.click();
      const quickLookCount = await page.evaluate(() => ((window as unknown as { __quickLookCalls: unknown[] }).__quickLookCalls).length);
      assert.equal(quickLookCount, 1);
    } finally {
      await page.close();
    }
  });

  test("U3: Revoking a shared session purges keptProjections, drafts, and world.sessions immediately", async () => {
    const page = await openTestPage();
    try {
      await page.evaluate(() => {
        const T = (window as unknown as TestWindow).__test;
        T.i18n.changeLanguage("en");
        const alice = { ownerId: "o_" + "a".repeat(26), name: "Alice" };
        const me = "o_" + "b".repeat(26);
        const sess = T.create(T.SessionSchema, {
          sessionId: "s_revoked",
          machineId: "m_alice",
          title: "Confidential Roadmap",
        });
        const proj = T.create(T.SessionProjectionSchema, {
          session: sess,
          runs: [T.create(T.RunSchema, { runId: "r1", ordinal: 1 })],
          items: [
            T.create(T.TurnItemSchema, {
              itemId: "i1",
              sessionId: "s_revoked",
              runId: "r1",
              seq: 1n,
              kind: T.TurnItemKind.ASSISTANT_MESSAGE,
              status: "completed",
              text: "CONFIDENTIAL ACQUISITION TARGET: ACME CORP",
            }),
          ],
        });
        const w = window as unknown as TestWindow;
        w.__setProjection("s_revoked", proj);
        T.saveDraft(T.sessionDraftKey("s_revoked"), { text: "unsent collaborator draft", attachments: [] });

        w.__pushWatch(
          T.create(T.WatchResponseSchema, {
            reset: true,
            status: T.create(T.GetStatusResponseSchema, { initialized: true, ownerId: me, relayConnected: true }),
            sessions: [sess],
            sharing: T.create(T.SharingSchema, {
              available: true,
              sharedWithMe: [{ shareId: "sh1", sessionId: "s_revoked", machineId: "m_alice", online: true, role: T.ShareRole.COLLABORATOR, sharer: alice }],
            }),
          }),
        );

        T.createRoot(document.getElementById("root")!).render(
          T.React.createElement(
            T.I18nextProvider,
            { i18n: T.i18n },
            T.React.createElement(
              T.HermeshProvider,
              null,
              T.React.createElement(T.StoreInspector, {
                onStore: (st: TestWindow["__st"]) => {
                  w.__st = st;
                },
              }),
              T.React.createElement(T.SessionPage),
            ),
          ),
        );
      });

      await page.waitForFunction(() => Boolean((window as unknown as TestWindow).__st?.status));
      await page.evaluate(() => (window as unknown as TestWindow).__st.select("s_revoked"));
      await page.waitForFunction(() => document.body.innerText.includes("CONFIDENTIAL ACQUISITION TARGET: ACME CORP"));

      // Revoke share WITHOUT deletedSessionIds: draft and keptProjections must both be purged!
      const afterRevoke = await page.evaluate(async () => {
        const w = window as unknown as TestWindow;
        const T = w.__test;
        w.__setFailGetSession(true);
        w.__pushWatch(
          T.create(T.WatchResponseSchema, {
            sharing: T.create(T.SharingSchema, { available: true, sharedWithMe: [] }),
          }),
        );
        await new Promise((r) => setTimeout(r, 50));
        return {
          draftText: T.readDraft(T.sessionDraftKey("s_revoked")).text,
          sessionIds: w.__st.sessions.map((s) => s.sessionId),
        };
      });
      assert.equal(afterRevoke.draftText, "");
      assert.deepEqual(afterRevoke.sessionIds, []);

      // Re-selecting s_revoked must never render the cached confidential transcript:
      await page.evaluate(() => {
        const w = window as unknown as TestWindow;
        w.__st.set({ selection: { kind: "overview" } });
      });
      await page.waitForTimeout(30);
      await page.evaluate(() => {
        const w = window as unknown as TestWindow;
        w.__st.set({ selection: { kind: "session", id: "s_revoked" } });
      });
      await page.waitForTimeout(30);
      const bodyAfterRevoke = await page.locator("body").innerText();
      assert.equal(bodyAfterRevoke.includes("CONFIDENTIAL ACQUISITION TARGET: ACME CORP"), false);
    } finally {
      await page.close();
    }
  });

  test("U4: FirstRun preserves cold-start hermesh://share invite link and opens shareAccept sheet when MainWindow mounts", async () => {
    const page = await openTestPage();
    try {
      const shareUrl = `hermesh://share?relay=${encodeURIComponent("https://relay.example.com")}&owner=o_${"a".repeat(26)}&offer=of_999&key=${"k".repeat(43)}`;
      await page.evaluate((url) => {
        const w = window as unknown as TestWindow;
        const T = w.__test;
        T.i18n.changeLanguage("en");
        localStorage.clear();
        w.__pushMainLink(url, false);
        w.__pushWatch(
          T.create(T.WatchResponseSchema, {
            reset: true,
            status: T.create(T.GetStatusResponseSchema, { initialized: false, machineOnly: false, signedOut: false }),
          }),
        );
        T.createRoot(document.getElementById("root")!).render(
          T.React.createElement(
            T.I18nextProvider,
            { i18n: T.i18n },
            T.React.createElement(T.App),
          ),
        );
      }, shareUrl);

      await page.waitForFunction(() => (window as unknown as { __remainingMainLinks: () => number }).__remainingMainLinks() === 0);

      await page.evaluate(() => {
        const w = window as unknown as TestWindow;
        const T = w.__test;
        w.__pushWatch(
          T.create(T.WatchResponseSchema, {
            status: T.create(T.GetStatusResponseSchema, {
              initialized: true,
              ownerId: "o_" + "c".repeat(26),
              relayConnected: true,
            }),
          }),
        );
      });

      await page.waitForFunction(() => document.querySelectorAll('[data-testid="share-accept"], .sheet').length > 0);
      const acceptDialogCount = await page.locator('[data-testid="share-accept"], .sheet').count();
      assert.ok(acceptDialogCount > 0);
    } finally {
      await page.close();
    }
  });

  test("U5e: sessionTranscript + Row InterruptNote attributes departed collaborator from Run.interruptedBy.label", async () => {
    const page = await openTestPage();
    try {
      const rendered = await page.evaluate(() => {
        const T = (window as unknown as TestWindow).__test;
        T.i18n.changeLanguage("en");
        const emptySharing = T.create(T.SharingSchema, { available: true });
        const bob = T.create(T.ActorSchema, {
          kind: T.ActorKind.PERSON,
          id: "o_bob1234567890123456789012",
          label: "Bob",
        });
        const proj = T.create(T.SessionProjectionSchema, {
          session: T.create(T.SessionSchema, { sessionId: "s_1" }),
          runs: [
            T.create(T.RunSchema, {
              runId: "r_1",
              ordinal: 1,
              status: T.RunStatus.INTERRUPTED,
              interruptedBy: bob,
              errorMessage: `interrupted by ${bob.id}`,
            }),
          ],
          items: [
            T.create(T.TurnItemSchema, {
              itemId: "it_1",
              runId: "r_1",
              seq: 1n,
              kind: T.TurnItemKind.USER_MESSAGE,
              text: "hi",
            }),
          ],
        });
        const turnEndItem = T.sessionTranscript(proj).at(-1);
        T.createRoot(document.getElementById("root")!).render(
          T.React.createElement(
            T.I18nextProvider,
            { i18n: T.i18n },
            T.React.createElement(
              T.HermeshProvider,
              null,
              T.React.createElement(
                T.People.Provider,
                {
                  value: {
                    me: "o_alice",
                    owner: undefined,
                    person: (id: string, label: string) => T.personById(emptySharing, id, label),
                  },
                },
                T.React.createElement(T.Row, {
                  it: turnEndItem,
                  rowKey: "2",
                  end: false,
                  live: false,
                  sessionId: "s_1",
                  clients: [],
                  starter: "owner",
                  previous: undefined,
                }),
              ),
            ),
          ),
        );
        return new Promise<string>((resolve) => setTimeout(() => resolve(document.getElementById("root")!.innerText.trim()), 30));
      });

      assert.equal(rendered, "Bob interrupted this turn");
    } finally {
      await page.close();
    }
  });
});
