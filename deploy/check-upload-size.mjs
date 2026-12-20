// Fail the deploy if any file that would be uploaded as a static asset is
// over Cloudflare's 25 MiB per-file cap. Run after deploy/compress-wasm.mjs,
// from the repo root:
//   node deploy/check-upload-size.mjs builds/web
import { readdirSync, statSync } from "node:fs";
import { join } from "node:path";

const LIMIT = 25 * 1024 * 1024;
const root = process.argv[2] || "builds/web";

function walk(dir, out = []) {
  let entries;
  try {
    entries = readdirSync(dir);
  } catch (err) {
    console.error(
      `Deploy stopped: cannot read ${dir} (${err.code || err.message}). Nothing was uploaded.`
    );
    process.exit(1);
  }
  for (const name of entries) {
    const path = join(dir, name);
    const st = statSync(path);
    if (st.isDirectory()) walk(path, out);
    else if (st.isFile()) out.push({ path, size: st.size });
  }
  return out;
}

const mib = (n) => (n / 1024 / 1024).toFixed(2) + " MiB";
const files = walk(root);

if (files.length === 0) {
  console.error(`Deploy stopped: ${root} has no files to upload.`);
  process.exit(1);
}

let over = 0;
for (const file of files) {
  const mark = file.size >= LIMIT ? "OVER" : "ok  ";
  console.log(`${mark}  ${mib(file.size).padStart(10)}  ${file.path}`);
  if (file.size >= LIMIT) {
    console.error(
      `Deploy stopped: ${file.path} is ${mib(file.size)}. ` +
        `Cloudflare will not store a file of 25 MiB or larger, so nothing was uploaded.`
    );
    over += 1;
  }
}

if (over > 0) process.exit(1);
console.log(
  `Size check passed: ${files.length} file(s) in ${root}, each under 25 MiB.`
);
