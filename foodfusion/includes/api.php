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

/* Any error we did not plan for: log it, give the visitor a short message. */
set_exception_handler(function (Throwable $error): void {
    error_log('FoodFusion API: ' . $error->getMessage());
    http_response_code(500);
    echo json_encode(['ok' => false, 'error' => 'Something went wrong on our side. Please try again.']);
});
