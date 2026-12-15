<?php
/*
 * Sign up page. The "Join us" pop-up (includes/join-modal.php) posts here too.
 *
 * GET:  shows the form.
 * POST: checks every field again on the server (the browser checks in
 *       forms.js are only for convenience: anyone can switch JavaScript off),
 *       stores the password as a bcrypt HASH with password_hash(), saves the
 *       member with a prepared statement, logs them in and goes to the homepage.
 *       If anything is wrong, the form is shown again with a message under
 *       each field and the values typed (never the password).
 *
 * $errors  field name => message ('form' = a problem with the whole form)
 * $old     the values the visitor typed, put back into the form
 */
require_once 'includes/auth.php';   // BEFORE any HTML: it may redirect

if (current_user()) {
    // Already logged in (e.g. the pop-up was sent from another tab)
    flash('You are already logged in.');
    redirect('index.php');
}

const PASSWORD_MIN = 8;
const PASSWORD_MAX_BYTES = 72;      // bcrypt only uses the first 72 bytes

$errors = [];
$old    = ['first_name' => '', 'last_name' => '', 'email' => ''];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $old = [
        'first_name' => trim((string) ($_POST['first_name'] ?? '')),
        'last_name'  => trim((string) ($_POST['last_name'] ?? '')),
        'email'      => mb_strtolower(trim((string) ($_POST['email'] ?? ''))),
    ];
    $password = (string) ($_POST['password'] ?? '');          // not trimmed: spaces count
    $confirm  = (string) ($_POST['password_confirm'] ?? '');
    $agreed   = isset($_POST['agree']);

    // 1. The form must come from our own page (CSRF token)
    if (!csrf_check()) {
        $errors['form'] = 'Your session timed out. Please check your details and send the form again.';
    }

    // 2. The same rules as the browser checks, plus the database limits
    foreach (['first_name' => 'first name', 'last_name' => 'last name'] as $field => $label) {
        if ($old[$field] === '') {
            $errors[$field] = "Enter your $label.";
        } elseif (mb_strlen($old[$field]) > 50) {
            $errors[$field] = ucfirst($label) . ' can be up to 50 characters.';
        }
    }

    if ($old['email'] === '') {
        $errors['email'] = 'Enter your email.';
    } elseif (strlen($old['email']) > 255 || !filter_var($old['email'], FILTER_VALIDATE_EMAIL)) {
        $errors['email'] = 'Enter an email address like name@example.com.';
    }

    if (strlen($password) < PASSWORD_MIN || !preg_match('/\d/', $password)) {
        $errors['password'] = 'Your password needs at least 8 characters, including a number.';
    } elseif (strlen($password) > PASSWORD_MAX_BYTES) {
        $errors['password'] = 'Your password can be up to 72 characters.';
    }

    if ($confirm === '') {
        $errors['password_confirm'] = 'Type your password again.';
    } elseif (!hash_equals($password, $confirm)) {
        $errors['password_confirm'] = 'The two passwords do not match.';
    }

    if (!$agreed) {
        $errors['agree'] = 'Please tick this box to continue.';
    }

    // 3. One account per email (users.email is UNIQUE)
    if (!isset($errors['email'])) {
        $check = db()->prepare('SELECT 1 FROM users WHERE email = ?');
        $check->execute([$old['email']]);
        if ($check->fetchColumn()) {
            $errors['email'] = 'There is already an account with this email. Log in instead.';
        }
    }

    // 4. All good: hash the password and save the member
    if (!$errors) {
        // password_hash() makes a one-way bcrypt hash with its own random salt,
        // e.g. "$2y$10$...". The plain password is never stored or logged.
        $hash = password_hash($password, PASSWORD_DEFAULT);

        try {
            $insert = db()->prepare(
                'INSERT INTO users (first_name, last_name, email, password_hash, terms_accepted_at)
                 VALUES (?, ?, ?, ?, NOW())'
            );
            $insert->execute([$old['first_name'], $old['last_name'], $old['email'], $hash]);

            log_in_user((int) db()->lastInsertId(), $old['first_name']);
            flash('Grazie, ' . $old['first_name'] . '! Your account is ready. Benvenuto a tavola.');
            redirect('index.php');
        } catch (PDOException $error) {
            if ($error->getCode() === '23000') {
                // Someone signed up with the same email a moment ago
                $errors['email'] = 'There is already an account with this email. Log in instead.';
            } else {
                throw $error;
            }
        }
    }
}

$pageTitle   = 'Sign up';
$currentPage = 'register';
include 'includes/header.php';

// Prints the value the visitor typed, made safe for an HTML attribute
function old_value(array $old, string $field): string {
    return htmlspecialchars($old[$field] ?? '', ENT_QUOTES, 'UTF-8');
}

// Prints the server error for a field (same markup as forms.js makes in the browser)
function field_error(array $errors, string $field, string $inputId): string {
    if (empty($errors[$field])) return '';
    return '<p class="ff-error" id="' . $inputId . 'Error">' . htmlspecialchars($errors[$field]) . '</p>';
}

// aria-invalid and aria-describedby for a field that has a server error
function error_attrs(array $errors, string $field, string $inputId, string $hintId = ''): string {
    $ids = trim($hintId . (empty($errors[$field]) ? '' : ' ' . $inputId . 'Error'));
    $attrs = $ids ? ' aria-describedby="' . $ids . '"' : '';
    return empty($errors[$field]) ? $attrs : $attrs . ' aria-invalid="true"';
}
?>

<!--
  Sign up page: the same two-panel "auth card" as login.php.
  Input names match the users table columns (first_name, last_name, email).
-->
<main id="main" class="auth-page">
  <div class="container-xl">
    <nav aria-label="Breadcrumb">
      <ol class="crumbs">
        <li><a href="index.php">Home</a></li>
        <li><span aria-current="page">Sign up</span></li>
      </ol>
    </nav>

    <div class="auth-card">
      <div class="auth-card__intro">
        <div class="auth-card__art" aria-hidden="true"><?php include 'includes/art/community.php'; ?></div>
        <h1 class="auth-card__title">Create your account</h1>
        <p class="ff-italian ff-italian--lg ff-italian--sable">Benvenuto a tavola</p>
        <p class="auth-card__lead">Pull up a chair. A free account lets you cook along with the whole FoodFusion family.</p>
      </div>

      <div class="auth-card__main">
        <form id="registerForm" action="register.php" method="post" novalidate>
          <h2 class="auth-card__heading">Sign up</h2>
          <p class="auth-card__sub">It is free and takes about a minute.</p>

          <?= csrf_field() ?>

          <?php if ($errors): ?>
            <?php $fieldErrors = count(array_diff_key($errors, ['form' => true])); ?>
            <div class="auth-alert" id="registerAlert" role="alert">
              <i class="bi bi-exclamation-triangle" aria-hidden="true"></i>
              <div>
                <p class="m-0 fw-bold">We could not create your account yet</p>
                <?php if (isset($errors['form'])): ?>
                  <p class="m-0"><?= htmlspecialchars($errors['form']) ?></p>
                <?php endif; ?>
                <?php if ($fieldErrors): ?>
                  <p class="m-0">Please fix the <?= $fieldErrors === 1 ? 'field' : $fieldErrors . ' fields' ?> marked below.</p>
                <?php endif; ?>
              </div>
            </div>
          <?php endif; ?>

          <div class="auth-fields">
            <div class="auth-fields__pair">
              <div class="ff-field">
                <label for="regFirst">First name</label>
                <input id="regFirst" name="first_name" type="text" required maxlength="50" autocomplete="given-name"
                       value="<?= old_value($old, 'first_name') ?>"<?= error_attrs($errors, 'first_name', 'regFirst') ?>>
                <?= field_error($errors, 'first_name', 'regFirst') ?>
              </div>
              <div class="ff-field">
                <label for="regLast">Last name</label>
                <input id="regLast" name="last_name" type="text" required maxlength="50" autocomplete="family-name"
                       value="<?= old_value($old, 'last_name') ?>"<?= error_attrs($errors, 'last_name', 'regLast') ?>>
                <?= field_error($errors, 'last_name', 'regLast') ?>
              </div>
            </div>

            <div class="ff-field">
              <label for="regEmail">Email</label>
              <div class="input-icon">
                <i class="bi bi-envelope" aria-hidden="true"></i>
                <input id="regEmail" name="email" type="email" required maxlength="255" autocomplete="email" placeholder="name@example.com"
                       value="<?= old_value($old, 'email') ?>"<?= error_attrs($errors, 'email', 'regEmail') ?>>
              </div>
              <?= field_error($errors, 'email', 'regEmail') ?>
            </div>

            <div class="ff-field">
              <label for="regPassword">Password</label>
              <div class="input-icon">
                <i class="bi bi-lock" aria-hidden="true"></i>
                <input id="regPassword" name="password" type="password" required minlength="8" autocomplete="new-password"
                       data-rule="new-password"<?= error_attrs($errors, 'password', 'regPassword', 'regPasswordHint') ?>>
                <button type="button" class="input-icon__toggle" data-password-toggle="regPassword" aria-label="Show password" aria-pressed="false"><i class="bi bi-eye" aria-hidden="true"></i></button>
              </div>
              <ul class="pw-checklist" id="regPasswordHint" data-password-checklist="regPassword">
                <li data-check="length"><i class="bi bi-circle" aria-hidden="true"></i> At least 8 characters</li>
                <li data-check="number"><i class="bi bi-circle" aria-hidden="true"></i> At least one number</li>
              </ul>
              <?= field_error($errors, 'password', 'regPassword') ?>
            </div>

            <div class="ff-field">
              <label for="regConfirm">Type the password again</label>
              <div class="input-icon">
                <i class="bi bi-lock" aria-hidden="true"></i>
                <input id="regConfirm" name="password_confirm" type="password" required autocomplete="new-password"
                       data-match="regPassword" data-error-message="Type your password again."<?= error_attrs($errors, 'password_confirm', 'regConfirm') ?>>
                <button type="button" class="input-icon__toggle" data-password-toggle="regConfirm" aria-label="Show password" aria-pressed="false"><i class="bi bi-eye" aria-hidden="true"></i></button>
              </div>
              <?= field_error($errors, 'password_confirm', 'regConfirm') ?>
            </div>

            <div class="ff-check">
              <input id="regAgree" name="agree" type="checkbox" required<?= error_attrs($errors, 'agree', 'regAgree') ?>>
              <label for="regAgree">I agree to the <a href="privacy.php">privacy policy</a> and <a href="cookies.php">cookie policy</a>.</label>
              <?= field_error($errors, 'agree', 'regAgree') ?>
            </div>
          </div>

          <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg w-100 mt-4">Create account</button>
        </form>

        <p class="auth-divider"><span>Already a member?</span></p>
        <a class="ff-btn ff-btn--outline ff-btn--lg w-100" href="login.php">Log in</a>
      </div>

      <div class="auth-card__perks">
        <h2 class="auth-card__perks-title"><i class="bi bi-stars" aria-hidden="true"></i> What you get</h2>
        <ul class="auth-perks">
          <li><span class="auth-perks__icon"><i class="bi bi-bookmark-heart" aria-hidden="true"></i></span><span>Save your favourite recipes in one place.</span></li>
          <li><span class="auth-perks__icon"><i class="bi bi-chat-heart" aria-hidden="true"></i></span><span>Share recipes, tips and family stories, and comment on others.</span></li>
          <li><span class="auth-perks__icon"><i class="bi bi-calendar-heart" aria-hidden="true"></i></span><span>Save a seat at our cooking classes and events.</span></li>
        </ul>
        <div class="auth-card__tiles" aria-hidden="true"></div>
      </div>
    </div>
  </div>
</main>

<?php include 'includes/footer.php'; ?>
