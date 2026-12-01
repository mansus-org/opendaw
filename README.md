# opendaw

[openDAW](https://github.com/andremichelle/openDAW) served at https://opendaw.mansus.org through the mansus app platform. This repo holds only the deploy wrapper; the studio source is not copied here.

## License

openDAW is AGPL-3.0-or-later. The image is built from the unmodified upstream source at
[`d07b4141c0806395281e4d53fd76c2f5adcf3014`](https://github.com/andremichelle/openDAW/tree/d07b4141c0806395281e4d53fd76c2f5adcf3014)
(`UPSTREAM_SHA` in the `Dockerfile`). That is the complete corresponding source of what is served. The files in this repo (`Dockerfile`, `Caddyfile`, `.k3s/`, workflow) are the only additions.

## Build

`Dockerfile`, two stages:

1. `node:24-bookworm` + rustup stable and nightly (`rust-src`, `wasm32-unknown-unknown`) + binaryen `version_120`. Fetches upstream at `UPSTREAM_SHA`, runs `npm ci` and `npm run build`. Mirrors upstream's `.github/workflows/deploy.yml`.
2. `caddy:2-alpine`, runs as uid 65532, listens on 8080, serves `packages/app/studio/dist` with the `Caddyfile`.

Differences from upstream's workflow:

- `CI=true` is not set. Upstream sets it so Vite builds with base `/<env>/releases/<uuid>/` for its Apache release folders. Here the app is served from `/`.
- `scripts/fetch-sponsors.mjs` is skipped: it needs a GitHub token. The stats page shows no sponsors.
- `VITE_WCLAP_ORIGIN` is unset. Upstream points it at a second domain (`https://opendaw-plugins.studio`) so third-party WebCLAP plugin pages run on a different origin than the studio. Unset, plugin pages run on the studio origin and can reach its storage and session. Setting it needs a second host serving only `wclap-frame.html`, `wclap-sw.js` and `wclap/` with the isolation headers.
- Brotli: Vite's `vite-plugin-compression` writes the `.br` files during the build, no extra step.

## Bump upstream

1. Pick a commit on [andremichelle/openDAW](https://github.com/andremichelle/openDAW/commits/main).
2. Replace the SHA in `ARG UPSTREAM_SHA` in the `Dockerfile` and in this README.
3. Open a PR. The `preview` job builds the image. Merge to deploy.

## Server config

`Caddyfile` replaces upstream's Apache `.htaccess` files (`packages/app/studio/public/.htaccess` and `createRootHtaccess` in `deploy/run.ts`).

| Upstream | Caddyfile |
|---|---|
| `.br` served when `Accept-Encoding` has `br`, `Content-Encoding: br` | `file_server { precompressed br }` |
| `application/wasm` for `.wasm.br` | content type comes from the original `.wasm` name |
| `index.html`, `build-info.json` never cached | `@shell` handle; the SPA fallback gets the same headers |
| UUID-named `.js .css .ttf` cached for a year, immutable | `@immutable` handle (only if the file exists) |
| `X-Robots-Tag: noindex, nofollow` on `/join`, `/open-bundle` | `@noindex` header |
| SPA fallback to `index.html` for non-files | last `handle`: `rewrite * /index.html` |
| COOP `same-origin`, COEP `require-corp`, CORP `cross-origin` | site-level `header`, on every response including 404 |

Not carried over: the host routing for `opendaw.studio`, `dev.opendaw.studio` and `opendaw-plugins.studio`, the `/main|dev/releases/` folders, `extract.php`, and the CORS allow-list for upstream's domains.
