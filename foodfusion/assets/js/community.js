/* =====================================================================
   community.js: the Community Cookbook page (community.php).
   1. Featured posts carousel (Bootstrap)
   2. Feed: filter by type, sort, like, comment, share
   3. "Share with the community" form (recipe submission)

   Posts come from the database through getPosts() in data.js
   (api/posts.php). Likes, comments and new posts go through likePost(),
   addComment() and submitPost(), which call the web service
   (api/like.php, api/comment.php, api/submit_recipe.php).
   Guests can read everything; liking, commenting and sharing need a
   member account, because every post, comment and like is stored with
   the member's user_id.
   ===================================================================== */

'use strict';


/* ---------- 1. Featured posts carousel ------------------------------- */

function featuredCardHtml(post, index) {
  if (post.type === 'story') {
    return `<li>${postcardHtml(post, index % 2 ? '1deg' : '-1deg')}</li>`;
  }
  return `
    <li>
      <article class="featured-post">
        <p class="type-badge type-badge--${post.type}">${POST_TYPE_LABELS[post.type]}</p>
        <div class="photo-placeholder featured-post__photo">Photo: ${escapeHtml(post.image_alt)}</div>
        <h3 class="featured-post__title">${escapeHtml(post.title)}</h3>
        <p class="featured-post__by">By <strong>${escapeHtml(post.user_name)}</strong>${post.user_location ? `, ${escapeHtml(post.user_location)}` : ''}</p>
        <p>${escapeHtml(post.body)}</p>
        <a class="fw-bold mt-auto" href="#post-${post.id}">Read the full ${POST_TYPE_LABELS[post.type].toLowerCase()}</a>
      </article>
    </li>`;
}

async function setupFeaturedCarousel() {
  const root = document.getElementById('featuredCarousel');
  if (!root) return;
  let featured;
  try {
    featured = (await getPosts()).filter(post => post.featured);
  } catch (error) {
    root.querySelector('.carousel-inner').innerHTML = `<p class="empty-state">${escapeHtml(error.message)}</p>`;
    return;
  }
  setupGroupedCarousel({                                   // from main.js
    root,
    items: featured,
    renderItem: featuredCardHtml,
    itemName: 'featured posts',
    statusEl: document.getElementById('featuredStatus')
  });
}


/* ---------- 2. Feed ---------------------------------------------------- */

const feedState = {
  type: 'all',          // all | recipe | tip | story
  sort: 'newest',       // newest | popular
  openComments: new Set()
};

// <body data-member="Name"> is only there when someone is logged in (includes/header.php)
const isMember = () => 'member' in document.body.dataset;

/* A short message above the feed, e.g. after a like fails */
function showFeedMessage(html) {
  document.getElementById('feedMessage').innerHTML = html;
}

/*
 * Each type of post has its own Italian look (styles: section 19 of style.css):
 *   story  -> a "Saluti da ..." postcard with an airmail border, stamp and postmark
 *   recipe -> a family recipe card with a checked tablecloth edge
 *   tip    -> a lemon note taped to the page
 * A photo, when the post has one, sits beside the text (above it on phones).
 */
const REGION_LABELS_IT = { north: 'Il Nord', centre: 'Il Centro', south: 'Il Sud', islands: 'Le Isole' };
const POST_KIND = {
  recipe: { it: 'Ricetta di famiglia', icon: 'bi-journal-text' },
  tip:    { it: 'Il consiglio',        icon: 'bi-lightbulb' },
  story:  { it: 'Un racconto',         icon: 'bi-envelope-heart' }
};

// "2026-10-28" -> { day: "28", month: "OTT", year: "2026" } for the postmark (Italian month)
function postmark(isoDate) {
  const date = parseDate(isoDate);
  return {
    day: String(date.getDate()).padStart(2, '0'),
    month: date.toLocaleDateString('it-IT', { month: 'short' }).replace('.', '').toUpperCase(),
    year: date.getFullYear()
  };
}

function postPhotoHtml(post) {
  if (!post.image) return '';
  return `
    <figure class="post__photo">
      <img src="${escapeHtml(post.image)}" alt="${escapeHtml(post.image_alt)}" loading="lazy">
    </figure>`;
}

/* A recipe shared from the collection (stage 9b): a small card that links
   to its page, instead of the ingredients and method of a family recipe */
function sharedRecipeHtml(recipe) {
  return `
    <a class="shared-recipe" href="recipe.php?id=${recipe.id}">
      <img class="shared-recipe__photo" src="${escapeHtml(recipe.image)}" alt="${escapeHtml(recipe.image_alt)}" loading="lazy">
      <span class="shared-recipe__body">
        <span class="shared-recipe__label"><i class="bi bi-journal-bookmark" aria-hidden="true"></i> Shared recipe</span>
        <span class="shared-recipe__title">${escapeHtml(recipe.title)}</span>
        <span class="shared-recipe__en">${escapeHtml(recipe.title_en)}</span>
        <span class="shared-recipe__meta">${REGION_LABELS[recipe.region]} &middot; ${DIFFICULTY_LABELS[recipe.difficulty]} &middot; ${escapeHtml(recipeTimeLabel(recipe))}</span>
        <span class="shared-recipe__cta">View recipe <i class="bi bi-arrow-right" aria-hidden="true"></i></span>
      </span>
    </a>`;
}

function recipeDetailsHtml(post) {
  if (post.shared_recipe) return sharedRecipeHtml(post.shared_recipe);
  if (post.type !== 'recipe') return '';
  return `
    ${post.servings ? `
      <ul class="post__facts" aria-label="Recipe facts">
        <li><i class="bi bi-people" aria-hidden="true"></i> Serves ${post.servings}</li>
        ${post.time_minutes ? `<li><i class="bi bi-clock" aria-hidden="true"></i> ${post.time_minutes} min</li>` : ''}
        <li><i class="bi bi-basket" aria-hidden="true"></i> ${post.ingredients.length} ingredients</li>
      </ul>` : ''}
    <details class="post__recipe">
      <summary>Show the recipe <span class="post__recipe-it" lang="it">apri la ricetta</span></summary>
      <div class="row g-4 mt-1">
        <div class="col-md-5">
          <h4 class="post__recipe-heading">Ingredients <span lang="it">Ingredienti</span></h4>
          <ul>${post.ingredients.map(item => `<li>${escapeHtml(item)}</li>`).join('')}</ul>
        </div>
        <div class="col-md-7">
          <h4 class="post__recipe-heading">Method <span lang="it">Procedimento</span></h4>
          <ol>${post.steps.map(item => `<li>${escapeHtml(item)}</li>`).join('')}</ol>
        </div>
      </div>
    </details>`;
}

function postHtml(post, postComments, index) {
  const liked = post.liked_by_me;
  const commentsOpen = feedState.openComments.has(post.id);
  const kind = post.shared_recipe ? { it: 'Dal ricettario', icon: 'bi-journal-bookmark' } : POST_KIND[post.type];
  const mark = postmark(post.created_at);
  const topic = post.type === 'tip' && TIP_TOPIC_LABELS[post.topic] ? ` &middot; ${TIP_TOPIC_LABELS[post.topic]}` : '';
  // Stories and tips sit at a slight, alternating angle, like paper on a table
  const tilt = post.type === 'recipe' ? 0 : (index % 2 ? 0.35 : -0.35);

  return `
    <article class="post post--${post.type}${post.image ? ' post--has-photo' : ''}" id="post-${post.id}"
             aria-labelledby="post-${post.id}-title" style="--tilt: ${tilt}deg">
      <div class="post__paper">
        ${post.type === 'tip' ? `
          <svg class="post__lemon" viewBox="0 0 40 32" aria-hidden="true" focusable="false">
            <path d="M22,7 C26,0 34,0 38,3 C34,9 27,10 22,7 Z" fill="#3F7A3A"/>
            <ellipse cx="18" cy="19" rx="14" ry="10" fill="#F2C84B" transform="rotate(-20 18 19)"/>
            <ellipse cx="5" cy="23" rx="3" ry="2.4" fill="#F2C84B"/>
          </svg>` : ''}

        <div class="post__main">
          ${postPhotoHtml(post)}
          <div class="post__content">
            ${post.type === 'story' ? `
              <div class="post__franking" aria-hidden="true">
                <span class="post-stamp"><span class="post-stamp__inner">${regionIcon(post.region, 26)}<small>${REGION_LABELS_IT[post.region]}</small></span></span>
                <span class="post-postmark"><small>FoodFusion</small><strong>${mark.day} ${mark.month}</strong><small>${mark.year}</small></span>
              </div>` : ''}
            <div class="post__top">
              <p class="post__kind">
                <span class="post__kind-it" lang="it">${post.type === 'tip' ? `Il consiglio di ${escapeHtml(post.user_name)}` : kind.it}</span>
                <span class="post__kind-en"><i class="bi ${kind.icon}" aria-hidden="true"></i> ${POST_TYPE_LABELS[post.type]}${topic}</span>
              </p>
              <p class="post__region">${regionIcon(post.region, 16)} ${REGION_LABELS[post.region]} <span lang="it">&middot; ${REGION_LABELS_IT[post.region]}</span></p>
            </div>
            ${post.type === 'story' ? `<p class="post__greeting" lang="it">Saluti da ${escapeHtml(post.place || post.user_location || REGION_LABELS_IT[post.region])}</p>` : ''}
            <h3 class="post__title" id="post-${post.id}-title">${escapeHtml(post.title)}</h3>
            <p class="post__author">
              <span class="post__avatar post__avatar--${post.region}" aria-hidden="true">${escapeHtml(post.user_name.charAt(0).toUpperCase())}</span>
              <span>By <strong>${escapeHtml(post.user_name)}</strong>${post.user_location ? `, ${escapeHtml(post.user_location)}` : ''}
                <span class="post__date">&middot; <time datetime="${post.created_at}">${formatDate(post.created_at)}</time></span></span>
            </p>
            <p class="post__body">${post.type === 'story' ? `&ldquo;${escapeHtml(post.body)}&rdquo;` : escapeHtml(post.body)}</p>
            ${recipeDetailsHtml(post)}
          </div>
        </div>

      <div class="post__actions">
        ${isMember() ? `
          <button type="button" class="like-btn" data-like-post="${post.id}" aria-pressed="${liked}"
                  aria-label="${liked ? 'Unlike' : 'Like'} ${escapeHtml(post.title)}, ${post.likes} likes">
            <i class="bi ${liked ? 'bi-heart-fill' : 'bi-heart'}" aria-hidden="true"></i> ${post.likes}
          </button>` : `
          <a class="like-btn" href="login.php" aria-label="Log in to like ${escapeHtml(post.title)}, ${post.likes} likes">
            <i class="bi bi-heart" aria-hidden="true"></i> ${post.likes}
          </a>`}
        <button type="button" class="comment-toggle" data-toggle-comments="${post.id}"
                aria-expanded="${commentsOpen}" aria-controls="comments-${post.id}">
          <i class="bi bi-chat" aria-hidden="true"></i> ${postComments.length} ${postComments.length === 1 ? 'comment' : 'comments'}
        </button>
        ${shareMenuHtml({ title: post.title, text: post.body.slice(0, 80), path: `community.php#post-${post.id}` })}
      </div>

      <div class="comments" id="comments-${post.id}" ${commentsOpen ? '' : 'hidden'}>
        <ul class="comments__list">
          ${postComments.length ? postComments.map(c => `
            <li>
              <p class="comments__by"><strong>${escapeHtml(c.user_name)}</strong> &middot; <time datetime="${c.created_at}">${formatDate(c.created_at)}</time></p>
              <p class="m-0">${escapeHtml(c.body)}</p>
            </li>`).join('') : '<li class="comments__empty">No comments yet. Be the first.</li>'}
        </ul>
        ${isMember() ? `
          <form class="comment-form" data-comment-form="${post.id}" action="api/comment.php" method="post" novalidate>
            <input type="hidden" name="post_id" value="${post.id}">
            <div class="ff-field">
              <label for="commentBody-${post.id}">Your comment, ${escapeHtml(document.body.dataset.member)}</label>
              <textarea id="commentBody-${post.id}" name="body" rows="2" required minlength="3" maxlength="500" data-error-message="Write a comment of at least 3 characters."></textarea>
            </div>
            <button type="submit" class="ff-btn ff-btn--navy mt-2">Post comment</button>
          </form>` : `
          <p class="comments__login m-0"><a class="fw-bold" href="login.php">Log in</a> or <a class="fw-bold" href="register.php">create an account</a> to join the conversation.</p>`}
      </div>
      </div>
    </article>`;
}

async function renderFeed(focusSelector) {
  const feed = document.getElementById('postFeed');
  let allPosts;
  try {
    allPosts = await getPosts();
  } catch (error) {
    feed.innerHTML = `<p class="empty-state">${escapeHtml(error.message)}</p>`;
    return;
  }

  let shown = feedState.type === 'all' ? allPosts : allPosts.filter(post => post.type === feedState.type);
  shown = [...shown].sort((a, b) => feedState.sort === 'popular'
    ? b.likes - a.likes
    : b.created_at.localeCompare(a.created_at));

  // api/posts.php already sent each post's comments with it
  feed.innerHTML = shown.length
    ? shown.map((post, i) => postHtml(post, post.comments, i)).join('')
    : '<p class="empty-state">No posts of this type yet.</p>';

  const typeName = feedState.type === 'all' ? 'posts' : `${POST_TYPE_LABELS[feedState.type].toLowerCase()} posts`;
  document.getElementById('feedStatus').textContent = `Showing ${shown.length} ${typeName}`;

  // Every comment form needs validation (forms.js)
  feed.querySelectorAll('[data-comment-form]').forEach(form => setupValidatedForm(form, onCommentSubmit));

  if (focusSelector) {
    const target = feed.querySelector(focusSelector);
    if (target) target.focus();
  }
}

/* Sent with fetch (no page reload) to api/comment.php */
async function onCommentSubmit(form, event) {
  event.preventDefault();
  const postId = Number(form.dataset.commentForm);
  const button = form.querySelector('[type="submit"]');
  button.disabled = true;
  try {
    await addComment(postId, form.elements.body.value.trim());
  } catch (error) {
    button.disabled = false;
    showFieldError(form.elements.body, error.message);   // forms.js
    form.elements.body.focus();
    return;
  }
  feedState.openComments.add(postId);
  await renderFeed(`[data-toggle-comments="${postId}"]`);
}

function setupFeed() {
  const feed = document.getElementById('postFeed');
  if (!feed) return;

  // Filter buttons: All / Recipes / Tips / Stories
  document.querySelectorAll('[data-feed-type]').forEach(button => {
    button.addEventListener('click', () => {
      feedState.type = button.dataset.feedType;
      document.querySelectorAll('[data-feed-type]').forEach(b => b.setAttribute('aria-pressed', String(b === button)));
      renderFeed();
    });
  });

  document.getElementById('feedSort').addEventListener('change', event => {
    feedState.sort = event.target.value;
    renderFeed();
  });

  // Likes and comment toggles (event delegation: one listener for the whole feed)
  feed.addEventListener('click', async event => {
    const likeButton = event.target.closest('[data-like-post]');
    if (likeButton) {
      const id = Number(likeButton.dataset.likePost);
      const nowLiked = likeButton.getAttribute('aria-pressed') !== 'true';
      likeButton.disabled = true;
      try {
        await likePost(id, nowLiked);            // data.js -> api/like.php
        showFeedMessage('');
      } catch (error) {
        showFeedMessage(error.status === 401
          ? 'Your session has ended. <a href="login.php">Log in again</a> to like posts.'
          : escapeHtml(error.message));
      }
      await renderFeed(`[data-like-post="${id}"]`);
      return;
    }

    const toggle = event.target.closest('[data-toggle-comments]');
    if (toggle) {
      const id = Number(toggle.dataset.toggleComments);
      const panel = document.getElementById(`comments-${id}`);
      const open = panel.hidden;
      panel.hidden = !open;
      toggle.setAttribute('aria-expanded', String(open));
      open ? feedState.openComments.add(id) : feedState.openComments.delete(id);
      // Focus the first empty box (a member's name is already filled in)
      if (open) [...panel.querySelectorAll('input:not([type="hidden"]), textarea')].find(field => !field.value)?.focus();
    }
  });

  renderFeed().then(() => {
    // Arriving from a link like community.php#post-4: scroll to that post
    if (window.location.hash.startsWith('#post-')) {
      const target = document.querySelector(window.location.hash);
      if (target) target.scrollIntoView();
    }
  });
}


/* ---------- 3. Share with the community form ------------------------- */

function setupPostForm() {
  const form = document.getElementById('postForm');
  if (!form) return;

  const recipeFields = document.getElementById('recipeFields');
  const tipFields = document.getElementById('tipFields');
  const storyFields = document.getElementById('storyFields');
  const status = document.getElementById('postStatus');

  // Show the extra fields that match the chosen type
  // (each set is saved in its own table: community_recipes, cooking_tips, culinary_stories)
  function showFieldsForType() {
    const type = form.elements.type.value;
    recipeFields.hidden = type !== 'recipe';
    tipFields.hidden = type !== 'tip';
    storyFields.hidden = type !== 'story';
  }
  form.querySelectorAll('input[name="type"]').forEach(radio => radio.addEventListener('change', showFieldsForType));
  showFieldsForType();

  // One item per line -> an array, ignoring empty lines
  const lines = text => text.split('\n').map(line => line.trim()).filter(Boolean);

  /* Photo preview under the field before it is sent (forms.js) */
  const photo = setupPhotoPreview({
    input: document.getElementById('postPhoto'),
    preview: document.getElementById('postPhotoPreview'),
    image: document.getElementById('postPhotoPreviewImg'),
    removeButton: document.getElementById('postPhotoRemove')
  });

  setupValidatedForm(form, async (validForm, event) => {
    // Send with fetch instead of leaving the page. FormData(form) holds
    // every field and the photo; data.js adds the CSRF token.
    event.preventDefault();
    const type = validForm.elements.type.value;
    const button = validForm.querySelector('[type="submit"]');
    button.disabled = true;
    status.textContent = 'Sending…';

    let result;
    try {
      result = await submitPost(new FormData(validForm));   // data.js -> api/submit_recipe.php
    } catch (error) {
      button.disabled = false;
      const field = error.data && error.data.field ? validForm.elements[error.data.field] : null;
      if (field && field.nodeType) {                         // a field the server refused
        status.textContent = '';
        showFieldError(field, error.message);
        field.focus();
      } else {
        status.innerHTML = error.status === 401
          ? 'Your session has ended. <a href="login.php">Log in again</a> to share your post.'
          : escapeHtml(error.message);
      }
      return;
    }

    button.disabled = false;
    const location = validForm.elements.user_location.value;   // saved to the profile, so keep it
    validForm.reset();
    validForm.elements.user_location.value = location;
    photo.clear();
    clearFormErrors(validForm);
    showFieldsForType();
    status.innerHTML = `${escapeHtml(result.message)} <a href="#post-${result.post_id}">See your ${POST_TYPE_LABELS[type].toLowerCase()}</a>.`;

    // Show it: switch the feed to "All", newest first
    feedState.type = 'all';
    feedState.sort = 'newest';
    document.getElementById('feedSort').value = 'newest';
    document.querySelectorAll('[data-feed-type]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.feedType === 'all')));
    await renderFeed();
  });
}


/* ---------- Start ----------------------------------------------------- */
document.addEventListener('DOMContentLoaded', () => {
  setupFeaturedCarousel();
  setupFeed();
  setupPostForm();
});
