
;; title: ForexHedge
;; version: 1.0.0
;; summary: Synthetic Assets for Foreign Exchange Hedging
;; description: A smart contract that creates synthetic exposure to traditional assets
;;              and provides hedging instruments for foreign exchange volatility.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-asset-not-found (err u103))
(define-constant err-oracle-error (err u104))
(define-constant err-position-not-found (err u105))
(define-constant err-insufficient-collateral (err u106))

;; Minimum collateral ratio (150%)
(define-constant min-collateral-ratio u150)
(define-constant basis-points u10000)

;; data vars
;;
(define-data-var oracle-enabled bool true)
(define-data-var platform-fee-rate uint u50) ;; 0.5% in basis points

;; data maps
;;
;; Asset definitions with their current exchange rates
(define-map assets
    { asset-id: (string-ascii 10) }
    { 
        name: (string-ascii 50),
        rate-to-usd: uint, ;; Rate in basis points (10000 = 1.0000)
        last-updated: uint,
        is-active: bool
    }
)

;; User synthetic asset positions
(define-map user-positions
    { user: principal, asset-id: (string-ascii 10) }
    {
        synthetic-amount: uint,
        collateral-amount: uint,
        entry-rate: uint,
        created-at: uint
    }
)

;; User collateral balances (in STX microSTX)
(define-map user-collateral
    { user: principal }
    { balance: uint }
)

;; Hedging positions for FX volatility protection
(define-map hedge-positions
    { user: principal, hedge-id: uint }
    {
        base-currency: (string-ascii 10),
        target-currency: (string-ascii 10),
        amount: uint,
        hedge-rate: uint,
        expiry: uint,
        is-active: bool
    }
)

(define-data-var next-hedge-id uint u1)

;; public functions
;;

;; Initialize supported assets
(define-public (initialize-assets)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        ;; Add major forex pairs
        (map-set assets { asset-id: "EUR" } 
            { name: "Euro", rate-to-usd: u11000, last-updated: block-height, is-active: true })
        (map-set assets { asset-id: "GBP" } 
            { name: "British Pound", rate-to-usd: u12500, last-updated: block-height, is-active: true })
        (map-set assets { asset-id: "JPY" } 
            { name: "Japanese Yen", rate-to-usd: u67, last-updated: block-height, is-active: true })
        (map-set assets { asset-id: "CHF" } 
            { name: "Swiss Franc", rate-to-usd: u11200, last-updated: block-height, is-active: true })
        (map-set assets { asset-id: "CAD" } 
            { name: "Canadian Dollar", rate-to-usd: u7400, last-updated: block-height, is-active: true })
        (ok true)
    )
)

;; Deposit collateral (STX)
(define-public (deposit-collateral (amount uint))
    (let ((current-balance (get-collateral-balance tx-sender)))
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set user-collateral { user: tx-sender } 
            { balance: (+ current-balance amount) })
        (ok amount)
    )
)

;; Withdraw collateral
(define-public (withdraw-collateral (amount uint))
    (let (
        (current-balance (get-collateral-balance tx-sender))
        (total-synthetic-value (get-total-synthetic-value tx-sender))
        (required-collateral (/ (* total-synthetic-value min-collateral-ratio) u100))
        (available-to-withdraw (if (> current-balance required-collateral) 
                                  (- current-balance required-collateral) 
                                  u0))
    )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= available-to-withdraw amount) err-insufficient-collateral)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set user-collateral { user: tx-sender } 
            { balance: (- current-balance amount) })
        (ok amount)
    )
)

;; Create synthetic asset position
(define-public (mint-synthetic (asset-id (string-ascii 10)) (amount uint))
    (let (
        (asset-data (unwrap! (map-get? assets { asset-id: asset-id }) err-asset-not-found))
        (current-rate (get rate-to-usd asset-data))
        (required-collateral (/ (* amount current-rate min-collateral-ratio) basis-points))
        (user-balance (get-collateral-balance tx-sender))
        (existing-position (get-user-position tx-sender asset-id))
    )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (get is-active asset-data) err-asset-not-found)
        (asserts! (>= user-balance required-collateral) err-insufficient-collateral)
        
        (map-set user-positions 
            { user: tx-sender, asset-id: asset-id }
            {
                synthetic-amount: (+ (get synthetic-amount existing-position) amount),
                collateral-amount: (+ (get collateral-amount existing-position) required-collateral),
                entry-rate: current-rate,
                created-at: block-height
            }
        )
        (ok amount)
    )
)

;; Burn synthetic asset position
(define-public (burn-synthetic (asset-id (string-ascii 10)) (amount uint))
    (let (
        (position (unwrap! (map-get? user-positions { user: tx-sender, asset-id: asset-id }) err-position-not-found))
        (current-synthetic (get synthetic-amount position))
        (current-collateral (get collateral-amount position))
        (collateral-to-release (/ (* current-collateral amount) current-synthetic))
    )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= current-synthetic amount) err-insufficient-balance)
        
        (if (is-eq current-synthetic amount)
            ;; Burn entire position
            (map-delete user-positions { user: tx-sender, asset-id: asset-id })
            ;; Update position
            (map-set user-positions 
                { user: tx-sender, asset-id: asset-id }
                {
                    synthetic-amount: (- current-synthetic amount),
                    collateral-amount: (- current-collateral collateral-to-release),
                    entry-rate: (get entry-rate position),
                    created-at: (get created-at position)
                }
            )
        )
        (ok amount)
    )
)

;; Create hedge position for FX volatility
(define-public (create-hedge (base-currency (string-ascii 10)) 
                           (target-currency (string-ascii 10)) 
                           (amount uint) 
                           (duration uint))
    (let (
        (hedge-id (var-get next-hedge-id))
        (base-asset (unwrap! (map-get? assets { asset-id: base-currency }) err-asset-not-found))
        (target-asset (unwrap! (map-get? assets { asset-id: target-currency }) err-asset-not-found))
        (hedge-rate (/ (* (get rate-to-usd base-asset) basis-points) (get rate-to-usd target-asset)))
        (expiry (+ block-height duration))
        (collateral-required (/ (* amount hedge-rate) basis-points))
    )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (> duration u0) err-invalid-amount)
        (asserts! (>= (get-collateral-balance tx-sender) collateral-required) err-insufficient-collateral)
        
        (map-set hedge-positions 
            { user: tx-sender, hedge-id: hedge-id }
            {
                base-currency: base-currency,
                target-currency: target-currency,
                amount: amount,
                hedge-rate: hedge-rate,
                expiry: expiry,
                is-active: true
            }
        )
        (var-set next-hedge-id (+ hedge-id u1))
        (ok hedge-id)
    )
)

;; Update asset price (oracle function - restricted to contract owner)
(define-public (update-asset-price (asset-id (string-ascii 10)) (new-rate uint))
    (let ((asset-data (unwrap! (map-get? assets { asset-id: asset-id }) err-asset-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-rate u0) err-invalid-amount)
        
        (map-set assets { asset-id: asset-id }
            (merge asset-data { 
                rate-to-usd: new-rate, 
                last-updated: block-height 
            })
        )
        (ok new-rate)
    )
)

;; Emergency pause/unpause
(define-public (toggle-oracle (enabled bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set oracle-enabled enabled)
        (ok enabled)
    )
)

;; read only functions
;;

;; Get user's collateral balance
(define-read-only (get-collateral-balance (user principal))
    (default-to u0 (get balance (map-get? user-collateral { user: user })))
)

;; Get user's synthetic position
(define-read-only (get-user-position (user principal) (asset-id (string-ascii 10)))
    (default-to 
        { synthetic-amount: u0, collateral-amount: u0, entry-rate: u0, created-at: u0 }
        (map-get? user-positions { user: user, asset-id: asset-id })
    )
)

;; Get asset information
(define-read-only (get-asset-info (asset-id (string-ascii 10)))
    (map-get? assets { asset-id: asset-id })
)

;; Get hedge position
(define-read-only (get-hedge-position (user principal) (hedge-id uint))
    (map-get? hedge-positions { user: user, hedge-id: hedge-id })
)

;; Calculate collateral ratio for a user's position
(define-read-only (get-collateral-ratio (user principal) (asset-id (string-ascii 10)))
    (let (
        (position (get-user-position user asset-id))
        (asset-data (unwrap! (map-get? assets { asset-id: asset-id }) (err u0)))
        (synthetic-amount (get synthetic-amount position))
        (collateral-amount (get collateral-amount position))
        (current-rate (get rate-to-usd asset-data))
        (current-value (/ (* synthetic-amount current-rate) basis-points))
    )
        (if (is-eq current-value u0)
            (ok u0)
            (ok (/ (* collateral-amount u100) current-value))
        )
    )
)

;; Get total synthetic value for a user (for collateral calculations)
(define-read-only (get-total-synthetic-value (user principal))
    ;; This is a simplified version - in a full implementation, 
    ;; you'd iterate through all user positions
    u0
)

;; Check if oracle is enabled
(define-read-only (is-oracle-enabled)
    (var-get oracle-enabled)
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

;; private functions
;;

;; Calculate required collateral for an amount
(define-private (calculate-required-collateral (amount uint) (rate uint))
    (/ (* amount rate min-collateral-ratio) (* basis-points u100))
)

;; Validate collateral ratio
(define-private (is-collateral-sufficient (collateral uint) (synthetic-value uint))
    (>= (* collateral u100) (* synthetic-value min-collateral-ratio))
)
