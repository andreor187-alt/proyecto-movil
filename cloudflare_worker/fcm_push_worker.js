/**
 * Cloudflare Worker — Despachador gratuito de Notificaciones Push FCM HTTP v1
 * para FleaMarket Riobamba (funciona incluso con la app Android 100 % cerrada).
 *
 * Secreto recomendado en Cloudflare Dashboard -> Runtime variables and secrets:
 * - FIREBASE_SERVICE_ACCOUNT_JSON (el JSON completo de cuenta de servicio de Firebase)
 *   (También soporta los 3 secretos individuales FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL, FIREBASE_PRIVATE_KEY).
 */

function base64UrlEncode(data) {
  const bytes = typeof data === 'string' ? new TextEncoder().encode(data) : new Uint8Array(data);
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function resolveServiceAccount(env) {
  if (env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    const sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
    return {
      projectId: sa.project_id || env.FIREBASE_PROJECT_ID || 'fleamarket-riobamba',
      clientEmail: sa.client_email,
      privateKey: sa.private_key,
    };
  }
  if (env.FIREBASE_CLIENT_EMAIL && env.FIREBASE_PRIVATE_KEY) {
    return {
      projectId: env.FIREBASE_PROJECT_ID || 'fleamarket-riobamba',
      clientEmail: env.FIREBASE_CLIENT_EMAIL,
      privateKey: env.FIREBASE_PRIVATE_KEY,
    };
  }
  return null;
}

async function importPrivateKey(pem) {
  const cleaned = pem
    .replace(/\\n/g, '\n')
    .replace('-----BEGIN PRIVATE KEY-----', '')
    .replace('-----END PRIVATE KEY-----', '')
    .replace(/\s+/g, '');
  const binary = atob(cleaned);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return crypto.subtle.importKey(
    'pkcs8',
    bytes.buffer,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );
}

async function getGoogleAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.clientEmail,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    })
  );
  const signingInput = `${header}.${claim}`;
  const key = await importPrivateKey(sa.privateKey);
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(signingInput)
  );
  const jwt = `${signingInput}.${base64UrlEncode(signature)}`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  });
  const tokenJson = await tokenRes.json();
  if (!tokenJson.access_token) {
    throw new Error('OAuth error: ' + JSON.stringify(tokenJson));
  }
  return tokenJson.access_token;
}

export default {
  async fetch(request, env) {
    const cors = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Content-Type': 'application/json; charset=utf-8',
    };
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });

    if (request.method === 'GET') {
      let configured = false;
      try {
        configured = Boolean(resolveServiceAccount(env));
      } catch (_) {}
      return new Response(
        JSON.stringify({
          service: 'FleaMarket Riobamba — FCM Push Dispatcher',
          status: 'ok',
          configured,
        }),
        { status: 200, headers: cors }
      );
    }

    if (request.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), { status: 405, headers: cors });
    }

    try {
      const sa = resolveServiceAccount(env);
      if (!sa) {
        return new Response(
          JSON.stringify({ error: 'FIREBASE_SERVICE_ACCOUNT_JSON no configurado en Cloudflare.' }),
          { status: 500, headers: cors }
        );
      }

      const { token, title, body, payload } = await request.json();
      if (!token || !title) {
        return new Response(JSON.stringify({ error: 'Missing token or title' }), { status: 400, headers: cors });
      }

      const accessToken = await getGoogleAccessToken(sa);
      const fcmRes = await fetch(
        `https://fcm.googleapis.com/v1/projects/${sa.projectId}/messages:send`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${accessToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            message: {
              token,
              notification: { title, body: body || '' },
              data: { title, body: body || '', payload: payload || '' },
              android: {
                priority: 'HIGH',
                notification: {
                  channel_id: 'fleamarket_alerts_channel',
                  sound: 'default',
                },
              },
            },
          }),
        }
      );
      const data = await fcmRes.json();
      return new Response(JSON.stringify({ ok: fcmRes.ok, data }), {
        status: fcmRes.status,
        headers: cors,
      });
    } catch (err) {
      console.error(JSON.stringify({ event: 'fcm_dispatch_error', message: String(err) }));
      return new Response(JSON.stringify({ error: String(err) }), { status: 500, headers: cors });
    }
  },
};
