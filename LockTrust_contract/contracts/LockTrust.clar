;; title: LockTrust
;; version: 1.0.0
;; summary: A decentralized reputation protocol for timelock managers
;; description: Mints trustworthiness scores based on execution history for timelock managers

;; traits
;;

;; token definitions
;; Trust score is represented as a non-fungible token
(define-non-fungible-token trust-badge uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-timelock-not-found (err u105))
(define-constant err-already-executed (err u106))
(define-constant err-not-ready (err u107))
(define-constant err-invalid-timelock (err u108))

;; Score thresholds
(define-constant score-max u1000)
(define-constant score-initial u500)
(define-constant score-on-time-bonus u10)
(define-constant score-late-penalty u20)
(define-constant score-missed-penalty u50)

;; data vars
(define-data-var badge-id-nonce uint u0)
(define-data-var total-managers uint u0)
(define-data-var total-timelocks uint u0)

;; data maps
;; Manager reputation data
(define-map manager-reputation
  principal
  {
    score: uint,
    total-timelocks: uint,
    successful-executions: uint,
    late-executions: uint,
    missed-executions: uint,
    badge-id: uint,
    registered-at: uint
  }
)

;; Timelock data
(define-map timelocks
  uint
  {
    manager: principal,
    unlock-height: uint,
    grace-period: uint,
    executed: bool,
    execution-height: uint,
    description: (string-ascii 256)
  }
)

;; Manager to timelock IDs mapping
(define-map manager-timelocks
  principal
  (list 100 uint)
)

;; Badge ID to manager mapping
(define-map badge-to-manager
  uint
  principal
)

;; public functions

;; Register a new timelock manager
(define-public (register-manager)
  (let
    (
      (caller tx-sender)
      (new-badge-id (+ (var-get badge-id-nonce) u1))
    )
    ;; Check if already registered
    (asserts! (is-none (map-get? manager-reputation caller)) err-already-registered)

    ;; Mint trust badge NFT
    (try! (nft-mint? trust-badge new-badge-id caller))

    ;; Initialize reputation
    (map-set manager-reputation caller {
      score: score-initial,
      total-timelocks: u0,
      successful-executions: u0,
      late-executions: u0,
      missed-executions: u0,
      badge-id: new-badge-id,
      registered-at: stacks-block-height
    })

    ;; Initialize timelock list
    (map-set manager-timelocks caller (list))

    ;; Update badge mapping
    (map-set badge-to-manager new-badge-id caller)

    ;; Update counters
    (var-set badge-id-nonce new-badge-id)
    (var-set total-managers (+ (var-get total-managers) u1))

    (ok new-badge-id)
  )
)

;; Create a new timelock
(define-public (create-timelock (unlock-height uint) (grace-period uint) (description (string-ascii 256)))
  (let
    (
      (caller tx-sender)
      (timelock-id (+ (var-get total-timelocks) u1))
      (manager-data (unwrap! (map-get? manager-reputation caller) err-not-found))
      (current-timelocks (default-to (list) (map-get? manager-timelocks caller)))
    )
    ;; Validate unlock height is in the future
    (asserts! (> unlock-height stacks-block-height) err-invalid-timelock)

    ;; Create timelock
    (map-set timelocks timelock-id {
      manager: caller,
      unlock-height: unlock-height,
      grace-period: grace-period,
      executed: false,
      execution-height: u0,
      description: description
    })

    ;; Update manager's timelock list
    (map-set manager-timelocks caller (unwrap! (as-max-len? (append current-timelocks timelock-id) u100) err-invalid-timelock))

    ;; Update manager reputation data
    (map-set manager-reputation caller (merge manager-data {
      total-timelocks: (+ (get total-timelocks manager-data) u1)
    }))

    ;; Update global counter
    (var-set total-timelocks timelock-id)

    (ok timelock-id)
  )
)

;; Execute a timelock
(define-public (execute-timelock (timelock-id uint))
  (let
    (
      (caller tx-sender)
      (timelock-data (unwrap! (map-get? timelocks timelock-id) err-timelock-not-found))
      (manager (get manager timelock-data))
      (manager-data (unwrap! (map-get? manager-reputation manager) err-not-found))
      (unlock-height (get unlock-height timelock-data))
      (grace-period (get grace-period timelock-data))
      (current-height stacks-block-height)
    )
    ;; Check authorization
    (asserts! (is-eq caller manager) err-unauthorized)

    ;; Check not already executed
    (asserts! (not (get executed timelock-data)) err-already-executed)

    ;; Check if timelock is ready
    (asserts! (>= current-height unlock-height) err-not-ready)

    ;; Mark as executed
    (map-set timelocks timelock-id (merge timelock-data {
      executed: true,
      execution-height: current-height
    }))

    ;; Calculate and update reputation
    (if (<= current-height (+ unlock-height grace-period))
      ;; On-time execution
      (let
        (
          (new-score (min score-max (+ (get score manager-data) score-on-time-bonus)))
        )
        (map-set manager-reputation manager (merge manager-data {
          score: new-score,
          successful-executions: (+ (get successful-executions manager-data) u1)
        }))
        (ok {status: "on-time", new-score: new-score})
      )
      ;; Late execution
      (let
        (
          (new-score (if (> (get score manager-data) score-late-penalty)
                      (- (get score manager-data) score-late-penalty)
                      u0))
        )
        (map-set manager-reputation manager (merge manager-data {
          score: new-score,
          late-executions: (+ (get late-executions manager-data) u1)
        }))
        (ok {status: "late", new-score: new-score})
      )
    )
  )
)

;; Report a missed timelock (can be called by anyone after grace period + buffer)
(define-public (report-missed-timelock (timelock-id uint))
  (let
    (
      (timelock-data (unwrap! (map-get? timelocks timelock-id) err-timelock-not-found))
      (manager (get manager timelock-data))
      (manager-data (unwrap! (map-get? manager-reputation manager) err-not-found))
      (unlock-height (get unlock-height timelock-data))
      (grace-period (get grace-period timelock-data))
      (deadline (+ unlock-height grace-period u100)) ;; 100 block buffer
    )
    ;; Check not already executed
    (asserts! (not (get executed timelock-data)) err-already-executed)

    ;; Check deadline has passed
    (asserts! (> stacks-block-height deadline) err-not-ready)

    ;; Mark as executed (missed)
    (map-set timelocks timelock-id (merge timelock-data {
      executed: true,
      execution-height: u0
    }))

    ;; Apply penalty to manager
    (let
      (
        (new-score (if (> (get score manager-data) score-missed-penalty)
                    (- (get score manager-data) score-missed-penalty)
                    u0))
      )
      (map-set manager-reputation manager (merge manager-data {
        score: new-score,
        missed-executions: (+ (get missed-executions manager-data) u1)
      }))
      (ok {status: "missed", new-score: new-score})
    )
  )
)

;; Transfer trust badge to another principal
(define-public (transfer-badge (badge-id uint) (recipient principal))
  (let
    (
      (caller tx-sender)
      (current-owner (unwrap! (nft-get-owner? trust-badge badge-id) err-not-found))
    )
    ;; Check caller owns the badge
    (asserts! (is-eq caller current-owner) err-unauthorized)

    ;; Transfer NFT
    (try! (nft-transfer? trust-badge badge-id caller recipient))

    ;; Update badge mapping
    (map-set badge-to-manager badge-id recipient)

    (ok true)
  )
)

;; read only functions

;; Get manager reputation
(define-read-only (get-manager-reputation (manager principal))
  (map-get? manager-reputation manager)
)

;; Get manager trust score
(define-read-only (get-trust-score (manager principal))
  (match (map-get? manager-reputation manager)
    data (ok (get score data))
    err-not-found
  )
)

;; Get timelock details
(define-read-only (get-timelock (timelock-id uint))
  (map-get? timelocks timelock-id)
)

;; Get manager's timelocks
(define-read-only (get-manager-timelocks (manager principal))
  (default-to (list) (map-get? manager-timelocks manager))
)

;; Get badge owner
(define-read-only (get-badge-owner (badge-id uint))
  (nft-get-owner? trust-badge badge-id)
)

;; Get manager by badge ID
(define-read-only (get-manager-by-badge (badge-id uint))
  (map-get? badge-to-manager badge-id)
)

;; Get total registered managers
(define-read-only (get-total-managers)
  (var-get total-managers)
)

;; Get total timelocks created
(define-read-only (get-total-timelocks)
  (var-get total-timelocks)
)

;; Check if timelock is ready to execute
(define-read-only (is-timelock-ready (timelock-id uint))
  (match (map-get? timelocks timelock-id)
    data (ok (and (>= stacks-block-height (get unlock-height data)) (not (get executed data))))
    err-timelock-not-found
  )
)

;; Check if timelock is within grace period
(define-read-only (is-within-grace-period (timelock-id uint))
  (match (map-get? timelocks timelock-id)
    data (ok (and
              (>= stacks-block-height (get unlock-height data))
              (<= stacks-block-height (+ (get unlock-height data) (get grace-period data)))
              (not (get executed data))))
    err-timelock-not-found
  )
)

;; Calculate trust tier based on score
(define-read-only (get-trust-tier (manager principal))
  (match (map-get? manager-reputation manager)
    data
      (let ((score (get score data)))
        (if (>= score u900)
          (ok "platinum")
          (if (>= score u700)
            (ok "gold")
            (if (>= score u500)
              (ok "silver")
              (ok "bronze")))))
    err-not-found
  )
)

;; private functions

;; Helper function to get minimum of two values
(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)
