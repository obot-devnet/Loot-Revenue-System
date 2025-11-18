# Loot Box Economy Manager

A Clarity smart contract for managing a configurable loot box economy system with dynamic pricing, supply controls, temporal availability windows, purchase tracking, and administrative governance.

## Overview

This contract implements a comprehensive loot box management system for fantasy gaming economies. It supports multiple box types with individual configurations, time-based availability windows, supply limits, purchase tracking, and granular administrative controls.

## Features

- Configurable loot box types with unique attributes
- Dynamic pricing with validation bounds
- Supply management with maximum caps
- Temporal availability windows (start/end times)
- Purchase and opening statistics tracking
- Revenue tracking per box type
- Administrative permission system
- Global and individual pause controls
- Rarity weight configuration per box type
- Bonus multiplier system

## Contract Architecture

### Constants

**Error Codes:**
- `ERR-UNAUTHORIZED` (u100): Caller lacks required permissions
- `ERR-NOT-FOUND` (u101): Requested box type does not exist
- `ERR-INVALID-INPUT` (u102): Invalid parameter provided
- `ERR-SYSTEM-PAUSED` (u103): System-wide operations paused
- `ERR-NOT-AVAILABLE` (u104): Box not currently available for purchase
- `ERR-SUPPLY-EXCEEDED` (u105): Purchase would exceed maximum supply
- `ERR-PRICE-INVALID` (u106): Price outside allowed bounds
- `ERR-SUPPLY-INVALID` (u107): Supply configuration invalid
- `ERR-TIMEFRAME-INVALID` (u108): Invalid time window configuration
- `ERR-PRINCIPAL-INVALID` (u109): Invalid principal address
- `ERR-STRING-INVALID` (u110): Invalid string input

**Predefined Box IDs:**
- `box-id-common` (u1): Basic loot box
- `box-id-warrior` (u2): Warrior-themed box
- `box-id-mage` (u3): Mage-themed box
- `box-id-archer` (u4): Archer-themed box
- `box-id-legendary` (u5): Premium legendary box

**System Limits:**
- `max-supply-cap`: u1000000 (maximum supply per box type)
- `max-price-limit`: u100000000 (maximum price in microSTX)
- `min-price-limit`: u1000000 (minimum price in microSTX)

### Data Structures

**Loot Box Configuration:**
```clarity
{
  name: (string-ascii 50),
  description: (string-ascii 200),
  price-microstx: uint,
  max-supply: uint,
  minted-count: uint,
  available-from: uint,
  available-until: uint,
  is-active: bool,
  is-paused: bool,
  created-at: uint,
  updated-at: uint,
  rarity-weights: (list 5 uint),
  bonus-multiplier: uint
}
```

**Purchase Statistics:**
```clarity
{
  total-purchases: uint,
  total-openings: uint,
  revenue-collected: uint,
  last-purchase-time: uint
}
```

## Public Functions

### Administrative Functions

#### `add-admin`
Grants administrative permissions to a principal.

**Parameters:**
- `admin-address` (principal): Address to grant admin rights

**Authorization:** Contract owner only

**Returns:** `(response bool uint)`

#### `remove-admin`
Revokes administrative permissions from a principal.

**Parameters:**
- `admin-address` (principal): Address to revoke admin rights

**Authorization:** Contract owner only

**Returns:** `(response bool uint)`

#### `create-box-type`
Creates a new loot box type with specified configuration.

**Parameters:**
- `name` (string-ascii 50): Box name
- `description` (string-ascii 200): Box description
- `price-microstx` (uint): Price in microSTX
- `max-supply` (uint): Maximum supply allowed
- `available-from` (uint): Start time (Unix timestamp)
- `available-until` (uint): End time (Unix timestamp)
- `rarity-weights` (list 5 uint): List of 5 rarity weights
- `bonus-multiplier` (uint): Bonus multiplier value

**Authorization:** Contract owner or admin

**Returns:** `(response uint uint)` - Returns new box ID on success

**Validations:**
- Price must be between min-price-limit and max-price-limit
- Supply must be between 1 and max-supply-cap
- available-from must be less than available-until
- rarity-weights must contain exactly 5 elements
- bonus-multiplier must be greater than 0

#### `update-price`
Updates the price of an existing box type.

**Parameters:**
- `box-id` (uint): ID of box to update
- `new-price` (uint): New price in microSTX

**Authorization:** Contract owner or admin

**Returns:** `(response bool uint)`

#### `update-availability`
Updates supply, time window, and active status of a box type.

**Parameters:**
- `box-id` (uint): ID of box to update
- `new-max-supply` (uint): New maximum supply
- `new-start` (uint): New start time
- `new-end` (uint): New end time
- `active-status` (bool): Active/inactive status

**Authorization:** Contract owner or admin

**Returns:** `(response bool uint)`

**Validations:**
- new-max-supply must be >= current minted-count
- new-start must be < new-end

#### `set-pause-state`
Sets the pause state for a specific box type.

**Parameters:**
- `box-id` (uint): ID of box to pause/unpause
- `paused` (bool): Pause state

**Authorization:** Contract owner or admin

**Returns:** `(response bool uint)`

#### `set-global-pause`
Sets the global pause state affecting all operations.

**Parameters:**
- `paused` (bool): Global pause state

**Authorization:** Contract owner or admin

**Returns:** `(response bool uint)`

### Transaction Functions

#### `record-purchase`
Records a purchase transaction, updating minted count and statistics.

**Parameters:**
- `box-id` (uint): ID of box purchased
- `quantity` (uint): Number of boxes purchased

**Returns:** `(response bool uint)`

**Effects:**
- Increments minted-count by quantity
- Updates total-purchases
- Calculates and adds revenue
- Records last-purchase-time

**Validations:**
- Box must exist
- Quantity must be > 0
- New minted count must not exceed max-supply

#### `record-opening`
Records box opening events for statistics tracking.

**Parameters:**
- `box-id` (uint): ID of box opened
- `quantity` (uint): Number of boxes opened

**Returns:** `(response bool uint)`

**Effects:**
- Increments total-openings by quantity

## Read-Only Functions

### `get-box-details`
Retrieves complete configuration and statistics for a box type.

**Parameters:**
- `box-id` (uint): ID of box to query

**Returns:** 
```clarity
(response {
  configuration: {...},
  statistics: {...}
} uint)
```

### `get-all-boxes`
Retrieves details for all predefined box types (IDs 1-5).

**Returns:** `(response (list 5 ...) uint)`

### `is-purchasable`
Checks if a box type is currently available for purchase.

**Parameters:**
- `box-id` (uint): ID of box to check

**Returns:** `(response bool uint)`

**Checks:**
- Box is active
- Box is not paused
- System is not globally paused
- Current time is within availability window
- Supply has not been exhausted

### `get-price`
Returns the current price of a box type.

**Parameters:**
- `box-id` (uint): ID of box to query

**Returns:** `(response uint uint)` - Price in microSTX

### `get-remaining-supply`
Returns the remaining supply for a box type.

**Parameters:**
- `box-id` (uint): ID of box to query

**Returns:** `(response uint uint)` - Remaining supply count

## Initial Configuration

The contract initializes with five predefined box types:

### Common Loot Box (ID: 1)
- Price: 5,000,000 microSTX (5 STX)
- Max Supply: 100,000
- Rarity Weights: [6000, 2500, 1000, 400, 100]
- Bonus Multiplier: 100

### Warrior Loot Box (ID: 2)
- Price: 10,000,000 microSTX (10 STX)
- Max Supply: 50,000
- Rarity Weights: [5000, 3000, 1500, 500, 100]
- Bonus Multiplier: 110

### Mage Loot Box (ID: 3)
- Price: 10,000,000 microSTX (10 STX)
- Max Supply: 50,000
- Rarity Weights: [5000, 3000, 1500, 500, 100]
- Bonus Multiplier: 110

### Archer Loot Box (ID: 4)
- Price: 10,000,000 microSTX (10 STX)
- Max Supply: 50,000
- Rarity Weights: [5000, 3000, 1500, 500, 100]
- Bonus Multiplier: 110

### Legendary Loot Box (ID: 5)
- Price: 50,000,000 microSTX (50 STX)
- Max Supply: 10,000
- Rarity Weights: [2000, 3000, 3000, 1500, 500]
- Bonus Multiplier: 150

All boxes are initially active with availability from timestamp 0 to 999999999999.
