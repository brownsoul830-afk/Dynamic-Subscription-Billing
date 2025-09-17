# Dynamic Subscription Billing System

A comprehensive smart contract system for managing usage-based and feature-based subscription billing with support for both prepaid and postpaid modes on the Stacks blockchain.

## Overview

The Dynamic Subscription Billing system provides a flexible and scalable solution for businesses to implement sophisticated subscription models. The system consists of two main smart contracts that work together to deliver comprehensive billing functionality:

1. **Plan and Quota Management Contract** - Defines subscription plans, manages quotas, handles rollover policies, and sets overage rates
2. **Usage Oracle Contract** - Ingests real-time usage metrics and computes accurate charges based on consumption

## Key Features

### 🎯 Flexible Subscription Models
- **Usage-based billing**: Pay for what you consume
- **Feature-based billing**: Access to premium features
- **Hybrid models**: Combine usage and feature-based billing
- **Prepaid and postpaid**: Support for both payment modes

### 📊 Advanced Quota Management
- Dynamic quota allocation
- Intelligent rollover policies
- Configurable overage rates
- Multi-tier pricing structures

### ⚡ Real-time Usage Tracking
- Live usage metric ingestion
- Automated charge calculation
- Historical usage analytics
- Accurate billing periods

### 🔐 Security & Compliance
- Access control mechanisms
- Transparent billing records
- Immutable transaction history
- Smart contract auditing

## System Architecture

```
┌─────────────────────┐    ┌─────────────────────┐
│   Plan & Quota      │    │   Usage Oracle      │
│   Management        │◄──►│   Contract          │
│   Contract          │    │                     │
└─────────────────────┘    └─────────────────────┘
         │                           │
         ▼                           ▼
┌─────────────────────┐    ┌─────────────────────┐
│   Subscription      │    │   Usage Metrics     │
│   Plans & Quotas    │    │   & Billing         │
└─────────────────────┘    └─────────────────────┘
```

## Smart Contracts

### Plan and Quota Contract (`plan-and-quota.clar`)
This contract manages the core subscription plan infrastructure:

**Core Functions:**
- Define subscription plans with flexible pricing models
- Set and manage usage quotas for different service tiers
- Configure rollover policies for unused quotas
- Establish overage rates for consumption beyond limits
- Handle subscription lifecycle management

**Key Features:**
- Multi-tier subscription plans
- Dynamic quota allocation
- Rollover policy configuration
- Overage rate management
- Plan modification and cancellation

### Usage Oracle Contract (`usage-oracle.clar`)
This contract handles real-time usage tracking and billing computation:

**Core Functions:**
- Ingest usage metrics from external sources
- Calculate charges based on consumption patterns
- Process billing for prepaid and postpaid accounts
- Generate usage reports and analytics
- Handle payment processing and reconciliation

**Key Features:**
- Real-time usage ingestion
- Automated charge calculation
- Flexible billing periods
- Payment processing
- Usage analytics and reporting

## Use Cases

### 1. API Service Provider
- Charge based on API calls made
- Different tiers with varying quota limits
- Overage charges for excess usage
- Monthly rollover for unused calls

### 2. Cloud Storage Service
- Usage-based pricing per GB stored
- Feature-based pricing for premium features
- Prepaid credits or postpaid billing
- Real-time usage tracking and alerts

### 3. SaaS Platform
- Feature-based subscription tiers
- Usage quotas for different plan levels
- Dynamic scaling based on consumption
- Automated billing and invoicing

## Getting Started

### Prerequisites
- Node.js (v16+)
- Clarinet CLI
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd Dynamic-Subscription-Billing
npm install
```

### Testing
```bash
# Run contract syntax check
clarinet check

# Run test suite
npm test

# Deploy to testnet
clarinet deploy --testnet
```

## Configuration

### Environment Variables
```bash
STACKS_NETWORK=testnet
CONTRACT_OWNER=<your-stacks-address>
BILLING_PERIOD=monthly
```

### Plan Configuration
Plans can be configured with the following parameters:
- Plan ID and name
- Base subscription fee
- Usage quotas and limits
- Rollover policies
- Overage rates
- Billing frequency

### Usage Metrics
The system supports various usage metrics:
- API calls
- Data transfer (GB)
- Storage usage (GB)
- Feature access counts
- Custom metrics

## API Reference

### Plan Management
```clarity
;; Create a new subscription plan
(define-public (create-plan (plan-id uint) (name (string-ascii 50)) (base-fee uint) (quota uint)))

;; Update plan configuration
(define-public (update-plan (plan-id uint) (new-quota uint) (new-fee uint)))

;; Subscribe user to plan
(define-public (subscribe-to-plan (user principal) (plan-id uint)))
```

### Usage Tracking
```clarity
;; Record usage metrics
(define-public (record-usage (user principal) (amount uint) (metric-type (string-ascii 20))))

;; Calculate billing amount
(define-public (calculate-charges (user principal) (billing-period uint)))

;; Process payment
(define-public (process-payment (user principal) (amount uint)))
```

## Security Considerations

### Access Controls
- Only authorized principals can create/modify plans
- Users can only access their own usage data
- Admin functions are restricted to contract owner

### Data Validation
- All inputs are validated for type and range
- Usage metrics must be positive values
- Plan configurations must be economically viable

### Error Handling
- Comprehensive error codes for all failure scenarios
- Graceful degradation for edge cases
- Transaction rollback on invalid operations

## Deployment Guide

### Local Development
1. Install Clarinet and dependencies
2. Configure local Stacks node
3. Deploy contracts to devnet
4. Run integration tests

### Testnet Deployment
1. Configure testnet environment
2. Fund deployment account with STX
3. Deploy contracts using Clarinet
4. Verify contract functionality

### Mainnet Deployment
1. Complete security audit
2. Configure production parameters
3. Deploy with multi-sig wallet
4. Monitor system performance

## Contributing

We welcome contributions! Please read our contributing guidelines and submit pull requests for any improvements.

### Development Workflow
1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Submit pull request
5. Code review and merge

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions:
- Create an issue in this repository
- Join our Discord community
- Review the documentation wiki

## Roadmap

### Phase 1 (Current)
- ✅ Basic subscription plan management
- ✅ Usage tracking and billing
- ✅ Prepaid/postpaid support

### Phase 2 (Upcoming)
- 🔄 Advanced analytics dashboard
- 🔄 Multi-currency support
- 🔄 Automated scaling policies

### Phase 3 (Future)
- 📋 Machine learning price optimization
- 📋 Enterprise features
- 📋 Third-party integrations

---

Built with ❤️ on Stacks blockchain using Clarity smart contracts.