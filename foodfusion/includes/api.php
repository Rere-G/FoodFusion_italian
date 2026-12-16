<?php
/*
 * Shared code for the web service (the PHP files in api/).
 *
 * Every api/ file answers in JSON, never HTML:
 *   success:  { "ok": true, ...data }
 *   failure:  { "ok": false, "error": "A message for the visitor" }
 * with an HTTP status code that says what went wrong:
 *   400 bad input, 401 not logged in, 403 bad CSRF token,
 *   404 not found, 405 wrong method, 409 conflict (e.g. event full),
 *   422 a form field is invalid, 500 server error.
 *
 * The browser (assets/js/data.js) sends POST requests as FormData, so
 * PHP reads them from $_POST and $_FILES like a normal form. That also
 * means the CSRF token travels as the usual csrf_token field.
 */

require_once __DIR__ . '/auth.php';

header('Content-Type: application/json; charset=utf-8');
header('X-Content-Type-Options: nosniff');   // browsers must not treat the JSON as HTML
header('Cache-Control: no-store');           // answers depend on who is logged in

/* Send a JSON answer and stop. */
function json_out(array $data, int $status = 200): never
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function json_error(string $message, int $status, array $extra = []): never
{
    json_out(['ok' => false, 'error' => $message] + $extra, $status);
}

/* Only allow one HTTP method (GET to read, POST to change something). */
function require_method(string $method): void
{
    if ($_SERVER['REQUEST_METHOD'] !== $method) {
        header('Allow: ' . $method);
        json_error("Use $method for this address.", 405);
    }
}

/* Changing something needs a logged-in member (401) and our CSRF token (403). */
function require_member_with_csrf(): array
{
    $user = current_user();
    if (!$user) {
        json_error('Please log in first.', 401, ['login_url' => 'login.php']);
    }
    if (!csrf_check()) {
        json_error('This page has expired. Reload it and try again.', 403);
    }
    return $user;
}

/* A positive whole number from $_POST, or null. */
function post_int(string $name): ?int
{
    $value = filter_var($_POST[$name] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
    return $value === false ? null : $value;
}

/* Trimmed text from $_POST ('' when missing or not a string). */
function post_text(string $name): string
{
    $value = $_POST[$name] ?? '';
    return is_string($value) ? trim($value) : '';
}

/* Text length in characters (not bytes), so "ù" counts as 1. */
function text_length(string $text): int
{
    return mb_strlen($text, 'UTF-8');
}

/* ---------- Photo uploads (community posts and events) ----------
 * Never trust the file name or the type the browser sends: the file's real
 * type is read from its bytes (finfo) and it must open as an image. It is
 * saved under a new random name, so a visitor cannot choose the name or
 * overwrite another file. uploads/.htaccess stops any script in uploads/
 * from running.
 *
 * Returns ['path' => 'uploads/<folder>/<random>.jpg'], ['path' => null] when
 * no photo was sent, or ['error' => 'A message for the visitor'].
 */
const PHOTO_MAX_BYTES = 2 * 1024 * 1024;   // 2 MB, as the forms say
const PHOTO_TYPES = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
const DEFAULT_EVENT_IMAGE = 'assets/img/event-default.svg';   // events added without a photo

function save_uploaded_photo(string $field, string $folder): array
{
    $photo = $_FILES[$field] ?? null;
    if (!$photo || $photo['error'] === UPLOAD_ERR_NO_FILE) {
        return ['path' => null];
    }
    if (in_array($photo['error'], [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true) || $photo['size'] > PHOTO_MAX_BYTES) {
        return ['error' => 'The photo is too big. Choose one up to 2 MB.'];
    }
    if ($photo['error'] !== UPLOAD_ERR_OK || !is_uploaded_file($photo['tmp_name'])) {
        return ['error' => 'The photo did not upload. Please try again.'];
    }
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($photo['tmp_name']);
    if (!isset(PHOTO_TYPES[$mime]) || @getimagesize($photo['tmp_name']) === false) {
        return ['error' => 'Choose a JPG, PNG or WebP photo.'];
    }

    $dir = __DIR__ . "/../uploads/$folder/";
    if (!is_dir($dir)) {
        mkdir($dir, 0755, true);
    }
    $fileName = bin2hex(random_bytes(16)) . '.' . PHOTO_TYPES[$mime];
    if (!move_uploaded_file($photo['tmp_name'], $dir . $fileName)) {
        throw new RuntimeException('Could not save the uploaded photo.');
    }
    return ['path' => "uploads/$folder/$fileName"];   // relative to the site root, like assets/img/...
}

/* Delete a photo saved above, e.g. when the database insert failed */
function delete_uploaded_photo(?string $path): void
{
    if ($path && str_starts_with($path, 'uploads/')) {
        @unlink(__DIR__ . '/../' . $path);
    }
}

/* A request bigger than PHP's post_max_size arrives with an empty $_POST,
   which would look like a missing CSRF token. Say what really happened. */
function refuse_oversized_request(): void
{
    if (empty($_POST) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
        json_error('The photo is too big. Choose one up to 2 MB.', 413, ['field' => 'photo', 'errors' => ['photo' => 'The photo is too big. Choose one up to 2 MB.']]);
    }
}

/* Any error we did not plan for: log it, give the visitor a short message. */
set_exception_handler(function (Throwable $error): void {
    error_log('FoodFusion API: ' . $error->getMessage());
    http_response_code(500);
    echo json_encode(['ok' => false, 'error' => 'Something went wrong on our side. Please try again.']);
});
