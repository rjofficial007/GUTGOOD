/**
 * aiProxy — the ONLY path between the app and OpenAI.
 *
 * PRD compliance (§3d):
 *   - The OpenAI API key lives exclusively in Cloud Secret Manager.
 *   - Devices never see it (the old Remote-Config-based key delivery is removed).
 *
 * Also owns:
 *   - Auth (Firebase ID token required).
 *   - Server-side free-tier enforcement (429 -> client shows paywall).
 *   - SSE streaming (ChatGPT-style token-by-token rendering).
 *
 * Protocol (all requests are POST + JSON):
 *   {
 *     mode: 'stream' | 'stream-json' | 'json' | 'plain',
 *     systemInstruction?: string,
 *     messages?: [{ role: 'user'|'assistant', content: string }],
 *     userText?: string,             // the current user turn
 *     images?: string[],             // base64 JPEG, <= 4
 *     prompt?: string,               // used by json/plain one-shot modes
 *     model?: string,
 *     usageType?: 'chat' | 'scan' | 'system',
 *     idempotencyKey?: string
 *   }
 *
 * Stream responses are `text/event-stream` with frames:
 *   data: {"d":"delta"}\n\n  ...      data: [DONE]\n\n
 * Fatal errors are reported as the last frame: data: {"error":"..."}\n\n
 * If the provider reaches its maximum completion-token capacity, a meta frame
 * reports that the output ended early.
 * J-4: every response also echoes `promptVersion` (as sent) and the serving
 * `model` in the same meta frame / JSON body, for artifact stamping (§17).

 */
import * as functions from 'firebase-functions/v1';
import * as admin from 'firebase-admin';
import { createHash } from 'crypto';
import {
  MAX_IMAGE_BASE64_CHARS,
  MAX_IMAGES_PER_REQUEST,
  MAX_OUTPUT_TOKENS,
  OPENAI_API_KEY,
  OPENAI_CHAT_URL,
  REGION,
  resolveModel,
  UsageType,
} from './config';
import { checkAndConsume, isPremiumUser, recordTokens, refund } from './usage';
import { AiProfileFields, buildAiProfileBlock, mergeProfileIntoSystem } from './profile_context';

interface HistoryMessage {
  role: 'user' | 'assistant';
  content: string;
}

/** Token counts reported by OpenAI (final stream chunk when include_usage is set). */
interface TokenUsage {
  prompt_tokens?: number;
  completion_tokens?: number;
}

interface ProxyRequest {
  mode?: string;
  systemInstruction?: string;
  messages?: HistoryMessage[];
  userText?: string;
  images?: string[];
  prompt?: string;
  model?: string;
  usageType?: string;
  idempotencyKey?: string;
  timezoneOffset?: number;
  intent?: string;
  promptVersion?: number;
  maxTokens?: number;
}

function setCors(res: functions.Response): void {
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Headers', 'Authorization, Content-Type, Idempotency-Key');
  res.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
}

function fail(res: functions.Response, status: number, error: string, extra: Record<string, unknown> = {}): void {
  res.status(status).json({ error, ...extra });
}

type OpenAIMessage =
  | { role: 'system' | 'assistant'; content: string }
  | { role: 'user'; content: string | Array<Record<string, unknown>> };

let hasHandledAiProxyRequest = false;

interface AiResponseCacheEntry {
  content: string;
  expiresAt: number;
  model: string;
  promptVersion: number | null;
}

const aiResponseCache = new Map<string, AiResponseCacheEntry>();
const AI_RESPONSE_CACHE_TTL_MS = 15 * 60 * 1000;
const AI_RESPONSE_CACHE_MAX_ENTRIES = 50;
const AI_RESPONSE_CACHE_MAX_CHARS = 64 * 1024;

function responseCacheKey(
  uid: string,
  mode: string,
  usageType: UsageType,
  servedModel: string,
  body: ProxyRequest,
  systemInstruction: string,
  images: string[],
  maxOutputTokens: number,
): string {
  const imageHashes = images.map((image) => createHash('sha256').update(image).digest('hex'));
  const isVisionOrJson = mode === 'json' || mode === 'stream-json' || images.length > 0;
  const effectiveTemperature = isVisionOrJson ? 0.0 : 0.1;
  const material = JSON.stringify({
    uid,
    mode,
    usageType,
    servedModel,
    systemInstruction,
    messages: Array.isArray(body.messages) ? body.messages : [],
    userText: body.userText ?? body.prompt ?? '',
    imageHashes,
    intent: body.intent ?? null,
    promptVersion: body.promptVersion ?? null,
    maxOutputTokens,
    temperature: effectiveTemperature,
    seed: isVisionOrJson ? 42 : null,
  });
  return createHash('sha256').update(material).digest('hex');
}

function pruneAiResponseCache(now: number): void {
  for (const [key, entry] of aiResponseCache) {
    if (entry.expiresAt <= now) aiResponseCache.delete(key);
  }
  while (aiResponseCache.size > AI_RESPONSE_CACHE_MAX_ENTRIES) {
    const oldestKey = aiResponseCache.keys().next().value;
    if (oldestKey === undefined) break;
    aiResponseCache.delete(oldestKey);
  }
}

function findCachedAiResponse(key: string, now: number): AiResponseCacheEntry | null {
  pruneAiResponseCache(now);
  const entry = aiResponseCache.get(key);
  if (!entry || entry.expiresAt <= now) return null;
  aiResponseCache.delete(key);
  aiResponseCache.set(key, entry);
  return entry;
}

function buildOpenAIMessages(body: ProxyRequest, systemInstruction: string): OpenAIMessage[] {
  const messages: OpenAIMessage[] = [];
  const rawSystem = systemInstruction;
  if (rawSystem) messages.push({ role: 'system', content: rawSystem });

  const history = Array.isArray(body.messages) ? body.messages : [];
  for (const m of history) {
    if (!m || typeof m.content !== 'string' || m.content.length === 0) continue;
    if (m.role === 'user') messages.push({ role: 'user', content: m.content });
    else messages.push({ role: 'assistant', content: m.content });
  }

  const userText = body.userText ?? body.prompt ?? '';
  const images = Array.isArray(body.images) ? body.images.slice(0, MAX_IMAGES_PER_REQUEST) : [];

  if (userText || images.length > 0) {
    if (images.length > 0) {
      const parts: Array<Record<string, unknown>> = [];
      if (userText) parts.push({ type: 'text', text: userText });
      for (const b64 of images) {
        if (typeof b64 !== 'string' || b64.length === 0 || b64.length > MAX_IMAGE_BASE64_CHARS) continue;
        parts.push({ type: 'image_url', image_url: { url: `data:image/jpeg;base64,${b64}` } });
      }
      messages.push({ role: 'user', content: parts });
    } else {
      messages.push({ role: 'user', content: userText });
    }
  }

  return messages;
}

async function authenticate(req: functions.Request): Promise<{ uid: string; isAnonymous: boolean } | null> {
  const header = (req.headers.authorization ?? '') as string;
  if (!header.startsWith('Bearer ')) return null;
  try {
    const decoded = await admin.auth().verifyIdToken(header.slice(7));
    const isAnonymous = (decoded.firebase as { sign_in_provider?: string } | undefined)?.sign_in_provider === 'anonymous';
    return { uid: decoded.uid, isAnonymous };
  } catch {
    return null;
  }
}

/**
 * Loads the caller's profile so EVERY aiProxy response can be personalized,
 * regardless of which prompt builder the client used. A missing document uses
 * safe defaults. A read error fails the request so user-specific preferences
 * are never silently skipped.
 */
async function loadUserProfile(uid: string): Promise<AiProfileFields | null> {
  const doc = await admin.firestore().collection('user_profiles').doc(uid).get();
  if (!doc.exists) return null;
  return doc.data() as AiProfileFields;
}

export const aiProxy = functions
  .region(REGION)
  .runWith({
    timeoutSeconds: 300,
    memory: '512MB',
    secrets: [OPENAI_API_KEY],
  })
  .https.onRequest(async (req, res) => {
    setCors(res);
    if (req.method === 'OPTIONS') {
      res.status(204).end();
      return;
    }
    if (req.method !== 'POST') {
      fail(res, 405, 'method_not_allowed');
      return;
    }

    const requestStartedAt = Date.now();
    const coldStart = !hasHandledAiProxyRequest;
    hasHandledAiProxyRequest = true;
    const authStartedAt = Date.now();
    const auth = await authenticate(req);
    const authMs = Date.now() - authStartedAt;
    if (!auth) {
      fail(res, 401, 'unauthenticated', { message: 'A valid Firebase ID token is required.' });
      return;
    }

    const body = (req.body ?? {}) as ProxyRequest;
    const mode = body.mode ?? 'stream';
    if (!['stream', 'json', 'plain', 'stream-json'].includes(mode)) {
      fail(res, 400, 'invalid_argument', { message: `Unsupported mode '${mode}'.` });
      return;
    }

    const images = Array.isArray(body.images) ? body.images : [];
    const usageType = (body.usageType ?? (images.length > 0 ? 'scan' : 'chat')).toString();
    // Accepted risk R2 (docs/ACCEPTED_RISKS.md): the offset is client-supplied
    // and intentionally NOT range-validated. An extreme offset mints a fresh
    // daily_usage doc (zero counter) — daily limits are refillable by design
    // choice; clamp to ±840 here and in usage.ts if this is ever revisited.
    const timezoneOffset = Number(body.timezoneOffset ?? 0);

    // Whitelist usageType and reject unknown.
    if (!['chat', 'scan', 'system'].includes(usageType)) {
      fail(res, 400, 'invalid_argument', { message: `Unsupported usageType '${usageType}'.` });
      return;
    }
    const meteredType = usageType as UsageType;
    const giveCreditBack = () => refund(auth!.uid, auth!.isAnonymous, meteredType, body.idempotencyKey, timezoneOffset);

    // Reject unusable payloads BEFORE consuming a credit: an oversized image
    // used to be skipped silently (leaving the model with no image at all)
    // after the user had already been charged for the scan.
    if (images.length > MAX_IMAGES_PER_REQUEST) {
      fail(res, 400, 'invalid_argument', {
        message: `Too many images (${images.length}); the limit is ${MAX_IMAGES_PER_REQUEST}.`,
      });
      return;
    }
    for (const [index, b64] of images.entries()) {
      if (typeof b64 !== 'string' || b64.length === 0) {
        fail(res, 400, 'invalid_argument', { message: `Image ${index} is empty.` });
        return;
      }
      if (b64.length > MAX_IMAGE_BASE64_CHARS) {
        fail(res, 413, 'image_too_large', {
          message: `Image ${index} is ${b64.length} base64 chars; the limit is ${MAX_IMAGE_BASE64_CHARS}. Compress it on-device before sending.`,
        });
        return;
      }
    }

    // Server-side free-tier enforcement (idempotent on retries).
    // Metering includes 'system' usage.
    let usageCheckMs = 0;
    const usageCheckStartedAt = Date.now();
    try {
      const usage = await checkAndConsume(
        auth.uid,
        auth.isAnonymous,
        meteredType,
        body.idempotencyKey,
        timezoneOffset,
      );
      usageCheckMs = Date.now() - usageCheckStartedAt;
      if (!usage.allowed) {
        if (usage.reason === 'profile_missing') {
          fail(res, 409, 'profile_not_initialized', { message: 'Your account profile is not ready. Please retry shortly.' });
          return;
        }
        fail(res, 429, 'quota_exceeded', {
          type: usageType,
          limit: usage.limit,
          reason: usage.reason,
          message: 'Daily free limit reached.',
        });
        return;
      }
    } catch (e) {
      usageCheckMs = Date.now() - usageCheckStartedAt;
      // Fail closed (503) on usage check errors unless user is premium.
      const premium = await isPremiumUser(auth.uid).catch(() => false);
      if (premium) {
        functions.logger.warn('usage check failed for premium user; failing open', e);
      } else {
        functions.logger.error('usage check failed; failing closed', e);
        fail(res, 503, 'service_unavailable', { message: 'Usage check failed. Please retry.' });
        return;
      }
    }

    // Personalize EVERY AI response: the server injects the caller's profile
    // into the system instruction, so chat, scan, vision, swap, and Insights
    // prompts all receive consistent user context — even when the client
    // prompt builder did not include it. A client-provided personalization
    // block is replaced with this authoritative, up-to-date copy. If the
    // profile cannot be read, fail and refund rather than silently sending an
    // unpersonalized request. A missing profile still receives safe defaults.
    let profileBlock: string;
    try {
      profileBlock = buildAiProfileBlock(await loadUserProfile(auth.uid));
    } catch (e) {
      functions.logger.error('aiProxy: refusing AI request because profile preferences are unavailable', e);
      await giveCreditBack();
      fail(res, 503, 'service_unavailable', {
        message: 'Your profile preferences could not be loaded. Please retry shortly.',
      });
      return;
    }
    const mergedSystemInstruction = mergeProfileIntoSystem(body.systemInstruction ?? '', profileBlock);
    const messages = buildOpenAIMessages(body, mergedSystemInstruction);
    if (messages.length === 0) {
      fail(res, 400, 'invalid_argument', { message: 'Empty message payload.' });
      return;
    }

    const streaming = mode === 'stream' || mode === 'stream-json';

    // J-4: hoisted so the echo below reports the model that actually served
    // (the allowlist may substitute the client's request).
    const servedModel = resolveModel(body.model);
    const requestedMaxTokens = Number.isInteger(body.maxTokens) && (body.maxTokens ?? 0) > 0
      ? Math.min(body.maxTokens!, MAX_OUTPUT_TOKENS)
      : MAX_OUTPUT_TOKENS;
    const cacheKey = streaming
      ? responseCacheKey(auth.uid, mode, meteredType, servedModel, body, mergedSystemInstruction, images, requestedMaxTokens)
      : null;
    if (cacheKey != null) {
      const cached = findCachedAiResponse(cacheKey, Date.now());
      if (cached != null) {
        res.status(200);
        res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
        res.setHeader('Cache-Control', 'no-cache, no-transform');
        res.setHeader('Connection', 'keep-alive');
        res.flushHeaders();
        const sendCached = (obj: Record<string, unknown>) => {
          res.write(`data: ${JSON.stringify(obj)}\n\n`);
        };
        sendCached({
          promptVersion: cached.promptVersion,
          model: cached.model,
          cacheHit: true,
        });
        sendCached({ d: cached.content });
        res.write('data: [DONE]\n\n');
        res.end();
        functions.logger.info('AI response cache hit', {
          uid: auth.uid,
          model: cached.model,
          usageType,
          cacheHit: true,
          totalMs: Date.now() - requestStartedAt,
        });
        return;
      }
    }

    const isVisionOrJson = mode === 'json' || mode === 'stream-json' || images.length > 0;
    const effectiveTemperature = isVisionOrJson ? 0.0 : 0.1;

    const payload: Record<string, unknown> = {
      // Allowlisted: the client's model (Remote Config) can no longer select an
      // expensive model by accident or by tampering.
      model: servedModel,
      messages,
      stream: streaming,
      // No per-intent budget: replies are never cut short (see config.ts).
      max_tokens: requestedMaxTokens,
      temperature: effectiveTemperature,
      ...(isVisionOrJson ? { seed: 42 } : {}),
      // Lets OpenAI flag abusive per-end-user traffic patterns.
      user: auth.uid,
    };
    if (mode === 'json' || mode === 'stream-json') {
      payload.response_format = { type: 'json_object' };
    }
    if (streaming) {
      // Without this the stream never reports token counts, so per-user cost is
      // invisible. The usage object arrives on the final chunk.
      payload.stream_options = { include_usage: true };
    }

    let upstream: globalThis.Response;
    const upstreamStartedAt = Date.now();
    let upstreamHeadersMs = 0;
    try {
      upstream = await fetch(OPENAI_CHAT_URL, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${OPENAI_API_KEY.value()}`,
        },
        body: JSON.stringify(payload),
      });
      upstreamHeadersMs = Date.now() - upstreamStartedAt;
    } catch (e) {
      functions.logger.error('OpenAI network error', e);
      await giveCreditBack();
      fail(res, 502, 'upstream_unreachable', { message: 'Could not reach the AI service. Please retry.' });
      return;
    }

    if (!upstream.ok) {
      const text = await upstream.text().catch(() => '');
      functions.logger.error(`OpenAI ${upstream.status}: ${text.slice(0, 500)}`);
      await giveCreditBack();
      fail(res, upstream.status === 429 ? 503 : 502, 'upstream_error', {
        message: 'The AI service returned an error. Please retry.',
      });
      return;
    }

    if (mode === 'json' || mode === 'plain') {
      try {
        const json = (await upstream.json()) as {
          choices?: Array<{ message?: { content?: string }; finish_reason?: string }>;
          usage?: { prompt_tokens?: number; completion_tokens?: number };
        };
        const text = json.choices?.[0]?.message?.content ?? '';
        const outputTruncated = json.choices?.[0]?.finish_reason === 'length';
        if (!text) {
          functions.logger.error('OpenAI returned empty content');
          await giveCreditBack();
          fail(res, 502, 'upstream_error', { message: 'The AI service returned an empty response.' });
          return;
        }
        await recordTokens(
          auth.uid,
          timezoneOffset,
          json.usage?.prompt_tokens ?? 0,
          json.usage?.completion_tokens ?? 0,
        );
        // J-4: echo the builder's prompt version + serving model so writers
        // can stamp the artifact (§17).
        res.status(200).json({
          text,
          promptVersion: body.promptVersion ?? null,
          model: servedModel,
          ...(outputTruncated ? { truncated: true, truncation: 'output' } : {}),
        });
      } catch (e) {
        functions.logger.error('Failed to parse OpenAI response', e);
        await giveCreditBack();
        fail(res, 502, 'upstream_error', { message: 'Malformed AI response.' });
      }
      return;
    }

    // SSE streaming path.
    res.status(200);
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    res.flushHeaders();

    const send = (obj: Record<string, unknown>) => {
      res.write(`data: ${JSON.stringify(obj)}\n\n`);
    };

    // Declared outside the try so the catch block can tell whether anything
    // was actually delivered before the stream broke.
    let sawContent = false;
    let firstContentLogged = false;
    let firstContentMs: number | null = null;
    let streamedContent = '';
    // Holder object: TypeScript can't see assignments made inside the SSE
    // callback, so a plain `let` would be narrowed to `null` at the read site.
    const usageBox: { value: TokenUsage | null } = { value: null };
    // The model can still end at its provider-defined completion-token ceiling.
    const outputCut: { value: boolean } = { value: false };

    try {
      const reader = (upstream.body as unknown as ReadableStream<Uint8Array>).getReader();
      const decoder = new TextDecoder();
      let buffer = '';

      // Aggregated SSE line parser for the upstream OpenAI stream.
      const processLine = (line: string): { done: boolean } => {
        const trimmed = line.trim();
        if (!trimmed.startsWith('data:')) return { done: false };
        const data = trimmed.slice(5).trim();
        if (data === '[DONE]') return { done: true };
        try {
          const event = JSON.parse(data) as {
            choices?: Array<{ delta?: { content?: string }; finish_reason?: string }>;
            usage?: { prompt_tokens?: number; completion_tokens?: number };
          };
          if (event.choices?.[0]?.finish_reason === 'length') outputCut.value = true;
          if (event.usage) usageBox.value = event.usage;
          const delta = event.choices?.[0]?.delta?.content ?? '';
          if (delta) {
            sawContent = true;
            streamedContent += delta;
            if (!firstContentLogged) {
              firstContentLogged = true;
              firstContentMs = Date.now() - requestStartedAt;
              functions.logger.info('AI stream first content timing', {
                model: servedModel,
                usageType,
                coldStart,
                authMs,
                usageCheckMs,
                upstreamHeadersMs,
                firstContentMs,
                systemInstructionChars: mergedSystemInstruction.length,
                userTextChars: (body.userText ?? body.prompt ?? '').length,
                imageBase64Chars: images.reduce((total, image) => total + image.length, 0),
                imageCount: images.length,
              });
            }
            send({ d: delta });
          }
        } catch {
          // Partial JSON chunks are re-buffered; ignore incomplete lines.
        }
        return { done: false };
      };

      let upstreamDone = false;
      while (!upstreamDone) {
        const { done, value } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });

        let newlineIndex: number;
        while ((newlineIndex = buffer.indexOf('\n')) !== -1) {
          const line = buffer.slice(0, newlineIndex);
          buffer = buffer.slice(newlineIndex + 1);
          if (processLine(line).done) {
            upstreamDone = true;
            break;
          }
        }
      }

      // Flush any trailing buffered line.
      if (!upstreamDone && buffer.length > 0) {
        upstreamDone = processLine(buffer).done;
      }
      // A clean TCP EOF is not proof that the model completed its answer.
      // Do not send our own [DONE] for an upstream stream that omitted it;
      // the client must treat this as a failed turn instead of finalizing a
      // partial answer as if it were complete.
      if (!upstreamDone) {
        throw new Error('Upstream AI stream ended before [DONE].');
      }

      if (!sawContent) {
        // Nothing was delivered — don't make the user pay for it.
        await giveCreditBack();
        send({ error: 'The AI service returned an empty response. Please retry.' });
      } else if (usageBox.value) {
        await recordTokens(auth.uid, timezoneOffset, usageBox.value.prompt_tokens ?? 0, usageBox.value.completion_tokens ?? 0);
      }
      if (
        cacheKey != null &&
        sawContent &&
        !outputCut.value &&
        streamedContent.length <= AI_RESPONSE_CACHE_MAX_CHARS
      ) {
        aiResponseCache.set(cacheKey, {
          content: streamedContent,
          expiresAt: Date.now() + AI_RESPONSE_CACHE_TTL_MS,
          model: servedModel,
          promptVersion: body.promptVersion ?? null,
        });
        pruneAiResponseCache(Date.now());
      }
      functions.logger.info('AI stream completion timing', {
        model: servedModel,
        usageType,
        coldStart,
        authMs,
        usageCheckMs,
        upstreamHeadersMs,
        firstContentMs,
        totalMs: Date.now() - requestStartedAt,
        promptTokens: usageBox.value?.prompt_tokens ?? null,
        completionTokens: usageBox.value?.completion_tokens ?? null,
      });
      // J-4: version echo on every response.
      const meta: Record<string, unknown> = { promptVersion: body.promptVersion ?? null, model: servedModel };
      if (outputCut.value) {
        meta['truncated'] = true;
        meta['truncation'] = 'output';
      }
      send(meta);
      res.write('data: [DONE]\n\n');
      res.end();
    } catch (e) {
      functions.logger.error('Streaming failure', e);
      if (!sawContent) await giveCreditBack();
      send({ error: 'The connection to the AI service dropped. Please retry.' });
      res.end();
    }
  });
