# nebulas-to-solidity

Migrated from Nebulas to Ethereum Solidity smart contracts.

## Description

This project contains Solidity smart contracts migrated from the Nebulas blockchain. It provides two main contracts:

- **NasChat**: Anonymous chat room contract with user login, nicknames, blacklist management, and transfer functionality
- **LuckyBag**: Lucky bag lottery contract with probability-based prize distribution

## Prerequisites

- Node.js 18.x or higher
- npm 9.x or higher
- Hardhat 2.x

## Installation

```bash
# Install dependencies
npm install
```

## Usage

### Compile Contracts

```bash
npm run compile
# or
npx hardhat compile
```

### Run Tests

```bash
npm run test
# or
npx hardhat test
```

### Start Local Node (optional)

```bash
npx hardhat node
```

## Configuration

Hardhat configuration is in `hardhat.config.js`:

```javascript
module.exports = {
  solidity: {
    version: "0.8.20",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200
      }
    }
  },
  networks: {
    hardhat: {},
    localhost: {}
  }
};
```

### Network Configuration

- `hardhat`: Default local network for testing
- `localhost`: Local node network (requires running `npx hardhat node`)

## Project Structure

```
.
├── contracts/
│   ├── NasChat.sol     # Anonymous chat room contract
│   └── LuckyBag.sol    # Lucky bag lottery contract
├── test/
│   ├── NasChat.js      # Tests for NasChat
│   └── LuckyBag.js     # Tests for LuckyBag
├── hardhat.config.js   # Hardhat configuration
└── package.json        # Project dependencies and scripts
```

## Contracts Overview

### NasChat

Chat room contract with the following features:
- User login with encrypted password storage
- Nickname management (2-8 characters, alphanumeric)
- Blacklist management (admin only)
- Transfer functionality between chat room users
- Transfer history查询

### LuckyBag

Lottery contract with probability-based rewards:
- Configurable prize list and probabilities
- Fee-based prize opening
- Prize pool management
- Winner history tracking

## Git Commit Convention

This project follows the conventional commit format:

```
feat: <description>
```

All commit messages must use the `feat:` prefix for new features.

### Examples

```bash
git commit -m "feat: add README documentation"
git commit -m "feat: implement new lottery feature"
```