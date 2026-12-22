<?php
/*
 * POST api/recipe_create.php: a member adds a recipe to the collection (stage 9b).
 * The "Add your recipe" pop-up on recipes.php sends it as multipart/form-data
 * (includes/recipe-modal.php, assets/js/recipe-form.js).
 *
 * Fields, in the order of the recipe page:
 *   photo (optional file), image_alt (optional), title, title_en, region, course,
 *   description, time_hours, time_mins, time_note (optional), difficulty,
 *   base_servings, dietary[] (optional), ingredients (one per line),
 *   steps (one per line), share (optional "1"), share_body (optional), csrf_token
 *
 * Answer: 201 { ok, recipe_id, url, post_id (or null), message }
 *         422 { ok: false, error, errors: { field: message, ... }, field }
 *         401 not logged in, 403 bad CSRF token
 *
 * The pop-up checks the same rules first, but every rule is checked again
 * here. Ingredient lines are read by includes/recipe-lines.php; the Metric
 * and US amounts are worked out here and saved PER SERVING, like the
 * collection's own recipes. Everything is saved in ONE transaction: the
 * recipe, its ingredients, steps, dietary preferences and, if ticked, the
 * Community Cookbook post. If anything fails, nothing is kept, not even the photo.
 */
require_once __DIR__ . '/../includes/api.php';
require_once __DIR__ . '/../includes/recipe-lines.php';
require_method('POST');

refuse_oversized_request();
$user = require_member_with_csrf();
$pdo = db();

$errors = [];

// Text that is not valid UTF-8 (only a hand-made request can send it) would
// break the line splitting below; this message wins over the field's own
$unreadable = [];
foreach ($_POST as $name => $value) {
    if (is_string($value) && !mb_check_encoding($value, 'UTF-8')) {
        $unreadable[$name] = 'This field has characters we cannot read. Please type it again.';
    }
}

/* ---------- 1. Check the fields, top to bottom ---------- */
$imageAlt = post_text('image_alt');
if (text_length($imageAlt) > 150) $errors['image_alt'] = 'Describe the photo in up to 150 characters.';

$title   = post_text('title');
$titleEn = post_text('title_en');
if (text_length($title) < 3 || text_length($title) > 120)     $errors['title'] = 'Give the Italian name, 3 to 120 characters.';
if (text_length($titleEn) < 3 || text_length($titleEn) > 120) $errors['title_en'] = 'Give the English name, 3 to 120 characters.';

// Region, course and difficulty: a slug that must exist in its lookup table
function lookup_id(string $table, string $idColumn, string $slug): ?int
{
    $find = db()->prepare("SELECT $idColumn FROM $table WHERE slug = ?");
    $find->execute([$slug]);
    $id = $find->fetchColumn();
    return $id === false ? null : (int) $id;
}
$cuisineId    = lookup_id('cuisines', 'cuisine_id', post_text('region'));
$courseId     = lookup_id('courses', 'course_id', post_text('course'));
$difficultyId = lookup_id('difficulty_levels', 'difficulty_id', post_text('difficulty'));
if ($cuisineId === null) $errors['region'] = 'Choose the region.';
if ($courseId === null)  $errors['course'] = 'Choose the course.';

// Browsers send a line break as two characters (CR LF) but count it as one
$description = str_replace("\r\n", "\n", post_text('description'));
if (text_length($description) < 20 || text_length($description) > 300) {
    $errors['description'] = 'Write a short description, 20 to 300 characters.';
}

$whole = fn(string $name, int $max) => filter_var(post_text($name) === '' ? '0' : post_text($name), FILTER_VALIDATE_INT, ['options' => ['min_range' => 0, 'max_range' => $max]]);
$hours = $whole('time_hours', 48);
$mins  = $whole('time_mins', 59);
$timeMinutes = ($hours === false || $mins === false) ? 0 : $hours * 60 + $mins;
if ($hours === false || $mins === false || $timeMinutes < 1) {
    $errors['time_mins'] = 'Enter the total time: 0 to 48 hours and 0 to 59 minutes, at least 1 minute in all.';
}
$timeNote = post_text('time_note');
if (text_length($timeNote) > 60) $errors['time_note'] = 'The time note can be up to 60 characters.';

if ($difficultyId === null) $errors['difficulty'] = 'Choose how hard it is.';

$servings = filter_var(post_text('base_servings'), FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 12]]);
if ($servings === false) $errors['base_servings'] = 'Serves must be a whole number from 1 to 12.';

// Dietary preferences: any of the slugs in dietary_preferences, or none
$dietIds = [];
$chosenDiets = $_POST['dietary'] ?? [];
if (!is_array($chosenDiets)) $chosenDiets = [];
$known = $pdo->query('SELECT slug, dietary_id FROM dietary_preferences')->fetchAll(PDO::FETCH_KEY_PAIR);
foreach (array_unique($chosenDiets) as $slug) {
    if (!is_string($slug) || !isset($known[$slug])) { $errors['dietary'] = 'Choose dietary preferences from the list.'; break; }
    $dietIds[] = (int) $known[$slug];
}

// Ingredients: smart lines (includes/recipe-lines.php)
$ingredients = [];
$lines = text_lines(post_text('ingredients'));
if (!$lines || count($lines) > RECIPE_MAX_INGREDIENTS) {
    $errors['ingredients'] = 'List the ingredients, one per line (1 to ' . RECIPE_MAX_INGREDIENTS . ').';
} else {
    $seen = [];
    foreach ($lines as $i => $line) {
        $item = parse_ingredient_line($line);
        $key = mb_strtolower($item['name']);
        if ($item['error']) {
            $errors['ingredients'] = 'Line ' . ($i + 1) . ' ' . $item['error'] . '.';
            break;
        }
        if (isset($seen[$key])) {
            $errors['ingredients'] = "Line " . ($i + 1) . ": {$item['name']} is already on line {$seen[$key]}. Put it on one line, e.g. \"4 tbsp {$key}, divided\".";
            break;
        }
        $seen[$key] = $i + 1;
        $ingredients[] = $item;
    }
}

// Method: one step per line, with an optional "(18 min)" at the end
$steps = [];
$lines = text_lines(post_text('steps'));
if (!$lines || count($lines) > RECIPE_MAX_STEPS) {
    $errors['steps'] = 'Write the method, one step per line (1 to ' . RECIPE_MAX_STEPS . ' steps).';
} else {
    foreach ($lines as $i => $line) {
        $step = parse_step_line($line);
        if ($step['error']) { $errors['steps'] = 'Step ' . ($i + 1) . ' ' . $step['error'] . '.'; break; }
        $steps[] = $step;
    }
}

$share = post_text('share') === '1';
$shareBody = str_replace("\r\n", "\n", post_text('share_body'));
if ($share && text_length($shareBody) > 1500) $errors['share_body'] = 'What you say about it can be up to 1,500 characters.';

$errors = $unreadable + $errors;

// The photo is only saved once every other field is right, so a refused
// form never leaves a file behind.
$photoPath = null;
if (!$errors) {
    $upload = save_uploaded_photo('photo', 'recipes');
    if (isset($upload['error'])) {
        $errors['photo'] = $upload['error'];
    } else {
        $photoPath = $upload['path'];
    }
}

if ($errors) {
    json_error('Please check the highlighted fields.', 422, ['errors' => $errors, 'field' => array_key_first($errors)]);
}

/* ---------- 2. Save everything in one transaction ---------- */
$unitIds = $pdo->query('SELECT code, unit_id FROM units')->fetchAll(PDO::FETCH_KEY_PAIR);
$perServing = function (?float $qty) use ($servings): ?float {
    if ($qty === null) return null;
    return max(0.01, round($qty / $servings, 2));   // DECIMAL(8,2); never 0 for a real amount
};

try {
    $pdo->beginTransaction();

    $pdo->prepare('
        INSERT INTO recipes (cuisine_id, course_id, difficulty_id, title, title_en, description, time_minutes,
                             time_note, base_servings, image_path, image_alt, created_by_user_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
        ->execute([$cuisineId, $courseId, $difficultyId, $title, $titleEn, $description, $timeMinutes,
                   $timeNote === '' ? null : $timeNote, $servings, $photoPath,
                   $imageAlt === '' ? "Photo of $title" : $imageAlt, $user['id']]);
    $recipeId = (int) $pdo->lastInsertId();

    // An ingredient is looked up by name, or added once. LAST_INSERT_ID(id) makes
    // lastInsertId() return the id of the row that was already there.
    $findOrAdd = $pdo->prepare('INSERT INTO ingredients (name) VALUES (?) ON DUPLICATE KEY UPDATE ingredient_id = LAST_INSERT_ID(ingredient_id)');
    $addIngredient = $pdo->prepare('
        INSERT INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)');
    $usedIds = [];
    foreach ($ingredients as $i => $item) {
        $findOrAdd->execute([$item['name']]);
        $ingredientId = (int) $pdo->lastInsertId();
        if (isset($usedIds[$ingredientId])) {
            // e.g. "Ragù" and "Ragu": the database treats them as the same ingredient
            $pdo->rollBack();
            delete_uploaded_photo($photoPath);
            json_error('Please check the highlighted fields.', 422, ['field' => 'ingredients', 'errors' => [
                'ingredients' => 'Line ' . ($i + 1) . ": {$item['name']} is already on line {$usedIds[$ingredientId]}. Put it on one line.",
            ]]);
        }
        $usedIds[$ingredientId] = $i + 1;

        $metric = $us = ['qty' => null, 'unit' => ''];
        if ($item['qty'] !== null) {
            ['metric' => $metric, 'us' => $us] = convert_units($item['qty'], $item['unit']);
        }
        $addIngredient->execute([
            $recipeId, $ingredientId, $i + 1, $item['preparation'],
            $perServing($metric['qty']), $unitIds[$metric['unit']] ?? null,
            $perServing($us['qty']), $unitIds[$us['unit']] ?? null,
            $item['note'],
        ]);
    }

    $addStep = $pdo->prepare('INSERT INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES (?, ?, ?, ?)');
    foreach ($steps as $i => $step) {
        $addStep->execute([$recipeId, $i + 1, $step['text'], $step['minutes']]);
    }

    $addDiet = $pdo->prepare('INSERT INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES (?, ?)');
    foreach ($dietIds as $dietId) {
        $addDiet->execute([$recipeId, $dietId]);
    }

    // "Also share it in the Community Cookbook": a post that points at the recipe
    $postId = null;
    if ($share) {
        $pdo->prepare('INSERT INTO community_posts (user_id, cuisine_id, type, title, body, recipe_id) VALUES (?, ?, \'recipe\', ?, ?, ?)')
            ->execute([$user['id'], $cuisineId, mb_substr($title, 0, 100), $shareBody === '' ? $description : $shareBody, $recipeId]);
        $postId = (int) $pdo->lastInsertId();
    }

    $pdo->commit();
} catch (Throwable $error) {
    if ($pdo->inTransaction()) $pdo->rollBack();
    delete_uploaded_photo($photoPath);   // no recipe, so no orphan photo either
    throw $error;                        // the handler in includes/api.php answers 500
}

// Shown at the top of the recipe page the member lands on (includes/header.php)
flash($share ? 'Your recipe is in the collection, and shared in the Community Cookbook.' : 'Your recipe is in the collection.');

json_out([
    'ok'        => true,
    'recipe_id' => $recipeId,
    'url'       => "recipe.php?id=$recipeId",
    'post_id'   => $postId,
    'message'   => 'Your recipe is in the collection.',
], 201);
