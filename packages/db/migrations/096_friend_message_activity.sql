-- Per-friend latest message timestamps, maintained by triggers on messages_log.
-- The chat list and unanswered inbox read this table instead of aggregating the
-- whole messages_log on every admin poll.
--
-- last_visible_* columns follow the chat list rules: test deliveries and
-- unsent (deleted_at) messages are ignored.
-- The remaining columns follow the unanswered inbox rules, which count every
-- logged message.
-- Write messages_log with INSERT, INSERT OR IGNORE or UPDATE only. The row
-- removed by INSERT OR REPLACE does not fire the delete trigger (SQLite's
-- recursive_triggers is off), so its timestamps would stay in this table.
CREATE TABLE IF NOT EXISTS friend_message_activity (
  friend_id                        TEXT PRIMARY KEY,
  last_visible_message_id          TEXT,
  last_visible_message_at          TEXT,
  last_visible_human_reply_at      TEXT,
  last_visible_customer_message_id TEXT,
  last_visible_customer_message_at TEXT,
  last_incoming_at                 TEXT,
  last_human_reply_at              TEXT,
  last_machine_reply_at            TEXT
);

-- Inserts only move timestamps forward, so they merge the new row into the
-- current maximums. MAX() of two values is NULL when either is NULL, hence the
-- COALESCE fallbacks. Ties on created_at resolve to the larger id.
CREATE TRIGGER IF NOT EXISTS track_friend_message_activity_insert
AFTER INSERT ON messages_log
BEGIN
  INSERT INTO friend_message_activity (
    friend_id,
    last_visible_message_id,
    last_visible_message_at,
    last_visible_human_reply_at,
    last_visible_customer_message_id,
    last_visible_customer_message_at,
    last_incoming_at,
    last_human_reply_at,
    last_machine_reply_at
  )
  SELECT
    NEW.friend_id,
    CASE WHEN visible THEN NEW.id END,
    CASE WHEN visible THEN NEW.created_at END,
    CASE WHEN visible AND human_reply THEN NEW.created_at END,
    CASE WHEN visible AND customer_message THEN NEW.id END,
    CASE WHEN visible AND customer_message THEN NEW.created_at END,
    CASE WHEN inbox_incoming THEN NEW.created_at END,
    CASE WHEN human_reply THEN NEW.created_at END,
    CASE WHEN machine_reply THEN NEW.created_at END
  FROM (
    SELECT
      (NEW.delivery_type IS NULL OR NEW.delivery_type != 'test')
        AND NEW.deleted_at IS NULL AS visible,
      NEW.direction = 'outgoing'
        AND NEW.source IN ('manual', 'scheduled_manual', 'line_official') AS human_reply,
      NEW.direction = 'incoming' AND NEW.message_type != 'postback' AS customer_message,
      NEW.direction = 'incoming'
        AND (NEW.source IS NULL OR NEW.source != 'postback') AS inbox_incoming,
      NEW.direction = 'outgoing'
        AND NEW.source IN ('auto_reply', 'automation', 'automation_backfill', 'scenario', 'broadcast') AS machine_reply
  ) AS kind
  WHERE true
  ON CONFLICT(friend_id) DO UPDATE SET
    last_visible_message_id = CASE
      WHEN excluded.last_visible_message_at IS NOT NULL AND (
        friend_message_activity.last_visible_message_at IS NULL
        OR excluded.last_visible_message_at > friend_message_activity.last_visible_message_at
        OR (
          excluded.last_visible_message_at = friend_message_activity.last_visible_message_at
          AND excluded.last_visible_message_id > friend_message_activity.last_visible_message_id
        )
      ) THEN excluded.last_visible_message_id
      ELSE friend_message_activity.last_visible_message_id
    END,
    last_visible_customer_message_id = CASE
      WHEN excluded.last_visible_customer_message_at IS NOT NULL AND (
        friend_message_activity.last_visible_customer_message_at IS NULL
        OR excluded.last_visible_customer_message_at > friend_message_activity.last_visible_customer_message_at
        OR (
          excluded.last_visible_customer_message_at = friend_message_activity.last_visible_customer_message_at
          AND excluded.last_visible_customer_message_id > friend_message_activity.last_visible_customer_message_id
        )
      ) THEN excluded.last_visible_customer_message_id
      ELSE friend_message_activity.last_visible_customer_message_id
    END,
    last_visible_message_at = COALESCE(
      MAX(excluded.last_visible_message_at, friend_message_activity.last_visible_message_at),
      excluded.last_visible_message_at,
      friend_message_activity.last_visible_message_at
    ),
    last_visible_human_reply_at = COALESCE(
      MAX(excluded.last_visible_human_reply_at, friend_message_activity.last_visible_human_reply_at),
      excluded.last_visible_human_reply_at,
      friend_message_activity.last_visible_human_reply_at
    ),
    last_visible_customer_message_at = COALESCE(
      MAX(excluded.last_visible_customer_message_at, friend_message_activity.last_visible_customer_message_at),
      excluded.last_visible_customer_message_at,
      friend_message_activity.last_visible_customer_message_at
    ),
    last_incoming_at = COALESCE(
      MAX(excluded.last_incoming_at, friend_message_activity.last_incoming_at),
      excluded.last_incoming_at,
      friend_message_activity.last_incoming_at
    ),
    last_human_reply_at = COALESCE(
      MAX(excluded.last_human_reply_at, friend_message_activity.last_human_reply_at),
      excluded.last_human_reply_at,
      friend_message_activity.last_human_reply_at
    ),
    last_machine_reply_at = COALESCE(
      MAX(excluded.last_machine_reply_at, friend_message_activity.last_machine_reply_at),
      excluded.last_machine_reply_at,
      friend_message_activity.last_machine_reply_at
    );
END;

-- Full recomputation from messages_log, one row per friend. Used for the
-- backfill below and whenever an existing message changes or disappears,
-- because a maximum cannot be lowered incrementally.
CREATE VIEW IF NOT EXISTS friend_message_activity_from_log AS
SELECT
  f.id AS friend_id,
  (
    SELECT ml.id FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND (ml.delivery_type IS NULL OR ml.delivery_type != 'test')
      AND ml.deleted_at IS NULL
    ORDER BY ml.created_at DESC, ml.id DESC
    LIMIT 1
  ) AS last_visible_message_id,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND (ml.delivery_type IS NULL OR ml.delivery_type != 'test')
      AND ml.deleted_at IS NULL
  ) AS last_visible_message_at,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND (ml.delivery_type IS NULL OR ml.delivery_type != 'test')
      AND ml.deleted_at IS NULL
      AND ml.direction = 'outgoing'
      AND ml.source IN ('manual', 'scheduled_manual', 'line_official')
  ) AS last_visible_human_reply_at,
  (
    SELECT ml.id FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND (ml.delivery_type IS NULL OR ml.delivery_type != 'test')
      AND ml.deleted_at IS NULL
      AND ml.direction = 'incoming'
      AND ml.message_type != 'postback'
    ORDER BY ml.created_at DESC, ml.id DESC
    LIMIT 1
  ) AS last_visible_customer_message_id,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND (ml.delivery_type IS NULL OR ml.delivery_type != 'test')
      AND ml.deleted_at IS NULL
      AND ml.direction = 'incoming'
      AND ml.message_type != 'postback'
  ) AS last_visible_customer_message_at,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND ml.direction = 'incoming'
      AND (ml.source IS NULL OR ml.source != 'postback')
  ) AS last_incoming_at,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND ml.direction = 'outgoing'
      AND ml.source IN ('manual', 'scheduled_manual', 'line_official')
  ) AS last_human_reply_at,
  (
    SELECT MAX(ml.created_at) FROM messages_log ml
    WHERE ml.friend_id = f.id
      AND ml.direction = 'outgoing'
      AND ml.source IN ('auto_reply', 'automation', 'automation_backfill', 'scenario', 'broadcast')
  ) AS last_machine_reply_at
FROM friends f;

CREATE TRIGGER IF NOT EXISTS track_friend_message_activity_update
AFTER UPDATE OF id, friend_id, direction, message_type, source, delivery_type, deleted_at, created_at
ON messages_log
BEGIN
  INSERT INTO friend_message_activity (
    friend_id,
    last_visible_message_id,
    last_visible_message_at,
    last_visible_human_reply_at,
    last_visible_customer_message_id,
    last_visible_customer_message_at,
    last_incoming_at,
    last_human_reply_at,
    last_machine_reply_at
  )
  SELECT
    friend_id,
    last_visible_message_id,
    last_visible_message_at,
    last_visible_human_reply_at,
    last_visible_customer_message_id,
    last_visible_customer_message_at,
    last_incoming_at,
    last_human_reply_at,
    last_machine_reply_at
  FROM friend_message_activity_from_log
  WHERE friend_id IN (OLD.friend_id, NEW.friend_id)
  ON CONFLICT(friend_id) DO UPDATE SET
    last_visible_message_id = excluded.last_visible_message_id,
    last_visible_message_at = excluded.last_visible_message_at,
    last_visible_human_reply_at = excluded.last_visible_human_reply_at,
    last_visible_customer_message_id = excluded.last_visible_customer_message_id,
    last_visible_customer_message_at = excluded.last_visible_customer_message_at,
    last_incoming_at = excluded.last_incoming_at,
    last_human_reply_at = excluded.last_human_reply_at,
    last_machine_reply_at = excluded.last_machine_reply_at;
END;

CREATE TRIGGER IF NOT EXISTS track_friend_message_activity_delete
AFTER DELETE ON messages_log
BEGIN
  INSERT INTO friend_message_activity (
    friend_id,
    last_visible_message_id,
    last_visible_message_at,
    last_visible_human_reply_at,
    last_visible_customer_message_id,
    last_visible_customer_message_at,
    last_incoming_at,
    last_human_reply_at,
    last_machine_reply_at
  )
  SELECT
    friend_id,
    last_visible_message_id,
    last_visible_message_at,
    last_visible_human_reply_at,
    last_visible_customer_message_id,
    last_visible_customer_message_at,
    last_incoming_at,
    last_human_reply_at,
    last_machine_reply_at
  FROM friend_message_activity_from_log
  WHERE friend_id = OLD.friend_id
  ON CONFLICT(friend_id) DO UPDATE SET
    last_visible_message_id = excluded.last_visible_message_id,
    last_visible_message_at = excluded.last_visible_message_at,
    last_visible_human_reply_at = excluded.last_visible_human_reply_at,
    last_visible_customer_message_id = excluded.last_visible_customer_message_id,
    last_visible_customer_message_at = excluded.last_visible_customer_message_at,
    last_incoming_at = excluded.last_incoming_at,
    last_human_reply_at = excluded.last_human_reply_at,
    last_machine_reply_at = excluded.last_machine_reply_at;
END;

-- Backfill after the triggers exist, so a message written while this file is
-- applied is either already in messages_log here or tracked by the triggers.
INSERT INTO friend_message_activity (
  friend_id,
  last_visible_message_id,
  last_visible_message_at,
  last_visible_human_reply_at,
  last_visible_customer_message_id,
  last_visible_customer_message_at,
  last_incoming_at,
  last_human_reply_at,
  last_machine_reply_at
)
SELECT
  friend_id,
  last_visible_message_id,
  last_visible_message_at,
  last_visible_human_reply_at,
  last_visible_customer_message_id,
  last_visible_customer_message_at,
  last_incoming_at,
  last_human_reply_at,
  last_machine_reply_at
FROM friend_message_activity_from_log
WHERE friend_id IN (SELECT friend_id FROM messages_log)
ON CONFLICT(friend_id) DO UPDATE SET
  last_visible_message_id = excluded.last_visible_message_id,
  last_visible_message_at = excluded.last_visible_message_at,
  last_visible_human_reply_at = excluded.last_visible_human_reply_at,
  last_visible_customer_message_id = excluded.last_visible_customer_message_id,
  last_visible_customer_message_at = excluded.last_visible_customer_message_at,
  last_incoming_at = excluded.last_incoming_at,
  last_human_reply_at = excluded.last_human_reply_at,
  last_machine_reply_at = excluded.last_machine_reply_at;
