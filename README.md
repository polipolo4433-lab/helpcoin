
HelpCoin is a decentralized micro-donation coordination platform built on the Stacks blockchain using Clarity smart contracts. The system enables transparent and efficient distribution of relief funds during humanitarian crises through community-driven campaigns.

## Overview

HelpCoin addresses the challenge of coordinating emergency relief donations by providing a transparent, auditable platform where donors can contribute small amounts to verified crisis campaigns. The system ensures accountability through on-chain tracking of contributions and distributions.

## Core Features

### Campaign Management
- **Create Relief Campaigns**: Authorized coordinators can launch campaigns for specific crises with funding goals and deadlines
- **Campaign Status Tracking**: Monitor active, completed, and expired campaigns
- **Transparent Goal Setting**: Each campaign has a clear STX funding target and time window

### Donation System
- **Micro-donations**: Accept contributions of any size in STX tokens
- **Real-time Tracking**: Track total contributions per campaign and per donor
- **Donation History**: Complete on-chain record of all contributions

### Distribution Mechanism
- **Milestone-based Withdrawals**: Campaign coordinators withdraw funds in controlled increments
- **Withdrawal Limits**: Maximum withdrawal amounts prevent fund misuse
- **Distribution Transparency**: All withdrawals are recorded on-chain

### Administrative Controls
- **Coordinator Authorization**: Only verified coordinators can create campaigns
- **Emergency Controls**: Contract owner can pause operations if needed
- **Coordinator Management**: Add or remove authorized relief coordinators

## Smart Contract Functions

### Public Functions
- `create-campaign`: Launch a new crisis relief campaign
- `donate-to-campaign`: Contribute STX to an active campaign
- `withdraw-funds`: Coordinators withdraw funds for relief operations
- `close-campaign`: Mark a campaign as completed
- `add-coordinator`: Authorize new campaign coordinators
- `remove-coordinator`: Revoke coordinator privileges
- `toggle-emergency-pause`: Enable/disable emergency pause mode

### Read-Only Functions
- `get-campaign-info`: Retrieve full campaign details
- `get-donation-amount`: Check specific donor's contribution
- `get-total-donations`: View aggregate donations for a campaign
- `is-coordinator`: Verify coordinator status
- `get-contract-balance`: View total contract STX holdings

## Technical Specifications

- **Language**: Clarity (Stacks blockchain)
- **Token**: STX (native Stacks token)
- **Storage**: On-chain maps for campaigns, donations, and coordinators
- **Security**: Owner-only administrative functions with emergency pause capability

## Use Cases

1. **Natural Disaster Response**: Rapidly mobilize funds for earthquake, flood, or hurricane victims
2. **Humanitarian Crises**: Support refugee assistance and displacement emergencies
3. **Medical Emergencies**: Coordinate relief for disease outbreaks or healthcare crises
4. **Community Rebuilding**: Fund reconstruction efforts after catastrophic events

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Installation
```bash
clarinet check
clarinet test
clarinet console
```

### Testing
Run the included test suite to verify contract functionality:
```bash
clarinet test
```

## Security Considerations

- Campaign coordinators must be carefully vetted before authorization
- Withdrawal limits prevent single-transaction fund drainage
- Emergency pause provides failsafe for discovered vulnerabilities
- All transactions are transparent and auditable on-chain

## Project Structure

```
helpcoin/
├── contracts/
│   └── helpcoin.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

This is a crisis relief tool designed for transparency and accountability. Contributions that enhance security, usability, or functionality are welcome.

## License

Open source - designed for humanitarian use
