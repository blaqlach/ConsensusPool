# ConsensusPool

An automated market maker (AMM) whose security and transaction finality are rooted in the hybrid consensus mechanism of both Bitcoin (PoX) and Stacks. ConsensusPool ensures trustless cross-chain asset validation through Bitcoin's proof-of-work security anchored to Stacks blockchain operations.

## Overview

ConsensusPool is a decentralized liquidity protocol built on Stacks that leverages the unique hybrid consensus mechanism combining Bitcoin's Proof-of-Transfer (PoX) with Stacks' microblocks for secure, trustless asset swaps. The protocol implements a constant product AMM formula (x * y = k) with cross-chain validation capabilities anchored to Bitcoin block heights.

## Features

- **Hybrid Consensus Security**: Leverages Stacks' unique Bitcoin-anchored consensus for enhanced security and finality
- **Automated Market Making**: Implements constant product formula (x * y = k) for efficient price discovery
- **Liquidity Provisioning**: Users can provide liquidity and earn fees proportional to their pool share
- **Cross-Chain Validation**: Track and validate transactions using Bitcoin block height checkpoints
- **Slippage Protection**: Built-in deadline and minimum output parameters for all trading operations
- **LP Token System**: Fungible token representing liquidity provider shares in the pool
- **Trading Fee**: 0.3% fee on all swaps, distributed to liquidity providers
- **Emergency Controls**: Protocol pause/resume functionality for security management
- **Permanent Liquidity Lock**: Minimum liquidity threshold to prevent division by zero attacks

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Protocol Parameters
- **Trading Fee**: 0.3% (30 basis points)
- **Minimum Liquidity**: 1000 units (permanently locked)
- **LP Token**: consensus-lp-token (fungible token)

### Core Mechanisms
- **AMM Formula**: Constant product (x * y = k)
- **Initial Liquidity**: Calculated using geometric mean (sqrt(x * y))
- **Fee Distribution**: Protocol fees remain in reserves, increasing value per LP token
- **Price Oracle**: On-chain price calculation based on reserve ratios

## Installation

### Prerequisites

- [Node.js](https://nodejs.org/) (v18 or higher)
- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/tutorials/stacks-cli)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ConsensusPool
```

2. Navigate to the contract directory:
```bash
cd ConsensusPool_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Initialize Pool

The contract owner must initialize the pool before any trading can occur:

```clarity
(contract-call? .ConsensusPool initialize-pool u1000000 u5000000)
```

This creates an initial pool with 1,000,000 STX and 5,000,000 tokens.

### Add Liquidity

Provide liquidity to earn a share of trading fees:

```clarity
(contract-call? .ConsensusPool add-liquidity
  u100000          ;; STX amount
  u500000          ;; Token amount
  u0               ;; Minimum LP tokens (slippage protection)
  u1000            ;; Deadline (block height)
)
```

The function automatically calculates optimal amounts and returns LP tokens proportional to your contribution.

### Remove Liquidity

Burn LP tokens to withdraw your share of the pool:

```clarity
(contract-call? .ConsensusPool remove-liquidity
  u50000           ;; LP tokens to burn
  u40000           ;; Minimum STX to receive
  u200000          ;; Minimum tokens to receive
  u1000            ;; Deadline (block height)
)
```

### Swap STX for Tokens

Execute a swap with slippage protection:

```clarity
(contract-call? .ConsensusPool swap-stx-for-token
  u10000           ;; STX input amount
  u48000           ;; Minimum tokens out (0.3% fee applied)
  u1000            ;; Deadline (block height)
)
```

### Swap Tokens for STX

Trade tokens back to STX:

```clarity
(contract-call? .ConsensusPool swap-token-for-stx
  u50000           ;; Token input amount
  u9000            ;; Minimum STX out (0.3% fee applied)
  u1000            ;; Deadline (block height)
)
```

### Validate Cross-Chain Transaction

Register and validate a cross-chain transaction using Bitcoin block height:

```clarity
(contract-call? .ConsensusPool validate-cross-chain-tx
  0x1234...        ;; Bitcoin transaction ID (32 bytes)
  u800000          ;; Bitcoin block height
  u1000000         ;; Amount being validated
)
```

This creates a validation checkpoint linking the Stacks transaction to a specific Bitcoin block.

## Contract Functions Documentation

### Public Functions

#### initialize-pool
```clarity
(initialize-pool (initial-stx uint) (initial-token uint))
```
Initializes the liquidity pool with initial reserves. Can only be called once by the contract owner.

**Parameters:**
- `initial-stx`: Initial STX reserve amount
- `initial-token`: Initial token reserve amount

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner
- `err-pool-already-initialized` (u106): Pool has already been initialized
- `err-zero-amount` (u108): Initial amounts must be greater than zero

---

#### add-liquidity
```clarity
(add-liquidity (stx-amount uint) (token-amount uint) (min-lp-tokens uint) (deadline uint))
```
Adds liquidity to the pool and mints LP tokens proportional to the contribution.

**Parameters:**
- `stx-amount`: Maximum STX to deposit
- `token-amount`: Maximum tokens to deposit
- `min-lp-tokens`: Minimum LP tokens to receive (slippage protection)
- `deadline`: Block height deadline for transaction execution

**Returns:** `(response {lp-tokens: uint, stx-amount: uint, token-amount: uint} uint)`

**Errors:**
- `err-pool-not-initialized` (u105): Pool must be initialized first
- `err-not-authorized` (u101): Protocol is paused
- `err-deadline-exceeded` (u110): Current block height exceeds deadline
- `err-zero-amount` (u108): Amounts must be greater than zero
- `err-slippage-exceeded` (u104): LP tokens received below minimum

---

#### remove-liquidity
```clarity
(remove-liquidity (lp-amount uint) (min-stx uint) (min-token uint) (deadline uint))
```
Removes liquidity from the pool by burning LP tokens and withdrawing proportional reserves.

**Parameters:**
- `lp-amount`: Amount of LP tokens to burn
- `min-stx`: Minimum STX to receive (slippage protection)
- `min-token`: Minimum tokens to receive (slippage protection)
- `deadline`: Block height deadline for transaction execution

**Returns:** `(response {stx-amount: uint, token-amount: uint} uint)`

**Errors:**
- `err-pool-not-initialized` (u105): Pool must be initialized first
- `err-not-authorized` (u101): Protocol is paused
- `err-deadline-exceeded` (u110): Current block height exceeds deadline
- `err-zero-amount` (u108): LP amount must be greater than zero
- `err-slippage-exceeded` (u104): Output amounts below minimum thresholds

---

#### swap-stx-for-token
```clarity
(swap-stx-for-token (stx-in uint) (min-token-out uint) (deadline uint))
```
Swaps STX for tokens using the constant product formula. A 0.3% fee is applied.

**Parameters:**
- `stx-in`: Amount of STX to swap
- `min-token-out`: Minimum tokens to receive (slippage protection)
- `deadline`: Block height deadline for transaction execution

**Returns:** `(response {token-out: uint, stx-in: uint} uint)`

**Errors:**
- `err-pool-not-initialized` (u105): Pool must be initialized first
- `err-not-authorized` (u101): Protocol is paused
- `err-deadline-exceeded` (u110): Current block height exceeds deadline
- `err-zero-amount` (u108): Input amount must be greater than zero
- `err-slippage-exceeded` (u104): Output tokens below minimum threshold
- `err-insufficient-liquidity` (u107): Not enough tokens in the pool

---

#### swap-token-for-stx
```clarity
(swap-token-for-stx (token-in uint) (min-stx-out uint) (deadline uint))
```
Swaps tokens for STX using the constant product formula. A 0.3% fee is applied.

**Parameters:**
- `token-in`: Amount of tokens to swap
- `min-stx-out`: Minimum STX to receive (slippage protection)
- `deadline`: Block height deadline for transaction execution

**Returns:** `(response {stx-out: uint, token-in: uint} uint)`

**Errors:**
- `err-pool-not-initialized` (u105): Pool must be initialized first
- `err-not-authorized` (u101): Protocol is paused
- `err-deadline-exceeded` (u110): Current block height exceeds deadline
- `err-zero-amount` (u108): Input amount must be greater than zero
- `err-slippage-exceeded` (u104): Output STX below minimum threshold
- `err-insufficient-liquidity` (u107): Not enough STX in the pool

---

#### validate-cross-chain-tx
```clarity
(validate-cross-chain-tx (tx-id (buff 32)) (btc-height uint) (amount uint))
```
Validates a cross-chain transaction by creating a checkpoint linked to a Bitcoin block height.

**Parameters:**
- `tx-id`: Bitcoin transaction ID (32-byte buffer)
- `btc-height`: Bitcoin block height for validation anchor
- `amount`: Amount being validated

**Returns:** `(response bool uint)`

**Errors:**
- `err-invalid-amount` (u103): Bitcoin height must be greater than last validated height

---

#### pause-protocol
```clarity
(pause-protocol)
```
Emergency function to pause all protocol operations. Owner only.

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner

---

#### resume-protocol
```clarity
(resume-protocol)
```
Resumes protocol operations after a pause. Owner only.

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only` (u100): Caller is not the contract owner

---

### Read-Only Functions

#### get-reserves
```clarity
(get-reserves)
```
Returns the current STX and token reserves in the pool.

**Returns:** `(response {stx: uint, token: uint} uint)`

---

#### get-total-liquidity
```clarity
(get-total-liquidity)
```
Returns the total supply of LP tokens.

**Returns:** `(response uint uint)`

---

#### get-lp-balance
```clarity
(get-lp-balance (user principal))
```
Returns the LP token balance for a specific user.

**Parameters:**
- `user`: Principal address of the user

**Returns:** `(response uint uint)`

---

#### get-amount-out
```clarity
(get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
```
Calculates the output amount for a given input amount, accounting for the 0.3% fee.

**Parameters:**
- `amount-in`: Input amount
- `reserve-in`: Reserve of input token
- `reserve-out`: Reserve of output token

**Returns:** `(response uint uint)`

---

#### is-pool-initialized
```clarity
(is-pool-initialized)
```
Checks if the pool has been initialized.

**Returns:** `(response bool uint)`

---

#### is-protocol-paused
```clarity
(is-protocol-paused)
```
Checks if the protocol is currently paused.

**Returns:** `(response bool uint)`

---

#### get-last-validated-btc-height
```clarity
(get-last-validated-btc-height)
```
Returns the last Bitcoin block height that was validated.

**Returns:** `(response uint uint)`

---

#### get-validation-checkpoint
```clarity
(get-validation-checkpoint (btc-height uint))
```
Retrieves validation checkpoint data for a specific Bitcoin block height.

**Parameters:**
- `btc-height`: Bitcoin block height to query

**Returns:** `(response (optional {stacks-height: uint, validator: principal, validated-at: uint}) uint)`

---

#### get-cross-chain-tx
```clarity
(get-cross-chain-tx (tx-id (buff 32)))
```
Retrieves details of a pending or validated cross-chain transaction.

**Parameters:**
- `tx-id`: Bitcoin transaction ID (32-byte buffer)

**Returns:** `(response (optional {sender: principal, amount: uint, validated: bool, btc-height: uint}) uint)`

---

#### get-token-price
```clarity
(get-token-price)
```
Calculates the current price of tokens in terms of STX (multiplied by 1,000,000 for precision).

**Returns:** `(response uint uint)`

**Errors:**
- `err-pool-not-initialized` (u105): Pool must be initialized first

---

## Deployment Guide

### Devnet Deployment

1. Start local devnet:
```bash
clarinet integrate
```

2. Deploy the contract in the Clarinet console:
```clarity
::deploy_contract ConsensusPool contracts/ConsensusPool.clar
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Update mainnet configuration in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Review the generated deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

**Important:** Ensure you have sufficient STX for deployment fees and initial pool funding.

### Post-Deployment Steps

1. Initialize the pool with initial liquidity:
```bash
stx call_contract_func <contract-address> ConsensusPool initialize-pool \
  -e '{"initial-stx": "u1000000", "initial-token": "u5000000"}'
```

2. Verify pool initialization:
```bash
stx call_readonly_func <contract-address> ConsensusPool is-pool-initialized
```

3. Check initial reserves:
```bash
stx call_readonly_func <contract-address> ConsensusPool get-reserves
```

## Security Notes

### Audit Status
This contract has not been formally audited. Use at your own risk in production environments.

### Security Features

1. **Owner-Only Functions**: Critical functions like initialization and protocol pause are restricted to the contract owner
2. **Reentrancy Protection**: Clarity's design prevents reentrancy attacks
3. **Integer Overflow Protection**: Clarity uses checked arithmetic
4. **Minimum Liquidity Lock**: 1000 units of liquidity permanently locked to prevent edge cases
5. **Deadline Protection**: All time-sensitive operations include deadline checks
6. **Slippage Protection**: Users can specify minimum output amounts for all swaps and liquidity operations
7. **Protocol Pause**: Emergency pause functionality for security incidents

### Known Limitations

1. **Token Validation**: The contract tracks token balances in a map but doesn't enforce external token transfers. Integration should use actual SIP-010 compliant tokens
2. **Price Oracle Manipulation**: Large trades can significantly impact pool ratios. Consider using external price feeds for large operations
3. **Cross-Chain Validation**: The `validate-cross-chain-tx` function stores validation data but doesn't verify Bitcoin transaction inclusion. External verification mechanisms should be implemented
4. **No Flashloan Protection**: While Clarity's execution model provides some protection, the contract doesn't implement explicit flashloan safeguards

### Best Practices

1. **Always Use Deadlines**: Set reasonable deadlines to prevent transactions from executing at unfavorable prices
2. **Set Slippage Tolerance**: Calculate and set appropriate minimum output amounts based on acceptable slippage
3. **Monitor Pool Depth**: Large trades relative to pool size will experience significant price impact
4. **Verify Transactions**: Always verify transaction success and returned values
5. **Test on Testnet**: Thoroughly test all operations on testnet before mainnet deployment
6. **Keep Private Keys Secure**: Contract owner key controls critical functions

### Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner privileges |
| u101 | err-not-authorized | Protocol is paused or unauthorized action |
| u102 | err-insufficient-balance | Insufficient balance for operation |
| u103 | err-invalid-amount | Amount validation failed |
| u104 | err-slippage-exceeded | Output below minimum threshold |
| u105 | err-pool-not-initialized | Pool must be initialized first |
| u106 | err-pool-already-initialized | Pool can only be initialized once |
| u107 | err-insufficient-liquidity | Not enough liquidity in pool |
| u108 | err-zero-amount | Amount must be greater than zero |
| u109 | err-invalid-pair | Trading pair validation failed |
| u110 | err-deadline-exceeded | Transaction deadline has passed |

## Testing

### Run Tests

Execute the test suite:
```bash
npm test
```

### Run Tests with Coverage
```bash
npm run test:report
```

### Watch Mode
Automatically run tests on file changes:
```bash
npm run test:watch
```

## Architecture

### Hybrid Consensus Integration

ConsensusPool leverages Stacks' unique architecture where:

1. **Bitcoin Anchoring**: Stacks blocks are anchored to Bitcoin through the Proof-of-Transfer (PoX) mechanism
2. **Transaction Finality**: Transactions inherit Bitcoin's finality guarantees
3. **Cross-Chain Validation**: Bitcoin block heights serve as immutable checkpoints for cross-chain operations
4. **Security Model**: Combined security of Bitcoin's PoW and Stacks' leader election

### AMM Design

The protocol implements a constant product market maker:

```
x * y = k

Where:
- x = STX reserve
- y = Token reserve
- k = Constant (increases with fees)
```

**Fee Mechanism:**
- 0.3% fee on all swaps
- Fees remain in reserves, increasing value per LP token
- No protocol fee (100% to liquidity providers)

**Price Impact:**
```
output = (input * 0.997 * reserve_out) / (reserve_in + input * 0.997)
```

### Data Structures

1. **Pool State**: Global variables tracking reserves and liquidity
2. **LP Tokens**: Fungible token representing pool shares
3. **Validation Checkpoints**: Maps linking Bitcoin heights to Stacks blocks
4. **Pending Transactions**: Tracking cross-chain transaction status

## Contributing

Contributions are welcome. Please:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a detailed description

## License

This project's license should be specified by the project maintainers.

## Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [Stacks Blockchain API](https://docs.hiro.so/api)
- [Proof-of-Transfer Whitepaper](https://www.blockstack.org/pox.pdf)

## Support

For questions, issues, or contributions, please open an issue in the repository.
