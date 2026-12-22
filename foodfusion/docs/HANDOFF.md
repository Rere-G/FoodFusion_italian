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
7. Testing: during a stage, run only the new tests and the tests for the area you changed. Run the full suite only when the user says "merge" (before merging into main) or asks for it. Write in Status which tests you ran.
---

## Plan to the deadline (set 2026-12-18: 25 days, 35 hours of the user's time)

| Week | Dates | Milestones | Hours |
|---|---|---|---|
| 1 | 18–24 Dec | Stage 9a + 9b (recipes from MySQL, members add/share recipes); Stage 8 (password reset) | 9 |
| 2 | 25–31 Dec | Stage 7 (contact form saved); Stage 9c (news, team, resources from MySQL, download log, Save recipe); finishing (demo account, final ERD, full test run, merge) | 8.5 |
| 3 | 1–7 Jan | **Code freeze 1 Jan** (bug fixes only). Screenshots of every page and the ERD; report first draft (Task 5) | 8.5 |
| 4 | 8–11 Jan | Report polish + 20-row testing table; submission package (Stage 10); 4 h buffer | 9 |

- Rule: if week 2 runs late, drop Stage 9c first (optional). Stages 8 and 7 are required by the brief's testing table.
- The user's hours go on approving, trying each stage, and writing the report in their own words. Claude Code builds; Claude chat reviews.

## Decisions (you)

<!-- Write: APPROVED / REJECTED / CHANGE: ..., with the date. Example:
- 2026-12-15 — Stage 5: APPROVED -->
- 2026-12-16 — Stage 5: APPROVED
- 2026-12-16 — Fix the two testing.md issues: APPROVED
- 2026-12-16 — Stage 6 (JSON web service in api/): APPROVED
- 2026-12-16 — Stage 6b (event booking, members only): APPROVED

- - 2026-12-16 — Stage 6c (members add events by pop-up + looping carousel, incl. the events table change): APPROVED
- 2026-12-16 — Stage 6d (fix the cut-off event pop-up + redesign as in Claude chat's mockup): APPROVED
- 2026-12-16 — Stage 9a (recipes from MySQL): APPROVED
- 2026-12-16 — Stage 9b (members add + share recipes, incl. the two database changes): APPROVED
- 2026-12-22 — Stage 9d (community-driven homepage, share any recipe, bowl fix, drop news tables, demo trends): APPROVED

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
- [x] **Stage 6d — Fix and redesign the "Add a cooking event" pop-up.** Done 2026-12-16 on branch `stage6-web-service`, see *Status*.
  - **Bug, fix first:** the photo field and the "Add the event" button can't be reached on normal screens (e.g. 1366×768). The modal uses `modal-dialog-scrollable`, but the form isn't a `.modal-body`, and `.event-modal .modal-content` has `overflow: hidden`, so the rest of the form is cut off with no scrollbar. The tests passed only because the test browser window was very tall.
    - Make the fields area scroll (`.modal-body`).
    - Keep the header and an action bar (`.modal-footer` with Cancel + "Add the event") always visible.
    - Re-test at 1366×768, 1280×720 and 375×667.
  - **Layout (desktop ≥ 992px), two panels like the Join us pop-up:**
    - **Left (marine):** a "Live preview" of the event poster exactly as the carousel shows it: photo or the default tablecloth picture, weekday, big day number, month, title, "location, time · N seats". It updates as the member types, picks a date or chooses a photo.
    - **Right (cream):** the form in three small groups with icon labels: **What** (title; description with a live "0 / 2000" counter), **When** (date + start time side by side), **Where and how many** (location chips + seats).
    - **Smaller header:** "Add a cooking event" + "Cuciniamo insieme" in sable italic, then the round sable close button.
  - **Location:**
    - Chips: "Online live class", "Online cook-along", "Community kitchen", "Other…". "Other…" shows a text box.
    - Use real radio buttons styled as chips, so keyboard and screen readers work.
    - The server rules stay the same.
  - **Seats:** − / number / + stepper, 1–100, default 12. Same look and code pattern as the cook-along servings stepper.
  - **Photo:**
    - A large dashed drop zone: "Drag a photo here or browse", with "JPG, PNG or WebP, up to 2 MB" under it.
    - It works with drag-and-drop, click, and keyboard (Enter/Space).
    - After choosing: a thumbnail, the file name, and "Remove photo". Reuse the community post photo preview code.
    - Type and size are checked in the browser with a clear error under the zone; the server checks stay as they are.
  - **Phones (< 992px):** one column. The preview becomes a small strip above the action bar, or is hidden. No sideways scroll at 320px.
  - **Style:** reuse the site's tokens (navy 3px borders, cream, marine, sable, the red primary button `#B23E10`, display font for the title). No new colours.
  - **Accessibility:**
    - Focus moves to the title field on open and back to the "Add a cooking event" button on close.
    - Errors stay under each field.
    - The live preview is `aria-hidden` (it repeats the form).
    - Visible focus rings.
  - **Tests:** update T105–T117 where needed and add:
    - the photo field and button are reachable at 1366×768 and 375×667;
    - drop a photo, and the preview shows;
    - Remove photo works;
    - choosing "Other…" asks for a location;
    - the seats stepper limits are 1 and 100;
    - the live preview updates.
- [x] **Stage 9a — Recipes come from MySQL (no visible change).** Done 2026-12-18 on branch `stage9-recipes`, see *Status*.
  - **Why:** all 19 recipes live only in `assets/js/data.js`. The recipe tables exist but are empty, and so are the lookup tables (courses, difficulty_levels, dietary_preferences, units, ingredients). The Recipe Collection must come from the database.
  - **Sample data:**
    - Add to `sql/foodfusion.sql` (`INSERT IGNORE`, safe to run again): all lookup rows, then the 19 recipes with their `recipe_ingredients` (metric and US amounts, units, preparation, note such as "To taste"), `recipe_steps` (with `time_minutes`) and `recipe_dietary_preferences`.
    - Keep `featured_order` and `map_pick_order` as they are today.
    - Convert `data.js` with a script, not by hand, and check the counts match.
  - **Web service:** `GET api/recipes.php` (list: the fields the cards and filters need) and `GET api/recipes.php?id=N` (one recipe with ingredients and steps), in the same JSON shape `data.js` uses now, so the page scripts barely change.
    - Step text keeps its `{n}` ingredient placeholders, so the servings scaler still updates amounts inside the steps.
  - **Pages:** `recipes.php`, `recipe.php` and the homepage sections (featured spotlight, region map dishes, Latest recipes) read from the web service; remove the recipe array from `data.js`. An unknown id still shows the "recipe not found" page.
  - **Check:** every recipe page looks the same as before (servings scaler, Metric/US, cook-along steps and suggested times, filters, counts in the "Il menù" bar). Run the full test suite at the end.

- [x] **Stage 9b — Members add recipes to the collection and share them to the Community Cookbook.** Done 2026-12-20, see *Status*. Same branch, after 9a.
  - **Database changes** (Claude chat updates the ERD afterwards):
    - `recipes.created_by_user_id INT UNSIGNED NULL`, FK `users(user_id)` ON DELETE SET NULL. NULL = FoodFusion's own recipes.
    - `community_posts.recipe_id INT UNSIGNED NULL`, FK `recipes(recipe_id)` ON DELETE CASCADE, plus `UNIQUE (user_id, recipe_id)`. A post with `recipe_id` is a shared collection recipe; a member can share the same recipe only once.
    - Update `sql/foodfusion.sql` (with safe upgrade lines, like 6c), `docs/foodfusion-erd.sql` and `.dbml`.
  - **Button:** on `recipes.php`, next to the filters: "Add your recipe".
    - Members: it opens the pop-up.
    - Guests: Join us / log in.
  - **The pop-up form follows the recipe page from top to bottom**, so every field the member fills shows up in the same place on their recipe page. Use the same frame as the event pop-up from 6d (scrolling body, fixed action bar, live preview of the recipe card on desktop). Fields:
    1. **Photo:** drop zone (same code as events), optional, with the default picture otherwise. Plus "Describe the photo" (for screen readers); if empty, use "Photo of <title>" for `image_alt`.
    2. **Italian name** (`title`, 3–120) and **English name** (`title_en`, 3–120): the page shows "Arancini" over "Fried stuffed rice balls".
    3. **Region** (4 chips) and **course** (5 chips: Antipasto, Primo, Secondo, Contorno, Dolce): the "The Islands · Antipasto" line.
    4. **Short description** (20–300 characters): the paragraph under the title.
    5. **Total time:** hours + minutes stepper or two small fields, saved as `time_minutes`. Optional "time note" (e.g. "chill 6 hr") saved as `time_note`.
    6. **Difficulty:** 3 chips, Easy / Medium / Hard.
    7. **Serves:** stepper 1–12, default 4, saved as `base_servings`.
    8. **Dietary preferences:** multi-select chips from `dietary_preferences`.
    9. **Ingredients:** "smart lines", see below.
    10. **Method:** one step per line, 1–30 steps. A line may end with a time like "(18 min)", which is saved to `recipe_steps.time_minutes` and shows as "Suggested time: 18 min" in the cook-along.
    11. **"Also share it in the Community Cookbook"** checkbox, with an optional "Say something about it" box (the post's body).
    - Every rule is checked in the browser and again in PHP; errors go under each field.
  - **The unique extra (no database change): smart ingredient lines with a live scaling check.**
    - The member types ingredients naturally, one per line: "400 g spaghetti", "2 eggs, beaten", "1½ cups stock", "Salt to taste".
    - As they type, each line is shown split into amount / unit / ingredient / preparation, with the converted amount underneath (400 g → 14.1 oz).
    - A small "Try it: 2 · 4 · 8 servings" toggle shows the list scaled, so the member sees their recipe will work with the servings scaler and the Metric/US switch on the recipe page.
    - Saved into the existing columns: `ingredients.name` (looked up, or inserted once), `metric_qty`/`metric_unit_id`, `us_qty`/`us_unit_id` (converted on the server with one shared table of factors), `preparation` (text after the comma) and `note` ("to taste", "for frying").
    - A line the parser can't read is kept as a note-only ingredient. It is never refused, only marked "won't scale".
  - **Web service:**
    - `POST api/recipe_create.php`: login + CSRF; everything saved in one transaction (recipe, ingredients, steps, diets, and the community post if ticked); the photo is removed if anything fails; 422 with errors per field.
    - `POST api/recipe_share.php`: share one of my recipes later; refused if it's not mine or already shared.
    - `POST api/recipe_delete.php`: only my own recipe; its shared post goes too (CASCADE); the photo file is deleted.
  - **After saving:**
    - The member lands on their new recipe page with "Your recipe is in the collection".
    - The recipe shows in `recipes.php` with a "Your recipe" badge (for its owner), and "added by <first name>" on the card and the recipe page.
    - The homepage "Latest recipes" shows the newest 4 by `created_at`, with the "New" badge.
  - **On the member's own recipe page:**
    - "Share to Community Cookbook" (hidden once shared; it says "Shared, see the post").
    - "Delete recipe", with an in-page confirm panel, not `confirm()`.
  - **Community feed:** a shared recipe appears as a post with the member's text and a "Shared recipe" card: photo, title, "region · difficulty · time", and "View recipe →" linking to `recipe.php?id=N`. Likes and comments work as on other posts.
  - **Tests:**
    - guest can't add (page + curl 401);
    - add a full recipe; it appears in the collection, first in Latest recipes and on its own page;
    - the servings scaler and Metric/US work on the new recipe;
    - smart lines parse "400 g", "1½ cups", "2 eggs, beaten" and "Salt to taste";
    - an unreadable line is kept as a note;
    - a step time shows in the cook-along;
    - share via the checkbox and via the button later; a second share is refused;
    - someone else's recipe can't be shared or deleted (403);
    - delete removes the post and the photo;
    - forged CSRF refused;
    - XSS in every text field shows as text;
    - pop-up reachable at 1366×768 and 375×667.
  - **Test rule:** run the new tests + the recipe/community tests during work; the full suite once at the end.
- [x] **Stage 9d — Homepage driven by the Community Cookbook + share any recipe + bowl fix.** Done 2026-12-22 on branch `stage9d-community-home`, see *Status*. (`stage9-recipes` was not merged yet, so it was merged into this branch, not into `main`.)
  - **1. Bowl illustration fix** (`includes/art/recipes.php`, the Recipe Collection hero):
    - Delete line 5, `<path d="M84,200 H316" stroke="#93B6CE" .../>`. It is the straight light-blue line drawn across the bowl just under the rim.
    - Check the other `includes/art/*.php` illustrations for the same kind of stray straight band.
  - **2. Members can share ANY recipe in the collection** (not only their own):
    - `api/recipe_share.php`: remove the "only your own recipes" check (403). Keep login + CSRF, and keep `UNIQUE (user_id, recipe_id)`, so a member shares each recipe once (409 "You have already shared this recipe").
    - Delete stays owner-only.
    - **Where:**
      - a "Share to Community Cookbook" button on every recipe page;
      - a small share icon on every card in `recipes.php`.
      - Both open one small pop-up: "Say something about it" (optional, up to 1,500 characters) and an optional photo of *your* cook (same upload checks as other photos). Without a photo, the post shows the recipe's photo.
    - **States:**
      - guest: "Log in to share";
      - already shared by me: "Shared, see your post" (a link to `community.php#post-N`).
    - **No database change.** `community_posts.recipe_id` and its UNIQUE key already exist.
  - **3. Featured section = the 3 most-shared recipes:**
    - The homepage spotlight (now "Recipe of the week" with the Pizza / Risotto / Caponata tabs) shows the **3 recipes shared most** in the Community Cookbook: `COUNT(community_posts.recipe_id)`, all time; ties go to more likes on those shares, then the newest share.
    - **Always 3:** if fewer than 3 recipes have been shared, fill the rest from `featured_order` (today's Pizza, Risotto, Caponata), without duplicates.
    - **Labels:**
      - the badge says "Most shared" and the stamp "Più condivise · Most shared";
      - each shared recipe shows "Shared N× in the Community Cookbook";
      - filler recipes show no count.
    - **Web service:** `GET api/recipes.php?featured=1` returns the 3 in order, with `share_count`.
  - **4. Culinary trends = the 3 most-engaged community posts, looping carousel:**
    - **Which posts:** the section shows the **3 Community Cookbook posts with the most engagement**, scored as likes + comments, all time. Ties go to the newest.
    - **Fewer than 3 engaged posts?** Fill with the newest posts.
    - **Card:**
      - the post photo, or the shared recipe's photo, or the default picture;
      - type tag (Recipe / Tip / Story);
      - date, title and a short summary (first ~120 characters);
      - "❤ N · 💬 N";
      - "by <first name>";
      - "Join the conversation →" linking to `community.php#post-N`.
    - **Looping carousel:**
      - desktop shows all 3 side by side and moves on by one every 6 s, wrapping (1·2·3 → 2·3·1 → 3·1·2);
      - Previous/Next wrap too;
      - phones show one card at a time, also looping;
      - reuse the events carousel code from 6c: a Pause/Play button, a pause on hover/focus/touch/hidden tab, no autoplay with reduced motion, and "Trend X of 3".
    - **Web service:** `GET api/posts.php?top=3` returns the 3 posts in order, with `likes` and `comments`.
    - The editorial news items in `data.js` no longer show on the homepage (see the open question below).
  - **5. Sample data**, so the rankings show on a fresh import:
    - `INSERT IGNORE` a few shared-recipe posts by the sample members (e.g. Pizza shared 3×, Cacio e pepe 2×, Arancini 1×), with some likes and comments, so the Featured and Trends sections are visibly ranked;
    - posts are linked to members by email, as before.
  - **Tests:**
    - guest can't share (page + curl 401);
    - a member shares someone else's recipe, and a second share gets 409;
    - share with and without a photo;
    - the Featured section shows the top 3 by share count, with the filler when fewer than 3 are shared;
    - Trends shows the top 3 by likes + comments and updates after a new like or comment;
    - the carousel loops both ways and autoplays (paused with reduced motion);
    - the bowl has no line;
    - 320px: no sideways scroll.
  - **Test rule:** tests create and delete only their own rows and files, with the backup and before/after compare as in 9b. New tests while working; the full suite once at the end.
  - **6. Drop the editorial news (the user's choice, 2026-12-22):**
    - Remove the tables `news_articles` and `news_tags` from `sql/foodfusion.sql`, `docs/foodfusion-erd.sql` and `docs/foodfusion-erd.dbml`. That leaves **32 tables and 42 relationships**: the two news links (to `team_members` and `news_tags`) go too.
    - Add a safe upgrade line for existing databases: `DROP TABLE IF EXISTS news_articles, news_tags;` (articles first, because of its foreign key).
    - Remove the `news` array and `getNews()` from `assets/js/data.js`, and any CSS or JS used only by the old trend cards.
    - Check the About us page and the team cards: nothing may still read news or show "articles by" a team member.
    - Claude chat updates the `.mdj` ERD after this stage.
  - **7. Demo data for the new Trends (replaces the old editorial trends):**
    - Turn the 6 old trend topics into **demo Community Cookbook posts** by the sample members:
      - "Cucina povera is back" (story);
      - "Pumpkin season in Mantua" (recipe);
      - "Why the pasta shape matters" (tip);
      - and the other 3.
    - Reuse the photos in `assets/img/trends/` as their post photos, so nothing looks empty.
    - Give them different numbers of likes and comments, so the top 3 is clear on a fresh import. Keep the counts believable (e.g. 9, 7 and 5 engagements for the top 3; fewer for the rest).
    - The old fixed demo rows (if any) are replaced, not duplicated: `INSERT IGNORE` with fixed post ids, members linked by email.
    - Together with the sample shares in point 5, a fresh import shows a ranked Featured section and a ranked Trends carousel straight away.
- [ ] **Stage T — A reusable, faster test runner in the repo.** Waiting for your OK. Do it after Stage 9d is merged, on branch `stage-t-test-runner`.
  - **Why:**
    - The test scripts live in a temp folder outside the repo, so each session rebuilds them.
    - Every test drives a real browser one after another, and the carousel tests wait for real autoplay.
    - The full suite takes 30–45 min.
  - **Where:** a `tests/` folder at the repo root, outside `foodfusion/`, so it is never part of the submission (add it to the Stage 10 leave-out list). Add `package.json` at the root with `playwright-core`, which drives the Edge already installed, with no browser download.
  - **One command, with choices:**
    - `npm test -- --changed`: picks the areas whose files changed since `main` (a map from file paths to areas, e.g. `api/event*`, `includes/event-modal.php` → events);
    - `npm test -- --area recipes`;
    - `npm test -- --ids T84,T90`;
    - `npm test -- --full`.
  - **Speed (aim: full suite under 12 min):**
    - Run in parallel, 4 workers, each with its own browser context.
    - Log in once per role (guest / member A / member B) and reuse the saved session.
    - Check server rules (401, 403, 409, 422, SQL injection, uploads) with plain HTTP requests, not the browser; keep the browser for what a person sees.
    - **Test speed switch for timers:** carousels read their autoplay delay from `document.documentElement.dataset.autoplayMs` (default 6000). The runner sets it to 300 ms with `addInitScript`. This is the only site change: one line per carousel, harmless in normal use.
    - The lockout test keeps setting `lockout_until` a few seconds ahead in MySQL, as now.
  - **Data safety, built in:**
    - Before every run, `mysqldump foodfusion` to `tests/backups/<date-time>.sql` (git-ignored; keep the last 5), plus a snapshot of row counts and a checksum of the user's real rows.
    - All test data carries a marker: emails `qa+<run>@example.test`, titles starting "QA ", photo names starting `qa_`. Clean-up deletes only marked rows and files.
    - After the run, compare with the snapshot; if anything unmarked changed, stop and say so.
    - `npm run restore -- <backup file>` puts the database back.
  - **Results:**
    - `tests/results/latest.json` (git-ignored): pass / fail / time for each test.
    - `--write-md` fills in "Actual result" and "Pass/Fail" in `docs/testing.md` for the tests that ran.
    - A failed test is retried once; if it then passes, it is marked "flaky", not hidden.
  - **Port the existing tests** (T01–T142 and the 9d tests) into `tests/specs/<area>.mjs`, keeping their IDs. Run the full suite once with the new runner, and compare the time and the results with the last full run.
  - **Rules:** update CLAUDE.md and rule 7: use `npm test -- --changed` while working; `--full` only when the user asks.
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
- [x] Done 2026-12-16, see *Status*. After Stage 6c: update the ERD for `events.created_by_user_id` (new link users → events) and the now-nullable `title_it`; review the add-event pop-up and upload safety.
- [x] Done 2026-12-20, see *Status*. After Stage 9b: update the ERD (`recipes.created_by_user_id` → users, `community_posts.recipe_id` → recipes; 44 relationships) and review.
- [ ] After Stage 9d (added by Claude Code, 2026-12-22): update the ERD (`docs/foodfusion-erd.mdj`): `news_articles` and `news_tags` were dropped, with their 2 relationships, so **32 tables and 42 relationships**. `docs/foodfusion-erd.sql` and `.dbml` are already updated. Then review branch `stage9d-community-home` (share any recipe, Featured recipes and Culinary trends rankings).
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
- 2026-12-16 — Claude chat: **Stage 6c review (commit `f4e82c4`) + ERD update.**
  - **Server side: PASS.** `api/event_create.php` needs a login and the CSRF token. It checks every field again, including real calendar dates, the time not in the past, and at most 1 year ahead, using MySQL's clock. It only saves the photo after every other field is right, then deletes it again if the insert fails, and uses prepared statements. Member-typed titles are escaped in the carousel.
  - **Pop-up: FAIL, a bug.** The photo field and the "Add the event" button are cut off and can't be reached on normal screens: `modal-dialog-scrollable` is set, but the form isn't a `.modal-body` and `.modal-content` has `overflow: hidden`. The tests missed it because the test browser window was very tall. The fix and the redesign are Stage 6d.
  - **ERD (`docs/foodfusion-erd.mdj`) updated** to match the new DBML:
    - `events.created_by_user_id` added (FK, N); `title_it` is now N.
    - New relationship users 0..1 → events 0..* (ON DELETE SET NULL), now 42 relationships.
    - Drawn on page "4 Team, news & events" and on the Overview. On the Overview the users box is 40 px wider so the new line has its own end point, and the title now says 42 relationships.
    - Checked: 34 tables, 42 relationships, every column and NULL flag matches `foodfusion-erd.dbml`; no duplicate ids or broken references.
  - **Merge:** wait for Stage 6d, then the user merges `stage6-web-service` into `main`.
- 2026-12-16 — Claude Code: **Stage 6d done** on branch `stage6-web-service` (not merged into `main`).
  - **Bug fixed first (separate commit `7508144`):** the form is now the modal content, with the fields in a scrolling `.modal-body` and Cancel + "Add the event" in a `.modal-footer`, so the heading and the buttons always stay on screen. A new test (T118) failed on the old pop-up at 1366×768 and 1280×720 (button off screen, mouse wheel could not reach the photo field) and passes after the fix, also at 375×667.
  - **Redesign (`includes/event-modal.php`, `assets/js/home.js`, `assets/css/style.css` section 33):**
    - Smaller marine header: "Add a cooking event" + "Cuciniamo insieme" in sable italic, round sable close button.
    - Desktop (≥ 992px): marine "Live preview" panel on the left, using the carousel's own poster classes (default tablecloth picture or the chosen photo, weekday, big day, month, title, "location, time · N seats"); it updates as the member types, picks a date or a photo, with lighter placeholders until then. It is `aria-hidden`. Cream form on the right in three groups with icon labels: **What** (title; description with a live "0 / 2000" counter), **When** (date and time side by side), **Where and how many**.
    - Location: real radio buttons styled as chips ("Online live class", "Online cook-along", "Community kitchen", "Other…"); "Other…" shows a "Where is it?" box. The chosen place is sent as `location`, so the server rules did not change.
    - Seats: − / number / + stepper, 1–100, default 12, same look as the cook-along servings stepper; the button at the limit is disabled and focus moves to the number.
    - Photo: dashed drop zone "Drag a photo here or browse" / "JPG, PNG or WebP, up to 2 MB". Works with drag and drop, click, Enter and Space. After choosing: thumbnail, file name and "Remove photo". A wrong type or a photo over 2 MB shows its message under the zone straight away. Server checks unchanged.
    - Phones (< 992px): one column; the preview becomes a small strip between the fields and the buttons (hidden on very short screens). Below 576px the pop-up fills the screen. No sideways scroll at 320px.
    - Focus goes to the title on open and back to "Add a cooking event" on close; errors stay under each field; visible focus rings on the chips, stepper, drop zone and buttons. Only existing colours are used.
  - **Shared code:** the community photo preview moved into `assets/js/forms.js` (`setupPhotoPreview()`, plus `setupDropZone()`), and `community.js` and the pop-up both use it. Radio groups can now have their own empty message (`data-error-message`).
  - **Bug found on the way:** the description counter used `data-count`, which the homepage's number counters also use, so it was reset to 0. Renamed to `data-char-count`.
  - **How it was checked:** 8 new tests (T118–T125): reachable at 1366×768, 1280×720 and 375×667; focus and Tab order; drop a photo, plus the file picker opening by click, Enter and Space; Remove photo, wrong type and 3 MB refused at once, community preview still working; "Other…" asks for the place, and the typed place is saved; stepper stops at 1 and 100; live preview matches MySQL's weekday, day and month; layout at 1366, 375 and 320 px. T106/T107 now choose the location with chips. Full run of all 125 tests: 117 pass, 5 failed first and pass after a fix (T118 + the 4 from stage 5), 0 fail, 1 manual (T16). Screenshots at 1366×768 and 375×667 (empty, filled, with errors) looked right. Test accounts, QA events and photos were deleted afterwards.
  - **Also in this commit:** Claude chat's updated `docs/foodfusion-erd.mdj` (it was saved but not committed yet).
  - **For you:** open the pop-up on your own laptop and phone, drag a photo in, try "Other…" and the seats buttons, then add an event. If you're happy, merge `stage6-web-service` into `main` (or ask Claude chat for a last look first).
- 2026-12-16 — Claude chat: **Stage 6d review (commits `7508144`, `17596cd`): PASS.**
  - The form is now the `.modal-content`, the fields are in a scrolling `.modal-body` and the buttons are in a `.modal-footer`, so nothing can be cut off again.
  - Location chips are real radio buttons; the photo input is hidden only visually and the drop zone shows a focus ring (`:focus-within`), so the keyboard works.
  - The live preview uses `textContent`, so nothing typed can run as HTML.
  - The full suite (125 tests) ran after the last change, so it also counts as the pre-merge run.
  - **One fix before merging:** restore the comment block at the top of `api/events.php` (deleted by an editor save, not by Claude Code). It documents the "upcoming = TIMESTAMP(event_date, start_time) >= NOW()" rule the user will show in the report. Comment only, so no tests need to run again.
  - **Then:** the user merges `stage6-web-service` into `main`.
- 2026-12-18 — Claude chat: **MySQL repaired after it crashed on start (XAMPP).**
  - **Cause:** Windows returned bad codes to InnoDB's native async I/O (`'aio write' returned OS error 206` on `ib_logfile0`, then `'read' returned OS error 403`). The crash also damaged MySQL's own system tables (`data\mysql\db.MAI`), so a later start hung and dropped every connection.
  - **Fix:**
    1. New redo log files; the old ones are kept as `ib_logfile*.old`.
    2. `data\mysql` replaced with XAMPP's `backup\mysql`; the damaged copy is kept as `data\mysql_broken`, and the loose files from a mis-copy are in `data\_repair_2026-12-18`. Accounts are back to root with no password.
    3. `innodb_use_native_aio=0` added to `C:\xampp\mysql\bin\my.ini`; the original is kept as `my.ini.bak-2026-12-18`.
  - **Result:** MySQL has run cleanly since 14:34 with no new crash dump.
  - **For Claude Code:** check the foodfusion database (tables, foreign keys, sample rows, CHECK TABLE) and re-import `sql/foodfusion.sql` if anything is missing, before Stage 9a.
  - **For the user:** stop MySQL in XAMPP before shutting down the PC. Delete the backup copies and `.old` files after Stage 9 is merged.

- 2026-12-18 — Claude Code: **Stage 9a done** on branch `stage9-recipes` (not merged into `main`).
  - **Before starting:** you chose to have me merge `stage6-web-service` into `main` first (merge `a46dbcd`, pushed). The restored `api/events.php` comment went in just before it (`d5d57c2`).
  - **Database after the MySQL crash:** the first CHECK TABLE crashed the server again (crash dump at 14:32, before Claude chat's `innodb_use_native_aio=0` fix had taken effect). With your OK I rebuilt the `foodfusion` database from `sql/foodfusion.sql`, keeping your account (still id 2), your event "Testing_2" (54) and your login-history row; nothing else in it was yours. Result: 34 tables, 42 foreign keys, 9 users, 6 sample events + yours, 9 posts, CHECK TABLE OK on all 34. Only the `foodfusion` database was touched.
  - **Encoding bug found and fixed:** importing `sql/foodfusion.sql` with the mysql command line read it in the Windows code page, so "ragù", "175°C" and curly apostrophes were stored garbled. `sql/foodfusion.sql` now starts with `SET NAMES utf8mb4;`, and the database was re-imported with UTF-8. phpMyAdmin imports were never affected.
  - **Sample data (`sql/foodfusion.sql`, new section "SAMPLE DATA (stage 9a)"):** made by a Node script from `assets/js/data.js`, not by hand. It fills the lookup tables (5 courses, 3 difficulty levels, 3 dietary preferences, 7 units, 87 ingredients) and the 19 recipes (ids 1–19, so `recipe.php?id=N` addresses stay) with 135 recipe ingredients (amounts per serving, metric and US units, preparation such as "halved" stored apart from the name, notes such as "To taste"), 95 steps (with `time_minutes` and the `{n}` placeholders) and 19 dietary links. `featured_order` and `map_pick_order` are as before. `created_at` goes up with the id, so Latest recipes shows the same four. `INSERT IGNORE`: running the file twice adds nothing. No table or column changed, so the ERD needs no update.
  - **Web service:** new `api/recipes.php`. `GET` gives the 19 recipes (with ingredients, without steps) and the 4 regions with their map dishes; `GET ?id=N` gives one recipe with its steps; an unknown or wrong id gives a 404 JSON error, and `recipe.php` still shows "recipe not found". Same field names as `data.js` used, at most four queries, prepared statements.
  - **Pages:** `assets/js/data.js` lost the recipe array, the featured list and the regions; `getRecipes()`, `getRecipe()`, `getRegions()` and `getFeaturedRecipes()` now call the web service (one request per page, kept). `assets/js/home.js` sorts Latest recipes by `created_at`. Comments in `index.php` and `recipe.php` updated.
  - **How it was checked:**
    - A script compared every field of every recipe from the web service with the recipes in `data.js` before the change: no differences (also the order, the featured three, the map dishes and Latest recipes).
    - Screenshots of all 19 recipe pages, "recipe not found", `recipes.php`, the homepage and About, taken with the old code and the new code: all 23 are identical pixel for pixel.
    - New tests T126–T129, plus the recipe and community tests (T11–T15, T24, T30–T40, T44, T49–T51, T53, T54, T56–T61, T84–T94): all pass. T128 and T129 first failed because the test script read "Tiramisù" from MySQL in the wrong code page; fixed in the script. The full suite runs once at the end of 9b.
  - **For you:** nothing to do now. When you import `sql/foodfusion.sql` on another computer, phpMyAdmin or the mysql command line both work now.
- 2026-12-20 — Claude Code: **Stage 9b done** on branch `stage9-recipes` (pushed, not merged into `main`).
  - **Problem you need to know about:** while I ran the full test suite, two old tests (T104, T116) emptied the `events` table and deleted your own event "Testing_2" and its photo.
    - The event is back exactly as it was (id 54, 17 June 2027, yours). **The photo file is lost:** I found no copy, so the event points to a missing picture until you add it again.
    - The tests can't do this any more: T104 and T116 no longer touch the database, the clean-up removes only what the tests made, and each run makes a backup first and compares the real data before and after. Every run since then reported "Real data unchanged".
  - **Members add a recipe:** "Add your recipe" on `recipes.php` opens a pop-up (`includes/recipe-modal.php`, `assets/js/recipe-form.js`) that reads each typed ingredient and step line and shows it in metric and US units. `api/recipe_create.php` checks and saves it. The same line reader is in PHP (`includes/recipe-lines.php`). No photo: `assets/img/recipe-default.svg`.
  - **Share and delete:** `api/recipe_share.php` posts a recipe to the Community Cookbook (once per member); `api/recipe_delete.php` lets only the owner delete, with a confirm step on `recipe.php`. Deleting a recipe also removes its shared posts.
  - **Database change (approved):** `recipes.created_by_user_id` (users, SET NULL) and `community_posts.recipe_id` (recipes, CASCADE, unique per member); 44 relationships. In `sql/foodfusion.sql` (safe to run again), `docs/foodfusion-erd.sql` and `.dbml`.
  - **Other files:** `api/recipes.php`, `api/posts.php`, `recipes.php`, `recipe.php`, `assets/js/` (`data.js`, `forms.js`, `main.js`, `recipes.js`, `recipe.js`, `recipe-page.js`, `community.js`), `assets/css/style.css` (section 34), `uploads/recipes/`, `.gitignore`.
  - **Bug found by the full run and fixed:** with 7 events, the homepage carousel's dots and arrows were wider than a 320px phone and cut off the Next arrow. The dots now wrap (`style.css`).
  - **How it was checked:** 13 new tests (T130–T142) and the recipe and community tests while working. The full suite ran three times, not once: the first run found the problems above, the second failed 10 tests because of the test script (leftover test events, pages read before they had loaded), and the third is clean: 138 pass, 0 fail, T16 needs a real phone. `docs/testing.md` has all 142 tests; T46, T62 and T63 are separate checks from stage 5 and were not run again.
  - **Found, not fixed:** on the homepage, from 992px (also seen at 1024px), four rows are 12px wider than the screen on the right. The page hides it, so there is no scroll bar. Say if you want it fixed.
  - **For you:**
    - Add the "Testing_2" photo again: send me the picture, or add the event again with it.
    - Log in, add a recipe with a photo, share it, then delete it.
    - Claude chat: the ERD update and review (request above) can start.
    - After Stage 9 is merged: delete the MySQL backup copies from 18 December.
- 2026-12-20 — Claude chat: **Stage 9a + 9b review (`965b75b`, `2ddec80`, `dff9866`): PASS, plus the ERD update.**
  - **Schema:**
    - matches the spec: `recipes.created_by_user_id` → users (SET NULL); `community_posts.recipe_id` → recipes (CASCADE) with `UNIQUE (user_id, recipe_id)`;
    - 34 tables and 44 foreign keys in `docs/foodfusion-erd.sql`.
  - **Code checked:**
    - `recipe_create.php`, `recipe_share.php` and `recipe_delete.php` need a login and the CSRF token, and use prepared statements;
    - create saves everything in one transaction and removes the photo on failure;
    - share and delete check ownership (403), and a second share is caught by the UNIQUE key (409);
    - delete only ever unlinks files under `uploads/`;
    - member text reaches the page escaped (`escapeHtml` / `textContent`, including cook-along steps).
  - **ERD (`docs/foodfusion-erd.mdj`) updated:**
    - the two new columns and the two new relationships;
    - page 2 (users → `recipes.created_by_user_id`), page 3 (a name-only `recipes` box → `community_posts.recipe_id`), and the Overview (both lines; title now says 44 relationships);
    - lines routed with no crossings and no lines through boxes;
    - checked against the DBML: every column, NULL flag and relationship matches, with no duplicate ids or broken references.
  - **Data safety:** the tests deleted the user's real "Testing_2" event photo. Claude Code's new safeguards (tests delete only what they created, plus a backup and a before/after compare) are the right fix. Keep them for every future stage.
  - **Before merging:** the user tries add → share → delete once in the browser. Then the user merges `stage9-recipes` into `main` (the full suite already passed: 138 pass, 0 fail).
  - **Next:** Stage 8 (password reset). Add the 992–1024px homepage overflow to the finishing list for week 2.
- 2026-12-22 — Claude Code: **Stage 9d done** on branch `stage9d-community-home` (pushed, not merged into `main`).
  - **Branch:** made from `main` as asked. `main` does not have Stage 9a/9b yet and 9d builds on them, so I merged `stage9-recipes` into this branch (not into `main`). Merging `stage9d-community-home` into `main` later brings 9a and 9b with it.
  - **1. Bowl:** the light-blue line across the bowl is gone (`includes/art/recipes.php`). The only other straight lines in `includes/art/` are the ground lines in `about.php` and `educational.php`, which belong there.
  - **2. Share any recipe:** `api/recipe_share.php` lets any member share any recipe once (second time: 409 "You have already shared this recipe"), with an optional note (up to 1,500 characters) and an optional photo of their cook (same upload checks as the community form; without one the post uses the recipe's photo). Delete is still owner-only. New `includes/share-modal.php` and `assets/js/recipe-share.js`: a "Share to Community Cookbook" button under every recipe and a small share icon on every card in `recipes.php`; guests see "Log in to share", members who already shared see "Shared, see your post" (links to `community.php#post-N`). No database change.
  - **3. Featured recipes:** the 3 most shared recipes (ties: more likes on the shares, then the newest share), topped up from `featured_order`. `GET api/recipes.php?featured=1` returns them in order with `share_count`. **Changed at your request during the stage:** no round cut-outs, no spinning, no "Most shared" stamp or badge. The section now has a visible heading "Featured recipes" / "In primo piano" with a "Featured" label, a 01 / 03 counter and Previous / Next buttons; each slide shows the recipe's own photo in a rectangle frame tagged "Featured · 01", and the tabs below have small photos. "Shared N× in the Community Cookbook" shows under the description of shared recipes; fillers show no count.
  - **Photos:** you asked me to download placeholder photos from the web. I did not: once the round cut-outs were gone, every featured recipe uses its own photo, and all 19 recipes already have one. Say if you want any replaced.
  - **4. Culinary trends:** the 3 Community Cookbook posts with the most likes + comments (ties: newest), topped up with the newest posts; `GET api/posts.php?top=3`. Looping carousel (3 cards on desktop, 2 on tablets, 1 on phones), moving on by one every 6 s with Pause / Play, holding on hover, focus, touch and hidden tabs, and no autoplay with reduced motion. The events carousel now uses the same autoplay code (`createAutoplay` in `assets/js/home.js`).
  - **5 and 7. Sample data** (`sql/foodfusion.sql`, section "SAMPLE DATA (stage 9d)", safe to run again): shared posts (Pizza 3×, Cacio e pepe 2×, Arancini 1×) and the 6 old trend topics as community posts by the sample members, with photos from `assets/img/trends/`, likes and comments (top 3: 10, 8 and 7).
  - **6. News tables dropped:** `news_articles` and `news_tags` are gone from `sql/foodfusion.sql` (with `DROP TABLE IF EXISTS news_articles, news_tags;` for existing databases), `docs/foodfusion-erd.sql` and `.dbml`: **32 tables, 42 relationships**. The news array and `getNews()` are gone from `data.js`; About us did not use them. Claude chat: please update the `.mdj` (request above).
  - **Also fixed:** a long unbroken word in a member's recipe title (found with the XSS test recipe) made recipe cards up to 64px wider than a 320px phone. Card titles now break long words (`style.css`).
  - **Other files:** `api/recipes.php`, `api/posts.php`, `index.php`, `recipe.php`, `recipes.php`, `assets/js/` (`data.js`, `home.js`, `recipe-page.js`, `recipes.js`), `assets/css/style.css` (featured section rewritten, new section 35), `docs/testing.md`.
  - **How it was checked:** sql/foodfusion.sql imported twice (second run adds nothing) and into an empty database; screenshots at 1366px, 1100px and 375px; 10 new tests (T143–T152), plus the tests for the areas I changed: recipes, community, homepage and the event carousel (T11–T15, T24, T30–T40, T44, T49–T54, T56–T61, T84–T94, T105–T117, T126–T142). **All 81 pass.** T127 first failed only because the database had 2 ingredient rows that were not test data ("Blah blah is this work?" and "Let find out.", ids 1403 and 1404, used by no recipe); you had them deleted and it passes. Tests changed for 9d are noted in `docs/testing.md` (T35, T49–T52, T129, T130, T132, T135–T137, T142). The full suite was not run (rule 7). Every run ended "Real data unchanged" except one, where the difference was your own share of Farinata (post 33), made while the tests ran; I left it.
  - **Found, not fixed:** the 992–1199px homepage overflow (+12px, from the `g-lg-5` rows) is still there, as noted in 9b.
  - **For you:**
    - Look at the new Featured recipes section and try sharing a recipe (with and without a photo).
    - Rule 7 on this board still says the full suite runs at "merge"; your message today says only on "full test". Update the rule if you want it written down.
    - Claude chat: the ERD update (request above).
- 2026-12-22 — Claude chat: **Stage 9d review (`1047d85`): PASS, plus the ERD update.**
  - **Checked:**
    - `recipe_share.php` lets any member share any recipe, once each: the duplicate is checked before a photo is saved, and the UNIQUE key is the backstop (409);
    - `posts.php?top=3` ranks by likes + comments with a validated LIMIT;
    - `recipes.php?featured=1` ranks by shares, then likes, with the `featured_order` filler and no duplicates;
    - member text on the new cards is escaped;
    - the bowl's straight band is gone;
    - the news tables are dropped in all three schema files, with a safe `DROP TABLE IF EXISTS`.
  - **ERD (`docs/foodfusion-erd.mdj`):**
    - `news_articles` and `news_tags` are removed with their 2 relationships: **32 tables, 42 relationships**;
    - page 4 is renamed "Team & events (3 tables)";
    - the Overview title says 32 tables and 42 relationships;
    - checked against the DBML: every column, NULL flag and relationship matches, with no broken references.
    - This file also carries the 9b ERD update, which was never committed. **Commit it with this branch.**
  - **T127:** it fails only because of 2 ingredient rows the user typed while trying the form ("Blah blah is this work?", "Let find out.", ids 1403 and 1404). The user decides whether to delete them.
    - Stage T should make tests like T127 check only their own rows, so the user's own data can't fail them.
  - **Rule 7:** the user's chat message of 2026-12-22 (full suite only when the user says "full test") is what applies. The user updates the wording on the board.
  - **Merge:** OK to merge `stage9d-community-home` into `main`; it brings 9a and 9b with it.

