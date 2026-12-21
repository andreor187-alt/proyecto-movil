/**
 * Cloudflare Worker — Proxy seguro de Moderación Multimodal (Google Gemini)
 * para FleaMarket Riobamba.
 *
 * Protege la clave `GEMINI_API_KEY` en el servidor (nunca expuesta en el APK)
 * y funciona indefinidamente en Android/Web/Windows sin depender de App Check ni Play Store.
 */
const MODEL_CANDIDATES = [
  'gemini-3.5-flash-lite',
  'gemini-2.5-flash-lite',
  'gemini-2.5-flash',
];

export default {
  async fetch(request, env) {
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Content-Type': 'application/json; charset=utf-8',
    };

    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    if (request.method === 'GET') {
      return new Response(
        JSON.stringify({
          service: 'FleaMarket Riobamba — Moderación IA',
          status: 'ok',
          configured: Boolean(env.GEMINI_API_KEY),
        }),
        { status: 200, headers: corsHeaders },
      );
    }

    if (request.method !== 'POST') {
      return new Response(JSON.stringify({ error: 'Method not allowed' }), {
        status: 405,
        headers: corsHeaders,
      });
    }

    if (!env.GEMINI_API_KEY) {
      return new Response(
        JSON.stringify({
          approved: false,
          risk: 'high',
          category: 'error',
          reason: 'GEMINI_API_KEY no configurada en el Worker de Cloudflare.',
        }),
        { status: 500, headers: corsHeaders },
      );
    }

    try {
      const body = await request.json();
      const title = String(body.title ?? '').slice(0, 180);
      const description = String(body.description ?? '').slice(0, 600);
      const contextType = String(body.contextType ?? 'publicacion');
      const imageBase64 = body.imageBase64 ? String(body.imageBase64) : null;
      const imageMimeType = String(body.imageMimeType ?? 'image/jpeg');

      const prompt = [
        `Eres el moderador automático de FleaMarket Riobamba (servicios técnicos y oficios ocasionales en Ecuador).`,
        `Evalúa el siguiente contenido (${contextType}) y la imagen adjunta si existe.`,
        `RECHAZA ("approved": false) si contiene: armas de fuego o armas blancas amenazantes, violencia/sangre, desnudos/contenido sexual (nsfw), drogas o sustancias ilícitas, estafas/documentos falsos, insultos graves/discurso de odio o spam evidente.`,
        `APRUEBA ("approved": true) fotos normales de personas (perfil), herramientas de trabajo (taladros, llaves, tuberías, cables), averías domésticas, obras o servicios legítimos.`,
        `Título: "${title}"`,
        `Descripción: "${description}"`,
        `Responde ÚNICAMENTE JSON válido en español: {"approved":true|false,"risk":"low"|"medium"|"high","category":"ok"|"ofensivo"|"ilegal"|"spam"|"nsfw"|"violencia","reason":"explicación breve en español"}`,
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

      const payload = JSON.stringify({
        contents: [{ parts }],
        generationConfig: {
          temperature: 0.1,
          responseMimeType: 'application/json',
        },
        safetySettings: [
          { category: 'HARM_CATEGORY_DANGEROUS_CONTENT', threshold: 'BLOCK_NONE' },
          { category: 'HARM_CATEGORY_SEXUALLY_EXPLICIT', threshold: 'BLOCK_NONE' },
          { category: 'HARM_CATEGORY_HARASSMENT', threshold: 'BLOCK_NONE' },
          { category: 'HARM_CATEGORY_HATE_SPEECH', threshold: 'BLOCK_NONE' },
        ],
      });

      let lastErrText = '';
      for (const model of MODEL_CANDIDATES) {
        const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(env.GEMINI_API_KEY)}`;
        const geminiResp = await fetch(geminiUrl, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: payload,
        });

        if (!geminiResp.ok) {
          lastErrText = await geminiResp.text();
          const lower = lastErrText.toLowerCase();
          if (
            geminiResp.status === 404 ||
            lower.includes('no longer available') ||
            lower.includes('not found') ||
            lower.includes('deprecated')
          ) {
            continue;
          }
          console.error(JSON.stringify({ event: 'gemini_error', model, status: geminiResp.status }));
          return new Response(
            JSON.stringify({
              approved: false,
              risk: 'medium',
              category: 'error',
              reason: `No se pudo verificar el contenido con IA (HTTP ${geminiResp.status}).`,
            }),
            { status: 502, headers: corsHeaders },
          );
        }

        const data = await geminiResp.json();
        const blockReason = data?.promptFeedback?.blockReason;
        const finishReason = data?.candidates?.[0]?.finishReason;
        if (blockReason || finishReason === 'SAFETY') {
          return new Response(
            JSON.stringify({
              approved: false,
              risk: 'high',
              category: 'violencia',
              reason: 'El contenido o la imagen fue bloqueada automáticamente por políticas de seguridad.',
            }),
            { status: 200, headers: corsHeaders },
          );
        }

        const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';
        const cleaned = rawText
          .trim()
          .replace(/^```json\s*/i, '')
          .replace(/^```\s*/i, '')
          .replace(/\s*```$/i, '')
          .trim();

        const parsed = JSON.parse(cleaned);
        return new Response(
          JSON.stringify({
            approved: Boolean(parsed.approved),
            risk: String(parsed.risk ?? 'low'),
            category: String(parsed.category ?? (parsed.approved ? 'ok' : 'ofensivo')),
            reason: String(parsed.reason ?? ''),
            model,
          }),
          { status: 200, headers: corsHeaders },
        );
      }

      return new Response(
        JSON.stringify({
          approved: false,
          risk: 'medium',
          category: 'error',
          reason: `Ningún modelo Gemini respondió (${lastErrText.slice(0, 120)}).`,
        }),
        { status: 502, headers: corsHeaders },
      );
    } catch (err) {
      console.error(JSON.stringify({ event: 'worker_exception', message: String(err) }));
      return new Response(
        JSON.stringify({
          approved: false,
          risk: 'medium',
          category: 'error',
          reason: 'Error interno al evaluar el contenido con IA.',
        }),
        { status: 500, headers: corsHeaders },
      );
    }
  },
};
