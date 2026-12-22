/* =====================================================================
   recipe-share.js: "Share to Community Cookbook" for ANY recipe (stage 9d).
   Used by recipe.php (a button) and recipes.php (a small icon on every card).

   shareAreaHtml(recipe, compact) draws the control for one recipe:
     guest            "Log in to share" (opens the Join us pop-up)
     member           "Share to Community Cookbook" (opens the share pop-up)
     already shared   "Shared, see your post" (community.php#post-N)
   The share pop-up (includes/share-modal.php, members only) has an
   optional note and an optional photo of the member's own cook, and is
   sent to api/recipe_share.php (through shareRecipe() in data.js). The
   server checks everything again: login, CSRF token, length, photo, and
   one share per member per recipe (409).
   ===================================================================== */

'use strict';

/* The pop-up is only on the page for logged-in members */
function isMember() { return !!document.getElementById('shareModal'); }

function shareControlHtml(recipe, compact) {
  const name = escapeHtml(recipe.title);
  if (recipe.shared_post_id) {
    const href = `community.php#post-${recipe.shared_post_id}`;
    return compact
      ? `<a class="icon-btn share-icon is-shared" href="${href}" title="Shared, see your post" aria-label="Shared, see your post about ${name}"><i class="bi bi-check2" aria-hidden="true"></i></a>`
      : `<a class="ff-btn ff-btn--outline" href="${href}"><i class="bi bi-check2-circle" aria-hidden="true"></i> Shared, see your post</a>`;
  }
  if (!isMember()) {
    return compact
      ? `<button type="button" class="icon-btn share-icon" data-bs-toggle="modal" data-bs-target="#joinModal" title="Log in to share" aria-label="Log in to share ${name}"><i class="bi bi-share" aria-hidden="true"></i></button>`
      : `<button type="button" class="ff-btn ff-btn--outline" data-bs-toggle="modal" data-bs-target="#joinModal"><i class="bi bi-box-arrow-in-right" aria-hidden="true"></i> Log in to share</button>`;
  }
  return compact
    ? `<button type="button" class="icon-btn share-icon" data-share-recipe="${recipe.id}" title="Share to Community Cookbook" aria-label="Share ${name} to the Community Cookbook"><i class="bi bi-share" aria-hidden="true"></i></button>`
    : `<button type="button" class="ff-btn ff-btn--primary" data-share-recipe="${recipe.id}"><i class="bi bi-people" aria-hidden="true"></i> Share to Community Cookbook</button>`;
}

/* The wrapper keeps what is needed to draw the control again after sharing */
function shareAreaHtml(recipe, compact = false) {
  return `<span class="share-area${compact ? ' share-area--icon' : ''}" data-share-area="${recipe.id}" data-title="${escapeHtml(recipe.title)}"${compact ? ' data-compact="1"' : ''}>${shareControlHtml(recipe, compact)}</span>`;
}

/* Every control for this recipe on the page becomes "Shared, see your post" */
function markRecipeShared(recipeId, postId) {
  document.querySelectorAll(`[data-share-area="${recipeId}"]`).forEach(area => {
    area.innerHTML = shareControlHtml({ id: recipeId, title: area.dataset.title, shared_post_id: postId }, area.dataset.compact === '1');
  });
  // Pages that keep their own copy of the recipes (recipes.js) update it too
  document.dispatchEvent(new CustomEvent('recipe-shared', { detail: { recipeId, postId } }));
}

function setupRecipeSharing() {
  const modalElement = document.getElementById('shareModal');
  if (!modalElement || typeof bootstrap === 'undefined') return;
  const modal = bootstrap.Modal.getOrCreateInstance(modalElement);
  const form = document.getElementById('shareForm');
  const status = document.getElementById('shareFormStatus');
  const submit = form.querySelector('[type="submit"]');
  const cancel = form.querySelector('.event-modal__actions [data-bs-dismiss]');
  const count = form.querySelector('[data-char-count="share"]');
  let recipeId = null;

  const updateCount = () => { count.textContent = [...form.body.value].length; };
  form.body.addEventListener('input', updateCount);

  setupDropZone(form.querySelector('.event-dropzone'), form.photo);   // forms.js
  setupPhotoPreview({
    input: form.photo,
    preview: document.getElementById('sharePhotoPreview'),
    image: document.getElementById('sharePhotoPreviewImg'),
    removeButton: document.getElementById('sharePhotoRemove'),
    nameElement: document.getElementById('sharePhotoName')
  });

  // Open the pop-up for the recipe whose button was pressed (one listener for the page)
  document.addEventListener('click', event => {
    const button = event.target.closest('[data-share-recipe]');
    if (!button) return;
    recipeId = Number(button.dataset.shareRecipe);
    form.reset();
    clearFormErrors(form);
    form.recipe_id.value = recipeId;
    document.getElementById('shareRecipeName').textContent = button.closest('[data-share-area]').dataset.title;
    status.textContent = '';
    submit.hidden = false;
    cancel.textContent = 'Cancel';
    updateCount();
    modal.show(button);
  });

  modalElement.addEventListener('shown.bs.modal', () => form.body.focus());
  modalElement.addEventListener('hidden.bs.modal', () => {
    // Back to this recipe's control (it may have become "Shared, see your post")
    document.querySelector(`[data-share-area="${recipeId}"] a, [data-share-area="${recipeId}"] button`)?.focus();
  });

  // Shared (or found to be shared already): say so in the pop-up, with a link to the post
  function done(message, postId) {
    markRecipeShared(recipeId, postId);
    status.innerHTML = `${escapeHtml(message)} <a href="community.php#post-${postId}">See your post</a>`;
    submit.hidden = true;
    cancel.textContent = 'Close';
    status.querySelector('a').focus();
  }

  setupValidatedForm(form, async (validForm, event) => {
    event.preventDefault();
    submit.disabled = true;
    status.textContent = 'Sharing…';
    try {
      const result = await shareRecipe(recipeId, validForm.body.value, validForm.photo.files[0] || null);   // data.js
      done(result.message, result.post_id);
    } catch (error) {
      const errors = (error.data && error.data.errors) || {};
      if (error.status === 409 && error.data && error.data.post_id) {
        done(error.message, error.data.post_id);
      } else if (Object.keys(errors).length) {
        Object.entries(errors).forEach(([name, message]) => { if (validForm[name]) showFieldError(validForm[name], message); });
        status.textContent = 'Please check the highlighted field.';
        validForm[Object.keys(errors)[0]]?.focus();
      } else {
        status.innerHTML = error.status === 401
          ? 'Your session has ended. <a href="login.php">Log in again</a> to share.'
          : escapeHtml(error.message);
      }
    } finally {
      submit.disabled = false;
    }
  });
}

document.addEventListener('DOMContentLoaded', setupRecipeSharing);
