import { getJSON, HttpError } from "./http.ts";

const allowed = new Set(["music.apple.com", "itunes.apple.com", "geo.music.apple.com"]);

export async function links(song: string, key?: string) {
  let parsed: URL;
  try {
    parsed = new URL(song);
  } catch {
    throw new HttpError(400, "bad url");
  }
  if (parsed.protocol !== "https:" || !allowed.has(parsed.hostname)) throw new HttpError(400, "bad url");

  // Odesli closed its keyless access. Without a key the app opens a search instead.
  if (!key) throw new HttpError(503, "no Odesli key");

  const url = new URL("https://api.song.link/v1-alpha.1/links");
  url.search = new URLSearchParams({ url: song, songIfSingle: "true", key }).toString();
  const data = await getJSON(url);
  const on = (platform: string): string | null => data.linksByPlatform?.[platform]?.url ?? null;
  return { page: data.pageUrl ?? null, appleMusic: on("appleMusic"), youtubeMusic: on("youtubeMusic"), spotify: on("spotify") };
}
