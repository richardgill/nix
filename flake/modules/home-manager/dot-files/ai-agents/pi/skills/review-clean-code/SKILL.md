---
name: review-clean-code
description: Review a Git diff for clean-code issues with Jev.
---

1. From the repo, run `node "$SKILL_DIR/prompt.ts"` (`SKILL_DIR` is this skill’s directory).
2. Fill the placeholders as described. Run the generated code in codemode. For large output, run complete blocks with the `const jev` line.
3. Make suggestions only for issues Jev marks `candidate`. Verify each candidate against the diff and drop it if the issue is not new or materially worse. Do not add findings from your own review. List verified issues as `a.`, `b.`, `c.`, with the relevant code, file paths, and line numbers. Report skipped checks and `insufficient` results separately as gaps, not suggestions.

## Example

a. **Checkout decides free shipping twice**

   `./src/pricing/quote.ts:19-20` calculates shipping and includes it in the total. Amounts are in cents:

   ```ts
   const shipping = subtotal >= FREE_SHIPPING_AT ? 0 : 700;
   return { subtotal, shipping, total: subtotal + shipping };
   ```

   `./src/routes/checkout.ts:36-39` uses that total but checks the threshold again for the UI:

   ```ts
   const cart = await loadCart(cartId);
   const quote = quoteCart(cart);
   const freeShipping = quote.subtotal >= FREE_SHIPPING_AT;
   return json({ total: quote.total, freeShipping });
   ```

   If pricing adds another way to qualify, the label can disagree with the quote. Use `freeShipping: quote.shipping === 0` so checkout follows the quote’s decision.
