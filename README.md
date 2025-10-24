# Synergy Pools - Collaborative Investment Platform

A Clarity smart contract enabling groups to pool resources and manage collective investments on the Stacks blockchain.

## Overview

Synergy Pools allows communities to create investment pools where multiple investors can contribute funds under the management of a designated pool manager. The platform provides transparent fund management with built-in safeguards, timeframes, and approval workflows for payouts.

## Features

- **Investment Pool Creation**: Launch pools with customizable parameters
- **Managed Investments**: Designated managers oversee fund allocation
- **Stake-Based Participation**: Investors commit fixed stake amounts to join pools
- **Payout Request System**: Investors can request withdrawals within defined limits
- **Approval Workflow**: Managers review and approve/deny payout requests
- **Time-Bound Operations**: Built-in timeframes for pool operations and requests
- **Transaction Logging**: Complete audit trail of all platform activities
- **Manager Reassignment**: Flexible governance for long-term pools

## Contract Functions

### Platform Management

#### `activate-platform`
Activates the platform for use. Can only be called by the contract deployer.

**Parameters**: None

**Returns**: `(ok true)`

**Errors**:
- `err-unauthorized (u100)`: Caller is not the deployer
- `err-active (u101)`: Platform is already active

### Pool Management

#### `launch-pool`
Creates a new investment pool with specified parameters.

**Parameters**:
- `title` (string-ascii 50): Pool name/description
- `stake-amount` (uint): Required contribution per investor
- `payout-limit` (uint): Maximum payout per request
- `manager` (principal): Address of the pool manager
- `timeframe` (uint): Duration for pool operations (in blocks)

**Returns**: `(ok pool-id)`

**Errors**:
- `err-inactive (u102)`: Platform not activated
- `err-bad-title (u107)`: Empty title
- `err-bad-stake (u108)`: Invalid stake amount
- `err-bad-threshold (u109)`: Payout limit must exceed stake amount
- `err-bad-manager (u113)`: Manager cannot be the pool creator
- `err-bad-timeframe (u116)`: Invalid timeframe

#### `fetch-pool`
Retrieves pool information by ID.

**Parameters**:
- `pool-id` (uint): Pool identifier

**Returns**: Pool data including title, funds, investors, manager, etc.

### Investor Actions

#### `stake-in-pool`
Submit a stake to join an investment pool. Transfers the required stake amount to the contract.

**Parameters**:
- `pool-id` (uint): Target pool identifier

**Returns**: `(ok true)`

**Errors**:
- `err-low-balance (u104)`: Insufficient STX balance
- `err-pool-missing (u103)`: Pool does not exist

#### `confirm-investor`
Manager confirms an investor's participation after stake submission.

**Parameters**:
- `pool-id` (uint): Pool identifier
- `investor` (principal): Investor to confirm

**Returns**: `(ok true)`

**Errors**:
- `err-not-manager (u112)`: Caller is not the pool manager
- `err-bad-manager (u113)`: Cannot confirm manager as investor

#### `file-payout-request`
Investors request a payout from their pool.

**Parameters**:
- `pool-id` (uint): Pool identifier
- `payout` (uint): Requested payout amount

**Returns**: `(ok request-id)`

**Errors**:
- `err-not-investor (u105)`: Caller is not a pool investor
- `err-timeout (u115)`: Pool timeframe has expired
- `err-low-balance (u104)`: Requested amount exceeds payout limit

### Manager Actions

#### `handle-payout`
Manager approves or denies a payout request.

**Parameters**:
- `request-id` (uint): Request identifier
- `approve` (bool): Approval decision

**Returns**: `(ok true)`

**Errors**:
- `err-not-manager (u112)`: Caller is not the pool manager
- `err-timeout (u115)`: Request timeframe has expired
- `err-low-balance (u104)`: Insufficient pool funds (if approving)

#### `reassign-manager`
Current manager transfers management to a new address.

**Parameters**:
- `pool-id` (uint): Pool identifier
- `new-manager` (principal): New manager address

**Returns**: `(ok true)`

**Errors**:
- `err-not-manager (u112)`: Caller is not the current manager
- `err-bad-manager (u113)`: Cannot reassign to self

### Audit & Logging

#### `fetch-request`
Retrieves payout request details.

**Parameters**:
- `request-id` (uint): Request identifier

**Returns**: Request data including pool-id, payee, amount, and state

#### `fetch-log`
Retrieves transaction log entry.

**Parameters**:
- `log-id` (uint): Log entry identifier

**Returns**: Log data including operation type and associated data

#### `total-logs`
Returns the total number of log entries.

**Returns**: `(ok log-count)`

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-unauthorized | Caller lacks required permissions |
| u101 | err-active | Platform already active |
| u102 | err-inactive | Platform not yet activated |
| u103 | err-pool-missing | Pool does not exist |
| u104 | err-low-balance | Insufficient funds |
| u105 | err-not-investor | Caller is not a pool investor |
| u106 | err-request-missing | Payout request not found |
| u107 | err-bad-title | Invalid pool title |
| u108 | err-bad-stake | Invalid stake amount |
| u109 | err-bad-threshold | Invalid payout limit |
| u110 | err-bad-pool-id | Invalid pool ID |
| u111 | err-bad-request-id | Invalid request ID |
| u112 | err-not-manager | Caller is not the pool manager |
| u113 | err-bad-manager | Invalid manager assignment |
| u114 | err-log-missing | Log entry not found |
| u115 | err-timeout | Operation timeframe expired |
| u116 | err-bad-timeframe | Invalid timeframe value |

## Usage Example

```clarity
;; 1. Deployer activates the platform
(contract-call? .synergy-pools activate-platform)

;; 2. Create an investment pool
(contract-call? .synergy-pools launch-pool 
  "Tech Startup Fund" 
  u1000000 ;; 1 STX stake
  u500000  ;; 0.5 STX max payout
  'ST1MANAGER... 
  u52560)  ;; ~1 year timeframe

;; 3. Investor stakes into the pool
(contract-call? .synergy-pools stake-in-pool u1)

;; 4. Manager confirms investor
(contract-call? .synergy-pools confirm-investor u1 'ST1INVESTOR...)

;; 5. Investor requests payout
(contract-call? .synergy-pools file-payout-request u1 u300000)

;; 6. Manager approves payout
(contract-call? .synergy-pools handle-payout u1 true)
```

## Security Considerations

- **Manager Trust**: Pool managers have significant control over funds. Choose managers carefully.
- **Timeframes**: All operations are time-bound to prevent indefinite locks.
- **Two-Step Investment**: Stake submission and confirmation prevent unauthorized additions.
- **Payout Limits**: Per-request limits protect against drain attacks.
- **Audit Trail**: Complete transaction logging for transparency.

## Development

Built with Clarity for the Stacks blockchain. Designed for deployment on Stacks mainnet or testnet.