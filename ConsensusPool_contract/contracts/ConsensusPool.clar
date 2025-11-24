;; title: ConsensusPool
;; version: 1.0.0
;; summary: A hybrid consensus AMM rooted in Bitcoin PoX and Stacks consensus
;; description: An automated market maker (AMM) that leverages Stacks' hybrid consensus
;;              mechanism with Bitcoin for trustless cross-chain asset validation and
;;              secure liquidity provisioning.

;; traits
;;

;; token definitions
;; LP token for liquidity providers
(define-fungible-token consensus-lp-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-slippage-exceeded (err u104))
(define-constant err-pool-not-initialized (err u105))
(define-constant err-pool-already-initialized (err u106))
(define-constant err-insufficient-liquidity (err u107))
(define-constant err-zero-amount (err u108))
(define-constant err-invalid-pair (err u109))
(define-constant err-deadline-exceeded (err u110))

;; Fee calculation: 0.3% = 30/10000
(define-constant fee-numerator u30)
(define-constant fee-denominator u10000)

;; Minimum liquidity locked permanently to prevent division by zero
(define-constant minimum-liquidity u1000)

;; data vars
;;
(define-data-var pool-initialized bool false)
(define-data-var total-liquidity uint u0)
(define-data-var reserve-stx uint u0)
(define-data-var reserve-token uint u0)
(define-data-var protocol-paused bool false)

;; Track Bitcoin block height for PoX validation
(define-data-var last-validated-btc-height uint u0)

;; data maps
;;
;; Track liquidity provider shares
(define-map liquidity-shares principal uint)

;; Track user balances for wrapped tokens
(define-map token-balances principal uint)

;; Track cross-chain validation checkpoints
(define-map btc-validation-checkpoints
  uint
  {
    stacks-height: uint,
    validator: principal,
    validated-at: uint
  }
)

;; Track pending cross-chain transactions
(define-map pending-cross-chain-txs
  {tx-id: (buff 32)}
  {
    sender: principal,
    amount: uint,
    validated: bool,
    btc-height: uint
  }
)

;; private functions
;;
;; (No custom private functions - using built-in sqrti)

;; public functions
;;

;; Initialize the liquidity pool with initial reserves
(define-public (initialize-pool (initial-stx uint) (initial-token uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get pool-initialized)) err-pool-already-initialized)
    (asserts! (> initial-stx u0) err-zero-amount)
    (asserts! (> initial-token u0) err-zero-amount)

    ;; Transfer initial STX from owner
    (try! (stx-transfer? initial-stx tx-sender (as-contract tx-sender)))

    ;; Set initial reserves
    (var-set reserve-stx initial-stx)
    (var-set reserve-token initial-token)

    ;; Calculate initial liquidity (geometric mean)
    (let ((initial-lp (sqrti (* initial-stx initial-token))))
      ;; Mint LP tokens to owner (minus minimum liquidity)
      (try! (ft-mint? consensus-lp-token (- initial-lp minimum-liquidity) tx-sender))
      (var-set total-liquidity initial-lp)
    )

    (var-set pool-initialized true)
    (ok true)
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity
  (stx-amount uint)
  (token-amount uint)
  (min-lp-tokens uint)
  (deadline uint))
  (let (
    (current-stx (var-get reserve-stx))
    (current-token (var-get reserve-token))
    (total-lp (var-get total-liquidity))
    (optimal-token (/ (* stx-amount current-token) current-stx))
    (optimal-stx (/ (* token-amount current-stx) current-token))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (not (var-get protocol-paused)) err-not-authorized)
    (asserts! (<= stacks-block-height deadline) err-deadline-exceeded)
    (asserts! (> stx-amount u0) err-zero-amount)
    (asserts! (> token-amount u0) err-zero-amount)

    ;; Calculate liquidity tokens to mint
    (let (
      (lp-tokens (if (<= token-amount optimal-token)
        (/ (* token-amount total-lp) current-token)
        (/ (* stx-amount total-lp) current-stx)))
      (final-stx (if (<= token-amount optimal-token)
        optimal-stx
        stx-amount))
      (final-token (if (<= token-amount optimal-token)
        token-amount
        optimal-token))
    )
      (asserts! (>= lp-tokens min-lp-tokens) err-slippage-exceeded)

      ;; Transfer STX from user
      (try! (stx-transfer? final-stx tx-sender (as-contract tx-sender)))

      ;; Update reserves
      (var-set reserve-stx (+ current-stx final-stx))
      (var-set reserve-token (+ current-token final-token))
      (var-set total-liquidity (+ total-lp lp-tokens))

      ;; Mint LP tokens to user
      (try! (ft-mint? consensus-lp-token lp-tokens tx-sender))

      (ok {lp-tokens: lp-tokens, stx-amount: final-stx, token-amount: final-token})
    )
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity
  (lp-amount uint)
  (min-stx uint)
  (min-token uint)
  (deadline uint))
  (let (
    (total-lp (var-get total-liquidity))
    (current-stx (var-get reserve-stx))
    (current-token (var-get reserve-token))
    (stx-out (/ (* lp-amount current-stx) total-lp))
    (token-out (/ (* lp-amount current-token) total-lp))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (not (var-get protocol-paused)) err-not-authorized)
    (asserts! (<= stacks-block-height deadline) err-deadline-exceeded)
    (asserts! (> lp-amount u0) err-zero-amount)
    (asserts! (>= stx-out min-stx) err-slippage-exceeded)
    (asserts! (>= token-out min-token) err-slippage-exceeded)

    ;; Burn LP tokens
    (try! (ft-burn? consensus-lp-token lp-amount tx-sender))

    ;; Update reserves
    (var-set reserve-stx (- current-stx stx-out))
    (var-set reserve-token (- current-token token-out))
    (var-set total-liquidity (- total-lp lp-amount))

    ;; Transfer STX to user
    (try! (as-contract (stx-transfer? stx-out tx-sender tx-sender)))

    (ok {stx-amount: stx-out, token-amount: token-out})
  )
)

;; Swap STX for tokens with slippage protection
(define-public (swap-stx-for-token
  (stx-in uint)
  (min-token-out uint)
  (deadline uint))
  (let (
    (current-stx (var-get reserve-stx))
    (current-token (var-get reserve-token))
    (stx-after-fee (- stx-in (/ (* stx-in fee-numerator) fee-denominator)))
    (token-out (/ (* stx-after-fee current-token) (+ current-stx stx-after-fee)))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (not (var-get protocol-paused)) err-not-authorized)
    (asserts! (<= stacks-block-height deadline) err-deadline-exceeded)
    (asserts! (> stx-in u0) err-zero-amount)
    (asserts! (>= token-out min-token-out) err-slippage-exceeded)
    (asserts! (< token-out current-token) err-insufficient-liquidity)

    ;; Transfer STX from user
    (try! (stx-transfer? stx-in tx-sender (as-contract tx-sender)))

    ;; Update reserves (x * y = k formula)
    (var-set reserve-stx (+ current-stx stx-in))
    (var-set reserve-token (- current-token token-out))

    (ok {token-out: token-out, stx-in: stx-in})
  )
)

;; Swap tokens for STX with slippage protection
(define-public (swap-token-for-stx
  (token-in uint)
  (min-stx-out uint)
  (deadline uint))
  (let (
    (current-stx (var-get reserve-stx))
    (current-token (var-get reserve-token))
    (token-after-fee (- token-in (/ (* token-in fee-numerator) fee-denominator)))
    (stx-out (/ (* token-after-fee current-stx) (+ current-token token-after-fee)))
  )
    (asserts! (var-get pool-initialized) err-pool-not-initialized)
    (asserts! (not (var-get protocol-paused)) err-not-authorized)
    (asserts! (<= stacks-block-height deadline) err-deadline-exceeded)
    (asserts! (> token-in u0) err-zero-amount)
    (asserts! (>= stx-out min-stx-out) err-slippage-exceeded)
    (asserts! (< stx-out current-stx) err-insufficient-liquidity)

    ;; Update reserves
    (var-set reserve-stx (- current-stx stx-out))
    (var-set reserve-token (+ current-token token-in))

    ;; Transfer STX to user
    (try! (as-contract (stx-transfer? stx-out tx-sender tx-sender)))

    (ok {stx-out: stx-out, token-in: token-in})
  )
)

;; Validate cross-chain transaction using Bitcoin block height
(define-public (validate-cross-chain-tx
  (tx-id (buff 32))
  (btc-height uint)
  (amount uint))
  (let (
    (current-btc-height (var-get last-validated-btc-height))
  )
    (asserts! (> btc-height current-btc-height) err-invalid-amount)

    ;; Store validation checkpoint
    (map-set btc-validation-checkpoints btc-height {
      stacks-height: stacks-block-height,
      validator: tx-sender,
      validated-at: stacks-block-height
    })

    ;; Mark transaction as validated
    (map-set pending-cross-chain-txs {tx-id: tx-id} {
      sender: tx-sender,
      amount: amount,
      validated: true,
      btc-height: btc-height
    })

    ;; Update last validated Bitcoin height
    (var-set last-validated-btc-height btc-height)

    (ok true)
  )
)

;; Emergency pause function (owner only)
(define-public (pause-protocol)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set protocol-paused true)
    (ok true)
  )
)

;; Resume protocol (owner only)
(define-public (resume-protocol)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set protocol-paused false)
    (ok true)
  )
)

;; read only functions
;;

;; Get current pool reserves
(define-read-only (get-reserves)
  (ok {
    stx: (var-get reserve-stx),
    token: (var-get reserve-token)
  })
)

;; Get total liquidity
(define-read-only (get-total-liquidity)
  (ok (var-get total-liquidity))
)

;; Get LP token balance for a user
(define-read-only (get-lp-balance (user principal))
  (ok (ft-get-balance consensus-lp-token user))
)

;; Calculate output amount for a given input (with fee)
(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let (
    (amount-in-with-fee (- amount-in (/ (* amount-in fee-numerator) fee-denominator)))
    (numerator (* amount-in-with-fee reserve-out))
    (denominator (+ reserve-in amount-in-with-fee))
  )
    (ok (/ numerator denominator))
  )
)

;; Check if pool is initialized
(define-read-only (is-pool-initialized)
  (ok (var-get pool-initialized))
)

;; Get protocol status
(define-read-only (is-protocol-paused)
  (ok (var-get protocol-paused))
)

;; Get last validated Bitcoin height
(define-read-only (get-last-validated-btc-height)
  (ok (var-get last-validated-btc-height))
)

;; Get validation checkpoint for a Bitcoin block height
(define-read-only (get-validation-checkpoint (btc-height uint))
  (ok (map-get? btc-validation-checkpoints btc-height))
)

;; Get cross-chain transaction details
(define-read-only (get-cross-chain-tx (tx-id (buff 32)))
  (ok (map-get? pending-cross-chain-txs {tx-id: tx-id}))
)

;; Calculate price of token in terms of STX
(define-read-only (get-token-price)
  (let (
    (stx-reserve (var-get reserve-stx))
    (token-reserve (var-get reserve-token))
  )
    (if (> token-reserve u0)
      (ok (/ (* stx-reserve u1000000) token-reserve))
      err-pool-not-initialized
    )
  )
)
