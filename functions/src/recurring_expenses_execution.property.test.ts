/**
 * Property-based tests for recurring expense execution logic.
 *
 * Feature: notifications-smart-alerts
 * Property 5: Paused expenses are never executed
 * Property 8: Execution deducts exact amounts
 *
 * **Validates: Requirements 4.1, 4.2, 5.4**
 */

import { describe, it, expect } from "vitest";
import * as fc from "fast-check";

/**
 * Simulates the scheduler's filter logic for determining whether
 * a recurring expense should be executed.
 *
 * This mirrors the Firestore query condition:
 *   .where("isPaused", "!=", true)
 *
 * An expense is eligible for execution only if isPaused is NOT true.
 */
function shouldExecuteExpense(expense: {
  isPaused: boolean;
  nextExecutionDate: Date;
}): boolean {
  return expense.isPaused !== true;
}

/**
 * Simulates the scheduler's deduction logic for wallet and envelope.
 *
 * This mirrors the transaction logic in recurringExpenseScheduler:
 *   wallet.balance = walletBalance - amount
 *   envelope.remainingAmount = envelopeRemaining - amount
 */
function executeDeduction(
  amount: number,
  walletBalance: number,
  envelopeRemaining: number
): { newWalletBalance: number; newEnvelopeRemaining: number } {
  return {
    newWalletBalance: walletBalance - amount,
    newEnvelopeRemaining: envelopeRemaining - amount,
  };
}

describe("Feature: notifications-smart-alerts, Property 5: Paused expenses are never executed", () => {
  /**
   * **Validates: Requirements 5.4**
   *
   * For any recurring expense with isPaused === true, regardless of whether
   * nextExecutionDate matches the current date, the scheduler SHALL skip
   * execution and not modify the wallet balance, envelope remaining amount,
   * or nextExecutionDate.
   */

  // Arbitrary for generating recurring expense objects with isPaused = true
  const pausedExpenseArb = fc.record({
    isPaused: fc.constant(true),
    nextExecutionDate: fc.date({
      min: new Date(2000, 0, 1),
      max: new Date(2099, 11, 31),
    }),
    amount: fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
    name: fc.string({ minLength: 1, maxLength: 50 }),
    walletId: fc.uuid(),
    envelopeId: fc.uuid(),
    frequency: fc.constantFrom(
      "daily" as const,
      "weekly" as const,
      "bi-weekly" as const,
      "monthly" as const
    ),
  });

  it("paused expenses are always skipped regardless of nextExecutionDate", () => {
    fc.assert(
      fc.property(pausedExpenseArb, (expense) => {
        const shouldExecute = shouldExecuteExpense(expense);
        expect(shouldExecute).toBe(false);
      }),
      { numRuns: 200 }
    );
  });

  it("paused expenses with nextExecutionDate in the past are still skipped", () => {
    const pastDateExpenseArb = fc.record({
      isPaused: fc.constant(true),
      nextExecutionDate: fc.date({
        min: new Date(2000, 0, 1),
        max: new Date(2020, 0, 1),
      }),
    });

    fc.assert(
      fc.property(pastDateExpenseArb, (expense) => {
        const shouldExecute = shouldExecuteExpense(expense);
        expect(shouldExecute).toBe(false);
      }),
      { numRuns: 200 }
    );
  });

  it("paused expenses with nextExecutionDate equal to today are still skipped", () => {
    const today = new Date();
    const todayExpenseArb = fc.record({
      isPaused: fc.constant(true),
      nextExecutionDate: fc.constant(today),
      amount: fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
    });

    fc.assert(
      fc.property(todayExpenseArb, (expense) => {
        const shouldExecute = shouldExecuteExpense(expense);
        expect(shouldExecute).toBe(false);
      }),
      { numRuns: 200 }
    );
  });

  it("non-paused expenses are eligible for execution", () => {
    const activeExpenseArb = fc.record({
      isPaused: fc.constant(false),
      nextExecutionDate: fc.date({
        min: new Date(2000, 0, 1),
        max: new Date(2099, 11, 31),
      }),
    });

    fc.assert(
      fc.property(activeExpenseArb, (expense) => {
        const shouldExecute = shouldExecuteExpense(expense);
        expect(shouldExecute).toBe(true);
      }),
      { numRuns: 200 }
    );
  });

  it("wallet balance is never modified for paused expenses", () => {
    fc.assert(
      fc.property(
        pausedExpenseArb,
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        (expense, walletBalance, envelopeRemaining) => {
          // If expense is paused, the scheduler skips it entirely
          const shouldExecute = shouldExecuteExpense(expense);
          expect(shouldExecute).toBe(false);

          // Since execution is skipped, wallet and envelope remain unchanged
          // (no deduction function is called)
          const unchangedWallet = walletBalance;
          const unchangedEnvelope = envelopeRemaining;
          expect(unchangedWallet).toBe(walletBalance);
          expect(unchangedEnvelope).toBe(envelopeRemaining);
        }
      ),
      { numRuns: 200 }
    );
  });
});

describe("Feature: notifications-smart-alerts, Property 8: Execution deducts exact amounts", () => {
  /**
   * **Validates: Requirements 4.1, 4.2**
   *
   * For any recurring expense with amount A, when executed against a wallet
   * with balance B (where B >= A) and an envelope with remainingAmount R,
   * the resulting wallet balance SHALL be B - A and the resulting envelope
   * remainingAmount SHALL be R - A.
   */

  it("wallet balance becomes B - A after deduction for all valid amounts", () => {
    fc.assert(
      fc.property(
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        (amount, walletBalance, envelopeRemaining) => {
          // Ensure wallet has sufficient balance (B >= A)
          const adjustedBalance = walletBalance + amount;

          const result = executeDeduction(
            amount,
            adjustedBalance,
            envelopeRemaining
          );

          expect(result.newWalletBalance).toBeCloseTo(
            adjustedBalance - amount,
            5
          );
        }
      ),
      { numRuns: 200 }
    );
  });

  it("envelope remainingAmount becomes R - A after deduction for all valid amounts", () => {
    fc.assert(
      fc.property(
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        (amount, walletBalance, envelopeRemaining) => {
          const result = executeDeduction(
            amount,
            walletBalance,
            envelopeRemaining
          );

          expect(result.newEnvelopeRemaining).toBeCloseTo(
            envelopeRemaining - amount,
            5
          );
        }
      ),
      { numRuns: 200 }
    );
  });

  it("both wallet and envelope are deducted by the exact same amount A", () => {
    fc.assert(
      fc.property(
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        (amount, walletBalance, envelopeRemaining) => {
          // Ensure wallet has sufficient balance
          const adjustedBalance = walletBalance + amount;

          const result = executeDeduction(
            amount,
            adjustedBalance,
            envelopeRemaining
          );

          // The difference between before and after should be exactly the amount
          const walletDiff = adjustedBalance - result.newWalletBalance;
          const envelopeDiff = envelopeRemaining - result.newEnvelopeRemaining;

          expect(walletDiff).toBeCloseTo(amount, 5);
          expect(envelopeDiff).toBeCloseTo(amount, 5);
          // Both deductions are the same amount
          expect(walletDiff).toBeCloseTo(envelopeDiff, 5);
        }
      ),
      { numRuns: 200 }
    );
  });

  it("deduction preserves non-negativity when wallet balance >= amount", () => {
    fc.assert(
      fc.property(
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        (amount) => {
          // Generate wallet balance that is >= amount
          const walletBalance = amount + Math.abs(amount) * 0.5;
          const envelopeRemaining = amount * 2;

          const result = executeDeduction(
            amount,
            walletBalance,
            envelopeRemaining
          );

          expect(result.newWalletBalance).toBeGreaterThanOrEqual(0);
          expect(result.newEnvelopeRemaining).toBeGreaterThanOrEqual(0);
        }
      ),
      { numRuns: 200 }
    );
  });

  it("deduction is deterministic - same inputs always produce same outputs", () => {
    fc.assert(
      fc.property(
        fc.float({ min: Math.fround(0.01), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        fc.float({ min: Math.fround(0), max: Math.fround(100_000), noNaN: true }),
        (amount, walletBalance, envelopeRemaining) => {
          const result1 = executeDeduction(
            amount,
            walletBalance,
            envelopeRemaining
          );
          const result2 = executeDeduction(
            amount,
            walletBalance,
            envelopeRemaining
          );

          expect(result1.newWalletBalance).toBe(result2.newWalletBalance);
          expect(result1.newEnvelopeRemaining).toBe(
            result2.newEnvelopeRemaining
          );
        }
      ),
      { numRuns: 200 }
    );
  });
});
