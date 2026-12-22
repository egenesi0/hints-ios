import { buildDaily } from "./daily.ts";
import { artistInfo, similarArtists, topArtists } from "./lastfm.ts";
import { links } from "./links.ts";
import { HttpError } from "./http.ts";

export interface Env {
  LASTFM_API_KEY: string;
  ODESLI_API_KEY?: string;
  CACHE: {
    get(key: string): Promise<string | null>;
    put(key: string, value: string, options: { expirationTtl: number }): Promise<void>;
  };
  LIMITER?: { limit(options: { key: string }): Promise<{ success: boolean }> };
}

const DAY = 86_400;

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    try {
      return await route(request, env);
    } catch (error) {
      if (error instanceof HttpError) return json({ error: error.message }, error.status);
      // The message could hold the upstream URL, and with it the API key.
      return json({ error: "upstream failed" }, 502);
    }
  },
};

async function route(request: Request, env: Env): Promise<Response> {
  if (request.method !== "GET") throw new HttpError(405, "GET only");
  if (!request.headers.get("X-Hints-Client")) throw new HttpError(403, "missing client header");

  const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
  if (env.LIMITER && !(await env.LIMITER.limit({ key: ip })).success) throw new HttpError(429, "slow down");

  const url = new URL(request.url);
  const key = env.LASTFM_API_KEY;
  switch (url.pathname) {
    case "/v1/similar": {
      const artist = param(url, "artist");
      return cached(env, `similar:${normal(artist)}`, 30 * DAY, () => similarArtists(artist, key));
    }
    case "/v1/artist": {
      const artist = param(url, "artist");
      return cached(env, `artist:${normal(artist)}`, 14 * DAY, () => artistInfo(artist, key));
    }
    case "/v1/tag": {
      const tag = param(url, "tag");
      return cached(env, `tag:${normal(tag)}`, 7 * DAY, () => topArtists(tag, key));
    }
    case "/v1/links": {
      const song = param(url, "url");
      return cached(env, `links:${song}`, 30 * DAY, () => links(song, env.ODESLI_API_KEY));
    }
    case "/v1/daily": {
      const day = new Date().toISOString().slice(0, 10);
      return cached(env, `daily:${day}`, 2 * DAY, () => buildDaily(day, key));
    }
    default:
      throw new HttpError(404, "not found");
  }
}

function param(url: URL, name: string): string {
  const value = url.searchParams.get(name)?.trim();
  if (!value || value.length > 300) throw new HttpError(400, `bad ${name}`);
  return value;
}

const normal = (text: string) => text.toLowerCase().replace(/\s+/g, " ");

async function cached(env: Env, key: string, ttl: number, load: () => Promise<unknown>): Promise<Response> {
  // KV keys are limited to 512 bytes, and non-Latin names take 3 bytes a letter.
  const id = new TextEncoder().encode(key).length > 500 ? `h:${await sha256(key)}` : key;
  const hit = await env.CACHE.get(id);
  if (hit !== null) return new Response(hit, { headers: { "Content-Type": "application/json", "X-Cache": "hit" } });
  const body = JSON.stringify(await load());
  // The free tier allows 1,000 KV writes a day. Past that, answer without caching.
  await env.CACHE.put(id, body, { expirationTtl: ttl }).catch(() => {});
  return new Response(body, { headers: { "Content-Type": "application/json", "X-Cache": "miss" } });
}

async function sha256(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function json(value: unknown, status: number): Response {
  return new Response(JSON.stringify(value), { status, headers: { "Content-Type": "application/json" } });
}
