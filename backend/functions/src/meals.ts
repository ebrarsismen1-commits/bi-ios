import { FieldValue } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { MAX_MEALS_PER_DAY, parseMealInput } from "./logic";
import { CALLABLE, db, requireUser, userRef } from "./shared";

/**
 * Creates one meal. The client cannot write meals itself, so the daily limit and the
 * text length are kept here. The same `mealId` never creates twice, so a retry is safe.
 */
export const saveMealEntry = onCall(CALLABLE, async (request) => {
  const uid = requireUser(request);
  const input = parseMealInput(request.data, new Date());
  if (!input) throw new HttpsError("invalid-argument", "invalid-meal");

  const user = userRef(uid);
  const day = user.collection("days").doc(input.date);
  const meal = day.collection("meals").doc(input.mealId);

  return db.runTransaction(async (transaction) => {
    const [profile, consent, daySnapshot, existing] = await transaction.getAll(
      user, user.collection("consent").doc("current"), day, meal,
    );
    // A deleted account has no profile; nothing is written for it again.
    if (!profile?.exists) throw new HttpsError("failed-precondition", "no-profile");
    if (consent?.get("healthData") !== true) throw new HttpsError("failed-precondition", "health-consent-required");
    if (existing?.exists) return { saved: true, mealId: meal.id };

    const count = (await transaction.get(day.collection("meals").count())).data().count;
    if (count >= MAX_MEALS_PER_DAY) throw new HttpsError("resource-exhausted", "daily-meal-limit");

    if (!daySnapshot?.exists) {
      transaction.set(day, {
        date: input.date,
        timezone: input.timezone,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    transaction.create(meal, {
      type: input.type,
      description: input.description,
      loggedAt: FieldValue.serverTimestamp(),
    });
    return { saved: true, mealId: meal.id };
  });
});
