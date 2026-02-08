A blockchain-based system for managing agricultural equipment rentals, enabling farmers to lease tractors, harvesters, and tools with transparent on-chain records and automated payment tracking.

## Overview

This smart contract facilitates peer-to-peer equipment leasing between equipment owners and farmers. All lease agreements, payment schedules, and equipment status are recorded on the blockchain, ensuring transparency and trust.

## Key Features

### Equipment Registry
- Register tractors, harvesters, plows, seeders, and other farming tools
- Track equipment specifications, hourly rates, and availability
- Monitor maintenance records and usage history
- Owner-controlled equipment status updates

### Lease Management
- Create lease agreements with defined terms and rates
- Automated payment tracking and settlement
- Security deposit handling with automatic refund logic
- Early termination support with prorated refunds
- Extension capabilities for ongoing leases

### Payment System
- Hourly and daily rate calculations
- Security deposits held in escrow
- Automated payment distribution upon lease completion
- Late payment penalties and grace periods
- Refund mechanisms for unused time

### Dispute Resolution
- Built-in dispute flagging system
- Equipment condition verification
- Payment hold during dispute investigation
- Resolution workflow with admin oversight

## Contract Architecture

### Data Structures

**Equipment Records**
- Unique equipment identifiers
- Owner principal addresses
- Equipment type and specifications
- Rate structure (per hour/day)
- Current availability status
- Maintenance history

**Lease Agreements**
- Lease ID and status tracking
- Lessee and lessor principals
- Start and end timestamps
- Payment terms and amounts
- Security deposit records
- Equipment condition notes

**Payment Tracking**
- Payment schedules
- Amount paid vs. amount due
- Security deposit status
- Refund calculations
- Payment history logs

## Usage

### For Equipment Owners

1. Register equipment with specifications and rates
2. Set availability and maintenance schedules
3. Review and approve lease requests
4. Receive automated payments upon lease completion
5. Update equipment status after each lease

### For Farmers (Lessees)

1. Browse available equipment by type and location
2. Submit lease requests with desired timeframes
3. Pay security deposit to activate lease
4. Make payments according to lease terms
5. Return equipment and receive deposit refund

### Administrative Functions

1. Manage dispute resolution processes
2. Override leases in emergency situations
3. Update platform parameters
4. Monitor system health and usage

## Security Features

- Owner-only equipment registration and updates
- Lessee verification before lease activation
- Security deposits held in contract escrow
- Admin-level controls for critical operations
- Input validation on all public functions
- Reentrancy protection on payment flows

## Technical Specifications

- Written in Clarity for Stacks blockchain
- No external dependencies or trait requirements
- Gas-optimized for production deployment
- Comprehensive error handling
- Event logging for off-chain indexing

## Development

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing

### Setup
```bash
clarinet check
npm install
npm test
```

### Testing
The contract includes comprehensive test coverage for:
- Equipment registration and updates
- Lease creation and management
- Payment processing and refunds
- Dispute handling workflows
- Edge cases and error conditions

## License

MIT License - See LICENSE file for details
