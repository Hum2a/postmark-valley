// Brotli-compresses builds/web/index.wasm to index.wasm.br and deletes the raw
// file, so every uploaded file is under Cloudflare's 25 MiB per-file limit.
// Uses Node's built-in zlib, so nothing extra needs installing.
// Run from the repo root after ./build.sh web:  node deploy/compress-wasm.mjs
import { readFileSync, writeFileSync, rmSync, statSync } from "node:fs";
import { brotliCompressSync, brotliDecompressSync, constants } from "node:zlib";

const src = "builds/web/index.wasm";
const dest = src + ".br";
const LIMIT = 25 * 1024 * 1024;
const mib = (n) => (n / 1024 / 1024).toFixed(1) + " MiB";

const raw = readFileSync(src);
const packed = brotliCompressSync(raw, {
  params: {
    [constants.BROTLI_PARAM_MODE]: constants.BROTLI_MODE_GENERIC,
    [constants.BROTLI_PARAM_QUALITY]: 11,
    [constants.BROTLI_PARAM_SIZE_HINT]: raw.length,
  },
});

if (!brotliDecompressSync(packed).equals(raw)) {
  throw new Error("Brotli round-trip check failed; not deploying.");
}
if (packed.length >= LIMIT) {
  throw new Error(dest + " is " + mib(packed.length) + ", still over the 25 MiB limit.");
}

writeFileSync(dest, packed);
rmSync(src);
console.log("index.wasm " + mib(raw.length) + " -> index.wasm.br " + mib(statSync(dest).size));
