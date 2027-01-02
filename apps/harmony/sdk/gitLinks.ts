// Shared Git/GitHub delivery link helpers matching iOS SessionGitCapsule helpers.

function trimTrailingSlashes(raw: string): string {
  let out = raw.trim();
  while (out.endsWith("/")) out = out.slice(0, -1);
  return out;
}

/** A valid HTTPS URL string, or "" when the raw value is not an absolute https URL. */
export function gitHttpsUrl(raw: string): string {
  const s = raw.trim();
  if (!s.startsWith("https://")) return "";
  try {
    const u = new URL(s);
    if (!u.host) return "";
    return u.toString();
  } catch {
    return "";
  }
}

/** GitHub repository base URL from repoUrl (preferred) or a pull request URL. */
export function gitRepoBaseUrl(repoUrl: string, prUrl: string = ""): string {
  const direct = gitHttpsUrl(repoUrl);
  if (direct.length > 0) return trimTrailingSlashes(direct);
  const pr = gitHttpsUrl(prUrl);
  if (pr.length === 0) return "";
  try {
    const u = new URL(pr);
    const parts = u.pathname.split("/").filter((p) => p.length > 0);
    if (parts.length >= 4 && parts[2] === "pull") {
      return `https://${u.host}/${parts[0]}/${parts[1]}`;
    }
  } catch {
    // Invalid URL
  }
  return "";
}

/** Encode a branch/ref path segment by segment, keeping slashes. */
export function gitEncodeRefPath(ref: string): string {
  return ref
    .split("/")
    .map((part) => encodeURIComponent(part))
    .join("/");
}

export function gitOpenBranchUrl(
  repoUrl: string,
  prUrl: string,
  branch: string,
  gitState: string,
  prNumber: number,
  prState: string,
): string {
  const base = gitRepoBaseUrl(repoUrl, prUrl);
  if (base.length === 0 || branch.length === 0) return "";
  const st = prState.trim().toLowerCase();
  if (gitState === "pushed" || (prNumber > 0 && (st === "open" || st === "draft"))) {
    return `${base}/tree/${gitEncodeRefPath(branch)}`;
  }
  return "";
}

export function gitCompareUrl(
  repoUrl: string,
  prUrl: string,
  branch: string,
  gitState: string,
  activePrNumber: number,
): string {
  if (gitState !== "pushed" || activePrNumber > 0) return "";
  if (branch.length === 0 || branch === "main" || branch === "master") return "";
  const base = gitRepoBaseUrl(repoUrl, prUrl);
  if (base.length === 0) return "";
  return `${base}/compare/${gitEncodeRefPath(branch)}?expand=1`;
}

/** Resolve a relative HTML asset reference to a session file path. */
export function resolveRelativeSessionAssetPath(baseFilePath: string, reference: string): string {
  const ref = reference.trim();
  if (ref.length === 0) return "";
  if (
    ref.startsWith("#") ||
    ref.startsWith("//") ||
    /^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(ref)
  ) {
    return "";
  }
  const withoutSuffix = ref.split("#")[0]?.split("?")[0] ?? "";
  if (withoutSuffix.length === 0) return "";
  let decoded = withoutSuffix;
  try {
    decoded = decodeURIComponent(withoutSuffix);
  } catch {
    decoded = withoutSuffix;
  }
  if (decoded.startsWith("/")) return decoded.replace(/^\/+/, "");
  const slash = baseFilePath.lastIndexOf("/");
  const baseDir = slash >= 0 ? baseFilePath.slice(0, slash) : "";
  const segments = (baseDir.length > 0 ? `${baseDir}/${decoded}` : decoded).split("/");
  const out: string[] = [];
  for (const seg of segments) {
    if (seg.length === 0 || seg === ".") continue;
    if (seg === "..") {
      if (out.length === 0) return "";
      out.pop();
      continue;
    }
    out.push(seg);
  }
  return out.join("/");
}

/** Request pathname the sandboxed preview URL resolves for a relative reference. */
export function relativeAssetRequestPath(reference: string): string {
  try {
    return new URL(reference.trim(), "https://sandbox.invalid/preview").pathname;
  } catch {
    return "";
  }
}

/** Relative asset references found in HTML (src/href and CSS url()). */
export function referencedRelativeAssetPaths(html: string): string[] {
  const found: string[] = [];
  const attrRe = /(?:src|href)\s*=\s*["']([^"']+)["']/gi;
  let m: RegExpExecArray | null;
  while ((m = attrRe.exec(html)) !== null) {
    const ref = m[1] ?? "";
    if (resolveRelativeSessionAssetPath("index.html", ref) !== "" || ref.startsWith("/")) {
      const path = relativeAssetRequestPath(ref);
      if (path.length > 0 && path !== "/preview" && !found.includes(ref)) found.push(ref);
    }
  }
  const urlRe = /url\(\s*["']?([^"')]+)["']?\s*\)/gi;
  while ((m = urlRe.exec(html)) !== null) {
    const ref = m[1] ?? "";
    if (resolveRelativeSessionAssetPath("index.html", ref) !== "" || ref.startsWith("/")) {
      const path = relativeAssetRequestPath(ref);
      if (path.length > 0 && path !== "/preview" && !found.includes(ref)) found.push(ref);
    }
  }
  return found;
}

/** Whether an attached page refers to files beside it (a script, a style sheet, a picture by a relative address). */
export function refersToOwnFiles(html: string): boolean {
  const refs = [
    ...html.matchAll(/\b(?:src|href)\s*=\s*["']([^"']*)["']/gi),
    ...html.matchAll(/url\(\s*["']?([^"')]+)["']?\s*\)/gi),
  ].map((m) => (m[1] ?? "").trim());
  return refs.some((r) => r !== "" && !/^(?:[a-z][a-z0-9+.-]*:|\/\/|#)/i.test(r));
}

export function assetMimeType(path: string): string {
  const lower = path.toLowerCase();
  if (lower.endsWith(".css")) return "text/css";
  if (lower.endsWith(".js") || lower.endsWith(".mjs")) return "text/javascript";
  if (lower.endsWith(".png")) return "image/png";
  if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) return "image/jpeg";
  if (lower.endsWith(".gif")) return "image/gif";
  if (lower.endsWith(".webp")) return "image/webp";
  if (lower.endsWith(".svg")) return "image/svg+xml";
  if (lower.endsWith(".woff2")) return "font/woff2";
  if (lower.endsWith(".woff")) return "font/woff";
  if (lower.endsWith(".json")) return "application/json";
  if (lower.endsWith(".html") || lower.endsWith(".htm")) return "text/html";
  return "application/octet-stream";
}
