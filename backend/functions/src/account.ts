import { getAuth } from "firebase-admin/auth";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { CALLABLE, db, userRef } from "./shared";

/** The app asks for the password again right before it calls this. */
const RECENT_LOGIN_SECONDS = 5 * 60;

/**
 * Deletes everything the person has: the profile first, which stops every other function
 * from writing for them, then the whole tree under it, and the sign-in last so a failed
 * run can be repeated. An unverified account can delete itself too.
 */
export const deleteAccount = onCall({ ...CALLABLE, timeoutSeconds: 300 }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "sign-in-required");
  const uid = request.auth.uid;
  const signedInAt = Number(request.auth.token.auth_time);
  if (!Number.isFinite(signedInAt) || Date.now() / 1000 - signedInAt > RECENT_LOGIN_SECONDS) {
    throw new HttpsError("failed-precondition", "recent-login-required");
  }

  try {
    await userRef(uid).delete();
    await db.recursiveDelete(userRef(uid));
    await getAuth().deleteUser(uid).catch((error: { code?: string }) => {
      if (error.code !== "auth/user-not-found") throw error;
    });
    return { deleted: true };
  } catch (error) {
    console.error("Account deletion failed", { uid, message: error instanceof Error ? error.message : String(error) });
    throw new HttpsError("internal", "deletion-incomplete-retry");
  }
});
