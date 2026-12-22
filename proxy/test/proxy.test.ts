import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import worker, { type Env } from "../src/index.ts";

const realFetch = globalThis.fetch;
afterEach(() => { globalThis.fetch = realFetch; });

let calls: URL[] = [];
function mock(answer: (url: URL) => unknown) {
  calls = [];
  globalThis.fetch = (async (input: URL) => {
    const url = new URL(input);
    calls.push(url);
    const body = answer(url);
    return body instanceof Response ? body : Response.json(body);
  }) as typeof fetch;
}

function env(extra: Partial<Env> = {}): Env {
  const store = new Map<string, string>();
  return {
    LASTFM_API_KEY: "test-key",
    CACHE: { get: async (key) => store.get(key) ?? null, put: async (key, value) => void store.set(key, value) },
    ...extra,
  };
}

const get = (path: string, e: Env, headers: Record<string, string> = { "X-Hints-Client": "ios" }) =>
  worker.fetch(new Request(`https://proxy.test${path}`, { headers }), e);

const lastfm = (url: URL) => {
  const artist = url.searchParams.get("artist");
  switch (url.searchParams.get("method")) {
    case "artist.getSimilar": return { similarartists: { artist: [{ name: "Alvvays", match: "0.9" }] } };
    case "artist.getInfo": return { artist: { name: artist, stats: { listeners: "12000" }, tags: { tag: [{ name: "Seen Live" }, { name: "Dream Pop" }] } } };
    case "artist.getTopTracks": return { toptracks: { track: { name: `${artist} song` } } };
    case "tag.getTopArtists": return { topartists: { artist: [0, 1, 2, 3, 4, 5, 6].map((n) => ({ name: `${url.searchParams.get("tag")} ${n}` })) } };
  }
  throw new Error(`unexpected ${url}`);
};

test("rejects requests without the client header", async () => {
  assert.equal((await get("/v1/daily", env(), {})).status, 403);
});

test("similar artists are parsed, then served from the cache", async () => {
  mock(lastfm);
  const e = env();
  assert.deepEqual(await (await get("/v1/similar?artist=Beach%20House", e)).json(), [{ name: "Alvvays", match: 0.9 }]);
  const second = await get("/v1/similar?artist=beach%20%20house", e);
  assert.equal(second.headers.get("X-Cache"), "hit");
  assert.equal(calls.length, 1);
});

test("artist info drops noise tags and accepts a single track", async () => {
  mock(lastfm);
  assert.deepEqual(await (await get("/v1/artist?artist=Slowdive", env())).json(),
    { name: "Slowdive", listeners: 12000, tags: ["dream pop"], topTracks: ["Slowdive song"] });
});

test("last.fm errors keep their meaning and are not cached", async () => {
  mock(() => ({ error: 6, message: "not found" }));
  const e = env();
  assert.equal((await get("/v1/tag?tag=zzz", e)).status, 404);
  mock(lastfm);
  assert.equal((await get("/v1/tag?tag=zzz", e)).status, 200);
});

test("failures never show the API key", async () => {
  globalThis.fetch = (async (url: URL) => { throw new Error(`failed ${url}`); }) as typeof fetch;
  const response = await get("/v1/similar?artist=x", env());
  assert.equal(response.status, 502);
  assert.doesNotMatch(await response.text(), /test-key/);
});

test("answers even when the cache refuses writes", async () => {
  mock(lastfm);
  const e = env({ CACHE: { get: async () => null, put: async () => { throw new Error("quota"); } } });
  assert.equal((await get("/v1/similar?artist=x", e)).status, 200);
});

test("limits by IP", async () => {
  assert.equal((await get("/v1/daily", env({ LIMITER: { limit: async () => ({ success: false }) } }))).status, 429);
});

test("links are trimmed, and only Apple addresses are looked up", async () => {
  mock(() => ({ pageUrl: "https://song.link/x", linksByPlatform: { spotify: { url: "https://open.spotify.com/track/1" } } }));
  const apple = encodeURIComponent("https://music.apple.com/us/song/1");
  const e = env({ ODESLI_API_KEY: "odesli-key" });
  assert.deepEqual(await (await get(`/v1/links?url=${apple}`, e)).json(),
    { page: "https://song.link/x", appleMusic: null, youtubeMusic: null, spotify: "https://open.spotify.com/track/1" });
  assert.equal((await get(`/v1/links?url=${encodeURIComponent("https://evil.test/?music.apple.com")}`, e)).status, 400);
  assert.equal((await get(`/v1/links?url=${apple}`, env())).status, 503, "no key, no call");
});

test("daily: 8 rounds, the same for everyone, answers among the options", async () => {
  mock(lastfm);
  const first = await (await get("/v1/daily", env())).json() as any;
  assert.ok(calls.length <= 50, `${calls.length} requests`);
  assert.deepEqual(first, await (await get("/v1/daily", env())).json());
  assert.equal(new Set(first.rounds.map((round: any) => round.genre)).size, 8);
  for (const round of first.rounds) {
    assert.equal(new Set(round.genreOptions).size, 4);
    assert.ok(round.genreOptions.includes(round.genre));
    assert.ok(round.decadeOffset >= 0 && round.decadeOffset < 4);
    assert.equal(round.songs.length, 2);
  }
});

test("daily: an incomplete list is an error, and isn't cached", async () => {
  let failed = false;
  mock((url) => {
    if (failed) return lastfm(url);
    failed = true;
    return new Response("", { status: 500 });
  });
  const e = env();
  assert.equal((await get("/v1/daily", e)).status, 503);
  assert.equal((await get("/v1/daily", e)).status, 200);
});
