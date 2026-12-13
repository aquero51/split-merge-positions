# Integration notes

## Reading state

Use `positionOf(id)` when a client needs owner, units, creation time, and active flag in one call. Use `unitsOf(id)` when only the unit count is needed.

`previewSplit(id, parts)` and `previewMerge(ids)` repeat the state-changing validation rules. They are safe to call before building a transaction.

## Building transactions

Split and merge both accept the caller as owner or approved operator. An operator approval applies to every position owned by the approving address.

The contract does not emit a separate approval event on burn. Clear client-side approval caches when a position is split or merged.

## Common reverts

- `InvalidParts` means the part count is outside the current bounds.
- `UnitsNotDivisible` means the source units cannot be divided evenly.
- `MixedOwners` means a merge input belongs to a different address.
- `DuplicateId` means the same id appears twice in one merge call.
