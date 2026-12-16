<?php
/*
 * GET api/posts.php            every community post, newest first
 * GET api/posts.php?type=story only one type (recipe, tip or story)
 *
 * Answer: { ok, logged_in, posts: [ { id, type, region, title, body, image,
 *   image_alt, featured, created_at, user_name, user_location, likes,
 *   liked_by_me, comments: [...], and per type: servings, time_minutes,
 *   ingredients, steps (recipe) | topic (tip) | place (story) } ] }
 *
 * Four queries in total, whatever the number of posts: the posts, then
 * all their ingredients, steps and comments, matched up in PHP.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('GET');

$type = $_GET['type'] ?? '';
if ($type !== '' && !in_array($type, ['recipe', 'tip', 'story'], true)) {
    json_error('Unknown post type.', 400);
}

$me = current_user()['id'] ?? 0;   // 0 never matches a user, so liked_by_me is false for guests

$sql = "
    SELECT p.post_id, p.type, c.slug AS region, p.title, p.body, p.image_path, p.image_alt,
           p.is_featured, p.created_at, u.first_name, u.location,
           cr.servings, cr.time_minutes, t.topic, s.place,
           (SELECT COUNT(*) FROM post_likes l WHERE l.post_id = p.post_id) AS likes,
           EXISTS (SELECT 1 FROM post_likes l WHERE l.post_id = p.post_id AND l.user_id = ?) AS liked_by_me
    FROM community_posts p
    JOIN users u    ON u.user_id = p.user_id
    JOIN cuisines c ON c.cuisine_id = p.cuisine_id
    LEFT JOIN community_recipes cr ON cr.post_id = p.post_id
    LEFT JOIN cooking_tips t       ON t.post_id = p.post_id
    LEFT JOIN culinary_stories s   ON s.post_id = p.post_id
    WHERE (? = '' OR p.type = ?)
    ORDER BY p.created_at DESC, p.post_id DESC";
$statement = db()->prepare($sql);
$statement->execute([$me, $type, $type]);

$posts = [];
foreach ($statement as $row) {
    $post = [
        'id'            => (int) $row['post_id'],
        'type'          => $row['type'],
        'region'        => $row['region'],
        'title'         => $row['title'],
        'body'          => $row['body'],
        'image'         => $row['image_path'],
        'image_alt'     => $row['image_alt'] ?? '',
        'featured'      => (bool) $row['is_featured'],
        'created_at'    => str_replace(' ', 'T', $row['created_at']),   // ISO 8601: "2026-10-28T09:15:00"
        'user_name'     => $row['first_name'],
        'user_location' => $row['location'] ?? '',
        'likes'         => (int) $row['likes'],
        'liked_by_me'   => (bool) $row['liked_by_me'],
        'comments'      => [],
    ];
    if ($row['type'] === 'recipe') {
        $post += ['servings' => (int) $row['servings'], 'time_minutes' => $row['time_minutes'] === null ? null : (int) $row['time_minutes'],
                  'ingredients' => [], 'steps' => []];
    } elseif ($row['type'] === 'tip') {
        $post['topic'] = $row['topic'];
    } else {
        $post['place'] = $row['place'];
    }
    $posts[$post['id']] = $post;
}

if ($posts) {
    // One "?" per post id, e.g. "?,?,?"
    $ids = array_keys($posts);
    $marks = implode(',', array_fill(0, count($ids), '?'));

    $lines = db()->prepare("SELECT post_id, ingredient_text FROM community_recipe_ingredients WHERE post_id IN ($marks) ORDER BY post_id, line_number");
    $lines->execute($ids);
    foreach ($lines as $row) {
        $posts[$row['post_id']]['ingredients'][] = $row['ingredient_text'];
    }

    $steps = db()->prepare("SELECT post_id, instruction FROM community_recipe_steps WHERE post_id IN ($marks) ORDER BY post_id, step_number");
    $steps->execute($ids);
    foreach ($steps as $row) {
        $posts[$row['post_id']]['steps'][] = $row['instruction'];
    }

    $comments = db()->prepare("
        SELECT cm.comment_id, cm.post_id, cm.body, cm.created_at, u.first_name
        FROM comments cm JOIN users u ON u.user_id = cm.user_id
        WHERE cm.post_id IN ($marks)
        ORDER BY cm.created_at, cm.comment_id");
    $comments->execute($ids);
    foreach ($comments as $row) {
        $posts[$row['post_id']]['comments'][] = [
            'id'         => (int) $row['comment_id'],
            'post_id'    => (int) $row['post_id'],
            'user_name'  => $row['first_name'],
            'body'       => $row['body'],
            'created_at' => str_replace(' ', 'T', $row['created_at']),
        ];
    }
}

json_out(['ok' => true, 'logged_in' => current_user() !== null, 'posts' => array_values($posts)]);
