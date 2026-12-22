import { getJSON, HttpError } from "./http.ts";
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

export const decades = [1950, 1960, 1970, 1980, 1990, 2000, 2010, 2020];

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

/** 4 decades in a row, with the answer in a different place each time. */
export function decadeOptions(answer: number, next: () => number): number[] {
  const index = decades.indexOf(answer);
  const first = Math.max(0, Math.min(decades.length - 4, index - Math.floor(next() * 4)));
  return decades.slice(first, first + 4);
}

/** Reissues carry the wrong year, which would make the right guess wrong. */
const reissue = /remaster|deluxe|anniversary|greatest|best of|collection|essential|anthology|live|remix|edition|soundtrack|hits/i;
const simple = (text: string) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();

async function findSong(title: string, artist: string) {
  const url = new URL("https://itunes.apple.com/search");
  url.search = new URLSearchParams({ term: `${artist} ${title}`, entity: "song", limit: "15", country: "US" }).toString();
  const data = await getJSON(url);
  return (data.results as any[])
    .filter((song) => song.previewUrl && song.releaseDate && simple(song.artistName) === simple(artist))
    .filter((song) => simple(song.trackName).startsWith(simple(title)) && !reissue.test(`${song.trackName} ${song.collectionName}`))
    .sort((a, b) => String(a.releaseDate).localeCompare(String(b.releaseDate)))[0];
}

type Genre = (typeof genres)[number];

async function pick(genre: Genre, usedDecades: Set<number>, next: () => number, key: string) {
  // A free Worker may make 50 requests per call. This is at most 7 per genre.
  const artists = shuffle((await topArtists(genre.tag, key)).slice(0, 30), next).slice(0, 2);
  let spare = null;
  for (const name of artists) {
    try {
      const info = await artistInfo(name, key);
      const title = info.topTracks[Math.floor(next() * Math.min(3, info.topTracks.length))];
      const song = title ? await findSong(title, info.name) : undefined;
      if (!song) continue;
      const year = Number(String(song.releaseDate).slice(0, 4));
      const decade = Math.floor(year / 10) * 10;
      if (!decades.includes(decade)) continue;
      const found = { info, song, year, decade };
      if (!usedDecades.has(decade)) return found;
      spare ??= found;
    } catch {
      // This artist failed. The next one may not.
    }
  }
  return spare;
}

export async function buildDaily(day: string, key: string) {
  const next = random(day);
  const usedDecades = new Set<number>();
  const cards = [];
  for (const genre of shuffle(genres, next)) {
    if (cards.length === 5) break;
    let found;
    try {
      found = await pick(genre, usedDecades, next, key);
    } catch {
      continue;
    }
    if (!found) continue;
    usedDecades.add(found.decade);
    const others = shuffle(genres.filter((other) => other !== genre), next).slice(0, 3);
    cards.push({
      card: {
        id: String(found.song.trackId),
        title: found.song.trackName,
        artist: found.song.artistName,
        artistKey: simple(found.song.artistName).replace(/\s+/g, " ").trim(),
        album: found.song.collectionName ?? null,
        releaseYear: found.year,
        tags: found.info.tags,
        listeners: found.info.listeners,
        country: null,
        artworkURL: String(found.song.artworkUrl100).replace("100x100", "600x600"),
        previewURL: found.song.previewUrl,
        appleMusicURL: found.song.trackViewUrl,
        reasons: [],
        clues: [genre.mood],
        source: "daily",
      },
      mood: genre.mood,
      decade: found.decade,
      genre: genre.name,
      decadeOptions: decadeOptions(found.decade, next),
      genreOptions: shuffle([genre, ...others], next).map((option) => option.name),
    });
  }
  // A short set must not be cached for the whole day.
  if (cards.length < 5) throw new HttpError(503, "today's set isn't ready");
  return { day, cards };
}
