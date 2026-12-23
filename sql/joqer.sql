SET NAMES utf8mb4;

SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT;
SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS;
SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION;
SET NAMES utf8mb4;
SET @OLD_TIME_ZONE=@@TIME_ZONE;
SET TIME_ZONE='+00:00';
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO';
/*M!100616 SET @OLD_NOTE_VERBOSITY=@@NOTE_VERBOSITY, NOTE_VERBOSITY=0 */;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_accounts` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `character_id` int(11) NOT NULL DEFAULT 0,
  `iban` varchar(24) NOT NULL,
  `pin` varchar(12) DEFAULT NULL,
  `balance` bigint(20) NOT NULL DEFAULT 0,
  `is_default` tinyint(4) NOT NULL DEFAULT 0,
  `label` varchar(48) DEFAULT NULL,
  `holder_firstname` varchar(32) DEFAULT NULL,
  `holder_lastname` varchar(32) DEFAULT NULL,
  `locked_at` timestamp NULL DEFAULT NULL,
  `locked_reason` varchar(64) DEFAULT NULL,
  `overdraft` bigint(20) NOT NULL DEFAULT 0,
  `money_type` varchar(16) DEFAULT NULL,
  `account_type` varchar(24) DEFAULT NULL,
  `bank_type` int(11) DEFAULT NULL,
  `group_id` int(11) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `iban` (`iban`),
  KEY `character_id` (`character_id`),
  KEY `group_id` (`group_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_ad_templates` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `group_id` int(10) unsigned NOT NULL,
  `character_id` int(10) unsigned DEFAULT NULL,
  `name` varchar(32) NOT NULL,
  `message` text NOT NULL,
  `important` tinyint(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `group_id` (`group_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_animation_menus` (
  `ref` varchar(32) NOT NULL,
  `position` int(11) NOT NULL DEFAULT 0,
  `name` varchar(64) NOT NULL,
  PRIMARY KEY (`ref`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_animations` (
  `emote_id` int(11) NOT NULL,
  `ref` varchar(64) NOT NULL,
  `name` varchar(128) NOT NULL,
  `menu` varchar(32) DEFAULT NULL,
  `anim_dict` varchar(128) DEFAULT NULL,
  `anim_name` varchar(128) DEFAULT NULL,
  `anim_flags` int(11) DEFAULT NULL,
  `scenario` varchar(128) DEFAULT NULL,
  `image` varchar(255) DEFAULT NULL,
  `allowed_in_vehicle` tinyint(1) DEFAULT NULL,
  `duration` int(11) DEFAULT NULL,
  `blend` int(11) DEFAULT NULL,
  `props` longtext DEFAULT NULL,
  `shared_anim` longtext DEFAULT NULL,
  PRIMARY KEY (`emote_id`),
  UNIQUE KEY `ref` (`ref`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_bank_stores` (
  `name` varchar(64) NOT NULL,
  `data` longtext DEFAULT NULL,
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_bills` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `from_character_id` int(10) unsigned DEFAULT NULL,
  `from_group_id` int(10) unsigned DEFAULT NULL,
  `to_character_id` int(10) unsigned NOT NULL,
  `amount` int(11) NOT NULL,
  `reason` varchar(64) NOT NULL DEFAULT '',
  `paid` tinyint(1) NOT NULL DEFAULT 0,
  `refused` tinyint(1) NOT NULL DEFAULT 0,
  `cancelled` tinyint(1) NOT NULL DEFAULT 0,
  `created_epoch` int(11) NOT NULL,
  `paid_at` int(11) DEFAULT NULL,
  `mandatory` tinyint(1) NOT NULL DEFAULT 0,
  `hidden` tinyint(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `to_character_id` (`to_character_id`),
  KEY `from_character_id` (`from_character_id`),
  KEY `from_group_id` (`from_group_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_character_activity` (
  `character_id` int(10) unsigned NOT NULL,
  `loaded_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`character_id`),
  CONSTRAINT `fk_character_activity_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_characters` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `license` varchar(64) NOT NULL,
  `firstname` varchar(32) NOT NULL,
  `lastname` varchar(32) NOT NULL,
  `birthdate` varchar(10) NOT NULL,
  `sex` char(1) NOT NULL DEFAULT 'm',
  `position` longtext DEFAULT NULL,
  `cash` int(11) NOT NULL DEFAULT 0,
  `bank` int(11) NOT NULL DEFAULT 0,
  `appearance` longtext DEFAULT NULL,
  `hunger` float NOT NULL DEFAULT 100,
  `thirst` float NOT NULL DEFAULT 100,
  `is_dead` tinyint(1) NOT NULL DEFAULT 0,
  `inventory` longtext DEFAULT NULL,
  `meta` longtext DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `locked` tinyint(1) NOT NULL DEFAULT 0,
  `playtime` int(10) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  KEY `idx_license` (`license`),
  CONSTRAINT `fk_characters_user` FOREIGN KEY (`license`) REFERENCES `joqer_users` (`license`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_group_invites` (
  `group_id` int(10) unsigned NOT NULL,
  `character_id` int(10) unsigned NOT NULL,
  `invited_by` int(10) unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`group_id`,`character_id`),
  KEY `fk_group_invites_character` (`character_id`),
  CONSTRAINT `fk_group_invites_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_group_invites_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_group_members` (
  `group_id` int(10) unsigned NOT NULL,
  `character_id` int(10) unsigned NOT NULL,
  `rank_id` int(10) unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `duty` tinyint(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`group_id`,`character_id`),
  KEY `character_id` (`character_id`),
  CONSTRAINT `fk_group_members_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_group_members_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_group_ranks` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `group_id` int(10) unsigned NOT NULL,
  `name` varchar(64) NOT NULL,
  `rank` int(11) NOT NULL DEFAULT 0,
  `permissions` longtext DEFAULT NULL,
  `pay_amount` int(11) DEFAULT NULL,
  `pay_time` int(11) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `group_id` (`group_id`),
  CONSTRAINT `fk_group_ranks_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_groups` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(64) NOT NULL,
  `tag` varchar(16) DEFAULT NULL,
  `owner_character_id` int(10) unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `type` int(11) NOT NULL DEFAULT 5,
  `money` int(11) NOT NULL DEFAULT 0,
  `ads_week` varchar(8) DEFAULT NULL,
  `ads_used` int(11) NOT NULL DEFAULT 0,
  `is_default` tinyint(1) NOT NULL DEFAULT 0,
  `icon_url` varchar(255) DEFAULT NULL,
  `ads_limit` int(11) DEFAULT NULL,
  `color` int(11) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_markers` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(64) DEFAULT NULL,
  `action` varchar(32) DEFAULT NULL,
  `push_for` varchar(64) DEFAULT NULL,
  `position` longtext NOT NULL,
  `polyzone` longtext DEFAULT NULL,
  `polyzone_target` longtext DEFAULT NULL,
  `allowed_groups` longtext DEFAULT NULL,
  `action_details` longtext DEFAULT NULL,
  `displayed_marker` longtext DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_number_vars` (
  `name` varchar(128) NOT NULL,
  `value` double NOT NULL,
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_peds` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `model` varchar(64) NOT NULL,
  `position` longtext NOT NULL,
  `character_id` int(10) unsigned DEFAULT NULL,
  `properties` longtext DEFAULT NULL,
  `created_by` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_props` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `model` varchar(64) NOT NULL,
  `position` longtext NOT NULL,
  `rotation` longtext DEFAULT NULL,
  `character_id` int(10) unsigned DEFAULT NULL,
  `properties` longtext DEFAULT NULL,
  `created_by` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_report_access` (
  `license` varchar(64) NOT NULL,
  PRIMARY KEY (`license`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_transactions` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `account_id` int(11) NOT NULL,
  `type` varchar(16) NOT NULL,
  `amount` bigint(20) NOT NULL,
  `balance_after` bigint(20) NOT NULL,
  `counterparty` varchar(48) DEFAULT NULL,
  `reference` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `account_id` (`account_id`),
  KEY `created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_users` (
  `license` varchar(64) NOT NULL,
  `name` varchar(64) NOT NULL DEFAULT '',
  `grp` varchar(16) NOT NULL DEFAULT 'user',
  `ban_until` datetime DEFAULT NULL,
  `ban_reason` varchar(255) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `last_seen` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `playtime` int(10) unsigned NOT NULL DEFAULT 0,
  `char_slots` tinyint(3) unsigned DEFAULT NULL,
  `discord` varchar(40) DEFAULT NULL,
  `fivem` varchar(40) DEFAULT NULL,
  PRIMARY KEY (`license`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_vehicle_prop_sets` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(32) NOT NULL,
  `model_name` varchar(32) NOT NULL,
  `validated` tinyint(1) NOT NULL DEFAULT 0,
  `owner` varchar(64) NOT NULL,
  `props` longtext NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `model_name` (`model_name`),
  KEY `owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_vehicles` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `character_id` int(10) unsigned NOT NULL,
  `plate` varchar(8) NOT NULL,
  `model` varchar(64) NOT NULL,
  `props` longtext DEFAULT NULL,
  `stored` tinyint(1) NOT NULL DEFAULT 1,
  `garage` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `label` varchar(48) DEFAULT NULL,
  `position` longtext DEFAULT NULL,
  `impounded` tinyint(1) NOT NULL DEFAULT 0,
  `impound_reason` varchar(120) DEFAULT NULL,
  `impound_until` int(11) NOT NULL DEFAULT 0,
  `locked_sale` tinyint(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_plate` (`plate`),
  KEY `idx_character` (`character_id`),
  CONSTRAINT `fk_vehicles_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
CREATE TABLE IF NOT EXISTS `joqer_world_settings` (
  `key` varchar(64) NOT NULL,
  `value` longtext NOT NULL,
  PRIMARY KEY (`key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
SET character_set_client = @saved_cs_client;
CREATE TABLE IF NOT EXISTS `joqer_elements` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `kind` varchar(16) NOT NULL,
  `name` varchar(96) NOT NULL,
  `x` double NOT NULL,
  `y` double NOT NULL,
  `z` double NOT NULL,
  `h` float NOT NULL DEFAULT 0,
  `bucket` int(11) NOT NULL DEFAULT 0,
  `data` longtext NOT NULL,
  `enabled` tinyint(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (`id`),
  KEY `kind` (`kind`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_kv` (
  `name` varchar(96) NOT NULL,
  `value` longtext NOT NULL,
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_migrations` (
  `name` varchar(64) NOT NULL,
  `done_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_outfits` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(64) NOT NULL,
  `model` varchar(64) NOT NULL,
  `kind` varchar(16) NOT NULL,
  `ref` int(10) unsigned DEFAULT NULL,
  `pieces` longtext NOT NULL,
  `created_by` int(10) unsigned DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `kind` (`kind`,`ref`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_police_records` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `character_id` int(10) unsigned NOT NULL,
  `kind` varchar(16) NOT NULL,
  `label` varchar(255) NOT NULL DEFAULT '',
  `amount` int(11) NOT NULL DEFAULT 0,
  `minutes` int(11) NOT NULL DEFAULT 0,
  `author_character_id` int(10) unsigned DEFAULT NULL,
  `active` tinyint(1) NOT NULL DEFAULT 1,
  `created_epoch` int(11) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `character_id` (`character_id`),
  CONSTRAINT `fk_police_records_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_sanctions` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `license` varchar(64) NOT NULL,
  `character_id` int(10) unsigned DEFAULT NULL,
  `kind` varchar(16) NOT NULL,
  `reason` varchar(255) NOT NULL DEFAULT '',
  `author_license` varchar(64) DEFAULT NULL,
  `author_name` varchar(64) NOT NULL DEFAULT '',
  `until_at` int(11) NOT NULL DEFAULT 0,
  `revoked` tinyint(1) NOT NULL DEFAULT 0,
  `created_epoch` int(11) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `license` (`license`,`kind`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_stashes` (
  `owner` varchar(64) NOT NULL,
  `kind` varchar(16) NOT NULL DEFAULT 'coffre',
  `label` varchar(64) NOT NULL DEFAULT '',
  `slots` smallint(5) unsigned NOT NULL DEFAULT 40,
  `max_weight` float NOT NULL DEFAULT 100,
  `items` longtext NOT NULL,
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_vehicle_keys` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `plate` varchar(16) NOT NULL,
  `character_id` int(10) unsigned DEFAULT NULL,
  `group_id` int(10) unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `plate` (`plate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_vip` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `identifier` varchar(64) NOT NULL,
  `offer` varchar(32) NOT NULL,
  `until_at` int(10) unsigned NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_whitelist` (
  `identifier` varchar(64) NOT NULL,
  `name` varchar(64) DEFAULT NULL,
  `author` varchar(64) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_group_presence` (
  `group_id` int(10) unsigned NOT NULL,
  `character_id` int(10) unsigned NOT NULL,
  `day` date NOT NULL,
  `minutes` int(10) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`group_id`,`character_id`,`day`),
  KEY `fk_group_presence_character` (`character_id`),
  CONSTRAINT `fk_group_presence_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_group_presence_group` FOREIGN KEY (`group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_properties` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(64) NOT NULL,
  `interior` varchar(32) NOT NULL,
  `entrance` varchar(160) NOT NULL,
  `garage` varchar(160) DEFAULT NULL,
  `price` int(11) NOT NULL DEFAULT 0,
  `rent` int(11) NOT NULL DEFAULT 0,
  `owner_character_id` int(10) unsigned DEFAULT NULL,
  `owner_group_id` int(10) unsigned DEFAULT NULL,
  `rented` tinyint(1) NOT NULL DEFAULT 0,
  `paid_until` int(11) NOT NULL DEFAULT 0,
  `locked` tinyint(1) NOT NULL DEFAULT 1,
  `agency_group_id` int(10) unsigned DEFAULT NULL,
  `slots` int(11) DEFAULT NULL,
  `weight` double DEFAULT NULL,
  `created_by` int(10) unsigned DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `owner_character_id` (`owner_character_id`),
  KEY `fk_properties_group` (`owner_group_id`),
  CONSTRAINT `fk_properties_character` FOREIGN KEY (`owner_character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_properties_group` FOREIGN KEY (`owner_group_id`) REFERENCES `joqer_groups` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_property_keys` (
  `property_id` int(10) unsigned NOT NULL,
  `character_id` int(10) unsigned NOT NULL,
  PRIMARY KEY (`property_id`,`character_id`),
  KEY `fk_property_keys_character` (`character_id`),
  CONSTRAINT `fk_property_keys_character` FOREIGN KEY (`character_id`) REFERENCES `joqer_characters` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_property_keys_property` FOREIGN KEY (`property_id`) REFERENCES `joqer_properties` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `joqer_territories` (
  `zone` varchar(32) NOT NULL,
  `group_id` int(10) unsigned DEFAULT NULL,
  `points` tinyint(3) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`zone`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

SET TIME_ZONE=@OLD_TIME_ZONE;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;
SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT;
SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS;
SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION;
/*M!100616 SET NOTE_VERBOSITY=@OLD_NOTE_VERBOSITY */;


SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT;
SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS;
SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION;
SET NAMES utf8mb4;
SET @OLD_TIME_ZONE=@@TIME_ZONE;
SET TIME_ZONE='+00:00';
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO';
/*M!100616 SET @OLD_NOTE_VERBOSITY=@@NOTE_VERBOSITY, NOTE_VERBOSITY=0 */;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_ad_templates` WRITE;
ALTER TABLE `joqer_ad_templates` DISABLE KEYS;
ALTER TABLE `joqer_ad_templates` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_animation_menus` WRITE;
ALTER TABLE `joqer_animation_menus` DISABLE KEYS;
INSERT INTO `joqer_animation_menus` (`ref`, `position`, `name`) VALUES
('activity',1,'🔨 Activité'),
('animal',2,'🐶 Animal'),
('argument',3,'❓ Arguments'),
('dances',6,'🕺 Dance'),
('gang',7,'🧍 Gang'),
('gesture',8,'✌️ Geste'),
('health',9,'🚑  Santé'),
('ia',10,'🤖 IA'),
('moto',11,'🏍 Moto'),
('other',13,'❓ Autre'),
('position',14,'🧍 Position'),
('props',15,'📦 Props'),
('shared',16,'🤼 Partagée'),
('sit',17,'💺 Assis'),
('sport',18,'⚽ Sport'),
('vehicle',19,'🏍 Véhicule'),
('weapon',20,'🔫 Arme');
ALTER TABLE `joqer_animation_menus` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_animations` WRITE;
ALTER TABLE `joqer_animations` DISABLE KEYS;
INSERT INTO `joqer_animations` (`emote_id`, `ref`, `name`, `menu`, `anim_dict`, `anim_name`, `anim_flags`, `scenario`, `image`, `allowed_in_vehicle`, `duration`, `blend`, `props`, `shared_anim`) VALUES
(1,'dance556f','Dance F 556','dances','anim@amb@nightclub_island@dancers@crowddance_facedj@','hi_dance_facedj_hu_15_v2_female^3',1,NULL,'https://img.flashfa.fr/file/animations/1.webp',NULL,NULL,NULL,NULL,NULL),
(4,'binoculars2','Jumelles 2','props','amb@world_human_binoculars@male@idle_a','idle_c',51,NULL,'https://img.flashfa.fr/file/animations/4.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":0.0,\"x\":0.0,\"z\":0.0},\"rotation\":{\"y\":0.0,\"x\":0.0,\"z\":0.0},\"pedBoneIndex\":28422,\"modelName\":\"prop_binoc_01\"}]',NULL),
(5,'dance492m','Dance M 492','dances','anim@amb@nightclub_island@dancers@crowddance_facedj@','hi_dance_facedj_hu_17_male^1',1,NULL,'https://img.flashfa.fr/file/animations/5.webp',NULL,NULL,NULL,NULL,NULL),
(8,'cashcase4','Cash Briefcase 4 - Diamonds','props','anim@heists@box_carry@','idle',51,NULL,'https://img.flashfa.fr/file/animations/8.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":-0.09000000357627,\"x\":0.0,\"z\":-0.18000000715255},\"rotation\":{\"y\":0.0,\"x\":14.39999961853027,\"z\":0.0},\"pedBoneIndex\":28422,\"modelName\":\"ch_prop_ch_security_case_01a\"}]',NULL),
(10,'suitcase2','Malette','props','missheistdocksprep1hold_cellphone','static',51,NULL,'https://img.flashfa.fr/file/animations/10.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":0.0,\"x\":0.10000000149011,\"z\":0.0},\"rotation\":{\"y\":280.0,\"x\":0.0,\"z\":53.0},\"pedBoneIndex\":57005,\"modelName\":\"prop_security_case_01\"}]',NULL),
(11,'dance43m','Dance M 43','dances','anim@amb@nightclub@dancers@crowddance_facedj@hi_intensity','hi_dance_facedj_09_v1_male^1',1,NULL,'https://img.flashfa.fr/file/animations/11.webp',NULL,NULL,NULL,NULL,NULL),
(14,'dance714f','Dance F 714','dances','anim@amb@nightclub_island@dancers@crowddance_facedj@hi_intensity','hi_dance_facedj_15_v1_female^6',1,NULL,'https://img.flashfa.fr/file/animations/14.webp',NULL,NULL,NULL,NULL,NULL),
(15,'dance214f','Dance F 214','dances','anim@amb@nightclub@dancers@crowddance_facedj_transitions@from_low_intensity','trans_dance_facedj_li_to_mi_09_v1_female^5',1,NULL,'https://img.flashfa.fr/file/animations/15.webp',NULL,NULL,NULL,NULL,NULL),
(16,'dancesilly3','Dance Silly 3','dances','move_clown@p_m_two_idles@','fidget_short_dance',1,NULL,'https://img.flashfa.fr/file/animations/16.webp',NULL,NULL,NULL,NULL,NULL),
(17,'dance822f','Dance F 822','dances','anim@amb@nightclub_island@dancers@crowddance_facedj@med_intensity','mi_dance_facedj_13_v2_female^1',1,NULL,'https://img.flashfa.fr/file/animations/17.webp',NULL,NULL,NULL,NULL,NULL),
(18,'lapdance3a','Dance privée 2','dances','mini@strip_club@private_dance@part2','priv_dance_p2',1,NULL,'https://img.flashfa.fr/file/animations/18.webp',NULL,NULL,NULL,NULL,NULL),
(20,'dance1122m','Dance M 1122','dances','anim@amb@nightclub_island@dancers@crowddance_groups@groupd@','mi_dance_crowd_17_v2_male_^2',1,NULL,'https://img.flashfa.fr/file/animations/20.webp',NULL,NULL,NULL,NULL,NULL),
(25,'carryfoodtray','Carry Food Tray','props','anim@heists@box_carry@','idle',51,NULL,'https://img.flashfa.fr/file/animations/25.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":-0.03999999910593,\"x\":0.00999999977648,\"z\":-0.13899999856948},\"rotation\":{\"y\":0.0,\"x\":20.0,\"z\":0.0},\"pedBoneIndex\":28422,\"modelName\":\"prop_food_bs_tray_03\"}]',NULL),
(35,'boi','Toi je vais te gifler','gesture','special_ped@jane@monologue_5@monologue_5c','brotheradrianhasshown_2',51,NULL,'https://img.flashfa.fr/file/animations/35.webp',NULL,NULL,NULL,NULL,NULL),
(43,'newsbmic','News Boom Microphone','props','missfra1','mcs2_crew_idle_m_boom',51,NULL,'https://img.flashfa.fr/file/animations/43.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":0.0,\"x\":0.0,\"z\":0.0},\"rotation\":{\"y\":0.0,\"x\":0.0,\"z\":0.0},\"pedBoneIndex\":28422,\"modelName\":\"prop_v_bmike_01\"}]',NULL),
(57,'mnsign1','Gang N°9','gang','mnsign1','anim@gang_one',NULL,NULL,'https://img.flashfa.fr/file/animations/57.webp',NULL,NULL,NULL,NULL,NULL),
(61,'cop','Les mains sur la ceinture','position',NULL,NULL,0,'WORLD_HUMAN_COP_IDLES','https://img.flashfa.fr/file/animations/61.webp',NULL,NULL,NULL,NULL,NULL),
(79,'joint','Joint à la bouche','props','amb@world_human_smoking@male@male_a@enter','enter',51,NULL,'https://img.flashfa.fr/file/animations/79.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":-0.00899999961256,\"x\":0.01499999966472,\"z\":0.00300000002607},\"rotation\":{\"y\":0.0,\"x\":55.0,\"z\":110.0},\"pedBoneIndex\":47419,\"modelName\":\"p_cs_joint_02\"}]',NULL),
(84,'point','Hé toi là !','gesture','gestures@f@standing@casual','gesture_point',51,NULL,'https://img.flashfa.fr/file/animations/84.webp',NULL,NULL,NULL,NULL,NULL),
(94,'showerf','Shower Enter Female','activity','mp_safehouseshower@female@','shower_enter_into_idle',1,NULL,'https://img.flashfa.fr/file/animations/94.webp',NULL,NULL,NULL,NULL,NULL),
(100,'foodtrayj','Food Tray J','props','anim@move_f@waitress','idle',51,NULL,'https://img.flashfa.fr/file/animations/100.webp',NULL,NULL,NULL,'[{\"position\":{\"y\":0.0,\"x\":0.0,\"z\":0.01999999955296},\"rotation\":{\"y\":0.0,\"x\":0.0,\"z\":0.0},\"pedBoneIndex\":28422,\"modelName\":\"prop_food_bs_tray_02\"}]',NULL),
(181,'lapdancea','Lapdance','activity','mp_safehouse','lap_dance_girl',NULL,NULL,'https://img.flashfa.fr/file/animations/181.webp',NULL,NULL,NULL,NULL,NULL),
(236,'tryclothes','Se regarder dans le miroir','other','mp_clothing@female@trousers','try_trousers_neutral_a',1,NULL,'https://img.flashfa.fr/file/animations/236.webp',NULL,NULL,NULL,NULL,NULL),
(243,'clown2','Clown 2','other','rcm_barry2','clown_idle_0',1,NULL,'https://img.flashfa.fr/file/animations/243.webp',NULL,NULL,NULL,NULL,NULL),
(257,'bbq','BBQ','activity',NULL,NULL,NULL,'PROP_HUMAN_BBQ','https://img.flashfa.fr/file/animations/257.webp',NULL,NULL,NULL,NULL,NULL),
(275,'argm4','Argumentation m04','argument','mp_intro_mcs_16_a2-5','player_two_dual-5',51,NULL,'https://img.flashfa.fr/file/animations/275.webp',NULL,NULL,NULL,NULL,NULL),
(279,'sitchairt18','Assis','sit',NULL,NULL,NULL,'PROP_HUMAN_SEAT_DECKCHAIR','https://img.flashfa.fr/file/animations/279.webp',NULL,NULL,1000,NULL,NULL),
(285,'dogpug_sitcar','[Chien] Assis voiture','animal','creatures@pug@incar@','sit',1,NULL,'https://img.flashfa.fr/file/animations/285.webp',NULL,NULL,NULL,NULL,NULL),
(296,'batte2','Batte 2','weapon','mp_deathmatch_intros@melee@2h','intro_male_melee_2h_b',NULL,NULL,'https://img.flashfa.fr/file/animations/296.webp',NULL,NULL,NULL,NULL,NULL),
(309,'sit8','Assis par terre 8','sit','timetable@jimmy@mics3_ig_15@','mics3_15_base_jimmy',1,NULL,'https://img.flashfa.fr/file/animations/309.webp',NULL,NULL,1000,NULL,NULL),
(335,'cheer3','Aclamer 3','gesture','amb@world_human__cheering@male_b','base',1,NULL,'https://img.flashfa.fr/file/animations/335.webp',NULL,NULL,NULL,NULL,NULL),
(346,'batte6','Batte 6','weapon','mp_deathmatch_intros@melee@2h','intro_male_melee_2h_a_gclub',1,NULL,'https://img.flashfa.fr/file/animations/346.webp',NULL,NULL,NULL,NULL,NULL),
(347,'salute3','Salut de l\'armée 3','gesture','anim@mp_player_intuppersalute','idle_a',51,NULL,'https://img.flashfa.fr/file/animations/347.webp',NULL,NULL,NULL,NULL,NULL),
(348,'mindcontrol2','Contrôle de la pensée 2','other','rcmbarry','bar_1_attack_idle_aln',1,NULL,'https://img.flashfa.fr/file/animations/348.webp',NULL,NULL,NULL,NULL,NULL),
(353,'sitchair5','Assis sur une chaise 5','sit','timetable@jimmy@mics3_ig_15@','mics3_15_base_tracy',1,NULL,'https://img.flashfa.fr/file/animations/353.webp',NULL,NULL,1000,NULL,NULL),
(362,'sitchair21','S\'asseoir chaise 21','sit','missdrfriedlanderdrf_idles','hand2chin_michael',1,NULL,'https://img.flashfa.fr/file/animations/362.webp',NULL,NULL,1000,NULL,NULL),
(365,'dogpug_kennel','[Chien] Couché','animal','creatures@pug@amb@sleep_in_kennel@','sleep_in_kennel',1,NULL,'https://img.flashfa.fr/file/animations/365.webp',NULL,NULL,NULL,NULL,NULL),
(375,'mechanic3','Réparer l\'avant du véhicule','vehicle','anim@amb@clubhouse@tutorial@bkr_tut_ig3@','machinic_loop_mechandplayer',1,NULL,'https://img.flashfa.fr/file/animations/375.webp',NULL,NULL,NULL,NULL,NULL),
(386,'pull','Tiré le maillot de quelqu\'un','other','random@mugging4','struggle_loop_b_thief',51,NULL,'https://img.flashfa.fr/file/animations/386.webp',NULL,NULL,NULL,NULL,NULL),
(428,'sitchairt15','Assis','sit',NULL,NULL,NULL,'PROP_HUMAN_SEAT_CHAIR_UPRIGHT','https://img.flashfa.fr/file/animations/428.webp',NULL,NULL,1000,NULL,NULL),
(435,'sitchairt10','assis 10','sit',NULL,NULL,NULL,'PROP_HUMAN_SEAT_BUS_STOP_WAIT','https://img.flashfa.fr/file/animations/435.webp',NULL,NULL,1000,NULL,NULL),
(456,'pushup','Faire des pompes','sport','amb@world_human_push_ups@male@idle_a','idle_d',1,NULL,'https://img.flashfa.fr/file/animations/456.webp',NULL,NULL,NULL,NULL,NULL),
(467,'shrug','Hein ?','gesture','gestures@f@standing@casual','gesture_shrug_hard',51,NULL,'https://img.flashfa.fr/file/animations/467.webp',NULL,NULL,NULL,NULL,NULL),
(503,'swing4','Swing 4','weapon','anim@deathmatch_intros@melee@1h','intro_male_melee_1h_d',NULL,NULL,'https://img.flashfa.fr/file/animations/503.webp',NULL,NULL,NULL,NULL,NULL),
(574,'medic','Médecin inspéctant une personne','health',NULL,NULL,NULL,'CODE_HUMAN_MEDIC_TEND_TO_DEAD','https://img.flashfa.fr/file/animations/574.webp',NULL,NULL,NULL,NULL,NULL),
(579,'arg1','Argumentation 01','argument','hang_int-37','cs_nervousron_dual-37',NULL,NULL,'https://img.flashfa.fr/file/animations/579.webp',NULL,NULL,NULL,NULL,NULL),
(590,'dogpug_indicateh','[Chien] Indiquer haut','animal','creatures@pug@indication@','indicate_high',1,NULL,'https://img.flashfa.fr/file/animations/590.webp',NULL,NULL,NULL,NULL,NULL),
(593,'jsitchair8','Sit Chair 8','sit','timetable@michael@on_sofabase','sit_sofa_base',1,NULL,'https://img.flashfa.fr/file/animations/593.webp',NULL,NULL,1000,NULL,NULL),
(632,'karate2','Karate 2','sport','anim@mp_player_intcelebrationmale@karate_chops','karate_chops',NULL,NULL,'https://img.flashfa.fr/file/animations/632.webp',NULL,NULL,NULL,NULL,NULL),
(639,'sitchair6','Assis sur une chaise 6','sit','timetable@maid@couch@','base',1,NULL,'https://img.flashfa.fr/file/animations/639.webp',NULL,NULL,1000,NULL,NULL),
(693,'sitchair3','Assis sur une chaise 3','sit','timetable@reunited@ig_10','base_amanda',1,NULL,'https://img.flashfa.fr/file/animations/693.webp',NULL,NULL,1000,NULL,NULL),
(699,'shot','Blessé par balle au sol','health','random@dealgonewrong','idle_a',1,NULL,'https://img.flashfa.fr/file/animations/699.webp',NULL,NULL,NULL,NULL,NULL),
(710,'windowshop','Regarder un article à la vitrine','other',NULL,NULL,NULL,'WORLD_HUMAN_WINDOW_SHOP_BROWSE','https://img.flashfa.fr/file/animations/710.webp',NULL,NULL,NULL,NULL,NULL),
(740,'scared2','Avoir peur 2','gesture','random@homelandsecurity','knees_loop_girl',51,NULL,'https://img.flashfa.fr/file/animations/740.webp',NULL,NULL,NULL,NULL,NULL),
(747,'arg7','Argumentation 07','argument','misscarsteal3','racer_argue_01_c',NULL,NULL,'https://img.flashfa.fr/file/animations/747.webp',NULL,NULL,NULL,NULL,NULL),
(791,'thumbsup3','Pouce en l\'air','gesture','anim@mp_player_intincarthumbs_uplow@ds@','enter',51,NULL,'https://img.flashfa.fr/file/animations/791.webp',NULL,NULL,NULL,NULL,NULL),
(798,'swing3','Swing 3','weapon','anim@deathmatch_intros@melee@1h','intro_male_melee_1h_c',NULL,NULL,'https://img.flashfa.fr/file/animations/798.webp',NULL,NULL,NULL,NULL,NULL),
(799,'batte5','Batte 5','weapon','mp_deathmatch_intros@melee@2h','intro_male_melee_2h_e',NULL,NULL,'https://img.flashfa.fr/file/animations/799.webp',NULL,NULL,NULL,NULL,NULL),
(810,'wave','Coucou !','gesture','friends@frj@ig_1','wave_a',51,NULL,'https://img.flashfa.fr/file/animations/810.webp',NULL,NULL,NULL,NULL,NULL),
(816,'argm14','Argumentation m14','argument','low_pho_int-1','cs_lamardavis_dual-2',51,NULL,'https://img.flashfa.fr/file/animations/816.webp',NULL,NULL,NULL,NULL,NULL),
(825,'eatg','Manger','gesture','mp_player_inteat@burger','mp_player_int_eat_burger',51,NULL,'https://img.flashfa.fr/file/animations/825.webp',NULL,NULL,NULL,NULL,NULL),
(829,'fallover4','Se prend une balle en pleine tête','activity','friends@frf@ig_2','knockout_plyr',NULL,NULL,'https://img.flashfa.fr/file/animations/829.webp',NULL,NULL,NULL,NULL,NULL),
(841,'dogpug_barking','[Chien] Aboyer','animal','creatures@pug@amb@world_dog_barking@idle_a','idle_a',1,NULL,'https://img.flashfa.fr/file/animations/841.webp',NULL,NULL,NULL,NULL,NULL),
(997,'arg5','Argumentation 05','argument','misscarsteal3','racer_argue_01_a',NULL,NULL,'https://img.flashfa.fr/file/animations/997.webp',NULL,NULL,NULL,NULL,NULL),
(1033,'jog','S\'échauffer pour son jogging','sport',NULL,NULL,NULL,'WORLD_HUMAN_JOG_STANDING','https://img.flashfa.fr/file/animations/1033.webp',NULL,NULL,NULL,NULL,NULL),
(1073,'argm11','Argumentation m11','argument','fra_2_ext_16','cs_lamardavis_dual-16',51,NULL,'https://img.flashfa.fr/file/animations/1073.webp',NULL,NULL,NULL,NULL,NULL),
(1080,'arg11','Argumentation 11','argument','fra_2_ext_16','cs_lamardavis_dual-16',NULL,NULL,'https://img.flashfa.fr/file/animations/1080.webp',NULL,NULL,NULL,NULL,NULL),
(1087,'cpr2','Massage cardiaque sur une table','health','mini@cpr@char_a@cpr_str','cpr_pumpchest',51,NULL,'https://img.flashfa.fr/file/animations/1087.webp',NULL,NULL,NULL,NULL,NULL),
(1151,'airplane','Se prendre pour un avion','other','missfbi1','ledge_loop',51,NULL,'https://img.flashfa.fr/file/animations/1151.webp',NULL,NULL,NULL,NULL,NULL),
(1199,'passout2','Perdre connaissance 2','health','missarmenian2','corpse_search_exit_ped',1,NULL,'https://img.flashfa.fr/file/animations/1199.webp',NULL,NULL,NULL,NULL,NULL),
(1204,'superhero2','Super héro 2','other','rcmbarry','base',51,NULL,'https://img.flashfa.fr/file/animations/1204.webp',NULL,NULL,NULL,NULL,NULL),
(1209,'warmth','Se chauffer les mains autour du feu','activity','amb@world_human_stand_fire@male@idle_a','idle_a',51,NULL,'https://img.flashfa.fr/file/animations/1209.webp',NULL,NULL,NULL,NULL,NULL),
(1340,'jog5','Faire son jogging comme un robot','sport','move_m@joy@a','walk',51,NULL,'https://img.flashfa.fr/file/animations/1340.webp',NULL,NULL,NULL,NULL,NULL),
(1350,'flip2','Demi salto','sport','anim@arena@celeb@flat@solo@no_props@','cap_a_player_a',NULL,NULL,'https://img.flashfa.fr/file/animations/1350.webp',NULL,NULL,NULL,NULL,NULL),
(1383,'argm15','Argumentation m15','argument','trevor_1_int-9','cs_davenorton_dual-9',51,NULL,'https://img.flashfa.fr/file/animations/1383.webp',NULL,NULL,NULL,NULL,NULL),
(1391,'dogpug_indicatel','[Chien] Indiquer bas','animal','creatures@pug@indication@','indicate_low',1,NULL,'https://img.flashfa.fr/file/animations/1391.webp',NULL,NULL,NULL,NULL,NULL),
(1405,'chinup','Faire des tractions','sport',NULL,NULL,NULL,'PROP_HUMAN_MUSCLE_CHIN_UPS','https://img.flashfa.fr/file/animations/1405.webp',NULL,NULL,NULL,NULL,NULL),
(1452,'leafblowers','Souffler des feuilles','activity',NULL,NULL,NULL,'WORLD_HUMAN_GARDENER_LEAF_BLOWER','https://img.flashfa.fr/file/animations/1452.webp',NULL,NULL,NULL,NULL,NULL),
(1477,'prosthigh','Prostitué classe','activity',NULL,NULL,NULL,'WORLD_HUMAN_PROSTITUTE_HIGH_CLASS','https://img.flashfa.fr/file/animations/1477.webp',NULL,NULL,NULL,NULL,NULL),
(1595,'mechanic4','Réparer un moteur 2','activity','anim@amb@clubhouse@tutorial@bkr_tut_ig3@','machinic_loop_mechandplayer',51,NULL,'https://img.flashfa.fr/file/animations/1595.webp',NULL,NULL,NULL,NULL,NULL),
(1596,'type2','Tapé sur un clavier 2','activity','anim@heists@prison_heistig1_p1_guard_checks_bus','loop',51,NULL,'https://img.flashfa.fr/file/animations/1596.webp',NULL,NULL,NULL,NULL,NULL),
(1624,'passout4','Perdre connaissance 4','health','mini@cpr@char_b@cpr_def','cpr_pumpchest_idle',1,NULL,'https://img.flashfa.fr/file/animations/1624.webp',NULL,NULL,NULL,NULL,NULL),
(1626,'dogpug_itch','[Chien] Se gratter','animal','creatures@pug@amb@world_dog_sitting@idle_a','idle_a',1,NULL,'https://img.flashfa.fr/file/animations/1626.webp',NULL,NULL,NULL,NULL,NULL),
(1658,'inspect','Inspecter','activity','random@train_tracks','idle_e',NULL,NULL,'https://img.flashfa.fr/file/animations/1658.webp',NULL,NULL,NULL,NULL,NULL),
(1921,'jog2','Faire son jogging','sport','amb@world_human_jog_standing@male@idle_a','idle_a',51,NULL,'https://img.flashfa.fr/file/animations/1921.webp',NULL,NULL,NULL,NULL,NULL),
(1968,'slugger','Tir à la batte','sport','anim@arena@celeb@flat@solo@no_props@','slugger_a_player_a',NULL,NULL,'https://img.flashfa.fr/file/animations/1968.webp',NULL,NULL,NULL,NULL,NULL),
(1976,'batte9','Batte 9','weapon','mp_deathmatch_intros@melee@2h','intro_male_melee_2h_d_gclub',NULL,NULL,'https://img.flashfa.fr/file/animations/1976.webp',NULL,NULL,NULL,NULL,NULL),
(2049,'batte7','Batte 7','weapon','mp_deathmatch_intros@melee@2h','intro_male_melee_2h_b_gclub',NULL,NULL,'https://img.flashfa.fr/file/animations/2049.webp',NULL,NULL,NULL,NULL,NULL),
(2150,'dog_swim','[Chien] Nager','animal','creatures@rottweiler@swim@','swim',1,NULL,'https://img.flashfa.fr/file/animations/2150.webp',NULL,NULL,NULL,NULL,NULL),
(2171,'cat_sitchill','[Chat] Assis (chill)','animal','creatures@cat@amb@world_cat_sleeping_ledge@idle_a','idle_a',1,NULL,'https://img.flashfa.fr/file/animations/2171.webp',NULL,NULL,NULL,NULL,NULL),
(2404,'dog_indicateh','[Chien] Indiquer haut','animal','creatures@rottweiler@indication@','indicate_high',1,NULL,'https://img.flashfa.fr/file/animations/2404.webp',NULL,NULL,NULL,NULL,NULL),
(3357,'moto4','Moto D','moto','rcmextreme2atv','idle_d',1,NULL,'https://img.flashfa.fr/file/animations/3357.webp',1,NULL,NULL,NULL,NULL),
(3377,'moto3','Moto C','moto','rcmextreme2atv','idle_c',1,NULL,'https://img.flashfa.fr/file/animations/3377.webp',1,NULL,NULL,NULL,NULL),
(3857,'moto1','Moto A','moto','rcmextreme2atv','idle_a',1,NULL,'https://img.flashfa.fr/file/animations/3857.webp',1,NULL,NULL,NULL,NULL),
(3972,'moto5','Moto E','moto','rcmextreme2atv','idle_e',1,NULL,'https://img.flashfa.fr/file/animations/3972.webp',1,NULL,NULL,NULL,NULL),
(4094,'moto2','Moto B','moto','rcmextreme2atv','idle_b',1,NULL,'https://img.flashfa.fr/file/animations/4094.webp',1,NULL,NULL,NULL,NULL),
(5465,'doigtlevé','Doigt levé','ia','6fed12d3-29fb-4c59-89cc-03168db13cc3@animation','clip',49,NULL,'https://img.flashfa.fr/file/animations/5465.webp',NULL,NULL,NULL,NULL,NULL),
(9008,'baseball1','Baseball tirer','shared','anim@arena@celeb@flat@paired@no_props@','baseball_a_player_a',NULL,NULL,'https://img.flashfa.fr/file/animations/1678.webp',NULL,NULL,NULL,NULL,'{\"emoteId\":9009}'),
(9009,'baseball2','Baseball lancer','shared','anim@arena@celeb@flat@paired@no_props@','baseball_a_player_b',NULL,NULL,'https://img.flashfa.fr/file/animations/4252.webp',NULL,NULL,NULL,NULL,'{\"offsetRot\":{\"y\":0.0,\"x\":0.0,\"z\":180.0},\"emoteId\":9008,\"offset\":{\"y\":0.0,\"x\":1.0,\"z\":0.0}}'),
(9010,'bigkissa','Gros bisous','shared','hs3_ext-20','cs_lestercrest_3_dual-20',NULL,NULL,'https://img.flashfa.fr/file/animations/3248.webp',NULL,NULL,NULL,NULL,'{\"emoteId\":9011}'),
(9011,'bigkissb','Gros bisous','shared','hs3_ext-20','csb_georginacheng_dual-20',NULL,NULL,'https://img.flashfa.fr/file/animations/1071.webp',NULL,NULL,NULL,NULL,'{\"offsetRot\":{\"y\":0.0,\"x\":0.0,\"z\":180.0},\"emoteId\":9010,\"offset\":{\"y\":0.0,\"x\":0.5,\"z\":0.0}}'),
(9012,'bro1','Frérot','shared','mp_ped_interaction','hugs_guy_a',NULL,NULL,'https://img.flashfa.fr/file/animations/792.webp',NULL,NULL,NULL,NULL,'{\"emoteId\":9013}'),
(9013,'bro2','Frérot','shared','mp_ped_interaction','hugs_guy_b',NULL,NULL,'https://img.flashfa.fr/file/animations/1646.webp',NULL,NULL,NULL,NULL,'{\"offsetRot\":{\"y\":0.0,\"x\":0.0,\"z\":180.0},\"emoteId\":9012,\"offset\":{\"y\":0.0,\"x\":1.0,\"z\":0.0}}'),
(9014,'give1','Donner','shared','mp_common','givetake1_a',NULL,NULL,'https://img.flashfa.fr/file/animations/4213.webp',NULL,2000,NULL,NULL,'{\"emoteId\":9015}'),
(9015,'give2','Donner','shared','mp_common','givetake1_b',NULL,NULL,'https://img.flashfa.fr/file/animations/5318.webp',NULL,2000,NULL,NULL,'{\"offsetRot\":{\"y\":0.0,\"x\":0.0,\"z\":180.0},\"emoteId\":9014,\"offset\":{\"y\":0.0,\"x\":1.0,\"z\":0.0}}'),
(9016,'handshake1','Poignée de main','shared','mp_ped_interaction','handshake_guy_a',NULL,NULL,'https://img.flashfa.fr/file/animations/5319.webp',NULL,3000,NULL,NULL,'{\"emoteId\":9017}'),
(9017,'handshake2','Poignée de main','shared','mp_ped_interaction','handshake_guy_b',NULL,NULL,'https://img.flashfa.fr/file/animations/2377.webp',NULL,3000,NULL,NULL,'{\"offsetRot\":{\"y\":0.0,\"x\":0.0,\"z\":180.0},\"emoteId\":9016,\"offset\":{\"y\":0.0,\"x\":1.0,\"z\":0.0}}');
ALTER TABLE `joqer_animations` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_markers` WRITE;
ALTER TABLE `joqer_markers` DISABLE KEYS;
INSERT INTO `joqer_markers` (`id`, `name`, `action`, `push_for`, `position`, `polyzone`, `polyzone_target`, `allowed_groups`, `action_details`, `displayed_marker`, `created_at`, `updated_at`) VALUES
(2,'General Market - Accessoires','buy_accessories','acheter des accessoires','{\"w\":50.57,\"y\":3837.428,\"x\":1956.265,\"routing\":0,\"z\":32.473}','{\"maxZ\":32.87,\"minZ\":31.67,\"coord\":{\"y\":3837.427978515625,\"x\":1956.2650146484376,\"z\":32.4729995727539},\"type\":\"CircleZone\",\"radiusX\":3}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(3,'Magasin de vêtements - Textile City','buy_clothes','acheter des vêtements','{\"w\":90.7,\"y\":-802.2460083007812,\"x\":427.64300537109377,\"routing\":0,\"z\":29.78899955749511}','{\"maxZ\":30.19,\"minZ\":28.99,\"coord\":{\"y\":-802.2725219726563,\"x\":427.6087951660156,\"z\":29.785400390625},\"type\":\"CircleZone\",\"radiusX\":2.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(4,'Magasin de vêtements - Alta','buy_clothes','acheter des vêtements','{\"y\":-217.93846130371095,\"z\":54.5545654296875,\"w\":260.78741455078127,\"x\":121.56922912597656,\"routing\":0}','{\"maxZ\":54.92113174438477,\"type\":\"CircleZone\",\"coord\":{\"y\":-217.93846130371095,\"z\":54.5545654296875,\"x\":121.56922912597656},\"radiusX\":2.5,\"minZ\":53.72113174438477}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(5,'Accessoires - Alta','buy_accessories','acheter des accessoires','{\"w\":92.67,\"y\":-220.376,\"x\":128.48,\"routing\":0,\"z\":54.558}','{\"maxZ\":54.96,\"minZ\":53.76,\"coord\":{\"y\":-220.37600708007813,\"x\":128.4799957275391,\"z\":54.55799865722656},\"type\":\"CircleZone\",\"radiusX\":1.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(6,'Boutique de vêtement','buy_clothes','acheter des vêtements','{\"w\":223.93701171875,\"y\":2763.428466796875,\"x\":614.6637573242188,\"routing\":0,\"z\":42.085693359375}','{\"maxZ\":42.44233650207519,\"minZ\":41.24233650207519,\"coord\":{\"y\":2763.428466796875,\"x\":614.6637573242188,\"z\":42.085693359375},\"type\":\"CircleZone\",\"radiusX\":2.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(7,'Magasin de vêtements - Paleto Bay','buy_clothes','acheter des vêtements','{\"w\":62.4,\"y\":6513.65400390625,\"x\":9.34294433593754,\"routing\":0,\"z\":32.1890007019043}','{\"maxZ\":32.51777595520019,\"minZ\":31.31777595520019,\"coord\":{\"y\":6513.603515625,\"x\":9.34112548828125,\"z\":32.11317443847656},\"type\":\"CircleZone\",\"radiusX\":2.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(8,'Accessoires - Paleto Bay','buy_accessories','acheter des accessoires','{\"w\":147.4,\"y\":6521.123992919922,\"x\":6.27999572753906,\"routing\":0,\"z\":31.85799865722656}','{\"maxZ\":32.27675720214844,\"minZ\":31.07675720214843,\"coord\":{\"y\":6521.09033203125,\"x\":6.23736572265625,\"z\":31.874755859375},\"type\":\"CircleZone\",\"radiusX\":1.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(9,'Magasin de vêtements - Del Perro','buy_clothes','acheter des vêtements','{\"y\":-775.1472778320313,\"z\":17.3165283203125,\"w\":257.9527587890625,\"x\":-1193.076904296875,\"routing\":0}','{\"maxZ\":17.71062110900878,\"type\":\"CircleZone\",\"coord\":{\"y\":-775.1472778320313,\"z\":17.3165283203125,\"x\":-1193.076904296875},\"radiusX\":2.5,\"minZ\":16.51062110900878}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(10,'Accessoires - Del Perro','buy_accessories','acheter des accessoires','{\"w\":238.1,\"y\":-769.2759765624996,\"x\":-1197.1200040817262,\"routing\":0,\"z\":17.2579978942871}','{\"maxZ\":17.71844192504883,\"minZ\":16.51844192504882,\"coord\":{\"y\":-769.2998046875,\"x\":-1197.16796875,\"z\":17.31644058227539},\"type\":\"CircleZone\",\"radiusX\":1.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(11,'Magasin de vêtements - Canaux de Vespucci','buy_clothes','acheter des vêtements','{\"w\":221.86,\"y\":-1074.224,\"x\":-826.54,\"routing\":0,\"z\":11.626}','{\"maxZ\":12.03,\"type\":\"BoxZone\",\"radiusY\":3,\"minZ\":10.83,\"coord\":{\"y\":-1073.7845458984376,\"x\":-826.6414794921875,\"z\":11.62555885314941},\"heading\":30.0360107421875,\"radiusX\":4.5,\"useGrid\":false}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(12,'Magasin de vêtements - Morningwood','buy_clothes','acheter des vêtements','{\"w\":25.91,\"y\":-242.084,\"x\":-1447.472,\"routing\":0,\"z\":49.821}','{\"maxZ\":50.22,\"minZ\":49.02,\"coord\":{\"y\":-242.0839996337891,\"x\":-1447.4720458984376,\"z\":49.82099914550781},\"type\":\"CircleZone\",\"radiusX\":2}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(13,'Magasin de vêtements - Grapeseed','buy_clothes','acheter des vêtements','{\"w\":118.46,\"y\":4827.342,\"x\":1695.777,\"routing\":0,\"z\":42.361}','{\"maxZ\":42.76,\"minZ\":41.56,\"coord\":{\"y\":4827.341796875,\"x\":1695.7769775390626,\"z\":42.36100006103515},\"type\":\"CircleZone\",\"radiusX\":3}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(14,'Magasin de masques','buy_accessories','acheter des accessoires','{\"w\":105.61,\"y\":-1278.523,\"x\":-1337.367,\"routing\":0,\"z\":4.866}','{\"maxZ\":5.27,\"minZ\":4.07,\"coord\":{\"y\":-1278.52294921875,\"x\":-1337.366943359375,\"z\":4.86600017547607},\"type\":\"CircleZone\",\"radiusX\":3}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(15,'Magasin de vêtements - Rockford Hills','buy_clothes','acheter des vêtements','{\"z\":37.4014892578125,\"y\":-158.980224609375,\"x\":-706.1538696289063,\"w\":28.34645652770996,\"routing\":0}','{\"maxZ\":37.77207359313964,\"coord\":{\"y\":-158.980224609375,\"x\":-706.1538696289063,\"z\":37.4014892578125},\"type\":\"CircleZone\",\"radiusX\":2.5,\"minZ\":36.57207359313964}','','','','','2026-12-14 00:20:01','2026-12-14 01:37:31'),
(16,'Accessoires - Rockford Hills','buy_accessories','acheter des accessoires','{\"w\":116.2,\"y\":-146.1759765625002,\"x\":-714.3200040817261,\"routing\":0,\"z\":37.35799789428711}','{\"maxZ\":37.82024856567383,\"minZ\":36.62024856567382,\"coord\":{\"y\":-146.18310546875,\"x\":-714.3722534179688,\"z\":37.41824722290039},\"type\":\"CircleZone\",\"radiusX\":1.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(17,'Magasin de vêtements - Zancudo River','buy_clothes','acheter des vêtements','{\"w\":232.4,\"y\":2709.653973388672,\"x\":-1105.856996154785,\"routing\":0,\"z\":19.38900070190429}','{\"maxZ\":19.75560325622558,\"minZ\":18.55560325622558,\"coord\":{\"y\":2709.6328125,\"x\":-1105.9498291015626,\"z\":19.35100173950195},\"type\":\"CircleZone\",\"radiusX\":2.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(18,'Accessoires - Morningwood','buy_accessories','acheter des accessoires','{\"w\":324.02,\"y\":-241.702,\"x\":-1456.966,\"routing\":0,\"z\":49.807}','{\"maxZ\":50.21,\"type\":\"BoxZone\",\"radiusY\":8,\"minZ\":49.01,\"coord\":{\"y\":-241.70199584960936,\"x\":-1456.9659423828126,\"z\":49.80699920654297},\"heading\":318.5323486328125,\"useGrid\":false,\"radiusX\":3}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(19,'Magasin de vêtements - Sandy Shores','buy_clothes','acheter des vêtements','{\"w\":107.7,\"y\":3842.05400390625,\"x\":1954.3429443359376,\"routing\":0,\"z\":32.48900070190429}','{\"maxZ\":32.82112068176269,\"minZ\":31.62112068176269,\"coord\":{\"y\":3841.968505859375,\"x\":1954.3829345703128,\"z\":32.41651916503906},\"type\":\"CircleZone\",\"radiusX\":2.5}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(20,'Magasin de vêtements','buy_clothes','acheter des vêtements','{\"w\":279.88,\"y\":-1396.776,\"x\":74.097,\"routing\":0,\"z\":29.674}','{\"maxZ\":30.07,\"type\":\"BoxZone\",\"radiusY\":5,\"coord\":{\"y\":-1396.7760009765626,\"x\":74.09700012207031,\"z\":29.67399978637695},\"radiusX\":4,\"minZ\":28.87,\"useGrid\":false}',NULL,NULL,NULL,NULL,'2026-12-14 00:20:01','2026-12-14 00:20:01'),
(21,'Banque Fleeca - Legion','bank','intéragir avec la banque','{\"routing\":0,\"x\":146.0,\"y\":-1042.0,\"z\":29.37,\"w\":160.0}','{\"coord\":{\"x\":146.0,\"y\":-1042.0,\"z\":29.37},\"radiusX\":1.5,\"minZ\":27.87,\"maxZ\":30.87,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":255,\"green\":255,\"blue\":255,\"globalSize\":0.5,\"scaleZ\":0.5,\"scaleY\":0.5,\"scaleX\":0.5,\"type\":23,\"alpha\":100}','2026-12-14 00:24:00','2026-12-14 00:24:00'),
(22,'Pacific Bank - Comptes','bank_account','gérer vos comptes bancaires','{\"routing\":0,\"x\":264.0,\"y\":224.0,\"z\":106.28,\"w\":345.0}','{\"coord\":{\"x\":264.0,\"y\":224.0,\"z\":106.28},\"radiusX\":1.5,\"minZ\":104.78,\"maxZ\":107.78,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":255,\"green\":255,\"blue\":255,\"globalSize\":0.5,\"scaleZ\":0.5,\"scaleY\":0.5,\"scaleX\":0.5,\"type\":23,\"alpha\":100}','2026-12-14 00:26:00','2026-12-14 00:26:00'),
(23,'Banque Fleeca - Legion','bank','intéragir avec la banque','{\"z\":106.2667236328125,\"y\":213.77142333984376,\"routing\":0,\"x\":238.72088623046876,\"w\":252.28346252441407}','{\"maxZ\":107.7667236328125,\"minZ\":104.7667236328125,\"type\":\"CircleZone\",\"radiusX\":1.5,\"coord\":{\"z\":106.2667236328125,\"y\":213.77142333984376,\"x\":238.72088623046876}}','','','','{\"scaleX\":0.5,\"scaleY\":0.5,\"green\":255,\"type\":23,\"alpha\":100,\"red\":255,\"scaleZ\":0.5,\"globalSize\":0.5,\"blue\":255}','2026-12-14 00:28:45','2026-12-14 00:28:45'),
(24,'Banque Fleeca - Legion','bank','intéragir avec la banque','{\"z\":106.2667236328125,\"y\":216.3164825439453,\"routing\":0,\"x\":239.59121704101563,\"w\":68.031494140625}','{\"maxZ\":107.7667236328125,\"minZ\":104.7667236328125,\"type\":\"CircleZone\",\"radiusX\":1.5,\"coord\":{\"z\":106.2667236328125,\"y\":216.3164825439453,\"x\":239.59121704101563}}','','','','{\"scaleX\":0.5,\"scaleY\":0.5,\"green\":255,\"type\":23,\"alpha\":100,\"red\":255,\"scaleZ\":0.5,\"globalSize\":0.5,\"blue\":255}','2026-12-14 00:28:48','2026-12-14 00:28:48'),
(25,'Banque Fleeca - Legion','bank','intéragir avec la banque','{\"z\":106.2667236328125,\"y\":219.1648406982422,\"routing\":0,\"x\":240.75164794921876,\"w\":331.6535339355469}','{\"maxZ\":107.7667236328125,\"minZ\":104.7667236328125,\"type\":\"CircleZone\",\"radiusX\":1.5,\"coord\":{\"z\":106.2667236328125,\"y\":219.1648406982422,\"x\":240.75164794921876}}','','','','{\"scaleX\":0.5,\"scaleY\":0.5,\"green\":255,\"type\":23,\"alpha\":100,\"red\":255,\"scaleZ\":0.5,\"globalSize\":0.5,\"blue\":255}','2026-12-14 00:28:55','2026-12-14 00:28:55'),
(26,'Banque Fleeca - Legion','bank','intéragir avec la banque','{\"z\":106.2667236328125,\"y\":221.6703338623047,\"routing\":0,\"x\":241.4901123046875,\"w\":340.157470703125}','{\"maxZ\":107.7667236328125,\"minZ\":104.7667236328125,\"type\":\"CircleZone\",\"radiusX\":1.5,\"coord\":{\"z\":106.2667236328125,\"y\":221.6703338623047,\"x\":241.4901123046875}}','','','','{\"scaleX\":0.5,\"scaleY\":0.5,\"green\":255,\"type\":23,\"alpha\":100,\"red\":255,\"scaleZ\":0.5,\"globalSize\":0.5,\"blue\":255}','2026-12-14 00:28:58','2026-12-14 00:28:58'),
(27,'Concessionnaire - Catalogue','test_vehicles','voir le catalogue','{\"routing\":0,\"x\":-799.0,\"y\":-221.0,\"z\":37.08,\"w\":301.0}','{\"coord\":{\"x\":-799.0,\"y\":-221.0,\"z\":37.08},\"radiusX\":1.5,\"minZ\":35.58,\"maxZ\":38.58,\"type\":\"CircleZone\"}',NULL,NULL,'{\"dealer\":1}','{\"red\":255,\"green\":255,\"blue\":255,\"globalSize\":0.5,\"scaleZ\":0.5,\"scaleY\":0.5,\"scaleX\":0.5,\"type\":23,\"alpha\":100}','2026-12-14 00:57:01','2026-12-14 00:57:01'),
(28,'Concessionnaire - Vente','buy_vehicles','acheter un véhicule','{\"routing\":0,\"x\":-797.5,\"y\":-223.5,\"z\":37.08,\"w\":301.0}','{\"coord\":{\"x\":-797.5,\"y\":-223.5,\"z\":37.08},\"radiusX\":1.5,\"minZ\":35.58,\"maxZ\":38.58,\"type\":\"CircleZone\"}',NULL,NULL,'{\"dealer\":1}','{\"red\":255,\"green\":255,\"blue\":255,\"globalSize\":0.5,\"scaleZ\":0.5,\"scaleY\":0.5,\"scaleX\":0.5,\"type\":23,\"alpha\":100}','2026-12-14 00:57:01','2026-12-14 00:57:01'),
(29,'Mairie sud - Carte d\'identité','self_idcard','obtenir sa carte d\'identité','{\"x\":-552.0,\"y\":-201.0,\"z\":38.2,\"w\":165.0,\"routing\":0}','{\"coord\":{\"x\":-552.0,\"y\":-201.0,\"z\":38.2},\"radiusX\":1.0,\"minZ\":37.4,\"maxZ\":38.6,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":127,\"green\":127,\"blue\":127,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":25,\"alpha\":180}','2026-12-14 01:02:23','2026-12-14 01:02:23'),
(30,'Coiffeur - Rockford Hills','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":-814.31,\"y\":-183.82,\"z\":37.57,\"w\":0.0}','{\"coord\":{\"x\":-814.31,\"y\":-183.82,\"z\":37.57},\"radiusX\":2.0,\"minZ\":35.57,\"maxZ\":39.57,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(31,'Coiffeur - Davis','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":136.83,\"y\":-1708.37,\"z\":29.29,\"w\":0.0}','{\"coord\":{\"x\":136.83,\"y\":-1708.37,\"z\":29.29},\"radiusX\":2.0,\"minZ\":27.29,\"maxZ\":31.29,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(32,'Coiffeur - Vespucci','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":-1282.6,\"y\":-1116.76,\"z\":6.99,\"w\":0.0}','{\"coord\":{\"x\":-1282.6,\"y\":-1116.76,\"z\":6.99},\"radiusX\":2.0,\"minZ\":4.99,\"maxZ\":8.99,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(33,'Coiffeur - Sandy Shores','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":1931.51,\"y\":3729.67,\"z\":32.84,\"w\":0.0}','{\"coord\":{\"x\":1931.51,\"y\":3729.67,\"z\":32.84},\"radiusX\":2.0,\"minZ\":30.84,\"maxZ\":34.84,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(34,'Coiffeur - Mirror Park','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":1212.84,\"y\":-472.92,\"z\":66.21,\"w\":0.0}','{\"coord\":{\"x\":1212.84,\"y\":-472.92,\"z\":66.21},\"radiusX\":2.0,\"minZ\":64.21,\"maxZ\":68.21,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(35,'Coiffeur - Hawick','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":-32.89,\"y\":-152.32,\"z\":57.08,\"w\":0.0}','{\"coord\":{\"x\":-32.89,\"y\":-152.32,\"z\":57.08},\"radiusX\":2.0,\"minZ\":55.08,\"maxZ\":59.08,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(36,'Coiffeur - Paleto Bay','hairdresser','voir le coiffeur','{\"routing\":0,\"x\":-278.08,\"y\":6228.46,\"z\":31.7,\"w\":0.0}','{\"coord\":{\"x\":-278.08,\"y\":6228.46,\"z\":31.7},\"radiusX\":2.0,\"minZ\":29.7,\"maxZ\":33.7,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":0.5,\"scaleY\":0.5,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(37,'LS Customs - Burton','customize_vehicle','personnaliser le véhicule','{\"routing\":0,\"x\":-337.38,\"y\":-136.92,\"z\":39.01,\"w\":0.0}','{\"coord\":{\"x\":-337.38,\"y\":-136.92,\"z\":39.01},\"radiusX\":4.0,\"minZ\":36.01,\"maxZ\":42.01,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":2.0,\"scaleY\":2.0,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(38,'LS Customs - Aéroport','customize_vehicle','personnaliser le véhicule','{\"routing\":0,\"x\":-1155.53,\"y\":-2007.18,\"z\":13.18,\"w\":0.0}','{\"coord\":{\"x\":-1155.53,\"y\":-2007.18,\"z\":13.18},\"radiusX\":4.0,\"minZ\":10.18,\"maxZ\":16.18,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":2.0,\"scaleY\":2.0,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(39,'LS Customs - La Mesa','customize_vehicle','personnaliser le véhicule','{\"routing\":0,\"x\":731.81,\"y\":-1088.82,\"z\":22.17,\"w\":0.0}','{\"coord\":{\"x\":731.81,\"y\":-1088.82,\"z\":22.17},\"radiusX\":4.0,\"minZ\":19.17,\"maxZ\":25.17,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":2.0,\"scaleY\":2.0,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(40,'LS Customs - Harmony','customize_vehicle','personnaliser le véhicule','{\"routing\":0,\"x\":1175.04,\"y\":2640.21,\"z\":37.75,\"w\":0.0}','{\"coord\":{\"x\":1175.04,\"y\":2640.21,\"z\":37.75},\"radiusX\":4.0,\"minZ\":34.75,\"maxZ\":40.75,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":2.0,\"scaleY\":2.0,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00'),
(41,'LS Customs - Paleto Bay','customize_vehicle','personnaliser le véhicule','{\"routing\":0,\"x\":110.99,\"y\":6626.39,\"z\":31.79,\"w\":0.0}','{\"coord\":{\"x\":110.99,\"y\":6626.39,\"z\":31.79},\"radiusX\":4.0,\"minZ\":28.79,\"maxZ\":34.79,\"type\":\"CircleZone\"}',NULL,NULL,NULL,'{\"red\":242,\"green\":80,\"blue\":138,\"globalSize\":0.5,\"scaleX\":2.0,\"scaleY\":2.0,\"scaleZ\":0.5,\"type\":23,\"alpha\":120}','2026-12-23 00:00:00','2026-12-23 00:00:00');
ALTER TABLE `joqer_markers` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_number_vars` WRITE;
ALTER TABLE `joqer_number_vars` DISABLE KEYS;
ALTER TABLE `joqer_number_vars` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_peds` WRITE;
ALTER TABLE `joqer_peds` DISABLE KEYS;
ALTER TABLE `joqer_peds` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_props` WRITE;
ALTER TABLE `joqer_props` DISABLE KEYS;
ALTER TABLE `joqer_props` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_vehicle_prop_sets` WRITE;
ALTER TABLE `joqer_vehicle_prop_sets` DISABLE KEYS;
ALTER TABLE `joqer_vehicle_prop_sets` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_world_settings` WRITE;
ALTER TABLE `joqer_world_settings` DISABLE KEYS;
INSERT INTO `joqer_world_settings` (`key`, `value`) VALUES
('DynamicWeatherEnabled','{\"value\":true}'),
('NpcDensity','{\"value\":0.01}'),
('Weather','{\"value\":\"Clear\"}'),
('WeatherCycleState','{\"value\":{\"anchorDate\":\"2026-12-14\"}}');
ALTER TABLE `joqer_world_settings` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;
SET TIME_ZONE=@OLD_TIME_ZONE;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT;
SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS;
SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION;
/*M!100616 SET NOTE_VERBOSITY=@OLD_NOTE_VERBOSITY */;


SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT;
SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS;
SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION;
SET NAMES utf8mb4;
SET @OLD_TIME_ZONE=@@TIME_ZONE;
SET TIME_ZONE='+00:00';
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO';
/*M!100616 SET @OLD_NOTE_VERBOSITY=@@NOTE_VERBOSITY, NOTE_VERBOSITY=0 */;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_groups` WRITE;
ALTER TABLE `joqer_groups` DISABLE KEYS;
INSERT INTO `joqer_groups` (`id`, `name`, `tag`, `owner_character_id`, `created_at`, `type`, `money`, `ads_week`, `ads_used`, `is_default`) VALUES
(46,'Benny\'s Original Motor Works','BENNYS',NULL,'2026-12-13 23:11:46',2,0,NULL,0,0),
(48,'Bahama Mamas','BAHAMAS',NULL,'2026-12-13 23:11:46',2,0,NULL,0,0);
ALTER TABLE `joqer_groups` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;
SET TIME_ZONE=@OLD_TIME_ZONE;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT;
SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS;
SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION;
/*M!100616 SET NOTE_VERBOSITY=@OLD_NOTE_VERBOSITY */;


SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT;
SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS;
SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION;
SET NAMES utf8mb4;
SET @OLD_TIME_ZONE=@@TIME_ZONE;
SET TIME_ZONE='+00:00';
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO';
/*M!100616 SET @OLD_NOTE_VERBOSITY=@@NOTE_VERBOSITY, NOTE_VERBOSITY=0 */;

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `joqer_group_ranks` WRITE;
ALTER TABLE `joqer_group_ranks` DISABLE KEYS;
INSERT INTO `joqer_group_ranks` (`id`, `group_id`, `name`, `rank`, `permissions`, `pay_amount`, `pay_time`) VALUES
(183,46,'Apprenti',0,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',150,900),
(184,46,'Mecanicien',1,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',200,900),
(185,46,'Chef d\'atelier',2,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',250,900),
(186,46,'Patron',3,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',300,900),
(190,48,'Serveur',0,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',100,900),
(191,48,'Barman',1,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',150,900),
(192,48,'Manager',2,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',200,900),
(193,48,'Patron',3,'{\"knowledge.duty\":true,\"knowledge.createbill\":true,\"knowledge.displayads\":true}',250,900);
ALTER TABLE `joqer_group_ranks` ENABLE KEYS;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;
SET TIME_ZONE=@OLD_TIME_ZONE;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT;
SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS;
SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION;
/*M!100616 SET NOTE_VERBOSITY=@OLD_NOTE_VERBOSITY */;

