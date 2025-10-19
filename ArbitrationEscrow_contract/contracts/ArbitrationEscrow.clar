;; title: ArbitrationEscrow
;; version: 1.0.0
;; summary: A multi-signature wallet smart contract for dispute resolution
;; description: This contract enables escrow transactions that require approval from
;; both parties (buyer and seller) and an arbitrator for dispute resolution.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ESCROW-NOT-FOUND (err u101))
(define-constant ERR-ESCROW-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ESCROW-COMPLETED (err u104))
(define-constant ERR-ESCROW-CANCELLED (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-ALREADY-APPROVED (err u107))
(define-constant ERR-INVALID-STATE (err u108))
(define-constant ERR-TRANSFER-FAILED (err u109))

;; Escrow states
(define-constant STATE-PENDING u0)
(define-constant STATE-FUNDED u1)
(define-constant STATE-DISPUTE u2)
(define-constant STATE-COMPLETED u3)
(define-constant STATE-CANCELLED u4)

;; data vars
;;

;; Counter for escrow IDs
(define-data-var escrow-nonce uint u0)

;; data maps
;;

;; Main escrow data structure
(define-map escrows
    { escrow-id: uint }
    {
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
    }
)

;; Track escrow balances
(define-map escrow-balances
    { escrow-id: uint }
    { balance: uint }
)

;; public functions
;;

;; Create a new escrow
;; @param seller: The seller's principal
;; @param arbitrator: The arbitrator's principal
;; @param amount: The amount to be escrowed
;; @param description: A description of the transaction
;; @returns: The new escrow ID
(define-public (create-escrow (seller principal) (arbitrator principal) (amount uint) (description (string-ascii 256)))
    (let
        (
            (escrow-id (+ (var-get escrow-nonce) u1))
            (buyer tx-sender)
        )
        ;; Validate inputs
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq buyer seller)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq buyer arbitrator)) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq seller arbitrator)) ERR-NOT-AUTHORIZED)

        ;; Create the escrow
        (map-set escrows
            { escrow-id: escrow-id }
            {
                buyer: buyer,
                seller: seller,
                arbitrator: arbitrator,
                amount: amount,
                state: STATE-PENDING,
                buyer-approved: false,
                seller-approved: false,
                arbitrator-approved: false,
                release-to-seller: true,
                created-at: block-height,
                description: description
            }
        )

        ;; Initialize balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: u0 }
        )

        ;; Increment nonce
        (var-set escrow-nonce escrow-id)

        (ok escrow-id)
    )
)

;; Fund an escrow (buyer deposits funds)
;; @param escrow-id: The escrow ID
;; @returns: Success or error
(define-public (fund-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (amount (get amount escrow))
        )
        ;; Validate caller is buyer
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)

        ;; Validate escrow is in pending state
        (asserts! (is-eq (get state escrow) STATE-PENDING) ERR-INVALID-STATE)

        ;; Transfer funds to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update escrow balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: amount }
        )

        ;; Update escrow state
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { state: STATE-FUNDED })
        )

        (ok true)
    )
)

;; Approve release to seller (normal completion)
;; @param escrow-id: The escrow ID
;; @returns: Success or error
(define-public (approve-release (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate escrow is funded
        (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)

        ;; Update approval based on caller
        (if (is-eq caller (get buyer escrow))
            (begin
                (asserts! (not (get buyer-approved escrow)) ERR-ALREADY-APPROVED)
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow { buyer-approved: true })
                )
                (try! (check-and-complete-escrow escrow-id))
                (ok true)
            )
            (if (is-eq caller (get seller escrow))
                (begin
                    (asserts! (not (get seller-approved escrow)) ERR-ALREADY-APPROVED)
                    (map-set escrows
                        { escrow-id: escrow-id }
                        (merge escrow { seller-approved: true })
                    )
                    (try! (check-and-complete-escrow escrow-id))
                    (ok true)
                )
                ERR-NOT-AUTHORIZED
            )
        )
    )
)

;; Raise a dispute
;; @param escrow-id: The escrow ID
;; @returns: Success or error
(define-public (raise-dispute (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate escrow is funded
        (asserts! (is-eq (get state escrow) STATE-FUNDED) ERR-INVALID-STATE)

        ;; Validate caller is buyer or seller
        (asserts! (or
            (is-eq caller (get buyer escrow))
            (is-eq caller (get seller escrow))
        ) ERR-NOT-AUTHORIZED)

        ;; Update state to dispute
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                state: STATE-DISPUTE,
                buyer-approved: false,
                seller-approved: false,
                arbitrator-approved: false
            })
        )

        (ok true)
    )
)

;; Resolve dispute (arbitrator decides who gets the funds)
;; @param escrow-id: The escrow ID
;; @param release-to-seller: True to release to seller, false to refund buyer
;; @returns: Success or error
(define-public (resolve-dispute (escrow-id uint) (release-to-seller bool))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (escrow-balance (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (amount (get balance escrow-balance))
            (recipient (if release-to-seller (get seller escrow) (get buyer escrow)))
        )
        ;; Validate caller is arbitrator
        (asserts! (is-eq tx-sender (get arbitrator escrow)) ERR-NOT-AUTHORIZED)

        ;; Validate escrow is in dispute
        (asserts! (is-eq (get state escrow) STATE-DISPUTE) ERR-INVALID-STATE)

        ;; Transfer funds
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))

        ;; Update escrow balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: u0 }
        )

        ;; Update escrow state
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                state: STATE-COMPLETED,
                arbitrator-approved: true,
                release-to-seller: release-to-seller
            })
        )

        (ok true)
    )
)

;; Cancel an unfunded escrow
;; @param escrow-id: The escrow ID
;; @returns: Success or error
(define-public (cancel-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
        )
        ;; Validate caller is buyer
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)

        ;; Validate escrow is pending (not funded yet)
        (asserts! (is-eq (get state escrow) STATE-PENDING) ERR-INVALID-STATE)

        ;; Update escrow state
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { state: STATE-CANCELLED })
        )

        (ok true)
    )
)

;; read only functions
;;

;; Get escrow details
;; @param escrow-id: The escrow ID
;; @returns: Escrow details or none
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows { escrow-id: escrow-id })
)

;; Get escrow balance
;; @param escrow-id: The escrow ID
;; @returns: Escrow balance or none
(define-read-only (get-escrow-balance (escrow-id uint))
    (map-get? escrow-balances { escrow-id: escrow-id })
)

;; Get current escrow nonce (total number of escrows created)
;; @returns: Current nonce value
(define-read-only (get-escrow-nonce)
    (ok (var-get escrow-nonce))
)

;; Check if escrow is ready to complete
;; @param escrow-id: The escrow ID
;; @returns: True if both parties have approved
(define-read-only (is-ready-to-complete (escrow-id uint))
    (match (map-get? escrows { escrow-id: escrow-id })
        escrow (ok (and
            (get buyer-approved escrow)
            (get seller-approved escrow)
            (is-eq (get state escrow) STATE-FUNDED)
        ))
        (ok false)
    )
)

;; private functions
;;

;; Check if escrow can be completed and complete it
;; @param escrow-id: The escrow ID
;; @returns: Success or error
(define-private (check-and-complete-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (escrow-balance (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (amount (get balance escrow-balance))
        )
        ;; Check if both parties have approved
        (if (and
                (get buyer-approved escrow)
                (get seller-approved escrow)
            )
            (begin
                ;; Transfer funds to seller
                (try! (as-contract (stx-transfer? amount tx-sender (get seller escrow))))

                ;; Update escrow balance
                (map-set escrow-balances
                    { escrow-id: escrow-id }
                    { balance: u0 }
                )

                ;; Update escrow state
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow { state: STATE-COMPLETED })
                )
                (ok true)
            )
            (ok false)
        )
    )
)
