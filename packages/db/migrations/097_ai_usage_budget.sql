-- Workers AI usage ledger for the daily/monthly budget guard.
-- One row per JST day, feature, and model; each generation request adds its
-- usage with an upsert. Calls that fail without reporting usage are counted
-- as conservative estimates so a failing retry loop still reaches the limit.
CREATE TABLE IF NOT EXISTS ai_usage_daily (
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

-- One alert per exceeded period, e.g. 'daily:2026-12-05' or 'monthly:2026-12'.
CREATE TABLE IF NOT EXISTS ai_usage_alerts (
  alert_key     TEXT PRIMARY KEY CHECK (length(alert_key) BETWEEN 1 AND 64),
  used_neurons  INTEGER NOT NULL CHECK (used_neurons >= 0),
  limit_neurons INTEGER NOT NULL CHECK (limit_neurons >= 0),
  created_at    TEXT NOT NULL
);
