<?php
/*
 * POST api/comment.php: a member comments on a community post.
 *
 * Fields: csrf_token, post_id, body (3 to 500 characters)
 * Answer: 201 { ok, comment: { id, post_id, user_name, body, created_at } }
 *
 * The comment is stored exactly as typed. It is made safe when it is
 * SHOWN (escapeHtml() in community.js), so "<script>" appears as text.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');
$user = require_member_with_csrf();

$postId = post_int('post_id');
$body   = post_text('body');
if ($postId === null) {
    json_error('Missing post.', 400);
}
if (text_length($body) < 3 || text_length($body) > 500) {
    json_error('Write a comment of 3 to 500 characters.', 422, ['field' => 'body']);
}

$exists = db()->prepare('SELECT 1 FROM community_posts WHERE post_id = ?');
$exists->execute([$postId]);
if (!$exists->fetchColumn()) {
    json_error('That post no longer exists.', 404);
}

db()->prepare('INSERT INTO comments (post_id, user_id, body) VALUES (?, ?, ?)')->execute([$postId, $user['id'], $body]);
$commentId = (int) db()->lastInsertId();

$saved = db()->prepare('SELECT created_at FROM comments WHERE comment_id = ?');
$saved->execute([$commentId]);

json_out(['ok' => true, 'comment' => [
    'id'         => $commentId,
    'post_id'    => $postId,
    'user_name'  => $user['first_name'],
    'body'       => $body,
    'created_at' => str_replace(' ', 'T', $saved->fetchColumn()),
]], 201);
