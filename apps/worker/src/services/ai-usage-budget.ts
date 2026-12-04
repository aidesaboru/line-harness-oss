import { toJstString } from '@line-crm/db';

/**
 * Neurons per million tokens, from the Workers AI pricing table
 * (https://developers.cloudflare.com/workers-ai/platform/pricing/). The
 * dashboard's 24-hour total on 2026-12-04 (5.28M input / 0.62M output tokens,
 * about 270k neurons) agrees with these rates.
 */
const NEURON_RATES = {
  '@cf/meta/llama-3.3-70b-instruct-fp8-fast': { inputPerMillion: 26_668, outputPerMillion: 204_805 },
} as const satisfies Record<string, { inputPerMillion: number; outputPerMillion: number }>;

export type MeteredAiModel = keyof typeof NEURON_RATES;
export type AiFeature = 'sales_customer_situation';
export type AiTokenUsage = { promptTokens: number; completionTokens: number };
export type AiBudgetLimits = { dailyNeurons: number; monthlyNeurons: number };
export type AiBudgetEnv = { AI_DAILY_NEURON_LIMIT?: string; AI_MONTHLY_NEURON_LIMIT?: string };

export type AiBudgetStatus = {
  day: string;
  month: string;
  dailyNeurons: number;
  monthlyNeurons: number;
  limits: AiBudgetLimits;
  exceeded: 'daily' | 'monthly' | null;
};

export type AiUsageRecord = {
  feature: AiFeature;
  model: MeteredAiModel;
  /** Every Workers AI call made, including failed ones. */
  requests: number;
  /** Calls that returned no usage (errors, timeouts, unparseable replies). */
  unmeteredRequests: number;
  metered: AiTokenUsage;
  /** Conservative token estimate for the unmetered calls. */
  estimated: AiTokenUsage;
};

/**
 * ~5 normal days of the November successful-generation volume (~11k/day),
 * which still leaves room for one operator-triggered bulk refresh.
 */
export const DEFAULT_AI_BUDGET_LIMITS: AiBudgetLimits = {
  dailyNeurons: 50_000,
  monthlyNeurons: 600_000,
};

export function estimateNeurons(model: MeteredAiModel, usage: AiTokenUsage): number {
  const rate = NEURON_RATES[model];
  return Math.ceil(
    (usage.promptTokens * rate.inputPerMillion + usage.completionTokens * rate.outputPerMillion) / 1_000_000,
  );
}

function parseLimit(raw: string | undefined, name: keyof AiBudgetEnv, fallback: number): number {
  if (raw === undefined || raw.trim() === '') return fallback;
  const value = Number(raw.trim());
  if (Number.isSafeInteger(value) && value >= 0) return value;
  console.warn(JSON.stringify({ event: 'ai_budget_limit_invalid', name }));
  return fallback;
}

/** Unset limits use the defaults; `0` stops all budgeted AI work. */
export function parseAiBudgetLimits(env: AiBudgetEnv): AiBudgetLimits {
  return {
    dailyNeurons: parseLimit(env.AI_DAILY_NEURON_LIMIT, 'AI_DAILY_NEURON_LIMIT', DEFAULT_AI_BUDGET_LIMITS.dailyNeurons),
    monthlyNeurons: parseLimit(env.AI_MONTHLY_NEURON_LIMIT, 'AI_MONTHLY_NEURON_LIMIT', DEFAULT_AI_BUDGET_LIMITS.monthlyNeurons),
  };
}

function jstPeriods(now: Date): { day: string; month: string } {
  const day = toJstString(now).slice(0, 10);
  return { day, month: day.slice(0, 7) };
}

export async function readAiBudgetStatus(
  db: D1Database,
  limits: AiBudgetLimits,
  now: Date,
): Promise<AiBudgetStatus> {
  const { day, month } = jstPeriods(now);
  const row = await db.prepare(
    `SELECT
       COALESCE(SUM(CASE WHEN usage_date = ? THEN neurons ELSE 0 END), 0) AS daily_neurons,
       COALESCE(SUM(neurons), 0) AS monthly_neurons
     FROM ai_usage_daily
     WHERE usage_date >= ? AND usage_date <= ?`,
  ).bind(day, `${month}-01`, `${month}-31`).first<{ daily_neurons: number; monthly_neurons: number }>();
  const dailyNeurons = Number(row?.daily_neurons ?? 0);
  const monthlyNeurons = Number(row?.monthly_neurons ?? 0);
  const exceeded = monthlyNeurons >= limits.monthlyNeurons
    ? 'monthly'
    : dailyNeurons >= limits.dailyNeurons
      ? 'daily'
      : null;
  return { day, month, dailyNeurons, monthlyNeurons, limits, exceeded };
}

/** Adds one request batch to today's ledger row and returns the neurons charged. */
export async function recordAiUsage(db: D1Database, record: AiUsageRecord, now: Date): Promise<number> {
  if (record.requests === 0) return 0;
  const neurons = estimateNeurons(record.model, {
    promptTokens: record.metered.promptTokens + record.estimated.promptTokens,
    completionTokens: record.metered.completionTokens + record.estimated.completionTokens,
  });
  await db.prepare(
    `INSERT INTO ai_usage_daily (
       usage_date, feature, model, request_count, unmetered_request_count,
       prompt_tokens, completion_tokens, estimated_prompt_tokens,
       estimated_completion_tokens, neurons, updated_at
     ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(usage_date, feature, model) DO UPDATE SET
       request_count = request_count + excluded.request_count,
       unmetered_request_count = unmetered_request_count + excluded.unmetered_request_count,
       prompt_tokens = prompt_tokens + excluded.prompt_tokens,
       completion_tokens = completion_tokens + excluded.completion_tokens,
       estimated_prompt_tokens = estimated_prompt_tokens + excluded.estimated_prompt_tokens,
       estimated_completion_tokens = estimated_completion_tokens + excluded.estimated_completion_tokens,
       neurons = neurons + excluded.neurons,
       updated_at = excluded.updated_at`,
  ).bind(
    jstPeriods(now).day,
    record.feature,
    record.model,
    record.requests,
    record.unmeteredRequests,
    record.metered.promptTokens,
    record.metered.completionTokens,
    record.estimated.promptTokens,
    record.estimated.completionTokens,
    neurons,
    toJstString(now),
  ).run();
  return neurons;
}

export function buildAiBudgetAlertText(status: AiBudgetStatus): string {
  const format = (value: number) => value.toLocaleString('ja-JP');
  const period = status.exceeded === 'monthly' ? '今月' : '今日';
  const resume = status.exceeded === 'monthly' ? '来月1日' : '明日';
  return [
    `Workers AI の利用が${period}の上限に達したため、顧客状況の自動分析を止めています。`,
    `今日 ${format(status.dailyNeurons)} / 上限 ${format(status.limits.dailyNeurons)} Neurons、`
      + `今月 ${format(status.monthlyNeurons)} / 上限 ${format(status.limits.monthlyNeurons)} Neurons。`,
    `待っている分析は${resume}に自動で再開します。急ぐ場合は AI_DAILY_NEURON_LIMIT / AI_MONTHLY_NEURON_LIMIT を見直してください。`,
  ].join('\n');
}

/**
 * Announces an exceeded period once. The alert is recorded only after the
 * sender succeeds, so a failed Slack post is retried on the next cron run.
 */
export async function alertAiBudgetExceededOnce(
  db: D1Database,
  status: AiBudgetStatus,
  send: (text: string) => Promise<void>,
  now: Date,
): Promise<boolean> {
  if (!status.exceeded) return false;
  const daily = status.exceeded === 'daily';
  const alertKey = daily ? `daily:${status.day}` : `monthly:${status.month}`;
  const existing = await db.prepare(
    'SELECT 1 AS found FROM ai_usage_alerts WHERE alert_key = ?',
  ).bind(alertKey).first<{ found: number }>();
  if (existing) return false;
  await send(buildAiBudgetAlertText(status));
  await db.prepare(
    `INSERT INTO ai_usage_alerts (alert_key, used_neurons, limit_neurons, created_at)
     VALUES (?, ?, ?, ?)
     ON CONFLICT(alert_key) DO NOTHING`,
  ).bind(
    alertKey,
    daily ? status.dailyNeurons : status.monthlyNeurons,
    daily ? status.limits.dailyNeurons : status.limits.monthlyNeurons,
    toJstString(now),
  ).run();
  return true;
}
