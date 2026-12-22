/* =====================================================================
   data.js: where every page gets its data.

   The rest of the site NEVER reads data directly. It calls the get...()
   and write functions in this file, which are all `async`.

   From the database, through the web service (the PHP files in api/):
     recipes and regions                   api/recipes.php
     members' own recipes                  api/recipe_create.php, api/recipe_share.php,
                                           api/recipe_delete.php
     community posts, comments and likes   api/posts.php, api/like.php,
                                           api/comment.php, api/submit_recipe.php
     homepage "Most shared" and trends     api/recipes.php?featured=1, api/posts.php?top=3
     upcoming events and seat bookings     api/events.php, api/event_booking.php,
                                           api/event_create.php

   Still written here in JavaScript: team and resources. Their
   field names are snake_case already, to match the MySQL columns.
   ===================================================================== */

/* ---------- The team (About us) ---------------------------------------
   These people are FICTIONAL, written for this student project.
---------------------------------------------------------------------- */
const team = [
  { id: 1, name: 'Sofia Moretti',  role: 'Founder and head cook',        role_it: 'Fondatrice e capocuoca',     from: 'Bologna',  favourite_recipe_id: 10,
    bio: 'Grew up rolling pasta in her grandmother’s kitchen and started FoodFusion so those recipes would not be lost.' },
  { id: 2, name: 'Luca Bianchi',   role: 'Community manager',            role_it: 'Responsabile della comunità', from: 'Rome',     favourite_recipe_id: 6,
    bio: 'Reads every story you send, picks the featured posts and answers your messages.' },
  { id: 3, name: 'Amara Okafor',   role: 'Nutritionist',                 role_it: 'Nutrizionista',              from: 'Leeds',    favourite_recipe_id: 11,
    bio: 'Checks the vegetarian, vegan and gluten-free labels and adapts classics for every diet.' },
  { id: 4, name: 'Gio Russo',      role: 'Food photographer',            role_it: 'Fotografo',                  from: 'Naples',   favourite_recipe_id: 12,
    bio: 'Shoots every recipe in natural light, on the same old marble table.' },
  { id: 5, name: 'Mei Tan',        role: 'Recipe tester',                role_it: 'Tester delle ricette',       from: 'Singapore', favourite_recipe_id: 17,
    bio: 'Cooks every recipe in a small home kitchen before we publish it, so you know it works.' }
];

/* ---------- Downloadable and video resources ---------------------------
   category:  culinary | educational
   kind:      recipe_card | guide | infographic | video
   Videos have no file yet (file_path: null); they are added later.
---------------------------------------------------------------------- */
const resources = [
  { id: 1,  category: 'culinary', kind: 'recipe_card', title: 'Cacio e pepe',            description: 'Printable A5 recipe card with ingredients, method and the creamy-sauce trick.', recipe_id: 6,  file_path: 'downloads/recipe-card-cacio-e-pepe.pdf',         file_type: 'PDF', file_size_kb: 4 },
  { id: 2,  category: 'culinary', kind: 'recipe_card', title: 'Risotto alla Milanese',   description: 'Printable A5 recipe card for golden saffron risotto.',                          recipe_id: 7,  file_path: 'downloads/recipe-card-risotto-alla-milanese.pdf', file_type: 'PDF', file_size_kb: 4 },
  { id: 3,  category: 'culinary', kind: 'recipe_card', title: 'Pizza Margherita',        description: 'Printable A5 recipe card with the 24-hour dough schedule.',                     recipe_id: 12, file_path: 'downloads/recipe-card-pizza-margherita.pdf',      file_type: 'PDF', file_size_kb: 4 },
  { id: 4,  category: 'culinary', kind: 'recipe_card', title: 'Ribollita',               description: 'Printable A5 recipe card for the Tuscan bread and bean soup.',                  recipe_id: 11, file_path: 'downloads/recipe-card-ribollita.pdf',             file_type: 'PDF', file_size_kb: 4 },
  { id: 5,  category: 'culinary', kind: 'recipe_card', title: 'Caponata',                description: 'Printable A5 recipe card for Sicilian sweet and sour aubergine.',               recipe_id: 16, file_path: 'downloads/recipe-card-caponata.pdf',              file_type: 'PDF', file_size_kb: 4 },
  { id: 6,  category: 'culinary', kind: 'recipe_card', title: 'Tiramisù',                description: 'Printable A5 recipe card for the classic coffee and mascarpone dessert.',       recipe_id: 17, file_path: 'downloads/recipe-card-tiramisu.pdf',              file_type: 'PDF', file_size_kb: 4 },
  { id: 7,  category: 'culinary', kind: 'guide',       title: 'Fresh pasta by hand',     description: 'Step-by-step tutorial: the flour well, kneading, rolling and cutting tagliatelle.', file_path: 'downloads/tutorial-fresh-pasta-by-hand.pdf',   file_type: 'PDF', file_size_kb: 5 },
  { id: 8,  category: 'culinary', kind: 'guide',       title: '20 Italian kitchen hacks', description: 'Small habits from nonna’s kitchen that save time, money and flavour.',       file_path: 'downloads/guide-italian-kitchen-hacks.pdf',      file_type: 'PDF', file_size_kb: 5 },
  { id: 9,  category: 'culinary', kind: 'video', title: 'A creamy sauce from pasta water',  title_it: 'Cacio e pepe',  description: 'A Roman chef shows how starchy pasta water and Pecorino turn into a smooth sauce, with no cream.', recipe_id: 6,  file_path: null, video_url: 'https://www.youtube.com/watch?v=mlh8pAMQsOA', video_channel: 'Aden Films',        duration: '14:11', thumbnail_path: 'assets/img/videos/video-pasta-water.webp', skill: 'Emulsion' },
  { id: 10, category: 'culinary', kind: 'video', title: 'Rolling sfoglia with a rolling pin', title_it: 'La sfoglia',   description: 'Italian grandmothers roll egg pasta thin with a long mattarello: stretch, turn and wrap.',          recipe_id: 10, file_path: null, video_url: 'https://www.youtube.com/watch?v=DMa02mpVchk', video_channel: 'Pasta Grannies',    duration: '4:24',  thumbnail_path: 'assets/img/videos/video-sfoglia.webp',     skill: 'Rolling' },
  { id: 11, category: 'culinary', kind: 'video', title: 'Knife skills: the soffritto dice',   title_it: 'Il soffritto', description: 'Chop celery and carrot into tiny, even dice so they soften together: the base of ragù and soup.',  recipe_id: 11, file_path: null, video_url: 'https://www.youtube.com/watch?v=JGG9QLWBDmE', video_channel: 'La Cucina Caldesi', duration: '3:44',  thumbnail_path: 'assets/img/videos/video-soffritto.webp',   skill: 'Knife work' },
  { id: 12, category: 'educational', kind: 'infographic', title: 'Which hob uses the least energy?', description: 'Induction, electric, gas and solar cooking compared: efficiency, cost and carbon.', file_path: 'downloads/infographic-hob-energy-compared.pdf',  file_type: 'PDF', file_size_kb: 5 },
  { id: 13, category: 'educational', kind: 'infographic', title: '10 energy-saving cooking habits',  description: 'Lids, batch cooking, leftover heat and more, explained on one page for the fridge door.',        file_path: 'downloads/infographic-energy-saving-habits.pdf', file_type: 'PDF', file_size_kb: 6 },
  { id: 14, category: 'educational', kind: 'infographic', title: 'Cucina povera: zero-waste kitchen', description: 'How Italian home cooks turn leftovers into meals, and why it saves energy too.',     file_path: 'downloads/infographic-cucina-povera-zero-waste.pdf', file_type: 'PDF', file_size_kb: 6 },
  { id: 15, category: 'educational', kind: 'guide',       title: 'Cooking with renewable energy',    description: 'A home guide to solar cookers, green electricity tariffs, biogas and heat retention cooking.', file_path: 'downloads/guide-cooking-with-renewable-energy.pdf', file_type: 'PDF', file_size_kb: 6 },
  { id: 16, category: 'educational', kind: 'video', title: 'How a solar cooker works',              title_it: 'Il forno solare',     description: 'Shiny reflectors bounce sunlight into a closed box, and the trapped heat cooks a meal with no fuel at all.', recipe_id: 16, file_path: null, video_url: 'https://www.youtube.com/watch?v=Ofn7jqPDTeY', video_channel: 'National Geographic', duration: '3:11', thumbnail_path: 'assets/img/videos/video-solar-cooker.webp',  skill: 'Solar energy' },
  { id: 17, category: 'educational', kind: 'video', title: 'Induction vs gas: what really happens', title_it: 'Induzione o gas?',    description: 'How each hob turns energy into heat in the pan, and why induction wastes far less of it.',               recipe_id: 7,  file_path: null, video_url: 'https://www.youtube.com/watch?v=JyTvHQnHq14', video_channel: 'PBS Food',            duration: '6:55', thumbnail_path: 'assets/img/videos/video-induction-gas.webp', skill: 'Efficient hobs' },
  { id: 18, category: 'educational', kind: 'video', title: 'Hay-box cooking: finish dishes with no fuel', title_it: 'La cassetta di fieno', description: 'Bring a pot to the boil, then tuck it into an insulated box: the stored heat finishes beans and grains.',  recipe_id: 11, file_path: null, video_url: 'https://www.youtube.com/watch?v=FGLFeYNr2w0', video_channel: 'gaetanproductions',   duration: '4:54', thumbnail_path: 'assets/img/videos/video-hay-box.webp',        skill: 'Retained heat' }
];


/* =====================================================================
   Data that is still in this file: team and resources
   ===================================================================== */
async function getTeam()      { return team; }
async function getResources(category) {
  return resources.filter(r => r.category === category);
}


/* =====================================================================
   The web service (api/): user interactions and recipe submissions.
   Every answer is JSON: { ok: true, ... } or { ok: false, error: "..." }.
   ===================================================================== */

/* A failed request. message is ready to show to the visitor;
   status is the HTTP code (401 = log in first); data is the full answer. */
class ApiError extends Error {
  constructor(message, status, data) {
    super(message);
    this.status = status;
    this.data = data;
  }
}

/* The CSRF token PHP prints in <meta name="csrf-token"> (includes/header.php) */
function csrfToken() {
  const meta = document.querySelector('meta[name="csrf-token"]');
  return meta ? meta.content : '';
}

async function readJson(response) {
  let data = null;
  try { data = await response.json(); } catch (error) { /* not JSON: handled below */ }
  if (!response.ok || !data || !data.ok) {
    throw new ApiError((data && data.error) || 'We could not reach the kitchen. Please try again.', response.status, data || {});
  }
  return data;
}

async function apiGet(path) {
  const response = await fetch(path, { headers: { Accept: 'application/json' }, credentials: 'same-origin' });
  return readJson(response);
}

/* fields: a plain object, or a FormData (needed to upload a photo).
   Sent as a normal form, so PHP reads it from $_POST and $_FILES. */
async function apiPost(path, fields) {
  const body = fields instanceof FormData ? fields : new FormData();
  if (!(fields instanceof FormData)) {
    Object.entries(fields).forEach(([name, value]) => body.append(name, value));
  }
  body.set('csrf_token', csrfToken());
  const response = await fetch(path, {
    method: 'POST', body, credentials: 'same-origin', headers: { Accept: 'application/json' }
  });
  return readJson(response);
}


/* ---------- Recipe collection (stage 9a) ------------------------------
   api/recipes.php returns every recipe with its ingredients (no steps)
   and the regions, in one request kept for the whole page.
   api/recipes.php?id=N returns one recipe with its method steps; an
   unknown id gives null, and recipe.php shows "recipe not found".
   Amounts are per serving and step text keeps its {0}, {1} ... for the
   servings scaler in recipe.js.
---------------------------------------------------------------------- */
let recipeListRequest = null;

function recipeList() {
  if (!recipeListRequest) {
    recipeListRequest = apiGet('api/recipes.php');
    recipeListRequest.catch(() => { recipeListRequest = null; });   // try again next time
  }
  return recipeListRequest;
}

async function getRecipes() { return (await recipeList()).recipes; }
async function getRegions() { return (await recipeList()).regions; }

/* Homepage "Most shared" (stage 9d): the 3 recipes shared most in the
   Community Cookbook, topped up with FoodFusion's own picks
   (featured_order) when fewer than 3 have been shared. Each has share_count. */
async function getFeaturedRecipes() {
  return (await apiGet('api/recipes.php?featured=1')).recipes;
}

const recipeRequests = new Map();

async function getRecipe(id) {
  if (!Number.isInteger(id) || id < 1) return null;
  if (!recipeRequests.has(id)) {
    const request = apiGet(`api/recipes.php?id=${id}`)
      .then(data => data.recipe)
      .catch(error => {
        recipeRequests.delete(id);
        if (error.status === 404) return null;   // no such recipe
        throw error;
      });
    recipeRequests.set(id, request);
  }
  return recipeRequests.get(id);
}

/* A member adds a recipe (formData from the "Add your recipe" pop-up, with
   the photo if one was chosen). Returns { recipe_id, url, post_id, message };
   a 422 error has data.errors, one message per wrong field. */
async function createRecipe(formData) {
  const data = await apiPost('api/recipe_create.php', formData);
  recipeListRequest = null;   // the collection has changed
  return data;
}

/* Share any recipe in the Community Cookbook (stage 9d: not only my own),
   with an optional note and an optional photo of my cook (a File).
   Returns { post_id, message }. A second share of the same recipe is a
   409 error with data.post_id; a 422 error has data.errors (body, photo). */
async function shareRecipe(recipeId, body = '', photo = null) {
  const fields = new FormData();
  fields.append('recipe_id', recipeId);
  fields.append('body', body);
  if (photo) fields.append('photo', photo);
  const data = await apiPost('api/recipe_share.php', fields);
  refreshPosts();
  recipeListRequest = null;     // share counts have changed
  recipeRequests.delete(Number(recipeId));
  return data;
}

/* Delete one of my recipes (and its Community post). Returns { url, message }. */
async function deleteRecipe(recipeId) {
  const data = await apiPost('api/recipe_delete.php', { recipe_id: recipeId });
  recipeListRequest = null;
  recipeRequests.delete(recipeId);
  refreshPosts();
  return data;
}


/* ---------- Community Cookbook ---------------------------------------
   api/posts.php returns every post with its comments, likes and the
   extra fields of its type (recipe: servings, time_minutes, ingredients,
   steps; tip: topic; story: place). It is fetched once per page and kept,
   and the write functions below keep that copy up to date.
---------------------------------------------------------------------- */
let postsRequest = null;

async function getPosts(type) {
  if (!postsRequest) {
    postsRequest = apiGet('api/posts.php').then(data => data.posts);
    postsRequest.catch(() => { postsRequest = null; });   // try again next time
  }
  const posts = await postsRequest;
  return type ? posts.filter(post => post.type === type) : posts;
}

async function getComments(postId) {
  const post = (await getPosts()).find(p => p.id === postId);
  return post ? post.comments : [];
}

/* Forget the saved copy, so the next getPosts() asks the server again */
function refreshPosts() { postsRequest = null; }

/* Homepage "Culinary trends" (stage 9d): the posts with the most likes +
   comments, all time; a tie goes to the newest, and the newest posts fill
   the list when fewer have any. Asked fresh each time, so a new like or
   comment shows on the next visit. */
async function getTopPosts(count = 3) {
  return (await apiGet(`api/posts.php?top=${count}`)).posts;
}

/* Like (liked = true) or unlike a post. Returns { post_id, liked, likes }. */
async function likePost(postId, liked) {
  const data = await apiPost('api/like.php', { post_id: postId, liked: liked ? 1 : 0 });
  const post = (await getPosts()).find(p => p.id === postId);
  if (post) { post.likes = data.likes; post.liked_by_me = data.liked; }
  return data;
}

/* Add a comment as the logged-in member. Returns the saved comment. */
async function addComment(postId, body) {
  const data = await apiPost('api/comment.php', { post_id: postId, body });
  const post = (await getPosts()).find(p => p.id === postId);
  if (post) post.comments.push(data.comment);
  return data.comment;
}

/* Share a recipe, tip or story. formData comes straight from the form
   (with the photo, if one was chosen). Returns { post_id, message }. */
async function submitPost(formData) {
  const data = await apiPost('api/submit_recipe.php', formData);
  refreshPosts();
  return data;
}


/* ---------- Events ----------------------------------------------------
   api/events.php returns only events that have not started yet, each
   with seats_left (null = no limit) and booked_by_me.
---------------------------------------------------------------------- */
async function getEvents() {
  return (await apiGet('api/events.php')).events;
}

/* action: 'book' or 'cancel'. Returns { booked, seats_left, message }. */
async function bookEvent(eventId, action) {
  return apiPost('api/event_booking.php', { event_id: eventId, action });
}

/* A member adds an event (formData from the pop-up, with the photo if one
   was chosen). Returns { event, message }; a 422 error has data.errors,
   one message per wrong field. */
async function createEvent(formData) {
  return apiPost('api/event_create.php', formData);
}
