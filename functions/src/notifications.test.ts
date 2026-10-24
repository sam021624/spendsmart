import { describe, it, expect } from "vitest";
import * as fc from "fast-check";
import { checkThresholdCrossing } from "./notifications";

/**
 * Property-based tests for checkThresholdCrossing
 *
 * Feature: notifications-smart-alerts
 * Validates: Requirements 1.1, 1.2, 1.3, 2.1, 2.2, 2.3
 */

// Helper arbitraries using integers to avoid floating-point boundary issues.
// We generate amounts in cents and convert to dollars for clean arithmetic.

// Positive budget amount (1 to 100000)
const budgetAmountArb = fc.integer({ min: 100, max: 10000000 }).map((v) => v / 100);

// Envelope name
const nameArb = fc.string({ minLength: 1, maxLength: 20 });

describe("checkThresholdCrossing - Property Tests", () => {
  /**
   * Property 1: Threshold crossing detection
   *
   * For any envelope with budgetAmount > 0, and any before/after state pair where
   * before.remainingAmount / before.budgetAmount > 0.2 AND
   * after.remainingAmount / after.budgetAmount <= 0.2,
   * the function SHALL return a result indicating the 80% threshold was crossed.
   *
   * Similarly, for any before/after pair where before.remainingAmount > 0 AND
   * after.remainingAmount <= 0, it SHALL return a result indicating the 100% threshold was crossed.
   *
   * **Validates: Requirements 1.1, 1.2, 2.1, 2.2**
   */
  describe("Property 1: Threshold crossing detection", () => {
    it("detects 80% threshold crossing for any valid before/after pair that crosses the boundary", () => {
      fc.assert(
        fc.property(
          // Generate budget as an integer (avoids float division issues)
          fc.integer({ min: 100, max: 100000 }),
          // beforeRemainingPercent: 21-100 (remaining is > 20% of budget, i.e. usage < 80%)
          fc.integer({ min: 22, max: 100 }),
          // afterRemainingPercent: -50 to 19 (remaining is <= 20% of budget, i.e. usage >= 80%)
          fc.integer({ min: -50, max: 19 }),
          nameArb,
          (budget, beforePct, afterPct, name) => {
            // Use exact integer budget to avoid floating-point division issues
            // beforeRemaining/budget > 0.2 guaranteed because beforePct >= 22
            const beforeRemaining = (beforePct / 100) * budget;
            // afterRemaining/budget <= 0.2 guaranteed because afterPct <= 19
            const afterRemaining = (afterPct / 100) * budget;

            const before = { budgetAmount: budget, remainingAmount: beforeRemaining };
            const after = { budgetAmount: budget, remainingAmount: afterRemaining, name };

            const results = checkThresholdCrossing(before, after);

            // Should detect 80% threshold crossing
            const has80 = results.some(
              (r) => r.level === 80 && r.thresholdCrossed === true
            );
            expect(has80).toBe(true);
          }
        ),
        { numRuns: 200 }
      );
    });

    it("detects 100% threshold crossing when remaining transitions from positive to zero or negative", () => {
      fc.assert(
        fc.property(
          fc.integer({ min: 100, max: 100000 }),
          // before remaining > 0 (at least 1 cent)
          fc.integer({ min: 1, max: 100000 }),
          // after remaining <= 0
          fc.integer({ min: -100000, max: 0 }),
          nameArb,
          (budget, beforeRemaining, afterRemaining, name) => {
            const before = { budgetAmount: budget, remainingAmount: beforeRemaining };
            const after = { budgetAmount: budget, remainingAmount: afterRemaining, name };

            const results = checkThresholdCrossing(before, after);

            // Should detect 100% threshold crossing
            const has100 = results.some(
              (r) => r.level === 100 && r.thresholdCrossed === true
            );
            expect(has100).toBe(true);
          }
        ),
        { numRuns: 200 }
      );
    });

    it("returns correct envelope name in all results", () => {
      fc.assert(
        fc.property(
          fc.integer({ min: 100, max: 100000 }),
          fc.integer({ min: 22, max: 100 }),
          fc.integer({ min: -50, max: 19 }),
          fc.string({ minLength: 1, maxLength: 50 }),
          (budget, beforePct, afterPct, name) => {
            const beforeRemaining = (beforePct / 100) * budget;
            const afterRemaining = (afterPct / 100) * budget;

            const before = { budgetAmount: budget, remainingAmount: beforeRemaining };
            const after = { budgetAmount: budget, remainingAmount: afterRemaining, name };

            const results = checkThresholdCrossing(before, after);

            // All results should have the correct envelope name
            for (const result of results) {
              expect(result.envelopeName).toBe(name);
            }
          }
        ),
        { numRuns: 100 }
      );
    });
  });

  /**
   * Property 2: No duplicate alerts when threshold already crossed
   *
   * For any envelope where the before state already has usage >= 80%
   * (i.e., before.remainingAmount / before.budgetAmount <= 0.2),
   * the function SHALL NOT indicate an 80% crossing regardless of the after state.
   *
   * Similarly, for any envelope where before.remainingAmount <= 0,
   * it SHALL NOT indicate a 100% crossing.
   *
   * **Validates: Requirements 1.3, 2.3**
   */
  describe("Property 2: No duplicate alerts when threshold already crossed", () => {
    it("does NOT fire 80% alert when before state is already past 80% threshold", () => {
      fc.assert(
        fc.property(
          fc.integer({ min: 100, max: 100000 }),
          // beforeRemainingPercent: -50 to 19 (remaining <= 19% of budget, clearly past 80% usage)
          fc.integer({ min: -50, max: 19 }),
          // afterRemainingPercent: any value
          fc.integer({ min: -100, max: 100 }),
          nameArb,
          (budget, beforePct, afterPct, name) => {
            // beforeRemaining/budget <= 0.19 < 0.2, so before is already past threshold
            const beforeRemaining = (beforePct / 100) * budget;
            const afterRemaining = (afterPct / 100) * budget;

            const before = { budgetAmount: budget, remainingAmount: beforeRemaining };
            const after = { budgetAmount: budget, remainingAmount: afterRemaining, name };

            const results = checkThresholdCrossing(before, after);

            // Should NOT have an 80% threshold crossing
            const has80 = results.some(
              (r) => r.level === 80 && r.thresholdCrossed === true
            );
            expect(has80).toBe(false);
          }
        ),
        { numRuns: 200 }
      );
    });

    it("does NOT fire 100% alert when before remaining is already <= 0", () => {
      fc.assert(
        fc.property(
          fc.integer({ min: 100, max: 100000 }),
          // before remaining <= 0 (already exhausted)
          fc.integer({ min: -100000, max: 0 }),
          // after remaining: any value
          fc.integer({ min: -100000, max: 100000 }),
          nameArb,
          (budget, beforeRemaining, afterRemaining, name) => {
            const before = { budgetAmount: budget, remainingAmount: beforeRemaining };
            const after = { budgetAmount: budget, remainingAmount: afterRemaining, name };

            const results = checkThresholdCrossing(before, after);

            // Should NOT have a 100% threshold crossing
            const has100 = results.some(
              (r) => r.level === 100 && r.thresholdCrossed === true
            );
            expect(has100).toBe(false);
          }
        ),
        { numRuns: 200 }
      );
    });

    it("returns empty array when budgetAmount is 0 (division by zero guard)", () => {
      fc.assert(
        fc.property(
          fc.integer({ min: -100000, max: 100000 }),
          fc.integer({ min: -100000, max: 100000 }),
          nameArb,
          (beforeRemaining, afterRemaining, name) => {
            // Test with budgetAmount = 0
            const results = checkThresholdCrossing(
              { budgetAmount: 0, remainingAmount: beforeRemaining },
              { budgetAmount: 0, remainingAmount: afterRemaining, name }
            );
            expect(results).toEqual([]);
          }
        ),
        { numRuns: 100 }
      );
    });
  });
});
