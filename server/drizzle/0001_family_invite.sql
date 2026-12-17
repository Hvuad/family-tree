CREATE TABLE `family_invite` (
	`tokenHash` varchar(64) NOT NULL,
	`familyId` int NOT NULL,
	`personId` varchar(64) NOT NULL,
	`role` enum('editor','viewer') NOT NULL,
	`createdBy` varchar(36) NOT NULL,
	`expiresAt` timestamp(3) NOT NULL,
	`usedBy` varchar(36),
	`usedAt` timestamp(3),
	`createdAt` timestamp(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
	CONSTRAINT `family_invite_tokenHash` PRIMARY KEY(`tokenHash`)
);
--> statement-breakpoint
ALTER TABLE `family_invite` ADD CONSTRAINT `family_invite_familyId_family_id_fk` FOREIGN KEY (`familyId`) REFERENCES `family`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_invite` ADD CONSTRAINT `family_invite_createdBy_user_id_fk` FOREIGN KEY (`createdBy`) REFERENCES `user`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `family_invite` ADD CONSTRAINT `family_invite_usedBy_user_id_fk` FOREIGN KEY (`usedBy`) REFERENCES `user`(`id`) ON DELETE set null ON UPDATE no action;--> statement-breakpoint
CREATE INDEX `family_invite_family_idx` ON `family_invite` (`familyId`);