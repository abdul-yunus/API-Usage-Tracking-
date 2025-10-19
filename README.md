# API Usage Tracking Smart Contract

A robust Clarity smart contract for tracking, managing, and billing API usage on the Stacks blockchain.

## Overview

This contract enables decentralized API usage tracking with built-in quota management, billing system, and comprehensive analytics. Perfect for Web3 API providers who want transparent, on-chain usage tracking.

## Features

### 🔑 API Key Management
- **Create Keys**: Generate unique API keys with custom quotas
- **Activate/Deactivate**: Toggle key status without deleting data
- **Reset Usage**: Clear usage counters for billing periods
- **Multi-key Support**: Users can manage multiple API keys

### 💰 Billing & Balance
- **Prepaid Model**: Users add balance to their API keys
- **Dynamic Pricing**: Base price with endpoint-specific multipliers
- **Automatic Deduction**: Charges applied per API call
- **Balance Withdrawal**: Reclaim unused funds

### 📊 Usage Tracking
- **Call Logging**: Records every API call with timestamp and cost
- **Quota Enforcement**: Prevents usage beyond allocated limits
- **User Statistics**: Track total calls, spending, and key count
- **Global Metrics**: Monitor total API calls across the platform

### 🛡️ Security
- **Owner Authorization**: Only key owners can modify their keys
- **Admin Controls**: Contract owner manages pricing
- **Validation Checks**: Comprehensive input validation
- **Error Handling**: Clear error codes for all failure cases

## Data Structure

### API Keys
```clarity
{
  owner: principal,
  quota: uint,           // Maximum calls allowed
  used: uint,            // Calls used in current period
  balance: uint,         // Prepaid balance
  active: bool,          // Key status
  created-at: uint       // Block height of creation
}
```

### User Statistics
```clarity
{
  total-calls: uint,     // Lifetime API calls
  total-spent: uint,     // Total amount spent
  keys-count: uint       // Number of keys owned
}
```

### Call Logs
```clarity
{
  key-id: string,
  caller: principal,
  endpoint: string,
  timestamp: uint,
  cost: uint
}
```

## Usage Guide

### For API Users

#### 1. Create an API Key
```clarity
(contract-call? .api-tracker create-api-key "my-unique-key-id" u1000)
```
Creates a key with 1000 call quota.

#### 2. Add Balance
```clarity
(contract-call? .api-tracker add-balance "my-unique-key-id" u50000)
```
Adds 50,000 units to your key balance.

#### 3. Record API Call
```clarity
(contract-call? .api-tracker record-api-call "my-unique-key-id" "GET /users")
```
Logs the API call and deducts cost from balance.

#### 4. Check Your Stats
```clarity
(contract-call? .api-tracker get-user-stats tx-sender)
```

#### 5. Manage Your Key
```clarity
;; Update quota
(contract-call? .api-tracker update-quota "my-unique-key-id" u2000)

;; Toggle active status
(contract-call? .api-tracker toggle-key-status "my-unique-key-id")

;; Reset usage counter
(contract-call? .api-tracker reset-usage "my-unique-key-id")

;; Withdraw unused balance
(contract-call? .api-tracker withdraw-balance "my-unique-key-id" u10000)
```

### For Contract Owners

#### Set Endpoint Pricing
```clarity
(contract-call? .api-tracker set-endpoint-pricing "POST /transactions" u3)
```
Makes this endpoint 3x the base price.

#### Update Base Price
```clarity
(contract-call? .api-tracker update-base-price u1500)
```

## Read-Only Functions

### Query Key Information
```clarity
(contract-call? .api-tracker get-api-key "key-id")
```

### Check Available Quota
```clarity
(contract-call? .api-tracker check-quota-available "key-id")
```

### Calculate Call Cost
```clarity
(contract-call? .api-tracker calculate-call-cost "GET /data")
```

### Get Call Log
```clarity
(contract-call? .api-tracker get-call-log u123)
```

### View Total Calls
```clarity
(contract-call? .api-tracker get-total-api-calls)
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | API key not found |
| u102 | `err-quota-exceeded` | Usage quota exceeded |
| u103 | `err-insufficient-balance` | Insufficient balance for call |
| u104 | `err-invalid-amount` | Invalid amount provided |
| u105 | `err-already-exists` | Key ID already exists |
| u106 | `err-unauthorized` | Unauthorized access |

## Pricing Model

**Cost Calculation:**
```
Call Cost = Base Price × Endpoint Multiplier
```

- **Base Price**: Set by contract owner (default: 1000 units)
- **Endpoint Multiplier**: Per-endpoint pricing (default: 1x)

**Example:**
- Base price: 1000
- Endpoint "POST /heavy-computation": 5x multiplier
- Cost: 1000 × 5 = 5000 units per call

## Use Cases

1. **Web3 API Providers**: Monetize blockchain data APIs
2. **Oracle Services**: Track and bill oracle data requests
3. **DeFi Protocols**: Manage access to premium features
4. **NFT Platforms**: Rate-limit and bill metadata requests
5. **Analytics Services**: Track usage of on-chain analytics

## Best Practices

1. **Key IDs**: Use unique, hard-to-guess strings (e.g., UUIDs)
2. **Quota Management**: Set realistic quotas based on use case
3. **Balance Monitoring**: Keep sufficient balance to avoid disruptions
4. **Regular Resets**: Reset usage counters at billing period end
5. **Endpoint Pricing**: Set higher multipliers for resource-intensive endpoints

## Security Considerations

- Keys are not encrypted on-chain; treat key IDs as public
- Only key owners can modify their keys
- Contract owner has administrative privileges
- All transactions are publicly visible on the blockchain
- No automatic refunds; balance withdrawals are manual

## Deployment

1. Deploy contract to Stacks blockchain
2. Set initial base price
3. Configure endpoint pricing for your API
4. Integrate with your API gateway/middleware
5. Monitor usage and adjust pricing as needed

## Integration Example

```javascript
// Off-chain API middleware example
async function validateAPICall(keyId, endpoint) {
  // Check quota available
  const hasQuota = await contractCall('check-quota-available', keyId);
  
  if (hasQuota) {
    // Record the call
    await contractCall('record-api-call', keyId, endpoint);
    return { allowed: true };
  }
  
  return { allowed: false, error: 'Quota exceeded' };
}
```

