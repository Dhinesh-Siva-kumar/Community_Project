# Response to QA round 3 — Messages

This answers the QA team's issues, suggestions and questions on Messages (one-to-one chat). The
changes are on the `dev` branch and need a deploy to **staging (infort.tech) only** (including
`npm run migrate`) before QA re-tests. Nothing here has been deployed by us, and nothing goes to
tamilya.uk.

---

## Forward (new)

Every message now has a menu — not just your own. Tap the "⋮" on any message to see **Copy text**
(if it has text), **Forward**, and then either **Edit**/**Delete** (your own messages) or **Report**
(other people's).

**Forward** opens a picker: your recent conversations plus a search box, multi-select up to **5**
chats at once. Each target is sent independently — a blocked chat or a declined message request
among your 5 picks fails on its own without stopping the rest; you'll see "Sent to 3, failed for 1"
if that happens, with the reason for the failure. A forwarded message shows a small **"Forwarded"**
label — it never says who sent the original or which chat it came from, only that it was forwarded.

How content is carried over:
- **Text** is copied as-is.
- **A shared reel** is re-shared by its reel id, re-checked as shareable for each target (if it's
  gone private or been removed since, that target shows an error instead of a dead link).
- **A photo** is reused by reference — no new copy is made, the forwarded message just points at
  the same already-public file. (A small implementation note for the record: photos are normally
  one-owner-per-file in our upload-ownership tracking, so forwarding a photo doesn't create a second
  ownership row the way the original spec worded it — there's nothing to track twice since the file
  was already public and shared by URL. This doesn't change anything QA or a user would see.)
- **A video or document** is copied to a brand-new private file that the forwarder owns, because
  those files are one-per-message (deleting either the original or the forward only removes its own
  copy, never the other's).

Web: the message menu and a new Forward dialog (`shared/components/forward-picker`). Mobile: "Forward"
in the existing long-press sheet, with a new picker screen.

## Copy text

Added **"Copy text"** to the web message menu — mobile already had this. Uses the clipboard API
where available, with the same hidden-textarea fallback used for Copy link on non-HTTPS staging
hosts, and always shows a toast either way.

## People search order — confirmed, no change needed

`searchMembers` already ranks results: **(1)** exact display-name or username match, **(2)** prefix
match, **(3)** word-start match, **(4)** contains, **(5)** then alphabetical by display name. Both
clients' New Message / member search already render whatever order the server returns, so this
needed no client change — confirmed by reading the query directly.

## "See all" in Suggested people

**Web:** already showed "See all" once there were 6+ suggestions; it now shows **whenever there's
at least one suggestion**, toggling to "Show less", and stays hidden while actively searching — as
specified.

**Mobile:** the New Message screen's suggestion list didn't have this toggle yet — added, matching
the same behaviour (shown whenever non-empty, hidden while searching, "See all"/"Show less").

## Tabs (All / Unread / Online)

Confirmed: the pill styling is already just spaced tab buttons, no visual change needed. Added an
`aria-label` on the tablist container for screen readers — copy-only, nothing visible changes.

## Hide online / last seen (new)

A new **"Show when I'm online"** toggle in Settings > Chat, next to the existing "Allow messages"
toggle, on both web and mobile.

Turning it off is reciprocal, WhatsApp-style: you stop showing your online dot and last-seen time to
everyone else, **and** you stop seeing everyone else's online/last-seen too — a conversation only
shows presence when **both** people have it switched on. This doesn't affect message delivery or
push notifications: if you're actually online and connected, you still won't get a push for a new
message, regardless of this setting — the setting only controls what other people are *told*, not
how the app behaves internally.

---

## Answers from the code (as asked)

- **One plain-text message before a request is accepted:** the first message into a new direct
  conversation may be plain text only (no photo, video, document or reel) while it's still
  `PENDING`; a second attempt before the recipient responds is refused with `CHAT_REQUEST_PENDING`.
- **New conversations:** capped at 30 per hour per user.
- **Attachment types and sizes:** photos (jpeg/png/webp, re-encoded on upload), videos (mp4/mov/webm,
  up to 50 MB), documents (pdf, Word/Excel/PowerPoint, txt/csv/zip, up to 20 MB) — all checked
  against both an extension allow-list and the file's actual magic bytes, not just its claimed type.
  **There is no virus/malware scanning today.** We'd recommend adding one (e.g. ClamAV scanning on
  upload) as a follow-up before documents/videos are fully trusted at scale — it's a real gap, not
  an oversight we're dismissing.
- **Admin visibility:** admins only ever see their own personal inbox like any other member — chat
  content isn't admin-browsable. The one exception is a reported message, where the admin sees an
  80-character snippet of just that message as part of reviewing the report.
- **What gets logged:** sending, editing, deleting and now forwarding a message all write an audit
  row with ids, IP and device info only — never the message content itself.
- **Block and Report:** Block lives on the other person's chat/profile menu — it hides presence,
  refuses new messages both ways, and is reversible. Report is the flag icon on any of their
  messages (now in the "⋮" menu alongside Forward/Copy) — it goes straight into the admin Reports
  queue with an 80-character snippet, same as every other reportable content type.

## Pending manual tests (steps to run them)

1. **Forward — text:** open any chat, long-press/⋮ a text message, Forward it to 2 other chats, confirm
   both receive it with a "Forwarded" label.
2. **Forward — photo / video / document / reel:** repeat with each attachment type; confirm a video/
   document forward still plays/opens correctly in the new chat (it's a separate file now) and
   that deleting the original afterwards doesn't break the forwarded copy, or vice versa.
3. **Forward to a blocked or declined chat:** include one such chat among your 5 targets; confirm the
   other targets still succeed and the failed one shows a clear reason.
4. **Search ordering:** search "sam" (or any partial name you know matches multiple people) and
   confirm exact matches appear first, then names starting with "sam", then names containing it
   elsewhere.
5. **Hide online status:** with two test accounts, turn off "Show when I'm online" on one; confirm
   neither account can see the other's online dot or last-seen, and that turning it back on restores
   both directions.

---

### Not yet done / open items
- Virus/malware scanning for uploaded chat files (noted above) — not built, recommended as a
  follow-up.
- Tamil translations for all new text ship with this round; a native speaker should still
  spot-check the new chat/forward/presence strings, same caveat as every round before this one.
