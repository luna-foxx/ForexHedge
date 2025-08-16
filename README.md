# ForexHedge

A Stacks blockchain smart contract that creates synthetic exposure to traditional assets and provides hedging instruments for foreign exchange volatility.

## Overview

ForexHedge enables users to gain synthetic exposure to major foreign currencies (EUR, GBP, JPY, CHF, CAD) without holding the actual assets. The contract provides collateralized synthetic asset creation and foreign exchange hedging mechanisms, all secured by STX tokens as collateral.

## Features

- **Synthetic Asset Creation**: Mint synthetic exposure to major forex currencies
- **Collateralized Positions**: All positions backed by STX collateral (minimum 150% collateral ratio)
- **FX Hedging**: Create hedge positions to protect against currency volatility
- **Multi-Currency Support**: EUR, GBP, JPY, CHF, CAD with USD as base
- **Oracle Integration**: Price feed updates for accurate exchange rates
- **Position Management**: Mint, burn, and manage synthetic positions
- **Risk Management**: Automated collateral ratio enforcement

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Minimum Collateral Ratio**: 150%
- **Platform Fee**: 0.5% (50 basis points)

## Architecture

### Core Components

1. **Asset Management**: Tracks supported currencies with current exchange rates
2. **Position Management**: User synthetic asset positions with collateral tracking
3. **Hedge System**: FX volatility protection through hedge positions
4. **Oracle System**: Price feed updates (owner-controlled)
5. **Collateral System**: STX-based collateralization with ratio enforcement

### Data Structures

- `assets`: Currency definitions with USD exchange rates
- `user-positions`: Individual synthetic asset holdings
- `user-collateral`: STX collateral balances
- `hedge-positions`: FX hedge position details

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js 16+ for testing
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ForexHedge
```

2. Navigate to the contract directory:
```bash
cd ForexHedge_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Deploy and Initialize

```clarity
;; Deploy contract and initialize supported assets
(contract-call? .ForexHedge initialize-assets)
```

### Deposit Collateral

```clarity
;; Deposit 1000 STX as collateral (1,000,000 microSTX)
(contract-call? .ForexHedge deposit-collateral u1000000000)
```

### Create Synthetic Position

```clarity
;; Mint 100 synthetic EUR (requires sufficient STX collateral)
(contract-call? .ForexHedge mint-synthetic "EUR" u100)
```

### Create Hedge Position

```clarity
;; Create USD/EUR hedge for 1000 units, duration 144 blocks (~1 day)
(contract-call? .ForexHedge create-hedge "USD" "EUR" u1000 u144)
```

### Burn Synthetic Position

```clarity
;; Burn 50 synthetic EUR and release proportional collateral
(contract-call? .ForexHedge burn-synthetic "EUR" u50)
```

## Contract Functions

### Public Functions

#### `initialize-assets()`
- **Description**: Initialize supported forex currencies with default rates
- **Access**: Contract owner only
- **Returns**: `(response bool uint)`

#### `deposit-collateral(amount)`
- **Description**: Deposit STX tokens as collateral
- **Parameters**: `amount` (uint) - Amount in microSTX
- **Returns**: `(response uint uint)`

#### `withdraw-collateral(amount)`
- **Description**: Withdraw excess collateral (maintains minimum ratio)
- **Parameters**: `amount` (uint) - Amount in microSTX to withdraw
- **Returns**: `(response uint uint)`

#### `mint-synthetic(asset-id, amount)`
- **Description**: Create synthetic asset position
- **Parameters**: 
  - `asset-id` (string-ascii 10) - Currency code (EUR, GBP, etc.)
  - `amount` (uint) - Synthetic amount to mint
- **Returns**: `(response uint uint)`

#### `burn-synthetic(asset-id, amount)`
- **Description**: Burn synthetic assets and release collateral
- **Parameters**: 
  - `asset-id` (string-ascii 10) - Currency code
  - `amount` (uint) - Amount to burn
- **Returns**: `(response uint uint)`

#### `create-hedge(base-currency, target-currency, amount, duration)`
- **Description**: Create FX hedge position
- **Parameters**: 
  - `base-currency` (string-ascii 10) - Base currency code
  - `target-currency` (string-ascii 10) - Target currency code
  - `amount` (uint) - Hedge amount
  - `duration` (uint) - Duration in blocks
- **Returns**: `(response uint uint)`

#### `update-asset-price(asset-id, new-rate)`
- **Description**: Update asset exchange rate (oracle function)
- **Parameters**: 
  - `asset-id` (string-ascii 10) - Currency code
  - `new-rate` (uint) - New rate in basis points
- **Access**: Contract owner only
- **Returns**: `(response uint uint)`

### Read-Only Functions

#### `get-collateral-balance(user)`
- **Description**: Get user's collateral balance
- **Parameters**: `user` (principal) - User address
- **Returns**: `uint`

#### `get-user-position(user, asset-id)`
- **Description**: Get user's synthetic position details
- **Parameters**: 
  - `user` (principal) - User address
  - `asset-id` (string-ascii 10) - Currency code
- **Returns**: Position tuple

#### `get-asset-info(asset-id)`
- **Description**: Get asset information and current rate
- **Parameters**: `asset-id` (string-ascii 10) - Currency code
- **Returns**: `(optional asset-info)`

#### `get-hedge-position(user, hedge-id)`
- **Description**: Get hedge position details
- **Parameters**: 
  - `user` (principal) - User address
  - `hedge-id` (uint) - Hedge position ID
- **Returns**: `(optional hedge-info)`

#### `get-collateral-ratio(user, asset-id)`
- **Description**: Calculate current collateral ratio for position
- **Parameters**: 
  - `user` (principal) - User address
  - `asset-id` (string-ascii 10) - Currency code
- **Returns**: `(response uint uint)`

## Supported Assets

| Currency | Code | Description |
|----------|------|-------------|
| Euro | EUR | European Union Euro |
| British Pound | GBP | United Kingdom Pound Sterling |
| Japanese Yen | JPY | Japanese Yen |
| Swiss Franc | CHF | Swiss Franc |
| Canadian Dollar | CAD | Canadian Dollar |

*All rates are quoted against USD with 4 decimal precision (basis points)*

## Deployment Guide

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Ensure thorough testing completed
3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

### Post-Deployment

1. Call `initialize-assets()` to set up supported currencies
2. Configure oracle price feeds
3. Set appropriate platform parameters

## Security Considerations

### Risk Factors

- **Oracle Dependency**: Price feeds are controlled by contract owner
- **Collateral Risk**: STX price volatility affects collateral value
- **Liquidation Risk**: Positions may become undercollateralized
- **Smart Contract Risk**: Code vulnerabilities or bugs

### Security Features

- **Minimum Collateral Ratio**: 150% overcollateralization required
- **Access Controls**: Critical functions restricted to contract owner
- **Input Validation**: All parameters validated for correctness
- **Collateral Checks**: Automatic enforcement of collateral requirements

### Best Practices

1. **Monitor Collateral Ratios**: Keep positions well-collateralized
2. **Oracle Reliability**: Ensure timely and accurate price updates
3. **Risk Management**: Use appropriate position sizing
4. **Testing**: Thoroughly test all functionality before mainnet use

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `err-owner-only` | Function restricted to contract owner |
| 101 | `err-insufficient-balance` | Insufficient balance for operation |
| 102 | `err-invalid-amount` | Invalid amount parameter |
| 103 | `err-asset-not-found` | Asset not found or inactive |
| 104 | `err-oracle-error` | Oracle-related error |
| 105 | `err-position-not-found` | Position does not exist |
| 106 | `err-insufficient-collateral` | Insufficient collateral for operation |

## Development

### Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

### Contract Analysis

Check contract with Clarinet:
```bash
clarinet check
```

Analyze contract calls:
```bash
clarinet analyze
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

[Specify License]

## Disclaimer

This smart contract is provided as-is for educational and experimental purposes. Users should conduct thorough testing and security audits before using in production. The developers are not responsible for any financial losses or damages that may occur from using this contract.