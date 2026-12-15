<?php
/*
 * Log in page.
 *
 * GET:  shows the form.
 * POST: checks the email and password against the users table.
 *
 * The lockout rule (Task 2): after 3 wrong passwords in a row, logging in to
 * that account is paused for 3 minutes. It is stored in the users table
 * (failed_attempts, lockout_until), NOT in the browser, so clearing cookies,
 * reloading or switching browser does not get round it. All times come from
 * MySQL's NOW(), so the PHP and database clocks can never disagree.
 *
 * Every try is written to login_attempts (who, from which IP, success or not).
 */
require_once 'includes/auth.php';   // BEFORE any HTML: it may redirect

const MAX_ATTEMPTS = 3;             // wrong passwords before the pause
const LOCK_MINUTES = 3;             // length of the pause

// password_verify() is still run for an email with no account, against this
// hash of a random password, so the reply takes the same time either way.
const DUMMY_HASH = '$2y$10$ujKzYGV18RTsJZ3cWhAg1OdDTEoDJ8j/PVl3opGwiVgJvUFjlBcqe';

if (current_user()) {
    redirect('index.php');          // already logged in
}

$oldEmail     = '';
$alert        = null;   // ['title' => ..., 'text' => ...] shown above the form
$attemptsUsed = 0;      // wrong passwords so far (the 3 dots)
$lockSeconds  = 0;      // > 0 while the account is paused

// Writes one row to the login_attempts log
function log_attempt(?int $userId, string $email, bool $succeeded): void
{
    db()->prepare('INSERT INTO login_attempts (user_id, email_entered, ip_address, succeeded) VALUES (?, ?, ?, ?)')
        ->execute([$userId, mb_substr($email, 0, 255), client_ip(), (int) $succeeded]);
}

// 161 -> "2:41"
function clock(int $seconds): string
{
    return intdiv($seconds, 60) . ':' . str_pad((string) ($seconds % 60), 2, '0', STR_PAD_LEFT);
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $oldEmail = mb_strtolower(trim((string) ($_POST['email'] ?? '')));
    $password = (string) ($_POST['password'] ?? '');

    if (!csrf_check()) {
        $alert = ['title' => 'Please try again', 'text' => 'Your session timed out. Enter your email and password again.'];
    } elseif ($oldEmail === '' || $password === '') {
        $alert = ['title' => 'Enter your email and password', 'text' => 'Both are needed to log in.'];
    } else {
        $pdo = db();
        // A transaction with FOR UPDATE locks this member's row until we finish,
        // so several tries sent at the same moment are counted one after another
        // and cannot squeeze in more than 3 guesses.
        $pdo->beginTransaction();

        $find = $pdo->prepare(
            'SELECT user_id, first_name, password_hash, failed_attempts,
                    COALESCE(TIMESTAMPDIFF(SECOND, NOW(), lockout_until), 0) AS lock_seconds
             FROM users WHERE email = ? FOR UPDATE'
        );
        $find->execute([$oldEmail]);
        $user = $find->fetch() ?: null;

        if ($user && $user['lock_seconds'] > 0) {
            // 1. Paused: refuse WITHOUT checking the password, even a correct one
            $lockSeconds = (int) $user['lock_seconds'];
            log_attempt((int) $user['user_id'], $oldEmail, false);
            $pdo->commit();

        } elseif (password_verify($password, $user['password_hash'] ?? DUMMY_HASH) && $user) {
            // 2. Correct password: clear the counter and log in
            $pdo->prepare('UPDATE users SET failed_attempts = 0, lockout_until = NULL WHERE user_id = ?')
                ->execute([$user['user_id']]);

            // If PHP's default hashing gets stronger in future, upgrade the stored hash now
            if (password_needs_rehash($user['password_hash'], PASSWORD_DEFAULT)) {
                $pdo->prepare('UPDATE users SET password_hash = ? WHERE user_id = ?')
                    ->execute([password_hash($password, PASSWORD_DEFAULT), $user['user_id']]);
            }

            log_attempt((int) $user['user_id'], $oldEmail, true);
            $pdo->commit();

            log_in_user((int) $user['user_id'], $user['first_name']);   // also gives a new session id
            flash('Bentornato, ' . $user['first_name'] . '! You are logged in.');
            redirect('index.php');

        } elseif ($user) {
            // 3. Wrong password: count it. On the 3rd, pause for 3 minutes and
            //    reset the counter, so there are 3 fresh tries after the pause.
            //    MySQL runs SET left to right: lockout_until is worked out
            //    from the OLD failed_attempts, before that is changed.
            $pdo->prepare(
                'UPDATE users SET
                   lockout_until   = IF(failed_attempts + 1 >= ?, NOW() + INTERVAL ? MINUTE, NULL),
                   failed_attempts = IF(failed_attempts + 1 >= ?, 0, failed_attempts + 1)
                 WHERE user_id = ?'
            )->execute([MAX_ATTEMPTS, LOCK_MINUTES, MAX_ATTEMPTS, $user['user_id']]);
            log_attempt((int) $user['user_id'], $oldEmail, false);
            $pdo->commit();

            $attemptsUsed = (int) $user['failed_attempts'] + 1;
            if ($attemptsUsed >= MAX_ATTEMPTS) {
                $lockSeconds = LOCK_MINUTES * 60;
            } else {
                $left  = MAX_ATTEMPTS - $attemptsUsed;
                $alert = ['title' => 'Wrong email or password',
                          'text'  => "You have $left " . ($left === 1 ? 'attempt' : 'attempts') . ' left before logging in is paused for ' . LOCK_MINUTES . ' minutes.'];
            }

        } else {
            // 4. No account with this email. Same title as a wrong password.
            log_attempt(null, $oldEmail, false);
            $pdo->commit();
            $alert = ['title' => 'Wrong email or password', 'text' => 'Check both and try again, or create a free account below.'];
        }

        if ($lockSeconds > 0) {
            $attemptsUsed = MAX_ATTEMPTS;
            $alert = ['title' => 'Too many attempts',
                      'text'  => 'For your security, logging in is paused after ' . MAX_ATTEMPTS . ' wrong passwords. Try again in ' . clock($lockSeconds) . '.'];
        }
    }
}

$locked      = $lockSeconds > 0;
$pageTitle   = 'Log in';
$currentPage = 'login';
$pageScripts = ['assets/js/login.js'];
include 'includes/header.php';
?>

<!--
  Log in page: one two-panel "auth card" (the same layout as register.php).
  Left: welcome panel (marine). Right: the form. On phones the welcome panel
  becomes a short banner above the form and the safety notes move below it.
-->
<main id="main" class="auth-page">
  <div class="container-xl">
    <nav aria-label="Breadcrumb">
      <ol class="crumbs">
        <li><a href="index.php">Home</a></li>
        <li><span aria-current="page">Log in</span></li>
      </ol>
    </nav>

    <div class="auth-card">
      <div class="auth-card__intro">
        <div class="auth-card__art" aria-hidden="true"><?php include 'includes/art/login.php'; ?></div>
        <h1 class="auth-card__title">Welcome back</h1>
        <p class="ff-italian ff-italian--lg ff-italian--sable">Bentornato a tavola</p>
        <p class="auth-card__lead">Log in to save recipes, comment and share your own dishes in the Community Cookbook.</p>
      </div>

      <div class="auth-card__main">
        <!-- data-lock-seconds: login.js counts this down and re-opens the form at 0.
             The lock itself is in the database; the countdown is only a display. -->
        <form id="loginForm" action="login.php" method="post" novalidate<?= $locked ? ' data-lock-seconds="' . $lockSeconds . '"' : '' ?>>
          <h2 class="auth-card__heading">Log in</h2>
          <p class="auth-card__sub">Use the email address you signed up with.</p>

          <?= csrf_field() ?>

          <!-- Announces the moment the pause ends (the countdown itself is not read out every second) -->
          <p class="visually-hidden" id="loginLive" role="status" aria-live="polite"></p>

          <?php if ($alert): ?>
            <div class="auth-alert" id="loginAlert" role="alert">
              <i class="bi bi-exclamation-triangle" aria-hidden="true"></i>
              <div>
                <p class="m-0 fw-bold" id="loginAlertTitle"><?= htmlspecialchars($alert['title']) ?></p>
                <p class="m-0" id="loginAlertText"><?= htmlspecialchars($alert['text']) ?></p>
                <?php if ($attemptsUsed > 0): ?>
                  <ul class="attempt-dots" aria-hidden="true">
                    <?php for ($i = 1; $i <= MAX_ATTEMPTS; $i++): ?>
                      <li<?= $i <= $attemptsUsed ? ' class="is-used"' : '' ?>></li>
                    <?php endfor; ?>
                  </ul>
                <?php endif; ?>
              </div>
            </div>
          <?php endif; ?>

          <div class="auth-fields">
            <div class="ff-field">
              <label for="loginEmail">Email</label>
              <div class="input-icon">
                <i class="bi bi-envelope" aria-hidden="true"></i>
                <input id="loginEmail" name="email" type="email" required maxlength="255" autocomplete="email" placeholder="name@example.com"
                       value="<?= htmlspecialchars($oldEmail, ENT_QUOTES, 'UTF-8') ?>"<?= $locked ? ' disabled' : '' ?>>
              </div>
            </div>
            <div class="ff-field">
              <div class="auth-label-row">
                <label for="loginPassword">Password</label>
                <button type="button" class="link-button auth-forgot" data-bs-toggle="collapse" data-bs-target="#resetPanel" aria-expanded="false" aria-controls="resetPanel">Forgot your password?</button>
              </div>
              <div class="input-icon">
                <i class="bi bi-lock" aria-hidden="true"></i>
                <input id="loginPassword" name="password" type="password" required autocomplete="current-password" data-error-message="Enter your password."<?= $locked ? ' disabled' : '' ?>>
                <button type="button" class="input-icon__toggle" data-password-toggle="loginPassword" aria-label="Show password" aria-pressed="false"><i class="bi bi-eye" aria-hidden="true"></i></button>
              </div>
            </div>
          </div>

          <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg w-100 mt-4" id="loginButton"<?= $locked ? ' disabled' : '' ?>><?= $locked ? 'Log in paused' : 'Log in' ?></button>
        </form>

        <!-- Password reset (Bootstrap collapse). Not part of Task 2: it keeps its demo message for now. -->
        <div class="collapse" id="resetPanel">
          <form class="auth-reset" id="resetForm" action="reset-password.php" method="post" novalidate>
            <h3 class="auth-reset__title">Reset your password</h3>
            <p class="m-0">Enter the email you signed up with and we will send you a link to choose a new password. The link works for 30 minutes.</p>
            <div class="ff-field mt-3">
              <label for="resetEmail">Email</label>
              <input id="resetEmail" name="email" type="email" required maxlength="255" autocomplete="email" placeholder="name@example.com">
            </div>
            <button type="submit" class="ff-btn ff-btn--navy mt-3">Send reset link</button>
            <p class="form-status form-status--box" id="resetStatus" role="status" aria-live="polite"></p>
          </form>
        </div>

        <p class="auth-divider"><span>New to FoodFusion?</span></p>
        <a class="ff-btn ff-btn--outline ff-btn--lg w-100" href="register.php">Create a free account</a>
      </div>

      <div class="auth-card__perks">
        <h2 class="auth-card__perks-title"><i class="bi bi-shield-lock" aria-hidden="true"></i> How we keep your account safe</h2>
        <ul class="auth-perks">
          <li><span class="auth-perks__icon"><i class="bi bi-key" aria-hidden="true"></i></span><span>Your password is stored as a one-way hash, never as plain text.</span></li>
          <li><span class="auth-perks__icon"><i class="bi bi-hourglass-split" aria-hidden="true"></i></span><span>After 3 wrong passwords, logging in is paused for 3 minutes.</span></li>
          <li><span class="auth-perks__icon"><i class="bi bi-envelope-check" aria-hidden="true"></i></span><span>Password reset links expire and can only be used once.</span></li>
        </ul>
        <div class="auth-card__tiles" aria-hidden="true"></div>
      </div>
    </div>
  </div>
</main>

<?php include 'includes/footer.php'; ?>
