<?php
/*
 * Log out. The "Log out" button in includes/header.php posts here.
 *
 * Only a POST with our CSRF token logs out. A plain link (GET) would let
 * another site log members out just by showing them an image or a link.
 */
require_once 'includes/auth.php';

if ($_SERVER['REQUEST_METHOD'] === 'POST' && csrf_check() && current_user()) {
    log_out_user();
    flash('You have logged out. A presto!');
}

redirect('index.php');
