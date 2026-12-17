# Customer app: tasks to do

Note: based on the customer-app repo and `docs/HANDOFF_ASANA_BUGS.md`. Numbers refer to the 18-item action list. Status as of 9 Dec 2026.

## Completed

| # / Task | Result |
|---|---|
| 9 Restaurant delivery updates in the in-app log only | No customer-app change needed: backend PR #297 only changes the vendor side. |
| 11 Local bank fields replacing IBAN and SWIFT | No customer-app change needed: the customer app has no IBAN, SWIFT or bank fields. |
| R2-BUG-010 View Cart opens an empty cart | Passed on the phone, closed in Asana. |
| HS-07 Home-cleaning wallet payment | Passed ("wallet balance is not enough" message, cart kept), closed. |
| HS-19 Booking error / slow booking | Backend PR #314: booking now confirms in about 4 s (was 25 s), closed. |
| R2-BUG-014 Reschedule a pending booking | Passed (needed a backend fix too), closed. |
| BUG-024 All tile | Passed, closed. |
| BUG-027 Cancel rule | Closed after a code audit (Cancel only at status 1-2). |
| R2-BUG-043 Out-of-zone message | Passed, closed. |
| BUG-105 Grocery recent orders | PRs #123 and #125, closed. |
| BUG-026 Grocery order detail | PR #124, closed. |
| BUG-070 Item count | Passed, closed. |
| M08 Cart limit message | Passed on the phone ("You can order up to 192 of this item."); no Asana task found. |
| Loading indicators | Water ADD spinner passed; booking Cancel works. |
| Track map pins in Arabic (found while testing #5) | Store and home pins were swapped in Arabic. Fixed in PR #132 on all four tracking maps, phone-checked. |
| HS-18 Checkout errors shown as "slow connection" | Passed on the phone 9 Dec: Express Wash & Iron prices fine; 4th booking in a full slot shows "This slot is fully booked." Closed in Asana. |
| Product photo cut off in the item sheet (grocery, pharmacy) | PR #144: the sheet shows the whole photo instead of a crop. Passed on the phone 10 Dec (COCA COLA 33CL, SAIMPEX ZOUERATT). Store item cards keep the photo filling the card, by the owner's choice (whole-photo cards tried in PR #146, then reverted). |
| Product image search with Claude | Built (backend proxies Claude; every camera icon uses it). Phone-tested on every screen 5 Dec. Closed in Asana 10 Dec. |
| HS-14 Test service providers visible | 10 Dec: blocked Test Laundry, Test Car Wash, Test Home Cleaning, Home service1 in dev Admin; laundry list checked on the phone. Closed in Asana. |
| 10 Voice notes in the support chat | Both directions pass on dev (customer ↔ admin, played on the phone and in admin). Admin mic icon fixed (admin PR #98, deployed 11 Dec). Closed in Asana. |
| BUG-062 Express tile listed a test store | 11 Dec: blocked pharmacy "test" (id 35) in dev Admin; Express screen checked on the phone, no test store. Closed in Asana. |
| BUG-079 Restaurant page header showed a grey placeholder | App bug, not data: customer/restaurant/details sends no image, so the header got an empty string and never fell back to the card's photo. Fixed in restaurant_details_screen.dart; phone-checked 11 Dec (Le Méchoui du Ksar shows its cover). Closed in Asana. |
| BUG-099 Water: 0.5 L dearer than 1.5 L | Prices were right (0.5 L x 12 = 6 L for 110 MRU, 1.5 L x 6 = 9 L for 90 MRU); the supplier page cut the name before the pack size. Names now wrap to two lines (cards slightly taller). Phone-checked 11 Dec. Closed in Asana. |
| CAD 017 Water description said 19L on a 10L product | The text was the app's old built-in description, no longer used; the sheet shows only the product's own data. The 10L product no longer exists on dev. Phone-checked 11 Dec. Closed in Asana. |
| R2-BUG-063 Water: recurring / subscription order | Dev now has plans: SUBSCRIBE shows on 19 L Jug with Bottle (Source Tevragh Zeina) and opens the Subscription screen with the weekly plan. Phone-checked 11 Dec (no subscription placed). Closed in Asana. |
| R2-BUG-039 Bookings: booking ID consistency | Admin bookings lists showed only the numeric id; admin PR #99 shows the order code first (id underneath) and the all-services search finds by code. Checked on dev-admin 11 Dec. Closed in Asana. |
| R2-BUG-030 Local store / grocery category filter | Tiles come from the server and filter. Dev data changed so it shows: Test Local Store now sells only Phones & Accessories (items 28-32 blocked in Admin). Phone-checked 11 Dec: Phones shows 4 stores, Stationery 3. Closed in Asana. |

## Not completed

### Built, partly tested

| # / Task | Done so far | What is left |
|---|---|---|
| 5 Optional delivery code | Delivery PIN card checked in FR and AR (ORD-001745). | Switch off, lockout and legacy orders: needs Admin to turn the PIN off. |
| 8 Calling rules (in-app Agora calls) | Android tested both ways (7 Dec). Rules match SPX-ADM-02 item 15 (driver: in-app masked call, no chat; vendor: chat only; only SAIMPEX numbers dialled). 10 Dec: a second phone on the same account now stops ringing when the call is answered elsewhere, and an old accepted call no longer replays at launch (PR fix/call-answered-elsewhere). Same fix in the driver app (Saimpex-Delivery #81). | Two-phone test of the stop-ringing fix (needs a second phone). |
| 13 Delivery charge on the restaurant list | Works: lists and Home cards show "50 MRU". | Client's OK on the look. |
| 12 Call option on the delivery booking screen | Built (app PR #114, backend #303). Phone-tested 9 Dec: "Call to order" logs a phone order, opens the dialer with the server's dispatcher number, and the order shows "WAITING FOR YOUR CALL". | Admin must set the client's real Nouakchott dispatcher number (dev has +222 00000000), service area and prices. No app change needed. |
| R2-BUG-044 Orders list status matches tracking | Fixed (PR #131), list reloads after tracking and on resume. | Re-test with a real driver pickup. |
| BUG-012 Pushes for a customer cancel | Customer push verified. | Vendor push: needs a vendor device or login. |

### Blocked

| # / Task | Waiting on |
|---|---|
| 14 Deep links for TikTok and Snapchat (urgent) | Praveen: link domain, Play app-signing SHA-256, Apple Team ID. Then a store release. |
| 16 Grocery category tiles | Final grocery category list and approach (#15, #16). |
| R3-BUG-014 / R2-BUG-058 Prescription quote totals | A dev pharmacy vendor login. |
| BUG-085 Prescription in My Orders > All | Same: a quoted prescription. |
| BUG-101 Gas tile on Home | Deferred (owner, 10 Dec): Home tile to be built later. Gas is reachable under Services meanwhile. |
| M01 Courier policy link | Decision: where the link should show and whether a policy text exists. |
| BUG-036 / BUG-057 "% OFF" badge | Decision: should it read "Up to X% OFF"? |
| BUG-091 Express laundry turnaround | Decision on the rule. |
| CAD 003, CAD 018, CAD 021, home placeholder/tiles/icons, R2-BUG-051, R2-BUG-047 | Details or a decision. |
