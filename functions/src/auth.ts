import * as functions from 'firebase-functions/v1';
import * as admin from 'firebase-admin';
import { createHash } from 'crypto';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { REGION, SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, SMTP_FROM } from './config';
import { sendMagicLinkEmail } from './email';

const RATE_LIMIT_COLLECTION = 'function_rate_limits';
const RATE_LIMIT_WINDOW_MS = 15 * 60 * 1000;
const RATE_LIMIT_DOC_RETENTION_MS = 24 * 60 * 60 * 1000;

interface RateLimitTarget {
  kind: 'email' | 'ip';
  value: string;
  limit: number;
}

function rateLimitDocumentId(target: RateLimitTarget): string {
  const hash = createHash('sha256').update(target.value).digest('hex');
  return `${target.kind}_${hash}`;
}

/** Atomically applies per-email and per-IP limits without storing raw PII. */
async function consumeMagicLinkRateLimit(email: string, ip: string | undefined): Promise<boolean> {
  const targets: RateLimitTarget[] = [
    { kind: 'email', value: email, limit: 5 },
    ...(ip ? [{ kind: 'ip' as const, value: ip, limit: 20 }] : []),
  ];
  const refs = targets.map((target) => admin.firestore().collection(RATE_LIMIT_COLLECTION).doc(rateLimitDocumentId(target)));
  const now = Date.now();

  return admin.firestore().runTransaction(async (transaction) => {
    const snapshots = await Promise.all(refs.map((ref) => transaction.get(ref)));
    const updates: Array<{ windowStart: number; count: number }> = [];

    for (let index = 0; index < targets.length; index++) {
      const data = snapshots[index].data() ?? {};
      const oldStart = (data.windowStart as admin.firestore.Timestamp | undefined)?.toMillis();
      const windowActive = oldStart != null && oldStart <= now && now - oldStart < RATE_LIMIT_WINDOW_MS;
      const windowStart = windowActive ? oldStart! : now;
      const count = windowActive ? Number(data.count ?? 0) : 0;
      if (count >= targets[index].limit) return false;
      updates.push({ windowStart, count: count + 1 });
    }

    for (let index = 0; index < targets.length; index++) {
      const { windowStart, count } = updates[index];
      transaction.set(refs[index], {
        windowStart: admin.firestore.Timestamp.fromMillis(windowStart),
        count,
        expiresAt: admin.firestore.Timestamp.fromMillis(windowStart + RATE_LIMIT_WINDOW_MS + RATE_LIMIT_DOC_RETENTION_MS),
      });
    }
    return true;
  });
}

/**
 * HTTPS Callable: Generates a sign-in link and sends it via custom SMTP.
 *
 * Pre-login callable protected by transactional per-email/IP rate limits before
 * it uses the SMTP credentials. App Check enforcement stays disabled until
 * debug tokens are registered and the production rollout is verified.
 */
export const sendCustomMagicLink = functions
  .region(REGION)
  .runWith({
    secrets: [SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, SMTP_FROM],
  })
  .https.onCall(async (data, context) => {
    const email = typeof data?.email === 'string' ? data.email.trim().toLowerCase() : '';

    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      throw new functions.https.HttpsError('invalid-argument', 'A valid email is required.');
    }

    try {
      const allowed = await consumeMagicLinkRateLimit(email, context.rawRequest.ip);
      if (!allowed) {
        throw new functions.https.HttpsError('resource-exhausted', 'Too many sign-in emails. Please wait before trying again.');
      }
    } catch (error) {
      if (error instanceof functions.https.HttpsError) throw error;
      functions.logger.error('sendCustomMagicLink: rate-limit check failed', error);
      throw new functions.https.HttpsError('unavailable', 'Unable to send a sign-in email right now. Please try again shortly.');
    }

    // These settings must match your Firebase project's configuration
    const actionCodeSettings = {
      url: 'https://gutgood-app-9242d.firebaseapp.com/auth-completed',
      handleCodeInApp: true,
      android: {
        packageName: 'com.gutgood.app',
        installApp: true,
        minimumVersion: '1',
      },
      iOS: {
        bundleId: 'com.gutgood.app',
      },
    };

    try {
      const link = await admin.auth().generateSignInWithEmailLink(email, actionCodeSettings);
      await sendMagicLinkEmail(email, link);
      return { success: true };
    } catch (error) {
      functions.logger.error('sendCustomMagicLink: failed', error);
      throw new functions.https.HttpsError('internal', 'Failed to send login link');
    }
  });

/** Removes expired hashed rate-limit records; the records contain no raw email or IP. */
export const cleanupMagicLinkRateLimits = onSchedule(
  { schedule: 'every day 04:00', timeZone: 'Etc/UTC', region: REGION },
  async () => {
    const db = admin.firestore();
    const now = admin.firestore.Timestamp.now();
    let removed = 0;
    while (true) {
      const expired = await db.collection(RATE_LIMIT_COLLECTION)
        .where('expiresAt', '<=', now)
        .orderBy('expiresAt')
        .limit(500)
        .get();
      if (expired.empty) break;

      for (const candidate of expired.docs) {
        await db.runTransaction(async (transaction) => {
          const current = await transaction.get(candidate.ref);
          const expiresAt = current.data()?.expiresAt as admin.firestore.Timestamp | undefined;
          if (current.exists && expiresAt != null && expiresAt.toMillis() <= Date.now()) {
            transaction.delete(candidate.ref);
            removed++;
          }
        });
      }
      if (expired.size < 500) break;
    }
    functions.logger.info(`cleanupMagicLinkRateLimits: removed ${removed} expired record(s)`);
  },
);

/**
 * HTTPS Callable: Deletes the current user's Firebase Auth account using Admin SDK.
 *
 * Bypasses the client-side `requires-recent-login` re-authentication check while
 * ensuring the caller is authenticated. Account deletion automatically triggers
 * `onUserDeleted` in lifecycle.ts to purge Firestore profile and Storage files.
 */
export const deleteAccount = functions
  .region(REGION)
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated to delete account.');
    }

    const uid = context.auth.uid;
    functions.logger.info(`deleteAccount: deleting user ${uid}`);

    try {
      await admin.auth().deleteUser(uid);
      return { success: true };
    } catch (error) {
      functions.logger.error(`deleteAccount: failed for ${uid}`, error);
      throw new functions.https.HttpsError('internal', 'Failed to delete user account.');
    }
  });
