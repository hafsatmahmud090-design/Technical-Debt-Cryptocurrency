;; title: legacy-code-mining
;; version: 1.0.0
;; summary: Generates debt tokens from undocumented functions and legacy code
;; description: This contract implements a mining mechanism that analyzes code complexity
;;              and generates Technical Debt Tokens (TDT) based on debt severity metrics.

;; token definitions
(define-fungible-token debt-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-mining-cooldown (err u103))
(define-constant err-debt-source-exists (err u104))
(define-constant err-not-found (err u105))

;; Mining parameters
(define-constant base-reward u1000)
(define-constant complexity-multiplier u10)
(define-constant min-mining-interval u144) ;; ~1 day in blocks
(define-constant max-complexity-score u100)

;; data vars
(define-data-var total-debt-mined uint u0)
(define-data-var mining-difficulty uint u1)
(define-data-var next-debt-id uint u1)
(define-data-var total-miners uint u0)

;; data maps
(define-map debt-sources
  { debt-id: uint }
  {
    miner: principal,
    complexity-score: uint,
    tokens-generated: uint,
    block-height: uint,
    repository: (string-ascii 256),
    file-path: (string-ascii 512)
  }
)

(define-map miner-stats
  { miner: principal }
  {
    total-mined: uint,
    debt-sources-count: uint,
    last-mining-block: uint,
    reputation-score: uint
  }
)

(define-map mining-rewards
  { miner: principal, debt-id: uint }
  { reward-amount: uint, claimed: bool }
)

;; private functions

(define-private (calculate-mining-reward (complexity uint))
  (let
    (
      (difficulty-factor (var-get mining-difficulty))
      (complexity-bonus (* complexity complexity-multiplier))
      (base-amount base-reward)
    )
    (/ (* (+ base-amount complexity-bonus) u100) difficulty-factor)
  )
)

(define-private (adjust-mining-difficulty)
  (let
    (
      (current-difficulty (var-get mining-difficulty))
      (total-mined (var-get total-debt-mined))
    )
    (if (> total-mined u100000)
      (var-set mining-difficulty (+ current-difficulty u1))
      true
    )
  )
)

(define-private (update-miner-stats (miner principal) (tokens uint))
  (let
    (
      (current-stats (default-to 
        { total-mined: u0, debt-sources-count: u0, last-mining-block: u0, reputation-score: u0 }
        (map-get? miner-stats { miner: miner })
      ))
    )
    (map-set miner-stats
      { miner: miner }
      {
        total-mined: (+ (get total-mined current-stats) tokens),
        debt-sources-count: (+ (get debt-sources-count current-stats) u1),
        last-mining-block: stacks-block-height,
        reputation-score: (+ (get reputation-score current-stats) u1)
      }
    )
  )
)

;; public functions

(define-public (mine-debt-tokens (complexity uint) (repository (string-ascii 256)) (file-path (string-ascii 512)))
  (let
    (
      (miner tx-sender)
      (current-stats (map-get? miner-stats { miner: miner }))
      (last-block (match current-stats stats (get last-mining-block stats) u0))
      (reward-amount (calculate-mining-reward complexity))
      (debt-id (var-get next-debt-id))
    )
    (asserts! (<= complexity max-complexity-score) err-invalid-amount)
    (asserts! (> complexity u0) err-invalid-amount)
    (asserts! (>= (- stacks-block-height last-block) min-mining-interval) err-mining-cooldown)
    
    ;; Mint debt tokens to miner
    (try! (ft-mint? debt-token reward-amount miner))
    
    ;; Record debt source
    (map-set debt-sources
      { debt-id: debt-id }
      {
        miner: miner,
        complexity-score: complexity,
        tokens-generated: reward-amount,
        block-height: stacks-block-height,
        repository: repository,
        file-path: file-path
      }
    )
    
    ;; Record mining reward
    (map-set mining-rewards
      { miner: miner, debt-id: debt-id }
      { reward-amount: reward-amount, claimed: true }
    )
    
    ;; Update statistics
    (update-miner-stats miner reward-amount)
    (var-set total-debt-mined (+ (var-get total-debt-mined) reward-amount))
    (var-set next-debt-id (+ debt-id u1))
    (adjust-mining-difficulty)
    
    (ok reward-amount)
  )
)

(define-public (transfer-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (ft-transfer? debt-token amount tx-sender recipient)
  )
)

(define-public (burn-tokens (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (ft-burn? debt-token amount tx-sender)
  )
)

;; read only functions

(define-read-only (get-balance (account principal))
  (ok (ft-get-balance debt-token account))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply debt-token))
)

(define-read-only (get-debt-source (debt-id uint))
  (ok (map-get? debt-sources { debt-id: debt-id }))
)

(define-read-only (get-miner-stats (miner principal))
  (ok (map-get? miner-stats { miner: miner }))
)

(define-read-only (get-mining-difficulty)
  (ok (var-get mining-difficulty))
)

(define-read-only (get-total-debt-mined)
  (ok (var-get total-debt-mined))
)

(define-read-only (get-mining-reward (miner principal) (debt-id uint))
  (ok (map-get? mining-rewards { miner: miner, debt-id: debt-id }))
)

(define-read-only (calculate-potential-reward (complexity uint))
  (ok (calculate-mining-reward complexity))
)

