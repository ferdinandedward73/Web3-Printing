# 3D Design Marketplace Smart Contract

## Overview

A decentralized marketplace platform built on the Stacks blockchain that enables creators to sell 3D printable design files, buyers to purchase digital models, and facilitates connections with professional 3D printing service providers for physical production.

## Features

### Core Functionality

- **Design Marketplace**: List and sell 3D printable design files as digital assets
- **Service Provider Network**: Connect with professional printing services for physical production
- **Secure Transactions**: Automated payment processing with platform commission system
- **Rating System**: Review and rate both designs and service providers
- **Order Management**: Track printing service orders from request to completion
- **Access Control**: Secure design file access for verified purchasers only

### Platform Management

- **Pausable Contract**: Administrative control to halt operations when needed
- **Configurable Commission**: Adjustable platform fee (maximum 10%)
- **Earnings Tracking**: Monitor and withdraw accumulated platform revenue

## Design Categories

1. Electronics
2. Automotive
3. Home Goods
4. Toys & Games
5. Jewelry
6. Other

## Order Status Lifecycle

1. **Pending**: Order created, awaiting acceptance
2. **In Progress**: Work has begun on the order
3. **Completed**: Order finished and payment processed
4. **Cancelled**: Order terminated before completion
5. **Disputed**: Issues requiring resolution

## Contract Functions

### Read-Only Functions

#### Platform Information
- `is-contract-paused()`: Check if contract operations are paused
- `get-platform-commission-rate()`: Get current platform fee in basis points
- `fetch-platform-earnings()`: View accumulated platform revenue

#### Design Information
- `fetch-design-info(design-id)`: Retrieve complete design listing details
- `verify-design-ownership(customer, design-id)`: Check if customer owns a design
- `fetch-customer-design-rating(customer, design-id)`: Get customer's rating for a design

#### Service Provider Information
- `fetch-printer-profile(printer-principal)`: Get service provider profile
- `fetch-customer-printer-rating(customer, printer-principal)`: Get customer's rating for a printer

#### Order Information
- `fetch-order-info(order-id)`: Retrieve order transaction details

### Public Functions

#### Administrative Functions
- `set-contract-pause-state(should-pause)`: Enable or disable contract operations
- `adjust-commission-rate(new-rate-basis-points)`: Update platform commission (max 1000 = 10%)
- `withdraw-earnings(withdrawal-amount)`: Withdraw platform commission fees

#### Design Creator Functions
- `list-new-design(title, description, category, price, design-file-hash, preview-hash)`: Create new design listing
- `update-design-listing(design-id, title, description, price, is-available)`: Modify existing listing

#### Service Provider Functions
- `register-as-printer(company-name, service-details, location, hourly-rate)`: Register as printing service
- `update-printer-profile(company-name, service-details, location, hourly-rate, is-accepting-work)`: Update provider profile
- `update-order-status(order-id, new-status)`: Update print order status

#### Customer Functions
- `purchase-design(design-id)`: Buy a 3D design file
- `request-custom-print(printer-principal, estimated-price, project-notes)`: Request printing without marketplace design
- `request-print-with-design(printer-principal, design-id, estimated-price, project-notes)`: Request printing with owned design
- `complete-print-payment(order-id)`: Pay for completed print order
- `rate-design(design-id, rating)`: Rate a purchased design (1-5 stars)
- `rate-printer(printer-principal, order-id, rating)`: Rate a service provider (1-5 stars)

## Technical Details

### Payment Distribution

When a design is purchased:
- Creator receives: Price minus platform commission
- Platform receives: Commission percentage (default 2.5%)
- Buyer receives: Immediate access to design files

When a print order is completed:
- Service provider receives: Payment minus platform commission
- Platform receives: Commission percentage
- Commission is calculated as: (payment * commission-rate) / 10000

### Data Storage

**Design Catalog**: Stores design metadata, pricing, IPFS hashes, statistics, and ratings

**Printer Service Registry**: Contains service provider profiles, rates, availability, and performance metrics

**Transaction Ledger**: Records all marketplace transactions and order details

**Ownership Tracking**: Maps customer-design pairs for access control

**Rating Ledgers**: Stores customer ratings for designs and service providers

### Input Validation

All text inputs are sanitized and validated:
- Names: Maximum 64 characters
- Descriptions: Maximum 256 characters
- IPFS hashes: Maximum 64 characters
- Empty or invalid strings are replaced with placeholder values

### Error Codes

- `404`: Resource not found
- `401`: Unauthorized access
- `400`: Invalid price
- `402`: Insufficient funds
- `409`: Resource already exists
- `422`: Invalid status
- `403`: Self-purchase not allowed
- `405`: Invalid rating value
- `406`: Order not completed
- `407`: Already rated
- `503`: Contract paused
- `408`: Invalid input

## Security Features

- Only design creators can update their listings
- Only service providers can update their order statuses
- Only order customers can complete payment and submit ratings
- Self-purchase prevention for both designs and services
- Duplicate rating prevention
- Price validation (must be greater than zero)
- Platform commission capped at 10%
- Administrative functions restricted to contract deployer

## Rating System

- Ratings range from 1 to 5 stars
- Stored as hundredths for precision (e.g., 4.5 stars = 450)
- Average ratings calculated using weighted arithmetic mean
- One rating per customer per design/service provider
- Ratings only allowed after ownership/order completion

## Getting Started

### For Design Creators

1. Deploy the contract or connect to existing deployment
2. Call `list-new-design()` with your design details and IPFS hashes
3. Update availability and pricing as needed
4. Receive automatic payments when designs are purchased

### For Service Providers

1. Call `register-as-printer()` with your business details
2. Update your profile and availability status
3. Manage incoming print orders through status updates
4. Receive payment upon order completion

### For Customers

1. Browse available designs and service providers
2. Purchase designs using `purchase-design()`
3. Request printing services with or without marketplace designs
4. Complete payment for finished orders
5. Rate your experience with designs and service providers