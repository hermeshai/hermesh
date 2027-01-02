import { L } from "./strings.ts";

function rpcErrorParts(err: unknown): { code: string; message: string } {
  let code = "";
  if (typeof err === "object" && err !== null) {
    const rawCode = (err as { code?: unknown }).code;
    if (typeof rawCode === "string") code = rawCode;
  }
  const raw = err instanceof Error ? err.message : String(err);
  const match = /^([a-z][a-z0-9_]*): ([\s\S]*)$/.exec(raw);
  if (match) {
    if (!code) code = match[1] ?? "";
    return { code, message: match[2] ?? "" };
  }
  return { code, message: raw };
}

export function rpcErrorCode(err: unknown): string {
  return rpcErrorParts(err).code;
}

export function rpcErrorMessage(err: unknown): string {
  return rpcErrorParts(err).message;
}

export function mappedError(err: unknown, text: string | null): Error {
  if (text === null) return err instanceof Error ? err : new Error(String(err));
  return new Error(text);
}

/// What went wrong with an invite link, in the app's words where hermeshd's and the center's are English.
export function inviteErrorText(err: unknown): string | null {
  const { code, message } = rpcErrorParts(err);
  if (code === "not_found") {
    return L("This link was used by someone else, withdrawn, or has expired. Ask them for a new one.");
  }
  if (message.startsWith("this is your own link")) {
    return L("This is your own invite link. Send it to the person you want to share with; they open it on their device.");
  }
  if (message.startsWith("this link is from another server")) {
    return L("This link is from another server. Sign in to that server to open it.");
  }
  if (message === "not a share link") {
    return L("This isn’t a Hermesh invite link. Check that it was copied in full.");
  }
  return null;
}

/// What went wrong sending an invite by email, in the app's words where the center's are English.
export function emailErrorText(err: unknown): string | null {
  switch (rpcErrorCode(err)) {
    case "resource_exhausted":
      return L("You've sent too many email invites for now. Wait until people accept them or they expire, or try again tomorrow.");
    case "invalid_argument":
      return L("Enter one email address.");
    case "unavailable":
      return L("Invites by email are unavailable right now. Invite with a link instead.");
    case "permission_denied":
      return L("Invites by email are turned off for your account. Invite with a link instead.");
    default:
      return null;
  }
}

/// What went wrong publishing or managing a page, in the app's words where the center refuses it.
export function publishErrorText(err: unknown, adding: boolean): string | null {
  switch (rpcErrorCode(err)) {
    case "resource_exhausted":
      return adding
        ? L("The list is full.")
        : L("This is more than you can share. Stop sharing another session first.");
    case "invalid_argument":
      return adding ? L("This address can’t be added. Enter someone else’s email address.") : null;
    case "failed_precondition":
      return L("Hermesh on that computer is too old, or the session has nothing to share yet. Update it and try again.");
    case "unavailable":
    case "deadline_exceeded":
      return L("That didn’t work. Check your network and the session’s computer, then try again.");
    case "not_found":
      return L("This share or request is no longer there.");
    default:
      return null;
  }
}

export function publishError(err: unknown, adding: boolean): Error {
  return mappedError(err, publishErrorText(err, adding));
}
