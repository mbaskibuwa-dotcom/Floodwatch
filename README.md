# Floodwatch

A community-driven drainage inspection tracker with reward tokens built on Stacks blockchain.

## Overview

Floodwatch enables communities to report and track drainage issues, incentivizing participation through reward tokens. Users can submit drainage inspections, verify reports from others, and earn tokens for their contributions.

## Features

- Submit drainage inspection reports with location, status, and severity
- Verify other users' inspection reports
- Earn FLOOD tokens for inspections and verifications
- Track inspector reputation and statistics
- Monitor location-based drainage history
- Transfer tokens between users

## Usage

### Submit an Inspection

```clarity
(contract-call? .Floodwatch submit-inspection "Main St & 5th Ave" "blocked" u7 "Heavy debris blocking 80% of drain")
```

### Verify an Inspection

```clarity
(contract-call? .Floodwatch verify-inspection u1)
```

### Check Token Balance

```clarity
(contract-call? .Floodwatch get-token-balance 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KX0W28R5JS00)
```

### View Inspection Details

```clarity
(contract-call? .Floodwatch get-inspection u1)
```

## Deployment

1. Install Clarinet
2. Run `clarinet check` to verify contract syntax
3. Deploy to testnet: `clarinet deploy --testnet`

## Contract Functions

### Public Functions

- `mint-tokens` - Owner can mint new reward tokens
- `submit-inspection` - Submit a new drainage inspection report
- `verify-inspection` - Verify an existing inspection (authorized verifiers only)
- `authorize-verifier` - Grant verification privileges (owner only)
- `revoke-verifier` - Remove verification privileges (owner only)
- `transfer-tokens` - Transfer tokens between users
- `update-reward-amounts` - Adjust reward amounts (owner only)

### Read-Only Functions

- `get-inspection` - Get inspection details by ID
- `get-inspector-stats` - Get inspector statistics and reputation
- `get-location-stats` - Get location-based inspection history
- `get-token-balance` - Get token balance for an account
- `get-total-supply` - Get total token supply
- `is-authorized-verifier` - Check if user can verify inspections
- `get-reward-amounts` - Get current reward amounts
- `get-recent-inspections` - Get recent inspections (limited list)

## Token Economics

- Inspection submission: 100 FLOOD tokens
- Inspection verification: 50 FLOOD tokens (paid to original inspector)
- Reputation calculated as percentage of verified inspections

## Development

```bash
# Check contract syntax
clarinet check

# Run tests
npm install
npm test

# Deploy locally
clarinet integrate
```
