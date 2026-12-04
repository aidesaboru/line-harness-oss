import { Hono } from 'hono';
import { LineClient, setLineMutationsDisabled } from '@line-crm/line-sdk';
import {
  getLineAccounts,
  getTrafficPoolBySlug,
  getTrafficPoolById,
  getRandomPoolAccount,
  getPoolAccounts,
  getEntryRouteByRefCode,
} from '@line-crm/db';
import { processStepDeliveries } from './services/step-delivery.js';
import { processScheduledBroadcasts, processQueuedBroadcasts } from './services/broadcast.js';
import { processReminderDeliveries } from './services/reminder-delivery.js';
import { checkAccountHealth } from './services/ban-monitor.js';
import { refreshLineAccessTokens } from './services/token-refresh.js';
import { processInsightFetch } from './services/insight-fetcher.js';
import { processDueReminders } from './services/booking-reminders.js';
import { runExpirer } from './services/booking-expirer.js';
import { processDueEventReminders } from './services/event-booking-reminders.js';
import { runEventBookingExpirer } from './services/event-booking-expirer.js';
import { sendEventBookingNotification } from './services/event-booking-notifier.js';
import { sendBookingNotification } from './services/booking-notifier.js';
import { DEFAULT_ACCOUNT_SETTINGS } from './services/booking-types.js';
import { authMiddleware } from './middleware/auth.js';
import { credentialedCors } from './middleware/cors.js';
import { rateLimitMiddleware } from './middleware/rate-limit.js';
import { processPendingCaptureOnlyWebhookEvents, webhook } from './routes/webhook.js';
import { friends } from './routes/friends.js';
import { tags } from './routes/tags.js';
import { scenarios } from './routes/scenarios.js';
import { broadcasts } from './routes/broadcasts.js';
import { users } from './routes/users.js';
import { lineAccounts } from './routes/line-accounts.js';
import { conversions } from './routes/conversions.js';
import { affiliates } from './routes/affiliates.js';
import { duplicates } from './routes/duplicates.js';
import { usersGrouped } from './routes/users-grouped.js';
import { inbox } from './routes/inbox.js';
import { openapi } from './routes/openapi.js';
import { liffRoutes } from './routes/liff.js';
// Round 3 ルート
import { webhooks } from './routes/webhooks.js';
import { calendar } from './routes/calendar.js';
import { reminders } from './routes/reminders.js';
import { scoring } from './routes/scoring.js';
import { templates } from './routes/templates.js';
import { chats } from './routes/chats.js';
import { conversations } from './routes/conversations.js';
// notifications ルート (notification_rules CRUD + notifications 一覧) は
// インボックス機能 (/api/inbox/unanswered) に置き換えたため削除。
// DB テーブル notification_rules / notifications は archive 目的で残してある。
import { stripe } from './routes/stripe.js';
import { health } from './routes/health.js';
import { automations } from './routes/automations.js';
import { richMenus } from './routes/rich-menus.js';
import { trackedLinks } from './routes/tracked-links.js';
import { entryRoutes } from './routes/entry-routes.js';
import { forms } from './routes/forms.js';
import { adPlatforms } from './routes/ad-platforms.js';
import { staff } from './routes/staff.js';
import { capabilities } from './routes/capabilities.js';
import { images } from './routes/images.js';
import { accountSettings } from './routes/account-settings.js';
import { setup } from './routes/setup.js';
import { autoReplies } from './routes/auto-replies.js';
import { adminAuth } from './routes/admin-auth.js';
import { resolveCorsOrigin } from './middleware/admin-auth-config.js';
import booking from './routes/booking.js';
import events from './routes/events.js';
import { trafficPools } from './routes/traffic-pools.js';
import { meetCallback } from './routes/meet-callback.js';
import { messageTemplates } from './routes/message-templates.js';
import dedupPreview from './routes/dedup-preview.js';
import { profileRefresh } from './routes/profile-refresh.js';
import { richMenuGroups } from './routes/rich-menu-groups.js';
import { support } from './routes/support.js';
import { appNotifications, processWebPushNotifications } from './routes/app-notifications.js';
import {
  getSupportTicketSlackNotificationHealth,
  processPendingSupportSecondarySlackNotifications,
  processPendingSupportTicketSlackNotifications,
  processPrimaryResponseDeadlineSlackNotifications,
  processSupportNotificationDigests,
} from './services/support-notifications.js';
import adminVersion from './routes/admin-version.js';
import adminUpdate from './routes/admin-update.js';
import { updateHistory } from './routes/update-history.js';
import { salesCustomers } from './routes/sales-customers.js';
import { inquiryAnalytics } from './routes/inquiry-analytics.js';
import { processInquiryAnalysisQueue } from './services/inquiry-analytics.js';
import {
  canUseManualLineSend,
  isLineCaptureOnly,
  isLineManualSendEnabled,
} from './services/line-capture-only.js';
import { processDueScheduledChatMessages } from './services/scheduled-chat-messages.js';
import { monitorInternalChatHealth } from './services/internal-chat-health.js';
import {
  alertAiBudgetExceededOnce,
  parseAiBudgetLimits,
  readAiBudgetStatus,
} from './services/ai-usage-budget.js';
import { postSlackMessage } from './lib/slack-message.js';
import {
  processSalesCustomerSituationQueue,
  SALES_CUSTOMER_SITUATION_BUDGET_EXCEEDED,
  SalesCustomerSituationQueueProcessError,
  type SalesCustomerSituationQueueSubject,
} from './services/sales-customer-situation-queue.js';

function scheduledErrorKind(err: unknown): string {
  if (err instanceof TypeError) return 'network_error';
  if (err instanceof Error) return err.name || 'error';
  return typeof err;
}

export type Env = {
  Bindings: {
    DB: D1Database;
    AI?: Ai;
    IMAGES: R2Bucket;
    FILES?: KVNamespace;
    ASSETS: Fetcher;
    LINE_CHANNEL_SECRET: string;
    LINE_CHANNEL_ACCESS_TOKEN: string;
    API_KEY: string;
    LEGACY_API_KEY?: string;
    LIFF_URL: string;
    LINE_CHANNEL_ID: string;
    LINE_LOGIN_CHANNEL_ID: string;
    LINE_LOGIN_CHANNEL_SECRET: string;
    WORKER_URL: string;
    // Admin auth topology (see middleware/admin-auth-config.ts):
    ADMIN_ORIGIN?: string;          // Comma-separated admin web origin allowlist for credentialed CORS
    ADMIN_COOKIE_SAMESITE?: string; // Optional override: 'Strict' | 'Lax' | 'None'
    ADMIN_ALLOW_CROSS_SITE?: string; // 'true' opts into SameSite=None cross-site cookies
    X_HARNESS_URL?: string;  // Optional: X Harness API URL for account linking
    IG_HARNESS_URL?: string;  // Optional: IG Harness API URL for cross-platform linking
    IG_HARNESS_LINK_SECRET?: string;  // Shared secret for IG Harness link-line webhook
    MEET_CALLBACK_SECRET?: string; // HMAC secret for /api/meet-callback
    // Phase 5 self-update — consumed by /admin/update/*. Defaults live in
    // wrangler.toml [vars]; secrets (CF_API_TOKEN, ADMIN_API_KEY) come from
    // `wrangler secret put`. All are optional at the type level so the rest
    // of the worker still type-checks in test environments that don't set
    // them; the /admin/update/* route guards on their presence at runtime.
    ADMIN_API_KEY?: string;
    CF_API_TOKEN?: string;
    CF_ACCOUNT_ID?: string;
    WORKER_NAME?: string;
    ADMIN_PAGES_PROJECT?: string;
    LIFF_PAGES_PROJECT?: string;
    D1_DATABASE_ID?: string;
    MANIFEST_URL?: string;
    WORKER_PUBLIC_URL?: string;
    ADMIN_PUBLIC_URL?: string;
    LIFF_PUBLIC_URL?: string;
    // When enabled, the Worker can receive and store LINE webhooks, but LINE
    // mutation APIs such as reply, push, broadcast, rich-menu changes, and
    // scheduled deliveries are disabled for safe pre-operation capture.
    LINE_CAPTURE_ONLY?: string;
    // Allows explicitly triggered operator sends while LINE_CAPTURE_ONLY keeps
    // automated replies, scheduled deliveries, and other mutation paths stopped.
    LINE_MANUAL_SEND_ENABLED?: string;
    WEB_PUSH_VAPID_PUBLIC_KEY?: string;
    WEB_PUSH_VAPID_PRIVATE_KEY?: string;
    WEB_PUSH_CONTACT?: string;
    SLACK_BOT_TOKEN?: string;
    SUPPORT_KNOWLEDGE_SLACK_CHANNEL_ID?: string;
    SUPPORT_TICKET_SLACK_CHANNEL_ID?: string;
    SUPPORT_TICKET_SLACK_MENTION_MAP?: string;
    // Workers AI budget guard (neurons per JST day / month). Unset uses the
    // defaults in services/ai-usage-budget.ts; "0" stops budgeted AI work.
    AI_DAILY_NEURON_LIMIT?: string;
    AI_MONTHLY_NEURON_LIMIT?: string;
  };
  Variables: {
    staff: {
      id: string;
      name: string;
      role: 'owner' | 'admin' | 'staff' | 'secondary';
      secondaryCanRespond?: boolean;
      salesOnly?: boolean;
    };
  };
};

const app = new Hono<Env>();
const QR_DATA_MAX_LENGTH = 2048;
const QR_DEFAULT_SIZE = 240;
const QR_MIN_SIZE = 120;
const QR_MAX_SIZE = 512;
const SHORT_LINK_REF_MAX_LENGTH = 512;
const SHORT_LINK_ID_MAX_LENGTH = 128;
const SHORT_LINK_POOL_SLUG_MAX_LENGTH = 64;
const SHORT_LINK_VISIBLE_ASCII_PATTERN = /^[!-~]+$/;
const SHORT_LINK_POOL_SLUG_PATTERN = /^[a-z0-9][a-z0-9-]*$/;

type ValueResult<T> = { ok: true; value: T } | { ok: false; error: string };
type ShortLinkParams = {
  ref: string;
  formId?: string;
  poolSlug?: string;
  gate?: string;
  xh?: string;
  ig?: string;
};

function parseQrSize(rawSize: string | undefined): string | null {
  if (!rawSize) return `${QR_DEFAULT_SIZE}x${QR_DEFAULT_SIZE}`;
  const match = /^(\d{2,4})x(\d{2,4})$/.exec(rawSize);
  if (!match) return null;

  const width = Number(match[1]);
  const height = Number(match[2]);
  if (
    !Number.isInteger(width) ||
    !Number.isInteger(height) ||
    width !== height ||
    width < QR_MIN_SIZE ||
    width > QR_MAX_SIZE
  ) {
    return null;
  }

  return `${width}x${height}`;
}

function parseQrData(rawData: string | undefined): string | null {
  if (!rawData || rawData.length > QR_DATA_MAX_LENGTH) return null;
  try {
    const url = new URL(rawData);
    if (url.protocol !== 'https:' && url.protocol !== 'http:') return null;
    return rawData;
  } catch {
    return null;
  }
}

function parseRequiredShortLinkValue(
  raw: unknown,
  label: string,
  maxLength: number,
  pattern = SHORT_LINK_VISIBLE_ASCII_PATTERN,
): ValueResult<string> {
  if (typeof raw !== 'string') return { ok: false, error: `${label} is required` };
  const value = raw.trim();
  if (!value) return { ok: false, error: `${label} is required` };
  if (value.length > maxLength) return { ok: false, error: `${label} is too long` };
  if (!pattern.test(value)) return { ok: false, error: `${label} is invalid` };
  return { ok: true, value };
}

function parseOptionalShortLinkValue(
  raw: unknown,
  label: string,
  maxLength: number,
  pattern = SHORT_LINK_VISIBLE_ASCII_PATTERN,
): ValueResult<string | undefined> {
  if (raw === undefined || raw === null) return { ok: true, value: undefined };
  if (typeof raw !== 'string') return { ok: false, error: `${label} must be a string` };
  const value = raw.trim();
  if (!value) return { ok: true, value: undefined };
  if (value.length > maxLength) return { ok: false, error: `${label} is too long` };
  if (!pattern.test(value)) return { ok: false, error: `${label} is invalid` };
  return { ok: true, value };
}

function parseShortLinkParams(
  req: { param(key: string): string | undefined; query(key: string): string | undefined },
): ValueResult<ShortLinkParams> {
  const ref = parseRequiredShortLinkValue(req.param('ref'), 'ref', SHORT_LINK_REF_MAX_LENGTH);
  if (!ref.ok) return ref;
  const formId = parseOptionalShortLinkValue(req.query('form'), 'form', SHORT_LINK_ID_MAX_LENGTH);
  if (!formId.ok) return formId;
  const poolSlug = parseOptionalShortLinkValue(
    req.query('pool'),
    'pool',
    SHORT_LINK_POOL_SLUG_MAX_LENGTH,
    SHORT_LINK_POOL_SLUG_PATTERN,
  );
  if (!poolSlug.ok) return poolSlug;
  const gate = parseOptionalShortLinkValue(req.query('gate'), 'gate', SHORT_LINK_REF_MAX_LENGTH);
  if (!gate.ok) return gate;
  const xh = parseOptionalShortLinkValue(req.query('xh'), 'xh', SHORT_LINK_REF_MAX_LENGTH);
  if (!xh.ok) return xh;
  const ig = parseOptionalShortLinkValue(req.query('ig'), 'ig', SHORT_LINK_REF_MAX_LENGTH);
  if (!ig.ok) return ig;
  return {
    ok: true,
    value: {
      ref: ref.value,
      formId: formId.value,
      poolSlug: poolSlug.value,
      gate: gate.value,
      xh: xh.value,
      ig: ig.value,
    },
  };
}

function parseOptionalShortLinkLiffTarget(raw: unknown): ValueResult<string | undefined> {
  if (raw === undefined || raw === null) return { ok: true, value: undefined };
  if (typeof raw !== 'string') return { ok: false, error: 't must be a string' };
  const value = raw.trim();
  if (!value) return { ok: true, value: undefined };
  if (value.length > QR_DATA_MAX_LENGTH) return { ok: false, error: 't is too long' };
  try {
    const url = new URL(value);
    if (url.protocol === 'https:' && url.hostname === 'liff.line.me') {
      return { ok: true, value };
    }
  } catch {
    // Fall back to the sanitized /r/:ref URL below.
  }
  return { ok: true, value: undefined };
}

// CORS — credentialed cookie auth cannot use a wildcard origin. Reflect only
// same-origin requests and origins on the ADMIN_ORIGIN allowlist; everything
// else gets no Access-Control-Allow-Origin header (browser blocks it). Bearer
// SDK/MCP callers send no Origin header and are unaffected.
app.use('*', async (c, next) => {
  setLineMutationsDisabled(isLineCaptureOnly(c.env));
  await next();
});

app.use('*', credentialedCors((origin, c) => resolveCorsOrigin(c.env, origin, c.req.url)));

// Rate limiting — runs before auth to block abuse early
app.use('*', rateLimitMiddleware);

// Auth middleware — skips /webhook and /docs automatically
app.use('*', authMiddleware);

// Mount route groups — MVP & Round 2
app.route('/', webhook);
app.route('/', friends);
app.route('/', tags);
app.route('/', scenarios);
app.route('/', broadcasts);
app.route('/', users);
app.route('/', lineAccounts);
app.route('/', conversions);
app.route('/', affiliates);
app.route('/', duplicates);
app.route('/', usersGrouped);
app.route('/', inbox);
app.route('/', openapi);
app.route('/', liffRoutes);

// Mount route groups — Round 3
app.route('/', webhooks);
app.route('/', calendar);
app.route('/', reminders);
app.route('/', scoring);
app.route('/', templates);
app.route('/', chats);
app.route('/', conversations);
app.route('/', stripe);
app.route('/', health);
app.route('/', automations);
app.route('/', richMenus);
app.route('/', trackedLinks);
app.route('/', entryRoutes);
app.route('/', forms);
app.route('/', adPlatforms);
app.route('/', staff);
app.route('/', capabilities);
app.route('/', images);
app.route('/', setup);
app.route('/', autoReplies);
app.route('/', adminAuth);
app.route('/', trafficPools);
app.route('/', booking);
app.route('/', events);
app.route('/', accountSettings);
app.route('/', meetCallback);
app.route('/', messageTemplates);
app.route('/', dedupPreview);
app.route('/', profileRefresh);
app.route('/', richMenuGroups);
app.route('/', support);
app.route('/', appNotifications);
app.route('/', updateHistory);
app.route('/', salesCustomers);
app.route('/', inquiryAnalytics);

// Phase 5 (upgrade flow) — public build metadata endpoint. Mounted under
// /admin/ but intentionally unauthenticated: the dashboard fetches /admin/version
// before login to render the upgrade banner, and the returned hashes are
// derivable from the deployed bundle. /admin/update/* (Task 18) layers
// ADMIN_API_KEY middleware on subpaths.
app.route('/admin', adminVersion);
// Signed-in owner/admin sessions use the API path so cookie auth and CSRF
// protection apply. Keep the old non-API mount for existing server automation;
// that path still requires ADMIN_API_KEY inside the router.
app.route('/api/admin/update', adminUpdate);
app.route('/admin/update', adminUpdate);

// QR code proxy for desktop landing pages. Keep it tightly bounded because it
// is public and forwards data to the upstream QR renderer.
app.get('/api/qr', async (c) => {
  const data = parseQrData(c.req.query('data'));
  if (!data) return c.text('Invalid data param', 400);
  const size = parseQrSize(c.req.query('size'));
  if (!size) return c.text('Invalid size param', 400);

  const upstream = `https://api.qrserver.com/v1/create-qr-code/?size=${encodeURIComponent(size)}&data=${encodeURIComponent(data)}`;
  let res: Response;
  try {
    res = await fetch(upstream);
  } catch {
    return c.text('QR generation failed', 502);
  }
  if (!res.ok) return c.text('QR generation failed', 502);
  const contentType = res.headers.get('Content-Type') || 'image/png';
  if (!contentType.toLowerCase().startsWith('image/')) {
    return c.text('QR generation failed', 502);
  }

  return new Response(res.body, {
    headers: {
      'Content-Type': contentType,
      'Cache-Control': 'public, max-age=86400',
    },
  });
});

// Short link: /r/:ref → universal landing page with LINE open button
// Supports query params: ?form=FORM_ID (auto-push form after friend add)
// Mobile: single CTA → LIFF URL (Universal Link). No UA detection.
// Desktop: QR code encodes LIFF URL.
// Stuck users opt into /r/:ref/help for Safari escape instructions.
app.get('/r/:ref', async (c) => {
  const parsed = parseShortLinkParams(c.req);
  if (!parsed.ok) return c.text(parsed.error, 400);
  const { ref, formId, poolSlug, gate, xh, ig } = parsed.value;

  // Resolve LIFF URL — priority:
  //   1. entry_route.pool_id (if ref maps to a referral link)
  //   2. URL query ?pool=
  //   3. 'main' fallback
  let liffUrl = c.env.LIFF_URL;
  let pool: Awaited<ReturnType<typeof getTrafficPoolBySlug>> | null = null;

  // 1. entry_route lookup. getTrafficPoolById (unlike getTrafficPoolBySlug)
  // does not filter on is_active, so we ignore disabled pools explicitly to
  // honor the operator's pause action.
  //
  // NOTE: we intentionally do NOT record a ref_tracking row here. The
  // /auth/callback + /api/liff/link path already writes a tracking row when
  // OAuth/LIFF completes, and writing a second landing-page row would
  // double-count every successful click in getEntryRouteFunnel. Landing-page
  // drop-off (clicks that never reach OAuth) is therefore not visible in the
  // funnel; that limitation is intentional pending a dedicated click table.
  const route = await getEntryRouteByRefCode(c.env.DB, ref);
  if (route?.pool_id) {
    const candidate = await getTrafficPoolById(c.env.DB, route.pool_id);
    if (candidate?.is_active) pool = candidate;
  }

  // 2 / 3. fallback to URL query or 'main'
  if (!pool) {
    pool = await getTrafficPoolBySlug(c.env.DB, poolSlug ?? 'main');
  }

  if (pool) {
    const account = await getRandomPoolAccount(c.env.DB, pool.id);
    if (account) {
      if (account.liff_id) liffUrl = `https://liff.line.me/${account.liff_id}`;
    } else {
      const allAccounts = await getPoolAccounts(c.env.DB, pool.id);
      if (allAccounts.length === 0) {
        if (pool.liff_id) liffUrl = `https://liff.line.me/${pool.liff_id}`;
      }
    }
  }

  // Build LIFF URL with params (direct link for Universal Link)
  const liffIdMatch = liffUrl.match(/liff\.line\.me\/([0-9]+-[A-Za-z0-9]+)/);
  const liffParams = new URLSearchParams();
  if (liffIdMatch) liffParams.set('liffId', liffIdMatch[1]);
  if (ref) liffParams.set('ref', ref);
  if (formId) liffParams.set('form', formId);
  if (gate) liffParams.set('gate', gate);
  if (xh) liffParams.set('xh', xh);
  if (ig) liffParams.set('ig', ig);
  const liffTarget = liffParams.toString() ? `${liffUrl}?${liffParams.toString()}` : liffUrl;

  // Help link carries the *resolved* liff target as `t=` so the help page
  // displays the exact URL the user should paste into a real browser. Without
  // this, pooled refs would re-roll the random pool account on each /r/:ref
  // visit and the help-page paste URL could end up at a different LINE
  // account than the one originally chosen for this user.
  const helpUrl = `/r/${encodeURIComponent(ref)}/help?t=${encodeURIComponent(liffTarget)}`;

  const ua = (c.req.header('user-agent') || '').toLowerCase();
  const isMobile = /iphone|ipad|android|mobile/.test(ua);
  const isIOS = /iphone|ipad|ipod/.test(ua);
  const isAndroid = /android/.test(ua);

  if (isMobile) {
    // OS-aware mobile UI. Per-browser detection (X / IG / FB) intentionally avoided —
    // we only branch on iOS vs Android because the recovery primitives differ:
    //   iOS: long-press the link → iOS context menu shows "LINEで開く" even inside
    //        WKWebView in-app browsers that block tap-driven Universal Links.
    //   Android: intent:// URL launches LINE directly via Android's intent system,
    //        which works even when in-app browsers swallow https links.
    // The same liff.line.me URL still drives Universal Link on the iOS button —
    // long-press is a recovery hint, not a replacement.

    // Build Android intent URL — strips the https:// prefix and appends the intent
    // metadata so Chrome / in-app browsers hand off to the LINE app package.
    // L-Step uses the same shape: jp.naver.line.android with browsable category.
    // S.browser_fallback_url makes Chrome fall back to plain HTTPS when LINE
    // isn't installed or the WebView refuses the intent, so Android users
    // never hit a dead end (they at least land on liff.line.me web).
    const liffPath = liffTarget.replace(/^https:\/\//, '');
    const intentFallback = encodeURIComponent(liffTarget);
    const androidIntent = `intent://${liffPath}#Intent;scheme=https;action=android.intent.action.VIEW;category=android.intent.category.BROWSABLE;package=jp.naver.line.android;S.browser_fallback_url=${intentFallback};end`;
    const buttonHref = isAndroid ? androidIntent : liffTarget;
    // iOS shows long-press hint; Android relies on intent URL alone (long-press
    // on Android opens "Open with…" which is noisier than the intent route).
    const longPressHint = isIOS
      ? '<p class="hint">※開かない場合はボタンを<strong>長押し</strong>して「LINEで開く」を選択</p>'
      : '';

    return c.html(`<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>LINE で開く</title>
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:'Hiragino Sans','Helvetica Neue',system-ui,sans-serif;background:#f5f7f5;display:flex;justify-content:center;align-items:center;min-height:100vh}
.card{background:#fff;border-radius:20px;box-shadow:0 2px 20px rgba(0,0,0,0.06);text-align:center;max-width:360px;width:90%;padding:40px 28px 32px;border:1px solid rgba(0,0,0,0.04)}
.line-icon{width:48px;height:48px;margin:0 auto 20px}
.line-icon svg{width:48px;height:48px}
.msg{font-size:15px;color:#444;font-weight:500;margin-bottom:28px;line-height:1.6}
.btn{display:block;width:100%;padding:16px;border:none;border-radius:12px;font-size:16px;font-weight:700;text-decoration:none;text-align:center;color:#fff;background:#06C755;box-shadow:0 2px 12px rgba(6,199,85,0.2);transition:all .15s}
.btn:active{transform:scale(0.98);opacity:.9}
.hint{font-size:11px;color:#888;margin-top:10px;line-height:1.6}
.hint strong{color:#06C755;font-weight:700}
.help{font-size:12px;color:#999;margin-top:18px;line-height:1.5}
.help a{color:#999;text-decoration:underline}
</style>
</head>
<body>
<div class="card">
<div class="line-icon">
<svg viewBox="0 0 48 48" fill="none"><rect width="48" height="48" rx="12" fill="#06C755"/><path d="M24 12C17.37 12 12 16.58 12 22.2c0 3.54 2.35 6.65 5.86 8.47-.2.74-.76 2.75-.87 3.17-.14.55.2.54.42.39.18-.12 2.84-1.88 4-2.65.84.13 1.7.22 2.59.22 6.63 0 12-4.58 12-10.2S30.63 12 24 12z" fill="#fff"/></svg>
</div>
<p class="msg">友達追加して始める</p>
<a href="${buttonHref}" class="btn">LINEで開く</a>
${longPressHint}
<p class="help">うまく開けない方は <a href="${helpUrl}">こちら</a></p>
</div>
</body>
</html>`);
  }

  // PC: show QR code page — QR encodes LIFF URL directly
  return c.html(`<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>LINE で開く</title>
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:'Hiragino Sans','Helvetica Neue',system-ui,sans-serif;background:#f5f7f5;display:flex;justify-content:center;align-items:center;min-height:100vh}
.card{background:#fff;border-radius:20px;box-shadow:0 2px 20px rgba(0,0,0,0.06);text-align:center;max-width:480px;width:90%;padding:48px;border:1px solid rgba(0,0,0,0.04)}
.line-icon{width:48px;height:48px;margin:0 auto 20px}
.line-icon svg{width:48px;height:48px}
.msg{font-size:15px;color:#444;font-weight:500;margin-bottom:32px;line-height:1.6}
.qr{background:#f9f9f9;border-radius:16px;padding:24px;display:inline-block;margin-bottom:24px;border:1px solid rgba(0,0,0,0.04)}
.qr img{display:block;width:240px;height:240px}
.hint{font-size:13px;color:#999;line-height:1.6}
.footer{font-size:11px;color:#bbb;margin-top:24px;line-height:1.5}
</style>
</head>
<body>
<div class="card">
<div class="line-icon">
<svg viewBox="0 0 48 48" fill="none"><rect width="48" height="48" rx="12" fill="#06C755"/><path d="M24 12C17.37 12 12 16.58 12 22.2c0 3.54 2.35 6.65 5.86 8.47-.2.74-.76 2.75-.87 3.17-.14.55.2.54.42.39.18-.12 2.84-1.88 4-2.65.84.13 1.7.22 2.59.22 6.63 0 12-4.58 12-10.2S30.63 12 24 12z" fill="#fff"/></svg>
</div>
<p class="msg">スマートフォンで QR コードを読み取ってください</p>
<div class="qr">
<img src="/api/qr?size=240x240&data=${encodeURIComponent(liffTarget)}" alt="QR Code">
</div>
<p class="hint">LINE アプリのカメラまたは<br>スマートフォンのカメラで読み取れます</p>
<p class="footer">友だち追加で全機能を無料体験できます</p>
</div>
</body>
</html>`);
});

// /r/:ref/help — opt-in recovery page when "LINEで開く" didn't launch the app.
// Method 1 (long-press) is iOS's escape hatch — works inside X / IG / FB
// in-app browsers because iOS's context menu is system-level UI floating
// above the WKWebView, so it surfaces "LINEで開く" even when tap-driven
// Universal Links are blocked. This is the L-Step approach.
// Method 2 (URL copy → external browser) is the universal fallback.
// No LINE-Login-web fallback exposed — friction kills conversion.
app.get('/r/:ref/help', (c) => {
  const parsed = parseShortLinkParams(c.req);
  if (!parsed.ok) return c.text(parsed.error, 400);
  const { ref, formId, poolSlug, gate, xh, ig } = parsed.value;
  const reqUrl = new URL(c.req.url);
  // Prefer the resolved liff target passed by /r/:ref via ?t= so pooled refs
  // do not re-roll on retry. Fall back to the short /r/:ref URL only when
  // ?t= is missing (e.g. direct navigation to /help without coming from /r/).
  // Reject anything that is not an https://liff.line.me/* URL — never trust
  // user-supplied open redirects.
  const tParam = parseOptionalShortLinkLiffTarget(c.req.query('t'));
  if (!tParam.ok) return c.text(tParam.error, 400);
  let displayUrl: string;
  if (tParam.value) {
    displayUrl = tParam.value;
  } else {
    // Strip ?t= if it sneaks in unvalidated, but keep other query params
    // (form, gate, xh, ig, pool) for the /r/:ref re-entry.
    const safeParams = new URLSearchParams();
    if (formId) safeParams.set('form', formId);
    if (gate) safeParams.set('gate', gate);
    if (xh) safeParams.set('xh', xh);
    if (ig) safeParams.set('ig', ig);
    if (poolSlug) safeParams.set('pool', poolSlug);
    const qs = safeParams.toString();
    displayUrl = `${reqUrl.origin}/r/${encodeURIComponent(ref)}${qs ? '?' + qs : ''}`;
  }
  // Escape URL for safe embedding in HTML attributes and a visible <code>-style block.
  const escapeHtml = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  const urlForHtml = escapeHtml(displayUrl);

  const ua = (c.req.header('user-agent') || '').toLowerCase();
  const isIOS = /iphone|ipad|ipod/.test(ua);
  const isAndroid = /android/.test(ua);
  const browserName = isIOS ? 'Safari' : isAndroid ? 'Chrome' : 'ブラウザ（iPhoneは Safari／Androidは Chrome）';

  // Long-press recovery is iOS-only. On Android the intent:// URL on the
  // main page already handles the equivalent recovery without help-page UI.
  const longPressBlock = isIOS ? `<div class="method">
<div class="method-num">1</div>
<div class="method-body">
<div class="method-title">長押しで開く（最も簡単）</div>
<div class="method-desc">前のページに戻り、緑の「LINEで開く」ボタンを<strong>長押し</strong>。表示されたメニューから「<strong>LINEで開く</strong>」を選択してください。</div>
</div>
</div>` : '';
  const copyMethodNum = isIOS ? '2' : '1';

  return c.html(`<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>LINEを開く方法</title>
<style>
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:'Hiragino Sans','Helvetica Neue',system-ui,sans-serif;background:#f5f7f5;display:flex;justify-content:center;align-items:center;min-height:100vh;padding:16px}
.card{background:#fff;border-radius:20px;box-shadow:0 2px 20px rgba(0,0,0,0.06);max-width:400px;width:100%;padding:28px 24px;border:1px solid rgba(0,0,0,0.04)}
.title{font-size:17px;color:#333;font-weight:700;margin-bottom:20px;text-align:center;line-height:1.5}
.method{display:flex;gap:12px;margin-bottom:20px;align-items:flex-start}
.method-num{flex-shrink:0;width:28px;height:28px;border-radius:50%;background:#06C755;color:#fff;font-weight:700;font-size:14px;display:flex;align-items:center;justify-content:center;margin-top:1px}
.method-body{flex:1}
.method-title{font-size:14px;font-weight:700;color:#333;margin-bottom:6px}
.method-desc{font-size:13px;color:#666;line-height:1.7}
.method-desc strong{color:#06C755;font-weight:700}
.copy-section{background:#f9f9f9;border-radius:12px;padding:16px;margin-top:8px}
.url-box{background:#fff;border:1px solid #e5e7e5;border-radius:8px;padding:10px 12px;margin-bottom:10px;font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11px;color:#333;word-break:break-all;line-height:1.5;user-select:all;-webkit-user-select:all}
.copy-btn{display:block;width:100%;padding:12px;border:none;border-radius:10px;font-size:13px;font-weight:600;text-align:center;color:#fff;background:#06C755;cursor:pointer;margin-bottom:10px;transition:all .15s;font-family:inherit}
.copy-btn:active{transform:scale(0.98);opacity:.9}
.copy-btn.copied{background:#999}
.copy-hint{font-size:11px;color:#aaa;text-align:center;margin-bottom:8px;line-height:1.5}
.steps{font-size:12px;color:#666;line-height:1.8;padding-left:18px;margin-top:6px}
.steps li::marker{color:#06C755;font-weight:700}
</style>
</head>
<body>
<div class="card">
<p class="title">LINEを開く方法</p>
${longPressBlock}
<div class="method">
<div class="method-num">${copyMethodNum}</div>
<div class="method-body">
<div class="method-title">${browserName}で開く</div>
<div class="method-desc">URLをコピーして${browserName}のアドレスバーに貼り付け</div>
<div class="copy-section">
<div class="url-box" id="urlBox">${urlForHtml}</div>
<button class="copy-btn" id="copyBtn" type="button" data-url="${urlForHtml}">URLをコピー</button>
<p class="copy-hint">うまくコピーできない場合は上のURLを長押しで選択</p>
<ol class="steps">
<li>ホームに戻る</li>
<li>${browserName}を開く</li>
<li>アドレスバーに貼り付け</li>
<li>「LINEで開く」をタップ</li>
</ol>
</div>
</div>
</div>
</div>
<script>
(function(){
  var btn = document.getElementById('copyBtn');
  var url = btn.getAttribute('data-url');
  function showCopied(){
    btn.textContent = '✓ コピーしました';
    btn.classList.add('copied');
    setTimeout(function(){
      btn.textContent = 'URLをコピー';
      btn.classList.remove('copied');
    }, 2000);
  }
  function showFailed(){
    btn.textContent = '上のURLを長押しでコピー';
    btn.classList.add('copied');
    setTimeout(function(){
      btn.textContent = 'URLをコピー';
      btn.classList.remove('copied');
    }, 3000);
  }
  function execFallback(text){
    try {
      var ta = document.createElement('textarea');
      ta.value = text;
      ta.style.position = 'fixed';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.focus();
      ta.select();
      var ok = document.execCommand('copy');
      document.body.removeChild(ta);
      return ok;
    } catch (e) {
      return false;
    }
  }
  btn.addEventListener('click', function(){
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(url).then(showCopied, function(){
        if (execFallback(url)) { showCopied(); } else { showFailed(); }
      });
    } else if (execFallback(url)) {
      showCopied();
    } else {
      showFailed();
    }
  });
})();
</script>
</body>
</html>`);
});

// Convenience redirect for /book path
app.get('/book', (c) => c.redirect('/?page=book'));

// 404 fallback — API paths return JSON 404, everything else serves from static assets (LIFF/admin)
export const notFoundHandler = async (c: Parameters<typeof app.notFound>[0] extends (ctx: infer C) => unknown ? C : never) => {
  const path = new URL(c.req.url).pathname;
  if (path.startsWith('/api/') || path === '/webhook' || path === '/docs' || path === '/openapi.json') {
    return c.json({ success: false, error: 'Not found' }, 404);
  }
  // Serve static assets (admin dashboard, LIFF pages)
  if (c.env.ASSETS && typeof c.env.ASSETS.fetch === 'function') {
    return c.env.ASSETS.fetch(c.req.raw);
  }
  return c.json({ success: false, error: 'Not found' }, 404);
};

app.notFound(notFoundHandler);

async function generateQueuedSalesCustomerSituation(
  subject: SalesCustomerSituationQueueSubject,
  env: Env['Bindings'],
  ctx: ExecutionContext,
): Promise<void> {
  const response = await app.fetch(new Request(
    'https://sales-situation.internal/api/sales-customers/situations/generate',
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        lineAccountId: subject.lineAccountId,
        subjectKind: subject.subjectKind,
        subjectId: subject.subjectId,
        dryRun: false,
        confirm: 'generate_sales_customer_situations',
      }),
    },
  ), env, ctx);

  if (!response.ok) {
    throw new SalesCustomerSituationQueueProcessError(`http_${response.status}`);
  }
  let payload: unknown;
  try {
    payload = await response.json();
  } catch (error) {
    throw new SalesCustomerSituationQueueProcessError('invalid_response', { cause: error });
  }
  if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
    throw new SalesCustomerSituationQueueProcessError('invalid_response');
  }
  const body = payload as Record<string, unknown>;
  const data = body.data;
  if (body.success !== true || !data || typeof data !== 'object' || Array.isArray(data)) {
    throw new SalesCustomerSituationQueueProcessError('invalid_response');
  }
  const result = data as Record<string, unknown>;
  if (typeof result.failed !== 'number' || result.failed > 0) {
    const failures = result.failures && typeof result.failures === 'object' && !Array.isArray(result.failures)
      ? result.failures as Record<string, unknown>
      : {};
    // Defer without spending an attempt only when the budget was the sole cause.
    const failureKind = Number(failures.budgetExceeded ?? 0) === result.failed
      ? SALES_CUSTOMER_SITUATION_BUDGET_EXCEEDED
      : Number(failures.aiUnavailable ?? 0) > 0
        ? 'ai_unavailable'
        : 'generation_failed';
    throw new SalesCustomerSituationQueueProcessError(failureKind);
  }
}

/**
 * Lets queued (non-urgent) AI work run only while today's and this month's
 * Workers AI usage are under budget. Over budget, Slack is told once per period.
 */
async function isAiBudgetAvailable(env: Env['Bindings'], now: Date): Promise<boolean> {
  const status = await readAiBudgetStatus(env.DB, parseAiBudgetLimits(env), now);
  if (!status.exceeded) return true;
  const token = env.SLACK_BOT_TOKEN?.trim();
  const channelId = env.SUPPORT_TICKET_SLACK_CHANNEL_ID?.trim();
  const send = async (text: string) => {
    console.warn(JSON.stringify({
      event: 'ai_budget_exceeded',
      period: status.exceeded,
      dailyNeurons: status.dailyNeurons,
      monthlyNeurons: status.monthlyNeurons,
    }));
    if (token && channelId) await postSlackMessage(token, channelId, text);
  };
  try {
    await alertAiBudgetExceededOnce(env.DB, status, send, now);
  } catch (e) {
    console.error(`ai-budget-alert error: ${scheduledErrorKind(e)}`);
  }
  return false;
}

// Scheduled handler for cron triggers — runs for all active LINE accounts
async function scheduled(
  event: ScheduledEvent,
  env: Env['Bindings'],
  ctx: ExecutionContext,
): Promise<void> {
  const captureOnly = isLineCaptureOnly(env);
  setLineMutationsDisabled(captureOnly);

  // Cloudflare invokes both matching cron expressions independently. At
  // every six-hour boundary the 5-minute trigger also matches, so running the
  // common queue here would process it twice. Keep the six-hour trigger
  // exclusively for expiry maintenance and let the 5-minute trigger own all
  // regular polling/delivery work.
  if (event.cron === '0 */6 * * *') {
    if (captureOnly) {
      console.log('[line-capture-only] skipping six-hour expiry jobs');
      return;
    }
    try {
      const result = await runExpirer(env.DB, {
        now: new Date(),
        sender: sendBookingNotification,
      });
      console.log(
        `[booking-expirer] expired=${result.expired} idempotency_purged=${result.idempotencyPurged}`,
      );
    } catch (e) {
      console.error(`booking-expirer error: ${scheduledErrorKind(e)}`);
    }
    try {
      const result = await runEventBookingExpirer(env.DB, { now: new Date() });
      console.log(
        `[event-booking-expirer] expired=${result.expired} idempotency_purged=${result.idempotencyPurged}`,
      );
    } catch (e) {
      console.error(`event-booking-expirer error: ${scheduledErrorKind(e)}`);
    }
    return;
  }

  await monitorInternalChatHealth({
    db: env.DB,
    stateStore: env.FILES,
    slackBotToken: env.SLACK_BOT_TOKEN,
    slackChannelId: env.SUPPORT_TICKET_SLACK_CHANNEL_ID,
    adminPublicUrl: env.ADMIN_PUBLIC_URL,
  });

  // Get all active accounts from DB
  const dbAccounts = await getLineAccounts(env.DB);

  // Build LineClient map for insight fetching (keyed by account id)
  const lineClients = new Map<string, LineClient>();
  for (const account of dbAccounts) {
    if (account.is_active) {
      lineClients.set(account.id, new LineClient(account.channel_access_token));
    }
  }
  const defaultLineClient = new LineClient(env.LINE_CHANNEL_ACCESS_TOKEN);
  const activeAccountIds = dbAccounts.filter((account) => account.is_active).map((account) => account.id);

  try {
    const result = await processPendingCaptureOnlyWebhookEvents({
      db: env.DB,
      accounts: dbAccounts,
      defaultAccessToken: env.LINE_CHANNEL_ACCESS_TOKEN,
      workerUrl: env.WORKER_URL || env.WORKER_PUBLIC_URL,
      r2: env.IMAGES,
      files: env.FILES,
    });
    if (result.processed + result.failed > 0) {
      console.log(`[line-webhook-inbox] processed=${result.processed} failed=${result.failed} skipped=${result.skipped}`);
    }
  } catch (e) {
    console.error(`line-webhook-inbox error: ${scheduledErrorKind(e)}`);
  }

  try {
    const ticketResult = await processPendingSupportTicketSlackNotifications(env.DB, {
      adminPublicUrl: env.ADMIN_PUBLIC_URL,
      slackBotToken: env.SLACK_BOT_TOKEN,
      slackChannelId: env.SUPPORT_TICKET_SLACK_CHANNEL_ID,
      slackMentionMap: env.SUPPORT_TICKET_SLACK_MENTION_MAP,
      now: new Date(),
    });
    if (ticketResult.sent + ticketResult.failed > 0) {
      console.log(`[support-ticket-slack] sent=${ticketResult.sent} failed=${ticketResult.failed}`);
    }
    const secondaryResult = await processPendingSupportSecondarySlackNotifications(env.DB, {
      adminPublicUrl: env.ADMIN_PUBLIC_URL,
      slackBotToken: env.SLACK_BOT_TOKEN,
      slackChannelId: env.SUPPORT_TICKET_SLACK_CHANNEL_ID,
      slackMentionMap: env.SUPPORT_TICKET_SLACK_MENTION_MAP,
      now: new Date(),
    });
    if (secondaryResult.sent + secondaryResult.failed > 0) {
      console.log(`[support-secondary-slack] sent=${secondaryResult.sent} failed=${secondaryResult.failed}`);
    }
    const primaryResponseResult = await processPrimaryResponseDeadlineSlackNotifications(env.DB, {
      adminPublicUrl: env.ADMIN_PUBLIC_URL,
      slackBotToken: env.SLACK_BOT_TOKEN,
      slackChannelId: env.SUPPORT_TICKET_SLACK_CHANNEL_ID,
      slackMentionMap: env.SUPPORT_TICKET_SLACK_MENTION_MAP,
      now: new Date(),
    });
    if (
      primaryResponseResult.queued
      + primaryResponseResult.cancelled
      + primaryResponseResult.sent
      + primaryResponseResult.failed > 0
    ) {
      console.log(
        `[support-primary-response-slack] queued=${primaryResponseResult.queued} `
        + `cancelled=${primaryResponseResult.cancelled} sent=${primaryResponseResult.sent} `
        + `failed=${primaryResponseResult.failed}`,
      );
    }
    const ticketHealth = await getSupportTicketSlackNotificationHealth(env.DB);
    if (ticketHealth.pending + ticketHealth.sending + ticketHealth.failed + ticketHealth.deadLetter > 0) {
      console.warn(
        `[support-ticket-slack-health] pending=${ticketHealth.pending} sending=${ticketHealth.sending} `
        + `failed=${ticketHealth.failed} dead_letter=${ticketHealth.deadLetter}`,
      );
    }
  } catch (e) {
    console.error(`support-ticket-slack error: ${scheduledErrorKind(e)}`);
  }

  try {
    const result = await processSupportNotificationDigests(env.DB, {
      accountIds: activeAccountIds,
      adminPublicUrl: env.ADMIN_PUBLIC_URL,
      now: new Date(),
    });
    if (result.sent + result.failed > 0) {
      console.log(`[support-notifications] sent=${result.sent} failed=${result.failed}`);
    }
  } catch (e) {
    console.error(`support-notifications error: ${scheduledErrorKind(e)}`);
  }

  try {
    const result = await processWebPushNotifications(env.DB, env, {
      now: new Date(),
      lookbackMinutes: 60,
    });
    if (result.sent + result.failed > 0) {
      console.log(`[web-push] sent=${result.sent} failed=${result.failed} skipped=${result.skipped}`);
    }
  } catch (e) {
    console.error(`web-push error: ${scheduledErrorKind(e)}`);
  }

  if (canUseManualLineSend(env)) {
    try {
      const result = await processDueScheduledChatMessages(env.DB, {
        now: new Date(),
        defaultAccessToken: env.LINE_CHANNEL_ACCESS_TOKEN,
        allowMutationsWhenDisabled: captureOnly && isLineManualSendEnabled(env),
      });
      if (result.sent + result.failed > 0) {
        console.log(`[scheduled-chat] sent=${result.sent} failed=${result.failed} skipped=${result.skipped}`);
      }
    } catch (e) {
      console.error(`scheduled-chat error: ${scheduledErrorKind(e)}`);
    }
  }

  // Timeline/status updates are database + Workers AI work only, so they stay
  // active in capture-only mode. Run them after operator notifications and
  // scheduled manual sends so AI latency cannot delay higher-priority jobs.
  try {
    const now = new Date();
    const result = await processSalesCustomerSituationQueue(env.DB, {
      now,
      limit: 5,
      budgetGate: () => isAiBudgetAvailable(env, now),
      processSubject: (subject) => generateQueuedSalesCustomerSituation(subject, env, ctx),
    });
    if (result.scanned > 0) {
      console.log(
        `[sales-situation-queue] scanned=${result.scanned} claimed=${result.claimed} `
        + `completed=${result.completed} retried=${result.retried} parked=${result.parked} `
        + `deferred=${result.deferred} superseded=${result.superseded} budget_blocked=${result.budgetBlocked}`,
      );
    }
  } catch (e) {
    console.error(`sales-situation-queue error: ${scheduledErrorKind(e)}`);
  }

  try {
    const result = await processInquiryAnalysisQueue(env.DB, { now: new Date(), limit: 100 });
    if (result.scanned > 0) {
      console.log(`[inquiry-analytics] scanned=${result.scanned} completed=${result.completed} failed=${result.failed}`);
    }
  } catch (e) {
    console.error(`inquiry-analytics error: ${scheduledErrorKind(e)}`);
  }

  if (captureOnly) {
    console.log('[line-capture-only] skipping scheduled LINE delivery jobs');
    return;
  }

  // 配信系は1回だけ実行（内部でfriendのline_account_idから正しいlineClientを動的解決）
  // 以前はアカウントごとにループしていたが、アカウントフィルタなしのDBクエリで
  // 全アカウントの配信が各ループで重複実行されていたバグを修正
  const jobs = [];
  jobs.push(
    processStepDeliveries(env.DB, defaultLineClient, env.WORKER_URL),
    processScheduledBroadcasts(env.DB, defaultLineClient, env.WORKER_URL),
    processReminderDeliveries(env.DB, defaultLineClient),
  );
  // キュー処理は1回だけ実行（内部でアカウント別lineClientを解決する）
  // ロック解除: タイムアウトでstuckした配信を復旧
  const { recoverStalledBroadcasts, recoverStuckDeliveries } = await import('@line-crm/db');
  jobs.push(recoverStuckDeliveries(env.DB));
  jobs.push(recoverStalledBroadcasts(env.DB));
  jobs.push(processQueuedBroadcasts(env.DB, defaultLineClient, env.WORKER_URL));
  jobs.push(checkAccountHealth(env.DB));
  jobs.push(refreshLineAccessTokens(env.DB));

  await Promise.allSettled(jobs);

  // Fetch broadcast insights (runs daily, self-throttled)
  try {
    await processInsightFetch(env.DB, lineClients, defaultLineClient);
  } catch (e) {
    console.error(`Insight fetch error: ${scheduledErrorKind(e)}`);
  }

  // Booking reminders — every 5-minute tick scans due reminders.
  try {
    const result = await processDueReminders(env.DB, {
      now: new Date(),
      sender: sendBookingNotification,
      reminderHoursBefore: DEFAULT_ACCOUNT_SETTINGS.reminder_hours_before,
    });
    if (result.sent + result.failed > 0) {
      console.log(`[booking-reminders] sent=${result.sent} failed=${result.failed}`);
    }
  } catch (e) {
    console.error(`booking-reminders error: ${scheduledErrorKind(e)}`);
  }

  // Event-booking reminders — every 5-minute tick scans due reminders.
  try {
    const result = await processDueEventReminders(env.DB, {
      now: new Date(),
      sender: sendEventBookingNotification,
    });
    if (result.sent + result.failed > 0) {
      console.log(`[event-booking-reminders] sent=${result.sent} failed=${result.failed}`);
    }
  } catch (e) {
    console.error(`event-booking-reminders error: ${scheduledErrorKind(e)}`);
  }

  // Cross-account duplicate detection — disabled.
  // The cron used to materialize duplicates into the tag system but the 1k-subrequest
  // budget can't drain a 1k+ candidate backlog, and a live SELECT against
  // friends.picture_url / display_name / status_message gives the same answer
  // on demand. Replacement: a /api/duplicates endpoint plus a dashboard view
  // (planned alongside the multi-provider UI work). Keeping the service file
  // (apps/worker/src/services/duplicate-detect.ts) and the existing
  // `重複:` tag rows untouched until that replacement lands.
}

export default {
  fetch: app.fetch,
  scheduled,
};
// redeploy trigger
