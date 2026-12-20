/* =====================================================================
   recipe-page.js: fills recipe.php for one recipe.
   The id comes from the page (printed by PHP from ?id=...). The servings
   scaler and cook mode come from recipe.js (setupCookAlong).
   A member's own recipe also gets the owner panel (stage 9b): share it
   to the Community Cookbook (api/recipe_share.php) or delete it
   (api/recipe_delete.php) after an in-page "are you sure?" panel.
   ===================================================================== */

'use strict';

(async function () {
  const main = document.getElementById('main');
  const recipeId = Number(main.dataset.recipeId);
  const recipe = await getRecipe(recipeId);

  // Unknown id: hide the recipe sections and show the "not found" message
  if (!recipe) {
    document.querySelectorAll('.recipe-hero, #cookSection, #moreSection, .recipe-hero + .ff-stripes')
      .forEach(section => { section.hidden = true; });
    document.getElementById('recipeNotFound').hidden = false;
    document.title = 'Recipe not found | FoodFusion';
    return;
  }

  document.title = `${recipe.title} | FoodFusion`;

  /* ---------- Header ---------------------------------------------------- */
  document.getElementById('crumbTitle').textContent = recipe.title;
  document.getElementById('recipeTitle').textContent = recipe.title;
  document.getElementById('recipeTitleEn').textContent = recipe.title_en;
  document.getElementById('recipeDesc').textContent = recipe.description;
  document.getElementById('recipeRegion').innerHTML =
    `${regionIcon(recipe.region, 18)} ${REGION_LABELS[recipe.region]} &middot; ${COURSE_LABELS[recipe.course]} (${COURSE_LABELS_EN[recipe.course].toLowerCase()})`;

  const chips = [
    `<li><i class="bi bi-clock" aria-hidden="true"></i> ${escapeHtml(recipeTimeLabel(recipe))}</li>`,
    `<li><i class="bi bi-bar-chart" aria-hidden="true"></i> ${DIFFICULTY_LABELS[recipe.difficulty]}</li>`,
    `<li><i class="bi bi-people" aria-hidden="true"></i> Serves ${recipe.base_servings}</li>`,
    ...recipe.dietary.map(d => `<li><i class="bi bi-check2-circle" aria-hidden="true"></i> ${DIETARY_LABELS[d]}</li>`)
  ];
  document.getElementById('recipeMeta').innerHTML = chips.join('');

  // A member's recipe says who added it
  if (recipe.added_by) {
    const by = document.getElementById('recipeBy');
    by.innerHTML = `<i class="bi bi-person" aria-hidden="true"></i> Added by <strong>${escapeHtml(recipe.added_by)}</strong>`;
    by.hidden = false;
  }
  if (recipe.mine) setupOwnerPanel(recipe);

  // The dish photo inside the arch; without one, the placeholder gets a caption.
  // The basil drawing stays either way, hanging over the frame.
  const photo = document.getElementById('recipePhoto');
  if (recipe.image) {
    const img = document.createElement('img');
    img.className = 'arch-photo__img';
    img.src = recipe.image;
    img.alt = recipe.image_alt;
    photo.classList.remove('photo-placeholder');
    photo.prepend(img);   // before the basil, so the sprig sits on top
  } else {
    photo.insertAdjacentText('beforeend', `Photo: ${recipe.image_alt}`);
  }

  // Social sharing (share.js)
  document.getElementById('recipeShare').innerHTML =
    shareRowHtml({ title: recipe.title, text: recipe.description, path: `recipe.php?id=${recipe.id}` });

  /* ---------- Ingredients, steps and cook mode (recipe.js) -------------- */
  document.getElementById('cookRecipeName').textContent = `Si cucina! ${recipe.title}`;
  setupCookAlong(document.getElementById('cookAlong'), recipe);

  /* ---------- More from the same region -------------------------------- */
  const more = (await getRecipes()).filter(r => r.region === recipe.region && r.id !== recipe.id).slice(0, 3);
  document.getElementById('moreTitle').textContent = `More from ${REGION_LABELS[recipe.region].replace('The ', 'the ')}`;
  document.getElementById('moreRecipes').innerHTML = more.map(r => `<li>${recipeCardHtml(r)}</li>`).join('');
})();


/* ---------- The owner's panel (stage 9b) ---------------------------------
   "Your recipe" badge, "Share to Community Cookbook" (or a link to the post
   once shared) and "Delete recipe". Deleting asks first in a panel on the
   page, not with confirm(), so it can be styled, read by screen readers
   and used with the keyboard. */
function setupOwnerPanel(recipe) {
  const panel = document.getElementById('recipeOwner');
  panel.hidden = false;

  function shareHtml() {
    return recipe.shared_post_id
      ? `<a class="ff-btn ff-btn--outline" href="community.php#post-${recipe.shared_post_id}"><i class="bi bi-check2-circle" aria-hidden="true"></i> Shared, see the post</a>`
      : `<button type="button" class="ff-btn ff-btn--primary" data-owner="share"><i class="bi bi-people" aria-hidden="true"></i> Share to Community Cookbook</button>`;
  }

  panel.innerHTML = `
    <p class="owner-panel__badge"><i class="bi bi-star-fill" aria-hidden="true"></i> Your recipe</p>
    <div class="owner-panel__actions">
      <span data-owner-area="share">${shareHtml()}</span>
      <button type="button" class="ff-btn ff-btn--outline owner-panel__delete" data-owner="delete" aria-expanded="false" aria-controls="deleteConfirm">
        <i class="bi bi-trash3" aria-hidden="true"></i> Delete recipe
      </button>
    </div>
    <div class="owner-panel__confirm" id="deleteConfirm" role="group" aria-labelledby="deleteConfirmText" hidden>
      <p id="deleteConfirmText" tabindex="-1"><strong>Delete “${escapeHtml(recipe.title)}” for good?</strong>
        ${recipe.shared_post_id ? 'Its Community Cookbook post, with its likes and comments, goes too.' : 'This cannot be undone.'}</p>
      <div class="owner-panel__actions">
        <button type="button" class="ff-btn ff-btn--danger" data-owner="confirm-delete"><i class="bi bi-trash3" aria-hidden="true"></i> Yes, delete it</button>
        <button type="button" class="ff-btn ff-btn--outline" data-owner="keep">No, keep it</button>
      </div>
    </div>
    <p class="form-status owner-panel__status" role="status" aria-live="polite" tabindex="-1"></p>`;

  const status = panel.querySelector('.owner-panel__status');
  const confirmBox = panel.querySelector('#deleteConfirm');
  const deleteButton = panel.querySelector('[data-owner="delete"]');
  const showConfirm = show => {
    confirmBox.hidden = !show;
    deleteButton.setAttribute('aria-expanded', String(show));
    (show ? panel.querySelector('#deleteConfirmText') : deleteButton).focus();
  };

  panel.addEventListener('click', async event => {
    const button = event.target.closest('[data-owner]');
    if (!button) return;
    const action = button.dataset.owner;

    if (action === 'delete') { showConfirm(confirmBox.hidden); return; }
    if (action === 'keep') { showConfirm(false); return; }

    button.disabled = true;
    try {
      if (action === 'share') {
        status.textContent = 'Sharing…';
        const result = await shareRecipe(recipe.id);   // data.js -> api/recipe_share.php
        recipe.shared_post_id = result.post_id;
        panel.querySelector('[data-owner-area="share"]').innerHTML = shareHtml();
        status.textContent = `${result.message} `;
        panel.querySelector('[data-owner-area="share"] a').focus();
      } else if (action === 'confirm-delete') {
        status.textContent = 'Deleting…';
        const result = await deleteRecipe(recipe.id);  // data.js -> api/recipe_delete.php
        window.location.href = result.url;            // the collection, with a "deleted" message
      }
    } catch (error) {
      button.disabled = false;
      status.innerHTML = error.status === 401
        ? 'Your session has ended. <a href="login.php">Log in again</a>.'
        : escapeHtml(error.message);
      status.focus();
    }
  });
}
