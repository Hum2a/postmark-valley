// Loads the web build in headless Chromium and fails unless Godot actually
// started. A file that merely returns HTTP 200 is not enough: the official
// Godot web page only removes the loading overlay (#status) after
// engine.startGame() succeeds, and the engine then prints "Godot Engine"
// in the browser console.
//
// Also checks the version stamp written by deploy/stamp-web-version.mjs.
//
// From the repo root:
//   node deploy/smoke-boot.mjs --dir builds/web
//   node deploy/smoke-boot.mjs --url https://postmark.humza.website
//
// Needs the playwright package and its Chromium build:
//   npm install --no-save --no-package-lock playwright@1.57.0
//   npx playwright install chromium
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { join, normalize, sep } from "node:path";

const TIMEOUT_MS = Number(process.env.SMOKE_TIMEOUT_MS || 120000);

function usage() {
  console.error("Usage: node deploy/smoke-boot.mjs --dir builds/web");
  console.error("       node deploy/smoke-boot.mjs --url https://example.invalid");
  process.exit(2);
}

function contentType(filePath) {
  const name = filePath.toLowerCase();
  if (name.endsWith(".html")) return "text/html; charset=utf-8";
  if (name.endsWith(".js")) return "text/javascript; charset=utf-8";
  if (name.endsWith(".wasm")) return "application/wasm";
  if (name.endsWith(".json")) return "application/json; charset=utf-8";
  if (name.endsWith(".png")) return "image/png";
  if (name.endsWith(".svg")) return "image/svg+xml";
  if (name.endsWith(".ico")) return "image/x-icon";
  if (name.endsWith(".pck")) return "application/octet-stream";
  if (name.endsWith(".webmanifest")) return "application/manifest+json";
  return "application/octet-stream";
}

function serveDir(rootDir) {
  const root = normalize(rootDir);
  const server = createServer(async (req, res) => {
    try {
      const url = new URL(req.url || "/", "http://127.0.0.1");
      let rel = decodeURIComponent(url.pathname);
      if (rel.endsWith("/")) rel += "index.html";
      const filePath = normalize(join(root, rel));
      if (filePath !== root && !filePath.startsWith(root + sep)) {
        res.writeHead(403);
        res.end("Forbidden");
        return;
      }
      const body = await readFile(filePath);
      res.writeHead(200, {
        "Content-Type": contentType(filePath),
        "Cache-Control": "no-store",
      });
      res.end(body);
    } catch (err) {
      res.writeHead(err && err.code === "ENOENT" ? 404 : 500);
      res.end(err && err.code === "ENOENT" ? "Not found" : "Server error");
    }
  });
  return new Promise((resolve) => {
    server.listen(0, "127.0.0.1", () => {
      const address = server.address();
      resolve({
        server,
        url: "http://127.0.0.1:" + address.port + "/",
      });
    });
  });
}

function parseArgs(argv) {
  const args = { dir: "", url: "" };
  for (let i = 0; i < argv.length; i++) {
    const token = argv[i];
    if (token === "--dir") args.dir = argv[++i] || "";
    else if (token === "--url") args.url = argv[++i] || "";
    else usage();
  }
  if ((args.dir && args.url) || (!args.dir && !args.url)) usage();
  return args;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  let server = null;
  let pageUrl = args.url;
  if (args.dir) {
    const served = await serveDir(args.dir);
    server = served.server;
    pageUrl = served.url;
    console.log("Serving " + args.dir + " at " + pageUrl);
  }

  const { chromium } = await import("playwright");
  const logs = [];
  const browser = await chromium.launch({
    headless: true,
    args: ["--use-angle=swiftshader", "--enable-webgl", "--ignore-gpu-blocklist"],
  });
  try {
    const page = await browser.newPage();
    page.on("console", (msg) => {
      logs.push(msg.type() + ": " + msg.text());
    });
    page.on("pageerror", (err) => {
      logs.push("pageerror: " + err.message);
    });

    const response = await page.goto(pageUrl, {
      waitUntil: "domcontentloaded",
      timeout: TIMEOUT_MS,
    });
    if (!response || response.status() !== 200) {
      throw new Error("Page did not return HTTP 200 (got " + (response ? response.status() : "no response") + ").");
    }

    const started = await page.waitForFunction(
      () => {
        const notice = document.getElementById("status-notice");
        if (notice) {
          const shown = getComputedStyle(notice).display !== "none";
          const text = (notice.textContent || "").trim();
          if (shown && text) return "fail:" + text;
        }
        const status = document.getElementById("status");
        const canvas = document.querySelector("canvas");
        if (!status && canvas && canvas.width > 0 && canvas.height > 0) return "ok";
        return "";
      },
      { timeout: TIMEOUT_MS, polling: 250 },
    );
    const result = await started.jsonValue();
    if (typeof result === "string" && result.startsWith("fail:")) {
      throw new Error("Godot showed a boot error:\n" + result.slice(5));
    }

    const engineLogged = logs.some((line) => line.includes("Godot Engine"));
    if (!engineLogged) {
      throw new Error("The loading screen went away, but the console never printed \"Godot Engine\".");
    }

    const stamp = await page.$eval('meta[name="postmark-valley-version"]', (el) => el.content).catch(() => "");
    if (!stamp) {
      throw new Error("The page loaded, but the postmark-valley-version stamp is missing.");
    }

    const versionUrl = new URL("version.json", pageUrl).href;
    const versionResponse = await page.request.get(versionUrl);
    if (!versionResponse.ok()) {
      throw new Error("version.json returned HTTP " + versionResponse.status() + ".");
    }
    const version = await versionResponse.json();
    if (!version || version.stamp !== stamp || !version.commit) {
      throw new Error("version.json does not match the page stamp (" + stamp + ").");
    }

    console.log("Boot check passed.");
    console.log("Version stamp: " + stamp);
    console.log("Canvas is up and the Godot engine printed its startup line.");
  } catch (err) {
    console.error("Boot check FAILED.");
    console.error(err && err.message ? err.message : err);
    if (logs.length) {
      console.error("--- browser console (last 40 lines) ---");
      for (const line of logs.slice(-40)) console.error(line);
    }
    process.exitCode = 1;
  } finally {
    await browser.close();
    if (server) await new Promise((resolve) => server.close(resolve));
  }
}

main();
