import { pathToFileURL } from "node:url";
import { bootConfig, createHarness } from "./test.mjs";

// The extension-runtime fixes ported from sermelipharo/tinycast-space and Redcast.
export async function runForkFixtures(check) {
  const startHarness = ({ stubs = {} } = {}) => {
    const harness = createHarness({ stubs });
    harness.boot(bootConfig());
    harness.start(
      "fork",
      "globalThis.probe = { require }; module.exports.default = () => {};",
      "/fork.js",
      "/",
      "no-view",
      {},
    );
    return harness;
  };
  const requests = [];
  const harness = startHarness({
    stubs: {
      "fetch.request": async ([spec]) => {
        requests.push(spec);
        await new Promise((resolve) => setTimeout(resolve, 10));
        return {
          status: 200,
          statusText: "OK",
          headers: { "x-reply": "yes" },
          url: spec.url,
          bodyBase64: Buffer.from("pong").toString("base64"),
        };
      },
    },
  });
  const evaluate = (expression) => {
    try {
      return harness.call(`(() => { const { require } = probe; return ${expression}; })()`);
    } catch (error) {
      return String(error);
    }
  };

  try {
    const query = evaluate(
      'require("querystring").stringify({ a: undefined, b: null, c: NaN, d: 1, e: [true, undefined] })',
    );
    check("querystring.stringify coerces like Node", query === "a=&b=&c=&d=1&e=true&e=", query);

    const blobs = evaluate(`[
      require("buffer").Blob === globalThis.Blob, require("node:buffer").File === globalThis.File,
      new (class extends require("buffer").Blob {})(["hi"]).size,
    ].join()`);
    check("buffer re-exports Blob and File, and Blob subclasses", blobs === "true,true,2", blobs);

    harness.call(`globalThis.dispatchUndici = (options, abortWhen) => new Promise((resolve) => {
      const events = [];
      globalThis[Symbol.for("undici.globalDispatcher.1")].dispatch(options, {
        onConnect(abort) {
          events.push("connect");
          if (abortWhen === "connect") abort();
          if (abortWhen === "flight") setTimeout(() => abort(), 3);
        },
        onHeaders(status, raw) { events.push(\`headers \${status} \${raw.map(String).join("=")}\`); },
        onData(chunk) { events.push(\`data \${chunk.toString()}\`); },
        onComplete() { events.push("complete"); resolve(events.join("|")); },
        onError(error) { events.push(\`error \${error.name}\`); resolve(events.join("|")); },
      });
    })`);
    const post = {
      origin: "https://x.test",
      path: "/p?q=1",
      method: "POST",
      headers: { a: "1" },
      body: "hi",
    };
    const replayed = await harness.call(`dispatchUndici(${JSON.stringify(post)})`);
    const [sent] = requests;
    check(
      "undici's global dispatcher sends through the fetch bridge",
      sent?.url === "https://x.test/p?q=1" &&
        sent.method === "POST" &&
        sent.headers.a === "1" &&
        Buffer.from(sent.bodyBase64, "base64").toString() === "hi",
      JSON.stringify(sent),
    );
    check(
      "undici's handler sees headers, data and completion in order",
      replayed === "connect|headers 200 x-reply=yes|data pong|complete",
      replayed,
    );
    const refused = await harness.call(`dispatchUndici(${JSON.stringify(post)}, "connect")`);
    check(
      "an abort on connect sends nothing and reports one error",
      refused === "connect|error AbortError" && requests.length === 1,
      `${refused} ${requests.length}`,
    );
    const cancelled = await harness.call(`dispatchUndici(${JSON.stringify(post)}, "flight")`);
    await new Promise((resolve) => setTimeout(resolve, 30));
    check(
      "an abort in flight delivers no response",
      cancelled === "connect|error AbortError" && requests.length === 2,
      `${cancelled} ${requests.length}`,
    );
    check(
      "an abort in flight cancels the host fetch",
      harness.state.cancelled.length === 1,
      JSON.stringify(harness.state.cancelled),
    );

    const queried = await harness.call(`(() => new Promise((resolve) => {
      globalThis[Symbol.for("undici.globalDispatcher.1")].dispatch({
        origin: "https://x.test",
        path: "/search?existing=1",
        query: { q: "needle", tag: ["a", "b"] },
        method: "GET",
      }, {
        onComplete() { resolve("complete"); },
        onError(error) { resolve(\`error \${error.name}\`); },
      });
    }))()`);
    const queryRequest = requests.at(-1);
    check(
      "undici dispatch appends options.query to the request URL",
      queried === "complete" && queryRequest?.url === "https://x.test/search?existing=1&q=needle&tag=a&tag=b",
      `${queried} ${JSON.stringify(queryRequest?.url)}`,
    );

    const abortedOnData = await harness.call(`(() => new Promise((resolve) => {
      const events = [];
      let abort = () => {};
      globalThis[Symbol.for("undici.globalDispatcher.1")].dispatch({
        origin: "https://x.test",
        path: "/p",
        method: "GET",
      }, {
        onConnect(callback) { abort = callback; events.push("connect"); },
        onHeaders() { events.push("headers"); },
        onData() { events.push("data"); abort(); },
        onComplete() { events.push("complete"); resolve(events.join("|")); },
        onError(error) { events.push(\`error \${error.name}\`); resolve(events.join("|")); },
      });
    }))()`);
    check(
      "aborting in onData never completes the dispatch",
      abortedOnData === "connect|headers|data|error AbortError",
      abortedOnData,
    );

    const probes = evaluate(`(() => {
      const { Readable, isDisturbed, isErrored } = require("stream");
      const readable = new Readable({ read() {} });
      readable.push("x");
      const before = isDisturbed(readable);
      readable.read();
      readable.destroy(new Error("gone"));
      return [before, isDisturbed(readable), isErrored(readable)].join();
    })()`);
    check("stream answers undici's state probes", probes === "false,true,true", probes);
    const writableProbe = evaluate(`(() => {
      const { Writable, isErrored } = require("stream");
      const writable = new Writable({ write(_chunk, _encoding, callback) { callback(); } });
      writable.destroy(new Error("gone"));
      return isErrored(writable);
    })()`);
    check("a destroyed writable reports its error", writableProbe === true, String(writableProbe));
  } finally {
    harness.stop("fork");
  }

  for (const method of ["close", "destroy"]) {
    const lifecycle = startHarness({
      stubs: {
        "fetch.request": async ([spec]) => {
          await new Promise((resolve) => setTimeout(resolve, 40));
          return {
            status: 200,
            statusText: "OK",
            headers: {},
            url: spec.url,
            bodyBase64: Buffer.from("pong").toString("base64"),
          };
        },
      },
    });
    try {
      const result = await lifecycle.call(method === "close"
        ? `(() => new Promise((resolve) => {
        const dispatcher = globalThis[Symbol.for("undici.globalDispatcher.1")];
        const events = [];
        const first = new Promise((done) => dispatcher.dispatch({
          origin: "https://x.test", path: "/slow", method: "GET",
        }, {
          onHeaders() { events.push("first-headers"); },
          onData() { events.push("first-data"); },
          onComplete() { events.push("first-complete"); done(); },
          onError(error) { events.push("first-error " + error.name); done(); },
        }));
        const closed = dispatcher.close().then(() => events.push("closed"));
        const accepted = dispatcher.dispatch({
          origin: "https://x.test", path: "/rejected", method: "GET",
        }, {
          onHeaders() { events.push("second-headers"); },
          onData() { events.push("second-data"); },
          onComplete() { events.push("second-complete"); },
          onError(error) { events.push("second-error " + error.name); },
        });
        Promise.all([first, closed]).then(() => new Promise((done) => setTimeout(done, 0)))
          .then(() => resolve({ events, accepted }));
      }))()`
        : `(() => new Promise((resolve) => {
        const dispatcher = globalThis[Symbol.for("undici.globalDispatcher.1")];
        const events = [];
        const pending = new Promise((done) => dispatcher.dispatch({
          origin: "https://x.test", path: "/slow-destroy", method: "GET",
        }, {
          onHeaders() { events.push("headers"); },
          onData() { events.push("data"); },
          onComplete() { events.push("complete"); done(); },
          onError(error) { events.push("error " + error.name); done(); },
        }));
        const destroyed = dispatcher.destroy(new Error("stop")).then(() => events.push("destroyed"));
        const accepted = dispatcher.dispatch({
          origin: "https://x.test", path: "/rejected", method: "GET",
        }, {
          onComplete() { events.push("second-complete"); },
          onError(error) { events.push("second-error " + error.name); },
        });
        Promise.all([pending, destroyed]).then(() => new Promise((done) => setTimeout(done, 0)))
          .then(() => resolve({ events, accepted }));
      }))()`);
      if (method === "close") {
        const events = result?.events ?? [];
        check(
          "close waits for active work and reports completion",
          events.includes("first-complete") && events.includes("closed")
            && events.indexOf("closed") > events.indexOf("first-complete"),
          JSON.stringify(result),
        );
        check(
          "close stops accepting new dispatches",
          result?.accepted === false && events.includes("second-error AbortError")
            && !events.includes("second-complete") && !events.includes("second-data"),
          JSON.stringify(result),
        );
      } else {
        const events = result?.events ?? [];
        check(
          "destroy aborts pending work before resolving",
          events.includes("error AbortError") && events.at(-1) === "destroyed"
            && !events.includes("complete") && !events.includes("headers") && !events.includes("data"),
          JSON.stringify(result),
        );
        check(
          "destroy stops accepting new dispatches",
          result?.accepted === false && events.includes("second-error AbortError")
            && !events.includes("second-complete"),
          JSON.stringify(result),
        );
      }
    } finally {
      lifecycle.stop("fork");
    }
  }
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  let failures = 0;
  await runForkFixtures((label, condition, detail) => {
    console.log(`${condition ? "✓" : "✗"} ${label}${condition ? "" : ` - ${detail}`}`);
    if (!condition) failures++;
  });
  process.exitCode = failures ? 1 : 0;
}
