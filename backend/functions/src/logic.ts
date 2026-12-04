// The rules of the bi’ backend as plain functions. Nothing here touches Firebase,
// so all of it is unit-tested in `test/logic.test.ts`.

const DATE_KEY = /^\d{4}-\d{2}-\d{2}$/;
const ID = /^[A-Za-z0-9_-]{1,128}$/;

export const MEAL_TYPES = ["breakfast", "lunch", "dinner", "snack"] as const;
export type MealType = (typeof MEAL_TYPES)[number];
export const MAX_MEALS_PER_DAY = 50;
export const MAX_MEAL_DESCRIPTION = 2000;

/** A real calendar day written as `YYYY-MM-DD`. */
export function isDateKey(value: unknown): value is string {
  if (typeof value !== "string" || !DATE_KEY.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

export function addDays(date: string, days: number): string {
  const moved = new Date(`${date}T00:00:00Z`);
  moved.setUTCDate(moved.getUTCDate() + days);
  return moved.toISOString().slice(0, 10);
}

export function isTimeZone(value: unknown): value is string {
  if (typeof value !== "string" || value.length === 0 || value.length > 64) return false;
  try {
    new Intl.DateTimeFormat("en", { timeZone: value });
    return true;
  } catch {
    return false;
  }
}

/**
 * Whether a day still earns coins and suggestions: from two days back to tomorrow in UTC.
 * Tomorrow is included because a local day can be ahead of UTC.
 */
export function isCurrent(date: string, now: Date): boolean {
  const today = now.toISOString().slice(0, 10);
  return date >= addDays(today, -2) && date <= addDays(today, 1);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function hasOnlyKeys(value: Record<string, unknown>, keys: readonly string[]): boolean {
  return Object.keys(value).every((key) => keys.includes(key));
}

export type MealInput = { date: string; timezone: string; mealId: string; type: MealType; description: string };

/** What `saveMealEntry` accepts: `{ date, timezone, mealId, meal: { type, description } }`. */
export function parseMealInput(raw: unknown, now: Date): MealInput | null {
  if (!isRecord(raw) || !hasOnlyKeys(raw, ["date", "timezone", "mealId", "meal"])) return null;
  const { date, timezone, mealId, meal } = raw;
  if (!isDateKey(date) || !isTimeZone(timezone)) return null;
  if (typeof mealId !== "string" || !ID.test(mealId)) return null;
  if (!isRecord(meal) || !hasOnlyKeys(meal, ["type", "description"])) return null;
  if (!MEAL_TYPES.includes(meal.type as MealType) || typeof meal.description !== "string") return null;
  const description = meal.description.trim();
  if (description.length === 0 || description.length > MAX_MEAL_DESCRIPTION) return null;
  // Not in the future (tomorrow in UTC can already be today somewhere) and not older than two years.
  const today = now.toISOString().slice(0, 10);
  if (date > addDays(today, 1) || date < addDays(today, -730)) return null;
  return { date, timezone, mealId, type: meal.type as MealType, description };
}

export type PurchaseInput = { requestId: string; itemId: string; variantId: string };

/** What `purchaseAdanItem` accepts. One piece per purchase. */
export function parsePurchaseInput(raw: unknown): PurchaseInput | null {
  if (!isRecord(raw) || !hasOnlyKeys(raw, ["requestId", "itemId", "variantId", "quantity"])) return null;
  const { requestId, itemId, variantId, quantity } = raw;
  if (![requestId, itemId, variantId].every((value) => typeof value === "string" && ID.test(value))) return null;
  if (quantity !== undefined && quantity !== 1) return null;
  return { requestId: requestId as string, itemId: itemId as string, variantId: variantId as string };
}

type CheckIn = { energy?: number; mood?: number; stress?: number; completedAt?: unknown };

/** The part of `users/{uid}/days/{date}` the server reads. */
export type DayData = {
  date: string;
  sleep?: { durationMinutes?: number; quality?: number };
  morning?: CheckIn;
  evening?: CheckIn;
  hydration?: { amountMl?: number };
};

export const COINS = { checkIn: 8, sleep: 6, water: 4, meal: 4, rewardedMealsPerDay: 3 } as const;

export type Reward = { id: string; coins: number };

/**
 * The coins a day has earned so far. Each reward has a fixed id, so it is paid once
 * however often the day changes. Coins reward taking part, never the values themselves.
 */
export function rewardsFor(day: DayData, mealCount: number): Reward[] {
  const rewards: Reward[] = [];
  if (day.morning?.completedAt != null) rewards.push({ id: `${day.date}_morning`, coins: COINS.checkIn });
  if (day.evening?.completedAt != null) rewards.push({ id: `${day.date}_evening`, coins: COINS.checkIn });
  if (day.sleep?.durationMinutes != null) rewards.push({ id: `${day.date}_sleep`, coins: COINS.sleep });
  if ((day.hydration?.amountMl ?? 0) > 0) rewards.push({ id: `${day.date}_water`, coins: COINS.water });
  for (let meal = 1; meal <= Math.min(mealCount, COINS.rewardedMealsPerDay); meal += 1) {
    rewards.push({ id: `${day.date}_meal_${meal}`, coins: COINS.meal });
  }
  return rewards;
}

export type Suggestions = { wellness: string[]; dataCompleteness: string[] };

/** An average needs at least this many recorded values to count. */
export const MIN_VALUES = 3;

function mean(values: (number | undefined)[]): number | null {
  const recorded = values.filter((value): value is number => typeof value === "number");
  if (recorded.length < MIN_VALUES) return null;
  return recorded.reduce((sum, value) => sum + value, 0) / recorded.length;
}

/**
 * Suggestions from the last seven days, most important first. Only the keys are stored;
 * the words live in the app. A missing value is unknown and never counts as zero.
 */
export function suggest(week: DayData[], today: string): Suggestions {
  const checkIns = week.flatMap((day) => [day.morning, day.evening]);
  const sleepMinutes = mean(week.map((day) => day.sleep?.durationMinutes));
  const sleepQuality = mean(week.map((day) => day.sleep?.quality));
  const stress = mean(checkIns.map((checkIn) => checkIn?.stress));
  const energy = mean(checkIns.map((checkIn) => checkIn?.energy));
  const water = mean(week.map((day) => day.hydration?.amountMl));

  const wellness: string[] = [];
  if ((sleepMinutes !== null && sleepMinutes < 7 * 60) || (sleepQuality !== null && sleepQuality < 5)) {
    wellness.push("sleep_recovery.protect_rest_time");
  }
  if (stress !== null && stress >= 7) wellness.push("stress.schedule_short_pause");
  if (energy !== null && energy <= 4) wellness.push("energy_routine.keep_routine_gentle");
  if (water !== null && water < 1500) wellness.push("hydration.keep_water_within_reach");

  const current = week.find((day) => day.date === today);
  const checkedIn = current?.morning?.completedAt != null || current?.evening?.completedAt != null;
  return { wellness, dataCompleteness: checkedIn ? [] : ["check_in.complete_daily_check_in"] };
}
