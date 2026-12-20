// The press-kit loop: Workers static assets, with the default
// html_handling of auto-trailing-slash, answer a fetch of /press/index.html
// with 307 Location: /press/. If the Worker does that fetch while it is also
// the handler for /press/, the browser never gets the page.
// Run from the repo root: node --test deploy/worker.test.mjs

import assert from "node:assert/strict";
import test from "node:test";
import worker from "./worker.js";

const origin = "https://postmark.humza.website";

function assets() {
  const fetched = [];
  const env = {
    ASSETS: {
      async fetch(request) {
        const url = new URL(request.url);
        fetched.push(url.pathname);
        if (url.pathname === "/press/index.html") {
          return new Response(null, {
            status: 307,
            headers: { location: "/press/" },
          });
        }
        if (url.pathname === "/press/") {
          return new Response("<title>Postmark Valley — press kit</title>", {
            status: 200,
            headers: { "content-type": "text/html; charset=utf-8" },
          });
        }
        if (url.pathname === "/press") {
          return new Response(null, {
            status: 307,
            headers: { location: "/press/" },
          });
        }
        return new Response("missing", { status: 404 });
      },
    },
  };
  return { env, fetched };
}

test("/press/ is the press kit and does not redirect to itself", async () => {
  const { env, fetched } = assets();
  const response = await worker.fetch(new Request(`${origin}/press/`), env);

  assert.equal(response.status, 200);
  assert.equal(response.headers.get("location"), null);
  assert.match(await response.text(), /press kit/);
  assert.deepEqual(fetched, ["/press/"]);
});

test("/press redirects once to /press/ and never asks for index.html", async () => {
  const { env, fetched } = assets();
  const response = await worker.fetch(new Request(`${origin}/press`), env);

  assert.equal(response.status, 307);
  assert.equal(response.headers.get("location"), "/press/");
  assert.ok(!fetched.includes("/press/index.html"));
  assert.deepEqual(fetched, ["/press"]);
});
