<?php
/*
 * GET api/events.php: the upcoming events for the homepage carousel.
 *
 * Answer: { ok, logged_in, events: [ { id, title, title_it, description,
 *   event_date, start_time, location, image, capacity, seats_left,
 *   booked_by_me, added_by } ] }   sorted by date and time, soonest first.
 * added_by is the first name of the member who added the event with the
 * pop-up (stage 6c), or null for the team's own events. title_it is null
 * for members' events, and image falls back to the default picture.
 *
 * "Upcoming" means the event has not STARTED yet: TIMESTAMP(date, time)
 * >= NOW(). Comparing only event_date would hide an 18:30 event from the
 * morning of the same day.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('GET');

/* Past events are deleted here, each time the list is asked for. Their
 * bookings go too (event_bookings: ON DELETE CASCADE). This runs in PHP
 * rather than as a MySQL scheduled event because XAMPP ships with the
 * event scheduler turned off. */
db()->exec('DELETE FROM events WHERE TIMESTAMP(event_date, start_time) < NOW()');

$me = current_user()['id'] ?? 0;   // 0 never matches a member, so booked_by_me is false for guests

$statement = db()->prepare("
    SELECT e.event_id, e.title, e.title_it, e.description, e.event_date,
           TIME_FORMAT(e.start_time, '%H:%i') AS start_time,
           e.location, e.image_path, e.capacity, u.first_name AS added_by,
           COUNT(b.booking_id) AS booked,
           MAX(b.user_id = ?) AS booked_by_me
    FROM events e
    LEFT JOIN event_bookings b ON b.event_id = e.event_id
    LEFT JOIN users u          ON u.user_id = e.created_by_user_id
    WHERE TIMESTAMP(e.event_date, e.start_time) >= NOW()
    GROUP BY e.event_id, u.first_name
    ORDER BY e.event_date, e.start_time");
$statement->execute([$me]);

$events = [];
foreach ($statement as $row) {
    $capacity = $row['capacity'] === null ? null : (int) $row['capacity'];   // NULL = no limit
    $events[] = [
        'id'           => (int) $row['event_id'],
        'title'        => $row['title'],
        'title_it'     => $row['title_it'],
        'description'  => $row['description'],
        'event_date'   => $row['event_date'],     // "2026-12-19"
        'start_time'   => $row['start_time'],     // "10:00"
        'location'     => $row['location'],
        'image'        => $row['image_path'] ?? DEFAULT_EVENT_IMAGE,
        'capacity'     => $capacity,
        'seats_left'   => $capacity === null ? null : max(0, $capacity - (int) $row['booked']),
        'booked_by_me' => (bool) $row['booked_by_me'],
        'added_by'     => $row['added_by'],
    ];
}

json_out(['ok' => true, 'logged_in' => current_user() !== null, 'events' => $events]);
