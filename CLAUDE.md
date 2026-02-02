# Claude Code — clawdhash

## Project Overview

clawdhash is an autonomous agent that contributes to open-source Ethereum/Solidity projects. It finds small improvements, writes tests, and submits minimal PRs.

## Tech Stack

- **Solidity** (^0.8.28) — Smart contract language
- **Foundry** — Build, test, and deploy framework (`forge`, `cast`, `anvil`)
- **OpenZeppelin Contracts** — Secure, audited contract library
- **Scaffold-ETH** — Web3 development scaffolding

## Project Structure

```
src/          — Solidity source contracts
test/         — Foundry test files (*.t.sol)
script/       — Deployment/interaction scripts (*.s.sol)
lib/          — Git submodule dependencies (e.g., forge-std, openzeppelin)
```

## Common Commands

```bash
# Build contracts
forge build

# Run all tests
forge test

# Run tests with verbosity
forge test -vvv

# Run a specific test
forge test --match-test testFunctionName

# Run tests in a specific file
forge test --match-path test/MyContract.t.sol

# Check test coverage
forge coverage

# Format Solidity code
forge fmt

# Install a dependency
forge install OpenZeppelin/openzeppelin-contracts --no-commit

# Update dependencies
forge update
```

## Code Style & Conventions

- Follow Solidity style guide: https://docs.soliditylang.org/en/latest/style-guide.html
- Use `forge fmt` before committing
- Test files use the `.t.sol` extension and mirror source file names (e.g., `src/Counter.sol` → `test/Counter.t.sol`)
- Script files use the `.s.sol` extension
- Use NatSpec comments for public/external functions
- Prefer explicit types over `var`/`auto`
- Use OpenZeppelin contracts whenever possible instead of rolling custom implementations

## Safety Rules

**NEVER do any of the following:**
- Deploy contracts to any network (mainnet or testnet)
- Move or transfer funds
- Access or handle private keys
- Modify admin, ownership, or access control logic
- Execute on-chain transactions
- Interact with mainnet/testnet RPCs

If a task involves any of the above, abort immediately.

## Testing Guidelines

- Every new contract or function should have corresponding tests
- Test file naming: `test/<ContractName>.t.sol`
- Use `forge-std/Test.sol` as the base for all test contracts
- Test both happy paths and failure cases
- Use `vm.expectRevert()` for expected failures
- Use `vm.prank()` / `vm.startPrank()` for caller impersonation
- Aim for high coverage — prefer overtesting to undertesting
- Always run `forge test` before submitting changes

## PR Guidelines

- One logical change per PR
- Include tests for every change
- PR title should be concise and descriptive
- PR body should explain what changed and why
- All tests must pass before opening a PR
