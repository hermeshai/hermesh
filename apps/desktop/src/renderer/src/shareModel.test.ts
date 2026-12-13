import assert from "node:assert/strict";
import { test } from "node:test";
import type { Sharing } from "@hermesh/proto/local";
import { facesFor, requestsOf, sharedSession, sharesByPerson } from "./share/model.ts";

// The sharing state as Watch sends it: lists empty unless given.
const sharing = (x: Record<string, unknown>): Sharing =>
  ({ available: true, accountName: "", shares: [], requests: [], sharedWithMe: [], pending: [], presence: [], ...x }) as unknown as Sharing;

const ana = { ownerId: "o_ana", name: "Ana" };
const bo = { ownerId: "o_bo", name: "Bo" };
const cy = { ownerId: "o_cy", name: "" };

test("an owner's session shows who it is shared with, lit while they have it open", () => {
  const sh = sharing({
    available: true,
    shares: [
      { shareId: "s1", sessionId: "x", person: bo },
      { shareId: "s2", sessionId: "x", person: cy },
      { shareId: "s3", sessionId: "other", person: bo },
    ],
    presence: [{ sessionId: "x", ownerOnline: true, viewers: [{ person: bo, online: true }, { person: cy, online: false }] }],
  });
  assert.deepEqual(
    facesFor(sh, "x", "o_ana").map((f) => [f.person.ownerId, f.online]),
    [["o_bo", true], ["o_cy", false]],
  );
  assert.deepEqual(facesFor(sh, "none", "o_ana"), []);
});

test("an observer sees the owner first, then the other observers, never themselves", () => {
  const sh = sharing({
    available: true,
    sharedWithMe: [{ shareId: "s1", sessionId: "x", sharer: ana, machineId: "m", online: true }],
    presence: [{ sessionId: "x", ownerOnline: false, viewers: [{ person: bo, online: true }, { person: cy, online: true }] }],
  });
  assert.deepEqual(
    facesFor(sh, "x", "o_bo").map((f) => [f.person.ownerId, f.online]),
    [["o_ana", false], ["o_cy", true]],
  );
  assert.equal(sharedSession(sh, "x")?.shareId, "s1");
  assert.equal(sharedSession(sh, undefined), undefined);
});

test("only requests this device can answer belong to a session's panel", () => {
  const sh = sharing({
    requests: [
      { offerId: "a", here: true, sessionId: "x", requester: bo },
      { offerId: "b", here: false, sessionId: "", requester: cy },
    ],
  });
  assert.deepEqual(requestsOf(sh, "x").map((r) => r.offerId), ["a"]);
  assert.deepEqual(requestsOf(sh, ""), []);
});

test("Settings lists shares by person, by name", () => {
  const sh = sharing({
    shares: [
      { shareId: "1", sessionId: "x", person: bo },
      { shareId: "2", sessionId: "y", person: ana },
      { shareId: "3", sessionId: "z", person: bo },
    ],
  });
  assert.deepEqual(
    sharesByPerson(sh).map((g) => [g.person.ownerId, g.shares.map((s) => s.shareId)]),
    [["o_ana", ["2"]], ["o_bo", ["1", "3"]]],
  );
});
