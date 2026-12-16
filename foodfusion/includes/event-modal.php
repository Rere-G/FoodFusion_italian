<?php
/*
 * "Add a cooking event" pop-up (Bootstrap modal), stage 6c.
 * index.php includes it for logged-in members only; guests get the
 * Join us pop-up instead. home.js sends the form with fetch to
 * api/event_create.php, which checks every rule again and saves the
 * event with the member's user_id (events.created_by_user_id).
 *
 * The date limits come from MySQL's clock, the same clock the web service
 * uses, so the browser and the server agree on what "today" is.
 */
$limits = db()->query('SELECT CURDATE() AS today, CURDATE() + INTERVAL 1 YEAR AS last_day')->fetch();
?>
<div class="modal fade event-modal" id="eventModal" tabindex="-1" aria-labelledby="eventModalTitle" aria-hidden="true">
  <div class="modal-dialog modal-lg modal-dialog-centered modal-dialog-scrollable">
    <!-- The form is the modal content, so the fields scroll in .modal-body while the
         heading and the buttons in .modal-footer stay on screen (modal-dialog-scrollable) -->
    <form id="eventForm" class="modal-content" action="api/event_create.php" method="post" enctype="multipart/form-data" novalidate>
      <div class="event-modal__head">
        <div>
          <h2 class="event-modal__title" id="eventModalTitle">Add a new cooking event</h2>
          <p class="ff-italian ff-italian--lg ff-italian--sable m-0">Cuciniamo insieme</p>
        </div>
        <button type="button" class="join-modal__close" data-bs-dismiss="modal" aria-label="Close">
          <i class="bi bi-x-lg" aria-hidden="true"></i>
        </button>
      </div>

      <div class="modal-body event-modal__body">
        <p class="event-modal__lead">Running a class, a cook-along or a supper club? Add it here and other members can save a seat.</p>
        <div class="row g-3">
          <div class="col-12 ff-field">
            <label for="eventTitle">Event title</label>
            <input id="eventTitle" name="title" type="text" required minlength="3" maxlength="100"
                   placeholder="e.g. Gnocchi from scratch" data-error-message="Give the event a title.">
          </div>
          <div class="col-12 ff-field">
            <label for="eventDescription">Description</label>
            <textarea id="eventDescription" name="description" rows="3" required maxlength="2000"
                      aria-describedby="eventDescriptionHint" data-error-message="Describe the event."></textarea>
            <p class="ff-hint" id="eventDescriptionHint">What you will cook and what to bring. Up to 2,000 characters.</p>
          </div>
          <div class="col-sm-6 ff-field">
            <label for="eventDate">Date</label>
            <input id="eventDate" name="event_date" type="date" required
                   min="<?= htmlspecialchars($limits['today']) ?>" max="<?= htmlspecialchars($limits['last_day']) ?>"
                   data-error-message="Choose the date of the event."
                   data-min-message="The date must be today or later."
                   data-max-message="The date can be at most one year ahead.">
          </div>
          <div class="col-sm-6 ff-field">
            <label for="eventTime">Start time</label>
            <input id="eventTime" name="start_time" type="time" required
                   data-rule="future-time" data-date-field="eventDate" data-error-message="Choose the start time.">
          </div>
          <div class="col-sm-8 ff-field">
            <label for="eventLocation">Location</label>
            <input id="eventLocation" name="location" type="text" required maxlength="100" list="eventLocations"
                   placeholder="e.g. Online live class" data-error-message="Say where it happens.">
            <datalist id="eventLocations">
              <option value="Online live class"></option>
              <option value="Online cook-along"></option>
              <option value="Community kitchen"></option>
            </datalist>
          </div>
          <div class="col-sm-4 ff-field">
            <label for="eventCapacity">Seats</label>
            <input id="eventCapacity" name="capacity" type="number" required min="1" max="100" step="1" value="12" inputmode="numeric"
                   data-error-message="Enter how many seats (1 to 100)."
                   data-range-message="Seats must be a whole number from 1 to 100.">
          </div>
          <div class="col-12 ff-field">
            <label for="eventPhoto">Photo (optional)</label>
            <input id="eventPhoto" name="photo" type="file" accept="image/jpeg,image/png,image/webp" aria-describedby="eventPhotoHint">
            <p class="ff-hint" id="eventPhotoHint">JPG, PNG or WebP, up to 2 MB. Without one, the event gets our checked-tablecloth picture.</p>
          </div>
        </div>

      </div>

      <div class="modal-footer event-modal__actions">
        <p class="form-status form-status--box" id="eventFormStatus" role="status" aria-live="polite"></p>
        <button type="button" class="ff-btn ff-btn--outline" data-bs-dismiss="modal">Cancel</button>
        <button type="submit" class="ff-btn ff-btn--primary ff-btn--lg"><i class="bi bi-calendar-plus" aria-hidden="true"></i> Add the event</button>
      </div>
    </form>
  </div>
</div>
