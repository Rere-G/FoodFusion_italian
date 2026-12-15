<!--
  "Sign up now" pop-up (Bootstrap modal). Opened by every "Join us" /
  "Sign up now" button, and once by itself on the homepage after 20 seconds.
  It has the same two-panel look as register.php and posts to it, so the
  server checks and saves both forms with the same code.
  The input names match the users table columns.
-->
<div class="modal fade join-modal" id="joinModal" tabindex="-1" aria-labelledby="joinTitle" aria-hidden="true">
  <div class="modal-dialog modal-lg modal-dialog-centered">
    <div class="modal-content">
      <button type="button" class="join-modal__close" data-bs-dismiss="modal" aria-label="Close">
        <i class="bi bi-x-lg" aria-hidden="true"></i>
      </button>

      <div class="join-modal__grid">
        <div class="join-modal__intro">
          <h2 class="join-modal__title" id="joinTitle">Sign up now.</h2>
          <p class="ff-italian ff-italian--lg ff-italian--sable">Benvenuto a tavola.</p>
          <p class="join-modal__lead">Pull up a chair. A free account lets you:</p>
          <ul class="auth-perks auth-perks--compact">
            <li><span class="auth-perks__icon"><i class="bi bi-bookmark-heart" aria-hidden="true"></i></span><span>save recipes</span></li>
            <li><span class="auth-perks__icon"><i class="bi bi-calendar-heart" aria-hidden="true"></i></span><span>book cooking classes</span></li>
            <li><span class="auth-perks__icon"><i class="bi bi-chat-heart" aria-hidden="true"></i></span><span>share your own dishes</span></li>
          </ul>
          <div class="auth-card__tiles" aria-hidden="true"></div>
        </div>

        <div class="join-modal__main">
          <form id="joinForm" action="register.php" method="post" novalidate>
            <?= csrf_field() ?>
            <div class="auth-fields">
              <div class="auth-fields__pair">
                <div class="ff-field">
                  <label for="joinFirst">First name</label>
                  <input id="joinFirst" name="first_name" type="text" autocomplete="given-name" required maxlength="50">
                </div>
                <div class="ff-field">
                  <label for="joinLast">Last name</label>
                  <input id="joinLast" name="last_name" type="text" autocomplete="family-name" required maxlength="50">
                </div>
              </div>
              <div class="ff-field">
                <label for="joinEmail">Email</label>
                <div class="input-icon">
                  <i class="bi bi-envelope" aria-hidden="true"></i>
                  <input id="joinEmail" name="email" type="email" autocomplete="email" placeholder="name@example.com" required maxlength="255">
                </div>
              </div>
              <div class="ff-field">
                <label for="joinPassword">Password</label>
                <div class="input-icon">
                  <i class="bi bi-lock" aria-hidden="true"></i>
                  <input id="joinPassword" name="password" type="password" autocomplete="new-password"
                         required minlength="8" data-rule="new-password" aria-describedby="joinPasswordHint">
                  <button type="button" class="input-icon__toggle" data-password-toggle="joinPassword" aria-label="Show password" aria-pressed="false"><i class="bi bi-eye" aria-hidden="true"></i></button>
                </div>
                <ul class="pw-checklist" id="joinPasswordHint" data-password-checklist="joinPassword">
                  <li data-check="length"><i class="bi bi-circle" aria-hidden="true"></i> At least 8 characters</li>
                  <li data-check="number"><i class="bi bi-circle" aria-hidden="true"></i> At least one number</li>
                </ul>
              </div>
              <div class="ff-field">
                <label for="joinConfirm">Type the password again</label>
                <div class="input-icon">
                  <i class="bi bi-lock" aria-hidden="true"></i>
                  <input id="joinConfirm" name="password_confirm" type="password" autocomplete="new-password"
                         required data-match="joinPassword" data-error-message="Type your password again.">
                  <button type="button" class="input-icon__toggle" data-password-toggle="joinConfirm" aria-label="Show password" aria-pressed="false"><i class="bi bi-eye" aria-hidden="true"></i></button>
                </div>
              </div>
              <div class="ff-check">
                <input id="joinAgree" name="agree" type="checkbox" required>
                <label for="joinAgree">I agree to the <a href="privacy.php">privacy policy</a> and <a href="cookies.php">cookie policy</a>.</label>
              </div>
            </div>

            <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg w-100 mt-4">Create account</button>
          </form>

          <p class="join-modal__switch">Already a member? <a href="login.php" class="fw-bold">Log in</a></p>
        </div>
      </div>
    </div>
  </div>
</div>
