import { HttpError } from "./http.ts";
import { artistInfo, topArtists } from "./lastfm.ts";

/** The mood never names the decade or the genre: those are the questions. */
export const genres = [
  { name: "Dream pop", tag: "dream pop", mood: "Hazy, floating, half asleep." },
  { name: "Soul", tag: "soul", mood: "Warm, close, full of feeling." },
  { name: "Synth-pop", tag: "synthpop", mood: "Bright, cold, made of neon." },
  { name: "Jazz", tag: "jazz", mood: "Smoky, loose, late at night." },
  { name: "Hip-hop", tag: "hip-hop", mood: "Confident, sharp, heavy on the beat." },
  { name: "Indie folk", tag: "indie folk", mood: "Quiet, woody, by a window." },
  { name: "Disco", tag: "disco", mood: "Glittering, sweaty, made to move." },
  { name: "Punk", tag: "punk", mood: "Fast, loud, out of patience." },
  { name: "Trip-hop", tag: "trip-hop", mood: "Slow, shadowy, a little uneasy." },
  { name: "Funk", tag: "funk", mood: "Tight, cheeky, all elbows." },
  { name: "Metal", tag: "metal", mood: "Massive, dark, no apologies." },
  { name: "House", tag: "house", mood: "Steady, glowing, 3 in the morning." },
  { name: "Country", tag: "country", mood: "Open roads and plain words." },
  { name: "Reggae", tag: "reggae", mood: "Sunlit, patient, easy on the shoulders." },
  { name: "Grunge", tag: "grunge", mood: "Rough, sullen, turned up anyway." },
  { name: "Bossa nova", tag: "bossa nova", mood: "Soft steps, sea air, no hurry." },
] as const;

/** Same day, same numbers: everyone gets the same set. */
export function random(seed: string): () => number {
  let state = 2_166_136_261;
  for (const char of seed) state = Math.imul(state ^ char.codePointAt(0)!, 16_777_619);
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4_294_967_296;
  };
}

function shuffle<T>(items: readonly T[], next: () => number): T[] {
  const result = [...items];
  for (let i = result.length - 1; i > 0; i--) {
    const j = Math.floor(next() * (i + 1));
    [result[i], result[j]] = [result[j]!, result[i]!];
  }
  return result;
}

type Genre = (typeof genres)[number];

async function round(genre: Genre, next: () => number, key: string) {
  // Every random number is drawn before the first request, so a failure can't change the other rounds.
  const order = shuffle([...Array(30).keys()], next);
  const track = next();
  const decadeOffset = Math.floor(next() * 4);
  const others = shuffle(genres.filter((other) => other !== genre), next).slice(0, 3);
  const genreOptions = shuffle([genre, ...others], next).map((option) => option.name);

  const names = await topArtists(genre.tag, key);
  const artists = order.filter((index) => index < names.length).slice(0, 2).map((index) => names[index]!);
  const infos = await Promise.all(artists.map((name) => artistInfo(name, key)));
  const songs = infos.flatMap((info) => {
    const title = info.topTracks[Math.floor(track * Math.min(3, info.topTracks.length))];
    return title ? [{ title, artist: info.name, tags: info.tags, listeners: info.listeners }] : [];
  });
  return { genre: genre.name, mood: genre.mood, genreOptions, decadeOffset, songs };
}

/**
 * The songs of the day, without years, covers or previews: Apple's search refuses Cloudflare's
 * servers (429), so the app looks them up. It plays the first 5 rounds it can find.
 * 8 rounds of 5 requests stay under the free plan's 50.
 */
export async function buildDaily(day: string, key: string) {
  const next = random(day);
  const picks = shuffle(genres, next).slice(0, 8).map((genre) => ({ genre, next: random(`${day} ${genre.name}`) }));
  const results = await Promise.allSettled(picks.map((pick) => round(pick.genre, pick.next, key)));
  const rounds = results.flatMap((result) => (result.status === "fulfilled" && result.value.songs.length ? [result.value] : []));
  // An incomplete list must not be cached: later people would get different songs.
  if (rounds.length < picks.length) throw new HttpError(503, "today's songs aren't ready");
  return { day, rounds };
}
