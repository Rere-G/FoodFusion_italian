<?php
/*
 * POST api/event_booking.php: a member saves or gives up a seat at an event.
 *
 * Fields: csrf_token, event_id, action (book | cancel)
 * Answer: { ok, booked, seats_left, message }
 *   401 not logged in, 403 bad CSRF token, 404 no such event,
 *   409 the event has started, is full, or is already booked by this member.
 *
 * Two members must never get the same last seat. The event's row is
 * locked (SELECT ... FOR UPDATE) for the whole transaction, so a second
 * booking for the same event waits until the first has finished and then
 * counts the seats again.
 */
require_once __DIR__ . '/../includes/api.php';
require_method('POST');
$user = require_member_with_csrf();

$eventId = post_int('event_id');
$action  = post_text('action');
if ($eventId === null || !in_array($action, ['book', 'cancel'], true)) {
    json_error('Missing event or action.', 400);
}

/* Seats left: null when the event has no limit */
function seats_left(?int $capacity, int $eventId): ?int
{
    if ($capacity === null) {
        return null;
    }
    $count = db()->prepare('SELECT COUNT(*) FROM event_bookings WHERE event_id = ?');
    $count->execute([$eventId]);
    return max(0, $capacity - (int) $count->fetchColumn());
}

$pdo = db();
$pdo->beginTransaction();

$find = $pdo->prepare('
    SELECT capacity, TIMESTAMP(event_date, start_time) < NOW() AS has_started
    FROM events WHERE event_id = ?
    FOR UPDATE');
$find->execute([$eventId]);
$event = $find->fetch();

if (!$event) {
    $pdo->rollBack();
    json_error('This event is no longer on the calendar.', 404);
}
$capacity = $event['capacity'] === null ? null : (int) $event['capacity'];

if ($action === 'cancel') {
    $delete = $pdo->prepare('DELETE FROM event_bookings WHERE event_id = ? AND user_id = ?');
    $delete->execute([$eventId, $user['id']]);
    $seats = seats_left($capacity, $eventId);
    $pdo->commit();
    json_out(['ok' => true, 'booked' => false, 'seats_left' => $seats,
              'message' => $delete->rowCount() ? 'Your seat is cancelled.' : 'You had no seat at this event.']);
}

/* ---------- action = book ---------- */
if ($event['has_started']) {
    $pdo->rollBack();
    json_error('This event has already started, so it can no longer be booked.', 409, ['booked' => false, 'seats_left' => 0]);
}

if ($capacity !== null) {
    // Count everyone ELSE's seats: a member who is already booked then gets
    // "already booked" below, not "fully booked".
    $others = $pdo->prepare('SELECT COUNT(*) FROM event_bookings WHERE event_id = ? AND user_id <> ?');
    $others->execute([$eventId, $user['id']]);
    if ((int) $others->fetchColumn() >= $capacity) {
        $pdo->rollBack();
        json_error('Sorry, this event is fully booked.', 409, ['booked' => false, 'seats_left' => 0]);
    }
}

try {
    $pdo->prepare('INSERT INTO event_bookings (event_id, user_id) VALUES (?, ?)')->execute([$eventId, $user['id']]);
} catch (PDOException $error) {
    $pdo->rollBack();
    if ($error->getCode() === '23000') {   // the UNIQUE key (event_id, user_id): already booked
        json_error('You are already booked on this event.', 409, ['booked' => true, 'seats_left' => seats_left($capacity, $eventId)]);
    }
    throw $error;
}

$seats = seats_left($capacity, $eventId);
$pdo->commit();
json_out(['ok' => true, 'booked' => true, 'seats_left' => $seats, 'message' => 'Your seat is saved. A presto!']);
