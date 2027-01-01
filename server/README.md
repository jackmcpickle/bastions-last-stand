# Online saves

A Cloudflare Worker that signs players in and keeps one save for each of them in Durable Objects. The game works the same without it.

## How it works

Every request goes through the Worker, which checks the session, limits the rate, and accepts only save codes.

| Request | What it does |
|---|---|
| `GET /v1/login` | Lists the logins that are set up |
| `GET /v1/login/{apple,google}/start` | Sends a browser to the login. It ends on a page with a one-time code. |
| `POST /v1/login/redeem` | Trades that code and the game's secret for a session |
| `POST /v1/login/game-center` | Signs in with GameKit's identity signature |
| `POST /v1/login/play-games` | Signs in with a Play Games server auth code |
| `GET`, `DELETE /v1/account` | Shows or deletes the account |
| `GET`, `PUT /v1/account/save` | Reads or stores the save |

A login request that already carries a session adds that login to the same account.

We store the opaque account id from each login, the save, and nothing else: no name, email or address.

### Two devices at once

A device sends the revision its progress grew from. If the stored one has moved on, the server answers `409` with the newer save, and the game asks the player which to keep.

Each player has their own Durable Object, which handles one save at a time. Of two devices that save at the same moment, one is accepted and the other is asked. Logins work the same way: one object for each login says whose it is, and one for each unfinished browser login holds its code for ten minutes.

Cloudflare can take an object back to any moment in the last 30 days ([point in time recovery](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/#pitr-point-in-time-recovery-api)). Nothing here calls it yet.

Storing a save takes two object requests and writes one row. The free plan allows 100,000 of each a day.

## Run it

```sh
cd server
pnpm install
printf 'SESSION_SECRET=anything\nGOOGLE_CLIENT_SECRET=\n' > .dev.vars
pnpm dev
```

Start a debug build of the game with `BASTION_API_URL=http://localhost:8787`. Apple does not accept localhost as a return address; Google does.

`mise exec -- scripts/verify server` runs every check.

## Deploy it

1. Pick the address, such as `https://api.example.com`. Put it in `PUBLIC_URL` in `wrangler.jsonc`, and add a `routes` entry for it with `"custom_domain": true`.
2. Fill in the settings of the logins you want, from the table below. An empty one stays off.
3. Run `pnpm wrangler secret put SESSION_SECRET` with a long random value, such as the output of `openssl rand -base64 48`. Changing it signs everyone out. Do the same for `GOOGLE_CLIENT_SECRET`.
4. Run `pnpm run deploy`. The first one creates the Durable Objects.
5. Put the address in `cloud/api_url` in `project.godot` and release the game.

| Login | Settings | Where they come from |
|---|---|---|
| Apple | `APPLE_SERVICES_ID` | A Services ID in the Apple Developer portal, with `{PUBLIC_URL}/v1/login/apple/callback` as its return URL |
| Google | `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | A web OAuth client in Google Cloud, with `{PUBLIC_URL}/v1/login/google/callback` as its redirect URI |
| Game Center | `APPLE_BUNDLE_ID` | The iOS app's bundle ID, with Game Center turned on |
| Play Games | `PLAY_GAMES_APP_ID`, and both Google settings | Play Console, with the same web client as its game server credential |

## Not done yet

- The game cannot use Game Center or Play Games until it has an iOS and an Android plugin for them. There is no Android build yet.
- Apple asks App Store apps to revoke Sign in with Apple when an account is deleted. That needs Apple's token endpoint and a private key, so add it before an App Store release.
