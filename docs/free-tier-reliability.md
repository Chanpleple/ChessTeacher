# Free-tier capacity verification

Do not load-test the production site without a defined traffic budget and explicit permission. Browser regression tests are not load tests. The local scheduler model below is an estimate, not a capacity claim.

## Staging plan
Use an isolated backend with synthetic accounts, no real player data, and a small bounded request budget. Increase concurrency in stages (10, 25, 50, 100), stopping before the provider quotas are reached or when error rate exceeds 1%, p95 move acknowledgement exceeds 1 second, or synchronization fails. Record actual concurrent WebSocket connections, messages, database CPU and query latency. Test disconnection, replay, duplicate submissions, and rating finalization. Do not bypass provider quotas or create accounts to evade limits.

## Architecture gate
Supabase remains the authority for legal moves, clocks, results and ratings. A future Cloudflare Durable Object room must authenticate both players, enforce membership, preserve durable state across reconnects and restarts, and verify idempotent finalization. Keep the existing transport until staging tests pass. Do not send access tokens through query strings or store them in logs. No billing changes.

## Hosting migration
Before making this repository private, verify a separate static host deployment, custom domain routing, authentication redirect URLs, and rollback. Browser-delivered JS remains publicly readable. Do not change visibility until the alternate site is confirmed.

## Feedback and tips
Use a guardian-managed project contact channel with moderation and no personal identifiers in submissions. No payment or email credentials in frontend assets. Current help page exports a draft and does not send email. Tips remain disabled.
