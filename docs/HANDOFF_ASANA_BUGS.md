# Handoff: Saimpex V2 customer-app Asana bugs (9 Dec 2026, updated after the re-test)

For a new Claude session (any account) continuing the Asana bug work. Read this first, then CLAUDE.md and docs/HANDOVER.md.

## How the work is done

- **Asana:** assignee Sharvin, project **Saimpex_V2** (Customer App). Read each task's comments before acting; the latest comment says where it stands.
- **One task = one branch** off `main` → `flutter analyze --no-pub` (no new errors; the 5 known errors are in `test/test_report_4nov_test.dart`) → commit (say what and why) → push → PR into `main` → **merge it** → `git switch main && git pull`. Don't ask before merging (owner's standing instruction).
- **Backend** (`praveensigo/saimpex-backend-new`, local clone `../saimpex-backend-new`): branch off `integration/v2`, add a row to `docs/API_CHANGELOG.md` (and the API doc section if a contract changes), PR into `integration/v2`, merge, pull. When `integration/v2` is ahead of backend `main`, open and merge `integration/v2 → main`, then merge `main` back into `integration/v2` if `main` had its own commits. Never commit `docs/TEAM_ASSIGNMENTS.md` (local edit in the clone). No PHP on this machine: say "not run" in the PR.
- **Asana after each fix:** comment (what was wrong, what changed, PR numbers, "not run on a device" if true) and complete the task only if it's really fixed; otherwise leave it open and say what it waits on.
- **Rules:** Figma (`gcPrdiT2s5VbO51zOdwT36`) is the design, never edited. EN/FR/AR for every string. No invented business rules: ask the owner. Test against dev (`https://dev.saimpexenterprise.com/api/`), never production.
- **Test phone** (adb device `10BD3L0EDG000AQ`) is the owner's own: check that `app.saimpex` is in front before every tap, and ask before using it if another app is open. It has a debug build of `main` from 9 Dec (see below).
- **Another session may be working in the same folder.** Run `git branch --show-current` and `git status` before switching branches; don't switch away from someone's uncommitted work.

## State on 9 Dec

Dev was redeployed from backend `integration/v2` on 8/9 Dec (verified: store lists return `delivery_fee`). Backend `main` and `integration/v2` were identical after PR #302.

### Re-test pass: where it stands (9 Dec, after a long session)

The phone re-test pass was run on 9 Dec against dev with a demo customer (+222 95200001; the owner has the dev OTP). The test phone has a debug build of `main` at `0f56d11` (includes PRs #123, #124, #125). Asana search needs a premium plan and fails: find tasks with `get_my_tasks` (completed_since=now) instead.

**Passed and closed in Asana (don't redo):** R2-BUG-010 (View Cart), BUG-024 (All tile), R2-BUG-014 (reschedule; needed a backend fix too), R2-BUG-043 (out-of-zone notice), R2-BUG-054, HS-07 (wallet too low shows "Your wallet balance (300.00 MRU) is not enough..." and keeps the cart), BUG-026 (grocery order detail now shows store, payment method, "Bananas (1 kg)", basket icon: PR #124), BUG-105 (Home and Grocery Recent Orders: PRs #123 and #125), BUG-070 (list counts lines: 3-unit orders show "1 item"), BUG-027 (closed on the owner's say-so after a code audit: Cancel only at status 1-2 everywhere; never seen on a device at Ready, reopen if Cancel shows there).

**Checked, left open with a comment:**

| Task | Where it stands |
|---|---|
| R2-BUG-030 Local store categories | Grocery category filter works (BOISSONS shows 1 store). Local Stores tiles come from the server and tapping reloads the list, but on dev every local store sells in every category so the list never changes. Needs dev data: a store in one category only. No app change needed. |
| M01 courier policy link | The link is in `CourierDeliveryDetailsScreen` (opens Terms & Conditions) but nothing in the app opens that screen, so customers can't reach it. Needs a decision where the link should show / whether a courier policy text exists. |
| [URGENT] Delivery charge on the restaurant list | Works (store lists show "50 MRU"); waits only for the client's OK on the look. |
| BUG-012 Pushes for a customer cancel | Customer "Order Cancelled" notification verified; the vendor push was not (needs a vendor device/login). |

**BUG-085 (prescription in My Orders > All):** All shows the My Prescriptions button (phone 9 Dec); a prescription card needs a quoted prescription (same blocker as R3-BUG-014).

**R2-BUG-044 (list says Ready, tracking says On the way):** fixed in the app (PR "My Orders: reload after tracking/details and on app resume"). The list now reloads after Track Order or Details and when the app resumes on My Orders; phone-checked 9 Dec with the request log. Waiting on a re-test with a real driver pickup.

**Delivery PIN card (APP_SIDE_TASKS #5):** checked on the phone 9 Dec for ORD-001745 in FR ("Code de livraison 7726") and AR ("رمز التسليم 7726", right-to-left). There is no Asana task for it. Turning the PIN off needs Admin.

**Track map pins in Arabic:** while checking the PIN, the store and home pins showed in each other's place in Arabic. Fixed in PR #132 on all four tracking maps (food/grocery, courier, pharmacy, water) and phone-checked: Arabic now matches English.

**Not tested yet:**

| Task | Blocked by |
|---|---|
| HS-18 full slot | Passed on the phone 9 Dec, closed in Asana. Express Wash & Iron: 360 MRU, Tax 0 MRU, no "slow connection". Full slot: demo vendors take 3 bookings per slot; the 4th booking in Clean Home Nouakchott, 12 Dec 2-4 PM, showed "This slot is fully booked." Test bookings cancelled and refunded. Demo customer +222 95200001 got 1,800 MRU of test wallet credit on dev for this. Idea for later: the slot picker does not grey out full slots. |
| HS-19 slow `service/book` | **Closed 9 Dec.** After backend PR #314 was deployed, a car wash booking confirmed in about 4 s on the phone (it used to take 25 s), with no duplicate. The test booking was cancelled and refunded. The vendor push was not checked: there was no vendor device. |
| R3-BUG-014 / R2-BUG-058 Prescription totals | Demo customer has no prescriptions; the quote comes from a pharmacy vendor. Needs a dev pharmacy vendor login: upload a prescription, quote it, open quote checkout. |
| [URGENT] Voice notes in the support chat | Customer side passed on the phone 9 Dec (a stored voice note plays from the server; mic shows). Admin PR #88 had been merged into the old `fix/admin-launch-gaps` branch, so it is now on admin `main` via admin PR #93 (build passes). On 10 Dec admin PR #94 synced `fix/admin-launch-gaps` with `main`, so both branches have it. The dev admin site still serves the 2 Nov build (same `index-CtuFaqdT.js` after several redeploy attempts) and must be rebuilt (Kiran/Praveen, admin HANDOVER 2.5); stays open until admin can play/send voice there. |
| Loading indicators | Water ADD spinner passed on the phone 9 Dec; booking Cancel works (spinner too quick to capture, in code). Open only for other save buttons someone names. CWUJZJMK is now cancelled; a 0.5 L water item is in the demo cart. |
| M08 cart limit message | Passed on the phone ("You can order up to 192 of this item." on Bananas) but no Asana task could be found under that name; nothing was commented. Skip unless the task turns up. |

**Handy facts for testing on dev**

- Customer login over the API: `POST customer/sendOtp` then `customer/verifyOtp` (call sendOtp before every verify). Token is in `data.token`.
- Vendor and admin logins are separate: the owner has to supply a dev vendor login (store/pharmacy/restaurant) to move an order past Placed. The admin login is `POST admin/login` with `username` + `password`; admin can credit a wallet with `POST adjustCustomerWallet`.
- Cash is not offered on grocery/local store orders; Pay After Delivery needs 5 paid orders; use wallet (admin can top it up).
- The phone's GPS is in India, so the app falls out of zone unless the delivery address is Tevragh Zeina, Nouakchott. The demo customer's address is already set to that.
- Left on dev: order ORD-001745 (grocery, Placed, wallet 239 MRU paid; demo wallet now about 61 MRU), car wash booking CWUJZJMK (11 Dec 2-4 PM), courier test order CR2QWRT6XH (cancelled).
- Confirming a courier pickup places the order immediately (cash). The phone may have other apps in front (Hotstar, WhatsApp, the delivery app): ask the owner before switching.

### Waiting on someone else (don't code yet)

- **Deep links from TikTok/Snapchat (URGENT):** Praveen to send the link domain, the Play app-signing SHA-256 and the Apple Team ID (asked on the task). Then ~2 days backend + app; ships in a store release, not a Shorebird patch.
- **Call option on the delivery booking screen (URGENT):** built from the client's mock-ups in app PR #114 + backend #303 ("Appel direct" tab, pending-call order + dispatcher dialer), live on dev. Customer side phone-tested 9 Dec and passed: "Call to order" logs the order (test order CRBTSWKI4X left on dev), opens the dialer chooser with the server's dispatcher number, and My Orders shows "WAITING FOR YOUR CALL". Open only for: Admin must set the client's real Nouakchott dispatcher number (dev has the placeholder +222 00000000) and service area/prices; the app picks it up with no release. Commented on the task 9 Dec.
- **BUG-036 / BUG-057:** only whether the "% OFF" badge should read "Up to X% OFF".
- **BUG-091:** the Express laundry turnaround rule.
- **CAD 003, CAD 018, CAD 021, home placeholder/tiles/icons task, R2-BUG-051, R2-BUG-047, R2-BUG-055 (dark mode, not in scope):** need details or a decision; see each task.

### Data / admin, not app code

BUG-062 (vendor 35 "test" has Express on: switch it off in Admin), BUG-079 (restaurant cover photo), BUG-099 (water prices), CAD 017 (water description says 19L), BUG-101 (Gas tile in Admin), R2-BUG-063 (no water plans), HS-14 (test providers visible), R2-BUG-039 (admin panel booking IDs), R2-BUG-044 (needs the server status values).

### Owner decisions already made (don't ask again)

Cash offered on car wash / laundry / home cleaning (BUG-047, done). Closed store: block ADD (R2-BUG-050, done). Order item count = lines (BUG-070). Unfinished booking not kept after restart (BUG-095, closed). Chatbot button stays (BUG-063, closed). Bottom bar keeps 7 items (CAD 009, closed). Customer can only message the restaurant, not call (done).

## A first message for the new session

> Continue the Saimpex V2 customer-app Asana bug work. Read docs/HANDOFF_ASANA_BUGS.md, CLAUDE.md and docs/HANDOVER.md first. The phone re-test pass is mostly done (the handoff says what passed, what is open and what each remaining check is blocked by). Ask me for whatever a blocked check needs (a dev vendor or pharmacy login, dev data), ask before using the test phone if another app is open, then close or reopen each task in Asana with a comment. For any fix: branch from main, flutter analyze --no-pub, commit, push, PR into main, merge, pull. Backend changes go to praveensigo/saimpex-backend-new on integration/v2 with an API_CHANGELOG row.
