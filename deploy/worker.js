// Cloudflare Worker for Postmark Valley's web build.
//
// Almost everything (index.html, index.js, index.pck, icons, and the files
// under /press/) is served straight from Workers Static Assets and never
// reaches this code.
//
// Two paths do reach this Worker. The game engine file, index.wasm, is about
// 38 MiB, which is over the 25 MiB per-file limit for Static Assets. So the deploy
// workflow brotli-compresses it to index.wasm.br (about 7 MiB) and removes the
// raw file. When the browser asks for /index.wasm, this Worker returns the
// compressed bytes with "Content-Encoding: br", and the browser unpacks them
// on the fly. encodeBody: "manual" tells Cloudflare the body is already
// compressed, so it is sent as-is instead of being compressed a second time.
//
// The press kit is a static file at press/index.html. This Worker does not
// handle /press or /press/. Asking assets for /press/index.html makes the
// default html_handling reply 307 Location: /press/, and run_worker_first on
// that path would fetch index.html again. That is a redirect loop. Assets
// serve /press/ as the file and redirect /press to /press/ once.

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (url.pathname === "/index.wasm" && (request.method === "GET" || request.method === "HEAD")) {
      const assetUrl = new URL("/index.wasm.br", url);
      const asset = await env.ASSETS.fetch(new Request(assetUrl, request));

      if (asset.status === 304) {
        return new Response(null, { status: 304, headers: asset.headers });
      }
      if (!asset.ok) {
        return new Response("index.wasm.br is missing from this deploy.", { status: 404 });
      }

      const headers = new Headers();
      headers.set("Content-Type", "application/wasm");
      headers.set("Content-Encoding", "br");
      headers.set("Vary", "Accept-Encoding");
      for (const name of ["ETag", "Last-Modified", "Cache-Control"]) {
        const value = asset.headers.get(name);
        if (value) headers.set(name, value);
      }

      return new Response(request.method === "HEAD" ? null : asset.body, {
        status: 200,
        headers,
        encodeBody: "manual",
      });
    }

    // Anything else that reaches the Worker goes to the static files.
    // /press and /press/ are not rewritten here. See the note at the top.
    return env.ASSETS.fetch(request);
  },
};
