import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import worker, { type Env } from "../src/index.ts";
import { decadeOptions, decades, random } from "../src/daily.ts";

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
  assert.deepEqual(await (await get(`/v1/links?url=${apple}`, env())).json(),
    { page: "https://song.link/x", appleMusic: null, youtubeMusic: null, spotify: "https://open.spotify.com/track/1" });
  assert.equal((await get(`/v1/links?url=${encodeURIComponent("https://evil.test/?music.apple.com")}`, env())).status, 400);
});

const itunes = (url: URL) => {
  const term = url.searchParams.get("term")!;
  const artist = term.slice(0, term.length / 2 - 2).trim(); // "<artist> <artist> song"
  const base = { trackId: term.length, trackName: `${artist} song`, artistName: artist, artworkUrl100: "https://a.test/100x100bb.jpg", previewUrl: "https://a.test/p.m4a", trackViewUrl: "https://music.apple.com/x" };
  return { results: [
    { ...base, collectionName: "Greatest Hits", releaseDate: "1961-01-01" },
    { ...base, collectionName: "Album", releaseDate: "1994-05-01" },
  ] };
};

test("daily: 5 cards, the same for everyone, answers among the options", async () => {
  mock((url) => (url.hostname === "itunes.apple.com" ? itunes(url) : lastfm(url)));
  const first = await (await get("/v1/daily", env())).json() as any;
  const second = await (await get("/v1/daily", env())).json();
  assert.deepEqual(first, second);
  assert.equal(first.cards.length, 5);
  assert.equal(new Set(first.cards.map((item: any) => item.genre)).size, 5);
  for (const item of first.cards) {
    assert.equal(item.decade, 1990, "reissues are skipped");
    assert.equal(item.decadeOptions.length, 4);
    assert.ok(item.decadeOptions.includes(item.decade));
    assert.equal(new Set(item.genreOptions).size, 4);
    assert.ok(item.genreOptions.includes(item.genre));
    assert.match(item.card.artworkURL, /600x600/);
  }
});

test("daily: a short set is an error, and isn't cached", async () => {
  mock((url) => (url.hostname === "itunes.apple.com" ? { results: [] } : lastfm(url)));
  assert.equal((await get("/v1/daily", env())).status, 503);
});

test("decade options always hold the answer", () => {
  const next = random("x");
  for (const decade of decades) for (let i = 0; i < 50; i++) {
    const options = decadeOptions(decade, next);
    assert.equal(options.length, 4);
    assert.ok(options.includes(decade));
  }
});
