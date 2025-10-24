# Guild Treasury

A decentralized treasury management system for guilds, communities, and DAOs built on the Stacks blockchain.

## Overview

Guild Treasury enables communities to collectively manage funds through a transparent, permission-based system. Members contribute entry fees to join treasuries, and approved members can submit proposals for fund withdrawals that are reviewed by designated administrators.

## Features

- **Treasury Creation**: Establish custom treasuries with configurable membership fees and withdrawal limits
- **Member Management**: Join requests with administrator approval workflow
- **Proposal System**: Members submit funding proposals within defined caps
- **Time-Bound Operations**: Configurable active periods for treasuries
- **Event Logging**: Complete audit trail of all treasury activities
- **Guardian Role**: Designated admins control membership and proposal approvals

## Core Functions

### System Initialization
- `initialize-system`: Activates the contract (owner only)

### Treasury Management
- `create-treasury`: Set up a new community treasury
- `join-treasury`: Request membership by paying the entry fee
- `approve-member`: Admin approves pending membership requests
- `transfer-admin`: Transfer administrative rights to a new guardian

### Proposal Workflow
- `create-proposal`: Submit a withdrawal request
- `process-proposal`: Admin reviews and approves/rejects proposals

### Read-Only Functions
- `get-treasury`: View treasury details and balances
- `get-proposal`: Check proposal status
- `get-event`: Retrieve activity records
- `get-event-count`: Total number of recorded events

## Getting Started

### Prerequisites
- Stacks wallet (Hiro, Xverse, etc.)
- STX tokens for transactions

### Deployment
```bash
clarinet contract publish guild-treasury.clar
```

### Usage Example
1. Initialize the system
2. Create a treasury with your parameters
3. Members join by paying the membership fee
4. Admin approves members
5. Members submit proposals
6. Admin processes proposals

## Parameters

When creating a treasury, specify:
- **name**: Treasury identifier (max 50 characters)
- **membership-fee**: Required contribution to join
- **withdrawal-cap**: Maximum amount per proposal
- **admin**: Address with approval authority
- **active-period**: Duration for proposal submissions (seconds)

## Security Considerations

- Only the contract owner can initialize the system
- Admins cannot be members of their own treasuries
- All funds are held in the contract until disbursed
- Proposals must be within the active period
- Withdrawal caps prevent excessive fund drainage

## Testing

Run the test suite:
```bash
clarinet test
```
