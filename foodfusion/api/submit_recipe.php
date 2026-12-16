<?php
/*
 * POST api/submit_recipe.php: a member shares a recipe, tip or story.
 * The "Share with the community" form on community.php sends it.
 *
 * Fields: csrf_token, type (recipe|tip|story), title, region, body, agree,
 *   recipe: servings, time_minutes (optional), ingredients, steps (one per line)
 *   tip:    topic
 *   story:  place
 *   any:    user_location (optional, saved to the member's profile), photo (optional file)
 *
 * Answer: 201 { ok, post_id, message }
 *         422 { ok: false, error, field } when a field is wrong
 *
 * The browser checks the same rules first (forms.js), but anyone can send
 * a request without our page, so every rule is checked again here.
 * The post and its extra rows are saved in ONE transaction: either all of
 * them are saved or none is.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');

const PHOTO_MAX_BYTES = 2 * 1024 * 1024;   // 2 MB, as the form says
const PHOTO_TYPES = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
const PHOTO_DIR = __DIR__ . '/../uploads/community/';

// A request bigger than PHP's post_max_size arrives with an empty $_POST,
// which would look like a missing CSRF token. Say what really happened.
if (empty($_POST) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
    json_error('The photo is too big. Choose one up to 2 MB.', 413, ['field' => 'photo']);
}

$user = require_member_with_csrf();

function invalid(string $field, string $message): never
{
    json_error($message, 422, ['field' => $field]);
}

/* ---------- 1. Check the fields ---------- */
$type     = post_text('type');
$title    = post_text('title');
$region   = post_text('region');
$body     = post_text('body');
$location = post_text('user_location');

if (!in_array($type, ['recipe', 'tip', 'story'], true))   invalid('type', 'Choose what you are sharing.');
if (text_length($title) < 4 || text_length($title) > 100)  invalid('title', 'Give your post a title (4 to 100 characters).');
if (text_length($body) < 20 || text_length($body) > 1500)  invalid('body', 'Write a few sentences about your post (20 to 1,500 characters).');
if (text_length($location) > 60)                           invalid('user_location', 'Where you cook can be up to 60 characters.');
if (empty($_POST['agree']))                                invalid('agree', 'Please agree to the community guidelines.');

$find = db()->prepare('SELECT cuisine_id FROM cuisines WHERE slug = ?');
$find->execute([$region]);
$cuisineId = $find->fetchColumn();
if ($cuisineId === false) invalid('region', 'Choose a region.');

// One item per line, empty lines ignored
$lines = fn(string $text) => array_values(array_filter(array_map('trim', preg_split('/\R/u', $text)), 'strlen'));

if ($type === 'recipe') {
    $servings    = filter_var($_POST['servings'] ?? '', FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 20]]);
    $minutesText = post_text('time_minutes');
    $minutes     = $minutesText === '' ? null
                 : filter_var($minutesText, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 1440]]);
    $ingredients = $lines(post_text('ingredients'));
    $steps       = $lines(post_text('steps'));

    if ($servings === false)                       invalid('servings', 'Enter how many people it serves (1 to 20).');
    if ($minutes === false)                        invalid('time_minutes', 'Time must be 1 to 1,440 minutes.');
    if (!$ingredients || count($ingredients) > 40) invalid('ingredients', 'List the ingredients, one per line (up to 40).');
    if (!$steps || count($steps) > 40)             invalid('steps', 'Write the method, one step per line (up to 40).');
    foreach ($ingredients as $item) {
        if (text_length($item) > 150) invalid('ingredients', 'Each ingredient line can be up to 150 characters.');
    }
    foreach ($steps as $item) {
        if (text_length($item) > 1000) invalid('steps', 'Each step can be up to 1,000 characters.');
    }
} elseif ($type === 'tip') {
    $topic = post_text('topic');
    if (!in_array($topic, ['technique', 'ingredients', 'storage', 'zero_waste', 'equipment'], true)) {
        invalid('topic', 'Choose what the tip is about.');
    }
} else {
    $place = post_text('place');
    if ($place === '' || text_length($place) > 60) invalid('place', 'Tell us where the story comes from (up to 60 characters).');
}

/* ---------- 2. The photo (optional) ----------
 * Never trust the file name or the type the browser sends: read the
 * file's real type from its bytes (finfo) and check it opens as an image.
 * It is saved under a new random name, so a visitor cannot choose the
 * name or overwrite another file.
 */
$photo = $_FILES['photo'] ?? null;
$photoPath = null;
if ($photo && $photo['error'] !== UPLOAD_ERR_NO_FILE) {
    if ($photo['error'] === UPLOAD_ERR_INI_SIZE || $photo['error'] === UPLOAD_ERR_FORM_SIZE || $photo['size'] > PHOTO_MAX_BYTES) {
        invalid('photo', 'The photo is too big. Choose one up to 2 MB.');
    }
    if ($photo['error'] !== UPLOAD_ERR_OK || !is_uploaded_file($photo['tmp_name'])) {
        invalid('photo', 'The photo did not upload. Please try again.');
    }
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($photo['tmp_name']);
    if (!isset(PHOTO_TYPES[$mime]) || @getimagesize($photo['tmp_name']) === false) {
        invalid('photo', 'Choose a JPG, PNG or WebP photo.');
    }
    if (!is_dir(PHOTO_DIR)) {
        mkdir(PHOTO_DIR, 0755, true);
    }
    $fileName = bin2hex(random_bytes(16)) . '.' . PHOTO_TYPES[$mime];
    if (!move_uploaded_file($photo['tmp_name'], PHOTO_DIR . $fileName)) {
        throw new RuntimeException('Could not save the uploaded photo.');
    }
    $photoPath = 'uploads/community/' . $fileName;   // relative to the site root, like assets/img/...
}

/* ---------- 3. Save everything in one transaction ---------- */
$pdo = db();
try {
    $pdo->beginTransaction();

    $insert = $pdo->prepare('
        INSERT INTO community_posts (user_id, cuisine_id, type, title, body, image_path, image_alt)
        VALUES (?, ?, ?, ?, ?, ?, ?)');
    $insert->execute([
        $user['id'], $cuisineId, $type, $title, $body, $photoPath,
        $photoPath ? "Photo of $title, shared by {$user['first_name']}" : null,
    ]);
    $postId = (int) $pdo->lastInsertId();

    if ($type === 'recipe') {
        $pdo->prepare('INSERT INTO community_recipes (post_id, servings, time_minutes) VALUES (?, ?, ?)')
            ->execute([$postId, $servings, $minutes]);
        $addLine = $pdo->prepare('INSERT INTO community_recipe_ingredients (post_id, line_number, ingredient_text) VALUES (?, ?, ?)');
        foreach ($ingredients as $i => $item) {
            $addLine->execute([$postId, $i + 1, $item]);
        }
        $addStep = $pdo->prepare('INSERT INTO community_recipe_steps (post_id, step_number, instruction) VALUES (?, ?, ?)');
        foreach ($steps as $i => $item) {
            $addStep->execute([$postId, $i + 1, $item]);
        }
    } elseif ($type === 'tip') {
        $pdo->prepare('INSERT INTO cooking_tips (post_id, topic) VALUES (?, ?)')->execute([$postId, $topic]);
    } else {
        $pdo->prepare('INSERT INTO culinary_stories (post_id, place) VALUES (?, ?)')->execute([$postId, $place]);
    }

    // "Where you cook" is part of the member's profile, shown on all their posts
    if ($location !== '') {
        $pdo->prepare('UPDATE users SET location = ? WHERE user_id = ?')->execute([$location, $user['id']]);
    }

    $pdo->commit();
} catch (Throwable $error) {
    $pdo->rollBack();
    if ($photoPath) {
        @unlink(__DIR__ . '/../' . $photoPath);   // no post, so no orphan photo either
    }
    throw $error;   // the handler in includes/api.php answers 500
}

json_out(['ok' => true, 'post_id' => $postId, 'message' => "Grazie! Your $type is now in the feed."], 201);
