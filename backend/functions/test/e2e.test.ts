// The whole backend against the Auth, Firestore and Functions emulators, driven the way the
// app drives it: the client SDK, the real rules, the built functions. Run with `npm run test:e2e`.
import { randomUUID } from "node:crypto";
import { initializeApp as initializeAdmin } from "firebase-admin/app";
import { getAuth as adminAuth } from "firebase-admin/auth";
import { getFirestore as adminFirestore } from "firebase-admin/firestore";
import { initializeApp } from "firebase/app";
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth, signInWithEmailAndPassword } from "firebase/auth";
import { connectFirestoreEmulator, doc, getDoc, getFirestore, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";
import { connectFunctionsEmulator, getFunctions, httpsCallable } from "firebase/functions";
import { beforeAll, describe, expect, it } from "vitest";
import { CATALOG } from "../src/catalog";

const PROJECT = "demo-bi";
initializeAdmin({ projectId: PROJECT });
const admin = adminFirestore();

const app = initializeApp({ projectId: PROJECT, apiKey: "emulator-only" });
const auth = getAuth(app);
const db = getFirestore(app);
const functions = getFunctions(app, "europe-west1");
connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
connectFirestoreEmulator(db, "127.0.0.1", 8080);
connectFunctionsEmulator(functions, "127.0.0.1", 5001);

const email = `${randomUUID()}@example.com`;
const password = randomUUID();
const today = new Date().toISOString().slice(0, 10);
let uid = "";

const call = (name: string, data: unknown = {}) => httpsCallable(functions, name)(data).then((result) => result.data);
/** The reason a call was refused; the SDK adds the HTTP status after it. */
const code = (promise: Promise<unknown>) => promise.then(() => "ok", (error: { message: string }) => error.message.split(" ")[0]);
const meal = (mealId: string) => ({ date: today, timezone: "Europe/Istanbul", mealId, meal: { type: "lunch", description: "Lentil soup" } });

/** Triggers run after the write returns; wait until they have caught up. */
async function eventually<T>(read: () => Promise<T>, done: (value: T) => boolean): Promise<T> {
  for (let attempt = 0; attempt < 100; attempt += 1) {
    const value = await read();
    if (done(value)) return value;
    await new Promise((resolve) => setTimeout(resolve, 200));
  }
  throw new Error("The backend did not catch up in 20 seconds.");
}

const wallet = () => admin.doc(`users/${uid}/wallet/current`).get().then((snapshot) => snapshot.data());

beforeAll(async () => {
  const batch = admin.batch();
  for (const item of CATALOG) batch.set(admin.doc(`adan_items/${item.itemId}`), item);
  await batch.commit();
  uid = (await createUserWithEmailAndPassword(auth, email, password)).user.uid;
});

describe("the backend, end to end", () => {
  it("refuses an unverified email", async () => {
    expect(await code(call("bootstrapAdan"))).toBe("email-not-verified");
  });

  it("refuses a meal before there is a profile and consent", async () => {
    await adminAuth().updateUser(uid, { emailVerified: true });
    await auth.currentUser!.getIdToken(true);
    expect(await code(call("saveMealEntry", meal("m1")))).toBe("no-profile");

    await setDoc(doc(db, `users/${uid}`), {
      schemaVersion: 1, uid, email,
      onboarding: { completed: false, completedAt: null },
      preferences: { interests: [], primaryGoal: null },
      locale: "tr", timezone: "Europe/Istanbul",
      createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    });
    expect(await code(call("saveMealEntry", meal("m1")))).toBe("health-consent-required");
  });

  it("saves a meal once, however often it is sent", async () => {
    await setDoc(doc(db, `users/${uid}/consent/current`), {
      schemaVersion: 1, textVersion: "2026-09", updatedAt: serverTimestamp(),
      healthData: true, healthDataAt: serverTimestamp(), aiTransfer: false, aiTransferAt: serverTimestamp(),
    });
    expect(await call("saveMealEntry", meal("m1"))).toEqual({ saved: true, mealId: "m1" });
    expect(await call("saveMealEntry", meal("m1"))).toEqual({ saved: true, mealId: "m1" });
    expect(await code(call("saveMealEntry", { ...meal("m2"), meal: { type: "feast", description: "x" } }))).toBe("invalid-meal");

    const saved = await getDoc(doc(db, `users/${uid}/days/${today}/meals/m1`));
    expect(saved.data()).toMatchObject({ type: "lunch", description: "Lentil soup" });
    expect((await admin.collection(`users/${uid}/days/${today}/meals`).get()).size).toBe(1);
  });

  it("pays for taking part, once", async () => {
    // One meal (4) so far; a morning check-in adds 8.
    await eventually(wallet, (data) => data?.balance === 4);
    const day = doc(db, `users/${uid}/days/${today}`);
    const checkIn = { "morning.energy": 6, "morning.mood": 7, "morning.stress": 3, "checkins.morningCompleted": true };
    await updateDoc(day, { ...checkIn, "morning.completedAt": serverTimestamp(), updatedAt: serverTimestamp() });
    await eventually(wallet, (data) => data?.balance === 12);

    // Saving the same check-in again changes the day and pays nothing.
    await updateDoc(day, { ...checkIn, "morning.mood": 8, updatedAt: serverTimestamp() });
    await new Promise((resolve) => setTimeout(resolve, 2000));
    expect(await wallet()).toMatchObject({ balance: 12, lifetimeEarned: 12 });
    expect((await admin.collection(`users/${uid}/reward_claims`).get()).docs.map((claim) => claim.id).sort())
      .toEqual([`${today}_meal_1`, `${today}_morning`]);
  });

  it("writes the day's suggestions", async () => {
    const suggestions = await eventually(
      () => getDoc(doc(db, `users/${uid}/recommendations/${today}`)).then((snapshot) => snapshot.data()),
      (data) => data !== undefined && data.dataCompleteness.length === 0,
    );
    expect(suggestions).toMatchObject({ date: today, wellness: [], dataCompleteness: [] });
  });

  it("sells a piece once per request and a unique piece once at all", async () => {
    expect(await call("bootstrapAdan")).toEqual({ ready: true });
    expect(await wallet()).toMatchObject({ balance: 12 });

    const glasshouse = { itemId: "botanical_garden_glasshouse", variantId: "arched_forest", quantity: 1 };
    expect(await code(call("purchaseAdanItem", { requestId: "r1", ...glasshouse }))).toBe("insufficient-coins");
    expect(await code(call("purchaseAdanItem", { requestId: "r1", ...glasshouse, variantId: "pink" }))).toBe("variant-unavailable");
    expect(await code(call("purchaseAdanItem", { requestId: "r1", itemId: "nothing", variantId: "x" }))).toBe("item-not-found");

    await admin.doc(`users/${uid}/wallet/current`).update({ balance: 1000 });
    expect(await call("purchaseAdanItem", { requestId: "r1", ...glasshouse })).toMatchObject({ status: "purchased", balance: 250 });
    expect(await call("purchaseAdanItem", { requestId: "r1", ...glasshouse })).toMatchObject({ status: "already_purchased" });
    expect(await code(call("purchaseAdanItem", { requestId: "r2", ...glasshouse }))).toBe("already-owned");

    const path = { itemId: "botanical_stone_path", variantId: "cut_stone" };
    await call("purchaseAdanItem", { requestId: "r3", ...path });
    await call("purchaseAdanItem", { requestId: "r4", ...path });

    expect(await wallet()).toMatchObject({ balance: 130, lifetimeSpent: 870 });
    const owned = (await admin.collection(`users/${uid}/inventory`).get()).docs.map((piece) => piece.get("itemId")).sort();
    expect(owned).toEqual(["botanical_garden_glasshouse", "botanical_stone_path", "botanical_stone_path"]);
  });

  it("deletes the account and everything under it", async () => {
    await signInWithEmailAndPassword(auth, email, password);
    expect(await call("deleteAccount")).toEqual({ deleted: true });

    expect((await admin.doc(`users/${uid}`).get()).exists).toBe(false);
    for (const collection of ["days", "consent", "wallet", "inventory", "purchases", "reward_claims", "recommendations"]) {
      expect((await admin.collection(`users/${uid}/${collection}`).get()).size, collection).toBe(0);
    }
    expect((await admin.collection(`users/${uid}/days/${today}/meals`).get()).size).toBe(0);
    await expect(adminAuth().getUser(uid)).rejects.toMatchObject({ code: "auth/user-not-found" });

    // The triggers that fire for the deleted days leave nothing behind.
    await new Promise((resolve) => setTimeout(resolve, 3000));
    expect((await admin.doc(`users/${uid}`).listCollections()).length).toBe(0);
  });
});
