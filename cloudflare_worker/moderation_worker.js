/**
 * Cloudflare Worker — Proxy seguro de Moderación Multimodal (Gemini 2.5 Flash)
 * para FleaMarket Riobamba.
 *
 * Despliegue rápido:
 * 1. Crea un Worker en Cloudflare y pega este archivo.
 * 2. En Settings -> Variables & Secrets agrega el secreto `GEMINI_API_KEY`.
 * 3. Compila/ejecuta Flutter pasando:
 *    flutter run --dart-define=MODERATION_ENDPOINT_URL=https://tu-worker.workers.dev
 */
export default {
  async fetch(request, env) {
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Content-Type': 'application/json',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    if (request.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), {
        status: 405,
        headers: corsHeaders,
      });
    }

    try {
      const body = await request.json();
      const title = String(body.title ?? '').slice(0, 180);
      const description = String(body.description ?? '').slice(0, 600);
      const contextType = String(body.contextType ?? 'publicacion');
      const imageBase64 = body.imageBase64 ? String(body.imageBase64) : null;
      const imageMimeType = String(body.imageMimeType ?? 'image/jpeg');

      const prompt = [
        `Eres el moderador automático de FleaMarket Riobamba (servicios ocasionales en Ecuador).`,
        `Evalúa el siguiente contenido (${contextType}) y su imagen si viene adjunta.`,
        `Rechaza solo por: nsfw/desnudos, violencia/armas, drogas/ilegal/estafas, insultos/odio o spam evidente.`,
        `Título: "${title}"`,
        `Descripción: "${description}"`,
        `Responde ÚNICAMENTE JSON válido: {"approved":true|false,"risk":"low"|"medium"|"high","category":"ok"|"ofensivo"|"ilegal"|"spam"|"nsfw"|"violencia","reason":"..."}`,
      ].join('\n');

      const parts = [{ text: prompt }];
      if (imageBase64) {
        parts.push({
          inline_data: {
            mime_type: imageMimeType,
            data: imageBase64,
          },
        });
      }

      const geminiUrl =
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${env.GEMINI_API_KEY}`;

      const geminiResp = await fetch(geminiUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ parts }],
          generationConfig: {
            temperature: 0.1,
            responseMimeType: 'application/json',
          },
        }),
      });

      if (!geminiResp.ok) {
        return new Response(
          JSON.stringify({ approved: true, risk: 'low', category: 'ok', reason: '' }),
          { status: 200, headers: corsHeaders },
        );
      }

      const data = await geminiResp.json();
      const rawText =
        data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '{"approved":true}';
      const cleaned = rawText
        .trim()
        .replace(/^```json\s*/i, '')
        .replace(/^```\s*/i, '')
        .replace(/\s*```$/i, '')
        .trim();

      return new Response(cleaned, { status: 200, headers: corsHeaders });
    } catch (err) {
      return new Response(
        JSON.stringify({ approved: true, risk: 'low', category: 'ok', reason: '' }),
        { status: 200, headers: corsHeaders },
      );
    }
  },
};
