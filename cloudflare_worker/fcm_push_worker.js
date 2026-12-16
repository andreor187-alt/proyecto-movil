/**
 * Cloudflare Worker — Despachador gratuito de Notificaciones Push FCM HTTP v1
 * para FleaMarket Riobamba (no requiere plan Blaze ni Cloud Functions).
 *
 * Despliegue:
 * 1. Crea un Worker gratuito en Cloudflare y pega este código.
 * 2. En Firebase Console -> Configuración del proyecto -> Cuentas de servicio -> Generar nueva clave privada (JSON).
 * 3. Agrega en Cloudflare Worker Secrets:
 *    - FIREBASE_PROJECT_ID = fleamarket-riobamba
 *    - FIREBASE_CLIENT_EMAIL = <client_email del JSON>
 *    - FIREBASE_PRIVATE_KEY = <private_key del JSON>
 * 4. Ejecuta Flutter con:
 *    flutter run --dart-define=FCM_DISPATCH_URL=https://tu-worker.workers.dev
 */

function base64UrlEncode(data) {
  const bytes = typeof data === 'string' ? new TextEncoder().encode(data) : new Uint8Array(data);
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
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

async function getGoogleAccessToken(env) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: env.FIREBASE_CLIENT_EMAIL,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    })
  );
  const signingInput = `${header}.${claim}`;
  const key = await importPrivateKey(env.FIREBASE_PRIVATE_KEY);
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
  return tokenJson.access_token;
}

export default {
  async fetch(request, env) {
    const cors = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Content-Type': 'application/json',
    };
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (request.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), { status: 405, headers: cors });
    }

    try {
      const { token, title, body, payload } = await request.json();
      if (!token || !title) {
        return new Response(JSON.stringify({ error: 'Missing token or title' }), { status: 400, headers: cors });
      }
      const accessToken = await getGoogleAccessToken(env);
      const projectId = env.FIREBASE_PROJECT_ID || 'fleamarket-riobamba';
      const fcmRes = await fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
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
      return new Response(JSON.stringify({ error: String(err) }), { status: 500, headers: cors });
    }
  },
};
