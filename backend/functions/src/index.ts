import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Transaction } from "firebase-admin/firestore";
import * as v1 from "firebase-functions/v1";
import { HttpsError, onCall, CallableRequest } from "firebase-functions/v2/https";
import { setGlobalOptions } from "firebase-functions/v2";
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

/** When an account is deleted, its profile and its place in an archipelago go with it. */
export const cleanUpDeletedUser = v1.region("europe-west1").auth.user().onDelete(async (user) => {
  await leave(user.uid);
  await db.doc(`profiles/${user.uid}`).delete();
  // Drops, nudges and applause the person sent or received go with them.
  const writer = db.bulkWriter();
  for (const field of ["from", "to"]) {
    const found = await db.collection("interactions").where(field, "==", user.uid).get();
    found.docs.forEach((doc) => writer.delete(doc.ref));
  }
  await writer.close();
});
