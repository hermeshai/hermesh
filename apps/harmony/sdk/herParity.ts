// Pure helpers shared by the HarmonyOS views, SDK projection and Node regression tests.
// They mirror the corresponding iOS logic in HermeshHer / Hermesh views so both apps agree.

export interface HerFileCacheHost {
  fileExists(path: string): boolean;
  makeDirectory(path: string): void;
  copyFile(source: string, destination: string): boolean;
}

export interface HerChannelMessageDto {
  place: string;
  from: string;
  number: string;
  text: string;
  background: string;
}

const CHANNEL_HEADER_RE = /^\[([^\]\n]+?) ?· 来自 ([^\]\n]+) · 消息号 (m\d+)\]$/;
const CHANNEL_TALK_RE = /\n*<background>\n?([\s\S]*?)<\/background>\s*$/;

/** Parses a message a channel brought into who asked, where, the words and the group's talk before them. */
export function parseHerChannelMessage(text: string): HerChannelMessageDto | null {
  if (!text) return null;
  const nl = text.indexOf("\n");
  const first = nl >= 0 ? text.slice(0, nl) : text;
  const m = CHANNEL_HEADER_RE.exec(first);
  if (!m) return null;
  let rest = nl >= 0 ? text.slice(nl + 1) : "";
  let background = "";
  const b = CHANNEL_TALK_RE.exec(rest);
  if (b) {
    background = (b[1] ?? "").trim();
    rest = rest.slice(0, b.index);
  }
  rest = rest.replace(/\s+$/, "");
  return {
    place: m[1] ?? "",
    from: m[2] ?? "",
    number: m[3] ?? "",
    text: rest,
    background,
  };
}

const MARKDOWN_EXTENSIONS = new Set(["md", "markdown", "mdown", "mkd", "mkdn"]);
const OFFICE_EXTENSIONS = new Set(["docx", "pptx"]);
const WORKBOOK_EXTENSIONS = new Set(["xlsx", "xlsm"]);
const IMAGE_EXTENSIONS = new Set(["png", "jpg", "jpeg", "webp", "gif", "bmp"]);
const TEXT_EXTENSIONS = new Set([
  "txt", "text", "log", "json", "jsonc", "json5", "yaml", "yml", "toml",
  "ini", "cfg", "conf", "env", "prop", "properties", "xml", "xsl", "svg",
  "css", "scss", "sass", "less", "js", "mjs", "cjs", "jsx", "ts", "mts", "cts",
  "tsx", "py", "pyi", "rb", "php", "go", "rs", "java", "kt", "kts", "swift", "c", "h",
  "cc", "cpp", "cxx", "hpp", "hh", "cs", "fs", "vb", "scala", "clj", "ex", "exs", "erl",
  "hs", "lua", "pl", "pm", "r", "dart", "sql", "graphql", "gql", "proto", "sh", "bash",
  "zsh", "fish", "ps1", "bat", "cmd", "dockerfile", "makefile", "cmake", "gradle", "groovy",
  "vue", "svelte", "astro", "tex", "bib", "rst", "adoc", "org",
]);
const TEXT_BASE_NAMES = new Set([
  "dockerfile", "makefile", "gnumakefile", "procfile", "gemfile", "rakefile", "brewfile",
  "justfile", "cmakelists.txt", "readme", "license", "changelog",
]);

function baseNameOf(nameOrPath: string): string {
  const clean = nameOrPath.replace(/\\/g, "/");
  const slash = clean.lastIndexOf("/");
  return slash >= 0 ? clean.slice(slash + 1) : clean;
}

function extensionOf(name: string): string {
  const base = baseNameOf(name).toLowerCase();
  const dot = base.lastIndexOf(".");
  return dot > 0 && dot + 1 < base.length ? base.slice(dot + 1) : "";
}

/**
 * How a file preview should be routed, by extension whitelist: images, live Office documents,
 * live workbooks, Markdown, safe text/code, or the system preview for everything else (PDF,
 * archives and other binaries are never decoded as UTF-8 text).
 */
export function herFilePreviewKind(name: string, isImage: boolean = false): string {
  const base = baseNameOf(name).toLowerCase();
  const ext = extensionOf(name);
  if (isImage || IMAGE_EXTENSIONS.has(ext)) return "image";
  if (OFFICE_EXTENSIONS.has(ext)) return "office";
  if (WORKBOOK_EXTENSIONS.has(ext)) return "workbook";
  if (MARKDOWN_EXTENSIONS.has(ext)) return "markdown";
  if (TEXT_EXTENSIONS.has(ext) || TEXT_BASE_NAMES.has(base) || TEXT_BASE_NAMES.has(ext)) return "code";
  return "system";
}

/** The order web search sources take after moving `from` to `to`, as a list's onMove sees it. */
export function moveWebSearchSourceOrder(ids: readonly string[], from: number, to: number): string[] {
  const out = [...ids];
  if (!Number.isInteger(from) || !Number.isInteger(to) || from < 0 || from >= out.length || to < 0 || to > out.length) {
    return out;
  }
  const moving = out[from]!;
  const before = from < to ? 1 : 0;
  out.splice(from, 1);
  const target = Math.max(0, Math.min(out.length, to - before));
  out.splice(target, 0, moving);
  return out;
}

/** Where a file Her sent is kept by its content hash, mirroring iOS' Caches/Her Files/<machine>/<sha>/<name>. */
export function herCacheFilePath(cacheDir: string, machineId: string, sha256: string, name: string): string {
  const dir = cacheDir.replace(/\/+$/, "");
  const sha = sha256.trim().toLowerCase();
  if (!dir || !machineId || machineId.includes("/") || machineId.includes("\\")) return "";
  if (!/^[0-9a-f]{64}$/.test(sha)) return "";
  const safeName = baseNameOf(name) || "file";
  return `${dir}/Her Files/${machineId}/${sha}/${safeName}`;
}
