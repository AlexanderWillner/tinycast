#!/usr/bin/env node
// XcodeGen names the root package folder after its checkout directory; pin it.
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const project = join(import.meta.dirname, "..", "Larchcast.xcodeproj", "project.pbxproj");
const name = "LarchcastWorkspace";
const id = "46D8A5A3E44D97480BCC1056";
const text = readFileSync(project, "utf8");
const root = text.match(
    /^([ \t]*)([0-9A-F]{24}) \/\* ([^*]+) \*\/ = \{isa = PBXFileReference; lastKnownFileType = folder; name = ([^;]+); path = \.; sourceTree = SOURCE_ROOT; \};$/m
);
if (!root) throw new Error(`${project}: root package folder reference not found`);
const [line, indent, oldID, oldComment] = root;
let updated = text.replace(
    line,
    `${indent}${id} /* ${name} */ = {isa = PBXFileReference; lastKnownFileType = folder; name = ${name}; path = .; sourceTree = SOURCE_ROOT; };`
);
updated = updated.replaceAll(`${oldID} /* ${oldComment} */`, `${id} /* ${name} */`);
const begin = "/* Begin PBXFileReference section */";
const end = "/* End PBXFileReference section */";
const start = updated.indexOf(begin) + begin.length;
const finish = updated.indexOf(end);
const lines = updated.slice(start, finish).split("\n").filter((candidate) => candidate !== line);
const stableLine = `${indent}${id} /* ${name} */ = {isa = PBXFileReference; lastKnownFileType = folder; name = ${name}; path = .; sourceTree = SOURCE_ROOT; };`;
const removed = lines.indexOf(stableLine);
if (removed !== -1) lines.splice(removed, 1);
let index = lines.findIndex((candidate) => {
    const match = candidate.match(/^\t\t([0-9A-F]{24}) /);
    return match && match[1] > id;
});
if (index === -1) index = lines.at(-1) === "" ? lines.length - 1 : lines.length;
lines.splice(index, 0, stableLine);
updated = updated.slice(0, start) + lines.join("\n") + updated.slice(finish);
if (updated.split(`${id} /* ${name} */`).length - 1 !== 2) {
    throw new Error(`${project}: expected two references to the root package folder`);
}
if (updated !== text) writeFileSync(project, updated);
