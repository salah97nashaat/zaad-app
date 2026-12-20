// Supabase Edge Function (Free Tier) — TelegramNotifier for Zaad Admin Alerts
// Set in Edge Functions -> Secrets:
//   TELEGRAM_BOT_TOKEN = your BotFather token
//   TELEGRAM_CHAT_ID   = your Telegram user or group ID

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function escapeHtml(input: string): string {
  return String(input ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN");
    const chatId = Deno.env.get("TELEGRAM_CHAT_ID");

    if (!botToken || !chatId) {
      return new Response(
        JSON.stringify({ ok: false, error: "Missing Telegram secrets" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const payload = await req.json();
    const event = escapeHtml(payload?.event ?? "alert");
    const title = escapeHtml(payload?.title ?? "Zaad Alert");
    const message = escapeHtml(payload?.message ?? "");

    const text =
      `🌿 <b>Zaad (زاد) — ${title}</b>\n` +
      `📌 <code>${event}</code>\n\n` +
      `${message}`;

    const tgRes = await fetch(
      `https://api.telegram.org/bot${botToken}/sendMessage`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          chat_id: chatId,
          text,
          parse_mode: "HTML",
        }),
      }
    );

    const data = await tgRes.json();
    return new Response(JSON.stringify(data), {
      status: tgRes.ok ? 200 : 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ ok: false, error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
