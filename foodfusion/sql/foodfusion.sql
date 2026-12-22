-- FoodFusion database: install script (32 tables, 42 relationships)
--
-- How to run it (XAMPP, with MySQL started in the Control Panel):
--   phpMyAdmin > Import > choose this file > Import
--   or:  C:\xampp\mysql\bin\mysql.exe -u root --default-character-set=utf8mb4 < sql\foodfusion.sql
--
-- The tables are the same as docs/foodfusion-erd.sql (the ERD), in the same
-- order, so each table only refers to tables created before it.
-- CREATE TABLE IF NOT EXISTS makes the script safe to run again: tables that
-- already exist, and the member accounts in them, are left alone.
-- The SAMPLE DATA sections at the end add the regions, fictional sample
-- members, community posts, upcoming events, the recipe collection and
-- (stage 9d) shared recipes and trend posts (INSERT IGNORE, so they are
-- also safe to run again).
--
-- Task 2 (secure registration and login) uses section 1:
--   users           one row per member. password_hash holds the output of
--                   PHP password_hash() (bcrypt), never the password itself.
--                   failed_attempts and lockout_until drive the lockout:
--                   3 wrong passwords, then logging in is paused for 3 minutes.
--   login_attempts  a log of every login try (who, from where, success or not)

-- This file is UTF-8 (ragu with an accent, 175 degrees C, curly apostrophes). SET NAMES
-- makes the mysql command line read it as UTF-8 too, not as the Windows code page.
SET NAMES utf8mb4;

CREATE DATABASE IF NOT EXISTS foodfusion CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE foodfusion;

-- ---------- 1. Accounts & security (3 tables) ----------

CREATE TABLE IF NOT EXISTS users (
  user_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  first_name VARCHAR(50) NOT NULL,
  last_name VARCHAR(50) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('member','admin') NOT NULL DEFAULT 'member',
  location VARCHAR(60) NULL,
  preferred_units ENUM('metric','us') NOT NULL DEFAULT 'metric',
  failed_attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  lockout_until DATETIME NULL,
  terms_accepted_at DATETIME NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS password_resets (
  reset_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NOT NULL,
  token_hash CHAR(64) NOT NULL UNIQUE,
  expires_at DATETIME NOT NULL,
  used_at DATETIME NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (reset_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS login_attempts (
  attempt_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NULL,
  email_entered VARCHAR(255) NOT NULL,
  ip_address VARCHAR(45) NOT NULL,
  succeeded BOOLEAN NOT NULL,
  attempted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (attempt_id),
  KEY ix_login_attempts_1 (email_entered, attempted_at),
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 2. Recipes (11 tables) ----------

CREATE TABLE IF NOT EXISTS cuisines (
  cuisine_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  slug VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(50) NOT NULL,
  name_it VARCHAR(50) NOT NULL,
  description TEXT NULL,
  PRIMARY KEY (cuisine_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS courses (
  course_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  slug VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(30) NOT NULL,
  name_plural VARCHAR(30) NOT NULL,
  name_en VARCHAR(40) NOT NULL,
  sort_order TINYINT UNSIGNED NOT NULL UNIQUE,
  PRIMARY KEY (course_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS difficulty_levels (
  difficulty_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  slug VARCHAR(10) NOT NULL UNIQUE,
  label VARCHAR(20) NOT NULL,
  level TINYINT UNSIGNED NOT NULL UNIQUE,
  PRIMARY KEY (difficulty_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recipes (
  recipe_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  cuisine_id TINYINT UNSIGNED NOT NULL,
  course_id TINYINT UNSIGNED NOT NULL,
  difficulty_id TINYINT UNSIGNED NOT NULL,
  title VARCHAR(120) NOT NULL,
  title_en VARCHAR(120) NOT NULL,
  description TEXT NULL,
  time_minutes SMALLINT UNSIGNED NOT NULL,
  time_note VARCHAR(60) NULL,
  base_servings TINYINT UNSIGNED NOT NULL,
  image_path VARCHAR(255) NULL,
  image_alt VARCHAR(255) NOT NULL,
  cutout_path VARCHAR(255) NULL,
  featured_order TINYINT UNSIGNED NULL UNIQUE,
  map_pick_order TINYINT UNSIGNED NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  created_by_user_id INT UNSIGNED NULL,
  PRIMARY KEY (recipe_id),
  UNIQUE KEY uq_recipes_1 (cuisine_id, map_pick_order),
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id),
  FOREIGN KEY (course_id) REFERENCES courses (course_id),
  FOREIGN KEY (difficulty_id) REFERENCES difficulty_levels (difficulty_id),
  CONSTRAINT fk_recipes_created_by FOREIGN KEY (created_by_user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Stage 9b upgrade for a database imported before it: members add recipes.
-- created_by_user_id is the member who added the recipe; NULL = one of
-- FoodFusion's own recipes (or the member deleted their account).
-- IF NOT EXISTS makes these lines do nothing on a new or already upgraded database.
ALTER TABLE recipes
  ADD COLUMN IF NOT EXISTS created_by_user_id INT UNSIGNED NULL AFTER created_at;
ALTER TABLE recipes
  ADD CONSTRAINT fk_recipes_created_by FOREIGN KEY IF NOT EXISTS (created_by_user_id) REFERENCES users (user_id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS ingredients (
  ingredient_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(80) NOT NULL UNIQUE,
  PRIMARY KEY (ingredient_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS units (
  unit_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(10) NOT NULL UNIQUE,
  name VARCHAR(30) NOT NULL,
  system ENUM('metric','us','both') NOT NULL,
  PRIMARY KEY (unit_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recipe_ingredients (
  recipe_id INT UNSIGNED NOT NULL,
  ingredient_id INT UNSIGNED NOT NULL,
  sort_order TINYINT UNSIGNED NOT NULL,
  preparation VARCHAR(60) NULL,
  metric_qty DECIMAL(8,2) NULL,
  metric_unit_id TINYINT UNSIGNED NULL,
  us_qty DECIMAL(8,2) NULL,
  us_unit_id TINYINT UNSIGNED NULL,
  note VARCHAR(60) NULL,
  PRIMARY KEY (recipe_id, ingredient_id),
  UNIQUE KEY uq_recipe_ingredients_1 (recipe_id, sort_order),
  FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE,
  FOREIGN KEY (ingredient_id) REFERENCES ingredients (ingredient_id),
  FOREIGN KEY (metric_unit_id) REFERENCES units (unit_id),
  FOREIGN KEY (us_unit_id) REFERENCES units (unit_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recipe_steps (
  step_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  recipe_id INT UNSIGNED NOT NULL,
  step_number TINYINT UNSIGNED NOT NULL,
  instruction TEXT NOT NULL,
  time_minutes SMALLINT UNSIGNED NULL,
  PRIMARY KEY (step_id),
  UNIQUE KEY uq_recipe_steps_1 (recipe_id, step_number),
  FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS dietary_preferences (
  dietary_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  slug VARCHAR(20) NOT NULL UNIQUE,
  label VARCHAR(40) NOT NULL,
  description VARCHAR(200) NULL,
  PRIMARY KEY (dietary_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recipe_dietary_preferences (
  recipe_id INT UNSIGNED NOT NULL,
  dietary_id TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (recipe_id, dietary_id),
  FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE,
  FOREIGN KEY (dietary_id) REFERENCES dietary_preferences (dietary_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS saved_recipes (
  user_id INT UNSIGNED NOT NULL,
  recipe_id INT UNSIGNED NOT NULL,
  saved_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, recipe_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE,
  FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 3. Community Cookbook (8 tables) ----------

CREATE TABLE IF NOT EXISTS community_posts (
  post_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NOT NULL,
  cuisine_id TINYINT UNSIGNED NOT NULL,
  type ENUM('recipe','tip','story') NOT NULL,
  title VARCHAR(100) NOT NULL,
  body TEXT NOT NULL,
  image_path VARCHAR(255) NULL,
  image_alt VARCHAR(255) NULL,
  is_featured BOOLEAN NOT NULL DEFAULT FALSE,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  recipe_id INT UNSIGNED NULL,
  PRIMARY KEY (post_id),
  UNIQUE KEY uq_community_posts_1 (user_id, recipe_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id),
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id),
  CONSTRAINT fk_community_posts_recipe FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Stage 9b upgrade: a post with a recipe_id shares a recipe from the
-- collection (type 'recipe', no community_recipes row). Deleting the recipe
-- deletes the post. UNIQUE (user_id, recipe_id): a member shares a recipe
-- only once (rows with recipe_id NULL never clash: NULLs are not equal).
ALTER TABLE community_posts
  ADD COLUMN IF NOT EXISTS recipe_id INT UNSIGNED NULL AFTER created_at,
  ADD UNIQUE KEY IF NOT EXISTS uq_community_posts_1 (user_id, recipe_id);
ALTER TABLE community_posts
  ADD CONSTRAINT fk_community_posts_recipe FOREIGN KEY IF NOT EXISTS (recipe_id) REFERENCES recipes (recipe_id) ON DELETE CASCADE;

CREATE TABLE IF NOT EXISTS community_recipes (
  post_id INT UNSIGNED NOT NULL,
  servings TINYINT UNSIGNED NOT NULL,
  time_minutes SMALLINT UNSIGNED NULL,
  PRIMARY KEY (post_id),
  FOREIGN KEY (post_id) REFERENCES community_posts (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS community_recipe_ingredients (
  post_id INT UNSIGNED NOT NULL,
  line_number TINYINT UNSIGNED NOT NULL,
  ingredient_text VARCHAR(150) NOT NULL,
  PRIMARY KEY (post_id, line_number),
  FOREIGN KEY (post_id) REFERENCES community_recipes (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS community_recipe_steps (
  post_id INT UNSIGNED NOT NULL,
  step_number TINYINT UNSIGNED NOT NULL,
  instruction TEXT NOT NULL,
  PRIMARY KEY (post_id, step_number),
  FOREIGN KEY (post_id) REFERENCES community_recipes (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS cooking_tips (
  post_id INT UNSIGNED NOT NULL,
  topic ENUM('technique','ingredients','storage','zero_waste','equipment') NOT NULL,
  PRIMARY KEY (post_id),
  FOREIGN KEY (post_id) REFERENCES community_posts (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS culinary_stories (
  post_id INT UNSIGNED NOT NULL,
  place VARCHAR(60) NOT NULL,
  PRIMARY KEY (post_id),
  FOREIGN KEY (post_id) REFERENCES community_posts (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS comments (
  comment_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  post_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  body TEXT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (comment_id),
  FOREIGN KEY (post_id) REFERENCES community_posts (post_id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS post_likes (
  user_id INT UNSIGNED NOT NULL,
  post_id INT UNSIGNED NOT NULL,
  liked_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, post_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE,
  FOREIGN KEY (post_id) REFERENCES community_posts (post_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 4. Team (1 table) ----------

CREATE TABLE IF NOT EXISTS team_members (
  member_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  favourite_recipe_id INT UNSIGNED NULL,
  name VARCHAR(80) NOT NULL,
  role VARCHAR(80) NOT NULL,
  role_it VARCHAR(80) NOT NULL,
  bio TEXT NULL,
  home_town VARCHAR(60) NULL,
  PRIMARY KEY (member_id),
  FOREIGN KEY (favourite_recipe_id) REFERENCES recipes (recipe_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Stage 9d upgrade for a database imported before it: the editorial news is
-- gone (the homepage's Culinary trends are now the most engaged Community
-- Cookbook posts). news_articles first, because it refers to news_tags.
-- IF EXISTS makes this line do nothing on a new or already upgraded database.
DROP TABLE IF EXISTS news_articles, news_tags;

-- ---------- 5. Events (2 tables) ----------

CREATE TABLE IF NOT EXISTS events (
  event_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  host_member_id INT UNSIGNED NULL,
  cuisine_id TINYINT UNSIGNED NULL,
  title VARCHAR(100) NOT NULL,
  title_it VARCHAR(100) NULL,
  description TEXT NULL,
  event_date DATE NOT NULL,
  start_time TIME NOT NULL,
  location VARCHAR(100) NOT NULL,
  capacity SMALLINT UNSIGNED NULL,
  image_path VARCHAR(255) NULL,
  created_by_user_id INT UNSIGNED NULL,
  PRIMARY KEY (event_id),
  FOREIGN KEY (host_member_id) REFERENCES team_members (member_id) ON DELETE SET NULL,
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id) ON DELETE SET NULL,
  CONSTRAINT fk_events_created_by FOREIGN KEY (created_by_user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Stage 6c upgrade for a database imported before it: members can add events
-- (created_by_user_id) and do not type an Italian title (title_it may be NULL).
-- IF NOT EXISTS makes these lines do nothing on a new or already upgraded database.
ALTER TABLE events
  MODIFY title_it VARCHAR(100) NULL,
  ADD COLUMN IF NOT EXISTS created_by_user_id INT UNSIGNED NULL AFTER image_path;
ALTER TABLE events
  ADD CONSTRAINT fk_events_created_by FOREIGN KEY IF NOT EXISTS (created_by_user_id) REFERENCES users (user_id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS event_bookings (
  booking_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  event_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NOT NULL,
  booked_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (booking_id),
  UNIQUE KEY uq_event_bookings_1 (event_id, user_id),
  FOREIGN KEY (event_id) REFERENCES events (event_id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 6. Culinary & educational resources (4 tables) ----------
-- resources holds what every resource shares. kind says which table holds
-- the rest, 1-to-1 on resource_id: video -> resource_videos;
-- recipe_card, guide, infographic -> resource_files.

CREATE TABLE IF NOT EXISTS resources (
  resource_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  recipe_id INT UNSIGNED NULL,
  category ENUM('culinary','educational') NOT NULL,
  kind ENUM('recipe_card','guide','infographic','video') NOT NULL,
  title VARCHAR(120) NOT NULL,
  title_it VARCHAR(120) NULL,
  description TEXT NULL,
  PRIMARY KEY (resource_id),
  FOREIGN KEY (recipe_id) REFERENCES recipes (recipe_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS resource_files (
  resource_id INT UNSIGNED NOT NULL,
  file_path VARCHAR(255) NOT NULL UNIQUE,
  file_size_kb INT UNSIGNED NOT NULL,
  PRIMARY KEY (resource_id),
  FOREIGN KEY (resource_id) REFERENCES resources (resource_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS resource_videos (
  resource_id INT UNSIGNED NOT NULL,
  video_url VARCHAR(255) NOT NULL,
  video_channel VARCHAR(80) NOT NULL,
  duration_seconds SMALLINT UNSIGNED NOT NULL,
  thumbnail_path VARCHAR(255) NULL,
  skill VARCHAR(40) NULL,
  PRIMARY KEY (resource_id),
  FOREIGN KEY (resource_id) REFERENCES resources (resource_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS resource_downloads (
  download_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  resource_id INT UNSIGNED NOT NULL,
  user_id INT UNSIGNED NULL,
  downloaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (download_id),
  FOREIGN KEY (resource_id) REFERENCES resource_files (resource_id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 7. Contact (3 tables) ----------

CREATE TABLE IF NOT EXISTS contact_messages (
  message_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NULL,
  name VARCHAR(80) NOT NULL,
  email VARCHAR(255) NOT NULL,
  reason ENUM('enquiry','recipe_request','feedback') NOT NULL,
  subject VARCHAR(120) NOT NULL,
  message TEXT NOT NULL,
  status ENUM('new','replied') NOT NULL DEFAULT 'new',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (message_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS recipe_requests (
  message_id INT UNSIGNED NOT NULL,
  dish_name VARCHAR(100) NOT NULL,
  dish_cuisine_id TINYINT UNSIGNED NULL,
  PRIMARY KEY (message_id),
  FOREIGN KEY (message_id) REFERENCES contact_messages (message_id) ON DELETE CASCADE,
  FOREIGN KEY (dish_cuisine_id) REFERENCES cuisines (cuisine_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS feedback (
  message_id INT UNSIGNED NOT NULL,
  rating TINYINT UNSIGNED NOT NULL,
  PRIMARY KEY (message_id),
  CONSTRAINT chk_feedback_rating CHECK (rating BETWEEN 1 AND 5),
  FOREIGN KEY (message_id) REFERENCES contact_messages (message_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
-- SAMPLE DATA (stage 6). Rows only: the tables above are unchanged.
-- INSERT IGNORE skips a row that is already there, so running the
-- script again does not duplicate anything.
-- =====================================================================

-- ---------- Regions (the "cuisine type" of posts and events) ----------
INSERT IGNORE INTO cuisines (cuisine_id, slug, name, name_it, description) VALUES
  (1, 'north',   'The North',   'Il Nord',   'Butter, rice and fresh egg pasta. The Alps and the Po valley give risotto, polenta and rich ragù.'),
  (2, 'centre',  'The Centre',  'Il Centro', 'Rome and Tuscany cook with very few, very good ingredients: Pecorino, pepper, bread and beans.'),
  (3, 'south',   'The South',   'Il Sud',    'Sun, tomatoes and olive oil. From Naples to Calabria the cooking is bright, simple and generous.'),
  (4, 'islands', 'The Islands', 'Le Isole',  'Sicily and Sardinia mix sweet and sour, saffron, almonds and ricotta, with Arab and Spanish echoes.');

-- ---------- Sample members (fictional) ---------------------------------
-- They wrote the sample posts. password_hash is '!', which is not a valid
-- bcrypt hash, so password_verify() is always false: nobody can log in
-- as them.
INSERT IGNORE INTO users (first_name, last_name, email, password_hash, location, terms_accepted_at) VALUES
  ('Giulia',    'Lorusso',  'giulia@example.com',    '!', 'Bari',    NOW()),
  ('Paolo',     'Ferri',    'paolo@example.com',     '!', 'Bologna', NOW()),
  ('Francesca', 'Greco',    'francesca@example.com', '!', 'Palermo', NOW()),
  ('Marco',     'Esposito', 'marco@example.com',     '!', 'Naples',  NOW()),
  ('Elena',     'Rossi',    'elena@example.com',     '!', 'Trento',  NOW()),
  ('Aisha',     'Khan',     'aisha@example.com',     '!', 'Leeds',   NOW()),
  ('Luca',      'Conti',    'luca@example.com',      '!', 'Turin',   NOW()),
  ('Tom',       'Walker',   'tom@example.com',       '!', 'Bristol', NOW());

-- ---------- Community posts --------------------------------------------
INSERT IGNORE INTO community_posts (post_id, user_id, cuisine_id, type, title, body, image_path, image_alt, is_featured, created_at) VALUES
  (1, (SELECT user_id FROM users WHERE email = 'giulia@example.com'), 3, 'story', 'Orecchiette con cime di rapa',
      'My grandmother shaped orecchiette every Sunday. She pressed each one with her thumb and never measured the flour.',
      'assets/img/postcard-orecchiette.jpg', 'Orecchiette drying on a wooden board', TRUE, '2026-10-28 09:15:00'),
  (2, (SELECT user_id FROM users WHERE email = 'paolo@example.com'), 1, 'story', 'Tagliatelle al ragù',
      'My nonno rolled the sfoglia so thin you could see the tablecloth pattern through it.',
      'assets/img/postcard-tagliatelle.webp', 'Nests of fresh egg tagliatelle on a floured table', TRUE, '2026-10-24 18:40:00'),
  (3, (SELECT user_id FROM users WHERE email = 'francesca@example.com'), 4, 'story', 'Cannoli siciliani',
      'Every Easter my aunt wrapped the dough around short lengths of cane to fry the cannoli shells.',
      'assets/img/postcard-cannoli.webp', 'Cannoli shells cooling on a tray', TRUE, '2026-10-19 11:05:00'),
  (4, (SELECT user_id FROM users WHERE email = 'marco@example.com'), 3, 'recipe', 'Pasta e patate with provola',
      'The dish my mother made when the fridge was nearly empty. The potatoes melt into the pasta and the smoked provola makes it stringy.',
      NULL, 'A creamy bowl of pasta and potatoes with melted cheese', TRUE, '2026-10-30 19:20:00'),
  (5, (SELECT user_id FROM users WHERE email = 'elena@example.com'), 1, 'recipe', 'Zia Rosa’s apple cake',
      'More apple than cake, from the orchards of Trentino. It is even better the day after.',
      NULL, 'A golden apple cake with sliced apples on top', FALSE, '2026-10-22 16:00:00'),
  (6, (SELECT user_id FROM users WHERE email = 'aisha@example.com'), 2, 'recipe', 'Panzanella for a hot day',
      'I learned this bread salad on a summer job in Florence. Now it is how I use up every stale loaf.',
      NULL, 'A bowl of bread salad with tomato, cucumber and basil', FALSE, '2026-10-15 13:30:00'),
  (7, (SELECT user_id FROM users WHERE email = 'paolo@example.com'), 1, 'tip', 'Never pour away your pasta water',
      'The starch in the cooking water is what turns oil and cheese into a smooth sauce. Scoop out a mugful before you drain the pasta, every time.',
      NULL, 'A ladle of cloudy pasta water over a pan', FALSE, '2026-10-29 12:10:00'),
  (8, (SELECT user_id FROM users WHERE email = 'giulia@example.com'), 3, 'tip', 'Save Parmigiano rinds for soup',
      'Keep the hard rinds in a bag in the freezer. Drop one into minestrone or bean soup and it adds a deep, savoury flavour. Fish it out before serving.',
      NULL, 'Parmigiano rinds next to a pot of soup', FALSE, '2026-10-20 10:45:00'),
  (9, (SELECT user_id FROM users WHERE email = 'francesca@example.com'), 4, 'tip', 'Only salt old aubergines',
      'Young, firm aubergines are not bitter, so you can skip the salting. Salt the big, seedy ones to draw out water before frying.',
      NULL, 'Sliced aubergine sprinkled with salt in a colander', FALSE, '2026-10-11 08:50:00');

INSERT IGNORE INTO culinary_stories (post_id, place) VALUES
  (1, 'Bari'), (2, 'Bologna'), (3, 'Palermo');

INSERT IGNORE INTO cooking_tips (post_id, topic) VALUES
  (7, 'technique'), (8, 'zero_waste'), (9, 'ingredients');

INSERT IGNORE INTO community_recipes (post_id, servings, time_minutes) VALUES
  (4, 4, 40), (5, 8, 60), (6, 4, 30);

INSERT IGNORE INTO community_recipe_ingredients (post_id, line_number, ingredient_text) VALUES
  (4, 1, '300 g mixed short pasta'), (4, 2, '2 medium potatoes, diced'), (4, 3, '1 onion, chopped'),
  (4, 4, '1 litre hot vegetable stock'), (4, 5, '100 g smoked provola, cubed'), (4, 6, 'Olive oil, salt, pepper'),
  (5, 1, '4 apples, thinly sliced'), (5, 2, '2 eggs'), (5, 3, '120 g sugar'), (5, 4, '150 g plain flour'),
  (5, 5, '100 ml milk'), (5, 6, '80 g melted butter'), (5, 7, '1 tsp baking powder'), (5, 8, 'Zest of 1 lemon'),
  (6, 1, '200 g stale bread, torn'), (6, 2, '4 ripe tomatoes, chopped'), (6, 3, '1 cucumber, sliced'),
  (6, 4, '1 red onion, thinly sliced'), (6, 5, 'Basil leaves'), (6, 6, '4 tbsp olive oil'),
  (6, 7, '1 tbsp red wine vinegar'), (6, 8, 'Salt');

INSERT IGNORE INTO community_recipe_steps (post_id, step_number, instruction) VALUES
  (4, 1, 'Soften the onion in olive oil, add the potatoes and cook for 5 minutes.'),
  (4, 2, 'Add the stock and simmer until the potatoes start to break up.'),
  (4, 3, 'Add the pasta straight into the pot and cook, stirring, adding stock as needed.'),
  (4, 4, 'Off the heat, stir in the provola, cover for 2 minutes and serve.'),
  (5, 1, 'Whisk the eggs and sugar until pale, then add the milk, butter and zest.'),
  (5, 2, 'Fold in the flour and baking powder.'),
  (5, 3, 'Stir in three quarters of the apples and pour into a lined 22 cm tin.'),
  (5, 4, 'Arrange the rest of the apples on top and bake at 180°C for 45 minutes.'),
  (6, 1, 'Soak the onion in cold water for 10 minutes to soften its bite.'),
  (6, 2, 'Sprinkle the bread with water until damp but not soggy, then squeeze it.'),
  (6, 3, 'Mix everything with the oil, vinegar and salt.'),
  (6, 4, 'Leave for 20 minutes so the bread soaks up the juices.');

-- Comments and likes look up the sample members by email.
INSERT IGNORE INTO comments (comment_id, post_id, user_id, body, created_at) VALUES
  (1, 4, (SELECT user_id FROM users WHERE email = 'luca@example.com'),  'This is exactly how my nonna made it. The provola is the secret.', '2026-10-30 21:00:00'),
  (2, 4, (SELECT user_id FROM users WHERE email = 'tom@example.com'),   'Made it tonight with smoked cheddar because I could not find provola. Still great.', '2026-10-31 20:15:00'),
  (3, 7, (SELECT user_id FROM users WHERE email = 'aisha@example.com'), 'Game changer for my cacio e pepe. No more lumps!', '2026-10-29 19:30:00'),
  (4, 2, (SELECT user_id FROM users WHERE email = 'elena@example.com'), 'Beautiful memory. My nonno did the same with a broom handle as a rolling pin.', '2026-10-25 08:20:00'),
  (5, 5, (SELECT user_id FROM users WHERE email = 'marco@example.com'), 'How many apples if they are small ones?', '2026-10-23 17:45:00');

INSERT IGNORE INTO post_likes (user_id, post_id)
SELECT u.user_id, l.post_id
FROM users u
JOIN (
            SELECT 'luca@example.com' AS email, 1 AS post_id UNION ALL SELECT 'tom@example.com', 1
  UNION ALL SELECT 'elena@example.com', 1   UNION ALL SELECT 'luca@example.com', 2
  UNION ALL SELECT 'aisha@example.com', 2   UNION ALL SELECT 'marco@example.com', 2
  UNION ALL SELECT 'tom@example.com', 2     UNION ALL SELECT 'giulia@example.com', 3
  UNION ALL SELECT 'tom@example.com', 3     UNION ALL SELECT 'luca@example.com', 4
  UNION ALL SELECT 'tom@example.com', 4     UNION ALL SELECT 'giulia@example.com', 4
  UNION ALL SELECT 'elena@example.com', 4   UNION ALL SELECT 'aisha@example.com', 5
  UNION ALL SELECT 'marco@example.com', 6   UNION ALL SELECT 'luca@example.com', 7
  UNION ALL SELECT 'tom@example.com', 7     UNION ALL SELECT 'aisha@example.com', 7
  UNION ALL SELECT 'giulia@example.com', 7  UNION ALL SELECT 'elena@example.com', 7
  UNION ALL SELECT 'marco@example.com', 8   UNION ALL SELECT 'francesca@example.com', 8
  UNION ALL SELECT 'luca@example.com', 9
) AS l ON l.email = u.email;

-- ---------- Upcoming events (stage 6b) ---------------------------------
-- Dates are counted from the day the script is imported, so the events
-- are always in the future when the site is first opened. Past events
-- are deleted by api/events.php, and their bookings go with them
-- (event_bookings ... ON DELETE CASCADE).
INSERT IGNORE INTO events (event_id, cuisine_id, title, title_it, description, event_date, start_time, location, capacity, image_path) VALUES
  (1, 1,    'Fresh pasta by hand',           'La pasta fresca',    'Make the flour well, knead and roll tagliatelle with us, live.', CURDATE() + INTERVAL 3 DAY,  '10:00:00', 'Online live class', 20, 'assets/img/event-fresh-pasta.jpg'),
  (2, 1,    'Risotto for autumn',            'Risotto d''autunno', 'Pumpkin and sage risotto, stirred together step by step.',      CURDATE() + INTERVAL 8 DAY,  '18:00:00', 'Online cook-along', 16, 'assets/img/event-risotto.jpg'),
  (3, 3,    'Pizza night, Neapolitan style', 'Pizza napoletana',   'A 24-hour dough, a very hot oven and a classic Margherita.',     CURDATE() + INTERVAL 14 DAY, '18:30:00', 'Community kitchen', 12, 'assets/img/event-pizza.webp'),
  (4, 1,    'Tiramisù masterclass',          'Il tiramisù',        'Coffee, mascarpone and savoiardi: the classic, no shortcuts.',   CURDATE() + INTERVAL 21 DAY, '15:00:00', 'Online live class', 18, 'assets/img/event-tiramisu.jpg'),
  (5, 4,    'Sicilian cannoli workshop',     'Cannoli siciliani',  'Fry crisp shells and pipe them with sweet ricotta.',             CURDATE() + INTERVAL 28 DAY, '14:00:00', 'Online live class', 14, 'assets/img/event-cannoli.webp'),
  (6, NULL, 'Christmas biscotti bake',       'Biscotti di Natale', 'Almond cantucci and other biscuits to give as presents.',        CURDATE() + INTERVAL 35 DAY, '11:00:00', 'Community kitchen', 15, 'assets/img/event-biscotti.webp');

-- =====================================================================
-- SAMPLE DATA (stage 9a): the recipe collection.
-- Made by a script from assets/js/data.js (the recipes used to live there),
-- not typed by hand. INSERT IGNORE: safe to run again.
-- Amounts are PER SERVING, as the servings scaler expects; an ingredient's
-- name and its preparation ("Garlic clove" + "halved") are stored apart.
-- Step text keeps {0}, {1} ...: the amount of ingredient 0, 1 ... for the
-- chosen servings, filled in by assets/js/recipe.js.
-- recipe_id is given, so recipe.php?id=N keeps the same address.
-- =====================================================================

INSERT IGNORE INTO courses (slug, name, name_plural, name_en, sort_order) VALUES
  ('antipasto', 'Antipasto', 'Antipasti', 'Starter', 1),
  ('primo', 'Primo', 'Primi', 'First course', 2),
  ('secondo', 'Secondo', 'Secondi', 'Main course', 3),
  ('contorno', 'Contorno', 'Contorni', 'Side dish', 4),
  ('dolce', 'Dolce', 'Dolci', 'Dessert', 5);
INSERT IGNORE INTO difficulty_levels (slug, label, level) VALUES
  ('easy', 'Easy', 1),
  ('medium', 'Medium', 2),
  ('hard', 'Hard', 3);
INSERT IGNORE INTO dietary_preferences (slug, label, description) VALUES
  ('vegetarian', 'Vegetarian', 'No meat or fish'),
  ('vegan', 'Vegan', 'No meat, fish, dairy, eggs or honey'),
  ('gluten_free', 'Gluten-free', 'No wheat, barley or rye');
INSERT IGNORE INTO units (code, name, system) VALUES
  ('g', 'gram', 'metric'),
  ('oz', 'ounce', 'us'),
  ('tbsp', 'tablespoon', 'both'),
  ('tsp', 'teaspoon', 'both'),
  ('cup', 'cup', 'us'),
  ('ml', 'millilitre', 'metric'),
  ('pinch', 'pinch', 'both');
INSERT IGNORE INTO ingredients (name) VALUES
  ('Slices of rustic bread'),
  ('Ripe plum tomatoes'),
  ('Garlic clove'),
  ('Basil leaves'),
  ('Extra-virgin olive oil'),
  ('Salt'),
  ('Ripe tomatoes'),
  ('Buffalo mozzarella'),
  ('Dried oregano'),
  ('Arborio rice'),
  ('Hot vegetable stock'),
  ('Saffron threads'),
  ('Parmigiano Reggiano'),
  ('Mozzarella'),
  ('Frozen peas'),
  ('Eggs'),
  ('Dried breadcrumbs'),
  ('Sunflower oil'),
  ('Chickpea flour'),
  ('Cold water'),
  ('Fine salt'),
  ('Rosemary needles'),
  ('Black pepper'),
  ('Spaghetti'),
  ('Guanciale'),
  ('Egg yolks'),
  ('Whole egg'),
  ('Pecorino Romano'),
  ('Tonnarelli or spaghetti'),
  ('Black peppercorns'),
  ('Carnaroli or arborio rice'),
  ('Hot chicken or vegetable stock'),
  ('Small onion'),
  ('Butter'),
  ('Dry white wine'),
  ('Trofie pasta'),
  ('Pine nuts'),
  ('Pecorino Sardo'),
  ('Rigatoni'),
  ('Aubergine'),
  ('Tomato passata'),
  ('Olive oil'),
  ('Ricotta salata'),
  ('Fresh egg lasagne sheets'),
  ('Beef mince'),
  ('Pork mince'),
  ('Onion'),
  ('Milk'),
  ('Plain flour'),
  ('Cooked cannellini beans'),
  ('Cavolo nero'),
  ('Chopped tomatoes'),
  ('Stale rustic bread'),
  ('Vegetable stock'),
  ('Tipo 00 flour'),
  ('Fresh yeast'),
  ('Tinned San Marzano tomatoes'),
  ('Fior di latte mozzarella'),
  ('Veal shank slice'),
  ('Rice flour'),
  ('Stock'),
  ('Lemon'),
  ('Parsley'),
  ('Thin veal escalopes'),
  ('Slices of prosciutto crudo'),
  ('Sage leaves'),
  ('Celery'),
  ('Green olives'),
  ('Capers'),
  ('Red wine vinegar'),
  ('Sugar'),
  ('Mascarpone'),
  ('Very fresh eggs'),
  ('Caster sugar'),
  ('Savoiardi biscuits'),
  ('Espresso'),
  ('Cocoa powder'),
  ('Double cream'),
  ('Whole milk'),
  ('Gelatine leaves'),
  ('Vanilla pod'),
  ('Fresh berries'),
  ('Marsala wine'),
  ('Sheep’s milk ricotta'),
  ('Icing sugar'),
  ('Dark chocolate chips'),
  ('Candied orange peel');

-- The 19 recipes. created_at goes up with the id, one day apart, so
-- "Latest recipes" on the homepage shows the same four as before.
INSERT IGNORE INTO recipes (recipe_id, cuisine_id, course_id, difficulty_id, title, title_en, description, time_minutes, time_note, base_servings, image_path, image_alt, cutout_path, featured_order, map_pick_order, created_at) VALUES
  (1, (SELECT cuisine_id FROM cuisines WHERE slug = 'centre'), (SELECT course_id FROM courses WHERE slug = 'antipasto'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Bruschetta al pomodoro', 'Toasted bread with tomato', 'Charred country bread rubbed with garlic and piled with ripe, basil-scented tomatoes.', 15, NULL, 4, 'assets/img/recipes/bruschetta-al-pomodoro.webp', 'Slices of toasted bread topped with diced tomato and basil', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 1 DAY),
  (2, (SELECT cuisine_id FROM cuisines WHERE slug = 'south'), (SELECT course_id FROM courses WHERE slug = 'antipasto'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Insalata caprese', 'Tomato and mozzarella salad', 'The colours of the Italian flag on a plate: tomato, mozzarella and basil from Capri.', 10, NULL, 4, 'assets/img/recipes/insalata-caprese.webp', 'Alternating slices of tomato and mozzarella with basil leaves', NULL, NULL, 3, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 2 DAY),
  (3, (SELECT cuisine_id FROM cuisines WHERE slug = 'islands'), (SELECT course_id FROM courses WHERE slug = 'antipasto'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'hard'),
   'Arancini', 'Fried stuffed rice balls', 'Sicilian saffron rice balls with a melting mozzarella and pea centre, fried until golden.', 90, NULL, 6, 'assets/img/recipes/arancini.webp', 'Golden fried rice balls, one broken open to show melted cheese', NULL, NULL, 1, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 3 DAY),
  (4, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'antipasto'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Farinata', 'Chickpea flatbread', 'A thin, crisp-edged chickpea pancake from Liguria, baked in a very hot oven.', 40, 'rest batter 4 hr', 4, 'assets/img/recipes/farinata.webp', 'A large thin golden chickpea flatbread cut into wedges', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 4 DAY),
  (5, (SELECT cuisine_id FROM cuisines WHERE slug = 'centre'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Spaghetti alla carbonara', 'Egg, Pecorino and guanciale', 'The Roman classic: no cream, just egg, Pecorino, pepper and crisp guanciale.', 25, NULL, 4, 'assets/img/recipes/spaghetti-alla-carbonara.webp', 'Glossy spaghetti carbonara with pieces of crisp guanciale', NULL, NULL, 1, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 5 DAY),
  (6, (SELECT cuisine_id FROM cuisines WHERE slug = 'centre'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Cacio e pepe', 'Pecorino and black pepper', 'Three ingredients and one technique: turning cheese and pasta water into a silky sauce.', 20, NULL, 2, 'assets/img/recipes/cacio-e-pepe.webp', 'Tonnarelli coated in a creamy Pecorino and black pepper sauce', NULL, NULL, 2, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 6 DAY),
  (7, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Risotto alla Milanese', 'Saffron risotto', 'Golden saffron risotto from Milan, finished with butter and Parmigiano.', 40, NULL, 4, 'assets/img/recipes/risotto-alla-milanese.webp', 'Golden saffron risotto in a shallow white bowl', 'assets/img/featured-risotto-alla-milanese.webp', 2, 1, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 7 DAY),
  (8, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Trofie al pesto', 'Twists with basil pesto', 'Short Ligurian pasta twists with pesto pounded by hand in a mortar.', 30, NULL, 4, 'assets/img/recipes/trofie-al-pesto.webp', 'Short twisted pasta coated in bright green pesto', NULL, NULL, 2, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 8 DAY),
  (9, (SELECT cuisine_id FROM cuisines WHERE slug = 'islands'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Pasta alla Norma', 'Pasta with aubergine and ricotta salata', 'Catania’s favourite: fried aubergine, tomato and salty ricotta.', 45, NULL, 4, 'assets/img/recipes/pasta-alla-norma.webp', 'Rigatoni with tomato sauce, fried aubergine and grated ricotta salata', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 9 DAY),
  (10, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'hard'),
   'Lasagne alla Bolognese', 'Baked ragù lasagne', 'Layers of egg pasta, slow-cooked ragù and béchamel, the Sunday lunch of Emilia-Romagna.', 180, NULL, 6, 'assets/img/recipes/lasagne-alla-bolognese.webp', 'A square of layered lasagne showing ragù and béchamel', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 10 DAY),
  (11, (SELECT cuisine_id FROM cuisines WHERE slug = 'centre'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Ribollita', 'Tuscan bread and bean soup', 'A thick cucina povera soup of beans, cavolo nero and yesterday’s bread. Even better reboiled the next day.', 120, NULL, 6, 'assets/img/recipes/ribollita.webp', 'A thick soup of bread, beans and dark greens in a rustic bowl', NULL, NULL, 3, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 11 DAY),
  (12, (SELECT cuisine_id FROM cuisines WHERE slug = 'south'), (SELECT course_id FROM courses WHERE slug = 'primo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'hard'),
   'Pizza Margherita', 'Tomato, mozzarella and basil', 'Neapolitan-style pizza from a slow, cold-risen dough baked as hot as your oven goes.', 45, 'plus 24 hr dough', 4, 'assets/img/recipes/pizza-margherita.webp', 'A blistered pizza Margherita with tomato, mozzarella and basil', 'assets/img/featured-pizza-margherita.webp', 1, 1, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 12 DAY),
  (13, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'secondo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'hard'),
   'Osso buco', 'Braised veal shanks', 'Veal shanks braised until falling apart, finished with lemony gremolata.', 150, NULL, 4, 'assets/img/recipes/osso-buco.webp', 'A braised veal shank in sauce, sprinkled with gremolata', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 13 DAY),
  (14, (SELECT cuisine_id FROM cuisines WHERE slug = 'centre'), (SELECT course_id FROM courses WHERE slug = 'secondo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Saltimbocca alla Romana', 'Veal with sage and prosciutto', '"Jumps in the mouth": thin veal topped with prosciutto and sage, in a butter and wine sauce.', 25, NULL, 4, 'assets/img/recipes/saltimbocca-alla-romana.webp', 'Veal escalopes topped with prosciutto and sage leaves in a pan', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 14 DAY),
  (15, (SELECT cuisine_id FROM cuisines WHERE slug = 'south'), (SELECT course_id FROM courses WHERE slug = 'secondo'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Parmigiana di melanzane', 'Baked aubergine layers', 'Fried aubergine layered with tomato, mozzarella and Parmigiano, baked until bubbling.', 90, NULL, 6, 'assets/img/recipes/parmigiana-di-melanzane.webp', 'A slice of layered aubergine bake with tomato and melted cheese', NULL, NULL, 2, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 15 DAY),
  (16, (SELECT cuisine_id FROM cuisines WHERE slug = 'islands'), (SELECT course_id FROM courses WHERE slug = 'contorno'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Caponata', 'Sweet and sour aubergine', 'Sicilian agrodolce: aubergine, celery, olives and capers in a sweet and sour tomato sauce.', 60, NULL, 4, 'assets/img/recipes/caponata.webp', 'A bowl of glossy aubergine caponata with olives and capers', 'assets/img/featured-caponata.webp', 3, 2, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 16 DAY),
  (17, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'dolce'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'medium'),
   'Tiramisù', 'Coffee and mascarpone layers', '"Pick me up": coffee-soaked biscuits and airy mascarpone cream from the Veneto.', 30, 'chill 6 hr', 6, 'assets/img/recipes/tiramisu.webp', 'A square of tiramisù dusted with cocoa', NULL, NULL, 3, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 17 DAY),
  (18, (SELECT cuisine_id FROM cuisines WHERE slug = 'north'), (SELECT course_id FROM courses WHERE slug = 'dolce'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'easy'),
   'Panna cotta', 'Set vanilla cream', '"Cooked cream" from Piedmont with a gentle wobble, served with fresh berries.', 20, 'set 4 hr', 4, 'assets/img/recipes/panna-cotta.webp', 'A turned-out panna cotta with berries', NULL, NULL, NULL, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 18 DAY),
  (19, (SELECT cuisine_id FROM cuisines WHERE slug = 'islands'), (SELECT course_id FROM courses WHERE slug = 'dolce'), (SELECT difficulty_id FROM difficulty_levels WHERE slug = 'hard'),
   'Cannoli siciliani', 'Crisp shells with ricotta', 'Blistered fried shells filled at the last minute with sweet ricotta, chocolate and orange.', 60, NULL, 6, 'assets/img/recipes/cannoli-siciliani.webp', 'Cannoli filled with ricotta and dipped in chocolate chips', NULL, NULL, 3, TIMESTAMP('2026-11-01 09:00:00') + INTERVAL 19 DAY);

-- 1. Bruschetta al pomodoro
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Slices of rustic bread'), 1, NULL, 2, NULL, 2, NULL, NULL),
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Ripe plum tomatoes'), 2, 'diced', 75, (SELECT unit_id FROM units WHERE code = 'g'), 2.6, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Garlic clove'), 3, 'halved', 0.25, NULL, 0.25, NULL, NULL),
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 4, 'torn', 2, NULL, 2, NULL, NULL),
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 5, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (1, (SELECT ingredient_id FROM ingredients WHERE name = 'Salt'), 6, NULL, NULL, NULL, NULL, NULL, 'To taste');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (1, 1, 'Mix {1} of diced tomato with the basil, half the olive oil and a pinch of salt. Leave it to rest so the juices come out.', 10),
  (1, 2, 'Toast or grill {0} slices of bread until golden and a little charred at the edges.', 3),
  (1, 3, 'Rub the hot toast with the cut side of the garlic. The rough surface grates it like a cheese grater.', NULL),
  (1, 4, 'Spoon the tomatoes on top, drizzle with the rest of the oil and serve straight away.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (1, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegan'));

-- 2. Insalata caprese
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Ripe tomatoes'), 1, 'sliced', 125, (SELECT unit_id FROM units WHERE code = 'g'), 4.4, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Buffalo mozzarella'), 2, 'sliced', 60, (SELECT unit_id FROM units WHERE code = 'g'), 2.1, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 3, NULL, 3, NULL, 3, NULL, NULL),
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 4, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Dried oregano'), 5, NULL, 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (2, (SELECT ingredient_id FROM ingredients WHERE name = 'Salt'), 6, NULL, NULL, NULL, NULL, NULL, 'To taste');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (2, 1, 'Slice {0} of tomato and {1} of mozzarella about 1 cm thick.', NULL),
  (2, 2, 'Overlap them on a plate, alternating tomato and mozzarella, and tuck in the basil.', NULL),
  (2, 3, 'Season with salt and {4} of oregano, then pour over the olive oil just before serving.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (2, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian')),
  (2, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 3. Arancini
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Arborio rice'), 1, NULL, 50, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Hot vegetable stock'), 2, NULL, 150, (SELECT unit_id FROM units WHERE code = 'ml'), 0.6, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Saffron threads'), 3, NULL, 1, (SELECT unit_id FROM units WHERE code = 'pinch'), 1, (SELECT unit_id FROM units WHERE code = 'pinch'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Parmigiano Reggiano'), 4, 'grated', 10, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Mozzarella'), 5, 'small cubes', 20, (SELECT unit_id FROM units WHERE code = 'g'), 0.7, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Frozen peas'), 6, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Eggs'), 7, 'beaten', 0.33, NULL, 0.33, NULL, NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Dried breadcrumbs'), 8, NULL, 20, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (3, (SELECT ingredient_id FROM ingredients WHERE name = 'Sunflower oil'), 9, 'for frying', NULL, NULL, NULL, NULL, 'For frying');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (3, 1, 'Simmer {0} of rice in {1} of stock with the saffron until all the liquid is absorbed.', 18),
  (3, 2, 'Stir in {3} of Parmigiano, spread the rice on a tray and let it cool completely.', 30),
  (3, 3, 'With wet hands, shape a ball of rice, press a hollow in it, fill with mozzarella and peas, and close it up.', NULL),
  (3, 4, 'Roll each ball in the beaten eggs ({6} in total), then in {7} of breadcrumbs.', NULL),
  (3, 5, 'Fry in oil at 175°C, a few at a time, until deep golden all over. Drain on kitchen paper.', 5);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (3, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 4. Farinata
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Chickpea flour'), 1, NULL, 50, (SELECT unit_id FROM units WHERE code = 'g'), 0.4, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Cold water'), 2, NULL, 150, (SELECT unit_id FROM units WHERE code = 'ml'), 0.6, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 3, NULL, 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Fine salt'), 4, NULL, 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Rosemary needles'), 5, 'chopped', 0.5, (SELECT unit_id FROM units WHERE code = 'tsp'), 0.5, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (4, (SELECT ingredient_id FROM ingredients WHERE name = 'Black pepper'), 6, NULL, NULL, NULL, NULL, NULL, 'To taste');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (4, 1, 'Whisk {0} of chickpea flour into {1} of water until smooth. Cover and leave to rest.', 240),
  (4, 2, 'Skim off any foam. Heat the oven to its hottest setting with a large tin and {2} of oil inside.', 10),
  (4, 3, 'Stir {3} of salt into the batter, pour it into the hot oiled tin and scatter over the rosemary.', NULL),
  (4, 4, 'Bake until set and golden with crisp edges.', 15),
  (4, 5, 'Grind over black pepper, cut into wedges and eat warm.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (4, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegan')),
  (4, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 5. Spaghetti alla carbonara
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Spaghetti'), 1, NULL, 100, (SELECT unit_id FROM units WHERE code = 'g'), 3.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Guanciale'), 2, 'cut into strips', 40, (SELECT unit_id FROM units WHERE code = 'g'), 1.4, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Egg yolks'), 3, NULL, 1, NULL, 1, NULL, NULL),
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Whole egg'), 4, NULL, 0.25, NULL, 0.25, NULL, NULL),
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Pecorino Romano'), 5, 'finely grated', 25, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (5, (SELECT ingredient_id FROM ingredients WHERE name = 'Black pepper'), 6, 'freshly ground', 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (5, 1, 'Bring a large pot of salted water to the boil.', 10),
  (5, 2, 'Fry {1} of guanciale in a dry pan over a medium heat until the fat runs and it turns crisp.', 6),
  (5, 3, 'Whisk {2} egg yolks and {3} whole egg with {4} of Pecorino and {5} of pepper.', NULL),
  (5, 4, 'Cook {0} of spaghetti until al dente. Keep a mug of the cooking water.', 9),
  (5, 5, 'Take the pan off the heat. Toss the pasta in the guanciale fat, add the egg mixture and a splash of water, and stir fast until creamy, not scrambled.', NULL);

-- 6. Cacio e pepe
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (6, (SELECT ingredient_id FROM ingredients WHERE name = 'Tonnarelli or spaghetti'), 1, NULL, 100, (SELECT unit_id FROM units WHERE code = 'g'), 3.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (6, (SELECT ingredient_id FROM ingredients WHERE name = 'Pecorino Romano'), 2, 'finely grated', 50, (SELECT unit_id FROM units WHERE code = 'g'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (6, (SELECT ingredient_id FROM ingredients WHERE name = 'Black peppercorns'), 3, 'freshly cracked', 0.5, (SELECT unit_id FROM units WHERE code = 'tsp'), 0.5, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (6, (SELECT ingredient_id FROM ingredients WHERE name = 'Salt'), 4, 'for the pasta water', NULL, NULL, NULL, NULL, 'To taste');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (6, 1, 'Bring a large pot of water to the boil. Salt it lightly, because Pecorino is already salty.', 10),
  (6, 2, 'Toast {2} of cracked pepper in a dry, wide pan for 1 minute, until it smells fragrant.', 1),
  (6, 3, 'Cook {0} of pasta for 2 minutes less than the packet says. Keep a mug of the cooking water.', 8),
  (6, 4, 'Mix {1} of Pecorino with a few spoons of cool water to make a thick, smooth paste.', NULL),
  (6, 5, 'Move the pasta and a splash of its water into the pepper pan. Off the heat, add the cheese paste and toss fast until creamy. Serve at once.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (6, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 7. Risotto alla Milanese
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Carnaroli or arborio rice'), 1, NULL, 80, (SELECT unit_id FROM units WHERE code = 'g'), 0.4, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Hot chicken or vegetable stock'), 2, NULL, 250, (SELECT unit_id FROM units WHERE code = 'ml'), 1, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Small onion'), 3, 'finely chopped', 0.25, NULL, 0.25, NULL, NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Butter'), 4, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Dry white wine'), 5, NULL, 20, (SELECT unit_id FROM units WHERE code = 'ml'), 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Saffron threads'), 6, NULL, 1, (SELECT unit_id FROM units WHERE code = 'pinch'), 1, (SELECT unit_id FROM units WHERE code = 'pinch'), NULL),
  (7, (SELECT ingredient_id FROM ingredients WHERE name = 'Parmigiano Reggiano'), 7, 'grated', 15, (SELECT unit_id FROM units WHERE code = 'g'), 3, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (7, 1, 'Soften {2} small onion, finely chopped, in half of the butter without letting it brown.', 5),
  (7, 2, 'Add {0} of rice and toast it, stirring, until the grains look glassy.', 2),
  (7, 3, 'Pour in {4} of wine and let it bubble away.', 1),
  (7, 4, 'Add {1} of hot stock a ladle at a time, stirring, and waiting until each ladle is absorbed. Add the saffron halfway.', 18),
  (7, 5, 'Off the heat, beat in the rest of the butter and {6} of Parmigiano. Cover and rest for 2 minutes, then serve.', 2);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (7, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 8. Trofie al pesto
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Trofie pasta'), 1, NULL, 100, (SELECT unit_id FROM units WHERE code = 'g'), 3.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 2, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 0.75, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Pine nuts'), 3, NULL, 8, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Garlic clove'), 4, NULL, 0.25, NULL, 0.25, NULL, NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Parmigiano Reggiano'), 5, 'grated', 10, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Pecorino Sardo'), 6, 'grated', 5, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (8, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 7, NULL, 30, (SELECT unit_id FROM units WHERE code = 'ml'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (8, 1, 'Pound {3} garlic clove and {2} of pine nuts to a paste in a mortar.', NULL),
  (8, 2, 'Add {1} of basil a little at a time with a pinch of coarse salt, grinding with a circular motion.', NULL),
  (8, 3, 'Stir in {4} of Parmigiano and {5} of Pecorino, then {6} of olive oil.', NULL),
  (8, 4, 'Cook {0} of trofie in salted water until al dente.', 10),
  (8, 5, 'Loosen the pesto with a spoon of pasta water and toss it with the pasta off the heat, so the basil stays green.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (8, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 9. Pasta alla Norma
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Rigatoni'), 1, NULL, 100, (SELECT unit_id FROM units WHERE code = 'g'), 3.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Aubergine'), 2, 'cubed', 100, (SELECT unit_id FROM units WHERE code = 'g'), 3.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Tomato passata'), 3, NULL, 125, (SELECT unit_id FROM units WHERE code = 'ml'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Garlic clove'), 4, 'sliced', 0.25, NULL, 0.25, NULL, NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Olive oil'), 5, NULL, 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 6, NULL, 2, NULL, 2, NULL, NULL),
  (9, (SELECT ingredient_id FROM ingredients WHERE name = 'Ricotta salata'), 7, 'grated', 15, (SELECT unit_id FROM units WHERE code = 'g'), 3, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (9, 1, 'Fry {1} of aubergine in {4} of oil until golden on all sides. Drain on kitchen paper.', 8),
  (9, 2, 'In the same pan, soften the garlic, then add {2} of passata and simmer.', 15),
  (9, 3, 'Cook {0} of rigatoni until al dente.', 11),
  (9, 4, 'Toss the pasta with the sauce and half of the aubergine.', NULL),
  (9, 5, 'Serve topped with the rest of the aubergine, basil and {6} of ricotta salata.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (9, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 10. Lasagne alla Bolognese
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Fresh egg lasagne sheets'), 1, NULL, 2, NULL, 2, NULL, NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Beef mince'), 2, NULL, 70, (SELECT unit_id FROM units WHERE code = 'g'), 2.5, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Pork mince'), 3, NULL, 30, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Onion'), 4, 'carrot and celery, finely diced', 40, (SELECT unit_id FROM units WHERE code = 'g'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Dry white wine'), 5, NULL, 20, (SELECT unit_id FROM units WHERE code = 'ml'), 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Tomato passata'), 6, NULL, 80, (SELECT unit_id FROM units WHERE code = 'ml'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Milk'), 7, 'for the béchamel', 160, (SELECT unit_id FROM units WHERE code = 'ml'), 0.66, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Butter'), 8, NULL, 10, (SELECT unit_id FROM units WHERE code = 'g'), 0.75, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Plain flour'), 9, NULL, 10, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (10, (SELECT ingredient_id FROM ingredients WHERE name = 'Parmigiano Reggiano'), 10, 'grated', 15, (SELECT unit_id FROM units WHERE code = 'g'), 3, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (10, 1, 'Cook {3} of diced onion, carrot and celery gently in a little oil until soft.', 10),
  (10, 2, 'Add {1} of beef and {2} of pork and brown well, breaking it up.', 10),
  (10, 3, 'Pour in {4} of wine and let it evaporate, then add {5} of passata.', 2),
  (10, 4, 'Cover and simmer the ragù very gently, stirring now and then.', 120),
  (10, 5, 'For the béchamel, melt {7} of butter, stir in {8} of flour, then whisk in {6} of milk until thick.', 8),
  (10, 6, 'Layer pasta, ragù, béchamel and Parmigiano, finishing with béchamel and cheese. Bake at 180°C.', 35),
  (10, 7, 'Rest for 10 minutes before cutting, so the layers hold.', 10);

-- 11. Ribollita
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Cooked cannellini beans'), 1, NULL, 80, (SELECT unit_id FROM units WHERE code = 'g'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Cavolo nero'), 2, 'shredded', 60, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Onion'), 3, 'carrot and celery, diced', 60, (SELECT unit_id FROM units WHERE code = 'g'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Chopped tomatoes'), 4, NULL, 50, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Stale rustic bread'), 5, 'torn', 40, (SELECT unit_id FROM units WHERE code = 'g'), 1.4, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Vegetable stock'), 6, NULL, 250, (SELECT unit_id FROM units WHERE code = 'ml'), 1, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (11, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 7, NULL, 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1.5, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (11, 1, 'Soften {2} of onion, carrot and celery in half the oil.', 10),
  (11, 2, 'Add {3} of tomatoes, {1} of cavolo nero, half the beans and {5} of stock. Simmer gently.', 60),
  (11, 3, 'Mash the rest of the beans and stir them in to thicken the soup.', 10),
  (11, 4, 'Layer the soup with {4} of bread in a pot and leave it to soak, ideally overnight.', NULL),
  (11, 5, 'Reboil ("ribollire") the soup until thick, then serve with the rest of the olive oil poured over.', 20);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (11, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegan'));

-- 12. Pizza Margherita
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Tipo 00 flour'), 1, NULL, 125, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Cold water'), 2, NULL, 80, (SELECT unit_id FROM units WHERE code = 'ml'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Fresh yeast'), 3, NULL, 1, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Fine salt'), 4, NULL, 3, (SELECT unit_id FROM units WHERE code = 'g'), 0.5, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Tinned San Marzano tomatoes'), 5, 'crushed', 60, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Fior di latte mozzarella'), 6, 'torn', 60, (SELECT unit_id FROM units WHERE code = 'g'), 2.1, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 7, NULL, 3, NULL, 3, NULL, NULL),
  (12, (SELECT ingredient_id FROM ingredients WHERE name = 'Extra-virgin olive oil'), 8, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (12, 1, 'Mix {0} of flour, {1} of water and {2} of yeast. Add {3} of salt and knead until smooth.', 10),
  (12, 2, 'Cover and leave the dough in the fridge to rise slowly.', 1440),
  (12, 3, 'Shape into balls and leave them at room temperature until soft and puffy.', 120),
  (12, 4, 'Heat the oven to its hottest setting with a tray or stone inside.', 45),
  (12, 5, 'Stretch each ball by hand, spread with {4} of crushed tomatoes and bake.', 8),
  (12, 6, 'Add {5} of mozzarella halfway through. Finish with basil and a thread of olive oil.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (12, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 13. Osso buco
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Veal shank slice'), 1, '4 cm thick', 1, NULL, 1, NULL, NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Rice flour'), 2, 'for dusting', 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Butter'), 3, NULL, 10, (SELECT unit_id FROM units WHERE code = 'g'), 0.75, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Onion'), 4, 'carrot and celery, diced', 40, (SELECT unit_id FROM units WHERE code = 'g'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Dry white wine'), 5, NULL, 40, (SELECT unit_id FROM units WHERE code = 'ml'), 2.75, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Stock'), 6, NULL, 100, (SELECT unit_id FROM units WHERE code = 'ml'), 0.4, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Lemon'), 7, 'zest only', 0.25, NULL, 0.25, NULL, NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Parsley'), 8, 'finely chopped', 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (13, (SELECT ingredient_id FROM ingredients WHERE name = 'Garlic clove'), 9, 'very finely chopped', 0.25, NULL, 0.25, NULL, NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (13, 1, 'Tie each shank with string so it keeps its shape, dust in {1} of rice flour and brown in {2} of butter.', 8),
  (13, 2, 'Lift out the meat. Soften {3} of diced vegetables in the same pan.', 8),
  (13, 3, 'Return the meat, pour in {4} of wine and let it reduce.', 3),
  (13, 4, 'Add {5} of stock, cover and braise on the lowest heat, turning once.', 120),
  (13, 5, 'Mix the zest of {6} lemon with {7} of parsley and {8} garlic clove to make gremolata. Scatter it over just before serving.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (13, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 14. Saltimbocca alla Romana
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Thin veal escalopes'), 1, NULL, 2, NULL, 2, NULL, NULL),
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Slices of prosciutto crudo'), 2, NULL, 2, NULL, 2, NULL, NULL),
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Sage leaves'), 3, NULL, 2, NULL, 2, NULL, NULL),
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Plain flour'), 4, 'for dusting', 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Butter'), 5, NULL, 10, (SELECT unit_id FROM units WHERE code = 'g'), 0.75, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (14, (SELECT ingredient_id FROM ingredients WHERE name = 'Dry white wine'), 6, NULL, 30, (SELECT unit_id FROM units WHERE code = 'ml'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (14, 1, 'Flatten {0} veal escalopes between sheets of baking paper until thin.', NULL),
  (14, 2, 'Lay a slice of prosciutto and a sage leaf on each escalope and pin them with a cocktail stick.', NULL),
  (14, 3, 'Dust the underside with {3} of flour and fry in {4} of butter, prosciutto side up first.', 4),
  (14, 4, 'Pour in {5} of wine, let it bubble for a minute and spoon the sauce over the meat.', 1);

-- 15. Parmigiana di melanzane
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Aubergine'), 1, NULL, 200, (SELECT unit_id FROM units WHERE code = 'g'), 7, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Tomato passata'), 2, NULL, 125, (SELECT unit_id FROM units WHERE code = 'ml'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Mozzarella'), 3, 'sliced', 50, (SELECT unit_id FROM units WHERE code = 'g'), 1.75, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Parmigiano Reggiano'), 4, 'grated', 20, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Basil leaves'), 5, NULL, 3, NULL, 3, NULL, NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Olive oil'), 6, 'for frying', 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (15, (SELECT ingredient_id FROM ingredients WHERE name = 'Garlic clove'), 7, NULL, 0.25, NULL, 0.25, NULL, NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (15, 1, 'Slice {0} of aubergine 1 cm thick, salt it and leave it in a colander.', 30),
  (15, 2, 'Pat dry and fry in {5} of oil until golden on both sides.', 10),
  (15, 3, 'Simmer {1} of passata with the garlic and half the basil.', 15),
  (15, 4, 'Layer sauce, aubergine, {2} of mozzarella and {3} of Parmigiano, ending with sauce and cheese. Bake at 180°C.', 35),
  (15, 5, 'Rest before cutting so the slices hold together.', 15);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (15, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 16. Caponata
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Aubergine'), 1, 'cubed', 125, (SELECT unit_id FROM units WHERE code = 'g'), 4.4, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Celery'), 2, 'sliced', 40, (SELECT unit_id FROM units WHERE code = 'g'), 1.4, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Onion'), 3, 'sliced', 0.25, NULL, 0.25, NULL, NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Tomato passata'), 4, NULL, 60, (SELECT unit_id FROM units WHERE code = 'ml'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Green olives'), 5, 'pitted', 15, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Capers'), 6, 'rinsed', 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Red wine vinegar'), 7, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Sugar'), 8, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (16, (SELECT ingredient_id FROM ingredients WHERE name = 'Olive oil'), 9, NULL, 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (16, 1, 'Fry {0} of aubergine in {8} of oil until golden. Set aside.', 10),
  (16, 2, 'Soften {1} of celery and {2} sliced onion in the same pan.', 8),
  (16, 3, 'Add {3} of passata, {4} of olives and {5} of capers and simmer.', 10),
  (16, 4, 'Stir in {6} of vinegar and {7} of sugar and let the sharpness cook off.', 2),
  (16, 5, 'Return the aubergine, then leave it to cool. Caponata tastes best at room temperature.', 30);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (16, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegan')),
  (16, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 17. Tiramisù
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Mascarpone'), 1, NULL, 85, (SELECT unit_id FROM units WHERE code = 'g'), 3, (SELECT unit_id FROM units WHERE code = 'oz'), NULL),
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Very fresh eggs'), 2, 'separated', 0.5, NULL, 0.5, NULL, NULL),
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Caster sugar'), 3, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Savoiardi biscuits'), 4, NULL, 4, NULL, 4, NULL, NULL),
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Espresso'), 5, 'cooled', 60, (SELECT unit_id FROM units WHERE code = 'ml'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (17, (SELECT ingredient_id FROM ingredients WHERE name = 'Cocoa powder'), 6, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (17, 1, 'Whisk the yolks of {1} eggs with {2} of sugar until pale and thick.', 4),
  (17, 2, 'Beat in {0} of mascarpone until smooth.', NULL),
  (17, 3, 'Whisk the whites to stiff peaks and fold them gently into the cream.', NULL),
  (17, 4, 'Dip {3} savoiardi in {4} of espresso for one second each and lay them in a dish.', NULL),
  (17, 5, 'Layer biscuits and cream twice, then chill.', 360),
  (17, 6, 'Dust with {5} of cocoa just before serving.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (17, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- 18. Panna cotta
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Double cream'), 1, NULL, 125, (SELECT unit_id FROM units WHERE code = 'ml'), 0.5, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Whole milk'), 2, NULL, 25, (SELECT unit_id FROM units WHERE code = 'ml'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Caster sugar'), 3, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Gelatine leaves'), 4, NULL, 0.5, NULL, 0.5, NULL, NULL),
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Vanilla pod'), 5, 'split', 0.25, NULL, 0.25, NULL, NULL),
  (18, (SELECT ingredient_id FROM ingredients WHERE name = 'Fresh berries'), 6, 'to serve', 40, (SELECT unit_id FROM units WHERE code = 'g'), 0.25, (SELECT unit_id FROM units WHERE code = 'cup'), NULL);
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (18, 1, 'Soak {3} gelatine leaves in cold water until soft.', 5),
  (18, 2, 'Warm {0} of cream, {1} of milk, {2} of sugar and the vanilla seeds until just below a simmer.', 5),
  (18, 3, 'Squeeze out the gelatine and stir it into the warm cream until dissolved.', NULL),
  (18, 4, 'Pour into small moulds and chill until set.', 240),
  (18, 5, 'Dip each mould in hot water for a few seconds, turn out and serve with {5} of berries.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (18, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'gluten_free'));

-- 19. Cannoli siciliani
INSERT IGNORE INTO recipe_ingredients (recipe_id, ingredient_id, sort_order, preparation, metric_qty, metric_unit_id, us_qty, us_unit_id, note) VALUES
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Plain flour'), 1, NULL, 40, (SELECT unit_id FROM units WHERE code = 'g'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Marsala wine'), 2, NULL, 10, (SELECT unit_id FROM units WHERE code = 'ml'), 2, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Butter'), 3, 'soft', 5, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Caster sugar'), 4, NULL, 1, (SELECT unit_id FROM units WHERE code = 'tsp'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Sheep’s milk ricotta'), 5, 'well drained', 80, (SELECT unit_id FROM units WHERE code = 'g'), 0.33, (SELECT unit_id FROM units WHERE code = 'cup'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Icing sugar'), 6, NULL, 15, (SELECT unit_id FROM units WHERE code = 'g'), 2, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Dark chocolate chips'), 7, NULL, 10, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tbsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Candied orange peel'), 8, 'chopped', 5, (SELECT unit_id FROM units WHERE code = 'g'), 1, (SELECT unit_id FROM units WHERE code = 'tsp'), NULL),
  (19, (SELECT ingredient_id FROM ingredients WHERE name = 'Sunflower oil'), 9, 'for frying', NULL, NULL, NULL, NULL, 'For frying');
INSERT IGNORE INTO recipe_steps (recipe_id, step_number, instruction, time_minutes) VALUES
  (19, 1, 'Knead {0} of flour, {3} of sugar, {2} of butter and {1} of Marsala into a firm dough. Wrap and rest.', 30),
  (19, 2, 'Roll the dough very thin, cut 10 cm circles and wrap them around cannoli tubes.', NULL),
  (19, 3, 'Fry until blistered and golden, then slide off the tubes and cool.', 2),
  (19, 4, 'Beat {4} of ricotta with {5} of icing sugar, then fold in {6} of chocolate and {7} of orange peel.', NULL),
  (19, 5, 'Fill the shells just before serving, so they stay crisp.', NULL);
INSERT IGNORE INTO recipe_dietary_preferences (recipe_id, dietary_id) VALUES
  (19, (SELECT dietary_id FROM dietary_preferences WHERE slug = 'vegetarian'));

-- =====================================================================
-- SAMPLE DATA (stage 9d): a community-driven homepage.
-- The homepage's "Most shared" spotlight ranks recipes by how often they
-- are shared in the Community Cookbook, and "Culinary trends" shows the
-- posts with the most likes + comments. These rows make both rankings
-- visible on a fresh import:
--   shares (posts 10-15): Pizza Margherita 3x, Cacio e pepe 2x, Arancini 1x;
--   trend posts (16-21): the six topics of the old editorial trends, now
--   written by the sample members, with 10, 8, 7, 4, 3 and 2 likes + comments.
-- INSERT IGNORE with fixed post ids and members found by email: running
-- the script again adds nothing. The comments and likes are only added to
-- these posts while they still belong to a sample member.
-- =====================================================================

-- ---------- Recipes shared from the collection --------------------------
-- A shared recipe is a 'recipe' post with recipe_id set and no
-- community_recipes row (stage 9b); its cuisine is the recipe's.
INSERT IGNORE INTO community_posts (post_id, user_id, cuisine_id, type, title, body, image_path, image_alt, is_featured, created_at, recipe_id) VALUES
  (10, (SELECT user_id FROM users WHERE email = 'giulia@example.com'),    3, 'recipe', 'Pizza Margherita', 'The 24-hour dough is worth the wait. My oven only reaches 250°C, so I bake it on an upturned tray, heated for half an hour.', NULL, NULL, FALSE, '2026-11-02 19:10:00', 12),
  (11, (SELECT user_id FROM users WHERE email = 'marco@example.com'),     3, 'recipe', 'Pizza Margherita', 'As a Neapolitan I am fussy about pizza, and this one passes. Tear the mozzarella and let it drain first.', NULL, NULL, FALSE, '2026-11-06 20:30:00', 12),
  (12, (SELECT user_id FROM users WHERE email = 'tom@example.com'),       3, 'recipe', 'Pizza Margherita', 'First pizza I have ever made from scratch. The kids want it every Friday now.', NULL, NULL, FALSE, '2026-11-09 18:45:00', 12),
  (13, (SELECT user_id FROM users WHERE email = 'luca@example.com'),      2, 'recipe', 'Cacio e pepe', 'Three ingredients and no cream. Keep the pan off the heat when the cheese goes in and it never turns lumpy.', NULL, NULL, FALSE, '2026-11-04 13:05:00', 6),
  (14, (SELECT user_id FROM users WHERE email = 'aisha@example.com'),     2, 'recipe', 'Cacio e pepe', 'My go-to dinner after a long day. Grate the Pecorino as fine as you can.', NULL, NULL, FALSE, '2026-11-08 21:15:00', 6),
  (15, (SELECT user_id FROM users WHERE email = 'francesca@example.com'), 4, 'recipe', 'Arancini', 'In Palermo we call them arancine, and they are round. Make the risotto the day before so it holds its shape.', NULL, NULL, FALSE, '2026-11-05 11:40:00', 3);

-- ---------- The old trend topics, as members' posts ---------------------
-- They use the photos the editorial trends had (assets/img/trends/).
INSERT IGNORE INTO community_posts (post_id, user_id, cuisine_id, type, title, body, image_path, image_alt, is_featured, created_at) VALUES
  (16, (SELECT user_id FROM users WHERE email = 'aisha@example.com'),     2, 'story',  'Cucina povera is back',
      'In Florence my landlady never threw bread away. Stale loaves became ribollita in winter and panzanella in summer. Now I cook the same way in Leeds: it costs very little and tastes like a holiday.',
      'assets/img/trends/trend-cucina-povera.webp', 'A pan of bread and tomato salad', FALSE, '2026-10-12 18:20:00'),
  (17, (SELECT user_id FROM users WHERE email = 'elena@example.com'),     1, 'recipe', 'Pumpkin season in Mantua',
      'Tortelli di zucca are a northern autumn classic: pumpkin, amaretti and mostarda wrapped in fresh pasta. Make the filling a day ahead so it firms up.',
      'assets/img/trends/trend-pumpkin-pasta.webp', 'Trays of fresh pumpkin-filled pasta', FALSE, '2026-10-06 16:30:00'),
  (18, (SELECT user_id FROM users WHERE email = 'paolo@example.com'),     1, 'tip',    'Why the pasta shape matters',
      'Ridged rigatoni hold a chunky ragù; smooth linguine suit olive oil and seafood. Match a thick sauce with a short, hollow shape and a light sauce with a long, thin one.',
      'assets/img/trends/trend-pasta-shapes.webp', 'Five dried pasta shapes in a row', FALSE, '2026-09-29 12:15:00'),
  (19, (SELECT user_id FROM users WHERE email = 'tom@example.com'),       2, 'tip',    'Ancient grains in fresh pasta',
      'Swap a third of the flour for farro or spelt. The pasta tastes nutty and has a lovely rough surface that holds the sauce.',
      'assets/img/trends/trend-fresh-pasta.webp', 'Rolling out fresh pasta dough by hand', FALSE, '2026-09-22 10:05:00'),
  (20, (SELECT user_id FROM users WHERE email = 'luca@example.com'),      1, 'story',  'Aperitivo at home',
      'In Turin the evening starts at seven with a small glass and something salty. At home I keep it simple: olives, squares of focaccia and a bowl of crisps, and friends arrive hungry for dinner.',
      'assets/img/trends/trend-aperitivo.webp', 'Aperitivo drinks with bowls of nuts and snacks', FALSE, '2026-09-15 19:00:00'),
  (21, (SELECT user_id FROM users WHERE email = 'marco@example.com'),     3, 'tip',    'Nothing goes to waste',
      'Keep Parmigiano rinds, herb stalks and onion skins in a bag in the freezer. Simmer them for an hour and you have a rich broth for risotto and soup.',
      'assets/img/trends/trend-broth.webp', 'A clay pot of vegetable broth', FALSE, '2026-09-08 09:30:00');

INSERT IGNORE INTO culinary_stories (post_id, place) VALUES
  (16, 'Florence'), (20, 'Turin');

INSERT IGNORE INTO cooking_tips (post_id, topic) VALUES
  (18, 'technique'), (19, 'ingredients'), (21, 'zero_waste');

INSERT IGNORE INTO community_recipes (post_id, servings, time_minutes) VALUES
  (17, 4, 90);

INSERT IGNORE INTO community_recipe_ingredients (post_id, line_number, ingredient_text) VALUES
  (17, 1, '400 g fresh egg pasta sheets'), (17, 2, '600 g pumpkin, roasted and mashed'),
  (17, 3, '60 g amaretti biscuits, crushed'), (17, 4, '60 g Parmigiano, grated'),
  (17, 5, '2 tbsp mostarda, finely chopped'), (17, 6, 'Nutmeg, salt'),
  (17, 7, '80 g butter and a few sage leaves');

INSERT IGNORE INTO community_recipe_steps (post_id, step_number, instruction) VALUES
  (17, 1, 'Mix the pumpkin, amaretti, Parmigiano, mostarda and a pinch of nutmeg. Season and chill overnight.'),
  (17, 2, 'Cut the pasta into squares, put a spoonful of filling on each and fold into triangles.'),
  (17, 3, 'Cook in salted water for 3 to 4 minutes, until they float.'),
  (17, 4, 'Serve with butter melted with sage and more Parmigiano.');

-- ---------- Comments and likes on the posts above -----------------------
-- Comments have no fixed id, so NOT EXISTS stops a second copy.
INSERT INTO comments (post_id, user_id, body, created_at)
SELECT c.post_id, u.user_id, c.body, c.created_at
FROM (
            SELECT 16 AS post_id, 'tom@example.com' AS email, 'Made ribollita with the end of a loaf this weekend. Never buying croutons again.' AS body, '2026-10-12 21:05:00' AS created_at
  UNION ALL SELECT 16, 'giulia@example.com',    'My nonna would agree with every word.', '2026-10-13 08:40:00'
  UNION ALL SELECT 16, 'luca@example.com',      'Pappa al pomodoro is another good one for stale bread.', '2026-10-13 12:10:00'
  UNION ALL SELECT 16, 'elena@example.com',     'In Trentino we make canederli, bread dumplings, for the same reason.', '2026-10-14 19:25:00'
  UNION ALL SELECT 17, 'francesca@example.com', 'Where do you find mostarda outside Italy?', '2026-10-06 20:00:00'
  UNION ALL SELECT 17, 'luca@example.com',      'Italian delis usually have it in jars. Worth looking for.', '2026-10-07 09:15:00'
  UNION ALL SELECT 17, 'aisha@example.com',     'Made these with butternut squash and they were lovely.', '2026-10-09 18:50:00'
  UNION ALL SELECT 18, 'marco@example.com',     'And never break spaghetti in half!', '2026-09-29 18:30:00'
  UNION ALL SELECT 18, 'aisha@example.com',     'This explains why my pesto slid off the penne.', '2026-09-30 13:00:00'
  UNION ALL SELECT 19, 'giulia@example.com',    'Farro orecchiette are a Puglia favourite too.', '2026-09-23 10:20:00'
  UNION ALL SELECT 20, 'marco@example.com',     'Taralli are a must with the olives.', '2026-09-16 18:05:00'
) AS c
JOIN users u ON u.email = c.email
JOIN community_posts p ON p.post_id = c.post_id
JOIN users author ON author.user_id = p.user_id AND author.email LIKE '%@example.com' AND author.password_hash = '!'
WHERE NOT EXISTS (SELECT 1 FROM comments k WHERE k.post_id = c.post_id AND k.user_id = u.user_id AND k.body = c.body);

INSERT IGNORE INTO post_likes (user_id, post_id)
SELECT u.user_id, l.post_id
FROM users u
JOIN (
            SELECT 'giulia@example.com' AS email, 16 AS post_id UNION ALL SELECT 'paolo@example.com', 16
  UNION ALL SELECT 'francesca@example.com', 16 UNION ALL SELECT 'marco@example.com', 16
  UNION ALL SELECT 'elena@example.com', 16     UNION ALL SELECT 'luca@example.com', 16
  UNION ALL SELECT 'giulia@example.com', 17    UNION ALL SELECT 'paolo@example.com', 17
  UNION ALL SELECT 'marco@example.com', 17     UNION ALL SELECT 'aisha@example.com', 17
  UNION ALL SELECT 'tom@example.com', 17       UNION ALL SELECT 'giulia@example.com', 18
  UNION ALL SELECT 'francesca@example.com', 18 UNION ALL SELECT 'elena@example.com', 18
  UNION ALL SELECT 'luca@example.com', 18      UNION ALL SELECT 'tom@example.com', 18
  UNION ALL SELECT 'elena@example.com', 19     UNION ALL SELECT 'paolo@example.com', 19
  UNION ALL SELECT 'luca@example.com', 19      UNION ALL SELECT 'tom@example.com', 20
  UNION ALL SELECT 'aisha@example.com', 20     UNION ALL SELECT 'giulia@example.com', 21
  UNION ALL SELECT 'francesca@example.com', 21 UNION ALL SELECT 'paolo@example.com', 10
  UNION ALL SELECT 'elena@example.com', 10     UNION ALL SELECT 'paolo@example.com', 13
  UNION ALL SELECT 'giulia@example.com', 15
) AS l ON l.email = u.email
JOIN community_posts p ON p.post_id = l.post_id
JOIN users author ON author.user_id = p.user_id AND author.email LIKE '%@example.com' AND author.password_hash = '!';
