/**
 * Food-image registry workers (audit §E).
 *
 *   sweepUnlinkedFoodImages Cron    Deletes unlinked food images after 30d grace
 *
 * Only canonical §E objects (`users/{uid}/food_images/<sha256_16>.jpg`) are
 * touched. Legacy timestamp-named uploads keep working untouched: they have
 * no registry doc, and the sweeper only deletes docs it can age.
 */
import * as admin from 'firebase-admin';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import * as logger from 'firebase-functions/logger';
import { REGION } from './config';

const GRACE_MS = 30 * 24 * 3600 * 1000;

function millis(value: unknown): number {
  if (value instanceof admin.firestore.Timestamp) return value.toMillis();
  if (typeof value === 'number') return value;
  return 0;
}

/**
 * Deletes registry docs (plus their Storage objects) that have been
 * unlinked for 30+ days. Single-field `linkCount == 0` query — no composite
 * index needed; the 30d grace filter runs client-side. Docs without a known
 * age are never swept.
 */
export const sweepUnlinkedFoodImages = onSchedule({ schedule: 'every day 03:00', region: REGION }, async () => {
  const db = admin.firestore();
  const bucket = admin.storage().bucket();
  const cutoff = Date.now() - GRACE_MS;

  const snap = await db.collectionGroup('food_images').where('linkCount', '==', 0).get();
  let swept = 0;
  for (const doc of snap.docs) {
    const data = doc.data();
    // The Admin SDK bypasses Storage Rules, so never trust a client-written
    // storagePath/thumbPath from the registry. Bind the registry document to
    // its owning user and its canonical hash path before deleting anything.
    const parts = doc.ref.path.split('/');
    if (parts.length !== 4 || parts[0] !== 'user_profiles' || parts[2] !== 'food_images') {
      logger.warn(`food_images: refusing unexpected registry path ${doc.ref.path}`);
      continue;
    }
    const uid = parts[1];
    const hash = parts[3];
    if (!/^[0-9a-f]{16}$/.test(hash)) {
      logger.warn(`food_images: refusing invalid image hash in ${doc.ref.path}`);
      continue;
    }
    const expectedPath = `users/${uid}/food_images/${hash}.jpg`;
    if (data.storagePath !== expectedPath) {
      logger.warn(`food_images: refusing non-canonical Storage path in ${doc.ref.path}`);
      continue;
    }
    const thumbPath = data.thumbPath;
    const expectedThumbPath = `users/${uid}/food_images/${hash}_thumb.jpg`;
    if (thumbPath != null && thumbPath !== expectedThumbPath) {
      logger.warn(`food_images: refusing unexpected thumbnail path in ${doc.ref.path}`);
      continue;
    }

    const created = millis(data.createdAt);
    if (created === 0) continue; // un-ageable: never sweep
    const anchored = Math.max(created, millis(data.lastUnlinkedAt));
    if (anchored > cutoff) continue; // still in grace

    for (const path of [expectedPath, thumbPath]) {
      if (typeof path !== 'string' || path.length === 0) continue;
      try {
        await bucket.file(path).delete({ ignoreNotFound: true });
      } catch (e) {
        logger.warn(`food_images: Storage delete failed for ${path}`, e);
      }
    }
    try {
      await doc.ref.delete();
      swept++;
    } catch (e) {
      logger.warn(`food_images: doc delete failed for ${doc.ref.path}`, e);
    }
  }
  logger.info(`food_images: swept ${swept} unlinked image(s)`);
});
