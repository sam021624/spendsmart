/**
 * All 40 iPhone 16 Plus simulator screenshots, in chronological order.
 * Each entry carries a short label used as chapter context.
 */
export interface Screenshot {
  src: string;
  label: string;
}

// Remotion resolves static assets via import() or require() — we use
// the raw filename strings here and resolve them with `staticFile` at
// render time.
const PREFIX = "Simulator Screenshot - iPhone 16 Plus - 2026-08-31 at ";

function s(time: string, label: string): Screenshot {
  return { src: `${PREFIX}${time}.png`, label };
}

export const SCREENSHOTS: Screenshot[] = [
  // ── Onboarding ──────────────────────────────────────────────────────────
  s("11.34.49", "Onboarding · Manage Expenses"),
  s("11.34.55", "Onboarding · Track Budgets"),
  s("11.34.59", "Onboarding · Smart Insights"),
  s("11.35.04", "Onboarding · Get Started"),

  // ── Wallet / Home ────────────────────────────────────────────────────────
  s("11.35.33", "Wallet · Account Overview"),
  s("11.35.38", "Wallet · Cash Account"),
  s("11.35.40", "Wallet · Transfer"),
  s("11.35.42", "Wallet · Add Account"),
  s("11.35.43", "Wallet · Success Toast"),

  // ── Budget ───────────────────────────────────────────────────────────────
  s("11.35.47", "Budget · Envelope List"),
  s("11.35.51", "Budget · Envelope Detail"),
  s("11.35.54", "Budget · Add Expense"),
  s("11.35.59", "Budget · Expense Logged"),

  // ── Plan / Savings ───────────────────────────────────────────────────────
  s("11.36.00", "Plan · Savings Goals"),
  s("11.36.03", "Plan · Goal Detail"),
  s("11.36.05", "Plan · Recurring Expenses"),
  s("11.36.07", "Plan · Add Recurring"),

  // ── History ──────────────────────────────────────────────────────────────
  s("11.36.10", "History · Transaction List"),
  s("11.36.15", "History · Filter"),
  s("11.36.19", "History · Export CSV"),
  s("11.36.22", "History · Search"),

  // ── Insights ─────────────────────────────────────────────────────────────
  s("11.36.26", "Insights · Overview"),
  s("11.36.29", "Insights · Spending Chart"),
  s("11.36.33", "Insights · Budget Tips"),
  s("11.36.36", "Insights · AI Suggestion"),

  // ── Profile / Settings ───────────────────────────────────────────────────
  s("11.36.42", "Profile · Settings"),
  s("11.36.47", "Profile · Dark Mode"),
  s("11.36.50", "Profile · Notifications"),
  s("11.36.54", "Profile · Security"),
  s("11.36.58", "Profile · Change Password"),
  s("11.37.09", "Profile · Activity Log"),

  // ── AI Expense Logger ────────────────────────────────────────────────────
  s("11.42.45", "AI Logger · Empty State"),
  s("11.42.52", "AI Logger · Chat Prompt"),
  s("11.43.07", "AI Logger · AI Response"),
  s("11.43.13", "AI Logger · Feature List"),
  s("11.43.19", "AI Logger · Expense Logged"),
  s("11.43.36", "AI Logger · Confirmation"),

  // ── Bank Integration ─────────────────────────────────────────────────────
  s("11.44.47", "Bank · Connect Account"),
  s("11.44.53", "Bank · GCash Login"),
  s("11.44.58", "Bank · Guides"),
];

/** Groups of screenshots that belong to the same video chapter */
export interface Chapter {
  title: string;
  subtitle: string;
  indices: number[]; // indexes into SCREENSHOTS
}

export const CHAPTERS: Chapter[] = [
  {
    title: "Track Every Peso",
    subtitle: "Multiple wallets. Real-time balances.",
    indices: [0, 1, 2, 3],
  },
  {
    title: "Smart Budgeting",
    subtitle: "Envelope budgeting that actually works.",
    indices: [4, 5, 6, 7, 8, 9, 10, 11, 12],
  },
  {
    title: "Plan & Save",
    subtitle: "Goals, recurring expenses, and savings goals.",
    indices: [13, 14, 15, 16],
  },
  {
    title: "Full History",
    subtitle: "Filter, search, and export your transactions.",
    indices: [17, 18, 19, 20],
  },
  {
    title: "AI-Powered Insights",
    subtitle: "Log expenses in plain language with AI.",
    indices: [21, 22, 23, 24, 32, 33, 34, 35],
  },
  {
    title: "Bank Integration",
    subtitle: "Connect GCash, BPI, and more.",
    indices: [36, 37, 38, 39],
  },
];
