CREATE TABLE `account` (
	`id` varchar(36) NOT NULL,
	`accountId` text NOT NULL,
	`providerId` text NOT NULL,
	`userId` varchar(36) NOT NULL,
	`accessToken` text,
	`refreshToken` text,
	`idToken` text,
	`accessTokenExpiresAt` timestamp(3),
	`refreshTokenExpiresAt` timestamp(3),
	`scope` text,
	`password` text,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `account_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `family` (
	`id` int AUTO_INCREMENT NOT NULL,
	`name` varchar(120) NOT NULL DEFAULT '',
	`ownerId` varchar(36) NOT NULL,
	`version` int NOT NULL DEFAULT 0,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `family_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `family_member` (
	`familyId` int NOT NULL,
	`userId` varchar(36) NOT NULL,
	`role` enum('owner','editor','viewer') NOT NULL,
	`meId` varchar(64),
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `family_member_familyId_userId_pk` PRIMARY KEY(`familyId`,`userId`)
);
--> statement-breakpoint
CREATE TABLE `family_photo` (
	`familyId` int NOT NULL,
	`hash` varchar(64) NOT NULL,
	`data` mediumblob NOT NULL,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `family_photo_familyId_hash_pk` PRIMARY KEY(`familyId`,`hash`)
);
--> statement-breakpoint
CREATE TABLE `family_revision` (
	`id` int AUTO_INCREMENT NOT NULL,
	`familyId` int NOT NULL,
	`version` int NOT NULL,
	`userId` varchar(36),
	`action` enum('save','revert') NOT NULL,
	`revertedFrom` int,
	`changes` json NOT NULL,
	`peopleCount` int NOT NULL,
	`snapshot` json NOT NULL,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `family_revision_id` PRIMARY KEY(`id`),
	CONSTRAINT `family_revision_version_idx` UNIQUE(`familyId`,`version`)
);
--> statement-breakpoint
CREATE TABLE `glossary_term` (
	`id` int AUTO_INCREMENT NOT NULL,
	`key` varchar(64) NOT NULL,
	`category` enum('close','paternal','maternal','inlaw','other') NOT NULL DEFAULT 'other',
	`relation` varchar(255) NOT NULL,
	`english` varchar(255) NOT NULL DEFAULT '',
	`thai` varchar(120) NOT NULL,
	`hanzi` varchar(120) NOT NULL DEFAULT '',
	`teochew` varchar(120) NOT NULL DEFAULT '',
	`hainan` varchar(120) NOT NULL DEFAULT '',
	`note` text,
	`createdBy` varchar(36),
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `glossary_term_id` PRIMARY KEY(`id`),
	CONSTRAINT `glossary_term_key_idx` UNIQUE(`key`)
);
--> statement-breakpoint
CREATE TABLE `person` (
	`familyId` int NOT NULL,
	`id` varchar(64) NOT NULL,
	`name` varchar(120) NOT NULL DEFAULT '',
	`fullName` varchar(255) NOT NULL DEFAULT '',
	`gender` enum('male','female') NOT NULL,
	`birthYear` smallint,
	`alive` boolean NOT NULL DEFAULT true,
	`fatherId` varchar(64),
	`motherId` varchar(64),
	`spouseIds` json NOT NULL,
	`photoHash` varchar(64),
	`seq` int NOT NULL DEFAULT 0,
	CONSTRAINT `person_familyId_id_pk` PRIMARY KEY(`familyId`,`id`)
);
--> statement-breakpoint
CREATE TABLE `progress` (
	`userId` varchar(36) NOT NULL,
	`points` int NOT NULL DEFAULT 0,
	`bestStreak` int NOT NULL DEFAULT 0,
	`hainanCorrect` int NOT NULL DEFAULT 0,
	`addedPeople` int NOT NULL DEFAULT 0,
	`stars` json NOT NULL,
	`badges` json NOT NULL,
	`cards` json NOT NULL,
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `progress_userId` PRIMARY KEY(`userId`)
);
--> statement-breakpoint
CREATE TABLE `session` (
	`id` varchar(36) NOT NULL,
	`expiresAt` timestamp(3) NOT NULL,
	`token` varchar(255) NOT NULL,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`ipAddress` text,
	`userAgent` text,
	`userId` varchar(36) NOT NULL,
	CONSTRAINT `session_id` PRIMARY KEY(`id`),
	CONSTRAINT `session_token_unique` UNIQUE(`token`)
);
--> statement-breakpoint
CREATE TABLE `user` (
	`id` varchar(36) NOT NULL,
	`name` varchar(255) NOT NULL,
	`email` varchar(255) NOT NULL,
	`emailVerified` boolean NOT NULL DEFAULT false,
	`image` text,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `user_id` PRIMARY KEY(`id`),
	CONSTRAINT `user_email_unique` UNIQUE(`email`)
);
--> statement-breakpoint
CREATE TABLE `verification` (
	`id` varchar(36) NOT NULL,
	`identifier` varchar(255) NOT NULL,
	`value` text NOT NULL,
	`expiresAt` timestamp(3) NOT NULL,
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	`updatedAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `verification_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
ALTER TABLE `account` ADD CONSTRAINT `account_userId_user_id_fk` FOREIGN KEY (`userId`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family` ADD CONSTRAINT `family_ownerId_user_id_fk` FOREIGN KEY (`ownerId`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_member` ADD CONSTRAINT `family_member_familyId_family_id_fk` FOREIGN KEY (`familyId`) REFERENCES `family`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_member` ADD CONSTRAINT `family_member_userId_user_id_fk` FOREIGN KEY (`userId`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_photo` ADD CONSTRAINT `family_photo_familyId_family_id_fk` FOREIGN KEY (`familyId`) REFERENCES `family`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_revision` ADD CONSTRAINT `family_revision_familyId_family_id_fk` FOREIGN KEY (`familyId`) REFERENCES `family`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_revision` ADD CONSTRAINT `family_revision_userId_user_id_fk` FOREIGN KEY (`userId`) REFERENCES `user`(`id`) ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `glossary_term` ADD CONSTRAINT `glossary_term_createdBy_user_id_fk` FOREIGN KEY (`createdBy`) REFERENCES `user`(`id`) ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `person` ADD CONSTRAINT `person_familyId_family_id_fk` FOREIGN KEY (`familyId`) REFERENCES `family`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `progress` ADD CONSTRAINT `progress_userId_user_id_fk` FOREIGN KEY (`userId`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `session` ADD CONSTRAINT `session_userId_user_id_fk` FOREIGN KEY (`userId`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX `account_user_idx` ON `account` (`userId`);--> statement-breakpoint
CREATE INDEX `family_member_user_idx` ON `family_member` (`userId`);--> statement-breakpoint
CREATE INDEX `session_user_idx` ON `session` (`userId`);--> statement-breakpoint
CREATE INDEX `verification_identifier_idx` ON `verification` (`identifier`);