<?php
/*
 * POST api/recipe_share.php: share a recipe from the collection in the
 * Community Cookbook. Since stage 9d any member can share ANY recipe
 * (not only one they added), once each: UNIQUE (user_id, recipe_id).
 * The "Share to Community Cookbook" pop-up on the recipe page and on
 * every card in recipes.php sends it (assets/js/recipe-share.js).
 *
 * Fields (multipart/form-data or urlencoded):
 *   csrf_token, recipe_id,
 *   body  (optional, up to 1,500 characters: what the member says about it;
 *          the recipe's description if empty),
 *   photo (optional file: a photo of the member's own cook; JPG, PNG or
 *          WebP up to 2 MB, the same checks as every other photo).
 *          Without one, the post shows the recipe's own photo.
 *
 * Answer: 201 { ok, post_id, message }
 *         404 no such recipe, 409 already shared (with post_id),
 *         401 not logged in, 403 bad CSRF token,
 *         422 { errors: { body | photo: message } }
 * Deleting a recipe stays owner-only (api/recipe_delete.php).
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');
refuse_oversized_request();

$user = require_member_with_csrf();
$recipeId = post_int('recipe_id');
$body = str_replace("\r\n", "\n", post_text('body'));   // a line break counts as one character

$find = db()->prepare('SELECT recipe_id, cuisine_id, title, description FROM recipes WHERE recipe_id = ?');
$find->execute([$recipeId ?? 0]);
$recipe = $find->fetch();
if (!$recipe) {
    json_error('There is no recipe with that number.', 404);
}

// Already shared: say so before any photo is saved
$mine = db()->prepare('SELECT post_id FROM community_posts WHERE user_id = ? AND recipe_id = ?');
$mine->execute([$user['id'], $recipe['recipe_id']]);
$existing = $mine->fetchColumn();
if ($existing !== false) {
    json_error('You have already shared this recipe.', 409, ['post_id' => (int) $existing]);
}

if (text_length($body) > 1500) {
    json_error('What you say about it can be up to 1,500 characters.', 422,
        ['field' => 'body', 'errors' => ['body' => 'What you say about it can be up to 1,500 characters.']]);
}

// The photo is saved last, after every other check has passed
$upload = save_uploaded_photo('photo', 'community');
if (isset($upload['error'])) {
    json_error($upload['error'], 422, ['field' => 'photo', 'errors' => ['photo' => $upload['error']]]);
}
$photoPath = $upload['path'];

try {
    db()->prepare('INSERT INTO community_posts (user_id, cuisine_id, type, title, body, image_path, image_alt, recipe_id)
                   VALUES (?, ?, \'recipe\', ?, ?, ?, ?, ?)')
        ->execute([$user['id'], $recipe['cuisine_id'], mb_substr($recipe['title'], 0, 100),
                   $body === '' ? ($recipe['description'] ?? $recipe['title']) : $body,
                   $photoPath, $photoPath ? mb_substr("{$recipe['title']}, cooked by {$user['first_name']}", 0, 255) : null,
                   $recipe['recipe_id']]);
} catch (PDOException $error) {
    delete_uploaded_photo($photoPath);   // no post, so no orphan photo either
    // UNIQUE (user_id, recipe_id): a second request that arrived at the same moment
    if ($error->errorInfo[1] === 1062) {
        json_error('You have already shared this recipe.', 409);
    }
    throw $error;
}

json_out(['ok' => true, 'post_id' => (int) db()->lastInsertId(), 'message' => 'Shared in the Community Cookbook.'], 201);
