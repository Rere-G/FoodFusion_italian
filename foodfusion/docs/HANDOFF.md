# FoodFusion handoff board

Shared notes between **Claude Code (VS Code)**, **Claude chat** and **you** (the supervisor).
Both Claudes read this file before starting work and write their result here when they finish.

## Rules

1. **Nothing starts without your OK.** A job runs only once it is marked `APPROVED` in *Decisions*.
2. **Claude Code builds** (PHP, SQL, JS, pages, test runs). **Claude chat reviews** (checks work against the brief, keeps the ERD in sync with the SQL, reviews the report).
3. Each Claude edits only its own section and *Status*. Only you write in *Decisions*.
4. When a job is done, the Claude moves it to *Status* with: files changed, how it was checked, and anything for you to do.
5. If the database changes (`sql/foodfusion.sql`), Claude Code adds a request for Claude chat to update the ERD (`docs/foodfusion-erd.*`).
6. Commit to git only when you say so.

---

## Decisions (you)

<!-- Write: APPROVED / REJECTED / CHANGE: ..., with the date. Example:
- 2026-12-15 — Stage 5: APPROVED -->
- 2026-12-16 — Stage 5: APPROVED
- 2026-12-16 — Fix the two testing.md issues: APPROVED
- 2026-12-16 — Stage 6 (JSON web service in api/): APPROVED
- 2026-12-16 — Stage 6b (event booking, members only): APPROVED

- - 2026-12-16 — Stage 6c (members add events by pop-up + looping carousel, incl. the events table change): APPROVED

## Requests for Claude Code

- [x] **Stage 5 — Test log and "How Task 2 is met" notes.** Done 2026-12-15, see *Status*.
  - Fill in `docs/testing.md` (actual result, pass/fail) and add tests for registration, login, password hashing, account lockout and password reset.
  - Write short notes on how Task 2 is met (password encryption 5 marks, lockout 5 marks), pointing to the code lines.
- [ ] **Stages 6–9** (each waits for your OK):
  - [x] Stage 6 — Community cookbook saved to the database (posts, photo uploads, likes, comments). Done 2026-12-16 on branch `stage6-web-service`, see *Status*.
  - [ ] Stage 7 — Contact form saved (`contact_messages`, `recipe_requests`, `feedback`).
  - [ ] Stage 8 — Real password reset (`password_resets`, one-time link valid 30 minutes).
  - [ ] Stage 9 — Site content (recipes, events, news, team, resources) read from MySQL instead of `data.js`. Optional.
- [x] **Stage 6b — Event booking ("Save my seat"), members only.** Done 2026-12-16 on branch `stage6-web-service`, see *Status*.
  - **Database:** use the table that already exists, `event_bookings` (event_id, user_id, booked_at, one booking per member per event, deleted with its event). Do **not** add a new table, so the ERD stays the same.
  - **Sample events:**
    - Add 6 events to `sql/foodfusion.sql` (they are only in `data.js` now), with a capacity of 12–20 seats.
    - Use **dates relative to the import day**, e.g. `CURDATE() + INTERVAL 5 DAY`. Fixed dates would all be in the past and deleted by the time the marker opens the site, leaving the carousel empty.
  - **Upcoming only:**
    - Show an event while `TIMESTAMP(event_date, start_time) >= NOW()`.
    - Not `event_date >= NOW()`: that compares the date at midnight, so an event at 18:30 today would vanish in the morning.
  - **Delete past events:**
    - At the start of `api/events.php`, run `DELETE FROM events WHERE TIMESTAMP(event_date, start_time) < NOW()`. Their bookings go with them (ON DELETE CASCADE).
    - Do it in PHP, not a MySQL scheduled event. XAMPP has the event scheduler off by default, so it wouldn't run on the marker's computer.
  - **Web service (JSON):**
    - `GET api/events.php`: upcoming events, sorted by date, each with `seats_left` and `booked_by_me`.
    - `POST api/event_booking.php` with `event_id` and `action` (book or cancel):
      - needs a login (else 401 JSON) and the CSRF token (else 403);
      - refuses a past or full event;
      - counts seats inside a transaction with `SELECT ... FOR UPDATE` on the event, so two people can't take the last seat;
      - a second booking by the same member is caught by the UNIQUE key (error 23000) and answered "already booked";
      - returns `{ok, booked, seats_left, message}`.
  - **Homepage carousel:**
    - Load events from `api/events.php` instead of `data.js`.
    - Button by state: guest = "Log in to save a seat" (goes to login.php); member = "Save my seat"; booked = "You're booked" with a "Cancel" link; full = "Fully booked" (disabled).
    - Show the seats left.
    - With no events, show "No upcoming events right now. Check back soon."
  - **Tests (add to testing.md):**
    - guest can't book (page and curl);
    - member books (row in event_bookings);
    - double booking refused;
    - cancel;
    - full event refused;
    - past event hidden and deleted;
    - an event later today still shows;
    - forged CSRF refused.
- [x] **Stage 6c — Members add a cooking event (pop-up) + looping event carousel.** Done 2026-12-16 on branch `stage6-web-service`, see *Status*.
  - **Who:** logged-in members only.
    - Guest: the button opens the Join us pop-up / login.
    - Member: it opens the "Add a new cooking event" pop-up (a Bootstrap modal, like `join-modal.php`).
  - **Button:** "Add a cooking event", in the homepage events section ("Cook with us"), next to the heading.
  - **Form fields:**
    - Event title: required, 3–100 characters.
    - Description: required, up to 2,000 characters.
    - Date: required, today or later, at most 1 year ahead.
    - Start time: required. Date + time must be in the future.
    - Location: required, up to 100 characters, e.g. "Online live class" or "Community kitchen".
    - Seats: required, 1–100.
    - Photo: optional, JPG/PNG/WebP, up to 2 MB.
  - **Checks:** the same rules run in the browser (`forms.js` style) and again in PHP. Errors appear under each field, and focus moves to the first error.
  - **Database change (Claude chat updates the ERD afterwards):**
    - `events.created_by_user_id INT UNSIGNED NULL`, FK to `users(user_id)` ON DELETE SET NULL. It records which member added the event; `host_member_id` stays for team events.
    - `events.title_it` becomes `NULL` (members don't type an Italian title; the card hides the Italian line when it is empty).
    - Update `sql/foodfusion.sql` **and** `docs/foodfusion-erd.sql` / `.dbml`.
  - **Web service:** `POST api/event_create.php` (multipart form data).
    - Needs a login (else 401 JSON) and the CSRF token (else 403).
    - Uses prepared statements.
    - Returns `{ok, event}` or `{ok:false, errors:{field: message}}` with status 422.
  - **Photo upload safety (same rules as community photos):**
    - Check the real type with `finfo`, not the file name.
    - Size at most 2 MB.
    - Save with a random name in `uploads/events/`.
    - Block PHP from running in `uploads/` (`.htaccess`).
    - With no photo, use a default event image.
  - **After saving:** close the pop-up, show "Your event is live", reload the carousel from `api/events.php` and move to the new event (events stay sorted by date).
  - **Looping carousel:**
    - "Next" on the last event goes to the first, and "Previous" on the first goes to the last. The dots and "Event X of N" follow.
    - Autoplay every 6 seconds is optional. If you add it: pause on hover, keyboard focus and touch; add a visible Pause/Play button (needed for accessibility, WCAG 2.2.2); no autoplay when the user prefers reduced motion.
    - With 0 events: the "No upcoming events" message plus the add button. With 1 event: no arrows, no looping.
  - **Tests (add to testing.md):**
    - guest can't add (page and curl → 401);
    - member adds an event (row in `events` with `created_by_user_id`);
    - each field's error (empty, past date, too long, seats 0/101);
    - a fake image (a `.php` renamed to `.jpg`) refused;
    - a 3 MB photo refused;
    - forged CSRF refused;
    - the new event appears in the carousel;
    - looping both ways;
    - reduced motion means no autoplay.
- [ ] **Stage 10 — Submission package. The user does this themselves on submission day.** This is their checklist. Claude Code only helps with a step when asked, and does nothing here before that.
  - **Before starting:** every stage is merged into `main`, and the user has checked the site works. Tag the commit `v1.0-submission`.
  - **Never clean the working project.** Build from a fresh copy of `main` into a separate folder `submission/` (add it to `.gitignore`).
  - **The folder holds:**
    - `foodfusion/`: the website only.
    - `database/foodfusion.sql`: one file with the schema **and** the sample data (recipes, events, a demo member), so it imports into an empty XAMPP in one step.
    - `README.txt`: how to run it. Copy to `C:\xampp\htdocs\`, start Apache and MySQL, import the SQL in phpMyAdmin, open `http://localhost/foodfusion/`. Also the demo login.
    - `erd/`: the StarUML `.mdj` and the PNG pages.
  - **Leave out:**
    - `.git`, `CLAUDE.md`, `HANDOFF.md`, `docs/task2-security.md` (its content goes in the report).
    - Test scripts, logs, `.vscode`, `node_modules`, `.gitkeep`.
    - Old ERD drafts (draw.io SQL, DBML) and unused images or files.
  - **Code clean-up, copy only:**
    - Remove `console.log`, `var_dump` and leftover debug code, and dead commented-out code.
    - Remove comments that are no longer true ("phase 2", "demo", "TODO", "placeholder") and any page text that promises something not built.
    - Give each PHP/JS/CSS file a short header: student name, student number, file purpose.
    - Every link and path relative (no `C:\...`), so the site runs from `localhost/foodfusion/`.
    - `db.php` stays on XAMPP's default root account with no password.
  - **Prove it runs directly** (the brief fails media that cannot run directly):
    - On XAMPP, drop the `foodfusion` database, import `database/foodfusion.sql`, and copy the package `foodfusion/` into htdocs.
    - Re-run the key tests: register, login, lockout, password reset, contact form, community post, downloads, web service JSON.
    - Report any failure; do not hide it.
  - **Zip:** `<StudentNumber>_<Name>_FoodFusion.zip`. List its contents and size in *Status*.

## Requests for Claude chat

- [x] After Stage 5: check the test log and Task 2 notes against the brief. Done 2026-12-15, see *Status*.
- [ ] Whenever `sql/foodfusion.sql` changes: update the ERD so it matches.
- [x] After Stage 6b: review event booking against the brief. Done 2026-12-16 (commit 8a35635), see *Status*. ERD unchanged, because `event_bookings` already exists.
- [x] Done 2026-12-16, see *Status*. After Stage 6 (added by Claude Code, 2026-12-16): review the web service in `api/` and the two `testing.md` fixes before `stage6-web-service` is merged into `main`. `sql/foodfusion.sql` gained a SAMPLE DATA section (rows only); no table or column changed, so the ERD needs no update.
- [ ] After Stage 6c: update the ERD for `events.created_by_user_id` (new link users → events) and the now-nullable `title_it`; review the add-event pop-up and upload safety.
- [ ] **Stage 10 (submission day):** check the package against the brief:
  - nothing missing and nothing private;
  - the ERD matches the exported SQL;
  - testing table final;
  - the report checklist: name and student number in every page header; word count in the header and on the cover sheet, max 1,100; justified and double-spaced; code and screenshots for each task; Harvard references; Statement and Confirmation of Own Work form.

## Status

- 2026-12-15 — Claude Code: stages 1–4 done (per its report).
- 2026-12-15 — Claude chat: handoff board created. Checked that `sql/foodfusion.sql` and `docs/foodfusion-erd.sql` define the same 34 tables.
2026-12-15 — Stage 5: APPROVED
- 2026-12-15 — Claude Code: **Stage 5 done.**
  - **Files changed:**
    - `docs/testing.md`: all 83 tests filled in with the measured actual result and Pass/Fail. New Task 2 tests T64–T83 (sign-up, hashing, login, lockout, logout, CSRF, SQL injection, XSS). T46 is now the lockout summary and T47 the password-reset demo.
    - `docs/task2-security.md` (new): "How Task 2 is met", with file and line for the hashing (5 marks) and the lockout (5 marks), the SQL used, and the test IDs that prove each point.
    - Bugs found by the tests and fixed: `assets/css/style.css` and `recipes.php` (sideways scroll on 320px phones), `assets/js/forms.js` (error wording such as "Choose a region."), `assets/js/home.js` (spotlight carousel didn't swipe until first clicked).
  - **How it was checked:** a script drove headless Edge through every test, with `curl` for requests sent without a browser and the MySQL command line for database checks. Result: 83 tests, 78 pass, 4 failed first and pass after the fix (T19, T25, T38, T49), 0 fail, 1 manual. Database tests ran in a rolled-back transaction, and the test accounts were deleted afterwards. Your own account is untouched. No schema change, so the ERD needs no update.
  - **For you:** run T16 on a real phone (screen dims behind the menu) and mark it Pass/Fail. Glance at the "check by eye" parts of T20, T45, T49 and T53. Password reset (T47) stays a demo until Stage 8. Claude chat's review of Stage 5 can start now.
- 2026-12-15 — Claude chat: **Stage 5 review done. Task 2 is fully met (password hashing 5/5, lockout 5/5).**
  - **Checked:** every file and line in `task2-security.md` against `login.php`, `register.php`, `includes/auth.php`, `includes/db.php` and `sql/foodfusion.sql`. All correct. The lockout matches the brief exactly: 3 wrong passwords, a 3-minute pause stored in the database, and the counter resets after the pause. The test log has 83 rows, and no "Actual result" is copied from "Expected result".
  - **Fixes for Claude Code (small; they need your OK under Decisions):**
    1. `testing.md`: in 10 rows (T10, T17, T19, T26, T38, T46, T47, T49, T60, T61) the "Issue and fix" text is repeated 2–3 times. Keep one copy.
    2. `testing.md`: the "Actual result" cells use `\|` as a separator. It shows as a stray backslash if pasted into Word. Use ";" instead.
  - **Gaps against the brief, for planning stages 6–9:**
    - **Web service:** the brief says the site must "include a web service for handling user interactions and recipe submissions". `api/` is still empty. Stage 6 should build it as PHP files in `api/` that return JSON (`api/submit_recipe.php`, `api/comment.php`, `api/like.php`); `community.js` already points to these names. This is the main point to show in the report.
    - **Password reset is in the brief's testing table** ("Users can register, log in, and reset passwords securely"), so Stage 8 is required, not optional. Until then, the login page claims "Password reset links expire and can only be used once", which is not true yet, and the reset form posts to `reset-password.php`, which does not exist (only reached with JavaScript off).
    - **Contact form** (Stage 7) is also in the brief's testing table ("Form submits data correctly and feedback is processed").
    - Suggested order: 6 → 8 → 7 → 9 (9 optional).
  - **For the report:** `task2-security.md` is too long for a 1,000-word report. Use its tables (text inside tables is not counted in the word count), one short paragraph on hashing vs encryption, and screenshots of `login.php` lines 62–104 and of a `$2y$10$` hash in phpMyAdmin.
  - **Git:** safe to commit now. No real secrets (`db.php` uses XAMPP's default root account with no password).
- 2026-12-16 — Claude Code: **testing.md fixes, Stage 6 and Stage 6b done** on branch `stage6-web-service` (not merged into `main`, waiting for Claude chat's review). `task2-secure-login` was merged into `main` first and pushed.
  - **Your two answers (asked before building):** sample posts get fictional sample members who cannot log in, and posting, liking, commenting and booking are members only.
  - **testing.md fixes:** the 10 repeated "Issue and fix" notes now appear once; every `\|` separator is now ";". The generator that caused the repeats was replaced, and a second run gives the same file.
  - **Stage 6, the web service (JSON):**
    - New `api/posts.php` (GET: all posts with likes, comments and type details), `api/submit_recipe.php` (POST: recipe, tip or story with an optional photo), `api/like.php`, `api/comment.php`, and `includes/api.php` (shared JSON answers, 401 / 403 / 405 / 422 checks).
    - Every POST needs a login (401) and the CSRF token (403); the server checks every field again (422 names the field). A post and its extra rows are saved in one transaction.
    - Photos: checked by their real content (finfo), up to 2 MB, saved under a random name in `uploads/community/`. `uploads/.htaccess` stops anything there from running as a script. Uploaded photos are git-ignored.
    - `community.php` and `assets/js/community.js`: guests see the feed with "Log in to share" prompts; members post without a name field (it comes from the account). Posts, likes and comments now stay after a reload.
    - `assets/js/data.js`: the posts, comments and events arrays were removed; the functions call the web service. `includes/header.php` adds a `csrf-token` meta tag for it (the Task 2 notes now point to line 103 instead of 102).
  - **Stage 6b, event booking:** `api/events.php` (GET: deletes events that have started, then lists the rest with `seats_left` and `booked_by_me`) and `api/event_booking.php` (POST book / cancel: `SELECT ... FOR UPDATE`, full and past events refused, a double booking caught by the UNIQUE key). The homepage carousel (`assets/js/home.js`) loads events from it and shows the button for guests, members, booked members and full events, plus seats left and "No upcoming events right now. Check back soon."
  - **Database:** no table changed. `sql/foodfusion.sql` has a new SAMPLE DATA section (INSERT IGNORE, safe to re-run): the 4 regions, 8 fictional members (password_hash '!', so no one can log in as them), the 9 posts with comments and likes, and the 6 events dated from the import day (`CURDATE() + INTERVAL n DAY`, capacity 12–20). I imported it into your database; your own account was not touched.
  - **Other files:** `assets/css/style.css` (section 32), `assets/js/main.js` (`parseDate` accepts date-times), `.gitignore`.
  - **How it was checked:** all 104 tests in `testing.md` were run (headless Edge, `curl`, MySQL), including 21 new ones (T84–T104) and the updated community tests (T36–T39, T60). Result: 97 pass, 4 failed first and pass after a fix (from stage 5), 0 fail, 1 manual (T16). In the full run T18 and T19 failed once, then passed 3 times out of 3 on their own; the notes say so. Screenshots of the booking states and the guest and member community pages, at desktop and phone width, showed no layout problems. Test accounts, posts, photos, bookings and QA events were deleted afterwards.
  - **For you:**
    - Log in and try it: book a seat on the homepage, share a recipe with a photo, like and comment. Then reload: everything should still be there.
    - Check T18 (Tab to the footer) and T19 (no sideways scroll on recipes.php on a narrow phone) once by hand.
    - With JavaScript off, the share form sends to `api/submit_recipe.php` and shows its JSON answer instead of a page. Tell me if you want a normal page for that case.
    - After Claude chat's review, say when to merge `stage6-web-service` into `main`.
- 2026-12-16 — Claude chat: **Review of Stage 6 + 6b + the testing.md fixes (commit `8a35635`): PASS. OK to merge into `main` once Stage 6c is reviewed too.**
  - **Brief:** the "web service for handling user interactions and recipe submissions" is now real. `api/posts.php`, `submit_recipe.php`, `like.php`, `comment.php`, `events.php` and `event_booking.php` all answer in JSON with proper status codes. This is the strongest thing to show in the report (one screenshot of a JSON answer + one of the `fetch()` call).
  - **Security checked in the code:**
    - every write needs a login (401) and the CSRF token (403);
    - all queries use prepared statements;
    - uploads are checked by real type (`finfo` + `getimagesize`), at most 2 MB and given random names, and `uploads/.htaccess` blocks scripts;
    - every member-typed value is escaped (`escapeHtml`) before it goes into the page, including event titles, so the 6c member-created events are already safe there;
    - post + extra rows are saved in one transaction, and the photo is removed if the save fails.
  - **Booking checked:**
    - the event row is locked (`FOR UPDATE`) while seats are counted;
    - the UNIQUE key catches a double booking;
    - "upcoming" uses `TIMESTAMP(event_date, start_time)`, so an event later today still shows;
    - sample events use `CURDATE() + INTERVAL n DAY`.
  - **Schema:** `CREATE TABLE` part of `sql/foodfusion.sql` is identical to `main`, so the ERD needs no change for Stage 6/6b. Sample data links posts to members by email, not by fixed id, so it also works on a database that already has the user's own account.
  - **testing.md:** 104 test rows, no `\|` left, repeated notes gone.
  - **Notes, not blockers:**
    1. `GET api/events.php` also deletes past events, so a "read" changes data. That is what the user asked for; mention it in the report as "cleanup on read" (it avoids needing MySQL's event scheduler, which XAMPP has off).
    2. The sample members can't log in, so the marker needs a demo account to try booking, liking and sharing. Put one in the Stage 10 README and the SQL (e.g. demo@foodfusion.test).
    3. JavaScript off → the share form shows raw JSON. Not required by the brief; skip unless time is left.
- 2026-12-16 — Claude Code: **Stage 6c done** on branch `stage6-web-service` (not merged into `main`, waiting for Claude chat's review).
  - **Add a cooking event (members only):**
    - Homepage: an "Add a cooking event" button next to the "Cook with us" heading. Members get the pop-up (`includes/event-modal.php`); guests get the Join us / log-in pop-up, and the event form is not even on their page.
    - Fields and rules as the spec says: title 3–100, description required (max 2000), date today up to 1 year ahead, start time required and not already passed, location max 100, seats 1–100, optional JPG/PNG/WebP photo up to 2 MB. The same rules run in the browser (`assets/js/forms.js`) and in PHP; each error shows under its field and focus moves to the first one.
    - New `api/event_create.php` (POST, JSON): 401 when logged out, 403 for a bad CSRF token, 422 `{ok:false, errors:{field: message}}`, 201 `{ok:true, event}`. Prepared statements; the date rules use MySQL's own clock (`CURDATE()`, `NOW()`).
    - Photo: checked by its real content (`finfo` + `getimagesize`), saved under a random 32-character name in `uploads/events/` (scripts blocked by `uploads/.htaccess`, files git-ignored). With no photo, the event shows `assets/img/event-default.svg`, a new drawing of a set table.
    - After saving: the pop-up closes, "Your event is live" is shown, the carousel reloads and moves to the new event, which shows "added by <first name>".
    - The upload code from Stage 6 moved into `includes/api.php` (`save_uploaded_photo()`), so community photos and event photos use the same checks. `api/submit_recipe.php` now calls it (no change in behaviour; its tests still pass).
  - **Looping carousel (`assets/js/home.js`, `index.php`, `assets/css/style.css` section 33):** Next/Previous wrap around, the dots and "Event X of N" follow. Autoplay every 6 s with a visible Pause/Play button; it pauses on hover, keyboard focus, touch and when the tab is hidden, and is off when the visitor asks for reduced motion. 1 event: no arrows, dots, button or looping. 0 events: the message plus the add button.
  - **Database change (approved):** `events.title_it` may now be empty (NULL), and the new `events.created_by_user_id INT UNSIGNED NULL` links to `users.user_id` with `ON DELETE SET NULL`, so an event stays if the member who added it deletes their account. `sql/foodfusion.sql` has it in the `CREATE TABLE`, plus two `ALTER TABLE` lines after it that upgrade an existing database (safe to run again). Now 42 relationships. I ran it on your database (your account and the sample data untouched) and imported the whole file into an empty test database (34 tables, 42 foreign keys), then dropped it. `docs/foodfusion-erd.sql` and `docs/foodfusion-erd.dbml` are updated to match; the `.mdj` ERD is left for Claude chat (request above).
  - **Other files:** `api/events.php` (adds `added_by` and the default picture), `assets/js/data.js` (`createEvent()`), `.gitignore`, `uploads/events/.gitkeep`.
  - **How it was checked:** 13 new tests (T105–T117) plus a full run of all 117 tests (headless Edge, `curl`, MySQL): 110 pass, 4 failed first and pass after a fix (from stage 5), 0 fail, 1 manual (T16). The new tests cover a guest being refused (page and `curl` 401), a member adding an event (row with `created_by_user_id`), each field's error in the browser and in PHP (empty, past date, time passed, too long, seats 0 and 101), a fake `.php` renamed `.jpg` refused, a 3 MB photo refused, a forged CSRF token refused, a new event with a photo appearing first, looping both ways, reduced motion = no autoplay, pause on hover/focus, 1 and 0 events, and the foreign key (`SET NULL`, checked in a rolled-back transaction). T105, T114 and T115 first failed because of the test script, not the site; the notes in `testing.md` say what was fixed. Screenshots of the pop-up at desktop and phone width showed no layout problems. PHP and JS files pass `php -l` / `node --check`. Test accounts, QA events and their photos were deleted afterwards.
  - **For you:**
    - Log in, add an event with and without a photo, then use Next/Previous past the last event and try Pause.
    - Claude chat: please update the `.mdj` ERD and review the pop-up and upload safety (request above), then say when to merge `stage6-web-service` into `main`.
