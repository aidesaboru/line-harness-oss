-- Generated from schema.sql + migrations by scripts/generate-bootstrap.mjs.
-- Do not edit manually. Run `pnpm --dir packages/db generate:bootstrap`.
CREATE TABLE account_health_logs (
  id              TEXT PRIMARY KEY,
  line_account_id TEXT NOT NULL,
  error_code      INTEGER,
  error_count     INTEGER NOT NULL DEFAULT 0,
  check_period    TEXT NOT NULL,
  risk_level      TEXT NOT NULL DEFAULT 'normal' CHECK (risk_level IN ('normal', 'warning', 'danger')),
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE account_migrations (
  id               TEXT PRIMARY KEY,
  from_account_id  TEXT NOT NULL,
  to_account_id    TEXT NOT NULL,
  status           TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'completed', 'failed')),
  migrated_count   INTEGER NOT NULL DEFAULT 0,
  total_count      INTEGER NOT NULL DEFAULT 0,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  completed_at     TEXT
);

CREATE TABLE account_settings (
  id              TEXT PRIMARY KEY,
  line_account_id TEXT NOT NULL,
  key             TEXT NOT NULL,
  value           TEXT NOT NULL,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(line_account_id, key)
);

CREATE TABLE ad_conversion_logs (
  id                  TEXT PRIMARY KEY,
  ad_platform_id      TEXT NOT NULL,
  friend_id           TEXT NOT NULL,
  conversion_point_id TEXT,
  event_name          TEXT NOT NULL,
  click_id            TEXT,
  click_id_type       TEXT,
  status              TEXT DEFAULT 'pending',
  request_body        TEXT,
  response_body       TEXT,
  error_message       TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE ad_platforms (
  id           TEXT PRIMARY KEY,
  name         TEXT NOT NULL,
  display_name TEXT,
  config       TEXT NOT NULL DEFAULT '{}',
  is_active    INTEGER DEFAULT 1,
  created_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE admin_users (
  id            TEXT PRIMARY KEY,
  email         TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE affiliate_clicks (
  id           TEXT PRIMARY KEY,
  affiliate_id TEXT NOT NULL REFERENCES affiliates (id) ON DELETE CASCADE,
  url          TEXT,
  ip_address   TEXT,
  created_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE affiliates (
  id              TEXT PRIMARY KEY,
  name            TEXT NOT NULL,
  code            TEXT NOT NULL UNIQUE,
  commission_rate REAL NOT NULL DEFAULT 0,
  is_active       INTEGER NOT NULL DEFAULT 1,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE ai_usage_alerts (
  alert_key     TEXT PRIMARY KEY CHECK (length(alert_key) BETWEEN 1 AND 64),
  used_neurons  INTEGER NOT NULL CHECK (used_neurons >= 0),
  limit_neurons INTEGER NOT NULL CHECK (limit_neurons >= 0),
  created_at    TEXT NOT NULL
);

CREATE TABLE ai_usage_daily (
  usage_date                  TEXT NOT NULL CHECK (
                                usage_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
                              ),
  feature                     TEXT NOT NULL CHECK (length(feature) BETWEEN 1 AND 64),
  model                       TEXT NOT NULL CHECK (length(model) BETWEEN 1 AND 128),
  request_count               INTEGER NOT NULL DEFAULT 0 CHECK (request_count >= 0),
  unmetered_request_count     INTEGER NOT NULL DEFAULT 0 CHECK (
                                unmetered_request_count BETWEEN 0 AND request_count
                              ),
  prompt_tokens               INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens           INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  estimated_prompt_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (estimated_prompt_tokens >= 0),
  estimated_completion_tokens INTEGER NOT NULL DEFAULT 0 CHECK (estimated_completion_tokens >= 0),
  neurons                     INTEGER NOT NULL DEFAULT 0 CHECK (neurons >= 0),
  updated_at                  TEXT NOT NULL,
  PRIMARY KEY (usage_date, feature, model)
);

CREATE TABLE app_notification_inbox (
  id                TEXT PRIMARY KEY,
  notification_key  TEXT NOT NULL,
  recipient_staff_id TEXT NOT NULL,
  line_account_id   TEXT,
  kind              TEXT NOT NULL,
  title             TEXT NOT NULL,
  body              TEXT NOT NULL,
  href              TEXT NOT NULL,
  source_created_at TEXT NOT NULL,
  read_at           TEXT,
  snoozed_until     TEXT,
  dismissed_at      TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(recipient_staff_id, notification_key)
);

CREATE TABLE auto_replies (
  id               TEXT PRIMARY KEY,
  keyword          TEXT NOT NULL,
  match_type       TEXT NOT NULL CHECK (match_type IN ('exact', 'contains')) DEFAULT 'exact',
  response_type    TEXT NOT NULL DEFAULT 'text',
  response_content TEXT NOT NULL,
  template_id      TEXT REFERENCES templates(id) ON DELETE SET NULL,
  line_account_id  TEXT DEFAULT NULL,
  is_active        INTEGER NOT NULL DEFAULT 1,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE automation_logs (
  id             TEXT PRIMARY KEY,
  automation_id  TEXT NOT NULL REFERENCES automations (id) ON DELETE CASCADE,
  friend_id      TEXT REFERENCES friends (id) ON DELETE SET NULL,
  event_data     TEXT,
  actions_result TEXT,
  status         TEXT NOT NULL DEFAULT 'success' CHECK (status IN ('success', 'partial', 'failed')),
  created_at     TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE automations (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  description TEXT,
  event_type  TEXT NOT NULL,
  conditions  TEXT NOT NULL DEFAULT '{}',
  actions     TEXT NOT NULL DEFAULT '[]',
  is_active   INTEGER NOT NULL DEFAULT 1,
  priority    INTEGER NOT NULL DEFAULT 0,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, line_account_id TEXT);

CREATE TABLE booking_idempotency_keys (
  key              TEXT PRIMARY KEY,
  line_account_id  TEXT NOT NULL,
  friend_id        TEXT NOT NULL,
  response_status  INTEGER NOT NULL,
  response_body    TEXT NOT NULL,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  expires_at       TEXT NOT NULL                  -- UTC ISO8601
);

CREATE TABLE booking_reminders (
  id            TEXT PRIMARY KEY,
  booking_id    TEXT NOT NULL,
  kind          TEXT NOT NULL CHECK (kind IN ('day_before','hours_before')),
  scheduled_at  TEXT NOT NULL,                                -- UTC ISO8601
  sent_at       TEXT,                                         -- UTC ISO8601
  status        TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','sent','failed','failed_permanent','cancelled')),
  retry_count   INTEGER NOT NULL DEFAULT 0,
  last_error    TEXT,
  FOREIGN KEY (booking_id) REFERENCES bookings(id)
);

CREATE TABLE bookings (
  id                      TEXT PRIMARY KEY,
  line_account_id         TEXT NOT NULL,
  friend_id               TEXT NOT NULL,        -- friends.id
  staff_id                TEXT NOT NULL,
  menu_id                 TEXT NOT NULL,
  starts_at               TEXT NOT NULL,        -- UTC ISO8601 (Z)
  ends_at                 TEXT NOT NULL,        -- UTC ISO8601 (Z)
  block_ends_at           TEXT NOT NULL,        -- ends_at + buffer_after。衝突判定
  status                  TEXT NOT NULL CHECK (status IN ('requested','confirmed','rejected','expired','cancelled','completed','no_show')),
  customer_note           TEXT,
  internal_note           TEXT,
  price_at_booking        INTEGER NOT NULL,
  requested_at            TEXT NOT NULL,        -- UTC ISO8601
  decided_at              TEXT,                 -- UTC ISO8601
  decided_by_staff_id     TEXT,
  external_event_id       TEXT,                 -- Phase 3 余地 (Google Calendar)
  external_calendar_id    TEXT,                 -- Phase 3 余地
  created_at              TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at              TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  FOREIGN KEY (line_account_id) REFERENCES line_accounts(id),
  FOREIGN KEY (friend_id) REFERENCES friends(id),
  FOREIGN KEY (staff_id) REFERENCES staff(id),
  FOREIGN KEY (menu_id) REFERENCES menus(id)
);

CREATE TABLE broadcast_insights (
  id                  TEXT PRIMARY KEY,
  broadcast_id        TEXT NOT NULL REFERENCES broadcasts(id) ON DELETE CASCADE,
  delivered           INTEGER,
  unique_impression   INTEGER,
  unique_click        INTEGER,
  unique_media_played INTEGER,
  open_rate           REAL,
  click_rate          REAL,
  raw_response        TEXT,
  status              TEXT NOT NULL CHECK (status IN ('pending', 'ready', 'failed')),
  retry_count         INTEGER NOT NULL DEFAULT 0,
  fetched_at          TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE "broadcasts" (
  id                 TEXT PRIMARY KEY,
  title              TEXT NOT NULL,
  message_type       TEXT NOT NULL CHECK (message_type IN ('text', 'image', 'flex')),
  message_content    TEXT NOT NULL,
  target_type        TEXT NOT NULL CHECK (target_type IN ('all', 'tag', 'segment', 'multi-account-dedup')) DEFAULT 'all',
  target_tag_id      TEXT REFERENCES tags (id) ON DELETE SET NULL,
  status             TEXT NOT NULL CHECK (status IN ('draft', 'scheduled', 'sending', 'sent')) DEFAULT 'draft',
  scheduled_at       TEXT,
  sent_at            TEXT,
  total_count        INTEGER NOT NULL DEFAULT 0,
  success_count      INTEGER NOT NULL DEFAULT 0,
  created_at         TEXT NOT NULL DEFAULT (datetime('now')),
  line_account_id    TEXT,
  alt_text           TEXT,
  line_request_id    TEXT,
  aggregation_unit   TEXT,
  batch_offset       INTEGER NOT NULL DEFAULT 0,
  segment_conditions TEXT,
  account_ids        TEXT CHECK (account_ids IS NULL OR json_valid(account_ids)),
  dedup_priority     TEXT CHECK (dedup_priority IS NULL OR json_valid(dedup_priority)),
  failed_account_ids TEXT CHECK (failed_account_ids IS NULL OR json_valid(failed_account_ids))
, dedup_progress TEXT, batch_lock_at TEXT);

CREATE TABLE calendar_bookings (
  id             TEXT PRIMARY KEY,
  connection_id  TEXT NOT NULL REFERENCES google_calendar_connections (id) ON DELETE CASCADE,
  friend_id      TEXT REFERENCES friends (id) ON DELETE SET NULL,
  event_id       TEXT,
  title          TEXT NOT NULL,
  start_at       TEXT NOT NULL,
  end_at         TEXT NOT NULL,
  status         TEXT NOT NULL DEFAULT 'confirmed' CHECK (status IN ('confirmed', 'cancelled', 'completed')),
  metadata       TEXT,
  created_at     TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at     TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE chat_confirmation_events (
  id                    TEXT PRIMARY KEY,
  friend_id             TEXT NOT NULL REFERENCES friends(id) ON DELETE CASCADE,
  line_account_id       TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  staff_id              TEXT NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  staff_name            TEXT NOT NULL,
  confirmed_message_id  TEXT NOT NULL,
  confirmed_message_at  TEXT NOT NULL,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (friend_id, staff_id, confirmed_message_id)
);

CREATE TABLE chat_internal_messages (
  id              TEXT PRIMARY KEY,
  friend_id       TEXT NOT NULL REFERENCES friends(id) ON DELETE CASCADE,
  line_account_id TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  parent_id       TEXT REFERENCES chat_internal_messages(id) ON DELETE CASCADE,
  body            TEXT NOT NULL,
  mentions        TEXT NOT NULL DEFAULT '[]',
  created_by      TEXT,
  created_by_name TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, reactions TEXT NOT NULL DEFAULT '{}');

CREATE TABLE chat_reminder_completion_events (
  id                    TEXT PRIMARY KEY,
  friend_id             TEXT NOT NULL REFERENCES friends(id) ON DELETE RESTRICT,
  line_account_id       TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  staff_id              TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  staff_name            TEXT NOT NULL,
  confirmed_message_id  TEXT NOT NULL,
  confirmed_message_at  TEXT NOT NULL,
  completed_at          TEXT NOT NULL
);

CREATE TABLE chat_typing_status (
  id              TEXT PRIMARY KEY,
  chat_id         TEXT NOT NULL REFERENCES chats (id) ON DELETE CASCADE,
  friend_id       TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  staff_id        TEXT NOT NULL,
  staff_name      TEXT NOT NULL,
  line_account_id TEXT,
  expires_at      TEXT NOT NULL,
  updated_at      TEXT NOT NULL,
  UNIQUE (chat_id, staff_id)
);

CREATE TABLE chats (
  id            TEXT PRIMARY KEY,
  friend_id     TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  operator_id   TEXT REFERENCES operators (id) ON DELETE SET NULL,
  status        TEXT NOT NULL DEFAULT 'unread' CHECK (status IN ('unread', 'in_progress', 'resolved')),
  notes         TEXT,
  last_message_at TEXT,
  created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, line_account_id TEXT, is_long_term INTEGER NOT NULL DEFAULT 0 CHECK (is_long_term IN (0, 1)));

CREATE TABLE conversion_events (
  id                  TEXT PRIMARY KEY,
  conversion_point_id TEXT NOT NULL REFERENCES conversion_points (id) ON DELETE CASCADE,
  friend_id           TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  user_id             TEXT,
  affiliate_code      TEXT,
  metadata            TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE conversion_points (
  id         TEXT PRIMARY KEY,
  name       TEXT NOT NULL,
  event_type TEXT NOT NULL,
  value      REAL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE entry_routes (
  id          TEXT PRIMARY KEY,
  ref_code    TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL,
  tag_id      TEXT REFERENCES tags (id) ON DELETE SET NULL,
  scenario_id TEXT REFERENCES scenarios (id) ON DELETE SET NULL,
  redirect_url TEXT,
  is_active   INTEGER NOT NULL DEFAULT 1,
  created_at  TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at  TEXT NOT NULL DEFAULT (datetime('now'))
, pool_id TEXT REFERENCES traffic_pools (id) ON DELETE SET NULL, intro_template_id TEXT REFERENCES message_templates (id) ON DELETE SET NULL, run_account_friend_add_scenarios INTEGER NOT NULL DEFAULT 1);

CREATE TABLE event_booking_idempotency_keys (
  key              TEXT PRIMARY KEY,
  line_account_id  TEXT NOT NULL,
  friend_id        TEXT NOT NULL,
  response_status  INTEGER NOT NULL,
  response_body    TEXT NOT NULL,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  expires_at       TEXT NOT NULL
);

CREATE TABLE event_booking_reminders (
  id            TEXT PRIMARY KEY,
  booking_id    TEXT NOT NULL,
  kind          TEXT NOT NULL CHECK (kind IN ('day_before','hours_before')),
  scheduled_at  TEXT NOT NULL,
  sent_at       TEXT,
  status        TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','sent','failed','failed_permanent','cancelled')),
  retry_count   INTEGER NOT NULL DEFAULT 0,
  last_error    TEXT,
  FOREIGN KEY (booking_id) REFERENCES event_bookings(id)
);

CREATE TABLE event_bookings (
  id                    TEXT PRIMARY KEY,
  line_account_id       TEXT NOT NULL,
  event_id              TEXT NOT NULL,
  slot_id               TEXT NOT NULL,
  friend_id             TEXT NOT NULL,
  status                TEXT NOT NULL CHECK (status IN ('requested','confirmed','rejected','cancelled','expired','no_show','attended')),
  customer_note         TEXT,
  internal_note         TEXT,
  requested_at          TEXT NOT NULL,
  decided_at            TEXT,
  decided_by_staff_id   TEXT,
  cancelled_at          TEXT,
  cancelled_by          TEXT CHECK (cancelled_by IN ('friend','admin','system')),
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')), identity_key TEXT,
  FOREIGN KEY (line_account_id) REFERENCES line_accounts(id),
  FOREIGN KEY (event_id) REFERENCES events(id),
  FOREIGN KEY (slot_id) REFERENCES event_slots(id),
  FOREIGN KEY (friend_id) REFERENCES friends(id)
);

CREATE TABLE event_slots (
  id          TEXT PRIMARY KEY,
  event_id    TEXT NOT NULL,
  starts_at   TEXT NOT NULL,
  ends_at     TEXT NOT NULL,
  capacity    INTEGER,
  is_active   INTEGER NOT NULL DEFAULT 1,
  sort_order  INTEGER NOT NULL DEFAULT 0,
  deleted_at  TEXT,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  FOREIGN KEY (event_id) REFERENCES events(id)
);

CREATE TABLE events (
  id                            TEXT PRIMARY KEY,
  line_account_id               TEXT NOT NULL,
  name                          TEXT NOT NULL,
  venue_name                    TEXT,
  venue_url                     TEXT,
  image_url                     TEXT,
  description                   TEXT,
  description_centered          INTEGER NOT NULL DEFAULT 0,
  max_bookings_per_friend       INTEGER,
  requires_approval             INTEGER NOT NULL DEFAULT 0,
  cancel_deadline_hours_before  INTEGER,
  reminder_day_before_enabled   INTEGER NOT NULL DEFAULT 1,
  reminder_hours_before         INTEGER,
  is_published                  INTEGER NOT NULL DEFAULT 0,
  folder_id                     TEXT,
  sort_order                    INTEGER NOT NULL DEFAULT 0,
  deleted_at                    TEXT,
  created_at                    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at                    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')), target_type TEXT NOT NULL DEFAULT 'single'
  CHECK (target_type IN ('single', 'multi-account-dedup')), account_ids TEXT
  CHECK (account_ids IS NULL OR json_valid(account_ids)), dedup_priority TEXT
  CHECK (dedup_priority IS NULL OR json_valid(dedup_priority)), failed_account_ids TEXT
  CHECK (failed_account_ids IS NULL OR json_valid(failed_account_ids)), confirmation_message_extra TEXT, reminder_message_extra TEXT, og_title TEXT, og_description TEXT, og_image_url TEXT,
  FOREIGN KEY (line_account_id) REFERENCES line_accounts(id)
);

CREATE TABLE form_opens (
  id TEXT PRIMARY KEY,
  form_id TEXT NOT NULL,
  friend_id TEXT,
  friend_name TEXT,
  opened_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE form_submissions (
  id TEXT PRIMARY KEY,
  form_id TEXT NOT NULL REFERENCES forms (id) ON DELETE CASCADE,
  friend_id TEXT REFERENCES friends (id) ON DELETE SET NULL,
  data TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE forms (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  fields TEXT NOT NULL DEFAULT '[]',
  on_submit_tag_id TEXT REFERENCES tags (id) ON DELETE SET NULL,
  on_submit_scenario_id TEXT REFERENCES scenarios (id) ON DELETE SET NULL,
  save_to_metadata INTEGER NOT NULL DEFAULT 1,
  is_active INTEGER NOT NULL DEFAULT 1,
  submit_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
, on_submit_message_type TEXT CHECK (on_submit_message_type IN ('text', 'flex')) DEFAULT NULL, on_submit_message_content TEXT DEFAULT NULL, on_submit_webhook_url TEXT, on_submit_webhook_headers TEXT, on_submit_webhook_fail_message TEXT, og_title TEXT, og_description TEXT, og_image_url TEXT);

CREATE TABLE friend_message_activity (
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

CREATE TABLE friend_reminder_deliveries (
  id                TEXT PRIMARY KEY,
  friend_reminder_id TEXT NOT NULL REFERENCES friend_reminders (id) ON DELETE CASCADE,
  reminder_step_id  TEXT NOT NULL REFERENCES reminder_steps (id) ON DELETE CASCADE,
  delivered_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (friend_reminder_id, reminder_step_id)
);

CREATE TABLE friend_reminders (
  id              TEXT PRIMARY KEY,
  friend_id       TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  reminder_id     TEXT NOT NULL REFERENCES reminders (id) ON DELETE CASCADE,
  target_date     TEXT NOT NULL,
  status          TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed', 'cancelled')),
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE "friend_scenarios" (
  id                 TEXT PRIMARY KEY,
  friend_id          TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  scenario_id        TEXT NOT NULL REFERENCES scenarios (id) ON DELETE CASCADE,
  current_step_order INTEGER NOT NULL DEFAULT 0,
  status             TEXT NOT NULL CHECK (status IN ('active', 'paused', 'completed', 'delivering')) DEFAULT 'active',
  started_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  next_delivery_at   TEXT,
  updated_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE friend_scores (
  id              TEXT PRIMARY KEY,
  friend_id       TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  scoring_rule_id TEXT REFERENCES scoring_rules (id) ON DELETE SET NULL,
  score_change    INTEGER NOT NULL,
  reason          TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE friend_tags (
  friend_id   TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  tag_id      TEXT NOT NULL REFERENCES tags (id) ON DELETE CASCADE,
  assigned_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  PRIMARY KEY (friend_id, tag_id)
);

CREATE TABLE friends (
  id               TEXT PRIMARY KEY,
  line_user_id     TEXT UNIQUE NOT NULL,
  display_name     TEXT,
  picture_url      TEXT,
  status_message   TEXT,
  is_following     INTEGER NOT NULL DEFAULT 1,
  user_id          TEXT,
  ig_igsid         TEXT,
  score            INTEGER NOT NULL DEFAULT 0,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, ref_code TEXT, metadata TEXT NOT NULL DEFAULT '{}', line_account_id TEXT REFERENCES line_accounts(id), first_tracked_link_id TEXT REFERENCES tracked_links (id) ON DELETE SET NULL);

CREATE TABLE google_calendar_connections (
  id            TEXT PRIMARY KEY,
  calendar_id   TEXT NOT NULL,
  access_token  TEXT,
  refresh_token TEXT,
  api_key       TEXT,
  auth_type     TEXT NOT NULL DEFAULT 'api_key',
  is_active     INTEGER NOT NULL DEFAULT 1,
  created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE incoming_webhooks (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  source_type TEXT NOT NULL DEFAULT 'custom',
  secret      TEXT,
  is_active   INTEGER NOT NULL DEFAULT 1,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE inquiry_analysis_queue (
  id TEXT PRIMARY KEY,
  source_table TEXT NOT NULL CHECK (source_table IN ('messages_log', 'line_conversation_messages')),
  source_message_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed')),
  attempts INTEGER NOT NULL DEFAULT 0,
  next_attempt_at TEXT,
  last_error_kind TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE(source_table, source_message_id)
);

CREATE TABLE inquiry_cases (
  id TEXT PRIMARY KEY,
  line_account_id TEXT,
  subject_kind TEXT NOT NULL CHECK (subject_kind IN ('friend', 'conversation', 'historical')),
  subject_id TEXT,
  customer_number TEXT,
  opened_at TEXT NOT NULL,
  last_activity_at TEXT NOT NULL,
  primary_category TEXT NOT NULL,
  labels_json TEXT NOT NULL DEFAULT '[]' CHECK (json_valid(labels_json)),
  inquiry_summary TEXT NOT NULL,
  resolution_summary TEXT,
  resolution_status TEXT NOT NULL CHECK (resolution_status IN ('open', 'answered', 'resolved', 'unknown')),
  confidence REAL NOT NULL DEFAULT 0 CHECK (confidence >= 0 AND confidence <= 1),
  source_kind TEXT NOT NULL CHECK (source_kind IN ('live', 'csv')),
  source_ref TEXT NOT NULL UNIQUE,
  classification_version TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE internal_conversation_reads (
  conversation_id TEXT NOT NULL REFERENCES internal_conversations(id),
  staff_id         TEXT NOT NULL,
  last_read_at     TEXT NOT NULL,
  updated_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  PRIMARY KEY(conversation_id, staff_id)
);

CREATE TABLE internal_conversations (
  id              TEXT PRIMARY KEY,
  line_account_id TEXT,
  kind            TEXT NOT NULL CHECK (kind IN ('support', 'chat', 'channel', 'dm', 'group_dm', 'announcement')),
  source_id       TEXT,
  title           TEXT,
  created_by      TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  archived_at     TEXT,
  UNIQUE(kind, source_id)
);

CREATE TABLE internal_message_bookmark_events (
  id                 TEXT PRIMARY KEY,
  source_type        TEXT NOT NULL CHECK (source_type IN ('support', 'chat')),
  source_message_id  TEXT NOT NULL,
  staff_id           TEXT NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  action             TEXT NOT NULL CHECK (action IN ('add', 'remove')),
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE internal_message_events (
  id                 TEXT PRIMARY KEY,
  source_type        TEXT NOT NULL CHECK (source_type IN ('support', 'chat')),
  source_message_id  TEXT NOT NULL,
  version            INTEGER NOT NULL,
  action             TEXT NOT NULL CHECK (action IN ('edit', 'delete')),
  body               TEXT,
  mentions           TEXT NOT NULL DEFAULT '[]',
  mention_staff_ids  TEXT NOT NULL DEFAULT '[]',
  reason             TEXT,
  actor_id           TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name         TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (source_type, source_message_id, version)
);

CREATE TABLE internal_message_mentions (
  source_type         TEXT NOT NULL CHECK (source_type IN ('support', 'chat', 'channel')),
  source_message_id   TEXT NOT NULL,
  staff_id            TEXT NOT NULL,
  staff_name_snapshot TEXT NOT NULL,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  PRIMARY KEY(source_type, source_message_id, staff_id)
);

CREATE TABLE internal_task_assignees (
  task_id          TEXT NOT NULL REFERENCES internal_tasks(id) ON DELETE CASCADE,
  staff_id         TEXT NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  staff_name       TEXT NOT NULL,
  assigned_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  removed_at       TEXT,
  PRIMARY KEY (task_id, staff_id)
);

CREATE TABLE internal_task_checklist_items (
  id                TEXT PRIMARY KEY,
  task_id           TEXT NOT NULL REFERENCES internal_tasks(id) ON DELETE RESTRICT,
  body              TEXT NOT NULL,
  is_completed      INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
  sort_order        REAL NOT NULL DEFAULT 0,
  created_by        TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_by_name   TEXT,
  completed_by      TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  completed_by_name TEXT,
  completed_at      TEXT,
  removed_at        TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE internal_task_comments (
  id          TEXT PRIMARY KEY,
  task_id     TEXT NOT NULL REFERENCES internal_tasks(id) ON DELETE CASCADE,
  body        TEXT NOT NULL,
  created_by  TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_by_name TEXT,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE internal_task_events (
  id          TEXT PRIMARY KEY,
  task_id     TEXT NOT NULL REFERENCES internal_tasks(id) ON DELETE CASCADE,
  action      TEXT NOT NULL CHECK (action IN ('created', 'completed', 'reopened', 'updated')),
  metadata    TEXT NOT NULL DEFAULT '{}',
  actor_id    TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name  TEXT,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE internal_tasks (
  id                 TEXT PRIMARY KEY,
  line_account_id    TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  source_type        TEXT NOT NULL CHECK (source_type IN ('support', 'chat')),
  source_id          TEXT NOT NULL,
  source_message_id  TEXT,
  title              TEXT NOT NULL,
  description        TEXT NOT NULL DEFAULT '',
  status             TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'done')),
  due_at              TEXT,
  created_by          TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_by_name     TEXT,
  completed_by       TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  completed_by_name  TEXT,
  completed_at        TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, workflow_status TEXT NOT NULL DEFAULT 'todo'
CHECK (workflow_status IN ('todo', 'in_progress', 'review', 'done')), priority TEXT NOT NULL DEFAULT 'medium'
CHECK (priority IN ('low', 'medium', 'high', 'urgent')), sort_order REAL NOT NULL DEFAULT 0, version INTEGER NOT NULL DEFAULT 1
CHECK (version >= 1), last_mutation_id TEXT, labels TEXT NOT NULL DEFAULT '[]'
CHECK (json_valid(labels) AND json_type(labels) = 'array'));

CREATE TABLE line_accounts (
  id                   TEXT PRIMARY KEY,
  channel_id           TEXT NOT NULL UNIQUE,
  name                 TEXT NOT NULL,
  channel_access_token TEXT NOT NULL,
  channel_secret       TEXT NOT NULL,
  is_active            INTEGER NOT NULL DEFAULT 1,
  country              TEXT,
  role                 TEXT,
  display_order        INTEGER NOT NULL DEFAULT 0,
  created_at           TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at           TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, login_channel_id TEXT, login_channel_secret TEXT, liff_id TEXT, token_expires_at TEXT, og_site_name TEXT, og_default_image_url TEXT, og_default_description TEXT);

CREATE TABLE line_conversation_customer_events (
  id                TEXT PRIMARY KEY,
  conversation_id   TEXT NOT NULL REFERENCES line_conversations(id) ON DELETE RESTRICT,
  line_account_id   TEXT,
  event_type        TEXT NOT NULL CHECK (event_type = 'customer_profile_updated'),
  actor_id           TEXT,
  actor_name         TEXT,
  before_profile     TEXT NOT NULL CHECK (json_valid(before_profile)),
  after_profile      TEXT NOT NULL CHECK (json_valid(after_profile)),
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE line_conversation_messages (
  id                 TEXT PRIMARY KEY,
  conversation_id    TEXT NOT NULL REFERENCES line_conversations (id) ON DELETE CASCADE,
  direction          TEXT NOT NULL CHECK (direction IN ('incoming', 'outgoing')),
  message_type       TEXT NOT NULL,
  content            TEXT NOT NULL,
  source             TEXT NOT NULL,
  line_account_id    TEXT,
  line_message_id    TEXT,
  webhook_event_id   TEXT,
  quote_token        TEXT,
  mark_as_read_token TEXT,
  marked_as_read_at  TEXT,
  marked_as_read_by  TEXT,
  quoted_message_id  TEXT,
  sent_by_staff_id   TEXT,
  sent_by_staff_name TEXT,
  sender_user_id     TEXT,
  sender_name        TEXT,
  sender_picture_url TEXT,
  deleted_at         TEXT,
  deleted_reason     TEXT,
  created_at         TEXT NOT NULL
);

CREATE TABLE line_conversations (
  id              TEXT PRIMARY KEY,
  line_account_id TEXT,
  source_type     TEXT NOT NULL CHECK (source_type IN ('group', 'room')),
  source_id       TEXT NOT NULL,
  display_name    TEXT NOT NULL,
  picture_url     TEXT,
  customer_metadata TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(customer_metadata)),
  last_message_at TEXT,
  status          TEXT NOT NULL DEFAULT 'resolved' CHECK (status IN ('unread', 'resolved')),
  workflow_status TEXT CHECK (workflow_status IN ('unread', 'in_progress', 'long_term', 'resolved')),
  created_at      TEXT NOT NULL,
  updated_at      TEXT NOT NULL
);

CREATE TABLE line_webhook_inbox (
  webhook_event_id TEXT PRIMARY KEY,
  line_account_id  TEXT,
  event_payload    TEXT NOT NULL CHECK (json_valid(event_payload)),
  status           TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'processed', 'failed')),
  attempts         INTEGER NOT NULL DEFAULT 0,
  last_error_kind  TEXT,
  received_at      TEXT NOT NULL,
  processed_at     TEXT,
  next_attempt_at  TEXT,
  updated_at       TEXT NOT NULL
);

CREATE TABLE link_clicks (
  id TEXT PRIMARY KEY,
  tracked_link_id TEXT NOT NULL REFERENCES tracked_links (id) ON DELETE CASCADE,
  friend_id TEXT REFERENCES friends (id) ON DELETE SET NULL,
  clicked_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE menus (
  id                    TEXT PRIMARY KEY,
  line_account_id       TEXT NOT NULL,
  name                  TEXT NOT NULL,
  category_label        TEXT,
  description           TEXT,
  duration_minutes      INTEGER NOT NULL,
  buffer_after_minutes  INTEGER NOT NULL DEFAULT 0,
  base_price            INTEGER NOT NULL,
  sort_order            INTEGER NOT NULL DEFAULT 0,
  is_active             INTEGER NOT NULL DEFAULT 1,
  deleted_at            TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')), auto_tag_id TEXT REFERENCES tags(id) ON DELETE SET NULL,
  FOREIGN KEY (line_account_id) REFERENCES line_accounts(id)
);

CREATE TABLE message_templates (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  message_type TEXT NOT NULL CHECK (message_type IN ('text', 'flex')),
  message_content TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE messages_log (
  id               TEXT PRIMARY KEY,
  friend_id        TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  direction        TEXT NOT NULL CHECK (direction IN ('incoming', 'outgoing')),
  message_type     TEXT NOT NULL,
  content          TEXT NOT NULL,
  broadcast_id     TEXT REFERENCES broadcasts (id) ON DELETE SET NULL,
  scenario_step_id TEXT REFERENCES scenario_steps (id) ON DELETE SET NULL,
  template_id_at_send TEXT,
  delivery_type    TEXT CHECK (delivery_type IN ('push', 'reply', 'test')),
  source           TEXT,
  line_account_id  TEXT,
  line_message_id  TEXT,
  webhook_event_id TEXT,
  quote_token      TEXT,
  quoted_message_id TEXT,
  mark_as_read_token TEXT,
  marked_as_read_at TEXT,
  marked_as_read_by TEXT,
  deleted_at       TEXT,
  deleted_reason   TEXT,
  sent_by_staff_id TEXT,
  sent_by_staff_name TEXT,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE notification_rules (
  id           TEXT PRIMARY KEY,
  name         TEXT NOT NULL,
  event_type   TEXT NOT NULL,
  conditions   TEXT NOT NULL DEFAULT '{}',
  channels     TEXT NOT NULL DEFAULT '["webhook"]',
  is_active    INTEGER NOT NULL DEFAULT 1,
  created_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE notifications (
  id              TEXT PRIMARY KEY,
  rule_id         TEXT REFERENCES notification_rules (id) ON DELETE SET NULL,
  event_type      TEXT NOT NULL,
  title           TEXT NOT NULL,
  body            TEXT NOT NULL,
  channel         TEXT NOT NULL,
  status          TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'sent', 'failed')),
  metadata        TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE operators (
  id         TEXT PRIMARY KEY,
  name       TEXT NOT NULL,
  email      TEXT NOT NULL UNIQUE,
  role       TEXT NOT NULL DEFAULT 'operator' CHECK (role IN ('admin', 'operator')),
  is_active  INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE outgoing_webhooks (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  url         TEXT NOT NULL,
  event_types TEXT NOT NULL DEFAULT '[]',
  secret      TEXT,
  is_active   INTEGER NOT NULL DEFAULT 1,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE pool_accounts (
  id TEXT PRIMARY KEY,
  pool_id TEXT NOT NULL REFERENCES traffic_pools(id) ON DELETE CASCADE,
  line_account_id TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE(pool_id, line_account_id)
);

CREATE TABLE ref_tracking (
  id              TEXT PRIMARY KEY,
  ref_code        TEXT NOT NULL,
  friend_id       TEXT REFERENCES friends (id) ON DELETE CASCADE,
  entry_route_id  TEXT REFERENCES entry_routes (id) ON DELETE SET NULL,
  source_url      TEXT,
  created_at      TEXT NOT NULL DEFAULT (datetime('now'))
, fbclid TEXT, gclid TEXT, twclid TEXT, ttclid TEXT, utm_source TEXT, utm_medium TEXT, utm_campaign TEXT, user_agent TEXT, ip_address TEXT);

CREATE TABLE reminder_steps (
  id              TEXT PRIMARY KEY,
  reminder_id     TEXT NOT NULL REFERENCES reminders (id) ON DELETE CASCADE,
  offset_minutes  INTEGER NOT NULL,
  message_type    TEXT NOT NULL CHECK (message_type IN ('text', 'image', 'flex')),
  message_content TEXT NOT NULL,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE reminders (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  description TEXT,
  is_active   INTEGER NOT NULL DEFAULT 1,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, line_account_id TEXT);

CREATE TABLE rich_menu_areas (
  id              TEXT PRIMARY KEY,
  page_id         TEXT NOT NULL REFERENCES rich_menu_pages(id) ON DELETE CASCADE,
  bounds_x        INTEGER NOT NULL,
  bounds_y        INTEGER NOT NULL,
  bounds_width    INTEGER NOT NULL,
  bounds_height   INTEGER NOT NULL,
  action_type     TEXT NOT NULL CHECK (action_type IN ('uri','message','postback','richmenuswitch')),
  action_data     TEXT NOT NULL,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE rich_menu_groups (
  id                 TEXT PRIMARY KEY,
  account_id         TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  name               TEXT NOT NULL,
  chat_bar_text      TEXT NOT NULL,
  size               TEXT NOT NULL CHECK (size IN ('large','compact')),
  default_page_id    TEXT,
  is_default_for_all INTEGER NOT NULL DEFAULT 0,
  status             TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published')),
  publishing_at      TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE rich_menu_pages (
  id                 TEXT PRIMARY KEY,
  group_id           TEXT NOT NULL REFERENCES rich_menu_groups(id) ON DELETE CASCADE,
  order_index        INTEGER NOT NULL,
  name               TEXT NOT NULL,
  alias_id           TEXT NOT NULL,
  line_richmenu_id   TEXT,
  image_r2_key       TEXT,
  image_content_type TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (group_id, order_index)
);

CREATE TABLE sales_customer_overview_events (
  id                 TEXT PRIMARY KEY,
  overview_id        TEXT NOT NULL REFERENCES sales_customer_overviews(id) ON DELETE RESTRICT,
  overview           TEXT NOT NULL CHECK (length(trim(overview)) BETWEEN 1 AND 2000),
  period_days        INTEGER NOT NULL CHECK (period_days = 90),
  topic_codes        TEXT NOT NULL CHECK (
                       json_valid(topic_codes) AND json_type(topic_codes) = 'array'
                     ),
  generation_method  TEXT NOT NULL CHECK (generation_method = 'rules_v1'),
  source_fingerprint TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  actor_id           TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name         TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE sales_customer_overviews (
  id                 TEXT PRIMARY KEY,
  friend_id          TEXT REFERENCES friends(id) ON DELETE RESTRICT,
  conversation_id    TEXT REFERENCES line_conversations(id) ON DELETE RESTRICT,
  overview           TEXT NOT NULL CHECK (length(trim(overview)) BETWEEN 1 AND 2000),
  period_days        INTEGER NOT NULL DEFAULT 90 CHECK (period_days = 90),
  topic_codes        TEXT NOT NULL DEFAULT '[]' CHECK (
                       json_valid(topic_codes) AND json_type(topic_codes) = 'array'
                     ),
  generation_method  TEXT NOT NULL CHECK (generation_method = 'rules_v1'),
  source_fingerprint TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  version            INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  mutation_id        TEXT NOT NULL,
  updated_by         TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  updated_by_name    TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((friend_id IS NOT NULL) != (conversation_id IS NOT NULL))
);

CREATE TABLE sales_customer_semantic_summaries (
  id                    TEXT PRIMARY KEY,
  friend_id             TEXT REFERENCES friends(id) ON DELETE RESTRICT,
  conversation_id       TEXT REFERENCES line_conversations(id) ON DELETE RESTRICT,
  summary               TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 4000),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'semantic_v1'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_conversation_summary_v1'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  version               INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  mutation_id           TEXT NOT NULL,
  updated_by            TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  updated_by_name       TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((friend_id IS NOT NULL) != (conversation_id IS NOT NULL)),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_semantic_summaries_v2 (
  id                    TEXT PRIMARY KEY,
  friend_id             TEXT REFERENCES friends(id) ON DELETE RESTRICT,
  conversation_id       TEXT REFERENCES line_conversations(id) ON DELETE RESTRICT,
  summary               TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 4000),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'semantic_v2'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_conversation_summary_v2'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  version               INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  mutation_id           TEXT NOT NULL,
  updated_by            TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  updated_by_name       TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((friend_id IS NOT NULL) != (conversation_id IS NOT NULL)),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_semantic_summary_events (
  id                    TEXT PRIMARY KEY,
  summary_id            TEXT NOT NULL REFERENCES sales_customer_semantic_summaries(id) ON DELETE RESTRICT,
  summary               TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 4000),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'semantic_v1'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_conversation_summary_v1'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  actor_id              TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name            TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_semantic_summary_events_v2 (
  id                    TEXT PRIMARY KEY,
  summary_id            TEXT NOT NULL REFERENCES sales_customer_semantic_summaries_v2(id) ON DELETE RESTRICT,
  summary               TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 4000),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'semantic_v2'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_conversation_summary_v2'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  actor_id              TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name            TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_situation_queue (
  subject_kind    TEXT NOT NULL CHECK (subject_kind IN ('friend', 'conversation')),
  subject_id      TEXT NOT NULL,
  line_account_id TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  queued_at       TEXT NOT NULL,
  available_at    TEXT NOT NULL,
  attempts        INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  last_error_kind TEXT,
  claim_token     TEXT,
  claimed_at      TEXT,
  PRIMARY KEY (subject_kind, subject_id)
);

CREATE TABLE sales_customer_situation_timeline_events (
  id                    TEXT PRIMARY KEY,
  timeline_id           TEXT NOT NULL REFERENCES sales_customer_situation_timelines(id) ON DELETE RESTRICT,
  current_state         TEXT NOT NULL CHECK (length(trim(current_state)) BETWEEN 1 AND 500),
  recognized_status     TEXT NOT NULL CHECK (recognized_status IN (
                          'unreviewed', 'normal', 'attention', 'complaint',
                          'exit_pending', 'exited'
                        )),
  resolution_confirmed  INTEGER NOT NULL CHECK (resolution_confirmed IN (0, 1)),
  timeline_json         TEXT NOT NULL CHECK (
                          json_valid(timeline_json)
                          AND json_type(timeline_json) = 'array'
                          AND length(timeline_json) BETWEEN 2 AND 12000
                        ),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'situation_timeline_v1'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_situation_timeline_v1'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  actor_id              TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name            TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_situation_timelines (
  id                    TEXT PRIMARY KEY,
  friend_id             TEXT REFERENCES friends(id) ON DELETE RESTRICT,
  conversation_id       TEXT REFERENCES line_conversations(id) ON DELETE RESTRICT,
  current_state         TEXT NOT NULL CHECK (length(trim(current_state)) BETWEEN 1 AND 500),
  recognized_status     TEXT NOT NULL CHECK (recognized_status IN (
                          'unreviewed', 'normal', 'attention', 'complaint',
                          'exit_pending', 'exited'
                        )),
  resolution_confirmed  INTEGER NOT NULL CHECK (resolution_confirmed IN (0, 1)),
  timeline_json         TEXT NOT NULL CHECK (
                          json_valid(timeline_json)
                          AND json_type(timeline_json) = 'array'
                          AND length(timeline_json) BETWEEN 2 AND 12000
                        ),
  generation_method     TEXT NOT NULL CHECK (generation_method = 'situation_timeline_v1'),
  ai_generated          INTEGER NOT NULL CHECK (ai_generated IN (0, 1)),
  model                 TEXT,
  prompt_version        TEXT NOT NULL CHECK (prompt_version = 'sales_situation_timeline_v1'),
  source_fingerprint    TEXT NOT NULL CHECK (length(source_fingerprint) = 64),
  source_message_count  INTEGER NOT NULL CHECK (source_message_count BETWEEN 0 AND 80),
  source_from_at        TEXT,
  source_to_at          TEXT,
  input_char_count      INTEGER NOT NULL CHECK (input_char_count BETWEEN 0 AND 14000),
  prompt_tokens         INTEGER NOT NULL DEFAULT 0 CHECK (prompt_tokens >= 0),
  completion_tokens     INTEGER NOT NULL DEFAULT 0 CHECK (completion_tokens >= 0),
  total_tokens          INTEGER NOT NULL DEFAULT 0 CHECK (total_tokens >= 0),
  attempt_count         INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 2),
  version               INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  mutation_id           TEXT NOT NULL,
  updated_by            TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  updated_by_name       TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((friend_id IS NOT NULL) != (conversation_id IS NOT NULL)),
  CHECK ((source_message_count = 0) = (source_from_at IS NULL AND source_to_at IS NULL)),
  CHECK (
    (ai_generated = 1 AND model IS NOT NULL AND attempt_count BETWEEN 1 AND 2)
    OR (ai_generated = 0 AND model IS NULL AND attempt_count = 0)
  )
);

CREATE TABLE sales_customer_status_events (
  id                TEXT PRIMARY KEY,
  status_id         TEXT NOT NULL REFERENCES sales_customer_statuses(id) ON DELETE RESTRICT,
  from_status       TEXT NOT NULL CHECK (from_status IN (
                      'unreviewed',
                      'normal',
                      'attention',
                      'complaint',
                      'exit_pending',
                      'exited'
                    )),
  to_status         TEXT NOT NULL CHECK (to_status IN (
                      'normal',
                      'attention',
                      'complaint',
                      'exit_pending',
                      'exited'
                    )),
  summary           TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 1000),
  source            TEXT NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'ai')),
  actor_id          TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name        TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE sales_customer_statuses (
  id                TEXT PRIMARY KEY,
  friend_id         TEXT REFERENCES friends(id) ON DELETE RESTRICT,
  conversation_id   TEXT REFERENCES line_conversations(id) ON DELETE RESTRICT,
  status            TEXT NOT NULL CHECK (status IN (
                      'normal',
                      'attention',
                      'complaint',
                      'exit_pending',
                      'exited'
                    )),
  summary           TEXT NOT NULL CHECK (length(trim(summary)) BETWEEN 1 AND 1000),
  source            TEXT NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'ai')),
  source_fingerprint TEXT CHECK (source_fingerprint IS NULL OR length(source_fingerprint) = 64),
  version           INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  mutation_id       TEXT NOT NULL,
  updated_by        TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  updated_by_name   TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK ((friend_id IS NOT NULL) != (conversation_id IS NOT NULL))
);

CREATE TABLE scenario_steps (
  id              TEXT PRIMARY KEY,
  scenario_id     TEXT NOT NULL REFERENCES scenarios (id) ON DELETE CASCADE,
  step_order      INTEGER NOT NULL,
  delay_minutes   INTEGER NOT NULL DEFAULT 0,
  message_type    TEXT NOT NULL CHECK (message_type IN ('text', 'image', 'flex')),
  message_content TEXT NOT NULL,
  offset_days     INTEGER,
  offset_minutes  INTEGER,
  delivery_time   TEXT,
  template_id     TEXT REFERENCES templates(id) ON DELETE SET NULL,
  on_reach_tag_id TEXT REFERENCES tags(id) ON DELETE SET NULL,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')), condition_type TEXT, condition_value TEXT, next_step_on_false INTEGER,
  UNIQUE (scenario_id, step_order)
);

CREATE TABLE scenarios (
  id              TEXT PRIMARY KEY,
  name            TEXT NOT NULL,
  description     TEXT,
  trigger_type    TEXT NOT NULL CHECK (trigger_type IN ('friend_add', 'tag_added', 'manual')),
  trigger_tag_id  TEXT REFERENCES tags (id) ON DELETE SET NULL,
  is_active       INTEGER NOT NULL DEFAULT 1,
  delivery_mode   TEXT NOT NULL DEFAULT 'relative' CHECK (delivery_mode IN ('relative', 'elapsed', 'absolute_time')),
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, line_account_id TEXT);

CREATE TABLE scheduled_chat_messages (
  id                  TEXT PRIMARY KEY,
  chat_id             TEXT NOT NULL REFERENCES chats (id) ON DELETE CASCADE,
  friend_id           TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
  line_account_id     TEXT,
  messages_json       TEXT NOT NULL,
  support_case_id     TEXT,
  scheduled_at        TEXT NOT NULL,
  next_attempt_at     TEXT NOT NULL,
  status              TEXT NOT NULL DEFAULT 'pending'
                      CHECK (status IN ('pending', 'processing', 'sent', 'failed', 'failed_permanent', 'cancelled')),
  attempts            INTEGER NOT NULL DEFAULT 0,
  last_error          TEXT,
  created_by          TEXT,
  created_by_name     TEXT,
  sent_at             TEXT,
  cancelled_at        TEXT,
  created_at          TEXT NOT NULL,
  updated_at          TEXT NOT NULL
);

CREATE TABLE scoring_rules (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  event_type  TEXT NOT NULL,
  score_value INTEGER NOT NULL,
  is_active   INTEGER NOT NULL DEFAULT 1,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE staff (
  id                       TEXT PRIMARY KEY,
  line_account_id          TEXT NOT NULL,
  name                     TEXT NOT NULL,
  display_name             TEXT NOT NULL,
  role                     TEXT,
  profile_image_url        TEXT,
  bio                      TEXT,
  sort_order               INTEGER NOT NULL DEFAULT 0,
  is_designation_optional  INTEGER NOT NULL DEFAULT 0,
  is_active                INTEGER NOT NULL DEFAULT 1,
  deleted_at               TEXT,
  created_at               TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at               TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  FOREIGN KEY (line_account_id) REFERENCES line_accounts(id)
);

CREATE TABLE staff_member_events (
  id         TEXT PRIMARY KEY,
  staff_id   TEXT NOT NULL REFERENCES staff_members(id) ON DELETE RESTRICT,
  action     TEXT NOT NULL CHECK (action IN ('created', 'updated', 'disabled', 'enabled', 'api_key_regenerated')),
  metadata   TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(metadata)),
  actor_id   TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE "staff_members" (
  id         TEXT PRIMARY KEY,
  name       TEXT NOT NULL,
  email      TEXT,
  role       TEXT NOT NULL CHECK (role IN ('owner', 'admin', 'staff', 'secondary')),
  api_key    TEXT UNIQUE NOT NULL,
  is_active  INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, slack_user_id TEXT, secondary_can_respond INTEGER NOT NULL DEFAULT 0
CHECK (secondary_can_respond IN (0, 1)), sales_only INTEGER NOT NULL DEFAULT 0
CHECK (sales_only IN (0, 1)));

CREATE TABLE staff_menus (
  staff_id                  TEXT NOT NULL,
  menu_id                   TEXT NOT NULL,
  is_offered                INTEGER NOT NULL DEFAULT 1,
  override_duration_minutes INTEGER,
  override_price            INTEGER,
  PRIMARY KEY (staff_id, menu_id),
  FOREIGN KEY (staff_id) REFERENCES staff(id),
  FOREIGN KEY (menu_id) REFERENCES menus(id)
);

CREATE TABLE staff_presence (
  staff_id      TEXT PRIMARY KEY,
  staff_name    TEXT NOT NULL,
  staff_role    TEXT NOT NULL DEFAULT 'staff' CHECK (staff_role IN ('owner', 'admin', 'staff', 'secondary')),
  last_seen_at  TEXT NOT NULL,
  last_login_at TEXT,
  user_agent    TEXT,
  created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE staff_shifts (
  id          TEXT PRIMARY KEY,
  staff_id    TEXT NOT NULL,
  work_date   TEXT NOT NULL,    -- YYYY-MM-DD (JST)
  start_time  TEXT NOT NULL,    -- HH:MM (JST)
  end_time    TEXT NOT NULL,    -- HH:MM (JST)
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (staff_id, work_date),
  FOREIGN KEY (staff_id) REFERENCES staff(id)
);

CREATE TABLE staff_ticket_share_events (
  id         TEXT PRIMARY KEY,
  staff_a_id TEXT NOT NULL REFERENCES staff_members(id) ON DELETE RESTRICT,
  staff_b_id TEXT NOT NULL REFERENCES staff_members(id) ON DELETE RESTRICT,
  action     TEXT NOT NULL CHECK (action IN ('granted', 'revoked')),
  actor_id   TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  CHECK (staff_a_id < staff_b_id)
);

CREATE TABLE staff_ticket_shares (
  staff_a_id TEXT NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  staff_b_id TEXT NOT NULL REFERENCES staff_members(id) ON DELETE CASCADE,
  created_by TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  removed_at TEXT,
  PRIMARY KEY (staff_a_id, staff_b_id),
  CHECK (staff_a_id < staff_b_id)
);

CREATE TABLE stripe_events (
  id               TEXT PRIMARY KEY,
  stripe_event_id  TEXT NOT NULL UNIQUE,
  event_type       TEXT NOT NULL,
  friend_id        TEXT REFERENCES friends (id) ON DELETE SET NULL,
  amount           REAL,
  currency         TEXT,
  metadata         TEXT,
  processed_at     TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_case_attachments (
  id               TEXT PRIMARY KEY,
  case_id          TEXT NOT NULL REFERENCES support_cases(id) ON DELETE CASCADE,
  line_account_id  TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  r2_key           TEXT NOT NULL,
  file_name        TEXT NOT NULL,
  content_type     TEXT NOT NULL,
  size_bytes       INTEGER NOT NULL DEFAULT 0,
  created_by       TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_by_name  TEXT,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_case_events (
  id              TEXT PRIMARY KEY,
  case_id         TEXT NOT NULL REFERENCES support_cases(id) ON DELETE CASCADE,
  event_type      TEXT NOT NULL,
  actor_id        TEXT,
  actor_name      TEXT,
  body            TEXT NOT NULL DEFAULT '',
  metadata        TEXT NOT NULL DEFAULT '{}',
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_case_followup_reminder_events (
  id            TEXT PRIMARY KEY,
  reminder_id   TEXT NOT NULL REFERENCES support_case_followup_reminders(id) ON DELETE RESTRICT,
  case_id       TEXT NOT NULL REFERENCES support_cases(id) ON DELETE RESTRICT,
  action        TEXT NOT NULL CHECK (action IN ('configured', 'reconfigured', 'confirmed', 'completed', 'disabled')),
  metadata      TEXT NOT NULL DEFAULT '{}',
  actor_id      TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  actor_name    TEXT,
  created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_case_followup_reminders (
  id                  TEXT PRIMARY KEY,
  case_id             TEXT NOT NULL UNIQUE REFERENCES support_cases(id) ON DELETE RESTRICT,
  line_account_id     TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  owner_staff_id      TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  owner_name          TEXT NOT NULL,
  interval_days       INTEGER NOT NULL CHECK (interval_days BETWEEN 1 AND 365),
  next_due_at         TEXT NOT NULL,
  status              TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed', 'disabled')),
  version             INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
  last_confirmed_at   TEXT,
  last_confirmed_by   TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  last_confirmed_name TEXT,
  created_by          TEXT REFERENCES staff_members(id) ON DELETE SET NULL,
  created_by_name     TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE "support_cases" (
  id                    TEXT PRIMARY KEY,
  line_account_id       TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  friend_id             TEXT REFERENCES friends(id) ON DELETE SET NULL,
  title                 TEXT NOT NULL,
  category              TEXT NOT NULL DEFAULT 'other',
  priority              TEXT NOT NULL DEFAULT 'medium'
                         CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
  status                TEXT NOT NULL DEFAULT 'open'
                         CHECK (status IN (
                           'open',
                           'in_progress',
                           'waiting_primary',
                           'escalated',
                           'waiting_secondary',
                           'secondary_answered',
                           'customer_reply',
                           'on_hold',
                           'resolved',
                           'reopened'
                         )),
  primary_assignee      TEXT,
  escalation_assignee   TEXT,
  escalation_level      TEXT NOT NULL DEFAULT 'L1'
                         CHECK (escalation_level IN ('L1', 'L2', 'L3')),
  due_at                TEXT,
  next_check_at         TEXT,
  customer_number       TEXT,
  company_name          TEXT,
  contact_name          TEXT,
  store_name            TEXT,
  contract_type         TEXT,
  customer_summary      TEXT NOT NULL DEFAULT '',
  internal_note         TEXT NOT NULL DEFAULT '',
  customer_reply_draft  TEXT NOT NULL DEFAULT '',
  resolution_note       TEXT NOT NULL DEFAULT '',
  manual_ids            TEXT NOT NULL DEFAULT '[]',
  created_by            TEXT,
  updated_by            TEXT,
  closed_at             TEXT,
  reopened_at           TEXT,
  created_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at            TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, primary_assignee_staff_id TEXT REFERENCES staff_members(id) ON DELETE SET NULL, escalation_assignee_staff_id TEXT REFERENCES staff_members(id) ON DELETE SET NULL, routing_mutation_id TEXT, customer_response_due_at TEXT, customer_response_reminder_at TEXT);

CREATE TABLE support_escalations (
  id                  TEXT PRIMARY KEY,
  case_id             TEXT NOT NULL REFERENCES support_cases(id) ON DELETE CASCADE,
  line_account_id     TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  assignee            TEXT NOT NULL,
  level               TEXT NOT NULL DEFAULT 'L2' CHECK (level IN ('L2', 'L3')),
  status              TEXT NOT NULL DEFAULT 'pending'
                       CHECK (status IN ('pending', 'answered', 'needs_info', 'transferred', 'expert_check', 'closed')),
  question            TEXT NOT NULL,
  answer              TEXT NOT NULL DEFAULT '',
  due_at              TEXT,
  answered_at         TEXT,
  created_by          TEXT,
  updated_by          TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, reopened_from_id TEXT REFERENCES support_escalations(id), assignee_staff_id TEXT REFERENCES staff_members(id) ON DELETE SET NULL);

CREATE TABLE support_internal_messages (
  id               TEXT PRIMARY KEY,
  case_id          TEXT NOT NULL REFERENCES support_cases(id) ON DELETE CASCADE,
  line_account_id  TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  parent_id        TEXT REFERENCES support_internal_messages(id) ON DELETE CASCADE,
  body             TEXT NOT NULL,
  mentions         TEXT NOT NULL DEFAULT '[]',
  created_by       TEXT,
  created_by_name  TEXT,
  created_at       TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, reactions TEXT NOT NULL DEFAULT '{}');

CREATE TABLE support_knowledge_imports (
  id                  TEXT PRIMARY KEY,
  line_account_id     TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE CASCADE,
  source              TEXT NOT NULL DEFAULT 'slack' CHECK (source IN ('slack')),
  source_channel_id   TEXT NOT NULL,
  source_channel_name TEXT,
  source_message_ts   TEXT NOT NULL,
  source_thread_ts    TEXT NOT NULL,
  source_permalink    TEXT,
  source_author       TEXT,
  source_posted_at    TEXT,
  title               TEXT NOT NULL,
  category            TEXT NOT NULL DEFAULT 'other',
  question            TEXT NOT NULL DEFAULT '',
  answer              TEXT NOT NULL DEFAULT '',
  body                TEXT NOT NULL DEFAULT '',
  keywords            TEXT NOT NULL DEFAULT '',
  status              TEXT NOT NULL DEFAULT 'draft'
                        CHECK (status IN ('draft', 'published', 'dismissed')),
  manual_id           TEXT REFERENCES support_manuals(id) ON DELETE SET NULL,
  imported_by         TEXT,
  reviewed_by         TEXT,
  imported_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  reviewed_at         TEXT,
  published_at        TEXT,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(source_channel_id, source_thread_ts)
);

CREATE TABLE support_knowledge_segments (
  id                  TEXT PRIMARY KEY,
  knowledge_import_id TEXT NOT NULL REFERENCES support_knowledge_imports(id) ON DELETE RESTRICT,
  manual_id           TEXT NOT NULL UNIQUE REFERENCES support_manuals(id) ON DELETE RESTRICT,
  segment_key         TEXT NOT NULL,
  question_block_index INTEGER NOT NULL,
  answer_block_index   INTEGER NOT NULL,
  created_at          TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(knowledge_import_id, segment_key)
);

CREATE TABLE support_knowledge_source_snapshots (
  id                  TEXT PRIMARY KEY,
  knowledge_import_id TEXT NOT NULL REFERENCES support_knowledge_imports(id) ON DELETE RESTRICT,
  line_account_id     TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  source_channel_id   TEXT NOT NULL,
  source_thread_ts    TEXT NOT NULL,
  raw_payload         TEXT NOT NULL,
  content_hash        TEXT NOT NULL,
  is_reconstructed    INTEGER NOT NULL DEFAULT 0,
  captured_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(knowledge_import_id, content_hash)
);

CREATE TABLE support_manual_revisions (
  id              TEXT PRIMARY KEY,
  manual_id       TEXT NOT NULL REFERENCES support_manuals(id) ON DELETE RESTRICT,
  line_account_id TEXT,
  change_type     TEXT NOT NULL,
  snapshot        TEXT NOT NULL,
  actor_id        TEXT,
  actor_name      TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_manual_usage_events (
  id              TEXT PRIMARY KEY,
  manual_id       TEXT NOT NULL REFERENCES support_manuals(id) ON DELETE RESTRICT,
  line_account_id TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  action          TEXT NOT NULL CHECK (action IN ('copied', 'helpful', 'needs_improvement')),
  actor_id        TEXT,
  actor_name      TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE support_manuals (
  id              TEXT PRIMARY KEY,
  line_account_id TEXT REFERENCES line_accounts(id) ON DELETE SET NULL,
  title           TEXT NOT NULL,
  category        TEXT NOT NULL DEFAULT 'basic',
  body            TEXT NOT NULL DEFAULT '',
  url             TEXT,
  keywords        TEXT NOT NULL DEFAULT '',
  owner           TEXT,
  approved_by     TEXT,
  revised_at      TEXT,
  is_active       INTEGER NOT NULL DEFAULT 1,
  created_by      TEXT,
  updated_by      TEXT,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
, knowledge_question TEXT NOT NULL DEFAULT '', knowledge_resolution TEXT NOT NULL DEFAULT '', knowledge_procedure TEXT NOT NULL DEFAULT '', knowledge_applicability TEXT NOT NULL DEFAULT '', knowledge_cautions TEXT NOT NULL DEFAULT '', knowledge_source_body TEXT NOT NULL DEFAULT '', knowledge_status TEXT NOT NULL DEFAULT 'needs_review', knowledge_quality_score INTEGER NOT NULL DEFAULT 0, knowledge_review_note TEXT NOT NULL DEFAULT '', knowledge_use_count INTEGER NOT NULL DEFAULT 0, knowledge_last_used_at TEXT, knowledge_helpful_count INTEGER NOT NULL DEFAULT 0, knowledge_needs_improvement_count INTEGER NOT NULL DEFAULT 0);

CREATE TABLE support_primary_response_slack_outbox (
  id                 TEXT PRIMARY KEY,
  case_id            TEXT NOT NULL REFERENCES support_cases(id) ON DELETE RESTRICT,
  line_account_id    TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  response_due_at    TEXT NOT NULL,
  reminder_at        TEXT NOT NULL,
  recipient_staff_id TEXT NOT NULL REFERENCES staff_members(id) ON DELETE RESTRICT,
  status             TEXT NOT NULL DEFAULT 'pending'
                     CHECK (status IN ('pending', 'sending', 'failed', 'dead_letter', 'cancelled', 'sent')),
  attempts           INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  next_attempt_at    TEXT NOT NULL,
  claim_token        TEXT,
  last_error_code    TEXT,
  slack_message_ts   TEXT,
  sent_at            TEXT,
  created_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at         TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (case_id, response_due_at, recipient_staff_id)
);

CREATE TABLE support_secondary_slack_notification_outbox (
  id                TEXT PRIMARY KEY,
  case_id           TEXT NOT NULL REFERENCES support_cases(id) ON DELETE RESTRICT,
  line_account_id   TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  source_event_id   TEXT NOT NULL REFERENCES support_case_events(id) ON DELETE RESTRICT,
  notification_type TEXT NOT NULL
                    CHECK (notification_type IN ('secondary_assigned', 'secondary_reopened')),
  payload           TEXT NOT NULL CHECK (json_valid(payload)),
  status            TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'sending', 'failed', 'dead_letter', 'sent')),
  attempts          INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  next_attempt_at   TEXT NOT NULL,
  claim_token       TEXT,
  last_error_code   TEXT,
  slack_message_ts  TEXT,
  sent_at           TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (source_event_id, notification_type)
);

CREATE TABLE support_slack_notification_outbox (
  id                TEXT PRIMARY KEY,
  case_id           TEXT NOT NULL REFERENCES support_cases(id) ON DELETE RESTRICT,
  line_account_id   TEXT NOT NULL REFERENCES line_accounts(id) ON DELETE RESTRICT,
  notification_type TEXT NOT NULL CHECK (notification_type IN ('ticket_created')),
  payload           TEXT NOT NULL CHECK (json_valid(payload)),
  status            TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'sending', 'failed', 'dead_letter', 'sent')),
  attempts          INTEGER NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  next_attempt_at   TEXT NOT NULL,
  claim_token       TEXT,
  last_error_code   TEXT,
  slack_message_ts  TEXT,
  sent_at           TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE (case_id, notification_type)
);

CREATE TABLE tags (
  id         TEXT PRIMARY KEY,
  name       TEXT UNIQUE NOT NULL,
  color      TEXT NOT NULL DEFAULT '#3B82F6',
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE templates (
  id              TEXT PRIMARY KEY,
  name            TEXT NOT NULL,
  category        TEXT NOT NULL DEFAULT 'general',
  message_type    TEXT NOT NULL CHECK (message_type IN ('text', 'image', 'flex', 'carousel')),
  message_content TEXT NOT NULL,
  created_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE tracked_links (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  original_url TEXT NOT NULL,
  tag_id TEXT REFERENCES tags (id) ON DELETE SET NULL,
  scenario_id TEXT REFERENCES scenarios (id) ON DELETE SET NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  click_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
, intro_template_id TEXT REFERENCES message_templates (id) ON DELETE SET NULL, reward_template_id TEXT REFERENCES message_templates (id) ON DELETE SET NULL, og_title TEXT, og_description TEXT, og_image_url TEXT);

CREATE TABLE traffic_pools (
  id TEXT PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  active_account_id TEXT NOT NULL REFERENCES line_accounts(id),
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE update_history (
  id                          TEXT PRIMARY KEY,
  started_at                  INTEGER NOT NULL,
  completed_at                INTEGER,
  from_version                TEXT NOT NULL,
  to_version                  TEXT NOT NULL,
  status                      TEXT NOT NULL CHECK (status IN ('running','success','failed','rolled_back')),
  snapshot_worker_url         TEXT,
  snapshot_admin_deployment   TEXT,
  snapshot_liff_deployment    TEXT,
  events_jsonl                TEXT NOT NULL DEFAULT '',
  error                       TEXT,
  rollback_of                 TEXT REFERENCES update_history(id),
  rollback_expires_at         INTEGER
);

CREATE TABLE users (
  id           TEXT PRIMARY KEY,
  email        TEXT,
  phone        TEXT,
  external_id  TEXT,
  display_name TEXT,
  created_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at   TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE TABLE web_push_deliveries (
  id                TEXT PRIMARY KEY,
  subscription_id   TEXT NOT NULL REFERENCES web_push_subscriptions(id) ON DELETE CASCADE,
  notification_id   TEXT NOT NULL,
  status            TEXT NOT NULL DEFAULT 'pending',
  error             TEXT,
  sent_at           TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  UNIQUE(subscription_id, notification_id)
);

CREATE TABLE web_push_subscriptions (
  id                TEXT PRIMARY KEY,
  staff_id          TEXT NOT NULL,
  staff_name        TEXT NOT NULL,
  staff_role        TEXT NOT NULL DEFAULT 'staff',
  endpoint          TEXT NOT NULL UNIQUE,
  p256dh            TEXT NOT NULL,
  auth              TEXT NOT NULL,
  user_agent        TEXT,
  is_active         INTEGER NOT NULL DEFAULT 1,
  notify_urgent     INTEGER NOT NULL DEFAULT 1,
  notify_secondary  INTEGER NOT NULL DEFAULT 1,
  notify_mentions   INTEGER NOT NULL DEFAULT 1,
  last_error        TEXT,
  created_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  updated_at        TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')),
  last_seen_at      TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'))
);

CREATE INDEX idx_ad_conversion_logs_friend ON ad_conversion_logs (friend_id);

CREATE INDEX idx_ad_conversion_logs_platform ON ad_conversion_logs (ad_platform_id);

CREATE INDEX idx_ad_conversion_logs_status ON ad_conversion_logs (status);

CREATE INDEX idx_affiliate_clicks_affiliate ON affiliate_clicks (affiliate_id);

CREATE INDEX idx_app_notification_inbox_account
  ON app_notification_inbox(recipient_staff_id, line_account_id, source_created_at DESC);

CREATE INDEX idx_app_notification_inbox_recipient
  ON app_notification_inbox(recipient_staff_id, dismissed_at, source_created_at DESC);

CREATE INDEX idx_auto_replies_template_id ON auto_replies(template_id);

CREATE INDEX idx_automation_logs_automation ON automation_logs (automation_id);

CREATE INDEX idx_automations_active ON automations (is_active);

CREATE INDEX idx_automations_event ON automations (event_type);

CREATE INDEX idx_bookings_account_status_starts ON bookings (line_account_id, status, starts_at);

CREATE INDEX idx_bookings_friend_starts ON bookings (friend_id, starts_at DESC);

CREATE INDEX idx_bookings_staff_overlap ON bookings (staff_id, status, starts_at, block_ends_at);

CREATE INDEX idx_broadcast_insights_broadcast_id ON broadcast_insights(broadcast_id);

CREATE INDEX idx_broadcast_insights_status ON broadcast_insights(status);

CREATE INDEX idx_broadcasts_status ON broadcasts (status);

CREATE INDEX idx_calendar_bookings_friend ON calendar_bookings (friend_id);

CREATE INDEX idx_calendar_bookings_start ON calendar_bookings (start_at);

CREATE INDEX idx_chat_confirmation_events_staff
  ON chat_confirmation_events(staff_id, friend_id, confirmed_message_at DESC, confirmed_message_id DESC);

CREATE INDEX idx_chat_internal_messages_account
  ON chat_internal_messages(line_account_id, created_at);

CREATE INDEX idx_chat_internal_messages_friend
  ON chat_internal_messages(friend_id, created_at);

CREATE INDEX idx_chat_internal_messages_parent
  ON chat_internal_messages(parent_id, created_at);

CREATE INDEX idx_chat_reminder_completion_friend_staff
  ON chat_reminder_completion_events(friend_id, staff_id, completed_at DESC, id DESC);

CREATE INDEX idx_chat_typing_status_chat ON chat_typing_status (chat_id, expires_at);

CREATE INDEX idx_chat_typing_status_friend ON chat_typing_status (friend_id, expires_at);

CREATE INDEX idx_chats_friend ON chats (friend_id);

CREATE INDEX idx_chats_long_term
  ON chats (is_long_term, last_message_at);

CREATE INDEX idx_chats_operator ON chats (operator_id);

CREATE INDEX idx_chats_status ON chats (status);

CREATE INDEX idx_conversion_events_affiliate ON conversion_events (affiliate_code);

CREATE INDEX idx_conversion_events_friend ON conversion_events (friend_id);

CREATE INDEX idx_conversion_events_point ON conversion_events (conversion_point_id);

CREATE INDEX idx_entry_routes_pool ON entry_routes (pool_id);

CREATE INDEX idx_entry_routes_ref ON entry_routes (ref_code);

CREATE INDEX idx_event_booking_idempotency_expires ON event_booking_idempotency_keys (expires_at);

CREATE INDEX idx_event_booking_reminders_status_scheduled ON event_booking_reminders (status, scheduled_at);

CREATE INDEX idx_event_bookings_account_status_event ON event_bookings (line_account_id, status, event_id);

CREATE INDEX idx_event_bookings_friend_requested ON event_bookings (friend_id, requested_at DESC);

CREATE INDEX idx_event_bookings_identity_status
  ON event_bookings (event_id, identity_key, status);

CREATE INDEX idx_event_bookings_slot_status ON event_bookings (slot_id, status);

CREATE INDEX idx_event_slots_event_starts ON event_slots (event_id, starts_at);

CREATE INDEX idx_events_account_published_sort ON events (line_account_id, is_published, sort_order);

CREATE INDEX idx_form_opens_form ON form_opens (form_id, opened_at);

CREATE INDEX idx_form_submissions_form ON form_submissions (form_id);

CREATE INDEX idx_form_submissions_friend ON form_submissions (friend_id);

CREATE INDEX idx_friend_reminders_friend ON friend_reminders (friend_id);

CREATE INDEX idx_friend_reminders_status ON friend_reminders (status);

CREATE INDEX idx_friend_scenarios_friend_id ON friend_scenarios (friend_id);

CREATE INDEX idx_friend_scenarios_next_delivery_at ON friend_scenarios (next_delivery_at);

CREATE INDEX idx_friend_scenarios_status ON friend_scenarios (status);

CREATE UNIQUE INDEX idx_friend_scenarios_unique ON friend_scenarios (friend_id, scenario_id) WHERE status != 'completed';

CREATE INDEX idx_friend_scores_created ON friend_scores (created_at);

CREATE INDEX idx_friend_scores_friend ON friend_scores (friend_id);

CREATE INDEX idx_friend_tags_tag_id ON friend_tags (tag_id);

CREATE INDEX idx_friends_ig_igsid ON friends (ig_igsid);

CREATE INDEX idx_friends_line_user_id ON friends (line_user_id);

CREATE INDEX idx_friends_user_id ON friends (user_id);

CREATE INDEX idx_health_logs_account ON account_health_logs (line_account_id);

CREATE INDEX idx_idempotency_expires ON booking_idempotency_keys (expires_at);

CREATE INDEX idx_inquiry_analysis_queue_status
ON inquiry_analysis_queue(status, next_attempt_at, created_at);

CREATE INDEX idx_inquiry_cases_account_category
ON inquiry_cases(line_account_id, primary_category, opened_at DESC);

CREATE INDEX idx_inquiry_cases_account_opened
ON inquiry_cases(line_account_id, opened_at DESC);

CREATE INDEX idx_inquiry_cases_customer
ON inquiry_cases(customer_number, opened_at DESC);

CREATE INDEX idx_inquiry_cases_subject_activity
ON inquiry_cases(subject_kind, subject_id, last_activity_at DESC);

CREATE INDEX idx_internal_conversation_reads_staff
  ON internal_conversation_reads(staff_id, updated_at DESC);

CREATE INDEX idx_internal_conversations_account_updated
  ON internal_conversations(line_account_id, updated_at DESC);

CREATE INDEX idx_internal_conversations_kind_source
  ON internal_conversations(kind, source_id);

CREATE INDEX idx_internal_message_bookmark_events_message
  ON internal_message_bookmark_events(source_type, source_message_id, staff_id, created_at DESC);

CREATE INDEX idx_internal_message_bookmark_events_staff
  ON internal_message_bookmark_events(staff_id, created_at DESC);

CREATE INDEX idx_internal_message_events_source
  ON internal_message_events(source_type, source_message_id, version DESC);

CREATE INDEX idx_internal_message_mentions_staff
  ON internal_message_mentions(staff_id, created_at DESC);

CREATE INDEX idx_internal_task_assignees_staff
  ON internal_task_assignees(staff_id, removed_at, assigned_at DESC);

CREATE INDEX idx_internal_task_checklist_items_task
ON internal_task_checklist_items(task_id, removed_at, sort_order, created_at);

CREATE INDEX idx_internal_task_comments_task
  ON internal_task_comments(task_id, created_at, id);

CREATE INDEX idx_internal_task_events_task
  ON internal_task_events(task_id, created_at);

CREATE INDEX idx_internal_tasks_account_status
  ON internal_tasks(line_account_id, status, updated_at DESC);

CREATE INDEX idx_internal_tasks_source
  ON internal_tasks(source_type, source_id, created_at DESC);

CREATE INDEX idx_internal_tasks_workflow_order
ON internal_tasks(line_account_id, workflow_status, sort_order, updated_at DESC);

CREATE INDEX idx_line_accounts_display_order
  ON line_accounts (display_order, created_at);

CREATE INDEX idx_line_conversation_customer_events_conversation
ON line_conversation_customer_events(conversation_id, created_at DESC);

CREATE INDEX idx_line_conversation_messages_conversation_created
ON line_conversation_messages (conversation_id, created_at, id);

CREATE INDEX idx_line_conversation_messages_line_message
ON line_conversation_messages (line_message_id);

CREATE INDEX idx_line_conversation_messages_quoted_message
ON line_conversation_messages (quoted_message_id);

CREATE UNIQUE INDEX idx_line_conversation_messages_webhook_event
ON line_conversation_messages (webhook_event_id)
WHERE webhook_event_id IS NOT NULL;

CREATE INDEX idx_line_conversations_account_last_message
ON line_conversations (line_account_id, last_message_at);

CREATE INDEX idx_line_conversations_account_status_last_message
ON line_conversations (line_account_id, status, last_message_at);

CREATE INDEX idx_line_conversations_account_workflow_last_message
ON line_conversations (line_account_id, workflow_status, last_message_at);

CREATE INDEX idx_line_conversations_customer_number
ON line_conversations(json_extract(customer_metadata, '$.customerNumber'));

CREATE UNIQUE INDEX idx_line_conversations_source
ON line_conversations (COALESCE(line_account_id, ''), source_type, source_id);

CREATE INDEX idx_line_webhook_inbox_status_attempt
ON line_webhook_inbox (status, next_attempt_at, updated_at);

CREATE INDEX idx_link_clicks_friend ON link_clicks (friend_id);

CREATE INDEX idx_link_clicks_link ON link_clicks (tracked_link_id);

CREATE INDEX idx_menus_account_sort ON menus (line_account_id, sort_order);

CREATE INDEX idx_messages_log_broadcast_id ON messages_log(broadcast_id);

CREATE INDEX idx_messages_log_created_at ON messages_log (created_at);

CREATE INDEX idx_messages_log_friend_direction_created ON messages_log (friend_id, direction, created_at);

CREATE INDEX idx_messages_log_friend_id ON messages_log (friend_id);

CREATE INDEX idx_messages_log_friend_source ON messages_log (friend_id, source);

CREATE INDEX idx_messages_log_line_message_id ON messages_log (line_message_id);

CREATE INDEX idx_messages_log_quoted_message_id ON messages_log (quoted_message_id);

CREATE UNIQUE INDEX idx_messages_log_webhook_event_id ON messages_log (webhook_event_id) WHERE webhook_event_id IS NOT NULL;

CREATE INDEX idx_notifications_created ON notifications (created_at);

CREATE INDEX idx_notifications_status ON notifications (status);

CREATE INDEX idx_ref_tracking_friend ON ref_tracking (friend_id);

CREATE INDEX idx_ref_tracking_ref    ON ref_tracking (ref_code);

CREATE INDEX idx_reminder_steps_reminder ON reminder_steps (reminder_id);

CREATE INDEX idx_reminders_status_scheduled ON booking_reminders (status, scheduled_at);

CREATE INDEX idx_rich_menu_areas_page     ON rich_menu_areas(page_id);

CREATE INDEX idx_rich_menu_groups_account ON rich_menu_groups(account_id, status);

CREATE INDEX idx_rich_menu_pages_group    ON rich_menu_pages(group_id, order_index);

CREATE UNIQUE INDEX idx_sales_customer_overview_conversation
ON sales_customer_overviews(conversation_id)
WHERE conversation_id IS NOT NULL;

CREATE INDEX idx_sales_customer_overview_events_overview
ON sales_customer_overview_events(overview_id, created_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_overview_friend
ON sales_customer_overviews(friend_id)
WHERE friend_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_overview_mutation
ON sales_customer_overviews(mutation_id);

CREATE INDEX idx_sales_customer_overview_updated
ON sales_customer_overviews(updated_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_conversation
ON sales_customer_semantic_summaries(conversation_id)
WHERE conversation_id IS NOT NULL;

CREATE INDEX idx_sales_customer_semantic_summary_events_summary
ON sales_customer_semantic_summary_events(summary_id, created_at DESC);

CREATE INDEX idx_sales_customer_semantic_summary_events_v2_summary
ON sales_customer_semantic_summary_events_v2(summary_id, created_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_friend
ON sales_customer_semantic_summaries(friend_id)
WHERE friend_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_mutation
ON sales_customer_semantic_summaries(mutation_id);

CREATE INDEX idx_sales_customer_semantic_summary_updated
ON sales_customer_semantic_summaries(updated_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_v2_conversation
ON sales_customer_semantic_summaries_v2(conversation_id)
WHERE conversation_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_v2_friend
ON sales_customer_semantic_summaries_v2(friend_id)
WHERE friend_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_semantic_summary_v2_mutation
ON sales_customer_semantic_summaries_v2(mutation_id);

CREATE INDEX idx_sales_customer_semantic_summary_v2_updated
ON sales_customer_semantic_summaries_v2(updated_at DESC);

CREATE INDEX idx_sales_customer_situation_queue_due
ON sales_customer_situation_queue(available_at, claimed_at);

CREATE UNIQUE INDEX idx_sales_customer_situation_timeline_conversation
ON sales_customer_situation_timelines(conversation_id)
WHERE conversation_id IS NOT NULL;

CREATE INDEX idx_sales_customer_situation_timeline_events_timeline
ON sales_customer_situation_timeline_events(timeline_id, created_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_situation_timeline_friend
ON sales_customer_situation_timelines(friend_id)
WHERE friend_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_situation_timeline_mutation
ON sales_customer_situation_timelines(mutation_id);

CREATE INDEX idx_sales_customer_situation_timeline_updated
ON sales_customer_situation_timelines(updated_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_status_conversation
ON sales_customer_statuses(conversation_id)
WHERE conversation_id IS NOT NULL;

CREATE INDEX idx_sales_customer_status_events_status
ON sales_customer_status_events(status_id, created_at DESC);

CREATE UNIQUE INDEX idx_sales_customer_status_friend
ON sales_customer_statuses(friend_id)
WHERE friend_id IS NOT NULL;

CREATE UNIQUE INDEX idx_sales_customer_status_mutation
ON sales_customer_statuses(mutation_id);

CREATE INDEX idx_sales_customer_status_priority
ON sales_customer_statuses(status, updated_at DESC);

CREATE INDEX idx_scenario_steps_scenario_id ON scenario_steps (scenario_id);

CREATE INDEX idx_scheduled_chat_messages_chat
  ON scheduled_chat_messages (chat_id, scheduled_at DESC);

CREATE INDEX idx_scheduled_chat_messages_due
  ON scheduled_chat_messages (status, next_attempt_at);

CREATE INDEX idx_shifts_staff_date ON staff_shifts (staff_id, work_date);

CREATE INDEX idx_staff_account_sort ON staff (line_account_id, sort_order);

CREATE INDEX idx_staff_member_events_staff
  ON staff_member_events(staff_id, created_at DESC);

CREATE UNIQUE INDEX idx_staff_members_api_key ON staff_members(api_key);

CREATE INDEX idx_staff_members_role ON staff_members(role);

CREATE UNIQUE INDEX idx_staff_members_slack_user_id
  ON staff_members(slack_user_id)
  WHERE slack_user_id IS NOT NULL;

CREATE INDEX idx_staff_presence_last_seen
  ON staff_presence(last_seen_at);

CREATE INDEX idx_staff_ticket_share_events_pair
  ON staff_ticket_share_events(staff_a_id, staff_b_id, created_at DESC);

CREATE INDEX idx_staff_ticket_shares_active
  ON staff_ticket_shares(staff_a_id, staff_b_id) WHERE removed_at IS NULL;

CREATE INDEX idx_staff_ticket_shares_staff_b
  ON staff_ticket_shares(staff_b_id, staff_a_id);

CREATE INDEX idx_stripe_events_friend ON stripe_events (friend_id);

CREATE INDEX idx_stripe_events_type ON stripe_events (event_type);

CREATE INDEX idx_support_case_attachments_case
  ON support_case_attachments(case_id, created_at);

CREATE INDEX idx_support_case_events_case
  ON support_case_events(case_id, created_at);

CREATE INDEX idx_support_case_followup_account
  ON support_case_followup_reminders(line_account_id, status, updated_at DESC);

CREATE INDEX idx_support_case_followup_due
  ON support_case_followup_reminders(owner_staff_id, status, next_due_at);

CREATE INDEX idx_support_case_followup_events_reminder
  ON support_case_followup_reminder_events(reminder_id, created_at DESC);

CREATE INDEX idx_support_cases_account_due_status
  ON support_cases(line_account_id, due_at, status);

CREATE INDEX idx_support_cases_account_status
  ON support_cases(line_account_id, status, updated_at);

CREATE INDEX idx_support_cases_assignee
  ON support_cases(primary_assignee, escalation_assignee, status);

CREATE INDEX idx_support_cases_customer_response_due
ON support_cases(customer_response_due_at, status);

CREATE INDEX idx_support_cases_due
  ON support_cases(due_at, status);

CREATE INDEX idx_support_cases_escalation_assignee_staff
ON support_cases(escalation_assignee_staff_id, status, updated_at DESC);

CREATE INDEX idx_support_cases_friend
  ON support_cases(friend_id, updated_at);

CREATE INDEX idx_support_cases_primary_assignee_staff
ON support_cases(primary_assignee_staff_id, status, updated_at DESC);

CREATE INDEX idx_support_escalations_account_status_due
  ON support_escalations(line_account_id, status, due_at);

CREATE INDEX idx_support_escalations_assignee
  ON support_escalations(assignee, status, due_at);

CREATE INDEX idx_support_escalations_assignee_staff
  ON support_escalations(assignee_staff_id, status, updated_at DESC);

CREATE INDEX idx_support_escalations_case
  ON support_escalations(case_id, created_at);

CREATE UNIQUE INDEX idx_support_escalations_reopened_from
  ON support_escalations(reopened_from_id)
  WHERE reopened_from_id IS NOT NULL;

CREATE INDEX idx_support_internal_messages_account
  ON support_internal_messages(line_account_id, created_at);

CREATE INDEX idx_support_internal_messages_case
  ON support_internal_messages(case_id, created_at);

CREATE INDEX idx_support_internal_messages_parent
  ON support_internal_messages(parent_id, created_at);

CREATE INDEX idx_support_knowledge_imports_account_status
  ON support_knowledge_imports(line_account_id, status, updated_at);

CREATE INDEX idx_support_knowledge_imports_source
  ON support_knowledge_imports(source_channel_id, source_thread_ts);

CREATE INDEX idx_support_knowledge_segments_import
  ON support_knowledge_segments(knowledge_import_id, question_block_index, answer_block_index);

CREATE INDEX idx_support_knowledge_source_snapshots_import
  ON support_knowledge_source_snapshots(knowledge_import_id, captured_at);

CREATE INDEX idx_support_manual_revisions_manual_created
  ON support_manual_revisions(manual_id, created_at);

CREATE INDEX idx_support_manual_usage_events_manual_created
  ON support_manual_usage_events(manual_id, created_at);

CREATE INDEX idx_support_manuals_account_category
  ON support_manuals(line_account_id, category, is_active);

CREATE INDEX idx_support_manuals_account_knowledge_status
  ON support_manuals(line_account_id, knowledge_status, is_active, revised_at);

CREATE INDEX idx_support_primary_response_slack_account
ON support_primary_response_slack_outbox(line_account_id, created_at DESC);

CREATE INDEX idx_support_primary_response_slack_delivery
ON support_primary_response_slack_outbox(status, next_attempt_at, created_at);

CREATE INDEX idx_support_secondary_slack_outbox_account
  ON support_secondary_slack_notification_outbox(line_account_id, created_at DESC);

CREATE INDEX idx_support_secondary_slack_outbox_delivery
  ON support_secondary_slack_notification_outbox(status, next_attempt_at, created_at);

CREATE INDEX idx_support_slack_outbox_account
  ON support_slack_notification_outbox(line_account_id, created_at DESC);

CREATE INDEX idx_support_slack_outbox_delivery
  ON support_slack_notification_outbox(status, next_attempt_at, created_at);

CREATE INDEX idx_templates_category ON templates (category);

CREATE INDEX idx_update_history_started ON update_history(started_at DESC);

CREATE INDEX idx_users_email ON users (email);

CREATE INDEX idx_users_external_id ON users (external_id);

CREATE INDEX idx_users_phone ON users (phone);

CREATE INDEX idx_web_push_deliveries_notification
  ON web_push_deliveries(notification_id);

CREATE INDEX idx_web_push_deliveries_subscription
  ON web_push_deliveries(subscription_id, created_at);

CREATE INDEX idx_web_push_subscriptions_staff
  ON web_push_subscriptions(staff_id, is_active, last_seen_at);

CREATE TRIGGER enqueue_conversation_inquiry_analysis
AFTER INSERT ON line_conversation_messages
WHEN NEW.message_type = 'text' AND NEW.deleted_at IS NULL
BEGIN
  INSERT OR IGNORE INTO inquiry_analysis_queue
    (id, source_table, source_message_id, status, attempts, created_at, updated_at)
  VALUES
    ('line_conversation_messages:' || NEW.id, 'line_conversation_messages', NEW.id, 'pending', 0, NEW.created_at, NEW.created_at);
END;

CREATE TRIGGER enqueue_personal_inquiry_analysis
AFTER INSERT ON messages_log
WHEN NEW.message_type = 'text'
  AND NEW.deleted_at IS NULL
  AND (
    (NEW.direction = 'incoming' AND NEW.source = 'user')
    OR (NEW.direction = 'outgoing' AND NEW.source IN ('manual', 'scheduled_manual', 'line_official'))
  )
BEGIN
  INSERT OR IGNORE INTO inquiry_analysis_queue
    (id, source_table, source_message_id, status, attempts, created_at, updated_at)
  VALUES
    ('messages_log:' || NEW.id, 'messages_log', NEW.id, 'pending', 0, NEW.created_at, NEW.created_at);
END;

CREATE TRIGGER enqueue_sales_customer_situation_conversation_message
AFTER INSERT ON line_conversation_messages
WHEN NEW.message_type = 'text'
  AND length(trim(NEW.content)) > 0
  AND NEW.deleted_at IS NULL
  AND (
    NEW.direction = 'incoming'
    OR (NEW.direction = 'outgoing' AND NEW.source IN ('manual', 'scheduled_manual', 'line_official'))
  )
BEGIN
  INSERT INTO sales_customer_situation_queue (
    subject_kind, subject_id, line_account_id, queued_at, available_at
  )
  SELECT
    'conversation',
    NEW.conversation_id,
    lc.line_account_id,
    strftime('%Y-%m-%dT%H:%M:%f+09:00', 'now', '+9 hours'),
    strftime('%Y-%m-%dT%H:%M:%f+09:00', 'now', '+9 hours', '+1 minute')
  FROM line_conversations lc
  INNER JOIN line_accounts la ON la.id = lc.line_account_id AND la.is_active = 1
  WHERE lc.id = NEW.conversation_id
    AND lc.source_type IN ('group', 'room')
  ON CONFLICT(subject_kind, subject_id) DO UPDATE SET
    line_account_id = excluded.line_account_id,
    queued_at = excluded.queued_at,
    available_at = excluded.available_at,
    attempts = 0,
    last_error_kind = NULL,
    claim_token = NULL,
    claimed_at = NULL;
END;

CREATE TRIGGER enqueue_sales_customer_situation_friend_message
AFTER INSERT ON messages_log
WHEN NEW.message_type = 'text'
  AND length(trim(NEW.content)) > 0
  AND NEW.deleted_at IS NULL
  AND (NEW.delivery_type IS NULL OR NEW.delivery_type != 'test')
  AND (
    NEW.direction = 'incoming'
    OR (NEW.direction = 'outgoing' AND NEW.source IN ('manual', 'scheduled_manual', 'line_official'))
  )
BEGIN
  INSERT INTO sales_customer_situation_queue (
    subject_kind, subject_id, line_account_id, queued_at, available_at
  )
  SELECT
    'friend',
    NEW.friend_id,
    f.line_account_id,
    strftime('%Y-%m-%dT%H:%M:%f+09:00', 'now', '+9 hours'),
    strftime('%Y-%m-%dT%H:%M:%f+09:00', 'now', '+9 hours', '+1 minute')
  FROM friends f
  INNER JOIN line_accounts la ON la.id = f.line_account_id AND la.is_active = 1
  WHERE f.id = NEW.friend_id
  ON CONFLICT(subject_kind, subject_id) DO UPDATE SET
    line_account_id = excluded.line_account_id,
    queued_at = excluded.queued_at,
    available_at = excluded.available_at,
    attempts = 0,
    last_error_kind = NULL,
    claim_token = NULL,
    claimed_at = NULL;
END;

CREATE TRIGGER legacy_staff_delete_soft_disable
BEFORE DELETE ON staff_members
BEGIN
  UPDATE staff_members SET is_active = 0 WHERE id = OLD.id;
  SELECT RAISE(IGNORE);
END;

CREATE TRIGGER prevent_support_knowledge_imports_delete
BEFORE DELETE ON support_knowledge_imports
BEGIN
  SELECT RAISE(ABORT, 'support_knowledge_imports cannot be deleted');
END;

CREATE TRIGGER prevent_support_knowledge_segments_delete
BEFORE DELETE ON support_knowledge_segments
BEGIN
  SELECT RAISE(ABORT, 'support_knowledge_segments are append-only');
END;

CREATE TRIGGER prevent_support_knowledge_segments_update
BEFORE UPDATE ON support_knowledge_segments
BEGIN
  SELECT RAISE(ABORT, 'support_knowledge_segments are append-only');
END;

CREATE TRIGGER prevent_support_knowledge_source_snapshots_delete
BEFORE DELETE ON support_knowledge_source_snapshots
BEGIN
  SELECT RAISE(ABORT, 'support_knowledge_source_snapshots are append-only');
END;

CREATE TRIGGER prevent_support_knowledge_source_snapshots_update
BEFORE UPDATE ON support_knowledge_source_snapshots
BEGIN
  SELECT RAISE(ABORT, 'support_knowledge_source_snapshots are append-only');
END;

CREATE TRIGGER prevent_support_manual_revisions_delete
BEFORE DELETE ON support_manual_revisions
BEGIN
  SELECT RAISE(ABORT, 'support_manual_revisions are append-only');
END;

CREATE TRIGGER prevent_support_manual_revisions_update
BEFORE UPDATE ON support_manual_revisions
BEGIN
  SELECT RAISE(ABORT, 'support_manual_revisions are append-only');
END;

CREATE TRIGGER prevent_support_manual_usage_events_delete
BEFORE DELETE ON support_manual_usage_events
BEGIN
  SELECT RAISE(ABORT, 'support_manual_usage_events are append-only');
END;

CREATE TRIGGER prevent_support_manual_usage_events_update
BEFORE UPDATE ON support_manual_usage_events
BEGIN
  SELECT RAISE(ABORT, 'support_manual_usage_events are append-only');
END;

CREATE TRIGGER prevent_support_manuals_delete
BEFORE DELETE ON support_manuals
BEGIN
  SELECT RAISE(ABORT, 'support_manuals cannot be deleted; set is_active = 0 instead');
END;

CREATE TRIGGER protect_chat_confirmation_events_delete
BEFORE DELETE ON chat_confirmation_events
BEGIN
  SELECT RAISE(ABORT, 'chat confirmation events cannot be deleted');
END;

CREATE TRIGGER protect_chat_confirmation_events_update
BEFORE UPDATE ON chat_confirmation_events
BEGIN
  SELECT RAISE(ABORT, 'chat confirmation events cannot be updated');
END;

CREATE TRIGGER protect_chat_internal_messages_delete
BEFORE DELETE ON chat_internal_messages
BEGIN
  SELECT RAISE(ABORT, 'chat_internal_messages history is protected');
END;

CREATE TRIGGER protect_chat_reminder_completion_events_delete
BEFORE DELETE ON chat_reminder_completion_events
BEGIN
  SELECT RAISE(ABORT, 'chat reminder completion events cannot be deleted');
END;

CREATE TRIGGER protect_chat_reminder_completion_events_update
BEFORE UPDATE ON chat_reminder_completion_events
BEGIN
  SELECT RAISE(ABORT, 'chat reminder completion events cannot be updated');
END;

CREATE TRIGGER protect_chats_delete
BEFORE DELETE ON chats
BEGIN
  SELECT RAISE(ABORT, 'chats history is protected');
END;

CREATE TRIGGER protect_friends_delete
BEFORE DELETE ON friends
BEGIN
  SELECT RAISE(ABORT, 'friends history is protected');
END;

CREATE TRIGGER protect_internal_message_bookmark_events_delete
BEFORE DELETE ON internal_message_bookmark_events
BEGIN
  SELECT RAISE(ABORT, 'bookmark events cannot be deleted');
END;

CREATE TRIGGER protect_internal_message_bookmark_events_update
BEFORE UPDATE ON internal_message_bookmark_events
BEGIN
  SELECT RAISE(ABORT, 'bookmark events cannot be updated');
END;

CREATE TRIGGER protect_internal_message_events_delete
BEFORE DELETE ON internal_message_events
BEGIN
  SELECT RAISE(ABORT, 'internal message events cannot be deleted');
END;

CREATE TRIGGER protect_internal_message_events_update
BEFORE UPDATE ON internal_message_events
BEGIN
  SELECT RAISE(ABORT, 'internal message events cannot be updated');
END;

CREATE TRIGGER protect_internal_task_comments_delete
BEFORE DELETE ON internal_task_comments
BEGIN
  SELECT RAISE(ABORT, 'internal task comments cannot be deleted');
END;

CREATE TRIGGER protect_internal_task_comments_update
BEFORE UPDATE ON internal_task_comments
BEGIN
  SELECT RAISE(ABORT, 'internal task comments cannot be updated');
END;

CREATE TRIGGER protect_internal_task_events_delete
BEFORE DELETE ON internal_task_events
BEGIN
  SELECT RAISE(ABORT, 'internal task events cannot be deleted');
END;

CREATE TRIGGER protect_internal_task_events_update
BEFORE UPDATE ON internal_task_events
BEGIN
  SELECT RAISE(ABORT, 'internal task events cannot be updated');
END;

CREATE TRIGGER protect_internal_tasks_delete
BEFORE DELETE ON internal_tasks
BEGIN
  SELECT RAISE(ABORT, 'internal tasks cannot be deleted');
END;

CREATE TRIGGER protect_line_accounts_delete
BEFORE DELETE ON line_accounts
BEGIN
  SELECT RAISE(ABORT, 'line_accounts history is protected');
END;

CREATE TRIGGER protect_line_conversation_messages_delete
BEFORE DELETE ON line_conversation_messages
BEGIN
  SELECT RAISE(ABORT, 'line conversation messages history is protected');
END;

CREATE TRIGGER protect_line_conversations_delete
BEFORE DELETE ON line_conversations
BEGIN
  SELECT RAISE(ABORT, 'line conversations history is protected');
END;

CREATE TRIGGER protect_messages_log_delete
BEFORE DELETE ON messages_log
BEGIN
  SELECT RAISE(ABORT, 'messages_log history is protected');
END;

CREATE TRIGGER protect_sales_customer_overview_events_delete
BEFORE DELETE ON sales_customer_overview_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer overview events are append-only');
END;

CREATE TRIGGER protect_sales_customer_overview_events_update
BEFORE UPDATE ON sales_customer_overview_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer overview events are append-only');
END;

CREATE TRIGGER protect_sales_customer_overviews_delete
BEFORE DELETE ON sales_customer_overviews
BEGIN
  SELECT RAISE(ABORT, 'sales customer overview history is protected');
END;

CREATE TRIGGER protect_sales_customer_semantic_summaries_delete
BEFORE DELETE ON sales_customer_semantic_summaries
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary history is protected');
END;

CREATE TRIGGER protect_sales_customer_semantic_summaries_v2_delete
BEFORE DELETE ON sales_customer_semantic_summaries_v2
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary v2 history is protected');
END;

CREATE TRIGGER protect_sales_customer_semantic_summary_events_delete
BEFORE DELETE ON sales_customer_semantic_summary_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary events are append-only');
END;

CREATE TRIGGER protect_sales_customer_semantic_summary_events_update
BEFORE UPDATE ON sales_customer_semantic_summary_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary events are append-only');
END;

CREATE TRIGGER protect_sales_customer_semantic_summary_events_v2_delete
BEFORE DELETE ON sales_customer_semantic_summary_events_v2
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary v2 events are append-only');
END;

CREATE TRIGGER protect_sales_customer_semantic_summary_events_v2_update
BEFORE UPDATE ON sales_customer_semantic_summary_events_v2
BEGIN
  SELECT RAISE(ABORT, 'sales customer semantic summary v2 events are append-only');
END;

CREATE TRIGGER protect_sales_customer_situation_timeline_events_delete
BEFORE DELETE ON sales_customer_situation_timeline_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer situation timeline events are append-only');
END;

CREATE TRIGGER protect_sales_customer_situation_timeline_events_update
BEFORE UPDATE ON sales_customer_situation_timeline_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer situation timeline events are append-only');
END;

CREATE TRIGGER protect_sales_customer_situation_timelines_delete
BEFORE DELETE ON sales_customer_situation_timelines
BEGIN
  SELECT RAISE(ABORT, 'sales customer situation timeline history is protected');
END;

CREATE TRIGGER protect_sales_customer_status_events_delete
BEFORE DELETE ON sales_customer_status_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer status events are append-only');
END;

CREATE TRIGGER protect_sales_customer_status_events_update
BEFORE UPDATE ON sales_customer_status_events
BEGIN
  SELECT RAISE(ABORT, 'sales customer status events are append-only');
END;

CREATE TRIGGER protect_sales_customer_statuses_delete
BEFORE DELETE ON sales_customer_statuses
BEGIN
  SELECT RAISE(ABORT, 'sales customer status history is protected');
END;

CREATE TRIGGER protect_staff_member_events_delete
BEFORE DELETE ON staff_member_events BEGIN
  SELECT RAISE(ABORT, 'staff member events cannot be deleted');
END;

CREATE TRIGGER protect_staff_member_events_update
BEFORE UPDATE ON staff_member_events BEGIN
  SELECT RAISE(ABORT, 'staff member events cannot be updated');
END;

CREATE TRIGGER protect_staff_ticket_share_events_delete
BEFORE DELETE ON staff_ticket_share_events BEGIN
  SELECT RAISE(ABORT, 'staff ticket share events cannot be deleted');
END;

CREATE TRIGGER protect_staff_ticket_share_events_update
BEFORE UPDATE ON staff_ticket_share_events BEGIN
  SELECT RAISE(ABORT, 'staff ticket share events cannot be updated');
END;

CREATE TRIGGER protect_support_case_attachments_delete
BEFORE DELETE ON support_case_attachments
BEGIN
  SELECT RAISE(ABORT, 'support case attachments cannot be deleted');
END;

CREATE TRIGGER protect_support_case_events_delete
BEFORE DELETE ON support_case_events
BEGIN
  SELECT RAISE(ABORT, 'support_case_events history is protected');
END;

CREATE TRIGGER protect_support_case_followup_events_delete
BEFORE DELETE ON support_case_followup_reminder_events
BEGIN
  SELECT RAISE(ABORT, 'support case follow-up reminder events cannot be deleted');
END;

CREATE TRIGGER protect_support_case_followup_events_update
BEFORE UPDATE ON support_case_followup_reminder_events
BEGIN
  SELECT RAISE(ABORT, 'support case follow-up reminder events cannot be updated');
END;

CREATE TRIGGER protect_support_case_followup_reminders_delete
BEFORE DELETE ON support_case_followup_reminders
BEGIN
  SELECT RAISE(ABORT, 'support case follow-up reminders cannot be deleted');
END;

CREATE TRIGGER protect_support_cases_delete
BEFORE DELETE ON support_cases
BEGIN
  SELECT RAISE(ABORT, 'support_cases history is protected');
END;

CREATE TRIGGER protect_support_escalations_delete
BEFORE DELETE ON support_escalations
BEGIN
  SELECT RAISE(ABORT, 'support_escalations history is protected');
END;

CREATE TRIGGER protect_support_internal_messages_delete
BEFORE DELETE ON support_internal_messages
BEGIN
  SELECT RAISE(ABORT, 'support_internal_messages history is protected');
END;

CREATE TRIGGER protect_support_primary_response_slack_outbox_delete
BEFORE DELETE ON support_primary_response_slack_outbox
BEGIN
  SELECT RAISE(ABORT, 'primary response Slack notification outbox cannot be deleted');
END;

CREATE TRIGGER protect_support_primary_response_slack_outbox_sent_status
BEFORE UPDATE OF status ON support_primary_response_slack_outbox
WHEN OLD.status = 'sent' AND NEW.status != 'sent'
BEGIN
  SELECT RAISE(ABORT, 'sent primary response Slack notification cannot be reopened');
END;

CREATE TRIGGER protect_support_secondary_slack_outbox_delete
BEFORE DELETE ON support_secondary_slack_notification_outbox
BEGIN
  SELECT RAISE(ABORT, 'secondary support Slack notification outbox cannot be deleted');
END;

CREATE TRIGGER protect_support_secondary_slack_outbox_sent_status
BEFORE UPDATE OF status ON support_secondary_slack_notification_outbox
WHEN OLD.status = 'sent' AND NEW.status != 'sent'
BEGIN
  SELECT RAISE(ABORT, 'sent secondary support Slack notification cannot be reopened');
END;

CREATE TRIGGER protect_support_slack_outbox_delete
BEFORE DELETE ON support_slack_notification_outbox
BEGIN
  SELECT RAISE(ABORT, 'support Slack notification outbox cannot be deleted');
END;

CREATE TRIGGER protect_support_slack_outbox_sent_status
BEFORE UPDATE OF status ON support_slack_notification_outbox
WHEN OLD.status = 'sent' AND NEW.status != 'sent'
BEGIN
  SELECT RAISE(ABORT, 'sent support Slack notification cannot be reopened');
END;

CREATE TRIGGER protect_terminal_support_escalations_update
BEFORE UPDATE ON support_escalations
WHEN OLD.status IN ('answered', 'closed')
BEGIN
  SELECT RAISE(ABORT, 'completed support escalation is immutable');
END;

CREATE TRIGGER track_friend_message_activity_delete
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

CREATE TRIGGER track_friend_message_activity_insert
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

CREATE TRIGGER track_friend_message_activity_update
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

CREATE TRIGGER trg_chat_internal_messages_conversation_insert
AFTER INSERT ON chat_internal_messages
BEGIN
  INSERT INTO internal_conversations (
    id, line_account_id, kind, source_id, title, created_by, created_at, updated_at
  )
  VALUES (
    'chat:' || NEW.friend_id,
    COALESCE(NEW.line_account_id, (SELECT line_account_id FROM friends WHERE id = NEW.friend_id)),
    'chat',
    NEW.friend_id,
    (SELECT display_name FROM friends WHERE id = NEW.friend_id),
    NEW.created_by,
    NEW.created_at,
    NEW.created_at
  )
  ON CONFLICT(id) DO UPDATE SET
    title = COALESCE(excluded.title, internal_conversations.title),
    updated_at = excluded.updated_at;
END;

CREATE TRIGGER trg_internal_tasks_legacy_status_sync
AFTER UPDATE OF status ON internal_tasks
WHEN NEW.status != OLD.status
  AND NEW.workflow_status = OLD.workflow_status
BEGIN
  UPDATE internal_tasks
  SET workflow_status = CASE NEW.status WHEN 'done' THEN 'done' ELSE 'todo' END,
      version = version + 1
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_line_conversation_customer_events_no_delete
BEFORE DELETE ON line_conversation_customer_events
BEGIN
  SELECT RAISE(ABORT, 'line conversation customer events are append-only');
END;

CREATE TRIGGER trg_line_conversation_customer_events_no_update
BEFORE UPDATE ON line_conversation_customer_events
BEGIN
  SELECT RAISE(ABORT, 'line conversation customer events are append-only');
END;

CREATE TRIGGER trg_support_cases_default_customer_response_deadline
AFTER INSERT ON support_cases
WHEN NEW.customer_response_due_at IS NULL
BEGIN
  UPDATE support_cases
  SET customer_response_due_at = date(
        substr(NEW.created_at, 1, 10),
        CASE strftime('%w', substr(NEW.created_at, 1, 10))
          WHEN '0' THEN '+3 days'
          WHEN '1' THEN '+3 days'
          WHEN '2' THEN '+3 days'
          WHEN '3' THEN '+5 days'
          WHEN '4' THEN '+5 days'
          WHEN '5' THEN '+5 days'
          WHEN '6' THEN '+4 days'
        END
      ) || 'T18:00:00.000+09:00'
  WHERE id = NEW.id;

  UPDATE support_cases
  SET customer_response_reminder_at = date(
        substr(customer_response_due_at, 1, 10),
        CASE strftime('%w', substr(customer_response_due_at, 1, 10))
          WHEN '1' THEN '-3 days'
          ELSE '-1 day'
        END
      ) || 'T10:00:00.000+09:00'
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_cases_legacy_assignee_insert
AFTER INSERT ON support_cases
WHEN NEW.primary_assignee_staff_id IS NULL OR NEW.escalation_assignee_staff_id IS NULL
BEGIN
  UPDATE support_cases
  SET primary_assignee_staff_id = CASE
        WHEN NEW.primary_assignee_staff_id IS NOT NULL THEN NEW.primary_assignee_staff_id
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.primary_assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.primary_assignee)
        ELSE NULL
      END,
      escalation_assignee_staff_id = CASE
        WHEN NEW.escalation_assignee_staff_id IS NOT NULL THEN NEW.escalation_assignee_staff_id
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.escalation_assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.escalation_assignee)
        ELSE NULL
      END
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_cases_legacy_escalation_assignee_update
AFTER UPDATE OF escalation_assignee ON support_cases
WHEN NEW.escalation_assignee IS NOT OLD.escalation_assignee
  AND NEW.escalation_assignee_staff_id IS OLD.escalation_assignee_staff_id
BEGIN
  UPDATE support_cases
  SET escalation_assignee_staff_id = CASE
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.escalation_assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.escalation_assignee)
        ELSE NULL
      END
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_cases_legacy_primary_assignee_update
AFTER UPDATE OF primary_assignee ON support_cases
WHEN NEW.primary_assignee IS NOT OLD.primary_assignee
  AND NEW.primary_assignee_staff_id IS OLD.primary_assignee_staff_id
BEGIN
  UPDATE support_cases
  SET primary_assignee_staff_id = CASE
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.primary_assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.primary_assignee)
        ELSE NULL
      END
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_escalations_legacy_assignee_insert
AFTER INSERT ON support_escalations
WHEN NEW.assignee_staff_id IS NULL
BEGIN
  UPDATE support_escalations
  SET assignee_staff_id = CASE
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.assignee)
        ELSE NULL
      END
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_escalations_legacy_assignee_update
AFTER UPDATE OF assignee ON support_escalations
WHEN NEW.assignee IS NOT OLD.assignee
  AND NEW.assignee_staff_id IS OLD.assignee_staff_id
BEGIN
  UPDATE support_escalations
  SET assignee_staff_id = CASE
        WHEN (SELECT COUNT(*) FROM staff_members sm WHERE sm.name = NEW.assignee) = 1
          THEN (SELECT sm.id FROM staff_members sm WHERE sm.name = NEW.assignee)
        ELSE NULL
      END
  WHERE id = NEW.id;
END;

CREATE TRIGGER trg_support_internal_messages_conversation_insert
AFTER INSERT ON support_internal_messages
BEGIN
  INSERT INTO internal_conversations (
    id, line_account_id, kind, source_id, title, created_by, created_at, updated_at
  )
  VALUES (
    'support:' || NEW.case_id,
    NEW.line_account_id,
    'support',
    NEW.case_id,
    (SELECT title FROM support_cases WHERE id = NEW.case_id),
    NEW.created_by,
    NEW.created_at,
    NEW.created_at
  )
  ON CONFLICT(id) DO UPDATE SET
    title = COALESCE(excluded.title, internal_conversations.title),
    updated_at = excluded.updated_at;
END;

CREATE VIEW friend_message_activity_from_log AS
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

-- Reference-only identity used by audit tables for environment-owner actions.
-- Keep this in sync with 072_register_environment_owner_reference.sql.

INSERT OR IGNORE INTO staff_members (
  id,
  name,
  email,
  role,
  api_key,
  is_active,
  created_at,
  updated_at
) VALUES (
  'env-owner',
  '環境オーナー（参照専用）',
  NULL,
  'owner',
  'disabled_env_owner_' || lower(hex(randomblob(16))),
  0,
  strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours'),
  strftime('%Y-%m-%dT%H:%M:%f', 'now', '+9 hours')
);
