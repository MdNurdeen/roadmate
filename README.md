# RoadMate — redesign (new repository)

Whole-app design rebuild, approved by Noor on Dec 12, 2026.
Design list: [DESIGN.md](DESIGN.md) — how everything looks and works.

The current live app (`MdNurdeen/neardriver`) stays untouched while this
redesign is built and proven separately. Same engine: same Supabase
backend, accounts, presence, profiles, Terms, Cloudflare TURN calls and
push — no backend migration, no new secrets (public anon key only).

## Version

Redesign builds use their own series: r1, r2, **r3**, …
Version label beside the RoadMate name matches the build; service-worker
cache is `roadmate-design-rN`, isolated from the live app.

## Phases

- **Phase 0 — shell/auth (r1):** design tokens, header/bottom-tab/sheet
  primitives, login, 2-step register, Terms & Privacy + acceptance gate,
  refresh/update machinery.
- **Phase 1 — home/map/pin (r1):** Home layout, sleek 40px pin (lime
  circle, 1.5px ink outline, black car, YOU/name pill half-overlapping,
  online signal dot), GO LIVE / GO OFFLINE, bottom-tab states with
  lime-only travelling line, online sheet, drawer, locate-me,
  full-screen map, radius (2/5/10/15 km/All), drivers-near-you list and
  driver card.
- **Phase 2 — Offers + Alert shift (r2):** Offers sheet with clean cards
  (profile, name, help · offer, distance, note, Declined pill, full-width
  Accept/Decline row), live + alert-shift reachability, incoming offer
  alert with repeating sound/vibration and Accept/Decline/Ignore, silent
  decline that stays listed, push-tap routing that never reopens Offers
  on refresh, and the Alert shift section (dark timer card, depleting
  lime bar, six full-sentence points, turn on/off, pause 1 hour/resume,
  send test notification) on the same push backend. Accepting goes live
  and runs the secure accept RPC.
- **Phase 3 — Request + matched (r3):** two-step I need help (spacious
  help chips, General first, Other specify, note, small Call 911 inside
  the flow; spacious offer card with $10/$20/$30 and custom/0), Finding
  helper with red pin/avatar pulse and elapsed time, matched screen
  (driver card, vehicle/plate after match only, report/block), update
  offer repeatedly, cancel/resolve for either side, exact live location
  matched-only, OSRM road route with lime casing, turn-by-turn banner +
  steps + optional voice guidance and “You have arrived”, external
  Apple/Google Maps secondary, share-trip link + no-account viewer
  (grey dot when stale), rating once per request with pending-rating
  restore, and Help History (Helped / Got help) with read-only chat.
  Chat + voice call arrive in Phase 4, so that button says so plainly.
- Phase 4 — Chat and voice call.
- Phase 5 — Settings, profile, polish, accessibility pass.
- Phase 6 — Cutover decision (only on Noor's word, after phone proof).

Until their phase lands, Chat + call / App Settings say
plainly that they arrive in a later phase — no dead taps, nothing fake.

## Privacy (unchanged)

Exact location is shared only while GO LIVE, and after accepting, only
with the matched driver, only until the request ends. Presence stores
only the approximate area (rounded to about 500 metres). Offline and
alert-only drivers never appear as map pins. Vehicle plate is revealed
only after a match. Declining is silent.

## Run locally

Any static server, e.g. `python3 -m http.server` in this folder.
Login uses the real RoadMate accounts.
