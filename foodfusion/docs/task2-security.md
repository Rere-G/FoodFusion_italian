# How Task 2 is met: password security and account lockout

Task 2 asks for registration and login with **password encryption (5 marks)** and an **account lockout after failed attempts (5 marks)**. This page shows where each part lives in the code and which test in [testing.md](testing.md) proves it. Line numbers are correct on 15 December 2026.

## 1. Passwords are stored as a one-way hash (5 marks)

| What | Where | How |
|---|---|---|
| Hash on sign-up | `register.php` line 89 | `password_hash($password, PASSWORD_DEFAULT)` makes a **bcrypt** hash (`$2y$10$...`, cost 10) with its own random salt. |
| Saved safely | `register.php` lines 92–96 | A prepared `INSERT` puts the hash in `users.password_hash`. The plain password is never stored, logged or shown again. |
| Column | `sql/foodfusion.sql` line 29 | `password_hash VARCHAR(255) NOT NULL`, room for longer hashes if PHP's default gets stronger. |
| Check on login | `login.php` line 76 | `password_verify()` compares the typed password with the stored hash. |
| Kept up to date | `login.php` lines 82–85 | `password_needs_rehash()` upgrades an old hash the next time the member logs in. |
| Password rules on the server | `register.php` lines 60–64 | At least 8 characters including a number, at most 72 bytes (bcrypt ignores anything longer). The same rules run in the browser (`forms.js`), but PHP checks again because JavaScript can be switched off. |
| One account per email | `register.php` lines 78–82 and 102 | A `SELECT` first; the `UNIQUE` index on `users.email` catches two sign-ups at the same moment (error 23000). |

**A note for the report:** hashing is not reversible encryption, and that is deliberate. Encrypted passwords can be decrypted by anyone who steals the key; a bcrypt hash cannot be turned back into the password. Because each hash has its own salt, two members with the same password get different hashes (test T66), so a list of pre-computed hashes is useless against the table.

**Evidence:** T64 (account created), T65 (hash format, `password_verify` right and wrong), T66 (salted), T67 (duplicate email), T68 (weak password refused with JavaScript off), T69 (passwords must match).

## 2. Account lockout: 3 wrong passwords, then 3 minutes (5 marks)

| What | Where | How |
|---|---|---|
| Rule settings | `login.php` lines 18–19 | `MAX_ATTEMPTS = 3`, `LOCK_MINUTES = 3`. |
| Stored per account | `sql/foodfusion.sql` lines 33–34 | `users.failed_attempts` and `users.lockout_until`. The lock lives in the database, not the browser, so clearing cookies, reloading or switching browser does not get round it. |
| Locked? Refuse first | `login.php` lines 62–74 | `TIMESTAMPDIFF(SECOND, NOW(), lockout_until)` gives the seconds left. While it is above 0 the password is **not even checked**, so a correct guess during the pause still fails. |
| Count a wrong password | `login.php` lines 99–104 | One `UPDATE`: on the 3rd failure `lockout_until = NOW() + INTERVAL 3 MINUTE` and the counter goes back to 0, so the member gets 3 fresh tries afterwards. All times come from MySQL's clock. |
| Reset on success | `login.php` line 78 | `failed_attempts = 0, lockout_until = NULL`. |
| No racing past the limit | `login.php` lines 57–65 | A transaction with `SELECT ... FOR UPDATE` locks the member's row, so many tries sent at once are counted one by one. |
| Every try logged | `login.php` lines 35–39 | A row in `login_attempts` with the email typed, IP address and success flag. |
| Countdown | `assets/js/login.js` lines 22–55 | Only a display: PHP prints the seconds left (`data-lock-seconds`), the script counts down and re-opens the form at 0:00. |

**Evidence:** T72 (1st wrong password, 2 left), T74 (3rd wrong password locks for 3:00), T75 (right password refused while locked, from a fresh browser), T76 (still refused after a reload and with no browser at all), T77 (form re-opens at 0:00), T78 (login works afterwards and the counter resets), T79 (login_attempts log).

## 3. Other protection around login

| Threat | Protection | Where | Test |
|---|---|---|---|
| SQL injection | Prepared statements only, with real (not emulated) prepares | `includes/db.php` line 31; every query uses `?` placeholders | T82 |
| Forged forms (CSRF) | A secret token in every form, checked with `hash_equals()` | `includes/auth.php` lines 30–47; `register.php` line 41; `login.php` line 51; `logout.php` line 10 | T70, T81 |
| Session hijacking | New session id at login and logout; cookie is HttpOnly and SameSite=Lax; strict mode ignores made-up ids | `includes/auth.php` lines 13–22, 58, 65 | T71, T80 |
| Logging members out from another site | Logout only works as a POST with the token, never as a plain link | `logout.php` line 10 | T80 |
| Finding out who has an account | Same "Wrong email or password" for an unknown email and a wrong password; a dummy hash is still checked so both take the same time | `login.php` lines 21–23, 76, 113, 121 | T73 |
| Script injection (XSS) | Everything a member typed is printed with `htmlspecialchars()` | e.g. `includes/header.php` line 103 | T83 |

## 4. Not done yet

- **Password reset** (stage 8). "Forgot your password?" shows the same message for every email (T47), but no reset link is created yet. The `password_resets` table is ready: the plan is a random token stored as a SHA-256 hash, valid for 30 minutes and usable once.
- **HTTPS.** XAMPP serves plain HTTP. On a real server the site must run on HTTPS; the session cookie then turns on `secure` by itself (`includes/auth.php` line 19).
