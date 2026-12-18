<?php
$pageTitle   = 'Community cookbook';
$currentPage = 'community';
$pageScripts = ['assets/js/community.js'];
include 'includes/header.php';

// A member's "Where you cook" is filled in from their profile
$member = current_user();
$memberLocation = '';
if ($member) {
    $find = db()->prepare('SELECT location FROM users WHERE user_id = ?');
    $find->execute([$member['id']]);
    $memberLocation = (string) $find->fetchColumn();
}
?>

<main id="main">
  <?php
  $heroTitle   = 'Community cookbook';
  $heroItalian = 'Il ricettario della comunità';
  $heroLead    = 'Family recipes, kitchen tips and the stories behind them, shared by home cooks like you. Like, comment and add your own.';
  $heroTheme   = 'piscine';
  $heroArt     = 'community';
  $heroCrumbs  = ['Home' => 'index.php', 'Community cookbook' => null];
  $heroActions = '<a class="ff-btn ff-btn--primary ff-btn--lg" href="#share"><i class="bi bi-pencil-square" aria-hidden="true"></i> Share your recipe</a>';
  if (!current_user()) {   // members already have an account
      $heroActions .= '<button class="ff-btn ff-btn--outline ff-btn--lg" type="button" data-bs-toggle="modal" data-bs-target="#joinModal">Sign up now</button>';
  }
  include 'includes/page-hero.php';
  ?>

  <!-- 1. FEATURED: Bootstrap carousel ====================================== -->
  <section class="ff-section ff-section--sable" aria-labelledby="featuredTitle">
    <div class="container-xl">
      <div class="section-head section-head--split">
        <div>
          <h2 class="ff-heading" id="featuredTitle">Featured this month</h2>
          <p class="ff-italian ff-italian--lg">In evidenza</p>
        </div>
        <div class="carousel-nav">
          <p class="carousel-nav__status" id="featuredStatus" aria-live="polite"></p>
          <button type="button" class="icon-btn icon-btn--lg" data-bs-target="#featuredCarousel" data-bs-slide="prev" aria-label="Previous featured posts"><i class="bi bi-chevron-left" aria-hidden="true"></i></button>
          <button type="button" class="icon-btn icon-btn--lg" data-bs-target="#featuredCarousel" data-bs-slide="next" aria-label="Next featured posts"><i class="bi bi-chevron-right" aria-hidden="true"></i></button>
        </div>
      </div>
      <div id="featuredCarousel" class="carousel slide ff-carousel mt-4" aria-roledescription="carousel" aria-labelledby="featuredTitle">
        <div class="carousel-inner"><p class="loading-note">Loading&hellip;</p></div>
        <div class="carousel-indicators ff-carousel__dots"></div>
      </div>
    </div>
  </section>


  <div class="tile-band" aria-hidden="true"></div>


  <!-- 2. FEED ================================================================ -->
  <section class="ff-section ff-section--cream" aria-labelledby="feedTitle">
    <div class="container-xl">
      <div class="row justify-content-center">
        <div class="col-lg-10 col-xl-9">
          <h2 class="ff-heading" id="feedTitle">From our kitchens</h2>
          <p class="ff-italian ff-italian--lg">Dalle nostre cucine</p>

          <div class="feed-toolbar">
            <div class="feed-toolbar__chips" role="group" aria-label="Show">
              <button type="button" class="chip" data-feed-type="all" aria-pressed="true">All</button>
              <button type="button" class="chip" data-feed-type="recipe" aria-pressed="false"><i class="bi bi-journal-text" aria-hidden="true"></i> Recipes</button>
              <button type="button" class="chip" data-feed-type="tip" aria-pressed="false"><i class="bi bi-lightbulb" aria-hidden="true"></i> Tips</button>
              <button type="button" class="chip" data-feed-type="story" aria-pressed="false"><i class="bi bi-envelope-heart" aria-hidden="true"></i> Stories</button>
            </div>
            <div class="ff-field flex-row align-items-center gap-2">
              <label for="feedSort">Sort by</label>
              <select id="feedSort">
                <button><selectedcontent></selectedcontent></button>
                <option value="newest">Newest <span class="opt-note">(novità)</span></option>
                <option value="popular">Most liked <span class="opt-note">(i preferiti)</span></option>
              </select>
            </div>
          </div>
          <p class="visually-hidden" id="feedStatus" aria-live="polite"></p>
          <!-- Messages from likes and comments, e.g. "Log in to like posts" (community.js) -->
          <p class="form-status form-status--box" id="feedMessage" role="status" aria-live="polite"></p>

          <div class="feed" id="postFeed"><p class="loading-note">Loading posts&hellip;</p></div>
        </div>
      </div>
    </div>
  </section>


  <!-- 3. SHARE FORM (recipe submission) ===================================== -->
  <section class="ff-section ff-section--piscine" aria-labelledby="shareTitle" id="share">
    <div class="container-xl">
      <div class="row g-4 g-lg-5">
        <div class="col-lg-4">
          <h2 class="ff-heading" id="shareTitle">Share with the community</h2>
          <p class="ff-italian ff-italian--lg ff-italian--navy">Condividi</p>
          <p class="mt-3">Post a family recipe, a tip that saves you time, or the story behind a dish. Sharing, liking and commenting are for members, so every post has a real cook behind it.</p>
          <h3 class="h5 fw-bold mt-4">Community guidelines</h3>
          <ul>
            <li>Share your own recipes and photos, or say where they came from.</li>
            <li>Be kind in comments. Everyone cooks differently.</li>
            <li>Mark allergens such as nuts, gluten and dairy.</li>
            <li>No adverts or links to sell things.</li>
          </ul>
        </div>

        <div class="col-lg-8">
          <?php if (!$member): ?>
            <!-- Guests read the feed; sharing needs an account (every post belongs to a member) -->
            <div class="form-card share-login">
              <p class="share-login__it" lang="it">Prima, entra in cucina</p>
              <h3 class="h4 fw-bold">Log in to share your recipe</h3>
              <p>Members can post recipes, tips and stories, like posts and join the conversation in the comments.</p>
              <div class="d-flex flex-wrap gap-2 mt-3">
                <a class="ff-btn ff-btn--primary" href="login.php"><i class="bi bi-box-arrow-in-right" aria-hidden="true"></i> Log in</a>
                <a class="ff-btn ff-btn--outline" href="register.php">Create an account</a>
              </div>
            </div>
          <?php else: ?>
          <!--
            The web service: this form is sent by community.js (fetch) to
            api/submit_recipe.php, which checks it again and saves it to
            community_posts plus community_recipes / cooking_tips / culinary_stories.
            enctype="multipart/form-data" is needed to upload the photo.
          -->
          <form class="form-card" id="postForm" action="api/submit_recipe.php" method="post" enctype="multipart/form-data" novalidate>
            <fieldset>
              <legend>What are you sharing?</legend>
              <div class="choice-cards">
                <label class="choice-card"><input type="radio" name="type" value="recipe" required checked>
                  <span><strong><i class="bi bi-journal-text" aria-hidden="true"></i> A recipe</strong><small>Ingredients and method</small></span></label>
                <label class="choice-card"><input type="radio" name="type" value="tip">
                  <span><strong><i class="bi bi-lightbulb" aria-hidden="true"></i> A tip</strong><small>A trick that works</small></span></label>
                <label class="choice-card"><input type="radio" name="type" value="story">
                  <span><strong><i class="bi bi-envelope-heart" aria-hidden="true"></i> A story</strong><small>The memory behind a dish</small></span></label>
              </div>
            </fieldset>

            <div class="row g-3 mt-2">
              <div class="col-12">
                <p class="share-as m-0">Posting as <strong><?= htmlspecialchars($member['first_name']) ?></strong></p>
              </div>
              <div class="col-md-6 ff-field">
                <label for="postLocation">Where you cook (optional)</label>
                <input id="postLocation" name="user_location" type="text" maxlength="60" placeholder="e.g. Leeds" value="<?= htmlspecialchars($memberLocation) ?>" aria-describedby="postLocationHint">
                <p class="ff-hint" id="postLocationHint">Shown next to your name on all your posts.</p>
              </div>
              <div class="col-md-8 ff-field">
                <label for="postTitle">Title</label>
                <input id="postTitle" name="title" type="text" required minlength="4" maxlength="100" data-error-message="Give your post a title.">
              </div>
              <div class="col-md-4 ff-field">
                <label for="postRegion">Region</label>
                <select id="postRegion" name="region" required>
                  <button><selectedcontent></selectedcontent></button>
                  <option value="">Choose a region</option>
                  <option value="north">The North <span class="opt-note">(Il Nord)</span></option>
                  <option value="centre">The Centre <span class="opt-note">(Il Centro)</span></option>
                  <option value="south">The South <span class="opt-note">(Il Sud)</span></option>
                  <option value="islands">The Islands <span class="opt-note">(Le Isole)</span></option>
                </select>
              </div>
              <div class="col-12 ff-field">
                <label for="postBody">Tell us about it</label>
                <textarea id="postBody" name="body" rows="4" required minlength="20" maxlength="1500" aria-describedby="postBodyHint" data-error-message="Write a few sentences about your post."></textarea>
                <p class="ff-hint" id="postBodyHint">At least 20 characters.</p>
              </div>
            </div>

            <!-- Only for recipes -->
            <div class="row g-3 mt-1" id="recipeFields">
              <div class="col-sm-6 col-md-4 ff-field">
                <label for="postServings">Serves</label>
                <input id="postServings" name="servings" type="number" required min="1" max="20" value="4" inputmode="numeric" data-error-message="Enter how many people it serves (1 to 20).">
              </div>
              <div class="col-sm-6 col-md-4 ff-field">
                <label for="postTime">Time in minutes (optional)</label>
                <input id="postTime" name="time_minutes" type="number" min="1" max="1440" inputmode="numeric" placeholder="e.g. 40">
              </div>
              <div class="w-100" aria-hidden="true"></div>
              <div class="col-md-5 ff-field">
                <label for="postIngredients">Ingredients</label>
                <textarea id="postIngredients" name="ingredients" rows="6" required aria-describedby="postIngredientsHint" data-error-message="List the ingredients, one per line."></textarea>
                <p class="ff-hint" id="postIngredientsHint">One per line, e.g. "200 g spaghetti".</p>
              </div>
              <div class="col-md-7 ff-field">
                <label for="postSteps">Method</label>
                <textarea id="postSteps" name="steps" rows="6" required aria-describedby="postStepsHint" data-error-message="Write the method, one step per line."></textarea>
                <p class="ff-hint" id="postStepsHint">One step per line.</p>
              </div>
            </div>

            <!-- Only for tips -->
            <div class="row g-3 mt-1" id="tipFields" hidden>
              <div class="col-md-6 ff-field">
                <label for="postTopic">What is the tip about?</label>
                <select id="postTopic" name="topic" required data-error-message="Choose what the tip is about.">
                  <button><selectedcontent></selectedcontent></button>
                  <option value="">Choose a topic</option>
                  <option value="technique">Technique <span class="opt-note">(tecnica)</span></option>
                  <option value="ingredients">Ingredients <span class="opt-note">(ingredienti)</span></option>
                  <option value="storage">Storage <span class="opt-note">(conservazione)</span></option>
                  <option value="zero_waste">Zero waste <span class="opt-note">(niente sprechi)</span></option>
                  <option value="equipment">Equipment <span class="opt-note">(attrezzi)</span></option>
                </select>
              </div>
            </div>

            <!-- Only for stories -->
            <div class="row g-3 mt-1" id="storyFields" hidden>
              <div class="col-md-6 ff-field">
                <label for="postPlace">Town or city the story comes from</label>
                <input id="postPlace" name="place" type="text" required maxlength="60" placeholder="e.g. Bari" data-error-message="Tell us where the story comes from.">
              </div>
            </div>

            <div class="row g-3 mt-1">
              <div class="col-md-8 ff-field">
                <label for="postPhoto">Photo (optional)</label>
                <input id="postPhoto" name="photo" type="file" accept="image/jpeg,image/png,image/webp" aria-describedby="postPhotoHint">
                <p class="ff-hint" id="postPhotoHint">JPG, PNG or WebP, up to 2 MB.</p>
                <!-- Preview of the chosen photo (community.js) -->
                <figure class="photo-preview" id="postPhotoPreview" hidden>
                  <img id="postPhotoPreviewImg" alt="Preview of the photo you chose">
                  <figcaption>
                    <span>This photo will appear on your post.</span>
                    <button type="button" class="link-button" id="postPhotoRemove">Remove photo</button>
                  </figcaption>
                </figure>
              </div>
              <div class="col-12 ff-check">
                <input id="postAgree" name="agree" type="checkbox" required>
                <label for="postAgree">This is my own recipe, tip or story, and I agree to the community guidelines.</label>
              </div>
            </div>

            <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg mt-4"><i class="bi bi-send" aria-hidden="true"></i> Share with the community</button>
            <p class="form-status form-status--box" id="postStatus" role="status" aria-live="polite"></p>
          </form>
          <?php endif; ?>
        </div>
      </div>
    </div>
  </section>
</main>

<?php include 'includes/footer.php'; ?>
