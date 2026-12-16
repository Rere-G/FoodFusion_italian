<?php
/*
 * POST api/like.php: a member likes or unlikes a community post.
 *
 * Fields: csrf_token, post_id, liked (1 = like, 0 = unlike)
 * Answer: { ok, post_id, liked, likes }   likes = the new total
 *
 * post_likes has one row per member per post (primary key user_id +
 * post_id), so a member can never like the same post twice. INSERT IGNORE
 * makes a second "like" do nothing instead of failing, so clicking twice
 * or sending the request twice is safe.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');
$user = require_member_with_csrf();

$postId = post_int('post_id');
$liked  = ($_POST['liked'] ?? '') === '1';
if ($postId === null) {
    json_error('Missing post.', 400);
}

$exists = db()->prepare('SELECT 1 FROM community_posts WHERE post_id = ?');
$exists->execute([$postId]);
if (!$exists->fetchColumn()) {
    json_error('That post no longer exists.', 404);
}

if ($liked) {
    db()->prepare('INSERT IGNORE INTO post_likes (user_id, post_id) VALUES (?, ?)')->execute([$user['id'], $postId]);
} else {
    db()->prepare('DELETE FROM post_likes WHERE user_id = ? AND post_id = ?')->execute([$user['id'], $postId]);
}

$count = db()->prepare('SELECT COUNT(*) FROM post_likes WHERE post_id = ?');
$count->execute([$postId]);

json_out(['ok' => true, 'post_id' => $postId, 'liked' => $liked, 'likes' => (int) $count->fetchColumn()]);
