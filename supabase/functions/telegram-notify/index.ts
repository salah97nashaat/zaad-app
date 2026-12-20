// Supabase Edge Function (Free Tier) — TelegramNotifier for Zad Admin Alerts
// Deploy with: supabase functions deploy telegram-notify
// Set secrets:
//   supabase secrets set TELEGRAM_BOT_TOKEN=your_bot_token
//   supabase secrets set TELEGRAM_CHAT_ID=your_admin_chat_id

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";

serve(async (req) => {
  try {
    const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN");
    const chatId = Deno.env.get("TELEGRAM_CHAT_ID");

    if (!botToken || !chatId) {
      return new Response(
        JSON.stringify({ ok: false, error: "Missing Telegram secrets" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    const payload = await req.json();
    const { event = "alert", title = "Zad Alert", message = "" } = payload;

    const text = `🌿 *زاد (Zad) — ${title}*\n` +
      `📌 النوع: \`${event}\`\n` +
      `${message}`;

    const tgRes = await fetch(
      `https://api.telegram.org/bot${botToken}/sendMessage`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          chat_id: chatId,
          text,
          parse_mode: "Markdown",
        }),
      }
    );

    const data = await tgRes.json();
    return new Response(JSON.stringify(data), {
      status: tgRes.ok ? 200 : 500,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ ok: false, error: String(err) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
