<?php
/*
 * "Share to Community Cookbook" pop-up (Bootstrap modal), stage 9d.
 * recipe.php and recipes.php include it for logged-in members only;
 * guests get "Log in to share", which opens the Join us pop-up.
 * One pop-up serves every recipe on the page: assets/js/recipe-share.js
 * puts the chosen recipe's id and name in it when it opens, and sends it
 * with fetch to api/recipe_share.php, which checks every rule again.
 *
 * Same frame as the add-event and add-recipe pop-ups (sections 33-34 of
 * style.css), but small: an optional note and an optional photo of the
 * member's own cook. Without a photo, the post shows the recipe's photo.
 */
?>
<div class="modal fade event-modal share-modal" id="shareModal" tabindex="-1" aria-labelledby="shareModalTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable modal-fullscreen-sm-down">
    <form id="shareForm" class="modal-content" action="api/recipe_share.php" method="post" enctype="multipart/form-data" novalidate>
      <input type="hidden" name="recipe_id" value="">
      <div class="event-modal__head">
        <h2 class="event-modal__title" id="shareModalTitle">Share to Community Cookbook</h2>
        <p class="event-modal__it" lang="it">Condividi la ricetta</p>
        <button type="button" class="join-modal__close" data-bs-dismiss="modal" aria-label="Close">
          <i class="bi bi-x-lg" aria-hidden="true"></i>
        </button>
      </div>

      <div class="modal-body event-modal__body">
        <div class="event-modal__fields">
          <p class="share-modal__recipe"><i class="bi bi-journal-bookmark" aria-hidden="true"></i>
            <span>You are sharing <strong id="shareRecipeName">this recipe</strong>. It appears in the feed with a link to its page.</span></p>

          <div class="ff-field">
            <label for="shareBody">Say something about it <span class="event-optional">(optional)</span></label>
            <textarea id="shareBody" name="body" rows="4" maxlength="1500" aria-describedby="shareBodyHint shareBodyCount"
                      placeholder="How did it go? Did you change anything?"></textarea>
            <div class="event-group__hints">
              <p class="ff-hint" id="shareBodyHint">If you leave it empty, we use the recipe's short description.</p>
              <p class="ff-hint event-count" id="shareBodyCount"><span data-char-count="share">0</span> / 1500</p>
            </div>
          </div>

          <div class="ff-field event-photo">
            <p class="event-group__legend" id="sharePhotoLabel"><i class="bi bi-camera" aria-hidden="true"></i> Your photo <span class="event-optional">(optional)</span></p>
            <label class="event-dropzone" for="sharePhoto">
              <i class="bi bi-cloud-arrow-up event-dropzone__icon" aria-hidden="true"></i>
              <span class="event-dropzone__main">Drag a photo of your cook here or <span class="event-dropzone__browse">browse</span></span>
              <span class="event-dropzone__hint" id="sharePhotoHint">JPG, PNG or WebP, up to 2 MB. Without one, the post shows the recipe's photo.</span>
              <input id="sharePhoto" class="event-dropzone__input" name="photo" type="file" accept="image/jpeg,image/png,image/webp"
                     aria-labelledby="sharePhotoLabel" aria-describedby="sharePhotoHint">
            </label>
            <figure class="photo-preview" id="sharePhotoPreview" hidden>
              <img id="sharePhotoPreviewImg" alt="Preview of the photo you chose">
              <figcaption>
                <span class="event-photo__name" id="sharePhotoName"></span>
                <button type="button" class="link-button" id="sharePhotoRemove">Remove photo</button>
              </figcaption>
            </figure>
          </div>
        </div>
      </div>

      <div class="modal-footer event-modal__actions">
        <p class="form-status form-status--box" id="shareFormStatus" role="status" aria-live="polite"></p>
        <button type="button" class="ff-btn ff-btn--outline" data-bs-dismiss="modal">Cancel</button>
        <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg"><i class="bi bi-people" aria-hidden="true"></i> Share it</button>
      </div>
    </form>
  </div>
</div>
