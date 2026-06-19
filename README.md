# split-merge-positions

A self-contained Solidity contract for NFT-style positions that can be split into equal parts or merged into one position. Ownership, approvals, unit balances, and view helpers live in a single file.

## Quick start

Compile with solc 0.8.20 or newer:

```sh
./scripts/compile.sh
```

The compile script writes `build/PositionSplitMerge.bin` and `build/PositionSplitMerge.abi`.

A typical run prints:

```text
solc, the solidity compiler commandline interface
Version: 0.8.24+commit.e11b9ed9.Linux.g++
compiled PositionSplitMerge.sol
```

## How it works

Each position is a token id with a unit count and an owner. `split(id, parts)` burns the source position and mints `parts` new positions with equal units. `merge(ids)` burns every input position and mints one position whose units are the sum.

The contract keeps the normal NFT approval surface: `approve`, `setApprovalForAll`, and `transferFrom`. Split and merge both check that the caller owns the position or is approved for it.

## API reference

| Function | Purpose |
| --- | --- |
| `mint(to, units)` | Admin-only creation of a position. |
| `split(id, parts)` | Split one position into equal parts. |
| `merge(ids)` | Merge two or more positions owned by the same address. |
| `previewSplit(id, parts)` | View the unit size a split would produce. |
| `previewMerge(ids)` | View the owner and total units a merge would produce. |
| `positionOf(id)` | Return owner, units, creation time, and active flag. |
| `setLimits(parts, batch)` | Admin-only update of split and merge bounds. |
| `setPaused(value)` | Admin-only pause switch for split and merge. |

## Examples

Split a 12-unit position into three parts:

```solidity
uint256[] memory ids = ledger.split(12, 3);
// ids now refer to three positions with 4 units each
```

Merge those parts back:

```solidity
uint256 merged = ledger.merge(ids);
// merged refers to one position with 12 units
```

## Project layout

- `PositionSplitMerge.sol` contains the complete contract.
- `scripts/compile.sh` runs solc and writes build artifacts.
- `docs/gas-and-storage.md` records storage and gas notes.
- `docs/deployment-checklist.md` covers deployment checks.

## Development and tests

Run the compile script before reviewing changes:

```sh
./scripts/compile.sh
```

The contract has no imports and no external dependencies. It compiles with `solc --bin --abi` on 0.8.20 and newer.

## Limits and license

Split requires equal unit division and at least two parts. Merge accepts two to `maxMergeBatch` positions from one owner. The default bounds are 32 parts and 16 merged positions.

Released under the MIT license.
