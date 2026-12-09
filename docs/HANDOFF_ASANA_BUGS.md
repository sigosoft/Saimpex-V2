# Handoff: Saimpex V2 customer-app Asana bugs (9 Dec 2026)

For a new Claude session (any account) continuing the Asana bug work. Read this first, then CLAUDE.md and docs/HANDOVER.md.

## How the work is done

- **Asana:** assignee Sharvin, project **Saimpex_V2** (Customer App). Read each task's comments before acting; the latest comment says where it stands.
- **One task = one branch** off `main` → `flutter analyze --no-pub` (no new errors; the 5 known errors are in `test/test_report_4nov_test.dart`) → commit (say what and why) → push → PR into `main` → **merge it** → `git switch main && git pull`. Don't ask before merging (owner's standing instruction).
- **Backend** (`praveensigo/saimpex-backend-new`, local clone `../saimpex-backend-new`): branch off `integration/v2`, add a row to `docs/API_CHANGELOG.md` (and the API doc section if a contract changes), PR into `integration/v2`, merge, pull. When `integration/v2` is ahead of backend `main`, open and merge `integration/v2 → main`, then merge `main` back into `integration/v2` if `main` had its own commits. Never commit `docs/TEAM_ASSIGNMENTS.md` (local edit in the clone). No PHP on this machine: say "not run" in the PR.
- **Asana after each fix:** comment (what was wrong, what changed, PR numbers, "not run on a device" if true) and complete the task only if it's really fixed; otherwise leave it open and say what it waits on.
- **Rules:** Figma (`gcPrdiT2s5VbO51zOdwT36`) is the design, never edited. EN/FR/AR for every string. No invented business rules: ask the owner. Test against dev (`https://dev.saimpexenterprise.com/api/`), never production.
- **Test phone** (adb device `10BD3L0EDG000AQ`) is the owner's own: check that `app.saimpex` is in front before every tap, and ask before using it if another app is open. It has a debug build from 8 Dec 17:26.
- **Another session may be working in the same folder.** Run `git branch --show-current` and `git status` before switching branches; don't switch away from someone's uncommitted work.

## State on 9 Dec

Dev was redeployed from backend `integration/v2` on 8/9 Dec (verified: store lists return `delivery_fee`). Backend `main` and `integration/v2` were identical after PR #302.

### Next step: phone re-test pass (needs a logged-in customer)

These are built and merged; re-test on the phone, then close or reopen:

| Task | What to check |
|---|---|
| [URGENT] Voice notes in the customer support chat | Help > Message us on an order: mic records and sends; voice plays. Backend migration `2026_12_08_090000_add_voice_url_to_admin_messages` must have run on dev. Stays open until the admin panel can play/send voice (Kiran). |
| [URGENT] Delivery charge on the restaurant list | Food list and Home cards show "50 MRU" / "Free delivery" after time and distance. Backend already verified. Needs the client's OK on the look. |
| BUG-012 Pushes for a customer cancel | Cancel an order: customer gets "Order Cancelled", vendor gets the cancel push. |
| R2-BUG-010 / "View Cart opens an empty cart" | Add a local store item / a dish, open View Cart: the cart shows it. |
| HS-07, HS-18, HS-19 | Home-cleaning Pay with wallet; a full slot shows "fully booked"; booking errors never show "slow connection" wrongly. |
| R2-BUG-014 Reschedule | Reschedule a pending booking from My Bookings. |
| BUG-024 All tile, BUG-027 Cancel rule, R2-BUG-043 out-of-zone message, M01 courier policy link | As described in each task's last comment. |
| R2-BUG-030 Local store categories | Tiles come from the server and filter the stores. |
| R3-BUG-014 / R2-BUG-058 Prescription totals | Quote checkout shows delivery fee, tax, coupon and To pay. |
| BUG-105 Grocery recent orders, BUG-026 grocery order detail, BUG-070 item count (lines), M08 cart limit message | As in each task. |
| Loading indicators | Water ADD spinner, booking Cancel spinner; task stays open for any screen still missing one. |

### Waiting on someone else (don't code yet)

- **Deep links from TikTok/Snapchat (URGENT):** Praveen to send the link domain, the Play app-signing SHA-256 and the Apple Team ID (asked on the task). Then ~2 days backend + app; ships in a store release, not a Shorebird patch.
- **Call option on the delivery booking screen (URGENT):** a mock was made for the client (Claude design canvas "Courier – Call us option", private to the account that made it). PR #114 "Courier: city dispatch with Appel direct and Sur la carte" (another session) may already cover it: check before building anything.
- **BUG-036 / BUG-057:** only whether the "% OFF" badge should read "Up to X% OFF".
- **BUG-091:** the Express laundry turnaround rule.
- **CAD 003, CAD 018, CAD 021, home placeholder/tiles/icons task, R2-BUG-051, R2-BUG-047, R2-BUG-055 (dark mode, not in scope):** need details or a decision; see each task.

### Data / admin, not app code

BUG-062 (vendor 35 "test" has Express on: switch it off in Admin), BUG-079 (restaurant cover photo), BUG-099 (water prices), CAD 017 (water description says 19L), BUG-101 (Gas tile in Admin), R2-BUG-063 (no water plans), HS-14 (test providers visible), R2-BUG-039 (admin panel booking IDs), R2-BUG-044 (needs the server status values).

### Owner decisions already made (don't ask again)

Cash offered on car wash / laundry / home cleaning (BUG-047, done). Closed store: block ADD (R2-BUG-050, done). Order item count = lines (BUG-070). Unfinished booking not kept after restart (BUG-095, closed). Chatbot button stays (BUG-063, closed). Bottom bar keeps 7 items (CAD 009, closed). Customer can only message the restaurant, not call (done).

## A first message for the new session

> Continue the Saimpex V2 customer-app Asana bug work. Read docs/HANDOFF_ASANA_BUGS.md, CLAUDE.md and docs/HANDOVER.md first. Dev is redeployed; do the phone re-test pass in the handoff's table (ask me before using the test phone if another app is open), then close or reopen each task in Asana with a comment. For any fix: branch from main, flutter analyze --no-pub, commit, push, PR into main, merge, pull. Backend changes go to praveensigo/saimpex-backend-new on integration/v2 with an API_CHANGELOG row.
