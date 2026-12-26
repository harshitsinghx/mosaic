BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "stroke" ADD COLUMN "gestureId" text NOT NULL DEFAULT 'legacy'::text;
CREATE INDEX "stroke_room_participant_gesture_idx" ON "stroke" USING btree ("roomId", "participantId", "gestureId");
--
-- ACTION CREATE TABLE
--
CREATE TABLE "undone_gesture" (
    "id" bigserial PRIMARY KEY,
    "roomId" bigint NOT NULL,
    "participantId" bigint NOT NULL,
    "gestureId" text NOT NULL,
    "undoneAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE UNIQUE INDEX "undone_gesture_unique_idx" ON "undone_gesture" USING btree ("roomId", "participantId", "gestureId");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "undone_gesture"
    ADD CONSTRAINT "undone_gesture_fk_0"
    FOREIGN KEY("roomId")
    REFERENCES "room"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "undone_gesture"
    ADD CONSTRAINT "undone_gesture_fk_1"
    FOREIGN KEY("participantId")
    REFERENCES "participant"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR mosaic
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('mosaic', '20261226190143346-add-gesture-undo', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261226190143346-add-gesture-undo', "timestamp" = now();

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
