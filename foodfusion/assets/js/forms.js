/* =====================================================================
   forms.js: friendly client-side validation for every form on the site.

   HTML attributes describe the rules:
     required, type="email", minlength, maxlength, accept (files)
     data-rule="new-password"   at least 8 characters including a number
     data-match="otherId"       must be the same as another field (confirm password)
     data-error-message="..."   a custom "this field is empty" message
     input.fieldCheck = fn       a page's own rule (e.g. the recipe pop-up's
                                ingredient lines): returns a message or ''
   This file turns them into clear messages under each field, linked to
   the field with aria-describedby so screen readers read them out.

   IMPORTANT: browser checks are only for convenience. Anyone can switch
   JavaScript off, so in phase 2 the PHP files validate everything again.
   ===================================================================== */

'use strict';

const MAX_PHOTO_MB = 2;

/* The visible label text of a field (or of its group) */
function fieldLabel(input) {
  const group = input.closest('fieldset');
  if ((input.type === 'radio') && group) return group.querySelector('legend').textContent.trim();
  return input.labels && input.labels[0] ? input.labels[0].textContent.replace('(optional)', '').trim() : 'This field';
}

/* Return an error message for one field, or '' if it is fine. */
function getFieldError(input) {
  const label = fieldLabel(input);

  // Fields inside a hidden part of the form (e.g. recipe-only fields) are skipped
  if (input.closest('[hidden]') || input.disabled) return '';

  if (input.type === 'checkbox') {
    return input.required && !input.checked ? 'Please tick this box to continue.' : '';
  }

  if (input.type === 'radio') {
    const checked = input.form.querySelector(`input[name="${input.name}"]:checked`);
    return input.required && !checked ? (input.dataset.errorMessage || `Choose one option for "${label}".`) : '';
  }

  if (input.type === 'file') {
    const file = input.files[0];
    if (!file) return input.required ? 'Choose a photo to upload.' : '';
    if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.type)) return 'The photo must be a JPG, PNG or WebP image.';
    if (file.size > MAX_PHOTO_MB * 1024 * 1024) return `The photo must be smaller than ${MAX_PHOTO_MB} MB.`;
    return '';
  }

  const value = input.value.trim();

  if (input.required && value === '') {
    if (input.dataset.errorMessage) return input.dataset.errorMessage;
    // "Your first name" -> "Enter your first name." (not "your your"); "Region" -> "Choose a region."
    const name = label.toLowerCase().replace(/^your\s+/, '');
    return input.tagName === 'SELECT'
      ? `Choose ${/^[aeiou]/.test(name) ? 'an' : 'a'} ${name}.`
      : `Enter your ${name}.`;
  }
  if (value === '') return '';

  if (input.type === 'email' && input.validity.typeMismatch) {
    return 'Enter an email address like name@example.com.';
  }
  if (input.dataset.rule === 'new-password' && (value.length < 8 || !/\d/.test(value))) {
    return 'Your password needs at least 8 characters, including a number.';
  }
  if (input.dataset.match) {
    // Compare the raw values: spaces count in a password
    const other = document.getElementById(input.dataset.match);
    if (other && input.value !== other.value) return 'The two passwords do not match.';
  }
  if (input.minLength > 0 && value.length < input.minLength) {
    return `${label} needs at least ${input.minLength} characters (you have ${value.length}).`;
  }
  // maxlength stops typing, but pasted or scripted text can still be longer
  if (input.maxLength > 0 && value.length > input.maxLength) {
    return `${label} can be at most ${input.maxLength} characters (you have ${value.length}).`;
  }
  if (input.type === 'number') {
    const number = Number(value);
    const tooLow = input.min !== '' && number < Number(input.min);
    const tooHigh = input.max !== '' && number > Number(input.max);
    if (!Number.isInteger(number) || tooLow || tooHigh) {
      return input.dataset.rangeMessage || `${label} must be a whole number from ${input.min} to ${input.max}.`;
    }
  }
  // Dates as "YYYY-MM-DD" sort like text, so min and max compare directly
  if (input.type === 'date') {
    if (input.min && value < input.min) return input.dataset.minMessage || `${label} must be ${input.min} or later.`;
    if (input.max && value > input.max) return input.dataset.maxMessage || `${label} must be ${input.max} or earlier.`;
  }
  // A start time must still be ahead when the date is today
  if (input.dataset.rule === 'future-time') {
    const date = document.getElementById(input.dataset.dateField).value;
    if (date && new Date(`${date}T${value}`) <= new Date()) {
      return 'That time has already passed today. Choose a later time.';
    }
  }
  if (typeof input.fieldCheck === 'function') return input.fieldCheck() || '';
  return '';
}

/* Show or clear the message under a field and link it with aria-describedby. */
function showFieldError(input, message) {
  const errorId = (input.type === 'radio' ? input.name : input.id) + 'Error';
  let errorElement = document.getElementById(errorId);

  // Keep any hint ids that were already in aria-describedby
  const describedBy = (input.getAttribute('aria-describedby') || '')
    .split(' ')
    .filter(id => id && id !== errorId);

  if (message) {
    if (!errorElement) {
      errorElement = document.createElement('p');
      errorElement.className = 'ff-error';
      errorElement.id = errorId;
      input.closest('.ff-field, .ff-check, fieldset').appendChild(errorElement);
    }
    errorElement.textContent = message;
    input.setAttribute('aria-invalid', 'true');
    describedBy.push(errorId);
  } else {
    if (errorElement) errorElement.remove();
    input.removeAttribute('aria-invalid');
  }

  if (describedBy.length) {
    input.setAttribute('aria-describedby', describedBy.join(' '));
  } else {
    input.removeAttribute('aria-describedby');
  }
}

/* The fields to check. For a radio group, only its first radio stands for the group. */
function fieldsToCheck(form) {
  const seenRadioGroups = new Set();
  return Array.from(form.querySelectorAll('input, select, textarea')).filter(input => {
    if (input.type === 'hidden' || input.type === 'submit') return false;
    if (input.type !== 'radio') return true;
    if (seenRadioGroups.has(input.name)) return false;
    seenRadioGroups.add(input.name);
    return true;
  });
}

/*
 * Attach validation to a form.
 * onValid(form, event) runs when every field passes.
 */
function setupValidatedForm(form, onValid) {
  if (!form) return;

  // Once a field shows an error, re-check it while the user types, so the
  // message disappears as soon as it is fixed. (Checking on "blur" instead
  // made the layout jump while clicking the next field, so clicks missed.)
  form.addEventListener('input', event => recheck(event.target));
  form.addEventListener('change', event => recheck(event.target));

  function recheck(target) {
    // For a radio, the error lives on the first radio of its group
    const field = target.type === 'radio' ? form.querySelector(`input[name="${target.name}"]`) : target;
    if (field && field.getAttribute('aria-invalid') === 'true') showFieldError(field, getFieldError(field));

    // Changing a password also re-checks the "type it again" field that copies it
    if (target.id) {
      const copy = form.querySelector(`[data-match="${target.id}"][aria-invalid="true"]`);
      if (copy) showFieldError(copy, getFieldError(copy));
    }
  }

  form.addEventListener('submit', event => {
    let firstInvalid = null;
    fieldsToCheck(form).forEach(input => {
      const message = getFieldError(input);
      showFieldError(input, message);
      if (message && !firstInvalid) firstInvalid = input;
    });

    if (firstInvalid) {
      event.preventDefault();
      firstInvalid.focus();
      return;
    }
    onValid(form, event);
  });
}

/* Clear every error message in a form (e.g. after a successful send) */
function clearFormErrors(form) {
  fieldsToCheck(form).forEach(input => showFieldError(input, ''));
}


/* ---------- Photo preview (community post form, add-event pop-up) --- */
/*
 * The chosen photo is shown before it is sent. URL.createObjectURL() lets
 * the page show a file from the visitor's computer without uploading it.
 * A wrong type or a photo over 2 MB shows its message under the field at
 * once. onChange(url) gets the preview address, or null when cleared.
 * Returns { clear } for use after the form is sent.
 */
function setupPhotoPreview({ input, preview, image, removeButton, nameElement = null, onChange = () => {} }) {
  let photoUrl = null;

  function clear() {
    if (photoUrl) URL.revokeObjectURL(photoUrl);   // free the memory
    photoUrl = null;
    image.removeAttribute('src');
    preview.hidden = true;
    if (nameElement) nameElement.textContent = '';
    onChange(null);
  }

  input.addEventListener('change', () => {
    clear();
    const file = input.files[0];
    if (!file) return;
    const message = getFieldError(input);
    showFieldError(input, message);
    if (message) return;
    photoUrl = URL.createObjectURL(file);
    image.src = photoUrl;
    if (nameElement) nameElement.textContent = file.name;
    preview.hidden = false;
    onChange(photoUrl);
  });

  removeButton.addEventListener('click', () => {
    input.value = '';
    showFieldError(input, '');
    clear();
    input.focus();
  });

  // After form.reset() the file is gone; the timeout lets the reset finish first
  input.form.addEventListener('reset', () => setTimeout(() => { if (!input.files.length) clear(); }));
  return { clear };
}

/* ---------- Drop zone for a file field -------------------------------- */
/*
 * <label class="..." for="fileInput"> wraps the real file input, so a click,
 * or Enter / Space on the focused input, opens the file picker as usual.
 * This adds drag and drop: the first dropped file goes into the input and
 * a "change" event runs the same checks and preview as choosing it.
 */
function setupDropZone(zone, input) {
  const stop = event => { event.preventDefault(); event.stopPropagation(); };
  ['dragenter', 'dragover'].forEach(type => zone.addEventListener(type, event => {
    stop(event);
    event.dataTransfer.dropEffect = 'copy';
    zone.classList.add('is-dragging');
  }));
  zone.addEventListener('dragleave', event => {
    if (!zone.contains(event.relatedTarget)) zone.classList.remove('is-dragging');
  });
  zone.addEventListener('drop', event => {
    stop(event);
    zone.classList.remove('is-dragging');
    const file = event.dataTransfer.files[0];
    if (!file) return;
    const files = new DataTransfer();   // keep only the first file
    files.items.add(file);
    input.files = files.files;
    input.dispatchEvent(new Event('change', { bubbles: true }));
  });
}


/* ---------- Show / hide password buttons ------------------------------ */
/*
 * <button data-password-toggle="inputId" aria-label="Show password" aria-pressed="false">
 * The label stays "Show password"; aria-pressed says whether it is shown.
 */
function setupPasswordToggles() {
  document.querySelectorAll('[data-password-toggle]').forEach(button => {
    const input = document.getElementById(button.dataset.passwordToggle);
    if (!input) return;
    button.addEventListener('click', () => {
      const show = input.type === 'password';
      input.type = show ? 'text' : 'password';
      button.setAttribute('aria-pressed', String(show));
      button.querySelector('i').className = show ? 'bi bi-eye-slash' : 'bi bi-eye';
    });
  });
}


/* ---------- Live password checklist ----------------------------------- */
/*
 * <ul data-password-checklist="inputId"> with <li data-check="length|number">.
 * Each line gets a tick as soon as the password meets it. The list is the
 * field's hint (aria-describedby), so screen readers hear it on focus.
 */
const PASSWORD_CHECKS = {
  length: value => value.length >= 8,
  number: value => /\d/.test(value)
};

function setupPasswordChecklists() {
  document.querySelectorAll('[data-password-checklist]').forEach(list => {
    const input = document.getElementById(list.dataset.passwordChecklist);
    if (!input) return;
    const update = () => {
      list.querySelectorAll('[data-check]').forEach(item => {
        const met = PASSWORD_CHECKS[item.dataset.check](input.value);
        item.classList.toggle('is-met', met);
        item.querySelector('i').className = met ? 'bi bi-check-circle-fill' : 'bi bi-circle';
      });
    };
    input.addEventListener('input', update);
    input.form.addEventListener('reset', () => setTimeout(update));
    update();
  });
}


/* ---------- Sign up forms (the pop-up and register.php) -------------- */
/*
 * Both post to register.php. When every field passes, the browser sends
 * the form as normal; register.php checks everything again on the server.
 */
document.addEventListener('DOMContentLoaded', () => {
  setupPasswordToggles();
  setupPasswordChecklists();
  ['joinForm', 'registerForm'].forEach(id => {
    setupValidatedForm(document.getElementById(id), () => { /* valid: let it submit */ });
  });
});
