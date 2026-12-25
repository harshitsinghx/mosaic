BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "room" ADD COLUMN "durationSeconds" bigint;
ALTER TABLE "room" ADD COLUMN "endsAt" timestamp without time zone;
ALTER TABLE "room" ADD COLUMN "endedAt" timestamp without time zone;

--
-- MIGRATION VERSION FOR mosaic
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('mosaic', '20261225204928698-timer-reveal-moderation', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261225204928698-timer-reveal-moderation', "timestamp" = now();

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
