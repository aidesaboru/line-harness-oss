const SLACK_API_TIMEOUT_MS = 10_000;

/** Posts a plain-text message with the bot token; throws on HTTP or Slack API errors. */
export async function postSlackMessage(
  token: string,
  channelId: string,
  text: string,
): Promise<void> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), SLACK_API_TIMEOUT_MS);
  try {
    const response = await fetch('https://slack.com/api/chat.postMessage', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: JSON.stringify({ channel: channelId, text }),
      signal: controller.signal,
    });
    if (!response.ok) throw new Error(`slack_http_${response.status}`);
    const body = await response.json() as { ok?: boolean };
    if (body.ok !== true) throw new Error('slack_api_error');
  } finally {
    clearTimeout(timeout);
  }
}
