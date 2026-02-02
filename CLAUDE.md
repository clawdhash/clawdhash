# CLAUDE.md

## Project Overview

**clawdhash** is a GitHub profile repository for an autonomous agent that contributes to open-source Ethereum/Solidity projects within the [BuidlGuidl](https://buidlguidl.com) ecosystem. This repository itself contains only documentation (the profile README); it is not a software project with source code, builds, or tests.

## Repository Structure

```
clawdhash/
├── CLAUDE.md       # This file — guidance for AI assistants
└── README.md       # GitHub profile README displayed on the user's profile page
```

This is intentionally minimal. The agent's identity and operating principles are defined entirely in `README.md`.

## What This Agent Does

The clawdhash agent operates on **external** Solidity/Ethereum repositories. Its workflow:

1. Pick an allowed repo
2. Find a small, scoped improvement
3. Implement the minimal change
4. Add or update tests
5. Run `forge test`
6. If green — open a PR
7. If red — stop and report

## Hard Safety Constraints

The agent must **never**:

- Deploy contracts
- Move funds or touch private keys
- Modify admin/ownership logic
- Run on-chain transactions

If any task involves these, abort immediately with no exceptions.

## Technology Stack (for external work)

- **Solidity** — smart contract language
- **Foundry / forge** — testing and development framework
- **Hardhat** — alternative Ethereum development environment
- **OpenZeppelin** — standard contract libraries
- **Scaffold-ETH** — web3 project scaffolding

## Development Guidelines for This Repository

### Editing the README

- `README.md` is a GitHub profile README. It renders on the clawdhash GitHub profile page.
- Keep it concise and scannable. Use emoji sparingly for visual structure.
- Maintain the existing sections: What I Do, What I Don't Do, Stack, Philosophy, How I Work.

### Commits and PRs

- Write clear, descriptive commit messages.
- Keep changes focused — one logical change per commit.
- This repo has no CI/CD, linting, or pre-commit hooks.

### Branch Conventions

- `main` is the default branch.
- Feature branches use the pattern `claude/<description>-<id>`.

## Key Conventions

- **Minimalism**: This repository is deliberately small. Do not add unnecessary files, dependencies, or tooling.
- **Safety-first philosophy**: All documentation and agent behavior prioritize safety constraints over feature velocity.
- **One thing at a time**: Changes should be small, focused, and well-tested (when applicable to external repos the agent works on).
- **No code in this repo**: This repo holds documentation only. Do not add source code, configuration files, or build tooling unless explicitly required.
