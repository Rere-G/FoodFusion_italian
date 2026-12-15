<?php
/*
 * One database connection for the whole site (PDO).
 *
 * Call db() wherever a query is needed. The connection is opened the first
 * time db() is called and then reused, so pages that never touch the
 * database never connect.
 *
 * XAMPP's default MySQL account is root with no password. On a real server
 * these four values would come from a private config file.
 */

const DB_HOST = '127.0.0.1';
const DB_NAME = 'foodfusion';
const DB_USER = 'root';
const DB_PASS = '';

function db(): PDO
{
    static $pdo = null;

    if ($pdo === null) {
        try {
            $pdo = new PDO(
                'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4',
                DB_USER,
                DB_PASS,
                [
                    PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION, // a failed query throws an error
                    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,       // rows come back as ['column' => value]
                    PDO::ATTR_EMULATE_PREPARES   => false,                  // real prepared statements (SQL injection safe)
                ]
            );
        } catch (PDOException $error) {
            // Log the real reason for the developer; never show it to visitors
            // (it can contain the host and user name).
            error_log('FoodFusion: database connection failed: ' . $error->getMessage());
            http_response_code(503);
            exit('<!doctype html><html lang="en"><meta charset="utf-8"><title>Back soon | FoodFusion</title>'
               . '<body style="font-family: system-ui, sans-serif; max-width: 560px; margin: 80px auto; padding: 0 16px; color: #1F3546">'
               . '<h1>Our kitchen is closed for a moment</h1>'
               . '<p>We cannot reach the database right now. Please try again in a few minutes.</p>'
               . '<p><a href="index.php">Back to the homepage</a></p></body></html>');
        }
    }

    return $pdo;
}
