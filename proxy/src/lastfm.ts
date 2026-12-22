import { getJSON, HttpError } from "./http.ts";

export interface ArtistInfo {
  name: string;
  listeners: number | null;
  tags: string[];
  topTracks: string[];
}

async function call(method: string, params: Record<string, string>, key: string): Promise<any> {
  const url = new URL("https://ws.audioscrobbler.com/2.0/");
  url.search = new URLSearchParams({ method, ...params, api_key: key, format: "json" }).toString();
  const data = await getJSON(url);
  // Last.fm reports errors with status 200. 6 means "no such artist or tag".
  if (data.error) throw new HttpError(data.error === 6 ? 404 : 502, data.error === 6 ? "not found" : "last.fm failed");
  return data;
}

/** Last.fm sends one item as an object and several as an array. */
function list(value: any): any[] {
  return value === undefined || value === null || value === "" ? [] : Array.isArray(value) ? value : [value];
}

export async function similarArtists(artist: string, key: string) {
  const data = await call("artist.getSimilar", { artist, limit: "50", autocorrect: "1" }, key);
  return list(data.similarartists?.artist).map((item) => ({ name: String(item.name), match: Number(item.match) || 0 }));
}

export async function topArtists(tag: string, key: string): Promise<string[]> {
  const data = await call("tag.getTopArtists", { tag, limit: "50" }, key);
  return list(data.topartists?.artist).map((item) => String(item.name));
}

/** People also tag artists with things that say nothing about the sound. */
const noise = /^(seen live|favou?rites?|all|under \d+.*|.*\d+ listeners.*|spotify|awesome|love|beautiful)$/;

export async function artistInfo(artist: string, key: string): Promise<ArtistInfo> {
  const [info, top] = await Promise.all([
    call("artist.getInfo", { artist, autocorrect: "1" }, key),
    call("artist.getTopTracks", { artist, limit: "10", autocorrect: "1" }, key),
  ]);
  return {
    name: String(info.artist?.name ?? artist),
    listeners: Number(info.artist?.stats?.listeners) || null,
    tags: list(info.artist?.tags?.tag)
      .map((tag) => String(tag.name).toLowerCase())
      .filter((tag) => !noise.test(tag))
      .slice(0, 5),
    topTracks: list(top.toptracks?.track).map((track) => String(track.name)),
  };
}
