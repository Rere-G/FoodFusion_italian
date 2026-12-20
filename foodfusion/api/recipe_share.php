<?php
/*
 * POST api/recipe_share.php: share one of my recipes in the Community
 * Cookbook later (stage 9b). The "Share to Community Cookbook" button on
 * the member's own recipe page sends it (assets/js/recipe-page.js).
 *
 * Fields: csrf_token, recipe_id, body (optional: what the member says about it;
 *         the recipe's description if empty)
 *
 * Answer: 201 { ok, post_id, message }
 *         404 no such recipe, 403 not my recipe, 409 already shared
 *         401 not logged in, 403 bad CSRF token, 422 body too long
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');

$user = require_member_with_csrf();
$recipeId = post_int('recipe_id');
$body = post_text('body');

$find = db()->prepare('SELECT recipe_id, cuisine_id, title, description, created_by_user_id FROM recipes WHERE recipe_id = ?');
$find->execute([$recipeId ?? 0]);
$recipe = $find->fetch();
if (!$recipe) {
    json_error('There is no recipe with that number.', 404);
}
if ((int) $recipe['created_by_user_id'] !== $user['id']) {
    json_error('You can only share recipes you added yourself.', 403);
}
if (text_length($body) > 1500) {
    json_error('What you say about it can be up to 1,500 characters.', 422, ['field' => 'body']);
}

try {
    db()->prepare('INSERT INTO community_posts (user_id, cuisine_id, type, title, body, recipe_id) VALUES (?, ?, \'recipe\', ?, ?, ?)')
        ->execute([$user['id'], $recipe['cuisine_id'], mb_substr($recipe['title'], 0, 100),
                   $body === '' ? ($recipe['description'] ?? $recipe['title']) : $body, $recipe['recipe_id']]);
} catch (PDOException $error) {
    // UNIQUE (user_id, recipe_id): this member has shared it already
    if ($error->errorInfo[1] === 1062) {
        json_error('You have already shared this recipe.', 409);
    }
    throw $error;
}

json_out(['ok' => true, 'post_id' => (int) db()->lastInsertId(), 'message' => 'Shared in the Community Cookbook.'], 201);
