import { FieldValue } from "firebase-admin/firestore";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { grantRewards } from "./ada";
import { addDays, isCurrent, isDateKey, suggest, type DayData } from "./logic";
import { TRIGGER, db, userRef } from "./shared";

// Both triggers listen to what the person writes (a day, its meals) and write only
// server-owned documents that nothing listens to, so they cannot start themselves.

/** A day changed: pay what it earned and renew the suggestions. */
export const onDayWritten = onDocumentWritten({ ...TRIGGER, document: "users/{uid}/days/{date}" }, async (event) => {
  const { uid, date } = event.params;
  const day = await currentDay(uid, date);
  if (!day) return;
  await grantRewards(uid, day.data, day.mealCount);
  await writeSuggestions(uid, date);
});

/** A meal was added or removed: pay what the day earned. Suggestions do not read meals. */
export const onMealWritten = onDocumentWritten({ ...TRIGGER, document: "users/{uid}/days/{date}/meals/{mealId}" }, async (event) => {
  const { uid, date } = event.params;
  const day = await currentDay(uid, date);
  if (day) await grantRewards(uid, day.data, day.mealCount);
});

/** The day and its number of meals, or null when the day is gone or too old to count. */
async function currentDay(uid: string, date: string): Promise<{ data: DayData; mealCount: number } | null> {
  if (!isDateKey(date) || !isCurrent(date, new Date())) return null;
  const reference = userRef(uid).collection("days").doc(date);
  const [snapshot, meals] = await Promise.all([reference.get(), reference.collection("meals").count().get()]);
  if (!snapshot.exists) return null;
  return { data: { ...snapshot.data(), date } as DayData, mealCount: meals.data().count };
}

async function writeSuggestions(uid: string, date: string): Promise<void> {
  const user = userRef(uid);
  const week = await user.collection("days")
    .where("date", ">=", addDays(date, -6))
    .where("date", "<=", date)
    .get();
  const suggestions = suggest(week.docs.map((document) => document.data() as DayData), date);
  await db.runTransaction(async (transaction) => {
    // Nothing is written for an account that was deleted meanwhile.
    if (!(await transaction.get(user)).exists) return;
    transaction.set(user.collection("recommendations").doc(date), {
      date,
      wellness: suggestions.wellness.map((actionKey) => ({ actionKey })),
      dataCompleteness: suggestions.dataCompleteness.map((actionKey) => ({ actionKey })),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}
