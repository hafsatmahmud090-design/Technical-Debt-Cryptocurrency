;; title: refactor-futures-market
;; version: 1.0.0
;; summary: Lets teams bet on which debt will never actually be paid
;; description: This contract creates a prediction market for refactoring commitments,
;;              allowing participants to stake tokens on whether technical debt will be resolved.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-amount (err u201))
(define-constant err-contract-not-found (err u202))
(define-constant err-contract-expired (err u203))
(define-constant err-contract-not-expired (err u204))
(define-constant err-already-bet (err u205))
(define-constant err-insufficient-stake (err u206))
(define-constant err-invalid-position (err u207))
(define-constant err-not-participant (err u208))

;; Contract parameters
(define-constant min-stake-amount u100)
(define-constant min-contract-duration u1008) ;; ~1 week in blocks
(define-constant max-contract-duration u52560) ;; ~1 year in blocks
(define-constant platform-fee-percent u2) ;; 2% platform fee

;; Position types
(define-constant position-will-refactor u1)
(define-constant position-wont-refactor u2)

;; data vars
(define-data-var next-contract-id uint u1)
(define-data-var total-contracts-created uint u0)
(define-data-var total-volume-traded uint u0)
(define-data-var platform-fees-collected uint u0)

;; data maps
(define-map futures-contracts
  { contract-id: uint }
  {
    creator: principal,
    debt-description: (string-ascii 512),
    total-pool: uint,
    will-refactor-pool: uint,
    wont-refactor-pool: uint,
    expiration-block: uint,
    resolved: bool,
    outcome: (optional uint),
    created-at: uint
  }
)

(define-map participant-positions
  { contract-id: uint, participant: principal }
  {
    position: uint,
    stake-amount: uint,
    claimed: bool
  }
)

(define-map contract-participants
  { contract-id: uint }
  { participant-count: uint }
)

(define-map user-statistics
  { user: principal }
  {
    contracts-created: uint,
    total-staked: uint,
    total-won: uint,
    total-lost: uint,
    win-rate: uint
  }
)

;; private functions

(define-private (calculate-payout (contract-id uint) (participant principal))
  (let
    (
      (contract (unwrap! (map-get? futures-contracts { contract-id: contract-id }) u0))
      (position-data (unwrap! (map-get? participant-positions { contract-id: contract-id, participant: participant }) u0))
      (total-pool (get total-pool contract))
      (position (get position position-data))
      (stake (get stake-amount position-data))
      (winning-pool (if (is-eq position position-will-refactor)
        (get will-refactor-pool contract)
        (get wont-refactor-pool contract)
      ))
    )
    (if (is-eq winning-pool u0)
      u0
      (/ (* stake total-pool) winning-pool)
    )
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

(define-private (update-user-stats (user principal) (won bool) (amount uint))
  (let
    (
      (current-stats (default-to
        { contracts-created: u0, total-staked: u0, total-won: u0, total-lost: u0, win-rate: u0 }
        (map-get? user-statistics { user: user })
      ))
    )
    (map-set user-statistics
      { user: user }
      {
        contracts-created: (get contracts-created current-stats),
        total-staked: (+ (get total-staked current-stats) amount),
        total-won: (if won (+ (get total-won current-stats) amount) (get total-won current-stats)),
        total-lost: (if won (get total-lost current-stats) (+ (get total-lost current-stats) amount)),
        win-rate: (if won (+ (get win-rate current-stats) u1) (get win-rate current-stats))
      }
    )
  )
)

;; public functions

(define-public (create-futures-contract (debt-description (string-ascii 512)) (duration uint))
  (let
    (
      (contract-id (var-get next-contract-id))
      (expiration (+ stacks-block-height duration))
    )
    (asserts! (>= duration min-contract-duration) err-invalid-amount)
    (asserts! (<= duration max-contract-duration) err-invalid-amount)
    
    (map-set futures-contracts
      { contract-id: contract-id }
      {
        creator: tx-sender,
        debt-description: debt-description,
        total-pool: u0,
        will-refactor-pool: u0,
        wont-refactor-pool: u0,
        expiration-block: expiration,
        resolved: false,
        outcome: none,
        created-at: stacks-block-height
      }
    )
    
    (map-set contract-participants
      { contract-id: contract-id }
      { participant-count: u0 }
    )
    
    (var-set next-contract-id (+ contract-id u1))
    (var-set total-contracts-created (+ (var-get total-contracts-created) u1))
    
    (ok contract-id)
  )
)

(define-public (place-bet (contract-id uint) (position uint) (stake-amount uint))
  (let
    (
      (contract (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-contract-not-found))
      (existing-position (map-get? participant-positions { contract-id: contract-id, participant: tx-sender }))
    )
    (asserts! (is-none existing-position) err-already-bet)
    (asserts! (>= stake-amount min-stake-amount) err-insufficient-stake)
    (asserts! (< stacks-block-height (get expiration-block contract)) err-contract-expired)
    (asserts! (or (is-eq position position-will-refactor) (is-eq position position-wont-refactor)) err-invalid-position)
    (asserts! (is-eq (get resolved contract) false) err-contract-expired)
    
    ;; Record position
    (map-set participant-positions
      { contract-id: contract-id, participant: tx-sender }
      {
        position: position,
        stake-amount: stake-amount,
        claimed: false
      }
    )
    
    ;; Update contract pools
    (map-set futures-contracts
      { contract-id: contract-id }
      (merge contract {
        total-pool: (+ (get total-pool contract) stake-amount),
        will-refactor-pool: (if (is-eq position position-will-refactor)
          (+ (get will-refactor-pool contract) stake-amount)
          (get will-refactor-pool contract)
        ),
        wont-refactor-pool: (if (is-eq position position-wont-refactor)
          (+ (get wont-refactor-pool contract) stake-amount)
          (get wont-refactor-pool contract)
        )
      })
    )
    
    (var-set total-volume-traded (+ (var-get total-volume-traded) stake-amount))
    (update-user-stats tx-sender false stake-amount)
    
    (ok true)
  )
)

(define-public (resolve-contract (contract-id uint) (outcome uint))
  (let
    (
      (contract (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-contract-not-found))
    )
    (asserts! (is-eq tx-sender (get creator contract)) err-owner-only)
    (asserts! (>= stacks-block-height (get expiration-block contract)) err-contract-not-expired)
    (asserts! (is-eq (get resolved contract) false) err-contract-expired)
    (asserts! (or (is-eq outcome position-will-refactor) (is-eq outcome position-wont-refactor)) err-invalid-position)
    
    (map-set futures-contracts
      { contract-id: contract-id }
      (merge contract {
        resolved: true,
        outcome: (some outcome)
      })
    )
    
    (ok true)
  )
)

(define-public (claim-winnings (contract-id uint))
  (let
    (
      (contract (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-contract-not-found))
      (position-data (unwrap! (map-get? participant-positions { contract-id: contract-id, participant: tx-sender }) err-not-participant))
      (outcome (unwrap! (get outcome contract) err-contract-not-expired))
    )
    (asserts! (get resolved contract) err-contract-not-expired)
    (asserts! (is-eq (get claimed position-data) false) err-already-bet)
    (asserts! (is-eq (get position position-data) outcome) err-invalid-position)
    
    (let
      (
        (payout (calculate-payout contract-id tx-sender))
        (fee (calculate-platform-fee payout))
        (net-payout (- payout fee))
      )
      (map-set participant-positions
        { contract-id: contract-id, participant: tx-sender }
        (merge position-data { claimed: true })
      )
      
      (var-set platform-fees-collected (+ (var-get platform-fees-collected) fee))
      (update-user-stats tx-sender true net-payout)
      
      (ok net-payout)
    )
  )
)

;; read only functions

(define-read-only (get-contract (contract-id uint))
  (ok (map-get? futures-contracts { contract-id: contract-id }))
)

(define-read-only (get-participant-position (contract-id uint) (participant principal))
  (ok (map-get? participant-positions { contract-id: contract-id, participant: participant }))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-statistics { user: user }))
)

(define-read-only (get-total-contracts)
  (ok (var-get total-contracts-created))
)

(define-read-only (get-total-volume)
  (ok (var-get total-volume-traded))
)

(define-read-only (get-platform-fees)
  (ok (var-get platform-fees-collected))
)

(define-read-only (calculate-potential-payout (contract-id uint) (participant principal))
  (ok (calculate-payout contract-id participant))
)

