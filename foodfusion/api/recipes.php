<?php
/*
 * GET api/recipes.php        the recipe collection (stage 9a)
 * GET api/recipes.php?id=N   one recipe, with its method steps
 * GET api/recipes.php?featured=1  the homepage's "Most shared" three (stage 9d)
 *
 * List answer: { ok, recipes: [ ... ], regions: [ ... ] }
 * One recipe:  { ok, recipe: { ... } }, or 404 when there is no such recipe
 * Featured:    { ok, recipes: [ 3 recipes, in order ] }
 *
 * Each recipe has the same fields assets/js/data.js used before, so the
 * page scripts barely change:
 *   id, title, title_en, region, course, difficulty (slugs), dietary: [slugs],
 *   time_minutes, time_note, base_servings, description, image, cutout_image,
 *   image_alt, featured_order, created_at,
 *   added_by (the member's first name, null for FoodFusion's own recipes),
 *   mine (true when the logged-in member added it),
 *   shared_post_id (the logged-in member's own Community Cookbook post
 *                   sharing it, or null; since 9d anyone can share any recipe),
 *   share_count (how many members have shared it in the Community Cookbook),
 *   ingredients: [ { name, metric: { qty, unit }, us: { qty, unit }, note } ],
 *   steps: [ { text, time_minutes } ]   (only with ?id=N)
 * Amounts are per serving; the servings scaler multiplies them. An
 * ingredient's name is ingredients.name + ", " + its preparation, and a
 * missing unit is "" (see the notes at the top of docs/foodfusion-erd.dbml).
 * Step text keeps its {0}, {1} ... placeholders for recipe.js to fill in.
 *
 * regions (the cuisines) carry featured_recipe_ids: the three dishes on the
 * homepage map, in map_pick_order.
 *
 * A member's recipe added without a photo gets DEFAULT_RECIPE_IMAGE.
 *
 * ?featured=1: the 3 recipes shared most in the Community Cookbook, all
 * time (COUNT of community_posts.recipe_id). A tie goes to more likes on
 * those shares, then to the newest share. If fewer than 3 recipes have
 * been shared, the rest come from recipes.featured_order (FoodFusion's own
 * picks), without repeating one.
 *
 * At most four queries, whatever the number of recipes: the recipes, their
 * dietary preferences, their ingredients and (for one recipe) its steps.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('GET');

$oneId = null;
$featured = ($_GET['featured'] ?? '') === '1';
if (isset($_GET['id'])) {
    $oneId = filter_var($_GET['id'], FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    if ($oneId === false) json_error('There is no recipe with that number.', 404);
}

const DEFAULT_RECIPE_IMAGE = 'assets/img/recipe-default.svg';
$me = current_user()['id'] ?? 0;   // 0 never matches a member

$pdo = db();

// The featured three: the most shared first, then FoodFusion's own picks
$featuredIds = [];
if ($featured) {
    $ranked = $pdo->query('
        SELECT p.recipe_id
        FROM community_posts p
        LEFT JOIN post_likes l ON l.post_id = p.post_id
        WHERE p.recipe_id IS NOT NULL
        GROUP BY p.recipe_id
        ORDER BY COUNT(DISTINCT p.post_id) DESC, COUNT(l.post_id) DESC, MAX(p.created_at) DESC, MAX(p.post_id) DESC
        LIMIT 3');
    $featuredIds = array_map('intval', $ranked->fetchAll(PDO::FETCH_COLUMN));
    $fillers = $pdo->query('SELECT recipe_id FROM recipes ORDER BY featured_order IS NULL, featured_order, recipe_id');
    foreach ($fillers->fetchAll(PDO::FETCH_COLUMN) as $id) {
        if (count($featuredIds) >= 3) break;
        if (!in_array((int) $id, $featuredIds, true)) $featuredIds[] = (int) $id;
    }
}

if ($featured) {
    $where = $featuredIds ? 'WHERE r.recipe_id IN (' . implode(',', $featuredIds) . ')' : 'WHERE FALSE';   // whole numbers from the database
} else {
    $where = $oneId === null ? '' : 'WHERE r.recipe_id = ?';
}
$statement = $pdo->prepare("
    SELECT r.recipe_id, r.title, r.title_en, c.slug AS region, co.slug AS course, d.slug AS difficulty,
           r.time_minutes, r.time_note, r.base_servings, r.description, r.image_path, r.cutout_path,
           r.image_alt, r.featured_order, r.created_at, r.created_by_user_id, u.first_name AS added_by,
           p.post_id AS shared_post_id,
           (SELECT COUNT(*) FROM community_posts s WHERE s.recipe_id = r.recipe_id) AS share_count
    FROM recipes r
    JOIN cuisines c           ON c.cuisine_id = r.cuisine_id
    JOIN courses co           ON co.course_id = r.course_id
    JOIN difficulty_levels d  ON d.difficulty_id = r.difficulty_id
    LEFT JOIN users u         ON u.user_id = r.created_by_user_id
    LEFT JOIN community_posts p ON p.recipe_id = r.recipe_id AND p.user_id = ?
    $where
    ORDER BY r.recipe_id");
$statement->execute($oneId === null ? [$me] : [$me, $oneId]);

$recipes = [];
foreach ($statement as $row) {
    $recipes[(int) $row['recipe_id']] = [
        'id'             => (int) $row['recipe_id'],
        'title'          => $row['title'],
        'title_en'       => $row['title_en'],
        'region'         => $row['region'],
        'course'         => $row['course'],
        'dietary'        => [],
        'difficulty'     => $row['difficulty'],
        'time_minutes'   => (int) $row['time_minutes'],
        'time_note'      => $row['time_note'],
        'base_servings'  => (int) $row['base_servings'],
        'description'    => $row['description'],
        'image'          => $row['image_path'] ?? DEFAULT_RECIPE_IMAGE,
        'cutout_image'   => $row['cutout_path'],
        'image_alt'      => $row['image_alt'],
        'featured_order' => $row['featured_order'] === null ? null : (int) $row['featured_order'],
        'created_at'     => str_replace(' ', 'T', $row['created_at']),
        'added_by'       => $row['added_by'],
        'mine'           => $row['created_by_user_id'] !== null && (int) $row['created_by_user_id'] === $me,
        'shared_post_id' => $row['shared_post_id'] === null ? null : (int) $row['shared_post_id'],
        'share_count'    => (int) $row['share_count'],
        'ingredients'    => [],
    ];
}
if ($oneId !== null && !$recipes) json_error('There is no recipe with that number.', 404);

// For one recipe, the next queries only read its rows; for the list, all rows
$filter = $oneId === null ? '' : 'WHERE x.recipe_id = ?';
$params = $oneId === null ? [] : [$oneId];

$statement = $pdo->prepare("
    SELECT x.recipe_id, dp.slug
    FROM recipe_dietary_preferences x
    JOIN dietary_preferences dp ON dp.dietary_id = x.dietary_id
    $filter
    ORDER BY x.recipe_id, dp.dietary_id");
$statement->execute($params);
foreach ($statement as $row) {
    if (isset($recipes[(int) $row['recipe_id']])) $recipes[(int) $row['recipe_id']]['dietary'][] = $row['slug'];
}

// DECIMAL comes back as text ("75.00"); the scaler wants a number, or null for "to taste"
$amount = fn(?string $qty) => $qty === null ? null : (float) $qty;

$statement = $pdo->prepare("
    SELECT x.recipe_id, i.name, x.preparation, x.metric_qty, mu.code AS metric_unit,
           x.us_qty, uu.code AS us_unit, x.note
    FROM recipe_ingredients x
    JOIN ingredients i  ON i.ingredient_id = x.ingredient_id
    LEFT JOIN units mu  ON mu.unit_id = x.metric_unit_id
    LEFT JOIN units uu  ON uu.unit_id = x.us_unit_id
    $filter
    ORDER BY x.recipe_id, x.sort_order");
$statement->execute($params);
foreach ($statement as $row) {
    if (!isset($recipes[(int) $row['recipe_id']])) continue;
    $recipes[(int) $row['recipe_id']]['ingredients'][] = [
        'name'   => $row['preparation'] === null ? $row['name'] : $row['name'] . ', ' . $row['preparation'],
        'metric' => ['qty' => $amount($row['metric_qty']), 'unit' => $row['metric_unit'] ?? ''],
        'us'     => ['qty' => $amount($row['us_qty']), 'unit' => $row['us_unit'] ?? ''],
        'note'   => $row['note'],
    ];
}

if ($featured) {
    $ordered = array_values(array_filter(array_map(fn($id) => $recipes[$id] ?? null, $featuredIds)));
    json_out(['ok' => true, 'recipes' => $ordered]);
}

if ($oneId !== null) {
    $recipe = $recipes[$oneId];
    $statement = $pdo->prepare('SELECT instruction, time_minutes FROM recipe_steps WHERE recipe_id = ? ORDER BY step_number');
    $statement->execute([$oneId]);
    $recipe['steps'] = array_map(fn($row) => [
        'text'         => $row['instruction'],
        'time_minutes' => $row['time_minutes'] === null ? null : (int) $row['time_minutes'],
    ], $statement->fetchAll());
    json_out(['ok' => true, 'recipe' => $recipe]);
}

// The regions, each with the three dishes shown for it on the homepage map
$regions = [];
foreach ($pdo->query('SELECT cuisine_id, slug, name, name_it, description FROM cuisines ORDER BY cuisine_id') as $row) {
    $regions[(int) $row['cuisine_id']] = [
        'slug' => $row['slug'], 'name' => $row['name'], 'name_it' => $row['name_it'],
        'description' => $row['description'], 'featured_recipe_ids' => [],
    ];
}
foreach ($pdo->query('SELECT cuisine_id, recipe_id FROM recipes WHERE map_pick_order IS NOT NULL ORDER BY cuisine_id, map_pick_order') as $row) {
    $regions[(int) $row['cuisine_id']]['featured_recipe_ids'][] = (int) $row['recipe_id'];
}

json_out(['ok' => true, 'recipes' => array_values($recipes), 'regions' => array_values($regions)]);
