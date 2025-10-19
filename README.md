# ArbitrationEscrow

A multi-signature wallet smart contract for dispute resolution requiring arbitrator and party approval on the Stacks blockchain.

## Description

ArbitrationEscrow is a Clarity smart contract that enables secure escrow transactions between buyers and sellers with built-in dispute resolution mechanisms. The contract requires approval from both parties (buyer and seller) for normal transaction completion, and includes an arbitrator who can resolve disputes if they arise. This three-party system ensures fair and transparent handling of escrowed funds.

## Features

- **Multi-Party Escrow System**: Supports buyer, seller, and arbitrator roles for each escrow transaction
- **Dual-Approval Mechanism**: Requires both buyer and seller approval to release funds under normal circumstances
- **Dispute Resolution**: Built-in dispute mechanism where an independent arbitrator can make binding decisions
- **State Management**: Comprehensive state tracking (Pending, Funded, Dispute, Completed, Cancelled)
- **Secure Fund Handling**: Funds are held by the contract until conditions for release are met
- **Flexible Outcomes**: Arbitrator can decide to release funds to seller or refund to buyer during disputes
- **Transaction Descriptions**: Support for ASCII descriptions to document the purpose of each escrow
- **Cancellation Support**: Buyers can cancel unfunded escrows

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2
- **Epoch**: 2.5
- **Token**: STX (native Stacks token)
- **Version**: 1.0.0

### Contract States

The contract manages five distinct states for escrow transactions:

- `STATE-PENDING (0)`: Escrow created but not yet funded
- `STATE-FUNDED (1)`: Buyer has deposited funds into escrow
- `STATE-DISPUTE (2)`: A party has raised a dispute requiring arbitrator intervention
- `STATE-COMPLETED (3)`: Funds have been released to the final recipient
- `STATE-CANCELLED (4)`: Escrow was cancelled before funding

### Error Codes

- `ERR-NOT-AUTHORIZED (100)`: Caller is not authorized to perform this action
- `ERR-ESCROW-NOT-FOUND (101)`: Escrow ID does not exist
- `ERR-ESCROW-ALREADY-EXISTS (102)`: Escrow ID already exists
- `ERR-INVALID-AMOUNT (103)`: Amount must be greater than zero
- `ERR-ESCROW-COMPLETED (104)`: Escrow has already been completed
- `ERR-ESCROW-CANCELLED (105)`: Escrow has been cancelled
- `ERR-INSUFFICIENT-BALANCE (106)`: Insufficient balance for operation
- `ERR-ALREADY-APPROVED (107)`: Party has already approved this escrow
- `ERR-INVALID-STATE (108)`: Operation not valid for current escrow state
- `ERR-TRANSFER-FAILED (109)`: STX transfer operation failed

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ArbitrationEscrow
```

2. Navigate to the contract directory:
```bash
cd ArbitrationEscrow_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating an Escrow

```clarity
;; Buyer creates an escrow for 1000 STX
(contract-call? .ArbitrationEscrow create-escrow
    'ST2SELLER... ;; seller principal
    'ST3ARBITRATOR... ;; arbitrator principal
    u1000000 ;; amount in microSTX (1 STX = 1,000,000 microSTX)
    "Payment for web development services" ;; description
)
;; Returns: (ok u1) - escrow ID
```

### Funding an Escrow

```clarity
;; Buyer funds the escrow with the agreed amount
(contract-call? .ArbitrationEscrow fund-escrow u1)
;; Returns: (ok true)
```

### Approving Release (Normal Flow)

```clarity
;; Seller approves release after delivering goods/services
(contract-call? .ArbitrationEscrow approve-release u1)
;; Returns: (ok true)

;; Buyer approves release after receiving goods/services
(contract-call? .ArbitrationEscrow approve-release u1)
;; Returns: (ok true)
;; Funds automatically released to seller when both approve
```

### Raising a Dispute

```clarity
;; Either buyer or seller can raise a dispute
(contract-call? .ArbitrationEscrow raise-dispute u1)
;; Returns: (ok true)
;; State changes to DISPUTE, all approvals reset
```

### Resolving a Dispute

```clarity
;; Arbitrator resolves in favor of seller
(contract-call? .ArbitrationEscrow resolve-dispute u1 true)
;; Returns: (ok true)

;; Or arbitrator decides to refund buyer
(contract-call? .ArbitrationEscrow resolve-dispute u1 false)
;; Returns: (ok true)
```

### Cancelling an Unfunded Escrow

```clarity
;; Buyer cancels before funding
(contract-call? .ArbitrationEscrow cancel-escrow u1)
;; Returns: (ok true)
```

### Querying Escrow Information

```clarity
;; Get escrow details
(contract-call? .ArbitrationEscrow get-escrow u1)
;; Returns escrow data including parties, amount, state, approvals

;; Get escrow balance
(contract-call? .ArbitrationEscrow get-escrow-balance u1)
;; Returns: (some { balance: u1000000 })

;; Check if ready to complete
(contract-call? .ArbitrationEscrow is-ready-to-complete u1)
;; Returns: (ok true) or (ok false)

;; Get total number of escrows created
(contract-call? .ArbitrationEscrow get-escrow-nonce)
;; Returns: (ok u5)
```

## Contract Functions Documentation

### Public Functions

#### create-escrow
```clarity
(define-public (create-escrow
    (seller principal)
    (arbitrator principal)
    (amount uint)
    (description (string-ascii 256))
) (response uint uint))
```
Creates a new escrow transaction. The caller becomes the buyer.

**Parameters:**
- `seller`: Principal address of the seller
- `arbitrator`: Principal address of the arbitrator
- `amount`: Amount in microSTX to be escrowed
- `description`: ASCII description of the transaction (max 256 characters)

**Returns:** Escrow ID

**Requirements:**
- Amount must be greater than zero
- Buyer, seller, and arbitrator must be different principals

---

#### fund-escrow
```clarity
(define-public (fund-escrow (escrow-id uint)) (response bool uint))
```
Buyer deposits funds into the escrow contract.

**Parameters:**
- `escrow-id`: ID of the escrow to fund

**Returns:** Success boolean

**Requirements:**
- Caller must be the buyer
- Escrow must be in PENDING state
- Buyer must have sufficient STX balance

---

#### approve-release
```clarity
(define-public (approve-release (escrow-id uint)) (response bool uint))
```
Buyer or seller approves the release of funds to the seller. When both approve, funds are automatically transferred.

**Parameters:**
- `escrow-id`: ID of the escrow to approve

**Returns:** Success boolean

**Requirements:**
- Caller must be buyer or seller
- Escrow must be in FUNDED state
- Caller must not have already approved

---

#### raise-dispute
```clarity
(define-public (raise-dispute (escrow-id uint)) (response bool uint))
```
Escalates the escrow to dispute status, requiring arbitrator intervention.

**Parameters:**
- `escrow-id`: ID of the escrow to dispute

**Returns:** Success boolean

**Requirements:**
- Caller must be buyer or seller
- Escrow must be in FUNDED state
- Resets all approvals

---

#### resolve-dispute
```clarity
(define-public (resolve-dispute
    (escrow-id uint)
    (release-to-seller bool)
) (response bool uint))
```
Arbitrator resolves a disputed escrow by deciding who receives the funds.

**Parameters:**
- `escrow-id`: ID of the escrow to resolve
- `release-to-seller`: true to release funds to seller, false to refund buyer

**Returns:** Success boolean

**Requirements:**
- Caller must be the arbitrator
- Escrow must be in DISPUTE state

---

#### cancel-escrow
```clarity
(define-public (cancel-escrow (escrow-id uint)) (response bool uint))
```
Cancels an unfunded escrow.

**Parameters:**
- `escrow-id`: ID of the escrow to cancel

**Returns:** Success boolean

**Requirements:**
- Caller must be the buyer
- Escrow must be in PENDING state (not yet funded)

---

### Read-Only Functions

#### get-escrow
```clarity
(define-read-only (get-escrow (escrow-id uint))
    (optional {
        buyer: principal,
        seller: principal,
        arbitrator: principal,
        amount: uint,
        state: uint,
        buyer-approved: bool,
        seller-approved: bool,
        arbitrator-approved: bool,
        release-to-seller: bool,
        created-at: uint,
        description: (string-ascii 256)
    })
)
```
Retrieves complete escrow details.

---

#### get-escrow-balance
```clarity
(define-read-only (get-escrow-balance (escrow-id uint))
    (optional { balance: uint })
)
```
Returns the current balance held in the escrow.

---

#### get-escrow-nonce
```clarity
(define-read-only (get-escrow-nonce) (response uint uint))
```
Returns the total number of escrows created.

---

#### is-ready-to-complete
```clarity
(define-read-only (is-ready-to-complete (escrow-id uint)) (response bool uint))
```
Checks if both parties have approved and escrow is ready for completion.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

5. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

### Manual Deployment

You can also deploy using the Stacks CLI:

```bash
stx deploy_contract ArbitrationEscrow contracts/ArbitrationEscrow.clar \
    --network testnet \
    --nonce <nonce> \
    --fee 2000
```

## Security Notes

### Best Practices

1. **Arbitrator Selection**: Choose trusted, impartial arbitrators with a proven track record
2. **Amount Verification**: Always verify the escrow amount before funding
3. **Dispute Documentation**: Maintain off-chain documentation to support dispute claims
4. **State Verification**: Check escrow state before performing operations
5. **Principal Validation**: Verify all principal addresses before creating escrows

### Security Considerations

- **No Timeouts**: This contract does not implement automatic timeouts. Funds remain locked until parties reach consensus or arbitrator intervenes
- **Arbitrator Trust**: The arbitrator has significant power in disputes. Ensure they are trustworthy and impartial
- **Irrevocable Decisions**: Once funds are released (completed state), the transaction cannot be reversed
- **No Partial Releases**: The contract does not support partial fund releases; it's all or nothing
- **Single Dispute Resolution**: Each escrow can only be disputed once after funding

### Potential Enhancements

Future versions could consider:

- Time-lock mechanisms for automatic refunds or releases
- Partial payment releases
- Multi-stage escrow for milestone-based payments
- Arbitrator fee structure
- Appeal mechanisms for dispute resolutions
- Support for SIP-010 fungible tokens

### Known Limitations

1. **No Timeout Mechanism**: Funds can remain locked indefinitely if parties don't cooperate
2. **Binary Outcomes**: In disputes, funds go entirely to one party (no split decisions)
3. **Single Arbitrator**: No support for arbitration panels or majority voting
4. **No Amendments**: Escrow terms cannot be modified after creation
5. **STX Only**: Currently supports only native STX token

## License

Please refer to the repository license file for licensing information.

## Contributing

Contributions are welcome! Please ensure all code changes include appropriate tests and documentation.

## Support

For issues, questions, or contributions, please open an issue in the repository or contact the development team.
