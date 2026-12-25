// Supabase Edge Function (Free Tier) — FCM HTTP v1 Push Notifications for Zaad
// Required Secret in Edge Functions -> Secrets:
//   FIREBASE_SERVICE_ACCOUNT_JSON = full JSON content of Firebase Service Account key

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes =
    typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    bytes[i] = bin.charCodeAt(i);
  }
  return bytes.buffer;
}

async function getGoogleAccessToken(sa: {
  client_email: string;
  private_key: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    })
  );
  const unsigned = `${header}.${claim}`;

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );

  const sig = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(unsigned)
  );
  const jwt = `${unsigned}.${base64UrlEncode(new Uint8Array(sig))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  const tokenData = await tokenRes.json();
  if (!tokenRes.ok || !tokenData.access_token) {
    throw new Error(`OAuth token error: ${JSON.stringify(tokenData)}`);
  }
  return tokenData.access_token;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const rawSa = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!rawSa) {
      return new Response(
        JSON.stringify({
          ok: false,
          error: "Missing FIREBASE_SERVICE_ACCOUNT_JSON secret",
        }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const sa = JSON.parse(rawSa);
    const projectId = sa.project_id;
    const payload = await req.json();

    const roles: string[] = Array.isArray(payload?.roles)
      ? payload.roles.map((r: unknown) => String(r).trim()).filter(Boolean)
      : ["beneficiary", "proxy"];
    const title = String(payload?.title ?? "Zaad - زاد").trim();
    const body = String(payload?.body ?? "").trim();
    const event = String(payload?.event ?? "alert").trim();

    if (!title && !body) {
      return new Response(
        JSON.stringify({ ok: false, error: "Empty notification" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const accessToken = await getGoogleAccessToken(sa);

    // Map roles to FCM topics (send to 'zaad_all' if all 3 main groups selected)
    const allowed = new Set(["beneficiary", "proxy", "donor", "admin"]);
    const validRoles = roles.filter((r) => allowed.has(r));
    const isEveryone =
      validRoles.includes("beneficiary") &&
      validRoles.includes("proxy") &&
      validRoles.includes("donor");

    const target: Record<string, string> = isEveryone
      ? { topic: "zaad_all" }
      : validRoles.length === 1
      ? { topic: `zaad_${validRoles[0]}` }
      : {
          condition: validRoles
            .map((r) => `'zaad_${r}' in topics`)
            .join(" || "),
        };

    const message = {
      ...target,
      notification: { title, body },
      data: { event, title, body },
      android: {
        priority: "HIGH",
        notification: {
          channel_id: "zad_user_live",
          sound: "default",
          default_vibrate_timings: true,
        },
      },
      apns: {
        headers: {
          "apns-priority": "10",
          "apns-push-type": "alert",
        },
        payload: {
          aps: {
            alert: { title, body },
            sound: "default",
            badge: 1,
          },
        },
      },
    };

    const fcmRes = await fetch(
      `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ message }),
      }
    );

    const data = await fcmRes.json();
    return new Response(JSON.stringify({ ok: fcmRes.ok, fcm: data }), {
      status: fcmRes.ok ? 200 : 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(JSON.stringify({ ok: false, error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
