# Currency detection and auto-conversion to PHP in `parseExpenseChat`

Two commits add a currency detection and conversion pipeline to `parseExpenseChat`. When a user message contains a recognized foreign currency amount, the Cloud Function fetches live rates from open.er-api.com, converts to PHP, rewrites the message with the PHP value, and appends an explanatory note to the system prompt so the AI model sees only pesos. The change is wrapped in a `try/catch` so any failure (network, bad API response, missing rate) silently falls through and the original message is used unchanged.

Watch for: the non-global regex flag means a message with two currency amounts converts only the first and leaves the second raw — the AI will see a partially-converted message and may extract the wrong value (possible). The `won` keyword for KRW introduces minor ambiguity when a number immediately precedes the word in non-currency contexts (confirmed, but narrow). The conversion formula `amount * (phpPerUsd / rateForSource)` is mathematically correct (confirmed). Build recorded as `tsc exits 0` in both commit messages.

**Verdict**: NEEDS_CHANGES

---

## High-level view

The conversion formula is correct. The open.er-api.com API returns all rates with USD as the base, so `rates.PHP / rates[sourceCurrency]` correctly cross-rates any supported currency to PHP, verified numerically for USD, EUR, GBP, JPY, and SGD.

The regex patterns are largely correct, but the non-global flag on each pattern combined with a single `.replace()` call means messages containing two currency amounts only rewrite the first. The AI then receives a message with one PHP value and one raw foreign symbol, making it likely to extract the wrong final amount for multi-amount inputs.

The `won` keyword for KRW requires the digit to precede the word (`500 won`), which prevents "I won 500 raffle" from matching. The risk is narrow but the ambiguity is worth a code comment.

The graceful degradation is correct: `systemPromptCurrencyNote` is declared as `""` before the `try` block and assigned only on successful conversion. A throw at any point inside the block leaves both `message` and the system prompt note in their pre-conversion state.

The module-level `rateCache` is per-instance memory, explicitly documented as a known trade-off. Within a warm instance, a concurrent double-fetch race results in both callers receiving valid rates with the second write winning — no correctness issue.

---

<details>
<summary>Issues (2)</summary>

1. **Non-global regex drops second currency amount** — `message.replace(fx.re, ...)` only replaces the first match because the regex carries no `/g` flag. A message like "bought $50 coffee and $30 pastry" produces "bought ₱2805.00 [converted from 50 USD] coffee and $30 pastry". The AI sees the unconverted `$30` and may extract 30 as the expense amount rather than the correct converted value. Either rewrite all occurrences (add `/g` flag or loop) or document that only the first currency mention is converted and the AI is expected to ignore the raw remainder.

2. **`won` keyword ambiguity** — The KRW pattern `/(\d+(?:\.\d+)?)\s*(?:won|krw|korean\s+won)\b/i` fires on any digit-then-"won" sequence. The word-order requirement (digit must precede "won") prevents "I won 500 raffle" from matching, but "paid 500 won" in a non-KRW context would convert spuriously. Low severity for a PH-focused app, but the pattern should carry a comment noting the accepted trade-off.

</details>

---

<details>
<summary>Details</summary>

### Non-global replace drops second currency mention

`detectForeignCurrency` returns the first matched `RegExp` object; all patterns are compiled without `/g`. When `.replace(fx.re, ...)` is called on the message, JavaScript's non-global replace stops after the first match:

```
Input:  "bought $50 coffee and $30 pastry"
Output: "bought ₱2805.00 [converted from 50 USD] coffee and $30 pastry"
```

The system prompt note says "the user mentioned 50 USD, converted to ₱2805.00", but the raw `$30` in the user message gives the model a second numeric anchor. Whether the model picks up the correct converted value or the raw `$30` as the expense amount is non-deterministic.

### Regex coverage and the `won` keyword

USD, EUR, and GBP symbol branches carry `(?!\w)` to prevent spurious matches on digit-less `$` in template strings or quoted UI labels — confirmed: `$var` and `$100abc` do not match.

The KRW `won` keyword requires the digit to come first, so "I won 500 raffle" does not fire. "500 won" and "paid 500 won" correctly extract `500`. The remaining ambiguity is narrow, but the pattern should carry a comment.

The zero-rate guard `if (!phpPerUsd || !rateForSource)` catches a hypothetical `"PHP": 0` response (falsy) in addition to a missing key, throwing rather than producing an infinite converted value.

</details>

---

<details>
<summary>File map</summary>

- `functions/src/ai.ts` — added `rateCache`, `RATE_CACHE_TTL_MS`, `detectForeignCurrency()`, `getExchangeRates()`, and the detection+conversion block inside `parseExpenseChat`; no other functions changed.

Full diff: `git diff 36702a0..HEAD -- functions/src/ai.ts`

</details>
