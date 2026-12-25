BEGIN;

--
-- ACTION CREATE TABLE
--
CREATE TABLE "stroke" (
    "id" bigserial PRIMARY KEY,
    "roomId" bigint NOT NULL,
    "participantId" bigint NOT NULL,
    "tileIndex" bigint NOT NULL,
    "clientStrokeId" text NOT NULL,
    "color" text NOT NULL,
    "width" double precision NOT NULL,
    "points" json NOT NULL,
    "createdAt" timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Indexes
CREATE INDEX "stroke_room_tile_id_idx" ON "stroke" USING btree ("roomId", "tileIndex", "id");
CREATE UNIQUE INDEX "stroke_room_participant_client_id_idx" ON "stroke" USING btree ("roomId", "participantId", "clientStrokeId");

--
-- ACTION CREATE FOREIGN KEY
--
ALTER TABLE ONLY "stroke"
    ADD CONSTRAINT "stroke_fk_0"
    FOREIGN KEY("roomId")
    REFERENCES "room"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;
ALTER TABLE ONLY "stroke"
    ADD CONSTRAINT "stroke_fk_1"
    FOREIGN KEY("participantId")
    REFERENCES "participant"("id")
    ON DELETE CASCADE
    ON UPDATE NO ACTION;


--
-- MIGRATION VERSION FOR mosaic
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('mosaic', '20261225195154618-add-strokes', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261225195154618-add-strokes', "timestamp" = now();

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
