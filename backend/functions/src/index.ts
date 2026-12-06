import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Transaction } from "firebase-admin/firestore";
import * as v1 from "firebase-functions/v1";
import { HttpsError, onCall, CallableRequest } from "firebase-functions/v2/https";
import { setGlobalOptions, logger } from "firebase-functions/v2";
import { defineSecret } from "firebase-functions/params";
import {
  Feature, chatRequest, mealRequest, normalizeConversation, normalizeMealInput, parseMealEstimate, remaining,
} from "./ai";
import { GeminiError, generate } from "./gemini";
import {
  MAX_MEMBERS, interactionId, isKind, istanbulDay, makeCode, normalizeCode, normalizeName,
} from "./logic";

initializeApp();
setGlobalOptions({ region: "europe-west1", maxInstances: 10 });
const db = getFirestore();

/*
 * The archipelago. Clients may only read these documents; every change goes through here:
 *   circles/{id}        name, code, memberIds, drops: { uid: count }, createdAt
 *   memberships/{uid}   circleId
 *   interactions/{id}   from, to, kind, day, circleId, createdAt
 * Neighbors see each other's profiles/{uid}, which each person writes about themself.
 */

function caller(request: CallableRequest): string {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  return request.auth.uid;
}

async function circleIdOf(tx: Transaction, uid: string): Promise<string | null> {
  const membership = await tx.get(db.doc(`memberships/${uid}`));
  return (membership.get("circleId") as string | undefined) ?? null;
}

async function uniqueCode(): Promise<string> {
  for (let attempt = 0; attempt < 5; attempt++) {
    const code = makeCode();
    const taken = await db.collection("circles").where("code", "==", code).limit(1).get();
    if (taken.empty) return code;
  }
  throw new HttpsError("unavailable", "Could not find a free invite code.");
}

export const createCircle = onCall(async (request) => {
  const uid = caller(request);
  const name = normalizeName(request.data?.name);
  if (!name) throw new HttpsError("invalid-argument", "The name must be 1 to 24 characters.");
  const code = await uniqueCode();
  const circle = db.collection("circles").doc();
  await db.runTransaction(async (tx) => {
    if (await circleIdOf(tx, uid)) throw new HttpsError("failed-precondition", "Already in an archipelago.");
    tx.create(circle, { name, code, memberIds: [uid], drops: {}, createdAt: FieldValue.serverTimestamp() });
    tx.set(db.doc(`memberships/${uid}`), { circleId: circle.id });
  });
  return { circleId: circle.id, code };
});

export const joinCircle = onCall(async (request) => {
  const uid = caller(request);
  const code = normalizeCode(request.data?.code);
  if (!code) throw new HttpsError("invalid-argument", "That is not an invite code.");
  const found = await db.collection("circles").where("code", "==", code).limit(1).get();
  if (found.empty) throw new HttpsError("not-found", "No archipelago has this code.");
  const circle = found.docs[0].ref;
  await db.runTransaction(async (tx) => {
    const current = await circleIdOf(tx, uid);
    if (current === circle.id) return;
    if (current) throw new HttpsError("failed-precondition", "Already in an archipelago.");
    const snapshot = await tx.get(circle);
    const members = (snapshot.get("memberIds") as string[] | undefined) ?? [];
    if (members.length >= MAX_MEMBERS) throw new HttpsError("resource-exhausted", "This archipelago is full.");
    tx.update(circle, { memberIds: FieldValue.arrayUnion(uid) });
    tx.set(db.doc(`memberships/${uid}`), { circleId: circle.id });
  });
  return { circleId: circle.id };
});

/** Takes uid out of their archipelago; the last one to leave removes it. */
async function leave(uid: string): Promise<void> {
  await db.runTransaction(async (tx) => {
    const circleId = await circleIdOf(tx, uid);
    if (!circleId) return;
    const circle = db.doc(`circles/${circleId}`);
    const snapshot = await tx.get(circle);
    const members = ((snapshot.get("memberIds") as string[] | undefined) ?? []).filter((id) => id !== uid);
    if (members.length === 0) {
      tx.delete(circle);
    } else {
      tx.update(circle, { memberIds: members, [`drops.${uid}`]: FieldValue.delete() });
    }
    tx.delete(db.doc(`memberships/${uid}`));
  });
}

export const leaveCircle = onCall(async (request) => {
  await leave(caller(request));
  return {};
});

/** A nudge, a drop or applause for a neighbor, at most once a day for each. */
export const interact = onCall(async (request) => {
  const from = caller(request);
  const to = request.data?.to;
  const kind = request.data?.kind;
  if (typeof to !== "string" || to === from || !isKind(kind)) {
    throw new HttpsError("invalid-argument", "Pick a neighbor and nudge, drop or applause.");
  }
  const day = istanbulDay(new Date());
  await db.runTransaction(async (tx) => {
    const [mine, theirs] = [await circleIdOf(tx, from), await circleIdOf(tx, to)];
    if (!mine || mine !== theirs) throw new HttpsError("permission-denied", "Not your neighbor.");
    const ref = db.doc(`interactions/${interactionId(day, kind, from, to)}`);
    if ((await tx.get(ref)).exists) throw new HttpsError("already-exists", "Already done today.");
    tx.create(ref, { from, to, kind, day, circleId: mine, createdAt: FieldValue.serverTimestamp() });
    if (kind === "drop") tx.update(db.doc(`circles/${mine}`), { [`drops.${to}`]: FieldValue.increment(1) });
  });
  return { day };
});

/*
 * Meal estimates and the chat. The person's photo or words go to Gemini and the answer comes
 * back; neither is stored. The only trace is a count per day in usage/{uid}, which only this
 * code reads and writes, so one person cannot run up the bill.
 */
const geminiKey = defineSecret("GEMINI_API_KEY");
const aiOptions = { secrets: [geminiKey], timeoutSeconds: 60, memory: "512MiB" as const };

/** Counts one call against today's allowance, or refuses it. Returns how to give it back. */
async function reserve(uid: string, feature: Feature): Promise<() => Promise<void>> {
  const ref = db.doc(`usage/${uid}`);
  const today = istanbulDay(new Date());
  await db.runTransaction(async (tx) => {
    const used = ((await tx.get(ref)).get(feature) as { day?: unknown; count?: unknown } | undefined) ?? {};
    const left = remaining(feature, used, today);
    if (left <= 0) throw new HttpsError("resource-exhausted", "That is all for today.");
    const count = used.day === today && typeof used.count === "number" ? used.count + 1 : 1;
    tx.set(ref, { [feature]: { day: today, count } }, { merge: true });
  });
  // A call Gemini could not answer does not use up the allowance.
  return async () => {
    await db.runTransaction(async (tx) => {
      const used = ((await tx.get(ref)).get(feature) as { day?: unknown; count?: unknown } | undefined) ?? {};
      if (used.day === today && typeof used.count === "number" && used.count > 0) {
        tx.set(ref, { [feature]: { day: today, count: used.count - 1 } }, { merge: true });
      }
    });
  };
}

async function ask(uid: string, feature: Feature, request: Parameters<typeof generate>[1]): Promise<string> {
  const giveBack = await reserve(uid, feature);
  try {
    return await generate(geminiKey.value(), request);
  } catch (error) {
    await giveBack().catch(() => undefined);
    if (error instanceof GeminiError) {
      // What was sent is never logged, only why it failed.
      logger.warn(`Gemini ${feature} call failed`, { reason: error.reason, detail: error.message });
      if (error.reason === "busy") throw new HttpsError("unavailable", "Try again in a moment.");
      if (error.reason === "blocked") throw new HttpsError("failed-precondition", "No answer for this one.");
    }
    throw new HttpsError("internal", "Something went wrong.");
  }
}

/** A photo of a plate or a few words about a meal, back as items with approximate calories. */
export const analyzeMeal = onCall(aiOptions, async (request) => {
  const uid = caller(request);
  const input = normalizeMealInput(request.data);
  if (!input) throw new HttpsError("invalid-argument", "Send a photo or up to 300 characters about the meal.");
  const estimate = parseMealEstimate(await ask(uid, "meal", mealRequest(input)));
  if (!estimate) throw new HttpsError("internal", "Something went wrong.");
  return estimate;
});

/** The next answer in a conversation the app keeps on the device. */
export const chat = onCall(aiOptions, async (request) => {
  const uid = caller(request);
  const turns = normalizeConversation(request.data);
  if (!turns) throw new HttpsError("invalid-argument", "Send the conversation, ending with your message.");
  return { reply: await ask(uid, "chat", chatRequest(turns)) };
});

/** When an account is deleted, its profile and its place in an archipelago go with it. */
export const cleanUpDeletedUser = v1.region("europe-west1").auth.user().onDelete(async (user) => {
  await leave(user.uid);
  await db.doc(`profiles/${user.uid}`).delete();
  await db.doc(`usage/${user.uid}`).delete();
  // Drops, nudges and applause the person sent or received go with them.
  const writer = db.bulkWriter();
  for (const field of ["from", "to"]) {
    const found = await db.collection("interactions").where(field, "==", user.uid).get();
    found.docs.forEach((doc) => writer.delete(doc.ref));
  }
  await writer.close();
});
