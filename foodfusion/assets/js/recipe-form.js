/* =====================================================================
   recipe-form.js: the "Add your recipe" pop-up on recipes.php (stage 9b).
   includes/recipe-modal.php has the form; api/recipe_create.php saves it.

   1. Smart ingredient lines: each line is read as amount / unit /
      ingredient / preparation / note while the member types, with the
      converted amount underneath (400 g -> 14.1 oz) and a "Try it: 2 · 4 · 8
      servings" switch. The rules are the same as parse_ingredient_line()
      in includes/recipe-lines.php, and the unit words and factors come
      from that file too (data-unit-table on the form), so what the member
      sees here is what the server saves.
   2. Method steps: "(18 min)" at the end of a line is the step's time.
   3. Live preview of the recipe card, the photo drop zone, the servings
      stepper and the "share it too" box.
   4. Sending: every rule is checked here first, then again by PHP; the
      server's messages go under the same fields. On success the member
      lands on their new recipe page.
   ===================================================================== */

'use strict';

/* ---------- 1. Reading one ingredient line ---------------------------- */

const VULGAR_FRACTIONS = { '¼': 0.25, '½': 0.5, '¾': 0.75, '⅓': 1 / 3, '⅔': 2 / 3, '⅛': 0.125, '⅜': 0.375, '⅝': 0.625, '⅞': 0.875 };
const textLength = text => [...text].length;   // characters, like PHP's mb_strlen
const capitaliseFirst = text => text.charAt(0).toUpperCase() + text.slice(1);

/* Same result shape as parse_ingredient_line() in PHP:
   { kind: 'amount'|'note'|'unread', qty, unit, name, preparation, note, error } */
function parseIngredientLine(raw, table) {
  let line = raw.replace(/\s+/gu, ' ').trim().replace(/^[-•*]\s*/u, '');
  let result = { kind: 'unread', qty: null, unit: '', name: '', preparation: null, note: null, error: null };

  if (textLength(line) > table.max.line) {
    result.error = `is too long (up to ${table.max.line} characters)`;
    return result;
  }

  // 1. The amount: 2, 1.5, 1,5, 1/2, 1 1/2, ½, 1½, 1 ½
  let rest = line;
  let qty = null;
  let m;
  if ((m = rest.match(/^(\d+) (\d+)\/(\d+)(?=\s|\p{L}|$)/u)) && Number(m[3]) > 0) {
    qty = Number(m[1]) + Number(m[2]) / Number(m[3]);
  } else if ((m = rest.match(/^(\d+)\/(\d+)(?=\s|\p{L}|$)/u)) && Number(m[2]) > 0) {
    qty = Number(m[1]) / Number(m[2]);
  } else if ((m = rest.match(/^(\d+(?:[.,]\d+)?)? ?([¼½¾⅓⅔⅛⅜⅝⅞])?(?=\s|\p{L}|$)/u)) && m[0] !== '') {
    qty = Number((m[1] || '0').replace(',', '.')) + (m[2] ? VULGAR_FRACTIONS[m[2]] : 0);
  }
  if (qty !== null) rest = rest.slice(m[0].length).trimStart();

  // 2. The unit (then an optional "of")
  let unit = '';
  if (qty !== null && (m = rest.match(/^(\p{L}+)\.?(?=\s|$)/u)) && Object.hasOwn(table.words, m[1].toLowerCase())) {
    const [stored, factor] = table.words[m[1].toLowerCase()];
    unit = stored;
    qty *= factor;
    rest = rest.slice(m[0].length).trimStart().replace(/^of\s+/iu, '');
  }

  // 3. A note at the end: "to taste", "for frying"
  let note = null;
  const notes = new RegExp(`^(.*?)(?:\\s*,\\s*|\\s+)\\(?(${table.notes.join('|')})\\)?\\.?$`, 'iu');
  if ((m = rest.match(notes)) && m[1].trim() !== '') {
    note = capitaliseFirst(m[2].toLowerCase());
    rest = m[1].trim();
  }

  // 4. Ingredient and preparation: "eggs, beaten"
  const comma = rest.indexOf(',');
  const parts = comma === -1 ? [rest.trim()] : [rest.slice(0, comma).trim(), rest.slice(comma + 1).trim()];
  const name = parts[0].replace(/[ .;:]+$/u, '');
  const preparation = parts[1] ? parts[1].replace(/[ .;:]+$/u, '') : null;

  if (qty !== null && qty > 0 && name !== '') {
    if (qty > table.max.amount) {
      result.error = 'has an amount that is too big';
      return result;
    }
    result = { kind: 'amount', qty, unit, name, preparation, note, error: null };
  } else if (qty === null && note !== null && name !== '') {
    result = { kind: 'note', qty: null, unit: '', name, preparation, note, error: null };
  } else {
    // Kept as written; "A handful of basil" keeps "A handful" as its note
    const lineComma = line.indexOf(',');
    let keptName = (lineComma === -1 ? line : line.slice(0, lineComma)).trim();
    const keptPrep = lineComma === -1 ? '' : line.slice(lineComma + 1).trim();
    let keptNote = null;
    if (!/\d/u.test(keptName) && (m = keptName.match(/^(.{1,30}?) of (.+)$/iu)) && m[1].split(' ').length <= 3) {
      keptNote = capitaliseFirst(m[1]);
      keptName = m[2];
    }
    result = { kind: 'unread', qty: null, unit: '', name: keptName, preparation: keptPrep || null, note: keptNote, error: null };
  }

  result.name = capitaliseFirst(result.name);
  ['name', 'preparation', 'note'].forEach(part => {
    if (result[part] !== null && textLength(result[part]) > table.max[part]) {
      result.error = `has a ${part} that is too long (up to ${table.max[part]} characters)`;
    }
  });
  return result;
}

/* Metric and US amounts for the whole recipe, as convert_units() in PHP */
function convertUnits(qty, unit, table) {
  const same = { qty, unit };
  switch (unit) {
    case 'g':   return { metric: same, us: { qty: qty / table.grams_per_oz, unit: 'oz' } };
    case 'oz':  return { metric: { qty: qty * table.grams_per_oz, unit: 'g' }, us: same };
    case 'cup': return { metric: { qty: qty * table.ml_per.cup, unit: 'ml' }, us: same };
    case 'ml': {
      const usUnit = qty >= table.ml_per.cup / 4 ? 'cup' : (qty >= table.ml_per.tbsp ? 'tbsp' : 'tsp');
      return { metric: same, us: { qty: qty / table.ml_per[usUnit], unit: usUnit } };
    }
    default:    return { metric: same, us: same };
  }
}

/* One method step, as parse_step_line() in PHP: { text, minutes, error } */
function parseStepLine(raw) {
  let text = raw.replace(/\s+/gu, ' ').trim().replace(/^\d{1,2}[.)]\s+/u, '');
  let minutes = null;
  const m = text.match(/^(.*?)\s*\((?:(\d+)\s*(?:h|hr|hrs|hour|hours))?\s*(?:(\d+)\s*(?:m|min|mins|minute|minutes))?\)\.?$/iu);
  if (m && (m[2] || m[3])) {
    minutes = Number(m[2] || 0) * 60 + Number(m[3] || 0);
    text = m[1];
  }
  let error = null;
  if (text === '') error = 'has no instruction';
  else if (textLength(text) > 1000) error = 'is too long (up to 1,000 characters)';
  else if (minutes !== null && (minutes < 1 || minutes > 1440)) error = 'has a time that is not between 1 minute and 24 hours';
  return { text, minutes, error };
}

const textLines = text => text.split(/\r\n|\r|\n/).map(line => line.trim()).filter(Boolean);

/* Every ingredient line read, plus the first problem (or null) */
function readIngredients(text, table) {
  const items = textLines(text).map(line => ({ line, ...parseIngredientLine(line, table) }));
  let problem = null;
  if (items.length === 0 || items.length > 40) problem = 'List the ingredients, one per line (1 to 40).';
  const seen = new Map();
  items.forEach((item, i) => {
    if (problem) return;
    if (item.error) { problem = `Line ${i + 1} ${item.error}.`; return; }
    const key = item.name.toLowerCase();
    if (seen.has(key)) { problem = `Line ${i + 1}: ${item.name} is already on line ${seen.get(key)}. Put it on one line, e.g. "4 tbsp ${key}, divided".`; return; }
    seen.set(key, i + 1);
  });
  return { items, problem };
}

function readSteps(text) {
  const steps = textLines(text).map(parseStepLine);
  let problem = null;
  if (steps.length === 0 || steps.length > 30) problem = 'Write the method, one step per line (1 to 30 steps).';
  else {
    const bad = steps.findIndex(step => step.error);
    if (bad !== -1) problem = `Step ${bad + 1} ${steps[bad].error}.`;
  }
  return { steps, problem };
}


/* ---------- 2. The pop-up ---------------------------------------------- */

function setupRecipeForm() {
  const form = document.getElementById('recipeForm');
  if (!form) return;
  const table = JSON.parse(form.dataset.unitTable);
  const modalElement = document.getElementById('recipeModal');
  const status = document.getElementById('recipeFormStatus');
  const el = form.elements;
  const checked = name => form.querySelector(`input[name="${name}"]:checked`);
  const servings = () => {
    const value = parseInt(el.base_servings.value, 10);
    return value >= 1 && value <= 12 ? value : 4;
  };

  /* Live preview of the card (placeholders in a lighter style until filled) */
  const preview = name => form.querySelector(`[data-preview="${name}"]`);
  let photoUrl = null;
  function setPreview(name, text, placeholder) {
    preview(name).textContent = text || placeholder;
    preview(name).classList.toggle('is-placeholder', !text);
  }
  function updatePreview() {
    setPreview('title', el.title.value.trim(), 'Italian name');
    setPreview('title_en', el.title_en.value.trim(), 'English name');
    const region = checked('region');
    const course = checked('course');
    preview('region').innerHTML = region || course
      ? `${region ? regionIcon(region.value, 18) + ' ' + REGION_LABELS[region.value] : 'Region'} &middot; ${course ? COURSE_LABELS[course.value] : 'Course'}`
      : 'Region &middot; Course';
    preview('region').classList.toggle('is-placeholder', !(region && course));
    const minutes = (parseInt(el.time_hours.value, 10) || 0) * 60 + (parseInt(el.time_mins.value, 10) || 0);
    const note = el.time_note.value.trim();
    setPreview('time', minutes > 0 ? formatMinutes(minutes) + (note ? `, ${note}` : '') : '', 'Time');
    const level = checked('difficulty');
    setPreview('difficulty', level ? DIFFICULTY_LABELS[level.value] : '', 'Difficulty');
    preview('serves').textContent = `Serves ${servings()}`;
    preview('diets').innerHTML = [...form.querySelectorAll('input[name="dietary[]"]:checked')]
      .map(box => `<span class="tag">${DIETARY_LABELS[box.value]}</span>`).join('');
    preview('photo').src = photoUrl || 'assets/img/recipe-default.svg';
  }

  /* Description counter */
  const count = form.querySelector('[data-char-count="description"]');
  const updateCount = () => { count.textContent = textLength(el.description.value); };

  /* Serves: − / + stepper, 1 to 12 (as the cook-along) */
  const fewer = form.querySelector('[data-serves="fewer"]');
  const more = form.querySelector('[data-serves="more"]');
  function syncServes() {
    const value = parseInt(el.base_servings.value, 10);
    fewer.disabled = value <= 1;
    more.disabled = value >= 12;
  }
  function stepServes(button, change) {
    const value = parseInt(el.base_servings.value, 10);
    el.base_servings.value = Math.min(12, Math.max(1, (Number.isNaN(value) ? 4 : value) + change));
    el.base_servings.dispatchEvent(new Event('input', { bubbles: true }));
    syncServes();
    if (button.disabled) el.base_servings.focus();
  }
  fewer.addEventListener('click', () => stepServes(fewer, -1));
  more.addEventListener('click', () => stepServes(more, 1));

  /* Smart ingredient lines */
  const linesBox = document.getElementById('smartLines');
  const linesList = document.getElementById('smartLinesList');
  const linesNote = document.getElementById('smartLinesNote');
  let tryServings = null;   // null = as written; 2, 4 or 8 = "Try it"

  // The amount the recipe page will show: saved per serving with 2 decimals, then multiplied
  function pageAmount(side, times) {
    const perServing = Math.max(0.01, Math.round((side.qty / servings()) * 100) / 100);
    return formatAmount(perServing * times, side.unit);
  }
  const SYSTEM = { g: 'metric', ml: 'metric', oz: 'us', cup: 'us' };

  function lineHtml(item) {
    const part = (label, text, cls) => text ? `<span class="smart-line__part smart-line__part--${cls}"><span class="visually-hidden">${label}: </span>${escapeHtml(text)}</span>` : '';
    if (item.error) {
      return `<li class="smart-line smart-line--error"><span class="smart-line__text">${escapeHtml(item.line)}</span>
        <span class="smart-line__flag"><i class="bi bi-exclamation-triangle" aria-hidden="true"></i> This line ${escapeHtml(item.error)}</span></li>`;
    }
    let amount = '';
    let converted = '';
    if (item.kind === 'amount') {
      const sides = convertUnits(item.qty, item.unit, table);
      const times = tryServings || servings();
      const typed = SYSTEM[item.unit] === 'us' ? 'us' : 'metric';
      const other = typed === 'us' ? 'metric' : 'us';
      amount = pageAmount(sides[typed], times);
      converted = SYSTEM[item.unit]
        ? `${escapeHtml(amount)} <i class="bi bi-arrow-right" aria-hidden="true"></i><span class="visually-hidden"> is </span> ${escapeHtml(pageAmount(sides[other], times))}`
        : `Same in Metric and US`;
    }
    const flag = item.kind === 'amount' ? ''
      : item.kind === 'note'
        ? `<span class="smart-line__flag smart-line__flag--fixed"><i class="bi bi-dash-circle" aria-hidden="true"></i> No amount, so it doesn't scale</span>`
        : `<span class="smart-line__flag smart-line__flag--unread"><i class="bi bi-info-circle" aria-hidden="true"></i> Kept as written. Won't scale</span>`;
    return `
      <li class="smart-line smart-line--${item.kind}">
        <span class="smart-line__parts">
          ${part('Amount', amount, 'amount')}
          ${part('Ingredient', item.name, 'name')}
          ${part('Preparation', item.preparation, 'prep')}
          ${part('Note', item.note, 'note')}
        </span>
        ${converted ? `<span class="smart-line__converted">${converted}</span>` : ''}
        ${flag}
      </li>`;
  }

  function updateLines() {
    const { items, problem } = readIngredients(el.ingredients.value, table);
    linesBox.hidden = items.length === 0;
    linesList.innerHTML = items.map(lineHtml).join('');
    const scaling = items.filter(item => item.kind === 'amount').length;
    linesNote.textContent = items.length === 0 ? ''
      : tryServings
        ? `Shown for ${tryServings} servings, as the servings scaler will on your recipe page.`
        : `${scaling} of ${items.length} ${items.length === 1 ? 'line scales' : 'lines scale'} with the servings scaler.` + (problem && !items.some(i => i.error) ? ` ${problem}` : '');
    form.querySelectorAll('[data-try]').forEach(button => {
      button.setAttribute('aria-pressed', String(Number(button.dataset.try) === tryServings));
    });
  }
  form.querySelectorAll('[data-try]').forEach(button => button.addEventListener('click', () => {
    const value = Number(button.dataset.try);
    tryServings = tryServings === value ? null : value;   // press again to go back to the recipe's own servings
    updateLines();
  }));

  /* Steps counter: "5 steps, 2 with a time" */
  const stepsCount = document.getElementById('recipeStepsCount');
  function updateSteps() {
    const steps = textLines(el.steps.value).map(parseStepLine);
    const timed = steps.filter(step => step.minutes !== null).length;
    stepsCount.textContent = `${steps.length} ${steps.length === 1 ? 'step' : 'steps'}` + (timed ? `, ${timed} with a time` : '');
  }

  /* "Also share it": the box for the post's text appears when ticked */
  const shareBox = document.getElementById('recipeShareBox');
  const syncShare = () => { shareBox.hidden = !el.share.checked; };
  el.share.addEventListener('change', syncShare);

  form.addEventListener('input', event => {
    updatePreview();
    if (event.target === el.description) updateCount();
    if (event.target === el.ingredients || event.target === el.base_servings) updateLines();
    if (event.target === el.steps) updateSteps();
    if (event.target === el.base_servings) syncServes();
  });
  form.addEventListener('change', updatePreview);

  /* Photo: drop zone and preview (forms.js); the card shows it too */
  setupDropZone(form.querySelector('.event-dropzone'), el.photo);
  setupPhotoPreview({
    input: el.photo,
    preview: document.getElementById('recipePhotoPreview'),
    image: document.getElementById('recipePhotoPreviewImg'),
    removeButton: document.getElementById('recipePhotoRemove'),
    nameElement: document.getElementById('recipePhotoName'),
    onChange: url => { photoUrl = url; updatePreview(); }
  });

  function syncAll() { tryServings = null; syncServes(); syncShare(); updateCount(); updateLines(); updateSteps(); updatePreview(); }
  form.addEventListener('reset', () => setTimeout(syncAll));
  syncAll();

  // Start at the first field, so the pop-up opens at the top of the form
  modalElement.addEventListener('shown.bs.modal', () => el.photo.focus());
  modalElement.addEventListener('hidden.bs.modal', () => {
    if (!form.dataset.sending) { form.reset(); clearFormErrors(form); status.textContent = ''; }
  });

  // The server names a field; radio and checkbox groups show the message on their first box
  const fieldFor = name => {
    if (name === 'dietary') return document.getElementById('recipeDietary');
    const field = el[name];
    return field instanceof RadioNodeList ? field[0] : field;
  };
  function showErrors(errors) {
    const wrong = Object.keys(errors).map(name => [fieldFor(name), errors[name]]).filter(([field]) => field);
    wrong.forEach(([field, message]) => showFieldError(field, message));
    if (wrong.length) {
      wrong.map(([field]) => field).sort((a, b) => a.compareDocumentPosition(b) & Node.DOCUMENT_POSITION_FOLLOWING ? -1 : 1)[0].focus();
    }
    return wrong.length;
  }

  // The rules the HTML attributes can't describe (forms.js runs fieldCheck
  // after its own checks): the total time, the ingredient lines, the steps
  el.time_mins.fieldCheck = () => {
    const hours = el.time_hours.value.trim() === '' ? 0 : Number(el.time_hours.value);
    const mins = el.time_mins.value.trim() === '' ? 0 : Number(el.time_mins.value);
    return hours * 60 + mins >= 1 ? '' : 'Enter the total time: at least 1 minute in all.';
  };
  el.ingredients.fieldCheck = () => readIngredients(el.ingredients.value, table).problem;
  el.steps.fieldCheck = () => readSteps(el.steps.value).problem;
  // Changing the hours re-checks the minutes, where the time's message is shown
  el.time_hours.addEventListener('input', () => {
    if (el.time_mins.getAttribute('aria-invalid') === 'true') showFieldError(el.time_mins, getFieldError(el.time_mins));
  });

  setupValidatedForm(form, async (validForm, event) => {
    event.preventDefault();

    const button = validForm.querySelector('[type="submit"]');
    button.disabled = true;
    validForm.dataset.sending = '1';
    status.textContent = 'Saving your recipe…';

    let result;
    try {
      result = await createRecipe(new FormData(validForm));   // data.js -> api/recipe_create.php
    } catch (error) {
      button.disabled = false;
      delete validForm.dataset.sending;
      const errors = (error.data && error.data.errors) || {};
      if (showErrors(errors)) {
        status.textContent = 'Please check the highlighted fields.';
      } else {
        status.innerHTML = error.status === 401
          ? 'Your session has ended. <a href="login.php">Log in again</a> to add your recipe.'
          : escapeHtml(error.message);
      }
      return;
    }
    status.textContent = result.message;
    window.location.href = result.url;   // the new recipe page; it says "Your recipe is in the collection"
  });
}

document.addEventListener('DOMContentLoaded', setupRecipeForm);
