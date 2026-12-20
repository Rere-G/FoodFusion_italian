<?php
/*
 * Smart ingredient lines and method steps for members' recipes (stage 9b).
 *
 * A member types ingredients the way they would write them down:
 *   "400 g spaghetti"   "2 eggs, beaten"   "1½ cups stock"   "Salt to taste"
 * parse_ingredient_line() splits a line into amount, unit, ingredient,
 * preparation (after the comma) and note ("to taste", "for frying").
 * convert_units() then works out the Metric and the US amount, so the
 * servings scaler and the Metric / US switch on the recipe page work on
 * members' recipes too.
 *
 * The same rules run in the browser for the live check in the pop-up
 * (assets/js/recipe-form.js). RECIPE_UNIT_TABLE is the ONE table of unit
 * words and factors: includes/recipe-modal.php prints it into the page for
 * the browser, so both sides always convert with the same numbers.
 *
 * A line the parser can't read is never refused: it is kept as written,
 * with no amount, and marked "won't scale".
 */

const RECIPE_UNIT_TABLE = [
    // A word the member may type => [the unit we store, how many of it one of the word is]
    'words' => [
        'g' => ['g', 1], 'gr' => ['g', 1], 'gram' => ['g', 1], 'grams' => ['g', 1], 'gramme' => ['g', 1], 'grammes' => ['g', 1],
        'kg' => ['g', 1000], 'kilo' => ['g', 1000], 'kilos' => ['g', 1000], 'kilogram' => ['g', 1000], 'kilograms' => ['g', 1000],
        'ml' => ['ml', 1], 'millilitre' => ['ml', 1], 'millilitres' => ['ml', 1], 'milliliter' => ['ml', 1], 'milliliters' => ['ml', 1],
        'cl' => ['ml', 10], 'dl' => ['ml', 100],
        'l' => ['ml', 1000], 'litre' => ['ml', 1000], 'litres' => ['ml', 1000], 'liter' => ['ml', 1000], 'liters' => ['ml', 1000],
        'oz' => ['oz', 1], 'ounce' => ['oz', 1], 'ounces' => ['oz', 1],
        'lb' => ['oz', 16], 'lbs' => ['oz', 16], 'pound' => ['oz', 16], 'pounds' => ['oz', 16],
        'cup' => ['cup', 1], 'cups' => ['cup', 1],
        'tbsp' => ['tbsp', 1], 'tbs' => ['tbsp', 1], 'tablespoon' => ['tbsp', 1], 'tablespoons' => ['tbsp', 1],
        'tsp' => ['tsp', 1], 'teaspoon' => ['tsp', 1], 'teaspoons' => ['tsp', 1],
        'pinch' => ['pinch', 1], 'pinches' => ['pinch', 1],
    ],
    // Converting between the two systems
    'grams_per_oz' => 28.3495,
    'ml_per' => ['cup' => 236.588, 'tbsp' => 14.787, 'tsp' => 4.929],
    // Notes that end a line; the line then has no amount that scales
    'notes' => ['to taste', 'for frying', 'for serving', 'to serve', 'for dusting', 'for greasing', 'to garnish', 'for garnish', 'optional'],
    // Column sizes in recipe_ingredients and ingredients
    'max' => ['line' => 150, 'name' => 80, 'preparation' => 60, 'note' => 60, 'amount' => 10000],
];

const RECIPE_MAX_INGREDIENTS = 40;
const RECIPE_MAX_STEPS = 30;
const RECIPE_MAX_STEP_LENGTH = 1000;

/* "salt" -> "Salt" (the ingredients table uses a capital first letter) */
function capitalise_first(string $text): string
{
    return mb_strtoupper(mb_substr($text, 0, 1)) . mb_substr($text, 1);
}

/*
 * One ingredient line. Returns
 *   ['kind' => 'amount'|'note'|'unread', 'qty' => float|null, 'unit' => 'g'|'ml'|'oz'|'cup'|'tbsp'|'tsp'|'pinch'|'',
 *    'name' => ..., 'preparation' => ?string, 'note' => ?string, 'error' => ?string]
 * kind 'amount': scales with the servings; 'note': "to taste" and the like;
 * 'unread': no amount we could read, kept as written.
 */
function parse_ingredient_line(string $line): array
{
    $table = RECIPE_UNIT_TABLE;
    $line = trim(preg_replace('/\s+/u', ' ', $line));
    $line = preg_replace('/^[-•*]\s*/u', '', $line);   // "- 2 eggs" from a pasted list
    $result = ['kind' => 'unread', 'qty' => null, 'unit' => '', 'name' => '', 'preparation' => null, 'note' => null, 'error' => null];

    if (mb_strlen($line) > $table['max']['line']) {
        $result['error'] = "is too long (up to {$table['max']['line']} characters)";
        return $result;
    }

    // 1. The amount: 2, 1.5, 1,5, 1/2, 1 1/2, ½, 1½, 1 ½ (followed by a space, a letter or nothing)
    $rest = $line;
    $vulgar = ['¼' => 0.25, '½' => 0.5, '¾' => 0.75, '⅓' => 1 / 3, '⅔' => 2 / 3, '⅛' => 0.125, '⅜' => 0.375, '⅝' => 0.625, '⅞' => 0.875];
    $fractions = implode('', array_keys($vulgar));
    $qty = null;
    if (preg_match('/^(\d+) (\d+)\/(\d+)(?=\s|\p{L}|$)/u', $rest, $m) && (int) $m[3] > 0) {
        $qty = (int) $m[1] + (int) $m[2] / (int) $m[3];
    } elseif (preg_match('/^(\d+)\/(\d+)(?=\s|\p{L}|$)/u', $rest, $m) && (int) $m[2] > 0) {
        $qty = (int) $m[1] / (int) $m[2];
    } elseif (preg_match("/^(\\d+(?:[.,]\\d+)?)? ?([$fractions])?(?=\\s|\\p{L}|$)/u", $rest, $m) && $m[0] !== '') {
        $qty = (float) str_replace(',', '.', $m[1] ?? '0') + (isset($m[2]) && $m[2] !== '' ? $vulgar[$m[2]] : 0);
    }
    if ($qty !== null) {
        $rest = ltrim(mb_substr($rest, mb_strlen($m[0])));
    }

    // 2. The unit, e.g. "g", "cups", "tbsp." (then an optional "of")
    $unit = '';
    if ($qty !== null && preg_match('/^(\p{L}+)\.?(?=\s|$)/u', $rest, $m) && isset($table['words'][mb_strtolower($m[1])])) {
        [$unit, $factor] = $table['words'][mb_strtolower($m[1])];
        $qty *= $factor;
        $rest = ltrim(mb_substr($rest, mb_strlen($m[0])));
        $rest = preg_replace('/^of\s+/iu', '', $rest);
    }

    // 3. A note at the end: "Salt to taste", "Olive oil, for frying"
    $note = null;
    $notes = implode('|', array_map(fn($n) => preg_quote($n, '/'), $table['notes']));
    if (preg_match("/^(.*?)(?:\\s*,\\s*|\\s+)\\(?($notes)\\)?\\.?$/iu", $rest, $m) && trim($m[1]) !== '') {
        $note = capitalise_first(mb_strtolower($m[2]));
        $rest = trim($m[1]);
    }

    // 4. Ingredient and preparation: "eggs, beaten"
    $parts = array_map('trim', explode(',', $rest, 2));
    $name = rtrim($parts[0], " .;:");
    $preparation = isset($parts[1]) && $parts[1] !== '' ? rtrim($parts[1], " .;:") : null;

    if ($qty !== null && $qty > 0 && $name !== '') {
        if ($qty > $table['max']['amount']) {
            $result['error'] = 'has an amount that is too big';
            return $result;
        }
        $result = ['kind' => 'amount', 'qty' => $qty, 'unit' => $unit, 'name' => $name, 'preparation' => $preparation, 'note' => $note, 'error' => null];
    } elseif ($qty === null && $note !== null && $name !== '') {
        $result = ['kind' => 'note', 'qty' => null, 'unit' => '', 'name' => $name, 'preparation' => $preparation, 'note' => $note, 'error' => null];
    } else {
        // Can't read it: keep the line as written. "A handful of basil" keeps
        // "A handful" as the note shown where the amount would be.
        $parts = array_map('trim', explode(',', $line, 2));
        $name = $parts[0];
        $preparation = isset($parts[1]) && $parts[1] !== '' ? $parts[1] : null;
        $note = null;
        if (!preg_match('/\d/u', $name) && preg_match('/^(.{1,30}?) of (.+)$/iu', $name, $m) && count(explode(' ', $m[1])) <= 3) {
            $note = capitalise_first($m[1]);
            $name = $m[2];
        }
        $result = ['kind' => 'unread', 'qty' => null, 'unit' => '', 'name' => $name, 'preparation' => $preparation, 'note' => $note, 'error' => null];
    }

    $result['name'] = capitalise_first($result['name']);
    foreach (['name', 'preparation', 'note'] as $part) {
        if ($result[$part] !== null && mb_strlen($result[$part]) > $table['max'][$part]) {
            $result['error'] = "has a $part that is too long (up to {$table['max'][$part]} characters)";
        }
    }
    return $result;
}

/*
 * The Metric and the US amount of one parsed line, for the WHOLE recipe:
 *   (400, 'g')   -> metric 400 g,   us 14.11 oz
 *   (1.5, 'cup') -> metric 354.9 ml, us 1.5 cup
 *   (100, 'ml')  -> metric 100 ml, us 0.42 cup  (the largest US unit that is at least 1/4 cup, 1 tbsp, or else tsp)
 * tbsp, tsp, pinch and counts ("2 eggs") are the same in both systems.
 */
function convert_units(float $qty, string $unit): array
{
    $table = RECIPE_UNIT_TABLE;
    $same = ['qty' => $qty, 'unit' => $unit];
    switch ($unit) {
        case 'g':   return ['metric' => $same, 'us' => ['qty' => $qty / $table['grams_per_oz'], 'unit' => 'oz']];
        case 'oz':  return ['metric' => ['qty' => $qty * $table['grams_per_oz'], 'unit' => 'g'], 'us' => $same];
        case 'cup': return ['metric' => ['qty' => $qty * $table['ml_per']['cup'], 'unit' => 'ml'], 'us' => $same];
        case 'ml':
            $usUnit = $qty >= $table['ml_per']['cup'] / 4 ? 'cup' : ($qty >= $table['ml_per']['tbsp'] ? 'tbsp' : 'tsp');
            return ['metric' => $same, 'us' => ['qty' => $qty / $table['ml_per'][$usUnit], 'unit' => $usUnit]];
        default:    return ['metric' => $same, 'us' => $same];
    }
}

/*
 * One method step. A time in brackets at the end, "(18 min)", "(1 hr 20 min)",
 * becomes the step's suggested time. A leading "1." or "2)" is dropped.
 * Returns ['text' => ..., 'minutes' => ?int, 'error' => ?string]
 */
function parse_step_line(string $line): array
{
    $text = trim(preg_replace('/\s+/u', ' ', $line));
    $text = preg_replace('/^\d{1,2}[.)]\s+/u', '', $text);
    $minutes = null;
    $minuteWords = 'm|min|mins|minute|minutes';
    if (preg_match("/^(.*?)\\s*\\((?:(\\d+)\\s*(?:h|hr|hrs|hour|hours))?\\s*(?:(\\d+)\\s*(?:$minuteWords))?\\)\\.?$/iu", $text, $m)
        && (($m[2] ?? '') !== '' || ($m[3] ?? '') !== '')) {
        $minutes = (int) ($m[2] ?? 0) * 60 + (int) ($m[3] ?? 0);
        $text = $m[1];
    }
    $error = null;
    if ($text === '') {
        $error = 'has no instruction';
    } elseif (mb_strlen($text) > RECIPE_MAX_STEP_LENGTH) {
        $error = 'is too long (up to ' . number_format(RECIPE_MAX_STEP_LENGTH) . ' characters)';
    } elseif ($minutes !== null && ($minutes < 1 || $minutes > 1440)) {
        $error = 'has a time that is not between 1 minute and 24 hours';
    }
    return ['text' => $text, 'minutes' => $minutes, 'error' => $error];
}

/* Non-empty lines of a textarea */
function text_lines(string $text): array
{
    $lines = preg_split('/\R/u', $text) ?: [];   // false (no lines) if the text is not valid UTF-8
    return array_values(array_filter(array_map('trim', $lines), 'strlen'));
}
