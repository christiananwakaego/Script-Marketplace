# Decentralized Script Marketplace Smart Contract

A blockchain-based marketplace smart contract that enables writers to sell scripts with automated licensing and royalty distribution on the Stacks blockchain.

## Overview

This smart contract provides a decentralized platform where script writers can list their work and buyers can purchase different types of licenses. The contract handles automated payments, royalty distribution, and license management without intermediaries.

## Features

- **Script Listing**: Writers can list scripts with metadata including title, description, genre, and IPFS content hash
- **Multiple License Types**: Support for Personal, Commercial, Exclusive, and Unlimited licenses
- **Automated Payments**: Direct payment distribution to authors with platform fee deduction
- **Royalty Management**: Configurable royalty rates up to 10%
- **License Verification**: Built-in license validity checking and expiration handling
- **Review System**: Licensed users can rate and review scripts
- **Earnings Withdrawal**: Authors can withdraw accumulated earnings
- **Administrative Controls**: Script status management and platform treasury updates

## License Types

1. **Personal License (Type 1)**: For individual, non-commercial use
2. **Commercial License (Type 2)**: For commercial projects and productions
3. **Exclusive License (Type 3)**: Exclusive rights with no expiration
4. **Unlimited License (Type 4)**: Unlimited usage rights with no expiration

## Contract Constants

- **Platform Fee**: 2.5% (250/10000 basis points)
- **Maximum Royalty Rate**: 10% (1000 basis points)
- **License Duration**: 1 year for Personal and Commercial licenses
- **Exclusive/Unlimited**: No expiration date

## Data Structures

### Scripts Map
Stores script metadata including:
- Author principal
- Title, description, and genre
- IPFS hash for content storage
- Pricing for different license types
- Royalty rate and activity status
- Creation timestamp and sales count

### Licenses Map
Tracks license purchases with:
- Script ID, buyer, and license type as composite key
- Purchase and expiry dates
- Activity status and amount paid

### Author Earnings Map
Manages author financial data:
- Total earnings across all scripts
- Withdrawable balance
- Total amount withdrawn

## Public Functions

### Script Management

#### `list-script`
```clarity
(list-script title description genre ipfs-hash personal-price commercial-price exclusive-price royalty-rate)
```
Lists a new script on the marketplace.

**Parameters:**
- `title`: Script title (max 100 characters)
- `description`: Script description (max 500 characters)
- `genre`: Script genre (max 50 characters)
- `ipfs-hash`: IPFS hash for script content (64 characters)
- `personal-price`: Price for personal license in microSTX
- `commercial-price`: Price for commercial license in microSTX
- `exclusive-price`: Price for exclusive/unlimited license in microSTX
- `royalty-rate`: Royalty rate in basis points (max 1000 = 10%)

**Returns:** Script ID if successful

#### `update-script-status`
```clarity
(update-script-status script-id is-active)
```
Allows authors to activate or deactivate their scripts.

### License Management

#### `purchase-license`
```clarity
(purchase-license script-id license-type)
```
Purchases a license for a specific script.

**Parameters:**
- `script-id`: ID of the script to license
- `license-type`: Type of license (1=Personal, 2=Commercial, 3=Exclusive, 4=Unlimited)

**Process:**
1. Validates script existence and activity
2. Calculates pricing based on license type
3. Transfers payment from buyer
4. Distributes payment to author (minus platform fee)
5. Records license with expiration if applicable
6. Updates script sales count and author earnings

### Financial Operations

#### `withdraw-earnings`
```clarity
(withdraw-earnings)
```
Allows authors to withdraw their accumulated earnings.

### Review System

#### `add-review`
```clarity
(add-review script-id rating review)
```
Allows license holders to rate and review scripts.

**Parameters:**
- `script-id`: ID of the script to review
- `rating`: Rating from 1-5 stars
- `review`: Review text (max 300 characters)

**Requirements:** Must own a license for the script

### Administrative Functions

#### `update-platform-treasury`
```clarity
(update-platform-treasury new-treasury)
```
Updates the platform treasury address (contract owner only).

## Read-Only Functions

### Information Retrieval

- `get-script-details(script-id)`: Returns complete script information
- `get-license-status(script-id, buyer, license-type)`: Returns license validity and details
- `get-author-earnings(author)`: Returns author's earnings summary
- `get-script-review(script-id, reviewer)`: Returns specific review
- `verify-license(script-id, buyer, license-type)`: Boolean license validity check
- `get-next-script-id()`: Returns the next available script ID
- `get-platform-treasury()`: Returns current platform treasury address

## Error Codes

- `u100`: Unauthorized access
- `u101`: Script not found
- `u102`: Insufficient payment
- `u103`: Script already exists
- `u104`: Invalid license type
- `u105`: License expired
- `u106`: Script not active
- `u107`: Invalid price
- `u108`: Transfer failed
- `u109`: Already purchased
- `u110`: Invalid royalty rate

## Usage Examples

### Listing a Script
```clarity
(contract-call? .script-marketplace list-script
    u"Action Thriller Script"
    u"High-octane action script with compelling characters"
    u"Action"
    "QmX7Mv9h3f2dG8kL5pN6qR9sT1uV4wY8zA2bC3dE5fG7hI9j"
    u1000000    ;; 1 STX for personal license
    u5000000    ;; 5 STX for commercial license
    u20000000   ;; 20 STX for exclusive license
    u500)       ;; 5% royalty rate
```

### Purchasing a License
```clarity
(contract-call? .script-marketplace purchase-license u1 u2) ;; Buy commercial license for script #1
```

### Checking License Validity
```clarity
(contract-call? .script-marketplace verify-license u1 'SP1234... u2)
```

## Security Considerations

- All financial transactions are atomic and use built-in STX transfer functions
- License ownership is cryptographically verified through principal addresses
- Author authorization is required for script management functions
- Platform fee calculations prevent overflow/underflow issues
- Input validation prevents invalid data states

## Deployment Requirements

- Stacks blockchain compatible environment
- Sufficient STX balance for contract deployment
- IPFS infrastructure for script content storage

## Integration Notes

- Frontend applications should verify license status before granting access
- IPFS content should be pinned to ensure availability
- Consider implementing additional metadata standards for enhanced discovery
- Rate limiting may be needed for high-volume deployments