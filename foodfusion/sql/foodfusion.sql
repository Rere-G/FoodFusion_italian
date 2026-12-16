-- FoodFusion database: install script (34 tables, 42 relationships)
--
-- How to run it (XAMPP, with MySQL started in the Control Panel):
--   phpMyAdmin > Import > choose this file > Import
--   or:  C:\xampp\mysql\bin\mysql.exe -u root --default-character-set=utf8mb4 < sql\foodfusion.sql
--
-- The tables are the same as docs/foodfusion-erd.sql (the ERD), in the same
-- order, so each table only refers to tables created before it.
-- CREATE TABLE IF NOT EXISTS makes the script safe to run again: tables that
-- already exist, and the member accounts in them, are left alone.
-- The SAMPLE DATA section at the end adds the regions, fictional sample
-- members, community posts and upcoming events (INSERT IGNORE, so it is
-- also safe to run again).
--
-- Task 2 (secure registration and login) uses section 1:
--   users           one row per member. password_hash holds the output of
--                   PHP password_hash() (bcrypt), never the password itself.
--                   failed_attempts and lockout_until drive the lockout:
--                   3 wrong passwords, then logging in is paused for 3 minutes.
--   login_attempts  a log of every login try (who, from where, success or not)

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
  PRIMARY KEY (recipe_id),
  UNIQUE KEY uq_recipes_1 (cuisine_id, map_pick_order),
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id),
  FOREIGN KEY (course_id) REFERENCES courses (course_id),
  FOREIGN KEY (difficulty_id) REFERENCES difficulty_levels (difficulty_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
  PRIMARY KEY (post_id),
  FOREIGN KEY (user_id) REFERENCES users (user_id),
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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

-- ---------- 4. Team & news (3 tables) ----------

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

CREATE TABLE IF NOT EXISTS news_tags (
  tag_id TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(30) NOT NULL UNIQUE,
  icon VARCHAR(40) NOT NULL,
  PRIMARY KEY (tag_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS news_articles (
  news_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  author_member_id INT UNSIGNED NULL,
  tag_id TINYINT UNSIGNED NOT NULL,
  title VARCHAR(120) NOT NULL,
  summary VARCHAR(300) NOT NULL,
  body TEXT NULL,
  image_path VARCHAR(255) NULL,
  image_alt VARCHAR(255) NULL,
  published_on DATE NOT NULL,
  PRIMARY KEY (news_id),
  FOREIGN KEY (author_member_id) REFERENCES team_members (member_id) ON DELETE SET NULL,
  FOREIGN KEY (tag_id) REFERENCES news_tags (tag_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
