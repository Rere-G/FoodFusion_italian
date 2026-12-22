<?php
/*
 * POST api/recipe_delete.php: delete one of my recipes (stage 9b).
 * The "Delete recipe" confirm panel on the member's own recipe page sends it
 * (assets/js/recipe-page.js).
 *
 * Fields: csrf_token, recipe_id
 *
 * Answer: 200 { ok, url, message }   url: where to go next (the collection)
 *         404 no such recipe, 403 not my recipe
 *         401 not logged in, 403 bad CSRF token
 *
 * ON DELETE CASCADE removes the recipe's ingredients, steps, dietary
 * preferences, saves and its Community Cookbook post (with that post's
 * likes and comments). The photo file is deleted after the row is gone.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');

$user = require_member_with_csrf();
$recipeId = post_int('recipe_id');

$find = db()->prepare('SELECT recipe_id, title, image_path, created_by_user_id FROM recipes WHERE recipe_id = ?');
$find->execute([$recipeId ?? 0]);
$recipe = $find->fetch();
if (!$recipe) {
    json_error('There is no recipe with that number.', 404);
}
if ((int) $recipe['created_by_user_id'] !== $user['id']) {
    json_error('You can only delete recipes you added yourself.', 403);
}

// created_by_user_id in the WHERE as well, so only the owner's row can go
db()->prepare('DELETE FROM recipes WHERE recipe_id = ? AND created_by_user_id = ?')->execute([$recipe['recipe_id'], $user['id']]);
delete_uploaded_photo($recipe['image_path']);   // only ever removes files under uploads/

flash("“{$recipe['title']}” was deleted.");
json_out(['ok' => true, 'url' => 'recipes.php', 'message' => 'Your recipe was deleted.']);
