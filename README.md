# LockTrust

A decentralized reputation protocol for timelock managers on the Stacks blockchain. LockTrust mints trustworthiness scores based on execution history, providing a transparent and verifiable way to assess the reliability of timelock managers.

## Overview

LockTrust enables managers to build on-chain reputation by creating and executing timelocks in a timely manner. The protocol tracks execution performance and calculates trust scores that other protocols and users can reference when evaluating a manager's reliability.

## Features

- **Non-Fungible Trust Badges**: Each registered manager receives a unique NFT badge that represents their identity and can be transferred
- **Dynamic Trust Scoring**: Scores range from 0 to 1000, starting at 500 for new managers
- **Performance-Based Reputation**: On-time executions earn bonuses (+10), late executions incur penalties (-20), and missed timelocks result in significant penalties (-50)
- **Trust Tier System**: Managers are categorized into tiers (Platinum, Gold, Silver, Bronze) based on their scores
- **Community Monitoring**: Anyone can report missed timelocks after the deadline, ensuring accountability
- **Grace Period Support**: Configurable grace periods for each timelock to accommodate timing variations

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Contract Version**: 1.0.0
- **Maximum Score**: 1000
- **Initial Score**: 500
- **Maximum Timelocks per Manager**: 100

### Trust Tiers

| Tier | Score Range |
|------|-------------|
| Platinum | 900 - 1000 |
| Gold | 700 - 899 |
| Silver | 500 - 699 |
| Bronze | 0 - 499 |

### Score Adjustments

- On-time execution: +10 points
- Late execution: -20 points
- Missed execution: -50 points

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed on your system
- Node.js (for running tests)

### Setup

1. Clone the repository:
   ```bash
   git clone https://github.com/your-username/LockTrust.git
   cd LockTrust
   ```

2. Navigate to the contract directory:
   ```bash
   cd LockTrust_contract
   ```

3. Install dependencies and check the contract:
   ```bash
   clarinet check
   ```

4. Run tests:
   ```bash
   clarinet test
   ```

## Usage Examples

### Register as a Manager

Register yourself as a timelock manager to receive a trust badge and start building reputation:

```clarity
(contract-call? .LockTrust register-manager)
;; Returns: (ok badge-id)
```

### Create a Timelock

Create a new timelock with a specified unlock height, grace period, and description:

```clarity
(contract-call? .LockTrust create-timelock
  u150000              ;; unlock-height: block at which timelock can be executed
  u100                 ;; grace-period: blocks after unlock before penalty
  "Treasury release"   ;; description
)
;; Returns: (ok timelock-id)
```

### Execute a Timelock

Execute a timelock when the unlock height has been reached:

```clarity
(contract-call? .LockTrust execute-timelock u1)
;; Returns: (ok {status: "on-time", new-score: u510})
;; or:      (ok {status: "late", new-score: u480})
```

### Report a Missed Timelock

Anyone can report a timelock that was not executed after the deadline (unlock-height + grace-period + 100 blocks):

```clarity
(contract-call? .LockTrust report-missed-timelock u1)
;; Returns: (ok {status: "missed", new-score: u450})
```

### Check Manager Reputation

Query a manager's complete reputation data:

```clarity
(contract-call? .LockTrust get-manager-reputation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns reputation data including score, execution history, badge ID
```

### Get Trust Score

Get just the trust score for a manager:

```clarity
(contract-call? .LockTrust get-trust-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u510)
```

### Get Trust Tier

Get the trust tier classification for a manager:

```clarity
(contract-call? .LockTrust get-trust-tier 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok "silver")
```

## Contract Functions Documentation

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-manager` | None | Register as a new timelock manager and receive a trust badge NFT |
| `create-timelock` | `unlock-height: uint`, `grace-period: uint`, `description: string-ascii` | Create a new timelock with specified parameters |
| `execute-timelock` | `timelock-id: uint` | Execute a timelock (must be manager, timelock ready) |
| `report-missed-timelock` | `timelock-id: uint` | Report an unexecuted timelock past deadline (anyone can call) |
| `transfer-badge` | `badge-id: uint`, `recipient: principal` | Transfer trust badge NFT to another principal |

### Read-Only Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `get-manager-reputation` | `manager: principal` | Get complete reputation data for a manager |
| `get-trust-score` | `manager: principal` | Get the trust score for a manager |
| `get-timelock` | `timelock-id: uint` | Get details of a specific timelock |
| `get-manager-timelocks` | `manager: principal` | Get list of timelock IDs for a manager |
| `get-badge-owner` | `badge-id: uint` | Get the owner of a trust badge |
| `get-manager-by-badge` | `badge-id: uint` | Get manager principal by badge ID |
| `get-total-managers` | None | Get total number of registered managers |
| `get-total-timelocks` | None | Get total number of timelocks created |
| `is-timelock-ready` | `timelock-id: uint` | Check if a timelock is ready to execute |
| `is-within-grace-period` | `timelock-id: uint` | Check if a timelock is within its grace period |
| `get-trust-tier` | `manager: principal` | Get the trust tier (platinum/gold/silver/bronze) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Operation restricted to contract owner |
| u101 | `err-not-found` | Manager or resource not found |
| u102 | `err-already-registered` | Manager already registered |
| u103 | `err-unauthorized` | Caller not authorized for this operation |
| u104 | `err-invalid-score` | Invalid score value |
| u105 | `err-timelock-not-found` | Timelock does not exist |
| u106 | `err-already-executed` | Timelock already executed |
| u107 | `err-not-ready` | Timelock not ready for execution |
| u108 | `err-invalid-timelock` | Invalid timelock parameters |

## Deployment Guide

### Local Development

1. Start a local Clarinet console:
   ```bash
   clarinet console
   ```

2. Test contract functions interactively in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml` or create a deployment plan.

2. Deploy to testnet:
   ```bash
   clarinet deployments generate --testnet
   clarinet deployments apply --testnet
   ```

3. Verify the deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet).

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Generate mainnet deployment plan:
   ```bash
   clarinet deployments generate --mainnet
   ```

3. Review and apply the deployment:
   ```bash
   clarinet deployments apply --mainnet
   ```

## Security Notes

### Considerations

- **No Admin Privileges for Score Manipulation**: The contract owner cannot arbitrarily modify scores; all changes are based on execution performance
- **Immutable Execution Records**: Once a timelock is executed or reported as missed, it cannot be re-executed
- **Public Accountability**: Anyone can report missed timelocks, preventing managers from hiding poor performance
- **Grace Period Buffer**: A 100-block buffer after the grace period prevents premature missed reports

### Limitations

- **Maximum 100 Timelocks per Manager**: Managers are limited to 100 active timelocks
- **No Score Decay**: Scores do not decay over time; only active participation affects reputation
- **Badge Transfer Doesn't Transfer Reputation**: Transferring a trust badge does not transfer the associated reputation data
- **Description Length**: Timelock descriptions are limited to 256 ASCII characters

### Best Practices

1. **Monitor Your Timelocks**: Set up off-chain monitoring to ensure timely execution
2. **Use Appropriate Grace Periods**: Set grace periods that account for potential network congestion
3. **Verify Block Heights**: Ensure unlock-height is set correctly relative to current block height
4. **Protect Your Badge**: The trust badge NFT represents your identity; secure your wallet accordingly

### Audit Status

This contract has not been formally audited. Use at your own risk. We recommend:

- Reviewing the code thoroughly before deployment
- Testing extensively on testnet
- Considering a professional security audit for production use

## Data Structures

### Manager Reputation

```clarity
{
  score: uint,                    ;; Current trust score (0-1000)
  total-timelocks: uint,          ;; Total timelocks created
  successful-executions: uint,    ;; On-time executions
  late-executions: uint,          ;; Late executions
  missed-executions: uint,        ;; Missed executions
  badge-id: uint,                 ;; Associated NFT badge ID
  registered-at: uint             ;; Registration block height
}
```

### Timelock

```clarity
{
  manager: principal,             ;; Manager who created the timelock
  unlock-height: uint,            ;; Block height when execution allowed
  grace-period: uint,             ;; Blocks after unlock before penalty
  executed: bool,                 ;; Whether timelock was executed
  execution-height: uint,         ;; Block height of execution (0 if missed)
  description: (string-ascii 256) ;; Description of the timelock
}
```

## License

This project is open source. Please review the license file for specific terms.

## Contributing

Contributions are welcome. Please ensure all changes are tested and documented appropriately before submitting a pull request.

## Support

For questions, issues, or feature requests, please open an issue on the GitHub repository.
