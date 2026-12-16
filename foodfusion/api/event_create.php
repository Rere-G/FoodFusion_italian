<?php
/*
 * POST api/event_create.php: a member adds a cooking event (stage 6c).
 * The "Add a cooking event" pop-up on the homepage sends it as
 * multipart/form-data (includes/event-modal.php, assets/js/home.js).
 *
 * Fields: csrf_token, title, description, event_date (YYYY-MM-DD),
 *         start_time (HH:MM), location, capacity, photo (optional file)
 *
 * Answer: 201 { ok, event: { id, title, event_date, start_time, ... }, message }
 *         422 { ok: false, error, errors: { field: message, ... } }
 *         401 not logged in, 403 bad CSRF token
 *
 * The pop-up checks the same rules first (forms.js), but every rule is
 * checked again here. Dates are compared with MySQL's clock (CURDATE(),
 * NOW()), the same clock api/events.php uses to hide past events.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');

refuse_oversized_request();
$user = require_member_with_csrf();

$title       = post_text('title');
$description = post_text('description');
$date        = post_text('event_date');
$time        = post_text('start_time');
$location    = post_text('location');
$capacity    = filter_var($_POST['capacity'] ?? '', FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 100]]);

$errors = [];
if (text_length($title) < 3 || text_length($title) > 100) {
    $errors['title'] = 'Give the event a title of 3 to 100 characters.';
}
if ($description === '' || text_length($description) > 2000) {
    $errors['description'] = 'Describe the event in up to 2,000 characters.';
}
if (text_length($location) < 1 || text_length($location) > 100) {
    $errors['location'] = 'Say where it happens, in up to 100 characters.';
}
if ($capacity === false) {
    $errors['capacity'] = 'Seats must be a whole number from 1 to 100.';
}

// A real calendar date ("2026-02-30" is refused) and a real time
$dateObj = DateTime::createFromFormat('!Y-m-d', $date);
$validDate = $dateObj && $dateObj->format('Y-m-d') === $date;
$validTime = (bool) preg_match('/^([01]\d|2[0-3]):[0-5]\d$/', $time);
if (!$validDate) {
    $errors['event_date'] = 'Choose the date of the event.';
}
if (!$validTime) {
    $errors['start_time'] = 'Choose the start time.';
}
if ($validDate && $validTime) {
    $check = db()->prepare('
        SELECT ? < CURDATE()                         AS before_today,
               ? > CURDATE() + INTERVAL 1 YEAR       AS too_far,
               TIMESTAMP(?, ?) <= NOW()              AS has_passed');
    $check->execute([$date, $date, $date, $time]);
    $when = $check->fetch();
    if ($when['before_today']) {
        $errors['event_date'] = 'The date must be today or later.';
    } elseif ($when['too_far']) {
        $errors['event_date'] = 'The date can be at most one year ahead.';
    } elseif ($when['has_passed']) {
        $errors['start_time'] = 'That time has already passed today. Choose a later time.';
    }
}

// The photo is only saved once every other field is right, so a refused
// form never leaves a file behind.
$photoPath = null;
if (!$errors) {
    $upload = save_uploaded_photo('photo', 'events');
    if (isset($upload['error'])) {
        $errors['photo'] = $upload['error'];
    } else {
        $photoPath = $upload['path'];
    }
}

if ($errors) {
    json_error('Please check the highlighted fields.', 422, ['errors' => $errors, 'field' => array_key_first($errors)]);
}

try {
    $insert = db()->prepare('
        INSERT INTO events (created_by_user_id, title, title_it, description, event_date, start_time, location, capacity, image_path)
        VALUES (?, ?, NULL, ?, ?, ?, ?, ?, ?)');
    $insert->execute([$user['id'], $title, $description, $date, $time, $location, $capacity, $photoPath]);
} catch (Throwable $error) {
    delete_uploaded_photo($photoPath);
    throw $error;   // the handler in includes/api.php answers 500
}

json_out(['ok' => true, 'message' => 'Your event is live.', 'event' => [
    'id'           => (int) db()->lastInsertId(),
    'title'        => $title,
    'title_it'     => null,
    'description'  => $description,
    'event_date'   => $date,
    'start_time'   => $time,
    'location'     => $location,
    'image'        => $photoPath ?? DEFAULT_EVENT_IMAGE,
    'capacity'     => $capacity,
    'seats_left'   => $capacity,
    'booked_by_me' => false,
    'added_by'     => $user['first_name'],
]], 201);
