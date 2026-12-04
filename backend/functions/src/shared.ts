import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { HttpsError, type CallableRequest } from "firebase-functions/v2/https";

initializeApp();

export const db = getFirestore();

/** Firestore is in `eur3`; `europe-west1` is inside it, so data stays in the EU. */
const REGION = "europe-west1";

/** Ceilings are stated, so one client cannot scale the whole project. */
export const CALLABLE = { region: REGION, memory: "256MiB", maxInstances: 10, timeoutSeconds: 60, concurrency: 16 } as const;
export const TRIGGER = { region: REGION, memory: "256MiB", maxInstances: 10, timeoutSeconds: 60 } as const;

export const userRef = (uid: string) => db.doc(`users/${uid}`);
export const walletRef = (uid: string) => db.doc(`users/${uid}/wallet/current`);

/** The signed-in person's uid. Like the security rules, callables want a verified email. */
export function requireUser(request: CallableRequest): string {
  if (!request.auth) throw new HttpsError("unauthenticated", "sign-in-required");
  if (request.auth.token.email_verified !== true) throw new HttpsError("permission-denied", "email-not-verified");
  return request.auth.uid;
}
