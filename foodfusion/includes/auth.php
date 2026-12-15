<?php
/*
 * Sessions, CSRF protection and the logged-in member.
 *
 * includes/header.php loads this file, so every page has a session.
 * Pages that handle a form (register.php, login.php) load it at the very
 * top, BEFORE any HTML, because sessions and redirects use HTTP headers.
 */

require_once __DIR__ . '/db.php';

if (session_status() === PHP_SESSION_NONE) {
    ini_set('session.use_strict_mode', '1');      // ignore session ids the server did not create
    session_name('ff_session');
    session_set_cookie_params([
        'lifetime' => 0,                          // until the browser closes
        'path'     => '/',
        'httponly' => true,                       // JavaScript cannot read the cookie
        'secure'   => !empty($_SERVER['HTTPS']),  // HTTPS only, when the site runs on HTTPS
        'samesite' => 'Lax',                      // not sent with form posts from other sites
    ]);
    session_start();
}


/* ---------- CSRF: forms can only be sent from our own pages ----------
 * Every form that changes something carries a secret token. Another site
 * cannot read it, so a form it sends in the visitor's name is refused.
 */
function csrf_token(): string
{
    if (empty($_SESSION['csrf_token'])) {
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['csrf_token'];
}

function csrf_field(): string
{
    return '<input type="hidden" name="csrf_token" value="' . htmlspecialchars(csrf_token()) . '">';
}

function csrf_check(): bool
{
    $sent = $_POST['csrf_token'] ?? '';
    return is_string($sent) && hash_equals(csrf_token(), $sent);   // hash_equals: no timing leaks
}


/* ---------- The logged-in member -------------------------------------- */
function current_user(): ?array
{
    return $_SESSION['user'] ?? null;    // ['id' => 1, 'first_name' => 'Giulia'] or null
}

function log_in_user(int $userId, string $firstName): void
{
    session_regenerate_id(true);         // new session id at login (stops session fixation)
    $_SESSION['user'] = ['id' => $userId, 'first_name' => $firstName];
}

function log_out_user(): void
{
    $_SESSION = [];                      // forget the member, the CSRF token and everything else
    session_regenerate_id(true);         // delete the old session on the server, start a clean one
}


/* ---------- One-time messages ("flash"), shown on the next page -------- */
function flash(string $message): void
{
    $_SESSION['flash'] = $message;
}

function take_flash(): ?string
{
    $message = $_SESSION['flash'] ?? null;
    unset($_SESSION['flash']);
    return $message;
}


/* ---------- Helpers ---------------------------------------------------- */
function redirect(string $url): never
{
    header('Location: ' . $url);
    exit;
}

// The visitor's IP address, for the login_attempts log
function client_ip(): string
{
    return substr($_SERVER['REMOTE_ADDR'] ?? 'unknown', 0, 45);
}
