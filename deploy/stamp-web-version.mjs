// Writes a version stamp into the web build.
//
// Godot's web export does not put the project version on the page by itself.
// This adds two plain files a browser (and the deploy smoke test) can read:
//   builds/web/version.json
//   a <meta name="postmark-valley-version"> tag in builds/web/index.html
//
// The stamp looks like "0.3.0+abc1234": the version from project.godot
// (or "unset" if that line is missing) plus the git commit.
// Run from the repo root after ./build.sh web:
//   node deploy/stamp-web-version.mjs
import { execSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";

const htmlPath = "builds/web/index.html";
const jsonPath = "builds/web/version.json";

function projectVersion() {
  const text = readFileSync("project.godot", "utf8");
  const match = text.match(/^config\/version="([^"]*)"/m);
  return match ? match[1].trim() : "";
}

function gitCommit() {
  try {
    return execSync("git rev-parse --short=12 HEAD", {
      encoding: "utf8",
      stdio: ["ignore", "pipe", "ignore"],
    }).trim();
  } catch {
    return "";
  }
}

function safeToken(value, label) {
  if (value === "") return "";
  if (!/^[A-Za-z0-9._+-]+$/.test(value)) {
    throw new Error(label + " has characters that cannot go in the version stamp: " + value);
  }
  return value;
}

const version = safeToken(projectVersion(), "project.godot config/version") || "unset";
const commit = safeToken(gitCommit(), "git commit") || "unknown";
const stamp = version + "+" + commit;

let html = readFileSync(htmlPath, "utf8");
const meta = '<meta name="postmark-valley-version" content="' + stamp + '">';
if (html.includes('name="postmark-valley-version"')) {
  html = html.replace(/<meta name="postmark-valley-version" content="[^"]*">/, meta);
} else if (html.includes("</head>")) {
  html = html.replace("</head>", "\t\t" + meta + "\n\t</head>");
} else {
  throw new Error("index.html has no </head>, so the version stamp was not written.");
}
writeFileSync(htmlPath, html);

const payload = {
  name: "Postmark Valley",
  version,
  commit,
  stamp,
};
writeFileSync(jsonPath, JSON.stringify(payload, null, 2) + "\n");
console.log("Web version stamp: " + stamp);
