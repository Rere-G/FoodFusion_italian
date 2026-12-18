/* =====================================================================
   home.js: homepage only. Fills each section with data from data.js.
   1. Region map          5. Mission counters
   2. Cook along          6. Featured recipe spotlight
   3. Postcard stories    7. Latest recipes
   4. Events carousel     8. Culinary trends carousel (Bootstrap)
   Plus: scroll reveal and the hero typewriter line.
   ===================================================================== */

'use strict';


/* ---------- 1. Region map -------------------------------------------- */

async function setupRegionMap() {
  const [allRegions, allRecipes] = await Promise.all([getRegions(), getRecipes()]);
  const panel = document.getElementById('regionPanel');
  const mapImage = document.getElementById('italyMap');
  // The region chips AND the pins on the map: both choose a region
  const buttons = document.querySelectorAll('.region-btn, .map-pin');

  function showRegion(slug) {
    const region = allRegions.find(r => r.slug === slug);
    const dishes = region.featured_recipe_ids.map(id => allRecipes.find(r => r.id === id)).filter(Boolean);

    // Pressed state on chips and pins (CSS styles the pressed ones, so the
    // look and what a screen reader announces always match)
    buttons.forEach(button => button.setAttribute('aria-pressed', String(button.dataset.region === slug)));

    // Keep the map's text alternative up to date
    mapImage.alt = `Illustrated map of Italy's 20 regions. ${region.name} is selected.`;

    panel.innerHTML = `
      <h3 class="region-panel__title">${escapeHtml(region.name)}</h3>
      <p class="ff-italian ff-italian--lg">${escapeHtml(region.name_it)}</p>
      <p class="region-panel__desc">${escapeHtml(region.description)}</p>
      <ul class="dish-list">
        ${dishes.map(dish => `
          <li>
            <a class="dish" href="recipe.php?id=${dish.id}">
              <span class="dish__names">
                <span class="dish__name">${escapeHtml(dish.title)}</span>
                <span class="dish__en">${escapeHtml(dish.title_en)}</span>
              </span>
              <span class="dish__meta"><i class="bi bi-clock" aria-hidden="true"></i> ${escapeHtml(recipeTimeLabel(dish))}</span>
              <span class="dish__meta"><i class="bi bi-bar-chart" aria-hidden="true"></i> ${DIFFICULTY_LABELS[dish.difficulty]}</span>
              ${dish.dietary.length ? `<span class="tag">${escapeHtml(dietaryLabel(dish.dietary))}</span>` : ''}
            </a>
          </li>`).join('')}
      </ul>
      <a class="ff-btn ff-btn--primary ff-btn--lg mt-4" href="recipes.php?region=${region.slug}">See recipes from ${escapeHtml(region.name.replace('The ', 'the '))}</a>`;
  }

  buttons.forEach(button => button.addEventListener('click', () => showRegion(button.dataset.region)));
  showRegion('north');
}


/* ---------- 2. Cook along -------------------------------------------- */

async function setupHomeCookAlong() {
  const container = document.getElementById('cookAlong');
  const recipe = await getRecipe(Number(container.dataset.recipeId));
  if (!recipe || !recipe.steps) return;

  document.getElementById('cookRecipeName').textContent = `Si cucina! ${recipe.title}`;
  setupCookAlong(container, recipe); // from recipe.js
}


/* ---------- 3. Postcard stories -------------------------------------- */

async function renderStories() {
  const stories = await getPosts('story').catch(() => []);   // the database is down: leave the section as it is
  if (!stories.length) return;
  const tilts = ['-2deg', '1.5deg', '-1deg'];
  document.getElementById('storyList').innerHTML = stories
    .slice(0, 3)
    .map((post, index) => postcardHtml(post, tilts[index % tilts.length])) // postcardHtml is in main.js
    .join('');
}


/* ---------- 4. Events carousel (Bootstrap) --------------------------- */

/*
 * One big photo slide for the current event, with the next two events
 * "peeking" in on the right. Each Bootstrap slide holds that whole row,
 * so the row slides as one; clicking a peek card jumps to that event.
 * The peek cards repeat events that have their own slide, so they are
 * hidden from screen readers and the Tab key (the arrows and dots do the job).
 *
 * Events come from the database (api/events.php: only events that have
 * not started). Members save or cancel a seat through
 * api/event_booking.php; guests are sent to the login page. Members can
 * also add their own event with the pop-up (api/event_create.php).
 */

/* A real photo when the event has one, the drawn placeholder otherwise */
function eventPhotoHtml(event) {
  return event.image
    ? `<img class="event-media" src="${escapeHtml(event.image)}" alt="" loading="lazy">`
    : '<div class="event-media photo-placeholder"></div>';
}

function eventSlideHtml(event) {
  const date = parseDate(event.event_date);
  const dateText = date.toLocaleDateString('en-GB', { weekday: 'long', day: 'numeric', month: 'long' });
  return `
    <article class="event-slide">
      ${eventPhotoHtml(event)}
      <div class="event-slide__content">
        <p class="event-poster__weekday">${date.toLocaleDateString('en-GB', { weekday: 'long' })}</p>
        <p class="event-poster__day">${String(date.getDate()).padStart(2, '0')}</p>
        <p class="event-poster__month">${date.toLocaleDateString('en-GB', { month: 'long' })}</p>
        ${event.title_it ? `<p class="event-poster__it">${escapeHtml(event.title_it)}</p>` : ''}
        <h3 class="event-poster__title">${escapeHtml(event.title)}</h3>
        <p><time datetime="${event.event_date}T${event.start_time}">${escapeHtml(event.location)}, ${event.start_time}</time>${event.added_by ? ` <span class="event-poster__by">&middot; added by ${escapeHtml(event.added_by)}</span>` : ''}</p>
        <div class="event-slide__actions">
          <div class="event-booking" data-event-booking="${event.id}">${eventBookingHtml(event)}</div>
          ${shareMenuHtml({ title: event.title, text: `${dateText}, ${event.location}`, path: 'index.php#eventsTitle' }, 'share-btn share-btn--poster')}
        </div>
        <p class="event-booking__status" data-event-status="${event.id}" role="status" aria-live="polite" tabindex="-1"></p>
      </div>
    </article>`;
}

/* "8 of 16 seats left". Events with no limit (capacity null) show nothing. */
function seatsHtml(event) {
  if (event.seats_left === null) return '';
  const text = event.seats_left === 0 ? 'No seats left'
    : event.seats_left === 1 ? 'Last seat left!'
    : `${event.seats_left} of ${event.capacity} seats left`;
  return `<span class="event-seats${event.seats_left <= 3 ? ' event-seats--low' : ''}"><i class="bi bi-person-fill" aria-hidden="true"></i> ${text}</span>`;
}

/* The button changes with who is looking and the event's state */
function eventBookingHtml(event) {
  const title = escapeHtml(event.title);
  let action;
  if (!('member' in document.body.dataset)) {                // guest
    action = `<a class="ff-btn ff-btn--sable ff-btn--lg" href="login.php">Log in to save a seat <i class="bi bi-arrow-right" aria-hidden="true"></i></a>`;
  } else if (event.booked_by_me) {                            // member with a seat
    action = `<span class="event-booked"><i class="bi bi-check-circle-fill" aria-hidden="true"></i> You're booked</span>
      <button type="button" class="link-button event-cancel" data-cancel-event="${event.id}" aria-label="Cancel your seat at ${title}">Cancel</button>`;
  } else if (event.seats_left === 0) {                        // full
    action = `<button type="button" class="ff-btn ff-btn--sable ff-btn--lg" disabled>Fully booked</button>`;
  } else {                                                    // member, seats free
    action = `<button type="button" class="ff-btn ff-btn--sable ff-btn--lg" data-book-event="${event.id}" aria-label="Save my seat at ${title}">Save my seat <i class="bi bi-arrow-right" aria-hidden="true"></i></button>`;
  }
  return action + seatsHtml(event);
}

function eventPeekHtml(event, index, sliver) {
  const date = parseDate(event.event_date);
  return `
    <button type="button" class="event-peek${sliver ? ' event-peek--sliver' : ''}" data-bs-target="#eventsCarousel" data-bs-slide-to="${index}" tabindex="-1" aria-hidden="true">
      ${eventPhotoHtml(event)}
      <span class="event-peek__content">
        <span class="event-peek__day">${String(date.getDate()).padStart(2, '0')}</span>
        <span class="event-peek__month">${date.toLocaleDateString('en-GB', { month: 'short' })}</span>
        <span class="event-peek__title">${escapeHtml(event.title)}</span>
      </span>
    </button>`;
}

/*
 * The carousel loops both ways (Bootstrap wrap): "Next" on the last event
 * shows the first, "Previous" on the first shows the last.
 *
 * Autoplay (WCAG 2.2.2 "Pause, Stop, Hide"): it moves on every 6 seconds,
 * but never while the pointer is over it, a control inside it has keyboard
 * focus, or it was touched in the last 10 seconds. The visible Pause / Play
 * button stops it for good. It does not start by itself when the visitor
 * prefers reduced motion. While it plays, "Event X of N" is not read out
 * (aria-live off), so screen readers are not interrupted every 6 seconds.
 */
const EVENTS_AUTOPLAY_MS = 6000;
const eventsState = {
  list: [],               // the events from api/events.php
  timer: null,
  userPaused: false,      // the Pause button (or reduced motion)
  holds: new Set(),       // 'hover', 'focus', 'touch', 'hidden': pause for now
  touchTimer: null
};

function eventsCarousel() { return document.getElementById('eventsCarousel'); }

function stopEventsAutoplay() {
  clearInterval(eventsState.timer);
  eventsState.timer = null;
}

/* (Re)start the 6-second timer if nothing is holding the carousel still */
function updateEventsAutoplay() {
  stopEventsAutoplay();
  const root = eventsCarousel();
  const playing = eventsState.list.length > 1 && !eventsState.userPaused && eventsState.holds.size === 0;
  document.getElementById('eventsStatus').setAttribute('aria-live', playing ? 'off' : 'polite');
  if (playing) {
    eventsState.timer = setInterval(() => bootstrap.Carousel.getOrCreateInstance(root).next(), EVENTS_AUTOPLAY_MS);
  }
  root.dataset.autoplay = playing ? 'on' : 'off';   // read by the tests and the CSS
}

function showPlayButton() {
  const button = document.getElementById('eventsPlay');
  button.innerHTML = eventsState.userPaused
    ? '<i class="bi bi-play-fill" aria-hidden="true"></i> <span>Play</span>'
    : '<i class="bi bi-pause-fill" aria-hidden="true"></i> <span>Pause</span>';
  button.setAttribute('aria-label', eventsState.userPaused ? 'Play the events slideshow' : 'Pause the events slideshow');
}

/* Draw every slide. activeId: the event to show first (e.g. one just added). */
function renderEvents(activeId) {
  const root = eventsCarousel();
  const list = eventsState.list;
  const count = list.length;
  const status = document.getElementById('eventsStatus');

  bootstrap.Carousel.getInstance(root)?.dispose();    // its options (wrap) depend on the count
  root.classList.toggle('event-stage--empty', count === 0);
  root.classList.toggle('event-stage--single', count === 1);

  if (!count) {
    root.querySelector('.carousel-inner').innerHTML =
      '<p class="event-empty">No upcoming events right now. Check back soon.</p>';
    root.querySelector('.carousel-indicators').innerHTML = '';
    status.textContent = '';
    updateEventsAutoplay();
    return;
  }

  const start = Math.max(0, list.findIndex(e => e.id === activeId));
  root.querySelector('.carousel-inner').innerHTML = list.map((event, i) => `
    <div class="carousel-item${i === start ? ' active' : ''}" role="group" aria-roledescription="slide" aria-label="${i + 1} of ${count}">
      <div class="event-stage__row">
        ${eventSlideHtml(event)}
        ${count > 1 ? eventPeekHtml(list[(i + 1) % count], (i + 1) % count, false) : ''}
        ${count > 2 ? eventPeekHtml(list[(i + 2) % count], (i + 2) % count, true) : ''}
      </div>
    </div>`).join('');

  root.querySelector('.carousel-indicators').innerHTML = count > 1 ? list.map((event, i) => `
    <button type="button" data-bs-target="#eventsCarousel" data-bs-slide-to="${i}"${i === start ? ' class="active" aria-current="true"' : ''}
      aria-label="Event ${i + 1}: ${escapeHtml(event.title)}"></button>`).join('') : '';

  status.textContent = `Event ${start + 1} of ${count}`;
  // One event: nothing to loop to (the arrows are hidden by .event-stage--single)
  bootstrap.Carousel.getOrCreateInstance(root, { interval: false, ride: false, wrap: count > 1, touch: count > 1, keyboard: true });
  updateEventsAutoplay();
}

async function loadEvents(activeId) {
  try {
    eventsState.list = await getEvents();              // data.js -> api/events.php
  } catch (error) {
    eventsState.list = [];
    renderEvents();
    eventsCarousel().querySelector('.carousel-inner').innerHTML =
      '<p class="event-empty">We could not load the events. Please try again later.</p>';
    return;
  }
  renderEvents(activeId);
}

async function setupEvents() {
  const root = eventsCarousel();
  if (!root || typeof bootstrap === 'undefined') return;

  // Every listener is added once; renderEvents() only replaces the slides
  root.addEventListener('slid.bs.carousel', event => {
    document.getElementById('eventsStatus').textContent = `Event ${event.to + 1} of ${eventsState.list.length}`;
    updateEventsAutoplay();   // a full 6 seconds on each event, also after a manual move
  });

  // Pause while the visitor is looking at it or using it
  const hold = (name, on) => { on ? eventsState.holds.add(name) : eventsState.holds.delete(name); updateEventsAutoplay(); };
  root.addEventListener('mouseenter', () => hold('hover', true));
  root.addEventListener('mouseleave', () => hold('hover', false));
  root.addEventListener('focusin', () => hold('focus', true));
  root.addEventListener('focusout', event => { if (!root.contains(event.relatedTarget)) hold('focus', false); });
  root.addEventListener('touchstart', () => {
    hold('touch', true);
    clearTimeout(eventsState.touchTimer);
    eventsState.touchTimer = setTimeout(() => hold('touch', false), 10000);
  }, { passive: true });
  document.addEventListener('visibilitychange', () => hold('hidden', document.hidden));

  eventsState.userPaused = prefersReducedMotion();   // main.js
  showPlayButton();
  document.getElementById('eventsPlay').addEventListener('click', () => {
    eventsState.userPaused = !eventsState.userPaused;
    showPlayButton();
    updateEventsAutoplay();
  });

  // Save my seat / Cancel (one listener for every slide)
  root.addEventListener('click', async click => {
    const button = click.target.closest('[data-book-event], [data-cancel-event]');
    if (!button) return;
    const booking = button.dataset.bookEvent ? 'book' : 'cancel';
    const id = Number(button.dataset.bookEvent || button.dataset.cancelEvent);
    const event = eventsState.list.find(e => e.id === id);
    const message = root.querySelector(`[data-event-status="${id}"]`);
    button.disabled = true;

    try {
      const result = await bookEvent(id, booking);   // data.js -> api/event_booking.php
      event.booked_by_me = result.booked;
      event.seats_left = result.seats_left;
      message.textContent = result.message;
    } catch (error) {
      // 409 says why (full, started, already booked) and sends the latest state
      if (error.data && 'booked' in error.data) {
        event.booked_by_me = error.data.booked;
        event.seats_left = error.data.seats_left;
      }
      message.innerHTML = error.status === 401
        ? 'Your session has ended. <a href="login.php">Log in again</a> to save a seat.'
        : escapeHtml(error.message);
    }

    const area = root.querySelector(`[data-event-booking="${id}"]`);
    area.innerHTML = eventBookingHtml(event);
    // Keep the keyboard in the same place: on the new button, or the message
    (area.querySelector('button:not([disabled]), a') || message).focus();
  });

  setupEventForm();
  await loadEvents();
}

/* "Add a new cooking event" pop-up (members only: includes/event-modal.php) */
function setupEventForm() {
  const form = document.getElementById('eventForm');
  if (!form) return;
  const modalElement = document.getElementById('eventModal');
  const status = document.getElementById('eventFormStatus');
  const el = form.elements;

  /* Live preview: the poster as the carousel will show it. Placeholders
     (in a lighter style) stand in until a field is filled. */
  const preview = name => form.querySelector(`[data-preview="${name}"]`);
  let photoUrl = null;
  function setPreview(name, text, placeholder) {
    preview(name).textContent = text || placeholder;
    preview(name).classList.toggle('is-placeholder', !text);
  }
  function updatePreview() {
    const date = /^\d{4}-\d{2}-\d{2}$/.test(el.event_date.value) ? parseDate(el.event_date.value) : null;
    setPreview('title', el.title.value.trim(), 'Your event title');
    setPreview('weekday', date && date.toLocaleDateString('en-GB', { weekday: 'long' }), 'Weekday');
    setPreview('day', date && String(date.getDate()).padStart(2, '0'), '--');
    setPreview('month', date && date.toLocaleDateString('en-GB', { month: 'long' }), 'Month');
    const seats = parseInt(el.capacity.value, 10);
    const seatsText = Number.isNaN(seats) ? '' : ` · ${seats} ${seats === 1 ? 'seat' : 'seats'}`;
    preview('line').textContent = `${el.location.value.trim() || 'Location'}, ${el.start_time.value || 'time'}${seatsText}`;
    preview('photo').src = photoUrl || 'assets/img/event-default.svg';
  }
  form.addEventListener('input', updatePreview);
  form.addEventListener('change', updatePreview);

  /* Description: a live "0 / 2000" counter */
  const count = form.querySelector('[data-char-count]');
  const updateCount = () => { count.textContent = el.description.value.length; };
  el.description.addEventListener('input', updateCount);

  /* Location chips. The chosen place is copied into the "location" field that
     is sent; "Other…" shows that field so the member can type the place. */
  const otherBox = document.getElementById('eventOtherBox');
  const chosenPlace = () => form.querySelector('input[name="location_choice"]:checked');
  function syncLocation() {
    const isOther = chosenPlace()?.value === 'other';
    otherBox.hidden = !isOther;
    if (!isOther && el.location.getAttribute('aria-invalid') === 'true') showFieldError(el.location, '');
  }
  form.querySelectorAll('input[name="location_choice"]').forEach(radio => radio.addEventListener('change', () => {
    el.location.value = radio.value === 'other' ? '' : radio.value;
    syncLocation();
    updatePreview();
  }));

  /* Seats: − / + stepper, 1 to 100 (same pattern as the cook-along servings) */
  const fewer = form.querySelector('[data-seats="fewer"]');
  const more = form.querySelector('[data-seats="more"]');
  const MIN_SEATS = 1, MAX_SEATS = 100;
  function syncSeats() {
    const seats = parseInt(el.capacity.value, 10);
    fewer.disabled = seats <= MIN_SEATS;
    more.disabled = seats >= MAX_SEATS;
  }
  function stepSeats(button, change) {
    const seats = parseInt(el.capacity.value, 10);
    const start = Number.isNaN(seats) ? 12 : seats;
    el.capacity.value = Math.min(MAX_SEATS, Math.max(MIN_SEATS, start + change));
    el.capacity.dispatchEvent(new Event('input', { bubbles: true }));   // re-check and update the preview
    syncSeats();
    if (button.disabled) el.capacity.focus();   // a disabled button would drop the focus
  }
  fewer.addEventListener('click', () => stepSeats(fewer, -1));
  more.addEventListener('click', () => stepSeats(more, 1));
  el.capacity.addEventListener('input', syncSeats);

  /* Photo: drop zone and preview (forms.js); the poster shows it too */
  setupDropZone(form.querySelector('.event-dropzone'), el.photo);
  setupPhotoPreview({
    input: el.photo,
    preview: document.getElementById('eventPhotoPreview'),
    image: document.getElementById('eventPhotoPreviewImg'),
    removeButton: document.getElementById('eventPhotoRemove'),
    nameElement: document.getElementById('eventPhotoName'),
    onChange: url => { photoUrl = url; updatePreview(); }
  });

  // After a reset everything shown is worked out again from the fields
  function syncAll() { syncLocation(); syncSeats(); updateCount(); updatePreview(); }
  form.addEventListener('reset', () => setTimeout(syncAll));
  syncAll();

  // Re-check the start time when the date changes ("later today" depends on both)
  el.event_date.addEventListener('change', () => {
    const time = el.start_time;
    if (time.getAttribute('aria-invalid') === 'true') showFieldError(time, getFieldError(time));
  });

  // Focus the title when the pop-up opens (Bootstrap returns focus to the
  // "Add a cooking event" button when it closes)
  modalElement.addEventListener('shown.bs.modal', () => el.title.focus());

  // Start each visit with a clean form
  modalElement.addEventListener('hidden.bs.modal', () => {
    if (!form.dataset.sending) { form.reset(); clearFormErrors(form); status.textContent = ''; }
  });

  // The server names the field "location"; while a chip is chosen that field
  // is hidden, so its message goes on the chips instead
  const fieldFor = name => {
    if (name === 'location' && otherBox.hidden) return form.querySelector('input[name="location_choice"]');
    return el[name] instanceof RadioNodeList ? el[name][0] : el[name];
  };

  setupValidatedForm(form, async (validForm, event) => {
    event.preventDefault();
    const button = validForm.querySelector('[type="submit"]');
    button.disabled = true;
    validForm.dataset.sending = '1';
    status.textContent = 'Saving your event…';

    let result;
    try {
      result = await createEvent(new FormData(validForm));   // data.js -> api/event_create.php
    } catch (error) {
      button.disabled = false;
      delete validForm.dataset.sending;
      const errors = (error.data && error.data.errors) || {};
      const wrong = Object.keys(errors).map(name => [fieldFor(name), errors[name]]).filter(([field]) => field);
      if (wrong.length) {
        status.textContent = '';
        wrong.forEach(([field, message]) => showFieldError(field, message));
        // Focus the first wrong field in the order they appear on screen
        wrong.map(([field]) => field).sort((a, b) => a.compareDocumentPosition(b) & Node.DOCUMENT_POSITION_FOLLOWING ? -1 : 1)[0].focus();
      } else {
        status.innerHTML = error.status === 401
          ? 'Your session has ended. <a href="login.php">Log in again</a> to add an event.'
          : escapeHtml(error.message);
      }
      return;
    }

    button.disabled = false;
    delete validForm.dataset.sending;
    bootstrap.Modal.getOrCreateInstance(modalElement).hide();   // the hidden event resets the form
    const message = document.getElementById('eventsMessage');
    message.innerHTML = `<i class="bi bi-check-circle-fill" aria-hidden="true"></i> Your event is live: <strong>${escapeHtml(result.event.title)}</strong>. Other members can now save a seat.`;
    await loadEvents(result.event.id);                       // sorted by date, opened on the new event
  });
}


/* ---------- 5. Mission counters -------------------------------------- */
/* Live totals from data.js, then a count-up from 0 when they come into view */
async function setupMissionStats() {
  const [allRecipes, allPosts] = await Promise.all([getRecipes(), getPosts().catch(() => null)]);
  const totals = { recipes: allRecipes.length, posts: allPosts ? allPosts.length : 0 };
  const counters = document.querySelectorAll('[data-count]');
  counters.forEach(el => {
    if (el.dataset.stat) el.dataset.count = totals[el.dataset.stat];
    el.textContent = el.dataset.count + (el.dataset.suffix || '');
  });

  if (!('IntersectionObserver' in window) || prefersReducedMotion()) return;
  const countUp = el => {
    const target = Number(el.dataset.count);
    const start = performance.now();
    const tick = now => {
      const progress = Math.min((now - start) / 1400, 1);
      const eased = 1 - Math.pow(1 - progress, 3);
      el.textContent = Math.round(target * eased) + (progress === 1 ? el.dataset.suffix || '' : '');
      if (progress < 1) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  };
  const observer = new IntersectionObserver(entries => entries.forEach(entry => {
    if (!entry.isIntersecting) return;
    countUp(entry.target);
    observer.unobserve(entry.target);
  }), { threshold: 0.6 });
  counters.forEach(el => observer.observe(el));
}


/* ---------- 6. Featured recipes carousel ----------------------------- */
/* Bootstrap's carousel (bootstrap.bundle.js) handles sliding, swiping,
   keyboard arrows and the active tab; we only write the slides. */

const SPOTLIGHT_BADGE = `
  <svg class="spotlight__badge" viewBox="0 0 200 200" aria-hidden="true" focusable="false">
    <defs><path id="badgeRing" d="M100,100 m-72,0 a72,72 0 1,1 144,0 a72,72 0 1,1 -144,0"/></defs>
    <circle cx="100" cy="100" r="96" fill="#F2C84B"/>
    <text><textPath href="#badgeRing">RICETTA DELLA SETTIMANA &#8226; RECIPE OF THE WEEK &#8226;</textPath></text>
    <path d="M100,72 l8,17 19,2 -14,13 4,19 -17,-10 -17,10 4,-19 -14,-13 19,-2 Z" fill="#B23E10"/>
  </svg>`;

/* The dish: a cut-out photo that turns slowly, with shadows that stay still.
   A recipe without a cut-out yet shows an empty plate with its region icon. */
function spotlightDishHtml(recipe, isFirst) {
  const shadows = `
    <span class="spotlight__shadow spotlight__shadow--ambient" aria-hidden="true"></span>
    <span class="spotlight__shadow spotlight__shadow--contact" aria-hidden="true"></span>`;
  if (recipe.cutout_image) {
    return `
      <div class="spotlight__dish">${shadows}
        <img class="spotlight__food" src="${escapeHtml(recipe.cutout_image)}" alt="${escapeHtml(recipe.image_alt)}"
             width="640" height="640" ${isFirst ? 'fetchpriority="high"' : 'loading="lazy"'}>
      </div>`;
  }
  return `
    <div class="spotlight__dish">${shadows}
      <div class="spotlight__plate" role="img" aria-label="${escapeHtml(recipe.image_alt)}">${regionIcon(recipe.region, 72)}</div>
    </div>`;
}

function spotlightSlideHtml(recipe, index, total) {
  const isFirst = index === 0;
  return `
    <div class="carousel-item${isFirst ? ' active' : ''}" role="group" aria-roledescription="slide" aria-label="${index + 1} of ${total}">
      <div class="row g-4 g-lg-5 align-items-center">
        <div class="col-lg-5 d-flex justify-content-center">
          <div class="spotlight__art">
            ${isFirst ? SPOTLIGHT_BADGE : ''}
            ${spotlightDishHtml(recipe, isFirst)}
          </div>
        </div>
        <div class="col-lg-7">
          <p class="eyebrow eyebrow--sable"><i class="bi bi-star-fill" aria-hidden="true"></i> ${isFirst ? 'Recipe of the week' : 'Featured recipe'}</p>
          <p class="spotlight__region">${regionIcon(recipe.region, 18)} ${REGION_LABELS[recipe.region]} &middot; ${COURSE_LABELS[recipe.course]}</p>
          <h3 class="spotlight__title">${escapeHtml(recipe.title)}</h3>
          <p class="ff-italian ff-italian--lg ff-italian--sable">${escapeHtml(recipe.title_en)}</p>
          <p class="spotlight__desc">${escapeHtml(recipe.description)}</p>
          <ul class="spotlight__chips">
            <li><i class="bi bi-clock" aria-hidden="true"></i> ${escapeHtml(recipeTimeLabel(recipe))}</li>
            <li><i class="bi bi-bar-chart" aria-hidden="true"></i> ${DIFFICULTY_LABELS[recipe.difficulty]}</li>
            <li><i class="bi bi-people" aria-hidden="true"></i> Serves ${recipe.base_servings}</li>
            <li><i class="bi bi-list-check" aria-hidden="true"></i> ${recipe.ingredients.length} ingredients</li>
          </ul>
          <div class="d-flex flex-wrap gap-3 mt-4">
            <a class="ff-btn ff-btn--sable ff-btn--lg" href="recipe.php?id=${recipe.id}"><i class="bi bi-fire" aria-hidden="true"></i> Cook this recipe</a>
            <a class="ff-btn ff-btn--outline-light ff-btn--lg" href="recipes.php"><i class="bi bi-grid" aria-hidden="true"></i> More recipes</a>
          </div>
        </div>
      </div>
    </div>`;
}

async function renderSpotlight() {
  const featured = await getFeaturedRecipes();
  const slides = document.getElementById('spotlightSlides');
  const tabs = document.getElementById('spotlightTabs');
  if (!slides || !tabs || !featured.length) return;

  slides.innerHTML = featured.map((recipe, i) => spotlightSlideHtml(recipe, i, featured.length)).join('');

  // Bootstrap moves the "active" class and aria-current between these tabs
  tabs.innerHTML = featured.map((recipe, i) => `
    <button type="button" data-bs-target="#spotlightCarousel" data-bs-slide-to="${i}"${i === 0 ? ' class="active" aria-current="true"' : ''}>
      <span class="spotlight__tab-icon">${regionIcon(recipe.region, 18)}</span>
      <span><strong>${escapeHtml(recipe.title)}</strong> <span class="spotlight__tab-en">${escapeHtml(recipe.title_en)}</span></span>
    </button>`).join('');

  // Start the carousel now. Bootstrap only listens for swipes once it exists,
  // so without this a phone swipe did nothing until a tab had been clicked.
  if (typeof bootstrap !== 'undefined') {
    bootstrap.Carousel.getOrCreateInstance(document.getElementById('spotlightCarousel'),
      { interval: false, ride: false, wrap: true, touch: true, keyboard: true });
  }
}


/* ---------- 7. Latest recipes ---------------------------------------- */
/* The four newest recipes, by recipes.created_at (api/recipes.php) */
async function renderLatestRecipes() {
  // Newest first by created_at (the id breaks a tie)
  const latest = (await getRecipes()).slice()
    .sort((a, b) => b.created_at.localeCompare(a.created_at) || b.id - a.id).slice(0, 4);
  document.getElementById('latestRecipes').innerHTML = latest.map((recipe, index) => `
    <li class="latest-item" data-reveal style="--delay: ${index * 0.1}s">
      <span class="latest-item__badge"><i class="bi bi-stars" aria-hidden="true"></i> New</span>
      ${recipeCardHtml(recipe)}
    </li>`).join('');
  observeReveals(document.getElementById('latestRecipes'));
}


/* ---------- 8. Culinary trends carousel ------------------------------ */
/* Photo cards, 3 per slide on large screens, 2 on tablets, 1 on phones */

function trendCardHtml(item, index) {
  const photo = item.image
    ? `<img src="${escapeHtml(item.image)}" alt="${escapeHtml(item.image_alt)}" loading="lazy">`
    : `<div class="photo-placeholder" role="img" aria-label="${escapeHtml(item.image_alt)}"></div>`;
  return `
    <li>
      <article class="trend-card">
        <div class="trend-card__media">
          ${photo}
          <span class="trend-card__tag"><i class="bi ${escapeHtml(item.icon || 'bi-fire')}" aria-hidden="true"></i> ${escapeHtml(item.tag)}</span>
          <time class="trend-card__stamp" datetime="${item.published_on}">${formatDate(item.published_on)}</time>
        </div>
        <div class="trend-card__body">
          <p class="trend-card__kicker">Trend ${String(index + 1).padStart(2, '0')}</p>
          <h3 class="trend-card__title"><a class="stretched-link" href="community.php">${escapeHtml(item.title)}</a></h3>
          <p class="trend-card__text">${escapeHtml(item.summary)}</p>
          <span class="trend-card__more" aria-hidden="true">Talk about it <i class="bi bi-arrow-right"></i></span>
        </div>
      </article>
    </li>`;
}

async function renderTrends() {
  setupGroupedCarousel({                             // from main.js
    root: document.getElementById('trendsCarousel'),
    items: await getNews(),
    renderItem: trendCardHtml,
    itemName: 'trends',
    statusEl: document.getElementById('trendsStatus')
  });
}


/* ---------- Scroll reveal -------------------------------------------- */
/* Elements with data-reveal fade and rise in when they scroll into view.
   They are only hidden once this runs (html.js-reveal), so without
   JavaScript or with "reduce motion" on, everything is simply shown. */
function prefersReducedMotion() {
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
}

let revealObserver = null;
function observeReveals(scope = document) {
  if (!revealObserver) return;
  scope.querySelectorAll('[data-reveal]:not(.is-revealed)').forEach(el => revealObserver.observe(el));
}

function setupReveal() {
  if (!('IntersectionObserver' in window) || prefersReducedMotion()) return;
  document.documentElement.classList.add('js-reveal');
  revealObserver = new IntersectionObserver(entries => entries.forEach(entry => {
    if (!entry.isIntersecting) return;
    entry.target.classList.add('is-revealed');
    revealObserver.unobserve(entry.target);
  }), { threshold: 0.15, rootMargin: '0px 0px -40px 0px' });
  observeReveals();
}


/* ---------- Hero typewriter line ------------------------------------- */
/* Types the Italian line one letter at a time. Without JavaScript, or with
   "reduce motion" on, the full line simply stays as written in the HTML. */
function typeHeroLine() {
  const el = document.getElementById('heroTyped');
  if (!el || prefersReducedMotion()) return;
  const text = el.textContent;
  el.textContent = '';
  let i = 0;
  const typeNext = () => {
    el.textContent = text.slice(0, ++i);
    if (i < text.length) setTimeout(typeNext, text[i - 1] === ',' ? 260 : 70 + Math.random() * 50);
  };
  setTimeout(typeNext, 500);
}


/* ---------- Start ----------------------------------------------------- */
document.addEventListener('DOMContentLoaded', () => {
  setupReveal();
  typeHeroLine();
  setupMissionStats();
  renderSpotlight();
  renderLatestRecipes();
  renderTrends();
  setupRegionMap();
  setupHomeCookAlong();
  renderStories();
  setupEvents();
});
