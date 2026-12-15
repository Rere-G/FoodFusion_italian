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

- _(none yet)_

## Requests for Claude Code

- [x] **Stage 5 — Test log and "How Task 2 is met" notes.** Done 2026-12-15, see *Status*.
  - Fill in `docs/testing.md` (actual result, pass/fail) and add tests for registration, login, password hashing, account lockout and password reset.
  - Write short notes on how Task 2 is met (password encryption 5 marks, lockout 5 marks), pointing to the code lines.
- [ ] **Stages 6–9** (each waits for your OK):
  - [ ] Stage 6 — Community cookbook saved to the database (posts, photo uploads, likes, comments).
  - [ ] Stage 7 — Contact form saved (`contact_messages`, `recipe_requests`, `feedback`).
  - [ ] Stage 8 — Real password reset (`password_resets`, one-time link valid 30 minutes).
  - [ ] Stage 9 — Site content (recipes, events, news, team, resources) read from MySQL instead of `data.js`. Optional.

## Requests for Claude chat

- [x] After Stage 5: check the test log and Task 2 notes against the brief. Done 2026-12-15, see *Status*.
- [ ] Whenever `sql/foodfusion.sql` changes: update the ERD so it matches.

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
