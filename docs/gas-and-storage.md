# Gas and storage notes

## Storage layout

The contract stores one `Position` struct per token id:

- `units` is a full `uint256` and dominates the slot cost.
- `createdAt` is packed with the active flag.
- Owner balances and approvals are separate mappings.

Token ids start at 1. A zero owner means the id is unknown or burned.

## Split costs

`split(id, parts)` performs one burn and `parts` mints. Gas grows linearly with the part count because each mint writes owner, balance, position, and transfer event data. The default cap of 32 parts keeps a single call within a predictable block budget.

Equal division is checked before any state change, so a failed split costs only the view and revert path.

## Merge costs

`merge(ids)` burns every input and mints one output. The nested duplicate check is bounded by `maxMergeBatch`, which defaults to 16. Duplicate detection is intentional: it prevents the same unit balance from being counted twice.

## View helpers

`previewSplit` and `previewMerge` mirror the state-changing checks without writing storage. They are useful for clients that build transactions from a wallet or script.

## Operational notes

- Keep `maxParts` and `maxMergeBatch` conservative on high-traffic deployments.
- Pausing blocks split and merge but leaves transfers and views available.
- Admin changes should use a controlled account because minting is admin-only.
