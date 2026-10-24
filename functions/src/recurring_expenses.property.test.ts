import { describe, it, expect } from "vitest";
import * as fc from "fast-check";
import { calculateNextExecutionDate } from "./recurring_expenses";

/**
 * Property 4: Next execution date calculation
 *
 * For any valid date and frequency:
 * - daily: returns date + 1 day
 * - weekly: returns date + 7 days
 * - bi-weekly: returns date + 14 days
 * - monthly: returns same day-of-month in next month, clamped to month end
 *
 * **Validates: Requirements 4.4, 5.2**
 */
describe("Feature: notifications-smart-alerts, Property 4: Next execution date calculation", () => {
  // Arbitrary for generating valid dates within a reasonable range
  const dateArb = fc.date({
    min: new Date(2000, 0, 1),
    max: new Date(2099, 11, 31),
  }).filter((d) => !isNaN(d.getTime()));

  const frequencyArb = fc.constantFrom(
    "daily" as const,
    "weekly" as const,
    "bi-weekly" as const,
    "monthly" as const
  );

  it("daily frequency adds exactly 1 day", () => {
    fc.assert(
      fc.property(dateArb, (date) => {
        const result = calculateNextExecutionDate(date, "daily");
        const expected = new Date(date.getTime());
        expected.setDate(expected.getDate() + 1);

        expect(result.getTime()).toBe(expected.getTime());
      }),
      { numRuns: 200 }
    );
  });

  it("weekly frequency adds exactly 7 days", () => {
    fc.assert(
      fc.property(dateArb, (date) => {
        const result = calculateNextExecutionDate(date, "weekly");
        const expected = new Date(date.getTime());
        expected.setDate(expected.getDate() + 7);

        expect(result.getTime()).toBe(expected.getTime());
      }),
      { numRuns: 200 }
    );
  });

  it("bi-weekly frequency adds exactly 14 days", () => {
    fc.assert(
      fc.property(dateArb, (date) => {
        const result = calculateNextExecutionDate(date, "bi-weekly");
        const expected = new Date(date.getTime());
        expected.setDate(expected.getDate() + 14);

        expect(result.getTime()).toBe(expected.getTime());
      }),
      { numRuns: 200 }
    );
  });

  it("monthly frequency returns same day-of-month in next month when day <= 28", () => {
    // Generate dates where the day exists in every month (day <= 28)
    const safeDateArb = fc
      .tuple(
        fc.integer({ min: 2000, max: 2099 }),
        fc.integer({ min: 0, max: 11 }),
        fc.integer({ min: 1, max: 28 })
      )
      .map(([year, month, day]) => new Date(year, month, day));

    fc.assert(
      fc.property(safeDateArb, (date) => {
        const result = calculateNextExecutionDate(date, "monthly");

        // Should be in the next month
        const expectedMonth = (date.getMonth() + 1) % 12;
        const expectedYear =
          date.getMonth() === 11
            ? date.getFullYear() + 1
            : date.getFullYear();

        expect(result.getMonth()).toBe(expectedMonth);
        expect(result.getFullYear()).toBe(expectedYear);
        // Day should be preserved when <= 28
        expect(result.getDate()).toBe(date.getDate());
      }),
      { numRuns: 200 }
    );
  });

  it("monthly frequency clamps to month end for months with fewer days", () => {
    // Generate dates on days 29, 30, 31 that may need clamping
    const highDayDateArb = fc
      .tuple(
        fc.integer({ min: 2000, max: 2099 }),
        fc.integer({ min: 0, max: 11 }),
        fc.integer({ min: 29, max: 31 })
      )
      .filter(([year, month, day]) => {
        // Only keep valid dates (e.g., day 31 doesn't exist in April)
        const lastDay = new Date(year, month + 1, 0).getDate();
        return day <= lastDay;
      })
      .map(([year, month, day]) => new Date(year, month, day));

    fc.assert(
      fc.property(highDayDateArb, (date) => {
        const result = calculateNextExecutionDate(date, "monthly");

        // Should be in the next month
        const expectedMonth = (date.getMonth() + 1) % 12;
        const expectedYear =
          date.getMonth() === 11
            ? date.getFullYear() + 1
            : date.getFullYear();

        expect(result.getMonth()).toBe(expectedMonth);
        expect(result.getFullYear()).toBe(expectedYear);

        // Day should be clamped to the last day of the target month
        const lastDayOfTargetMonth = new Date(
          expectedYear,
          expectedMonth + 1,
          0
        ).getDate();
        const expectedDay = Math.min(date.getDate(), lastDayOfTargetMonth);
        expect(result.getDate()).toBe(expectedDay);
      }),
      { numRuns: 200 }
    );
  });

  it("result is always in the future relative to input for all frequencies", () => {
    fc.assert(
      fc.property(dateArb, frequencyArb, (date, frequency) => {
        const result = calculateNextExecutionDate(date, frequency);
        expect(result.getTime()).toBeGreaterThan(date.getTime());
      }),
      { numRuns: 200 }
    );
  });

  it("does not mutate the input date", () => {
    fc.assert(
      fc.property(dateArb, frequencyArb, (date, frequency) => {
        const originalTime = date.getTime();
        calculateNextExecutionDate(date, frequency);
        expect(date.getTime()).toBe(originalTime);
      }),
      { numRuns: 200 }
    );
  });
});
