/**
 * background triggers for proactive health insights.
 *
 * onScanCreated: watches user scans for repeated food-choice patterns.
 * Also maintains history counters (see counters.ts), as do onScanDeleted,
 * onJournalEntryCreated, and onJournalEntryDeleted.
 */
import * as functions from 'firebase-functions/v1';
import * as admin from 'firebase-admin';
import { REGION } from './config';
import { calculateStreakUpdate, getLocalDate } from './usage';
import { onScanWrite, onScanRemoved, onJournalWrite, onJournalRemoved } from './counters';

function eventTimestamp(value: string): admin.firestore.Timestamp {
  const milliseconds = Date.parse(value);
  if (!Number.isFinite(milliseconds)) throw new Error(`Invalid Firestore event timestamp: ${value}`);
  const seconds = Math.floor(milliseconds / 1000);
  const fraction = value.match(/\.(\d+)/)?.[1] ?? '';
  const nanoseconds = Number(fraction.padEnd(9, '0').slice(0, 9));
  return new admin.firestore.Timestamp(seconds, nanoseconds);
}

function activityTimezoneOffset(data: admin.firestore.DocumentData): number | undefined {
  const offset = data.timezoneOffset;
  return typeof offset === 'number' && Number.isFinite(offset) ? offset : undefined;
}

/**
 * Shared helper to update user streak based on activity time.
 */
async function handleActivityStreak(uid: string, docTime: any, docOffset?: number) {
  const db = admin.firestore();
  const userRef = db.doc(`user_profiles/${uid}`);

  try {
    await db.runTransaction(async (tx) => {
      const userSnap = await tx.get(userRef);
      if (!userSnap.exists) return;

      const userData = userSnap.data() || {};

      // 🟢 Fix: Prioritize timezoneOffset from the document, fallback to User Profile.
      // If neither exists (brand new user), skip the update to prevent UTC-based
      // double-counting races with aiProxy.
      const offset = docOffset ?? (userData.timezoneOffset !== undefined ? Number(userData.timezoneOffset) : null);

      if (offset === null) {
        functions.logger.warn(`Skipping streak update for ${uid}: No timezoneOffset available yet.`);
        return;
      }

      const today = getLocalDate(docTime || new Date(), offset);

      const update = calculateStreakUpdate(userData, today);
      if (update) {
        functions.logger.info(`Streak update for ${uid}: ${update.streak} (date: ${today}, offset: ${offset})`);
        tx.set(userRef, update, { merge: true });
      }
    });
  } catch (e) {
    functions.logger.error(`Failed to update streak for ${uid}`, e);
  }
}

export const onScanCreated = functions
  .region(REGION)
  .runWith({ failurePolicy: true })
  .firestore.document('user_profiles/{uid}/scan_history/{docId}')
  .onCreate(async (snapshot, context) => {
    const { uid } = context.params;
    const scanData = snapshot.data();
    if (!scanData) return;
    const db = admin.firestore();
    const userRef = db.doc(`user_profiles/${uid}`);
    if (!(await userRef.get()).exists) return;

    // 1. Update Streak
    await handleActivityStreak(uid, scanData.createdAt, activityTimezoneOffset(scanData));

    // 1b. Bump history counters (dashboard + gating + profile average).
    await onScanWrite(uid, scanData, eventTimestamp(context.timestamp), context.eventId);
  });

/**
 * onJournalEntryCreated: Update streak when a meal or symptom is logged in the consolidated journal.
 */
export const onJournalEntryCreated = functions
  .region(REGION)
  .runWith({ failurePolicy: true })
  .firestore.document('user_profiles/{uid}/journal_logs/{docId}')
  .onCreate(async (snapshot, context) => {
    const { uid } = context.params;
    const data = snapshot.data();
    if (data) {
      if (data.type === 'meal' || data.type === 'symptom') {
        await handleActivityStreak(uid, data.createdAt, activityTimezoneOffset(data));
      }
      await onJournalWrite(uid, data, eventTimestamp(context.timestamp), context.eventId);
    }
  });

/**
 * onScanDeleted: Decrement history counters when a scan is removed
 * (e.g. chat message deletion cascades via deleteLogsForMessage).
 */
export const onScanDeleted = functions
  .region(REGION)
  .runWith({ failurePolicy: true })
  .firestore.document('user_profiles/{uid}/scan_history/{docId}')
  .onDelete(async (snapshot, context) => {
    const { uid } = context.params;
    await onScanRemoved(uid, snapshot.data(), eventTimestamp(context.timestamp), context.eventId);
  });

/**
 * onJournalEntryDeleted: Decrement history counters when a journal entry is removed.
 */
export const onJournalEntryDeleted = functions
  .region(REGION)
  .runWith({ failurePolicy: true })
  .firestore.document('user_profiles/{uid}/journal_logs/{docId}')
  .onDelete(async (snapshot, context) => {
    const { uid } = context.params;
    await onJournalRemoved(uid, snapshot.data(), eventTimestamp(context.timestamp), context.eventId);
  });

/**
 * Legacy insight mirror. Deterministic gut_scores owns profiles with a score record.
 */
export const onInsightCreated = functions
  .region(REGION)
  .firestore.document('user_profiles/{uid}/insights/{docId}')
  .onCreate(async (snapshot, context) => {
    const { uid } = context.params;
    const data = snapshot.data();
    if (!data) return;
    if (data.hasGutScore === false) return;

    const rawGutScore = Number(data.gutScore);
    if (!Number.isFinite(rawGutScore)) {
      functions.logger.warn(`onInsightCreated: Ignoring non-numeric gutScore for ${uid}`, { rawGutScore: data.gutScore });
      return;
    }

    // Guard against out-of-range values (e.g. a hallucinated 0, a negative
    // number, or something > 100) silently overwriting the user's real
    // profile score. Clamp instead of trusting the AI output verbatim.
    const gutScore = Math.round(Math.min(100, Math.max(0, rawGutScore)));
    if (rawGutScore < 0 || rawGutScore > 100) {
      functions.logger.warn(`onInsightCreated: Clamped out-of-range gutScore ${rawGutScore} to ${gutScore} for ${uid}`);
    }

    const db = admin.firestore();
    const userRef = db.doc(`user_profiles/${uid}`);

    try {
      await db.runTransaction(async (transaction) => {
        const profile = await transaction.get(userRef);
        // The app publishes a score record and this marker atomically. Keep
        // delayed/legacy AI events from replacing the deterministic score.
        if (!profile.exists || profile.data()?.lastScoreCalculationAt) return;
        const updatedAt = profile.data()?.lastInsightScoreAt;
        if (updatedAt && data.updatedAt?.toMillis?.() <= updatedAt.toMillis()) return;
        transaction.update(userRef, {
          gutScore,
          lastInsightScoreAt: data.updatedAt ?? snapshot.createTime,
        });
      });
      functions.logger.info(`Updated gutScore for ${uid} to ${gutScore}`);
    } catch (e) {
      functions.logger.error(`Failed to update gutScore for ${uid}`, e);
    }
  });
