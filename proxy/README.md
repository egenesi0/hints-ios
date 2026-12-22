# hints-proxy

A small Cloudflare Worker. It holds the Last.fm key, caches answers and builds the Daily Blind. It stores nothing about users.

| Endpoint | Answer | Cached |
| --- | --- | --- |
| `/v1/similar?artist=` | `[{ name, match }]` | 30 days |
| `/v1/artist?artist=` | `{ name, listeners, tags, topTracks }` | 14 days |
| `/v1/tag?tag=` | `[name]` | 7 days |
| `/v1/links?url=` | `{ page, appleMusic, youtubeMusic, spotify }` | 30 days |
| `/v1/daily` | today's songs and options, the same for everyone; the app looks the songs up in Apple's catalog | 2 days |

Every request needs the header `X-Hints-Client: ios`.

## Deploy

1. Get an API key at <https://www.last.fm/api/account/create>.
2. `npx wrangler@4 login`
3. `npx wrangler@4 kv namespace create CACHE`, then put the id in `wrangler.toml`.
4. `npx wrangler@4 secret put LASTFM_API_KEY`
5. `npm run deploy`, then save the address as the repository secret `HINTS_PROXY_URL`. The TestFlight workflow puts it in the app.

Optional: `ODESLI_API_KEY`, a secret like the one above, for exact song links. Odesli only gives keys on request (developers@song.link). Without one the app opens a search in the chosen service.

Tests need no install: `npm test` (Node 22.6 or newer).
