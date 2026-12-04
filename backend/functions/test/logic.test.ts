import { describe, expect, it } from "vitest";
import {
  COINS, addDays, isCurrent, isDateKey, isTimeZone, parseMealInput, parsePurchaseInput, rewardsFor, suggest,
  type DayData,
} from "../src/logic";

const now = new Date("2026-12-04T10:00:00Z");

describe("dates", () => {
  it("accepts only real days", () => {
    expect(isDateKey("2026-12-04")).toBe(true);
    expect(isDateKey("2026-02-30")).toBe(false);
    expect(isDateKey("2026-12-4")).toBe(false);
    expect(isDateKey(20261204)).toBe(false);
  });

  it("moves across months and years", () => {
    expect(addDays("2026-12-31", 1)).toBe("2027-01-01");
    expect(addDays("2026-03-01", -1)).toBe("2026-02-28");
  });

  it("counts a day from two days back to tomorrow", () => {
    expect(isCurrent("2026-12-02", now)).toBe(true);
    expect(isCurrent("2026-12-05", now)).toBe(true);
    expect(isCurrent("2026-12-01", now)).toBe(false);
    expect(isCurrent("2026-12-06", now)).toBe(false);
  });

  it("knows a timezone from a made-up one", () => {
    expect(isTimeZone("Europe/Istanbul")).toBe(true);
    expect(isTimeZone("Mars/Olympus")).toBe(false);
    expect(isTimeZone("")).toBe(false);
  });
});

describe("meal input", () => {
  const valid = { date: "2026-12-04", timezone: "Europe/Istanbul", mealId: "abc_123", meal: { type: "lunch", description: "  Lentil soup  " } };

  it("accepts a meal and trims its text", () => {
    expect(parseMealInput(valid, now)).toEqual({
      date: "2026-12-04", timezone: "Europe/Istanbul", mealId: "abc_123", type: "lunch", description: "Lentil soup",
    });
  });

  it("refuses anything else", () => {
    const bad = [
      null,
      { ...valid, extra: 1 },
      { ...valid, date: "2026-13-01" },
      { ...valid, date: "2026-12-06" },
      { ...valid, date: "2024-12-01" },
      { ...valid, timezone: "Nowhere" },
      { ...valid, mealId: "a/b" },
      { ...valid, meal: { type: "brunch", description: "x" } },
      { ...valid, meal: { type: "lunch", description: "   " } },
      { ...valid, meal: { type: "lunch", description: "x".repeat(2001) } },
      { ...valid, meal: { type: "lunch", description: "x", calories: 100 } },
    ];
    for (const input of bad) expect(parseMealInput(input, now)).toBeNull();
  });
});

describe("purchase input", () => {
  it("accepts one piece", () => {
    expect(parsePurchaseInput({ requestId: "r-1", itemId: "tree", variantId: "green", quantity: 1 }))
      .toEqual({ requestId: "r-1", itemId: "tree", variantId: "green" });
  });

  it("refuses more than one, missing ids and extra fields", () => {
    expect(parsePurchaseInput({ requestId: "r-1", itemId: "tree", variantId: "green", quantity: 2 })).toBeNull();
    expect(parsePurchaseInput({ requestId: "r-1", itemId: "tree" })).toBeNull();
    expect(parsePurchaseInput({ requestId: "r-1", itemId: "tree", variantId: "green", price: 0 })).toBeNull();
  });
});

describe("rewards", () => {
  it("pays nothing for an empty day", () => {
    expect(rewardsFor({ date: "2026-12-04" }, 0)).toEqual([]);
  });

  it("pays each kind of taking part once", () => {
    const day: DayData = {
      date: "2026-12-04",
      morning: { energy: 5, completedAt: "t" },
      evening: { energy: 5 },
      sleep: { durationMinutes: 400, quality: 6 },
      hydration: { amountMl: 250 },
    };
    expect(rewardsFor(day, 1)).toEqual([
      { id: "2026-12-04_morning", coins: COINS.checkIn },
      { id: "2026-12-04_sleep", coins: COINS.sleep },
      { id: "2026-12-04_water", coins: COINS.water },
      { id: "2026-12-04_meal_1", coins: COINS.meal },
    ]);
  });

  it("pays for three meals at most, and not for water taken back to zero", () => {
    const rewards = rewardsFor({ date: "2026-12-04", hydration: { amountMl: 0 } }, 7);
    expect(rewards.map((reward) => reward.id)).toEqual(["2026-12-04_meal_1", "2026-12-04_meal_2", "2026-12-04_meal_3"]);
  });
});

describe("suggestions", () => {
  const day = (offset: number, rest: Partial<DayData>): DayData => ({ date: addDays("2026-12-04", -offset), ...rest });

  it("asks for a check-in when today has none", () => {
    expect(suggest([], "2026-12-04")).toEqual({ wellness: [], dataCompleteness: ["check_in.complete_daily_check_in"] });
  });

  it("says nothing from fewer than three values", () => {
    const week = [day(0, { sleep: { durationMinutes: 200, quality: 2 }, morning: { stress: 10, completedAt: "t" } }), day(1, { sleep: { durationMinutes: 200, quality: 2 } })];
    expect(suggest(week, "2026-12-04")).toEqual({ wellness: [], dataCompleteness: [] });
  });

  it("orders rest, pause, routine, water", () => {
    const tired = { sleep: { durationMinutes: 300, quality: 4 }, morning: { stress: 8, energy: 3, completedAt: "t" }, hydration: { amountMl: 500 } };
    const week = [day(0, tired), day(1, tired), day(2, tired)];
    expect(suggest(week, "2026-12-04").wellness).toEqual([
      "sleep_recovery.protect_rest_time",
      "stress.schedule_short_pause",
      "energy_routine.keep_routine_gentle",
      "hydration.keep_water_within_reach",
    ]);
  });

  it("stays quiet when the week went well", () => {
    const well = { sleep: { durationMinutes: 480, quality: 8 }, evening: { stress: 3, energy: 7, completedAt: "t" }, hydration: { amountMl: 2000 } };
    expect(suggest([day(0, well), day(1, well), day(2, well)], "2026-12-04")).toEqual({ wellness: [], dataCompleteness: [] });
  });
});
