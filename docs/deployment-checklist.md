# Deployment checklist

## Before deployment

- Confirm the compiler version is 0.8.20 or newer.
- Run `./scripts/compile.sh` and keep the generated ABI.
- Review `maxParts` and `maxMergeBatch` for the expected position sizes.
- Decide whether the deployer account should remain the admin.

## Deployment

1. Deploy `PositionSplitMerge.sol` with no constructor arguments.
2. Record the deployed address and the deployment block.
3. Verify the source and constructor settings with the chosen explorer.
4. Read back `admin`, `maxParts`, and `maxMergeBatch`.

## Post-deployment checks

- Mint a small test position from the admin account.
- Split it into two parts and confirm the new ids.
- Merge the parts and confirm the restored unit count.
- Approve an operator and verify that split and merge still respect approval.
- Pause the contract and confirm split and merge revert.

## Operational handoff

- Document who can call `mint`, `setLimits`, `setPaused`, and `changeAdmin`.
- Keep the ABI next to the deployment address in the release notes.
- Re-run the compile script after any source change.
