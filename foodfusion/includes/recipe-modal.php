<?php
/*
 * "Add your recipe" pop-up (Bootstrap modal), stage 9b.
 * recipes.php includes it for logged-in members only; guests get the
 * Join us pop-up instead. assets/js/recipe-form.js sends the form with
 * fetch to api/recipe_create.php, which checks every rule again.
 *
 * Same frame as the add-event pop-up (stage 6d): the form is the modal
 * content, the fields scroll in .modal-body, the heading and the buttons
 * stay on screen, and on wide screens a marine panel shows a live preview
 * of the recipe card. The fields follow the recipe page from top to
 * bottom, so each one lands in the same place on the member's recipe page.
 *
 * Regions, courses, difficulty levels and dietary preferences come from
 * their lookup tables. RECIPE_UNIT_TABLE (includes/recipe-lines.php) is
 * printed into data-unit-table, so the live ingredient check in the
 * browser converts with the same numbers as the server.
 */
require_once __DIR__ . '/recipe-lines.php';

$pdo = db();
$regions      = $pdo->query('SELECT slug, name, name_it FROM cuisines ORDER BY cuisine_id')->fetchAll();
$courses      = $pdo->query('SELECT slug, name, name_en FROM courses ORDER BY sort_order')->fetchAll();
$difficulties = $pdo->query('SELECT slug, label FROM difficulty_levels ORDER BY level')->fetchAll();
$diets        = $pdo->query('SELECT slug, label, description FROM dietary_preferences ORDER BY dietary_id')->fetchAll();
$e = fn(?string $text) => htmlspecialchars($text ?? '');
?>
<div class="modal fade event-modal recipe-modal" id="recipeModal" tabindex="-1" aria-labelledby="recipeModalTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable modal-fullscreen-sm-down">
    <form id="recipeForm" class="modal-content" action="api/recipe_create.php" method="post" enctype="multipart/form-data" novalidate
          data-unit-table="<?= $e(json_encode(RECIPE_UNIT_TABLE, JSON_UNESCAPED_UNICODE)) ?>">
      <div class="event-modal__head">
        <h2 class="event-modal__title" id="recipeModalTitle">Add your recipe</h2>
        <p class="event-modal__it" lang="it">La ricetta di casa</p>
        <button type="button" class="join-modal__close" data-bs-dismiss="modal" aria-label="Close">
          <i class="bi bi-x-lg" aria-hidden="true"></i>
        </button>
      </div>

      <div class="modal-body event-modal__body">
        <!-- Live preview: the card as the collection will show it (recipe-form.js).
             Hidden from screen readers because it repeats the form. -->
        <div class="event-modal__preview recipe-modal__preview" aria-hidden="true">
          <p class="event-modal__preview-label"><i class="bi bi-eye"></i> Live preview</p>
          <article class="recipe-card recipe-preview">
            <div class="recipe-card__photo"><img src="assets/img/recipe-default.svg" alt="" data-preview="photo"></div>
            <div class="recipe-card__body">
              <p class="recipe-card__region" data-preview="region">Region · Course</p>
              <p class="recipe-card__title" data-preview="title">Italian name</p>
              <p class="recipe-card__en" data-preview="title_en">English name</p>
              <p class="recipe-card__meta">
                <span><i class="bi bi-clock"></i> <span data-preview="time">Time</span></span>
                <span><i class="bi bi-bar-chart"></i> <span data-preview="difficulty">Difficulty</span></span>
                <span><i class="bi bi-people"></i> <span data-preview="serves">Serves 4</span></span>
              </p>
              <p class="recipe-card__tags" data-preview="diets"></p>
              <p class="recipe-preview__by">Added by <?= $e(current_user()['first_name'] ?? '') ?></p>
            </div>
          </article>
        </div>

        <div class="event-modal__fields">
          <p class="event-modal__lead">Your family's dish, in the collection next to ours. Each part of this form appears in the same place on your recipe page.</p>

          <!-- 1. Photo -->
          <div class="ff-field event-photo recipe-modal__first">
            <p class="event-group__legend" id="recipePhotoLabel"><i class="bi bi-image" aria-hidden="true"></i> Photo <span class="event-optional">(optional)</span></p>
            <label class="event-dropzone" for="recipePhoto">
              <i class="bi bi-cloud-arrow-up event-dropzone__icon" aria-hidden="true"></i>
              <span class="event-dropzone__main">Drag a photo here or <span class="event-dropzone__browse">browse</span></span>
              <span class="event-dropzone__hint" id="recipePhotoHint">JPG, PNG or WebP, up to 2 MB. Without one, your recipe gets our drawing of a bowl of pasta.</span>
              <input id="recipePhoto" class="event-dropzone__input" name="photo" type="file" accept="image/jpeg,image/png,image/webp"
                     aria-labelledby="recipePhotoLabel" aria-describedby="recipePhotoHint">
            </label>
            <figure class="photo-preview" id="recipePhotoPreview" hidden>
              <img id="recipePhotoPreviewImg" alt="Preview of the photo you chose">
              <figcaption>
                <span class="event-photo__name" id="recipePhotoName"></span>
                <button type="button" class="link-button" id="recipePhotoRemove">Remove photo</button>
              </figcaption>
            </figure>
          </div>
          <div class="ff-field mt-3">
            <label for="recipeImageAlt">Describe the photo <span class="event-optional">(optional)</span></label>
            <input id="recipeImageAlt" name="image_alt" type="text" maxlength="150" aria-describedby="recipeImageAltHint"
                   placeholder="e.g. Golden rice balls on a blue plate">
            <p class="ff-hint" id="recipeImageAltHint">For visitors who use a screen reader. If you leave it empty, we use "Photo of" and the Italian name.</p>
          </div>

          <!-- 2. Names -->
          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-pencil" aria-hidden="true"></i> The dish</legend>
            <div class="row g-3">
              <div class="col-sm-6 ff-field">
                <label for="recipeTitle">Italian name</label>
                <input id="recipeTitle" name="title" type="text" required minlength="3" maxlength="120"
                       placeholder="e.g. Arancini" data-error-message="Give the Italian name of the dish.">
              </div>
              <div class="col-sm-6 ff-field">
                <label for="recipeTitleEn">English name</label>
                <input id="recipeTitleEn" name="title_en" type="text" required minlength="3" maxlength="120"
                       placeholder="e.g. Fried stuffed rice balls" data-error-message="Give the English name of the dish.">
              </div>
            </div>

            <!-- 3. Region and course: real radio buttons styled as chips -->
            <fieldset class="ff-field event-locations">
              <legend class="event-field-label">Region</legend>
              <div class="event-chips">
                <?php foreach ($regions as $region): ?>
                <label class="event-chip"><input type="radio" name="region" value="<?= $e($region['slug']) ?>" required data-error-message="Choose the region.">
                  <span><?= $e($region['name']) ?> <small lang="it"><?= $e($region['name_it']) ?></small></span></label>
                <?php endforeach; ?>
              </div>
            </fieldset>
            <fieldset class="ff-field event-locations">
              <legend class="event-field-label">Course</legend>
              <div class="event-chips">
                <?php foreach ($courses as $course): ?>
                <label class="event-chip"><input type="radio" name="course" value="<?= $e($course['slug']) ?>" required data-error-message="Choose the course.">
                  <span lang="it"><?= $e($course['name']) ?> <small lang="en"><?= $e(strtolower($course['name_en'])) ?></small></span></label>
                <?php endforeach; ?>
              </div>
            </fieldset>

            <!-- 4. Short description -->
            <div class="ff-field">
              <label for="recipeDescription">Short description</label>
              <textarea id="recipeDescription" name="description" rows="3" required minlength="20" maxlength="300"
                        aria-describedby="recipeDescriptionHint recipeDescriptionCount" data-error-message="Write a short description of the dish."></textarea>
              <div class="event-group__hints">
                <p class="ff-hint" id="recipeDescriptionHint">What it is and why you love it, 20 to 300 characters.</p>
                <p class="ff-hint event-count" id="recipeDescriptionCount"><span data-char-count="description">0</span> / 300</p>
              </div>
            </div>
          </fieldset>

          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-clock" aria-hidden="true"></i> Time, difficulty and servings</legend>

            <!-- 5. Total time -->
            <fieldset class="ff-field event-locations recipe-time" aria-describedby="recipeTimeHint">
              <legend class="event-field-label">Total time</legend>
              <div class="recipe-time__row">
                <div class="ff-field recipe-time__part">
                  <label for="recipeHours">Hours</label>
                  <input id="recipeHours" name="time_hours" type="number" min="0" max="48" step="1" value="0" inputmode="numeric"
                         data-range-message="Hours must be a whole number from 0 to 48.">
                </div>
                <div class="ff-field recipe-time__part">
                  <label for="recipeMinutes">Minutes</label>
                  <input id="recipeMinutes" name="time_mins" type="number" min="0" max="59" step="1" value="30" inputmode="numeric"
                         data-range-message="Minutes must be a whole number from 0 to 59.">
                </div>
              </div>
              <p class="ff-hint" id="recipeTimeHint">From the first chop to the table.</p>
            </fieldset>
            <div class="ff-field">
              <label for="recipeTimeNote">Waiting time <span class="event-optional">(optional)</span></label>
              <input id="recipeTimeNote" name="time_note" type="text" maxlength="60" aria-describedby="recipeTimeNoteHint"
                     placeholder="e.g. plus 6 hr in the fridge">
              <p class="ff-hint" id="recipeTimeNoteHint">Time that is not cooking, such as chilling or rising.</p>
            </div>

            <!-- 6. Difficulty -->
            <fieldset class="ff-field event-locations">
              <legend class="event-field-label">Difficulty</legend>
              <div class="event-chips">
                <?php foreach ($difficulties as $level): ?>
                <label class="event-chip"><input type="radio" name="difficulty" value="<?= $e($level['slug']) ?>" required data-error-message="Choose how hard it is.">
                  <span><?= $e($level['label']) ?></span></label>
                <?php endforeach; ?>
              </div>
            </fieldset>

            <!-- 7. Serves: the same − / + stepper as the cook-along -->
            <div class="ff-field event-seats-field">
              <label for="recipeServings" class="event-field-label">Serves</label>
              <div class="servings event-stepper" role="group" aria-label="Serves">
                <button type="button" class="icon-btn" data-serves="fewer" aria-label="Fewer servings"><i class="bi bi-dash-lg" aria-hidden="true"></i></button>
                <input id="recipeServings" name="base_servings" type="number" required min="1" max="12" step="1" value="4" inputmode="numeric"
                       aria-describedby="recipeServingsHint"
                       data-error-message="Enter how many people it serves (1 to 12)."
                       data-range-message="Serves must be a whole number from 1 to 12.">
                <button type="button" class="icon-btn" data-serves="more" aria-label="More servings"><i class="bi bi-plus-lg" aria-hidden="true"></i></button>
              </div>
              <p class="ff-hint" id="recipeServingsHint">The amounts below are for this many people.</p>
            </div>

            <!-- 8. Dietary preferences: any number of chips -->
            <fieldset class="ff-field event-locations">
              <legend class="event-field-label">Dietary preferences <span class="event-optional">(tick any that apply)</span></legend>
              <div class="event-chips">
                <?php foreach ($diets as $i => $diet): ?>
                <label class="event-chip" title="<?= $e($diet['description']) ?>"><input type="checkbox" name="dietary[]" value="<?= $e($diet['slug']) ?>"<?= $i === 0 ? ' id="recipeDietary"' : '' ?>>
                  <span><i class="bi bi-check2-circle" aria-hidden="true"></i> <?= $e($diet['label']) ?></span></label>
                <?php endforeach; ?>
              </div>
            </fieldset>
          </fieldset>

          <!-- 9. Ingredients: smart lines with a live check -->
          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-basket" aria-hidden="true"></i> Ingredients</legend>
            <div class="ff-field">
              <label for="recipeIngredients">One ingredient per line</label>
              <textarea id="recipeIngredients" name="ingredients" rows="6" required aria-describedby="recipeIngredientsHint"
                        data-error-message="List the ingredients, one per line."
                        placeholder="400 g spaghetti&#10;2 eggs, beaten&#10;1½ cups stock&#10;Salt to taste"></textarea>
              <p class="ff-hint" id="recipeIngredientsHint">Amount, unit, ingredient, then anything after a comma (", beaten"). We read each line as you type and show it below.</p>
            </div>
            <div class="smart-lines" id="smartLines" hidden>
              <div class="smart-lines__bar">
                <p class="smart-lines__title" id="smartLinesTitle">How we read it</p>
                <div class="smart-lines__try" role="group" aria-label="Try it with a number of servings">
                  <span class="smart-lines__try-label">Try it:</span>
                  <button type="button" class="smart-lines__serves" data-try="2" aria-pressed="false">2</button>
                  <button type="button" class="smart-lines__serves" data-try="4" aria-pressed="false">4</button>
                  <button type="button" class="smart-lines__serves" data-try="8" aria-pressed="false">8</button>
                  <span class="smart-lines__try-label">servings</span>
                </div>
              </div>
              <p class="smart-lines__note" id="smartLinesNote" aria-live="polite"></p>
              <ol class="smart-lines__list" id="smartLinesList" aria-labelledby="smartLinesTitle"></ol>
            </div>
          </fieldset>

          <!-- 10. Method -->
          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-list-ol" aria-hidden="true"></i> Method</legend>
            <div class="ff-field">
              <label for="recipeSteps">One step per line</label>
              <textarea id="recipeSteps" name="steps" rows="6" required aria-describedby="recipeStepsHint recipeStepsCount"
                        data-error-message="Write the method, one step per line."
                        placeholder="Boil the pasta in salted water (10 min)&#10;Whisk the eggs with the cheese&#10;Toss everything together off the heat"></textarea>
              <div class="event-group__hints">
                <p class="ff-hint" id="recipeStepsHint">1 to 30 steps. End a step with a time such as "(18 min)" and the cook-along shows it as a suggested time.</p>
                <p class="ff-hint event-count" id="recipeStepsCount" aria-live="polite">0 steps</p>
              </div>
            </div>
          </fieldset>

          <!-- 11. Share -->
          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-people" aria-hidden="true"></i> Community Cookbook</legend>
            <div class="ff-check">
              <input class="form-check-input" type="checkbox" id="recipeShare" name="share" value="1" aria-controls="recipeShareBox">
              <label for="recipeShare">Also share it in the Community Cookbook</label>
            </div>
            <div class="ff-field" id="recipeShareBox" hidden>
              <label for="recipeShareBody">Say something about it <span class="event-optional">(optional)</span></label>
              <textarea id="recipeShareBody" name="share_body" rows="3" maxlength="1500" aria-describedby="recipeShareHint"></textarea>
              <p class="ff-hint" id="recipeShareHint">Shown with your recipe in the feed. If you leave it empty, we use the short description.</p>
            </div>
          </fieldset>
        </div>
      </div>

      <div class="modal-footer event-modal__actions">
        <p class="form-status form-status--box" id="recipeFormStatus" role="status" aria-live="polite"></p>
        <button type="button" class="ff-btn ff-btn--outline" data-bs-dismiss="modal">Cancel</button>
        <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg"><i class="bi bi-journal-plus" aria-hidden="true"></i> Add my recipe</button>
      </div>
    </form>
  </div>
</div>
