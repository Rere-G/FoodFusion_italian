/* =====================================================================
   login.js: log-in form checks, lockout countdown and password reset form.

   The lockout itself is NOT here. login.php enforces it with the users
   table (failed_attempts, lockout_until), so clearing the browser cannot
   get round it. While an account is paused, login.php prints the seconds
   left on the form (data-lock-seconds); this script only counts them down
   and re-opens the form at 0. Without JavaScript the form stays closed
   until the page is reloaded, and the server still refuses early tries.
   ===================================================================== */

'use strict';

(function () {
  const form = document.getElementById('loginForm');
  if (!form) return;

  // Browser checks (empty fields, email format); a valid form is sent to login.php
  setupValidatedForm(form, () => { /* valid: let it submit */ });

  /* ---------- Countdown while logging in is paused --------------------- */
  const lockSeconds = parseInt(form.dataset.lockSeconds || '0', 10);
  if (lockSeconds > 0) {
    const live = document.getElementById('loginLive');
    const alertBox = document.getElementById('loginAlert');
    const alertTitle = document.getElementById('loginAlertTitle');
    const alertText = document.getElementById('loginAlertText');
    const button = document.getElementById('loginButton');
    const endsAt = Date.now() + lockSeconds * 1000;

    // 161 -> "2:41"
    const clock = seconds => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;

    const tick = () => {
      const left = Math.ceil((endsAt - Date.now()) / 1000);
      if (left > 0) {
        // Changes every second, so it is not announced each time
        alertText.textContent = `For your security, logging in is paused after 3 wrong passwords. Try again in ${clock(left)}.`;
        return;
      }
      clearInterval(timer);
      form.querySelectorAll('input, button').forEach(element => { element.disabled = false; });
      button.textContent = 'Log in';
      alertBox.classList.add('auth-alert--info');
      alertBox.removeAttribute('role');
      alertBox.querySelector('.attempt-dots')?.remove();
      alertTitle.textContent = 'You can try again now';
      alertText.textContent = 'You have 3 fresh attempts. Check your password carefully, or reset it below.';
      live.textContent = 'You can try logging in again now.';
      form.elements.email.focus();
    };

    const timer = setInterval(tick, 1000);
    tick();
  }

  /* ---------- Password reset (demo, not part of Task 2) ---------------- */
  setupValidatedForm(document.getElementById('resetForm'), (resetForm, event) => {
    event.preventDefault();
    // The same message whether or not the email has an account, so nobody can
    // use this form to find out who is a member.
    document.getElementById('resetStatus').textContent =
      'If an account uses that email, a reset link is on its way. (Demo: emails are sent in phase 2.)';
    resetForm.reset();
  });
})();
