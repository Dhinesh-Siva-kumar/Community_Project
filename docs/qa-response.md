# Response to QA findings — user management, permissions, audit log, dashboard

This answers the 8 groups of findings from the QA team. For each item it says what was changed, or what the current behaviour is and why. The changes are on the `dev` branch and need a deploy to staging (including `npm run migrate`, see §1) before QA re-tests.

---

## 1. User Management

**Email mandatory for Admin accounts — changed.**
- Creating an Admin account without an email is refused, both in the admin console form and by the API.
- Promoting an existing account to Admin is also refused until that account has an email.
- There is no separate "Employee" account type (see §2): staff accounts are Admins.

**At least one contact method for normal users — changed.**
- An account created from the admin console needs an email or a phone number. Accounts with neither are refused by the form and the API.
- Self-registration already requires a mobile number verified by OTP.
- Google sign-up always provides an email.
- So every way of creating an account now ends with at least one contact method.

**Case-insensitive, unique usernames — changed.**
- Usernames and emails are now unique regardless of letter case: `jeevitha` and `Jeevitha` are the same account. This applies to registration, admin creation, Google sign-up, profile edits and the "username available" check.
- Login and password recovery also accept any letter case.
- The database enforces this with unique indexes on `LOWER(user_name)` and `LOWER(email)` (migration `20240111_case_insensitive_identity`).
- **Action needed on staging:** QA reported that case-variant duplicates already exist (e.g. jeevitha/Jeevitha, samuvel/Samuvel). The migration does not rename anyone automatically, because that would silently change someone's login. When it finds duplicates it stops and lists the conflicting accounts. Rename or deactivate the extra accounts in the admin console, then run `npm run migrate` again.
- Username rule, now the same everywhere: 3–20 characters, letters (including Tamil), numbers and `_`.
- Also fixed: the "username taken" indicator in the Add user form always said "available". It now reports taken names correctly.

**Overlapping status labels ("ActiveTrusted") — fixed.**
- Status and Trusted are now two separately spaced badges in the table, card and detail views.
- Status is one of **Active**, **Blocked** or **Deactivated**, never two at once.

**Super Admin label — fixed.**
- The sidebar, dashboard header and mobile dashboard showed "Administrator" for every staff account. They now show the real role: **Super Admin** or **Admin**.

**Purpose and privileges of Trusted status — clarified.**
- **Trusted is a verified badge only.** It appears next to the member's name on their profile, posts and reels, and admins can filter by it.
- **It gives no extra rights.** A trusted member's posts, businesses, events and jobs still go through admin approval.
- It applies to member accounts only: staff accounts can no longer be marked trusted.
- The admin console and mobile app now say this in the badge tooltip and the confirmation text.

## 2. Admin and Employee Permissions

**Employee role.**
- There is no separate Employee role. The platform has three roles: **User** (member), **Admin** (staff) and **Super Admin**.
- Staff/employee accounts are Admin accounts.
- Permissions are fixed by role. There is no per-person permission editor.
- The **Roles & permissions** table (User management page, and mobile Users > ⋮ > Role permissions) now shows exactly what each role can do. It was previously out of date and not reachable on the web.

**What each role can do (as enforced by the server):**

| Area | Super Admin | Admin | User |
|---|:-:|:-:|:-:|
| Admin console, dashboard, analytics | ✔ | ✔ | — |
| View, create and edit member accounts | ✔ | ✔ | — |
| Block, unblock, deactivate and reset passwords of members | ✔ | ✔ | — |
| Trusted badge (members only) | ✔ | ✔ | — |
| Moderate posts, communities, businesses, events, jobs and reels | ✔ | ✔ | — |
| Reported content, broadcast notifications | ✔ | ✔ | — |
| One member's activity history (from their detail panel) | ✔ | ✔ | — |
| **Full Audit Log and audit export** | ✔ | — | — |
| **User data export (CSV/Excel with emails and phones)** | ✔ | — | — |
| Create admins, change roles, act on Admin accounts | ✔ | — | — |

**Audit Log, user data export and Analytics — changed as recommended.**
- The full Audit Log and user data export are now **Super Admin only**. The server enforces this, and the menu items and buttons are hidden for Admins on web and mobile.
- Analytics stays available to Admins.
- Admins still see the activity history of an individual member from that member's detail panel.

**Protecting Super Admin accounts — confirmed, and gaps fixed.**
- Nobody can block, deactivate, demote or delete a Super Admin, or reset a Super Admin's password, including other Super Admins.
- Only a Super Admin can act on Admin accounts.
- Fixed: an Admin could **unblock** an Admin account that a Super Admin had blocked or deactivated. Unblock now follows the same rules as block.
- Fixed: a deactivated account could still sign in until its next request was refused. Deactivated accounts are now refused at sign-in, including Google sign-in.
- Reactivation: unblocking a deactivated account now restores it. That is what the deactivation prompt ("can be reversed later") already promised.

**Secure password reset and account recovery.** Current procedure:
- **Member self-service:** enter username/email plus the registered phone, receive a 6-digit OTP, then set a new password.
  - Every request gets the same response whether or not the account exists.
  - OTPs have a resend cooldown, an attempt limit and a 15-minute lockout.
  - Requesting and verifying OTPs are both rate-limited per account.
- **Changed:**
  - A reset now requires the same strong password as registration: 8–64 characters, with upper case, lower case, a number and a symbol. The old minimum was 6 characters.
  - A reset now signs the account out everywhere immediately, including open chat connections.
  - Blocked or deactivated accounts can't be recovered this way.
- **Admin reset:** the same strong-password rule now applies. The member is notified and the action is recorded in the audit log. Admins can't reset other Admins, and nobody can reset another Super Admin's password.
- **Known limits, for the client to decide on:**
  - Recovery is by phone only. There is no email recovery yet, so an account created with only an email has to be reset by an admin.
  - The forgot-password page looks up the account to pre-fill the country code, which reveals whether a username/email exists. It is rate-limited.
  - OTPs are held in server memory, so they are lost on a restart.
  - The "show OTP on screen" bridge (`OTP_ECHO_ON_SCREEN`) must be switched off once the WhatsApp/SMS sender is configured.

## 3. Audit Log

- **Action/Actor filters and search — fixed and added.**
  - The Actor filter did nothing: the page and the server used different parameter names.
  - The date filters made the list fail.
  - Both are fixed. There is also a new free-text search across action, user, target, details and IP address.
  - The Action filter now lists every action actually recorded, instead of a fixed short list.
- **Separate Admin Actions view — added.**
  - An **Admin actions** tab shows only actions by Admin and Super Admin accounts, without sign-ins and sign-outs.
  - The dashboard's "Recent Admin Actions" panel uses the same rule, so ordinary member logins no longer appear there. It is shown to Super Admins only.
- **Chat message logs — clarified.** One-to-one chat entries (sent, edited, deleted, request accepted/declined) record **only the action**, never the message text. Community group chat records moderator actions (message removed, chat switched off, member chat-banned), not ordinary messages.
- **Role in "User Created" records — added.** The entry now reads e.g. "Created jeevitha (Admin)". Every row also shows the actor's role.
- **IP address and device — made consistent.**
  - Every action made through the app records the IP address and device.
  - Chat actions sent over the live connection used to record neither. Now they do.
  - Server-side scripts and background jobs still have no IP or device to record.
- **Timezone — shown.** Times are displayed in the viewer's timezone with the year and a label such as "Times shown in Asia/Kolkata (UTC+05:30)". CSV exports use ISO time in UTC, in a "Time (UTC)" column.
- **Exports recorded — added.** User data export (`USER_DATA_EXPORTED`) and audit export (`AUDIT_EXPORTED`) are built by the server and recorded in the audit log, with the filters used.
- **Pagination and totals — checked.** The total uses exactly the same filters as the rows shown, including the new search and view, so page counts match.

## 4. Dashboard & Analytics

- **Total Events 6 vs Upcoming 0 and held-in-last-30-days 0.**
  - "Total Events" counts every event ever created, in any status.
  - "Upcoming" and "held in the last 30 days" are based on each event's date.
  - So 6/0/0 is correct when all six events took place more than 30 days ago.
  - Changed:
    - These two counts now use the event's time and timezone, the same rule as the Events page, so the two pages agree about events happening today.
    - If the counts can't be loaded, the dashboard shows "—" instead of a misleading 0.
- **The missing 4 users (Active 35 + Blocked 24 ≠ total).**
  - The gap was deactivated accounts whose block had later been lifted. They were neither active nor blocked, and there was no card for them.
  - Changed: the categories are now separate: **Active**, **Blocked** and **Deactivated**. The new Deactivated card means the three always add up to Total.
  - Counts include staff accounts.
- **Are the 24 Blocked accounts genuinely blocked?**
  - Previously "Blocked" also included every **deactivated** (deleted-by-admin) account, because deactivation sets the blocked flag too.
  - They now appear under Deactivated, so Blocked shows only accounts blocked by an admin. Expect the Blocked number to drop on re-test.
- **Recent Admin Actions included user login/logout — fixed** (see §3).
- **Retention (9 of 62 eligible users).**
  - Previously every account counted as eligible: staff, deactivated accounts and accounts created by admins that had never signed in.
  - Now:
    - *Eligible* means member accounts (not staff, not deactivated) that joined at least a day ago.
    - *Returned* means active in the last 30 days, at least a day after joining.
  - The definition is shown under the figure. Expect the eligible number to fall on re-test.

## 5. Student Connect — Universities & Courses

- No code defect: the screen and the server are linked correctly.
- The 22 universities and 12 courses come from the starter seed data, which records only each university's country. So region and city show "—", and the university–course links are empty.
- Students are linked to a university when they register for Student Connect. There are none yet on staging, so student counts are 0.
- To fill these in, an admin edits each university in Student Connect > Universities & Courses (region, city, offered courses and study level).

## 6. Reported Content

- **Is a reason mandatory? — Yes.**
  - A reason is required: Spam, Fake/Scam, Inappropriate content, Harassment, Copyright (reels) or Other.
  - Changed: choosing **Other** now also requires a short description, on web, mobile and in the API.
  - Fixed: reporting a post from the mobile app was failing, because it sent the free text as the reason.
- **Moderation actions available today:**
  - **Mark reviewed** (optionally with a note, and for a reported user, block that user)
  - **Dismiss**
  - Every resolution is recorded in the audit log.
  - Removing the reported content itself is done from the content's own moderation page, not from the report. Doing it directly from the report could be added if needed.

## 7. Branding & Staging Data

- **Super Admin email on tamilconnect.com.**
  - The seed data still uses `admin@tamilconnect.com` and `superadmin@tamilconnect.com`.
  - **Please confirm the Tamilya domain and mailbox to use, and who has access to the old tamilconnect.com mailboxes.** Then we will update the seed and change the existing staging account's email through the admin console.
  - Until then, password recovery for that account must not depend on that mailbox.
- **Does staging contain real user data, and how is it protected?**
  - The client/hosting owner needs to answer this. We have no visibility of the staging database's contents or access controls.
  - Points to confirm:
    - who has server and database access
    - whether staging is reachable publicly
    - whether its data is a copy of real users
  - Also: secrets were once committed to the repository history and must be rotated (see the security notes).

## 8. UI Improvements

- **Badge spacing and status display — fixed** (see §1).
- **Staff profile completion and role prominence — changed.**
  - For Admin and Super Admin accounts, the user detail panel now shows a role chip and a summary of what that role can do, instead of the member profile-completion checklist.
  - The admin's own profile page shows their permissions instead of a "Trusted" field.

---

### Not yet done / open items
- Tamil translations for the new admin-console text: these show in English until translated.
- The Tamilya domain for the seed admin emails (§7).
- Staging data and access answers (§7).
- Renaming or removing the existing case-variant duplicate accounts on staging before the migration can complete (§1).
