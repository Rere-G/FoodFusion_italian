-- FoodFusion database: install script (34 tables, 41 relationships)
--
-- How to run it (XAMPP, with MySQL started in the Control Panel):
--   phpMyAdmin > Import > choose this file > Import
--   or:  C:\xampp\mysql\bin\mysql.exe -u root < sql\foodfusion.sql
--
-- The tables are the same as docs/foodfusion-erd.sql (the ERD), in the same
-- order, so each table only refers to tables created before it.
-- CREATE TABLE IF NOT EXISTS makes the script safe to run again: tables that
-- already exist, and the member accounts in them, are left alone.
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
  title_it VARCHAR(100) NOT NULL,
  description TEXT NULL,
  event_date DATE NOT NULL,
  start_time TIME NOT NULL,
  location VARCHAR(100) NOT NULL,
  capacity SMALLINT UNSIGNED NULL,
  image_path VARCHAR(255) NULL,
  PRIMARY KEY (event_id),
  FOREIGN KEY (host_member_id) REFERENCES team_members (member_id) ON DELETE SET NULL,
  FOREIGN KEY (cuisine_id) REFERENCES cuisines (cuisine_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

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
