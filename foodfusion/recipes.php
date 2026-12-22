<?php
$pageTitle   = 'Recipe collection';
$currentPage = 'recipes';
// recipe.js formats amounts for the live ingredient check in the "Add your recipe" pop-up
$pageScripts = ['assets/js/recipe-share.js', 'assets/js/recipes.js', 'assets/js/recipe.js', 'assets/js/recipe-form.js'];
include 'includes/header.php';
?>

<main id="main">
  <?php
  $heroTitle   = 'Recipe collection';
  $heroItalian = 'Il ricettario';
  $heroLead    = 'Tested recipes from every corner of Italy, and our members\' own. Filter by region, course, diet and difficulty to find tonight\'s dinner.';
  $heroTheme   = 'sable';
  $heroArt     = 'recipes';
  $heroCrumbs  = ['Home' => 'index.php', 'Recipes' => null];
  include 'includes/page-hero.php';
  ?>

  <section class="ff-section ff-section--cream ricettario" aria-labelledby="resultsTitle">
    <div class="container-xl">

      <!-- Trattoria menu board: one tab per course. Each tab sets the Course
           filter below, so the two always agree. Filled by recipes.js. -->
      <nav class="course-menu" aria-label="Browse by course">
        <p class="course-menu__label"><span>Il menù</span> Browse by course</p>
        <ul class="course-menu__list" id="courseMenu"></ul>
      </nav>

      <div class="row g-4 g-lg-5">

        <!-- Filters. A real <form>, so it still works as a GET form without JavaScript. -->
        <div class="col-lg-4 col-xl-3">
          <form class="filters" id="recipeFilters" action="recipes.php" method="get" role="search" aria-label="Filter recipes">
            <h2 class="filters__title"><i class="bi bi-sliders" aria-hidden="true"></i> Find a recipe</h2>
            <p class="filters__it">Cerca nel ricettario</p>

            <div class="ff-field">
              <label for="filterSearch">Search</label>
              <input id="filterSearch" name="q" type="search" placeholder="e.g. risotto, aubergine" autocomplete="off">
            </div>

            <div class="ff-field">
              <label for="filterRegion">Cuisine (region)</label>
              <select id="filterRegion" name="region">
                <button><selectedcontent></selectedcontent></button>
                <option value="">All regions</option>
                <option value="north">The North <span class="opt-note">(Il Nord)</span></option>
                <option value="centre">The Centre <span class="opt-note">(Il Centro)</span></option>
                <option value="south">The South <span class="opt-note">(Il Sud)</span></option>
                <option value="islands">The Islands <span class="opt-note">(Le Isole)</span></option>
              </select>
            </div>

            <div class="ff-field">
              <label for="filterCourse">Course</label>
              <select id="filterCourse" name="course">
                <button><selectedcontent></selectedcontent></button>
                <option value="">All courses</option>
                <option value="antipasto">Antipasto <span class="opt-note">(starter)</span></option>
                <option value="primo">Primo <span class="opt-note">(first course)</span></option>
                <option value="secondo">Secondo <span class="opt-note">(main course)</span></option>
                <option value="contorno">Contorno <span class="opt-note">(side dish)</span></option>
                <option value="dolce">Dolce <span class="opt-note">(dessert)</span></option>
              </select>
            </div>

            <fieldset>
              <legend>Dietary preference</legend>
              <div class="check-pills">
                <label class="check-pill"><input type="checkbox" name="diet" value="vegetarian"><span>Vegetarian</span></label>
                <label class="check-pill"><input type="checkbox" name="diet" value="vegan"><span>Vegan</span></label>
                <label class="check-pill"><input type="checkbox" name="diet" value="gluten_free"><span>Gluten-free</span></label>
              </div>
            </fieldset>

            <fieldset>
              <legend>Cooking difficulty</legend>
              <div class="check-pills">
                <label class="check-pill"><input type="checkbox" name="difficulty" value="easy"><span>Easy</span></label>
                <label class="check-pill"><input type="checkbox" name="difficulty" value="medium"><span>Medium</span></label>
                <label class="check-pill"><input type="checkbox" name="difficulty" value="hard"><span>Hard</span></label>
              </div>
            </fieldset>

            <div class="ff-field mt-3">
              <label for="filterTime">Ready in</label>
              <select id="filterTime" name="time">
                <button><selectedcontent></selectedcontent></button>
                <option value="">Any time</option>
                <option value="30">30 minutes or less <span class="opt-note">(in mezz’ora)</span></option>
                <option value="60">1 hour or less <span class="opt-note">(in un’ora)</span></option>
              </select>
            </div>

            <div class="d-flex flex-wrap gap-2 mt-4">
              <!-- Without JavaScript this button submits the form; with it, results update as you choose -->
              <button type="submit" class="ff-btn ff-btn--primary" id="applyFilters">Show recipes</button>
              <button type="reset" class="ff-btn ff-btn--outline" id="clearFilters">Clear filters</button>
            </div>
          </form>
        </div>

        <!-- Results -->
        <div class="col-lg-8 col-xl-9">
          <h2 class="visually-hidden" id="resultsTitle">Recipes</h2>
          <!-- Members add their own recipe (includes/recipe-modal.php, api/recipe_create.php);
               guests are asked to join first -->
          <div class="add-recipe">
            <p class="add-recipe__text"><span class="add-recipe__it" lang="it">La tua ricetta?</span> Cook a dish we haven't got? Add it to the collection.</p>
            <button type="button" class="ff-btn ff-btn--primary" id="addRecipeButton" data-bs-toggle="modal" data-bs-target="<?= current_user() ? '#recipeModal' : '#joinModal' ?>">
              <i class="bi bi-journal-plus" aria-hidden="true"></i> Add your recipe
            </button>
          </div>
          <div class="results-bar">
            <p class="results-bar__count" id="resultCount" aria-live="polite">Loading recipes&hellip;</p>
            <div class="ff-field">
              <label for="sortRecipes">Sort by</label>
              <select id="sortRecipes" name="sort" form="recipeFilters">
                <button><selectedcontent></selectedcontent></button>
                <option value="az">Name, A to Z <span class="opt-note">(dalla A alla Z)</span></option>
                <option value="quick">Quickest first <span class="opt-note">(i più veloci)</span></option>
                <option value="easy">Easiest first <span class="opt-note">(i più facili)</span></option>
              </select>
            </div>
          </div>

          <!-- Each chosen filter as a chip; pressing one removes that filter -->
          <ul class="active-filters" id="activeFilters" aria-label="Active filters" hidden></ul>

          <ul class="recipe-grid recipe-grid--menu" id="recipeGrid"></ul>

          <div class="empty-plate" id="noResults" hidden>
            <svg class="empty-plate__art" viewBox="0 0 200 120" aria-hidden="true" focusable="false">
              <ellipse cx="100" cy="106" rx="70" ry="8" fill="#1F3546" opacity=".12"/>
              <ellipse cx="100" cy="62" rx="62" ry="40" fill="#FFFFFF" stroke="#1F3546" stroke-width="3"/>
              <ellipse cx="100" cy="62" rx="42" ry="26" fill="none" stroke="#F0D08C" stroke-width="4"/>
              <path d="M22 18 V100 M15 18 V40 Q15 50 22 52 Q29 50 29 40 V18" fill="none" stroke="#1F3546" stroke-width="3" stroke-linecap="round"/>
              <path d="M178 18 Q192 36 184 54 L179 56 V100" fill="none" stroke="#1F3546" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
            </svg>
            <p class="empty-plate__it">Il piatto è vuoto</p>
            <p class="empty-plate__text">No recipes match all of these filters. Remove one of them, or start again.</p>
            <button type="button" class="ff-btn ff-btn--primary" id="emptyClear">Clear filters</button>
          </div>
        </div>

      </div>
    </div>
  </section>

  <div class="tile-band" aria-hidden="true"></div>

  <section class="ff-section ff-section--piscine family-cta" aria-labelledby="shareCta">
    <div class="container-xl">
      <div class="row g-4 g-md-5 align-items-center">   <!-- g-5 is wider than the page padding on 320px phones -->
        <!-- A blank card from nonna's recipe box, waiting to be filled in -->
        <div class="col-md-6 col-lg-5">
          <div class="family-card" aria-hidden="true">
            <p class="family-card__head">Ricetta di famiglia <span>N° 20</span></p>
            <p class="family-card__line"><span>Piatto</span> your family's dish&hellip;</p>
            <p class="family-card__line"><span>Da</span> nonna, zio, mamma&hellip;</p>
            <p class="family-card__line"><span>Ingredienti</span></p>
            <p class="family-card__line"></p>
            <p class="family-card__line"></p>
            <span class="family-card__stamp">Da condividere</span>
          </div>
        </div>
        <div class="col-md-6 col-lg-7">
          <h2 class="ff-subheading" id="shareCta">Missing your family's recipe?</h2>
          <p class="ff-italian ff-italian--lg ff-italian--navy">Condividi la tua ricetta</p>
          <p class="family-cta__text">Every recipe here started in someone's kitchen. Add yours to the Community Cookbook so it isn't lost, or ask us to test a dish you've been missing.</p>
          <div class="d-flex flex-wrap gap-3 mt-4">
            <a class="ff-btn ff-btn--primary ff-btn--lg" href="community.php#share">Share it in the Community Cookbook</a>
            <a class="ff-btn ff-btn--outline ff-btn--lg" href="contact.php?reason=recipe_request">Request a recipe</a>
          </div>
        </div>
      </div>
    </div>
  </section>
</main>

<?php if (current_user()) { include 'includes/recipe-modal.php'; include 'includes/share-modal.php'; } ?>

<?php include 'includes/footer.php'; ?>
