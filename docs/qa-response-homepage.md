# Response to QA round 3 — Homepage corrections

This answers the QA team's copy, layout and design findings on the homepage (landing page). The
changes are on the `dev` branch and need a deploy to **staging (infort.tech) only** before QA
re-tests. Nothing here has been deployed by us, and nothing goes to tamilya.uk.

---

## Copy

**UK English — fixed.** "Help Center" → "Help Centre", "General Inquiry" → "General Enquiry",
"inappropriate behavior" → "inappropriate behaviour".

**Sentence case — fixed.** Every heading, nav label, button and card title on the homepage now
uses sentence case instead of Title Case — for example "How it works", "Log in", "Get started",
"Your safety comes first.", "Mobile app coming soon". Proper nouns (Tamilya, Tamil Nadu, Sri
Lanka, country/city names) keep their capital.

**Unsupported "free" claims — fixed.** "Free forever, really!", "No fees, ever" and "Join Tamilya
Free" are gone. The homepage now says **"Free to join"** wherever it talks about cost — the Why
Tamilya stamp, the Join Free benefit card, and the closing CTA button ("Join free").

**Unsupported reach/availability claims — fixed.**
- "Thousands of Tamils…" and "Millions of Tamils…" → "A growing Tamil community around the
  world"/"lives across the world" (we don't have a verified member count to back a specific
  number).
- "anytime", "at any time", "lifetime" and "always available" are removed from the Categories
  subtitle, the "How It Works" timeline, the emergency banner, the Why Tamilya support card and
  the Contact panel.
- "Every question answered." is removed from the Contact badge.
- The made-up-number keys (`pill_*_stat`, `cta_trust1/2/3`, `cta_network_text`) were already
  unused in the rendered page — deleted outright rather than left as dead weight. The disabled
  "What You Get When You Join Today" section's "Emergency Help Network 24/7" item is removed too
  (that whole section is commented out behind `@if (false)` already and isn't live, but we fixed
  the one item QA asked about in case it's reactivated later).

**"get legal help" — changed** to "get guidance from the community" (the "How It Works" journey
step). Tamilya doesn't provide legal advice itself; members get guidance from other community
members and admins, same as every other category of help here.

**Hero line / About copy — changed** to use **"For Tamils from Tamil Nadu, Sri Lanka and
beyond"** consistently: the hero subtitle under the main headline, and the About section's
eyebrow line.

**Repeated sentences — fixed.**
- The Jobs and Businesses module cards had their headline and description saying almost the same
  thing (e.g. "Openings … shared by the community" / "Find job openings shared by the
  community."). Reworded the headlines ("Real jobs, shared first-hand" / "Support local, shop
  Tamil") so the subtitle underneath adds information instead of repeating it.
- The "Find Your Country" section showed the same subtitle text twice (once under the heading,
  once under "View All Countries"). The second occurrence now has its own short line ("All
  countries, one tap away.") instead of repeating the first.

**Hardcoded English moved into the translation files — fixed.** These were English regardless of
which language the visitor had selected; they're now `landing.*` i18n keys with Tamil text
alongside, same as every other string on the page:
- The real member count under the Communities card ("… members across Tamilya communities").
- The Student Connect showcase text ("already connecting", and the singular/plural for
  country/countries, university/universities, mentor/mentors).
- The "Vanakkam 👋" greeting and its subtitle in the About section's app-preview mockup.
- The job card's relative-age text ("Today" / "{n}d ago" / "{n}w ago" / "{n}mo ago") and its
  "Closing soon" / "New" flag, which were built directly as English strings in the component
  instead of going through the translation service.

**Feature claims now match what the product actually does — fixed.**
- "Verified Profiles" ("Members can verify their profiles…") → **"Verified profiles"**: "Admins
  can mark trusted members with a verified badge…". Members can't self-verify; the Trusted badge
  is admin-granted (see `CLAUDE.md`), so the old copy overstated it.
- "Spam Detection" ("…automatically detected and removed") → **"Spam protection"**: "Rate limits,
  member reporting, and admin review work together to keep the platform safe and trustworthy."
  There's no automatic spam detector — the real mechanism is rate limiting plus the report/review
  workflow, which is what the copy says now.
- Emergency banner: "Connect instantly with verified Tamil community members… in any country, at
  any time." → **"Post an emergency request to your community for guidance and support."** —
  describes the actual action (posting a request), not a promise of instant, 24/7, verified
  responders.

## Layout

**Nav "Categories" → "Explore" — changed.** The nav link and the section it jumps to ("Everything
In One App") now both read **Explore** (the section heading becomes "Explore everything in one
app"), so the label and the destination agree. The `/discover` page has its own, separate "Explore
More" nav item and wasn't touched — it's a different page with its own content and wasn't in this
round's scope.

**"Explore more" duplicate cards — fixed.** The four cards that just repeated what the Categories
section and Country section already show (Jobs, Tamil Business Directory, Country Communities,
Community Events) are removed from that teaser list. It now shows the other 6 cards (Community
Q&A, Quick Start Guide, Blog & Updates, Who It's For, Platform Features, Real Stories) and the
section is renamed **"More from Tamilya"**.

**Businesses/Jobs subtitles — now distinct.** Jobs: "Openings shared by Tamil employers and
members". Businesses: "Tamil-owned shops, services and professionals near you".

**Contact — fixed.**
- One single response-time line now: **"We aim to reply within 2 working days."** It replaces "We
  reply within 24 hours", "Quick responses" and the "always available" phrasing, in the panel
  note, the form's success message and the success screen.
- Form placeholders are neutral: "First name", "Last name", "you@example.com" (previously real
  example names/emails).

## Design

**Hero subtitle — fixed.** It now sits on its own rounded chip background (reusing the same
`--lp-chip-bg`/`--lp-chip-shadow` tokens already used elsewhere on the page) instead of relying on
a light-theme-only text-shadow, so it reads clearly over the hero photo in both themes. Weight is
now 600, and it only forces a single line at ≥1200px — below that it wraps instead of overflowing.

**Missing business/job logos — fixed.** Tiles without a logo now show the business/job name's
first letter (reusing the same `initialFor()` helper the hero/About sections already use for
member avatars) instead of a generic icon, and a broken image URL (a 404, not just a missing one)
now falls back to the same initial via an `(error)` handler on the `<img>`. Event cover photos are
CSS background images rather than `<img>` tags, so they keep their existing calendar-icon
placeholder for "no cover set" — reliably catching a *broken* background-image URL there would
need a different approach; noted below as a follow-up rather than guessed at.

**Dark mode fixes:**
- `.lp-btn-ghost` (the plain ghost button used outside the navbar, e.g. "Send Another Message")
  had a border at 8%-opacity white in dark mode — effectively invisible. It now gets a visibly
  brighter border in dark mode specifically.
- `.lp-discover-row-num` (the "01", "02"… numbers on the "More from Tamilya" rows) was fixed at
  50% opacity; that's removed.
- The Contact panel's labels and notes were at 60% alpha; raised to 82%.
- The app-store badges (dark pill, "Coming Soon" section) now have a subtle border so they don't
  blend into the dark page background.
- The footer tagline used the amber brand colour in **both** themes, which reads low-contrast
  against light theme's near-white footer background. It now uses the themed text colour in light
  mode only; dark mode's amber tagline was fine and is unchanged.
- **The `--lp-cat-tint` bug:** every category icon chip (Categories cards, "More from Tamilya"
  rows) was resolving to the exact same hardcoded teal tint regardless of that category's actual
  colour — a leftover `rgba(13, 148, 136, …)` inside the loop that was supposed to derive the tint
  from each category's own hue. Fixed to actually derive it from the hue, so each card's icon chip
  now tints with its own colour again.

**Safety cards — fixed.** The 3-line text clamp that was cutting descriptions off mid-sentence is
removed; the 2×2 grid now uses `grid-auto-rows: 1fr` so the two cards in a row still match height
without truncating either one's text.

**Send Message — fixed.** The button no longer starts the page in a greyed-out state just because
the empty form is invalid — it stays fully coloured, and clicking it with missing/invalid fields
now marks every field touched so the inline validation messages appear, instead of the button
silently refusing to do anything. It also has a darker amber border and its own hover state, and
keeps the dimmed look only while an actual submission is in flight.

**Palette — unchanged, for the record.** Current palette: amber `#FBBF24`, saffron `#F97316`,
stone neutrals, and the landing page's own maroon `#6E1B2A`. Navy isn't part of the brand today —
flagging that for the client to decide, not deciding it ourselves.

## Confirmations

- The homepage statistics (members/countries/jobs/businesses/events counts, and the recent-member
  avatars) are live, fetched from the backend's discovery/stats endpoint via
  `PlatformStatsService`/`DiscoveryService` — not hardcoded.
- "Verified profiles" and "Spam protection" now describe real, live mechanisms (admin-granted
  Trusted badge; rate limiting + reporting + admin review) — see the Copy section above.

---

### Not yet done / open items
- A broken (404) event cover-photo URL still shows the photo failing to load rather than falling
  back to a placeholder — covers are CSS `background-image`, which doesn't fire a DOM `error`
  event the way `<img>` does. Worth a follow-up if QA finds this in practice; not built this round.
- The disabled "What You Get When You Join Today" section (`@if (false)` in the template, not
  shown to users) still has a few of the same unsupported-claim patterns elsewhere in its text
  ("Student support network — always available"). We only touched the one item (24/7) QA named;
  since the whole section is switched off, the rest wasn't treated as a live finding — worth a
  pass if that section is ever turned back on.
- Tamil translations for all the reworded/new text ship with this round but should be
  spot-checked by a native Tamil speaker before sign-off, same as the Reels round.
