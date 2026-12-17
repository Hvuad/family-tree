-- A second database for the automated tests.
CREATE DATABASE IF NOT EXISTS family_tree_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
GRANT ALL PRIVILEGES ON family_tree_test.* TO 'family'@'%';
FLUSH PRIVILEGES;
