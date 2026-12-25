BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "participant" ADD COLUMN "tileIndex" bigint;
CREATE UNIQUE INDEX "participant_room_tile_idx" ON "participant" USING btree ("roomId", "tileIndex");
--
-- ACTION ALTER TABLE
--
ALTER TABLE "room" ADD COLUMN "imageKey" text;
ALTER TABLE "room" ADD COLUMN "rows" bigint;
ALTER TABLE "room" ADD COLUMN "cols" bigint;
ALTER TABLE "room" ADD COLUMN "startedAt" timestamp without time zone;

--
-- MIGRATION VERSION FOR mosaic
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('mosaic', '20261225171117772-start-game-and-tiles', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261225171117772-start-game-and-tiles', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_idp
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_idp', '20261125164232178', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261125164232178', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod_auth_core
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod_auth_core', '20261016112140362', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112140362', "timestamp" = now();


COMMIT;
