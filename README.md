# RoadMate — redesign (new repository)

Whole-app design rebuild, approved by Noor on Dec 12, 2026.
Design list: [DESIGN.md](DESIGN.md) — how everything looks and works.

The current live app (`MdNurdeen/neardriver`) stays untouched while this
redesign is built and proven separately. Same engine: same Supabase
backend, accounts, presence, profiles, Terms, Cloudflare TURN calls and
push — no backend migration, no new secrets (public anon key only).

## Version

Redesign builds use their own series: r1, r2, r3, r4, r5, **r6**, …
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
  Chat + voice call landed in Phase 4 (r4).
- **Phase 4 — Chat + voice call (r4):** full-screen chat (automatic
  first message, ordered live messages with timestamps, unread badge,
  recording notices in-thread), matched-only voice call on the same
  Cloudflare TURN + Supabase signalling (incoming/outgoing/in-call/
  ended/failed screens, ringtone, ringback, “RoadMate call connected”
  prompt, timer, mute, tap-to-hear recovery, local-only recording with
  chat notice and save/share, silent decline, glare/busy/no-answer
  handling, call push). No phone numbers are shared.
- **Phase 5 — Settings, profile, polish (r4):** App Settings (navigation
  app, keep screen on, radius, voice guidance, Alert shift mirror with
  pause/test, alert sound + volume + test, install help), profile
  (photo pick/remove with on-device resize, name/platform/vehicle/plate,
  can-help chips, helps given, blocked drivers with unblock, logged-in
  email, log out / switch), focus-visible and reduced-motion polish.
  No map-style options.
- Phase 6 — Cutover decision (only on Noor's word, after phone proof).

All redesign phases through Phase 5 are built. Phase 6 is Noor's
cutover decision after phone proof — no dead taps, nothing fake.

## Privacy (unchanged)

Exact location is shared only while GO LIVE, and after accepting, only
with the matched driver, only until the request ends. Presence stores
only the approximate area (rounded to about 500 metres). Offline and
alert-only drivers never appear as map pins. Vehicle plate is revealed
only after a match. Declining is silent.

## Run locally

Any static server, e.g. `python3 -m http.server` in this folder.
Login uses the real RoadMate accounts.

- **r5 — phone-width QA fix:** header rebuilt so the profile avatar can never be pushed out of view (flexible wordmark, uniform 44px header row, refresh icon in header only where it fits — always in the drawer, shorter header status labels); full-screen map stacks locate-me above the floating "I need help" pill with clear spacing; directions banner sits below the Offers/GO LIVE pills; toasts and the enable-sound pill clear the map stack; button/segmented/text overflow guards across sheets, offers, chat, call, settings, profile and history.

- **r6 — Noor's phone fixes:** no shadow strip at the top (theme colour matches the paper header; header/bottom tab and all map buttons are flat, white pills keep a hairline only); tapping the home map opens the full-screen map (tap vs drag distinguished, buttons/pins/controls excluded); bottom-tab app-settings sliders icon enlarged (28px glyph, 52px tap target); Offers cards and the incoming-offer alert headline what the driver needs (help type, or the note for Other), with requester name/photo/rating smaller below; GO LIVE moved to the bottom centre of the map (thumb reach, short dark pill, lime text) and I need help moved to the top-right of the map at the same height as Offers, in both home and full-screen map; the bottom-left expand/collapse box button is removed — tapping the home map opens full view, and a small centred “✕ Close map” pill above GO LIVE exits it; every profile photo fills its whole circle edge-to-edge (cover, centred, clipped by the circle, no gaps), initials fallback centred.
- **r7 — profile photo adjust:** choosing/changing a profile photo opens an adjust screen — drag to reposition, pinch or slider/+/- buttons to zoom (1x-4x, zoom-out floor is whole-circle cover), circular preview exactly as the photo will appear, Use this photo / Cancel. Saved as a cropped square JPEG (max 512x512, shrunk if needed to stay under the photo size limit) so it fills the whole profile circle the same in every view. An Adjust photo button also re-opens the adjuster for the existing photo.
- **r8 — merged menu + profile:** the home header hamburger and profile icon are one control — the profile avatar (photo fills the whole circle, initials fallback, 48px tap target) sits top-left where the hamburger was, and tapping it opens the menu drawer. No separate hamburger or duplicate profile icon in the header. The drawer keeps name/email at the top and gains a My profile row (photo, vehicle, what you can help with) so profile editing stays one tap from the drawer, alongside Home, Drivers near you, Offers, Help History, App Settings, Refresh and Log out / Switch account.
- **r9 — top pills fixed + Home in bottom tab:** fixed "I need help" sitting top-left at the map edge (a later `position:relative` rule was overriding the pill's absolute positioning, dropping it into flow at the top-left); it is now absolute top-right as intended, Offers top-left, both 48px high with balanced 16px top/edge insets in home and full-screen map, directions banner shifted down to clear them. The profile lives only as the merged avatar top-left of the header opening the sidebar (menu + My profile); no profile icon anywhere else in the header/home top area, and no refresh button in the header (Refresh RoadMate stays in the drawer). The full-screen map "Close map" pill above GO LIVE is removed; instead a Home button sits in the bottom tab in front of (left of) the status, shown only while the full map is open (its 52px slot is reserved on the home view so nothing shifts), tapping it returns to the home view. Status ("You're offline/online", Finding helper, Help is on the way) is centred in the bottom tab between the Home slot and the enlarged settings icon at 320-430px; status tap/swipe sheet behaviour is unchanged and ignores Home/settings taps.
