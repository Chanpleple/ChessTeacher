# ChessTeacher 7.0 release candidate
**Not deployed.** Do not merge this branch or apply database/v7-competitive.sql until the release checks below pass.

## Design
- One verified email/password account with nickname and self-assessed initial rating: 400/800/1200/1600. Email-link sign-in remains for existing accounts. Existing accounts automatically restore their own cloud profile; guest practice requires no account. First-time cloud import is explicitly confirmed. Legacy local profiles are retained and exportable.
- Public pools: bullet 1+1, blitz 3+2, rapid 10+5, classical 30+10. Private friends retain their original modes and rating history. Public pools use independent Glicko-2 ratings with RD and volatility; one match per rating period, tau .5, bounded 100–3000, 10-game provisional label. Starting skill initializes all four pools once. It is not the proprietary Chess.com formula, and ratings are not interchangeable with another service.
- Server-authoritative clocks and increments through the existing validated-move RPC and database trigger. Display time estimated from server snapshot plus half round trip; server decides flag fall. Polling, not a fully tested low-latency realtime implementation.
- Verified accounts only; generated opt-in leaderboard aliases, no public messaging, no public profile directory, no direct stranger rematch. Participant IDs remain available through existing participant-only room access; never expose email or account credentials. Blocking applies to public queues, not existing private friends or ongoing games. Private structured reports; one per room per reporter and at most ten per day. Reports do not automatically penalize players.
- Separate lifetime rating and quarterly UTC season points (win 1, draw .5); provisional players excluded. No automatic rating reset.
- Rated settlement skips fewer than eight half-moves and caps repeated rated pair results at three per UTC day. This is basic anti-farming, not a complete fair-play system.

## Completed checks
- Schema and SQL fixtures executed within explicit BEGIN/ROLLBACK against the current schema; rollback verified. No v7 tables or RPCs are installed in production.
- Assertions: rating numerical result, draw, guest/unverified denial, privileges, public room creation, clock/increment, participant snapshot, block, report deduplication, rating settlement once, no legacy double rating, rating history, initial skill cannot be changed after initialization, leaderboard query.
- Browser regression passed on commit 54cac0df14a1353d08a63beffbb68f9ce85e4bd4: guest board, account form tabs, skill selector, guest multiplayer gate, existing training, profile, Studio. This is not a two-account authenticated end-to-end test.
- Inline JS parsed; multiplayer static element IDs checked.

## Release gate (not yet satisfied)
- Run full SQL suite against isolated staging database, plus concurrent search/cancel, reconnect, cross-queue races, blocked-player bypass, flag-fall, insufficient mating material on timeout, early resignation/abuse, long games and report rate-limit tests. Existing flag function does not distinguish insufficient mating material on timeout. Review legacy private APIs for concurrent room creation.
- Test real verified signup email, password reset, MFA, existing-account restore, local-data import, cross-device sync conflicts, account deletion, and distinct two-account matches for each time control. Test mobile and latency/jitter; bullet polling may be inadequate.
- Confirm Supabase site URL/allowed redirects for chessteacher.top and Worker CORS. Confirm new deployment on custom domain. No production credentials in browser or repository.
- Review security advisors and policies, privacy/legal operator details, new data retention and moderation procedures. Ensure a responsible operator is available to handle reports; do not enable public matchmaking before safeguards and policies are ready.
- Apply reviewed migration only after staging success, then merge and verify deployment. Keep a rollback/disable plan for public queues. Do not remove old local progress or legacy ratings.
