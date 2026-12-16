<?php
/*
 * "Add a cooking event" pop-up (Bootstrap modal), stages 6c and 6d.
 * index.php includes it for logged-in members only; guests get the
 * Join us pop-up instead. home.js sends the form with fetch to
 * api/event_create.php, which checks every rule again and saves the
 * event with the member's user_id (events.created_by_user_id).
 *
 * Layout: the form is the modal content, so the fields scroll in
 * .modal-body while the heading and the buttons (.modal-footer) stay on
 * screen. On wide screens a marine panel on the left shows a live preview
 * of the event poster; on phones it is a small strip above the buttons.
 *
 * The date limits come from MySQL's clock, the same clock the web service
 * uses, so the browser and the server agree on what "today" is.
 */
$limits = db()->query('SELECT CURDATE() AS today, CURDATE() + INTERVAL 1 YEAR AS last_day')->fetch();
$locations = [
    'Online live class' => 'bi-camera-video',
    'Online cook-along' => 'bi-laptop',
    'Community kitchen' => 'bi-shop',
];
?>
<div class="modal fade event-modal" id="eventModal" tabindex="-1" aria-labelledby="eventModalTitle" aria-hidden="true">
  <div class="modal-dialog modal-dialog-centered modal-dialog-scrollable modal-fullscreen-sm-down">
    <form id="eventForm" class="modal-content" action="api/event_create.php" method="post" enctype="multipart/form-data" novalidate>
      <div class="event-modal__head">
        <h2 class="event-modal__title" id="eventModalTitle">Add a cooking event</h2>
        <p class="event-modal__it" lang="it">Cuciniamo insieme</p>
        <button type="button" class="join-modal__close" data-bs-dismiss="modal" aria-label="Close">
          <i class="bi bi-x-lg" aria-hidden="true"></i>
        </button>
      </div>

      <div class="modal-body event-modal__body">
        <!-- Live preview: the poster as the carousel will show it (home.js).
             Hidden from screen readers because it repeats the form. -->
        <div class="event-modal__preview" aria-hidden="true">
          <p class="event-modal__preview-label"><i class="bi bi-eye"></i> Live preview</p>
          <div class="event-slide event-preview">
            <img class="event-media" src="assets/img/event-default.svg" alt="" data-preview="photo">
            <div class="event-slide__content">
              <p class="event-poster__weekday" data-preview="weekday">Weekday</p>
              <p class="event-poster__day" data-preview="day">--</p>
              <p class="event-poster__month" data-preview="month">Month</p>
              <p class="event-poster__title" data-preview="title">Your event title</p>
              <p class="event-preview__line" data-preview="line">Location, time · 12 seats</p>
            </div>
          </div>
        </div>

        <div class="event-modal__fields">
          <p class="event-modal__lead">Running a class, a cook-along or a supper club? Add it here and other members can save a seat.</p>

          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-pencil" aria-hidden="true"></i> What</legend>
            <div class="ff-field">
              <label for="eventTitle">Event title</label>
              <input id="eventTitle" name="title" type="text" required minlength="3" maxlength="100"
                     placeholder="e.g. Gnocchi from scratch" data-error-message="Give the event a title.">
            </div>
            <div class="ff-field">
              <label for="eventDescription">Description</label>
              <textarea id="eventDescription" name="description" rows="3" required maxlength="2000"
                        aria-describedby="eventDescriptionHint eventDescriptionCount" data-error-message="Describe the event."></textarea>
              <div class="event-group__hints">
                <p class="ff-hint" id="eventDescriptionHint">What you will cook and what to bring.</p>
                <p class="ff-hint event-count" id="eventDescriptionCount"><span data-char-count>0</span> / 2000</p>
              </div>
            </div>
          </fieldset>

          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-calendar-event" aria-hidden="true"></i> When</legend>
            <div class="row g-3">
              <div class="col-6 ff-field">
                <label for="eventDate">Date</label>
                <input id="eventDate" name="event_date" type="date" required
                       min="<?= htmlspecialchars($limits['today']) ?>" max="<?= htmlspecialchars($limits['last_day']) ?>"
                       data-error-message="Choose the date of the event."
                       data-min-message="The date must be today or later."
                       data-max-message="The date can be at most one year ahead.">
              </div>
              <div class="col-6 ff-field">
                <label for="eventTime">Start time</label>
                <input id="eventTime" name="start_time" type="time" required
                       data-rule="future-time" data-date-field="eventDate" data-error-message="Choose the start time.">
              </div>
            </div>
          </fieldset>

          <fieldset class="event-group">
            <legend class="event-group__legend"><i class="bi bi-geo-alt" aria-hidden="true"></i> Where and how many</legend>

            <!-- Real radio buttons styled as chips. home.js copies the chosen place into the
                 "location" field that is sent; "Other…" shows that field so it can be typed. -->
            <fieldset class="ff-field event-locations">
              <legend class="event-field-label">Location</legend>
              <div class="event-chips">
                <?php foreach ($locations as $place => $icon): ?>
                <label class="event-chip"><input type="radio" name="location_choice" value="<?= htmlspecialchars($place) ?>" required data-error-message="Say where it happens.">
                  <span><i class="bi <?= $icon ?>" aria-hidden="true"></i> <?= htmlspecialchars($place) ?></span></label>
                <?php endforeach; ?>
                <label class="event-chip"><input type="radio" name="location_choice" value="other" required data-error-message="Say where it happens.">
                  <span><i class="bi bi-pencil-square" aria-hidden="true"></i> Other…</span></label>
              </div>
              <div class="ff-field event-other" id="eventOtherBox" hidden>
                <label for="eventLocation">Where is it?</label>
                <input id="eventLocation" name="location" type="text" required maxlength="100"
                       placeholder="e.g. Marta's kitchen, Bologna" data-error-message="Type where it happens.">
              </div>
            </fieldset>

            <!-- Seats: the same − / + stepper as the cook-along servings -->
            <div class="ff-field event-seats-field">
              <label for="eventCapacity" class="event-field-label">Seats</label>
              <div class="servings event-stepper" role="group" aria-label="Seats">
                <button type="button" class="icon-btn" data-seats="fewer" aria-label="Fewer seats"><i class="bi bi-dash-lg" aria-hidden="true"></i></button>
                <input id="eventCapacity" name="capacity" type="number" required min="1" max="100" step="1" value="12" inputmode="numeric"
                       aria-describedby="eventCapacityHint"
                       data-error-message="Enter how many seats (1 to 100)."
                       data-range-message="Seats must be a whole number from 1 to 100.">
                <button type="button" class="icon-btn" data-seats="more" aria-label="More seats"><i class="bi bi-plus-lg" aria-hidden="true"></i></button>
              </div>
              <p class="ff-hint" id="eventCapacityHint">From 1 to 100.</p>
            </div>
          </fieldset>

          <div class="ff-field event-photo">
            <p class="event-group__legend" id="eventPhotoLabel"><i class="bi bi-image" aria-hidden="true"></i> Photo <span class="event-optional">(optional)</span></p>
            <!-- The label wraps the real file input: click, Enter or Space open the picker;
                 forms.js adds drag and drop -->
            <label class="event-dropzone" for="eventPhoto">
              <i class="bi bi-cloud-arrow-up event-dropzone__icon" aria-hidden="true"></i>
              <span class="event-dropzone__main">Drag a photo here or <span class="event-dropzone__browse">browse</span></span>
              <span class="event-dropzone__hint" id="eventPhotoHint">JPG, PNG or WebP, up to 2 MB</span>
              <input id="eventPhoto" class="event-dropzone__input" name="photo" type="file" accept="image/jpeg,image/png,image/webp"
                     aria-labelledby="eventPhotoLabel" aria-describedby="eventPhotoHint">
            </label>
            <figure class="photo-preview" id="eventPhotoPreview" hidden>
              <img id="eventPhotoPreviewImg" alt="Preview of the photo you chose">
              <figcaption>
                <span class="event-photo__name" id="eventPhotoName"></span>
                <button type="button" class="link-button" id="eventPhotoRemove">Remove photo</button>
              </figcaption>
            </figure>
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
