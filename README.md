# 🚜 Farm Equipment Rental Platform

A decentralized peer-to-peer marketplace for agricultural machinery rentals built on the Stacks blockchain using Clarity smart contracts.

## 🌾 Overview

This platform enables farmers to rent out their unused agricultural equipment to other farmers in a trustless, blockchain-based system. All transactions are recorded on-chain, ensuring transparency and security for both equipment owners and renters.

## ✨ Features

- 📋 **Equipment Registration**: Owners can list their farm equipment with details and daily rates
- 🔍 **Equipment Discovery**: Browse available equipment by type, location, and price
- 💰 **Secure Rentals**: Automated payment handling with security deposits
- ⏰ **Time-based Contracts**: Rental periods tracked by blockchain blocks
- 🛡️ **Dispute Resolution**: Overdue rental protection for equipment owners
- 📊 **Rental History**: Complete transaction history for all users

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Run clarinet console to interact with the contract

## 📖 Usage Guide

### For Equipment Owners

#### Register Your Equipment
```clarity
(contract-call? .farm-equipment-rental register-equipment 
  "John Deere Tractor" 
  "Heavy-duty tractor suitable for plowing and harvesting" 
  u50 
  "Iowa, USA" 
  "Tractor")
```

#### Update Equipment Availability
```clarity
(contract-call? .farm-equipment-rental update-equipment-availability u1 false)
```

#### Claim Overdue Rentals
```clarity
(contract-call? .farm-equipment-rental claim-overdue-rental u1)
```

### For Renters

#### Rent Equipment
```clarity
(contract-call? .farm-equipment-rental rent-equipment u1 u1440)
```

#### Complete Rental
```clarity
(contract-call? .farm-equipment-rental complete-rental u1)
```

### Read-Only Functions

#### Check Equipment Details
```clarity
(contract-call? .farm-equipment-rental get-equipment u1)
```

#### Check Rental Status
```clarity
(contract-call? .farm-equipment-rental get-rental-status u1)
```

#### Verify Equipment Availability
```clarity
(contract-call? .farm-equipment-rental is-equipment-available u1)
```

## 💡 How It Works

1. **Equipment Registration**: Farmers register their equipment with daily rental rates
2. **Rental Request**: Renters pay total cost + security deposit upfront
3. **Active Rental**: Equipment becomes unavailable during rental period
4. **Completion**: Either party can complete the rental, releasing funds appropriately
5. **Overdue Protection**: Owners can claim full payment if rental exceeds agreed timeframe

## 🔧 Contract Functions

### Public Functions
- `register-equipment` - List new equipment for rent
- `update-equipment-availability` - Toggle equipment availability
- `rent-equipment` - Rent available equipment
- `complete-rental` - End active rental
- `claim-overdue-rental` - Claim payment for overdue rentals

### Read-Only Functions
- `get-equipment` - Retrieve equipment details
- `get-rental` - Get rental information
- `get-active-rental-for-equipment` - Check active rental for equipment
- `is-equipment-available` - Check equipment availability
- `get-rental-status` - Get comprehensive rental status

## 🏗️ Architecture

The contract uses several data structures:
- **Equipment Map**: Stores all registered equipment details
- **Rentals Map**: Tracks all rental agreements
- **Active Rentals Map**: Maps equipment to current rentals
- **User Maps**: Track user ownership and rental history

## 🔒 Security Features

- ✅ Owner authorization checks
- ✅ Payment validation
- ✅ Security deposit system
- ✅ Overdue rental protection
- ✅ Double-spending prevention

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📄 License

This project is open source and available under the MIT License.
```

**Git Commit Message:**
```
feat: implement decentralized farm equipment rental MVP with P2P leasing and on-chain tracking
```

**GitHub Pull Request Title:**
```
🚜 Add Farm Equipment Rental Smart Contract MVP
```

**GitHub Pull Request Description:**
```
## Summary
Implements a complete MVP for decentralized farm equipment rentals enabling peer-to-peer leasing of agricultural machinery with full on-chain tracking.

## What's Added
- Smart contract for equipment registration and rental management
- Secure payment system with security deposits
- Time-based rental periods tracked by blockchain blocks
- Overdue rental protection for equipment owners
- Complete rental lifecycle management
- Comprehensive read-only functions for data retrieval

## Key Features
- Equipment owners can register and manage their machinery listings
- Renters can browse and rent available equipment with automated payments
- Security deposits protect against equipment damage or theft
- Overdue rental claims ensure owners are compensated fairly
- All transactions are recorded immutably on-chain

## Testing
Contract includes proper error handling and authorization checks. Ready for Clarinet testing environment.
