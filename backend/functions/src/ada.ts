import { FieldValue } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import type { CatalogItem } from "./catalog";
import { parsePurchaseInput, rewardsFor, type DayData } from "./logic";
import { CALLABLE, db, requireUser, userRef, walletRef } from "./shared";

// Ada: coins are earned by taking part and spent on pieces for the island.
// The wallet, the claims, the purchases and the inventory are written only here.

/** Creates the empty wallet the first time. Safe to repeat. */
export const bootstrapAdan = onCall(CALLABLE, async (request) => {
  const uid = requireUser(request);
  await db.runTransaction(async (transaction) => {
    const [profile, wallet] = await transaction.getAll(userRef(uid), walletRef(uid));
    if (!profile?.exists) throw new HttpsError("failed-precondition", "no-profile");
    if (!wallet?.exists) {
      transaction.create(walletRef(uid), {
        balance: 0,
        lifetimeEarned: 0,
        lifetimeSpent: 0,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
  });
  return { ready: true };
});

/**
 * Buys one piece. The purchase is stored under the client's `requestId`, so sending the
 * same request again (after a lost answer) returns the first result and charges nothing.
 */
export const purchaseAdanItem = onCall(CALLABLE, async (request) => {
  const uid = requireUser(request);
  const input = parsePurchaseInput(request.data);
  if (!input) throw new HttpsError("invalid-argument", "invalid-purchase");

  const user = userRef(uid);
  const purchase = user.collection("purchases").doc(input.requestId);
  const inventory = user.collection("inventory");

  return db.runTransaction(async (transaction) => {
    const [profile, existing, itemSnapshot, wallet] = await transaction.getAll(
      user, purchase, db.doc(`adan_items/${input.itemId}`), walletRef(uid),
    );
    if (!profile?.exists) throw new HttpsError("failed-precondition", "no-profile");
    if (existing?.exists) return { status: "already_purchased", itemId: existing.get("itemId") as string };

    const item = itemSnapshot?.data() as CatalogItem | undefined;
    if (!item) throw new HttpsError("not-found", "item-not-found");
    if (!item.active) throw new HttpsError("failed-precondition", "item-not-for-sale");
    if (!item.variants.some((variant) => variant.variantId === input.variantId && variant.enabled)) {
      throw new HttpsError("invalid-argument", "variant-unavailable");
    }
    if (item.ownershipMode === "unique") {
      const owned = await transaction.get(inventory.where("itemId", "==", item.itemId).limit(1));
      if (!owned.empty) throw new HttpsError("failed-precondition", "already-owned");
    }
    const balance = (wallet?.get("balance") as number | undefined) ?? 0;
    if (!wallet?.exists || balance < item.priceCoins) throw new HttpsError("failed-precondition", "insufficient-coins");

    transaction.update(walletRef(uid), {
      balance: FieldValue.increment(-item.priceCoins),
      lifetimeSpent: FieldValue.increment(item.priceCoins),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.create(inventory.doc(input.requestId), {
      itemId: item.itemId,
      variantId: input.variantId,
      purchaseId: input.requestId,
      acquiredAt: FieldValue.serverTimestamp(),
    });
    transaction.create(purchase, {
      itemId: item.itemId,
      variantId: input.variantId,
      priceCoins: item.priceCoins,
      at: FieldValue.serverTimestamp(),
    });
    return { status: "purchased", itemId: item.itemId, balance: balance - item.priceCoins };
  });
});

/**
 * Pays the rewards a day has earned and not been paid for yet, and returns the coins added.
 * A claim document per reward makes it exactly once, however often the day changes.
 */
export async function grantRewards(uid: string, day: DayData, mealCount: number): Promise<number> {
  const rewards = rewardsFor(day, mealCount);
  if (rewards.length === 0) return 0;
  const user = userRef(uid);
  const claims = rewards.map((reward) => user.collection("reward_claims").doc(reward.id));

  return db.runTransaction(async (transaction) => {
    const [profile, ...snapshots] = await transaction.getAll(user, ...claims);
    if (!profile?.exists) return 0;
    let coins = 0;
    rewards.forEach((reward, index) => {
      if (snapshots[index]?.exists) return;
      coins += reward.coins;
      transaction.create(claims[index]!, { coins: reward.coins, date: day.date, at: FieldValue.serverTimestamp() });
    });
    if (coins === 0) return 0;
    transaction.set(walletRef(uid), {
      balance: FieldValue.increment(coins),
      lifetimeEarned: FieldValue.increment(coins),
      // The island's liveliness follows this; the app works it out from the time.
      lastActiveAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    return coins;
  });
}
