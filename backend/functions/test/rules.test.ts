// The security rules against the Firestore emulator. Run with `npm run test:rules`.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from "@firebase/rules-unit-testing";
import { deleteDoc, doc, getDoc, getDocs, collection, increment, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";

let environment: RulesTestEnvironment;

const verified = { email: "ada@example.com", email_verified: true };
const me = () => environment.authenticatedContext("ada", verified).firestore();
const stranger = () => environment.authenticatedContext("eve", { email: "eve@example.com", email_verified: true }).firestore();
const unverified = () => environment.authenticatedContext("ada", { email: "ada@example.com", email_verified: false }).firestore();

const newProfile = () => ({
  schemaVersion: 1,
  uid: "ada",
  email: "ada@example.com",
  onboarding: { completed: false, completedAt: null },
  preferences: { interests: [], primaryGoal: null },
  locale: "tr",
  timezone: "Europe/Istanbul",
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
});

const consent = (healthData: boolean) => ({
  schemaVersion: 1,
  textVersion: "2026-09",
  updatedAt: serverTimestamp(),
  healthData,
  healthDataAt: serverTimestamp(),
  aiTransfer: false,
  aiTransferAt: serverTimestamp(),
});

const newDay = (date = "2026-12-04") => ({ date, timezone: "Europe/Istanbul", createdAt: serverTimestamp(), updatedAt: serverTimestamp() });

/** A profile, consent and an empty day, as the app leaves them after the first launch. */
async function ready(): Promise<void> {
  await setDoc(doc(me(), "users/ada"), newProfile());
  await setDoc(doc(me(), "users/ada/consent/current"), consent(true));
  await setDoc(doc(me(), "users/ada/days/2026-12-04"), newDay());
}

/** Writes what only the server may write. */
async function asServer(path: string, data: Record<string, unknown>): Promise<void> {
  await environment.withSecurityRulesDisabled((context) => setDoc(doc(context.firestore(), path), data));
}

beforeAll(async () => {
  environment = await initializeTestEnvironment({
    projectId: "demo-bi",
    firestore: { rules: readFileSync(fileURLToPath(new URL("../../firestore.rules", import.meta.url)), "utf8") },
  });
});
beforeEach(() => environment.clearFirestore());
afterAll(() => environment.cleanup());

describe("who", () => {
  it("lets a person read only their own profile, with a verified email", async () => {
    await setDoc(doc(me(), "users/ada"), newProfile());
    await assertSucceeds(getDoc(doc(me(), "users/ada")));
    await assertFails(getDoc(doc(stranger(), "users/ada")));
    await assertFails(getDoc(doc(unverified(), "users/ada")));
    await assertFails(getDoc(doc(environment.unauthenticatedContext().firestore(), "users/ada")));
  });

  it("refuses anything that is not named", async () => {
    await assertFails(setDoc(doc(me(), "users/ada/notes/1"), { text: "x" }));
    await assertFails(getDoc(doc(me(), "config/app")));
  });
});

describe("profile", () => {
  it("is created only in its first, unanswered shape", async () => {
    await assertFails(setDoc(doc(me(), "users/ada"), { ...newProfile(), onboarding: { completed: true, completedAt: serverTimestamp() } }));
    await assertFails(setDoc(doc(me(), "users/ada"), { ...newProfile(), email: "someone@example.com" }));
    await assertFails(setDoc(doc(me(), "users/ada"), { ...newProfile(), isAdmin: true }));
    await assertSucceeds(setDoc(doc(me(), "users/ada"), newProfile()));
  });

  it("completes onboarding once, with a name, an interest and a goal", async () => {
    await setDoc(doc(me(), "users/ada"), newProfile());
    const done = { completed: true, completedAt: serverTimestamp() };
    await assertFails(updateDoc(doc(me(), "users/ada"), {
      displayName: "Ada", preferences: { interests: [], primaryGoal: "better_sleep" }, onboarding: done, updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(me(), "users/ada"), {
      preferences: { interests: ["sleep"], primaryGoal: "better_sleep" }, onboarding: done, updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(me(), "users/ada"), {
      displayName: "Ada", preferences: { interests: ["sleep"], primaryGoal: "better_sleep" }, onboarding: done, updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { onboarding: { completed: false, completedAt: null }, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { preferences: { interests: [], primaryGoal: "better_sleep" }, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { preferences: { interests: ["sleep", "sleep"], primaryGoal: "better_sleep" }, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(me(), "users/ada"), { preferences: { interests: ["sleep", "movement"], primaryGoal: "more_energy" }, updatedAt: serverTimestamp() }));
  });

  it("takes a name of 1 to 50 characters and no other field", async () => {
    await setDoc(doc(me(), "users/ada"), newProfile());
    await assertSucceeds(updateDoc(doc(me(), "users/ada"), { displayName: "Ada", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { displayName: "", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { displayName: "x".repeat(51), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(me(), "users/ada"), { email: "new@example.com", updatedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(me(), "users/ada")));
  });
});

describe("consent", () => {
  it("is saved with the server's time and logged without ever changing a line", async () => {
    await setDoc(doc(me(), "users/ada"), newProfile());
    await assertFails(setDoc(doc(me(), "users/ada/consent/current"), { ...consent(true), healthDataAt: new Date(0) }));
    await assertSucceeds(setDoc(doc(me(), "users/ada/consent/current"), consent(true)));
    const line = { purpose: "healthData", granted: true, textVersion: "2026-09", at: serverTimestamp() };
    await assertSucceeds(setDoc(doc(me(), "users/ada/consent_log/1"), line));
    await assertFails(updateDoc(doc(me(), "users/ada/consent_log/1"), { granted: false }));
    await assertFails(deleteDoc(doc(me(), "users/ada/consent_log/1")));
  });

  it("keeps the time of an answer that did not change", async () => {
    await setDoc(doc(me(), "users/ada/consent/current"), consent(true));
    const saved = (await getDoc(doc(me(), "users/ada/consent/current"))).data()!;
    await assertSucceeds(setDoc(doc(me(), "users/ada/consent/current"), {
      ...consent(true), healthDataAt: saved.healthDataAt, aiTransfer: true,
    }));
    await assertFails(setDoc(doc(me(), "users/ada/consent/current"), {
      ...consent(false), healthDataAt: saved.healthDataAt,
    }));
  });
});

describe("days", () => {
  it("cannot be logged without health-data consent", async () => {
    await setDoc(doc(me(), "users/ada"), newProfile());
    await assertFails(setDoc(doc(me(), "users/ada/days/2026-12-04"), newDay()));
    await setDoc(doc(me(), "users/ada/consent/current"), consent(false));
    await assertFails(setDoc(doc(me(), "users/ada/days/2026-12-04"), newDay()));
    await setDoc(doc(me(), "users/ada/consent/current"), consent(true));
    await assertSucceeds(setDoc(doc(me(), "users/ada/days/2026-12-04"), newDay()));
  });

  it("is created empty, under its own date", async () => {
    await setDoc(doc(me(), "users/ada/consent/current"), consent(true));
    await assertFails(setDoc(doc(me(), "users/ada/days/2026-12-05"), newDay("2026-12-04")));
    await assertFails(setDoc(doc(me(), "users/ada/days/today"), newDay("today")));
    await assertFails(setDoc(doc(me(), "users/ada/days/2026-12-04"), { ...newDay(), hydration: { amountMl: 500 } }));
    await assertFails(updateDoc(doc(me(), "users/ada/days/2026-12-04"), { "hydration.amountMl": increment(250), updatedAt: serverTimestamp() }));
  });

  it("takes sleep, check-ins and water within their limits", async () => {
    await ready();
    const day = doc(me(), "users/ada/days/2026-12-04");
    await assertSucceeds(updateDoc(day, { sleep: { durationMinutes: 450, quality: 7 }, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { sleep: { durationMinutes: 1441, quality: 7 }, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { sleep: { durationMinutes: 450 }, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(day, {
      "morning.energy": 6, "morning.mood": 7, "morning.stress": 3, "morning.completedAt": serverTimestamp(),
      "checkins.morningCompleted": true, updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(day, { "morning.energy": 11, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { "morning.note": "hi", updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(day, { "hydration.amountMl": increment(250), updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(day, { "hydration.amountMl": increment(-250), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { "hydration.amountMl": increment(-1), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { "hydration.amountMl": increment(20001), updatedAt: serverTimestamp() }));
  });

  it("stamps a check-in once and keeps the day's own fields", async () => {
    await ready();
    const day = doc(me(), "users/ada/days/2026-12-04");
    await assertFails(updateDoc(day, { "evening.completedAt": new Date(0), updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(day, { "evening.completedAt": serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(day, { "evening.mood": 4, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { "evening.completedAt": serverTimestamp(), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { date: "2026-12-05", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(day, { "sleep.quality": 5 }));
    await assertFails(deleteDoc(day));
    await assertFails(getDocs(collection(stranger(), "users/ada/days")));
    await assertSucceeds(getDocs(collection(me(), "users/ada/days")));
  });
});

describe("what the server owns", () => {
  it("lets the person read and remove a meal, never write one", async () => {
    await ready();
    await asServer("users/ada/days/2026-12-04/meals/m1", { type: "lunch", description: "Soup" });
    const meal = doc(me(), "users/ada/days/2026-12-04/meals/m1");
    await assertFails(setDoc(doc(me(), "users/ada/days/2026-12-04/meals/m2"), { type: "lunch", description: "Soup" }));
    await assertFails(updateDoc(meal, { description: "Cake" }));
    await assertSucceeds(getDoc(meal));
    await assertFails(deleteDoc(doc(stranger(), "users/ada/days/2026-12-04/meals/m1")));
    await assertSucceeds(deleteDoc(meal));
  });

  it("shows coins, pieces and suggestions and refuses writing them", async () => {
    await asServer("users/ada/wallet/current", { balance: 10 });
    await asServer("users/ada/purchases/r1", { itemId: "tree" });
    await asServer("users/ada/reward_claims/2026-12-04_sleep", { coins: 6 });
    await assertSucceeds(getDoc(doc(me(), "users/ada/wallet/current")));
    await assertFails(getDoc(doc(stranger(), "users/ada/wallet/current")));
    await assertFails(setDoc(doc(me(), "users/ada/wallet/current"), { balance: 9999 }));
    await assertFails(updateDoc(doc(me(), "users/ada/wallet/current"), { balance: increment(100) }));
    await assertFails(setDoc(doc(me(), "users/ada/inventory/i1"), { itemId: "tree" }));
    await assertFails(setDoc(doc(me(), "users/ada/recommendations/2026-12-04"), { date: "2026-12-04" }));
    await assertFails(getDoc(doc(me(), "users/ada/purchases/r1")));
    await assertFails(setDoc(doc(me(), "users/ada/reward_claims/2026-12-04_water"), { coins: 4 }));
    await assertSucceeds(getDocs(collection(me(), "users/ada/inventory")));
    await assertSucceeds(getDocs(collection(me(), "users/ada/recommendations")));
  });

  it("shows the catalog to anyone signed in and lets nobody change it", async () => {
    await asServer("adan_items/tree", { itemId: "tree", priceCoins: 10 });
    await assertSucceeds(getDocs(collection(unverified(), "adan_items")));
    await assertFails(getDocs(collection(environment.unauthenticatedContext().firestore(), "adan_items")));
    await assertFails(setDoc(doc(me(), "adan_items/tree"), { itemId: "tree", priceCoins: 0 }));
  });
});
