# Online accounts

Inkbound accounts are a username + password. While logged in, the meta
profile (unlocks, Lumens, character levels, achievements, stats) syncs
between devices. Runs in progress stay on the device they were started on.

## How it works

- `server/worker.js` is a small Cloudflare Worker with one KV namespace.
  - Passwords are stored only as salted PBKDF2-SHA256 hashes (100k iterations).
  - Logging in returns a random 256-bit session token. Tokens expire after 180 days.
  - Failed logins are rate-limited: 10 per 15 minutes per username.
  - Every save upload names the revision it was based on. If two devices changed, the
    server answers `409`, and the game asks the player which copy to keep.
- `scripts/autoload/online.gd` is the game client. It reads the server address from
  `data/online.json`. An empty address turns accounts off.
- Run `node server/test.mjs` to test the server (no dependencies needed).

## Turning it on (one time)

1. Create a free Cloudflare account.
2. Open **Workers & Pages** once and choose a `workers.dev` subdomain.
3. Create an API token (My Profile → API Tokens → Create Token → Custom token) with:
   - Account → Workers Scripts → Edit
   - Account → Workers KV Storage → Edit
4. In the GitHub repo, open Settings → Secrets and variables → Actions and add:
   - `CLOUDFLARE_API_TOKEN`: the token from step 3.
   - `CLOUDFLARE_ACCOUNT_ID`: shown on the Workers & Pages overview page.
5. Run the **Deploy account server** workflow from the Actions tab.

The workflow then does the rest:

- deploys the server
- creates the storage
- writes the server address into `data/online.json`
- starts a new release, so the next builds have accounts switched on
