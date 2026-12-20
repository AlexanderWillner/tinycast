// Checks that relative Markdown links resolve to files or directories in the repository.
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";

const root = process.cwd();
const files = execFileSync(
  "git",
  ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.md"],
  { cwd: root, encoding: "utf8" },
)
  .split("\0")
  .filter(Boolean)
  .map((path) => join(root, path));

function stripCode(text) {
  // Keep newlines so reported line numbers match the original file.
  const blank = (match) => match.replace(/[^\n]/g, "");
  return text
    .replace(/```[\s\S]*?```/g, blank)
    .replace(/~~~[\s\S]*?~~~/g, blank)
    .replace(/<!--[\s\S]*?-->/g, blank)
    .replace(/`[^`\n]*`/g, "");
}

let broken = 0;
let checked = 0;
const seen = new Set();

function checkTarget(file, lineNumber, raw) {
  let target = raw.trim();
  if (target.startsWith("<") && target.includes(">")) {
    target = target.slice(1, target.indexOf(">"));
  } else {
    target = target.split(/\s+/)[0];
  }
  if (!target || target.startsWith("#")) return;
  if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(target)) return;
  if (target.includes("$") || target.includes("{") || target.includes("}")) return;
  target = target.split("#")[0].split("?")[0];
  if (!target) return;
  try {
    target = decodeURIComponent(target);
  } catch {
    // Leave malformed percent-encoding as-is; the existence check reports it.
  }
  const key = `${file}:${lineNumber}:${target}`;
  if (seen.has(key)) return;
  seen.add(key);
  checked += 1;
  const resolved = target.startsWith("/") ? resolve(root, target.slice(1)) : resolve(dirname(file), target);
  if (!existsSync(resolved)) {
    broken += 1;
    console.error(`✗ broken link in ${file.slice(root.length + 1)}:${lineNumber}: ${target}`);
  }
}

for (const file of files) {
  const text = stripCode(readFileSync(file, "utf8"));
  const lines = text.split("\n");
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    for (const match of line.matchAll(/!?\[[^\]]*\]\(([^)]+)\)/g)) {
      checkTarget(file, i + 1, match[1]);
    }
    const definition = line.match(/^\s*\[[^\]]+\]:\s*(\S+)/);
    if (definition) checkTarget(file, i + 1, definition[1]);
  }
}

if (broken > 0) {
  console.error(`✗ ${broken} broken link(s) across ${files.length} Markdown files`);
  process.exit(1);
}
console.log(`✓ ${checked} relative Markdown link(s) resolve across ${files.length} files`);
