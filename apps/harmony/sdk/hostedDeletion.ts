/**
 * The only browser URL Delete Account may open: an HTTPS console origin from the
 * build's allowlist, normalized (lowercase scheme/host, no default :443, no path,
 * query, fragment or credentials) plus /account/delete. Mirrors iOS
 * HostedAccountDeletion.browserURL.
 */
export function hostedAccountDeletionBrowserUrl(consoleUrl: string, enabledOrigins: string): string {
  const raw = consoleUrl.trim();
  if (raw.length === 0) return "";
  let parsed: URL;
  try {
    parsed = new URL(raw);
  } catch {
    return "";
  }
  if (parsed.protocol !== "https:" || parsed.hostname.length === 0) return "";
  if (parsed.username.length > 0 || parsed.password.length > 0) return "";
  const port = parsed.port.length > 0 && parsed.port !== "443" ? `:${parsed.port}` : "";
  const origin = `https://${parsed.hostname.toLowerCase()}${port}`;
  const allowed = enabledOrigins.split(/\s+/).filter((item) => item.length > 0);
  if (!allowed.includes(origin)) return "";
  return `${origin}/account/delete`;
}
