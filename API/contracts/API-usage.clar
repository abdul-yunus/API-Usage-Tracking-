;; API Usage Tracking Smart Contract
;; Tracks API calls, manages quotas, and handles billing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-quota-exceeded (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-unauthorized (err u106))

;; Data Variables
(define-data-var total-api-calls uint u0)
(define-data-var base-price-per-call uint u1000)

;; Data Maps
(define-map api-keys
  { key-id: (string-ascii 64) }
  {
    owner: principal,
    quota: uint,
    used: uint,
    balance: uint,
    active: bool,
    created-at: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    total-calls: uint,
    total-spent: uint,
    keys-count: uint
  }
)

(define-map call-logs
  { log-id: uint }
  {
    key-id: (string-ascii 64),
    caller: principal,
    endpoint: (string-ascii 128),
    timestamp: uint,
    cost: uint
  }
)

(define-map endpoint-pricing
  { endpoint: (string-ascii 128) }
  { price-multiplier: uint }
)

;; Read-only functions
(define-read-only (get-api-key (key-id (string-ascii 64)))
  (map-get? api-keys { key-id: key-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (get-call-log (log-id uint))
  (map-get? call-logs { log-id: log-id })
)

(define-read-only (get-endpoint-pricing (endpoint (string-ascii 128)))
  (default-to { price-multiplier: u1 }
    (map-get? endpoint-pricing { endpoint: endpoint }))
)

(define-read-only (get-total-api-calls)
  (ok (var-get total-api-calls))
)

(define-read-only (get-base-price)
  (ok (var-get base-price-per-call))
)

(define-read-only (calculate-call-cost (endpoint (string-ascii 128)))
  (let (
    (pricing (get-endpoint-pricing endpoint))
    (multiplier (get price-multiplier pricing))
    (base (var-get base-price-per-call))
  )
    (ok (* base multiplier))
  )
)

(define-read-only (check-quota-available (key-id (string-ascii 64)))
  (match (map-get? api-keys { key-id: key-id })
    key-data (ok (>= (get quota key-data) (get used key-data)))
    (err err-not-found)
  )
)

;; Private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (update-user-stats (user principal) (calls uint) (spent uint))
  (let (
    (current-stats (default-to 
      { total-calls: u0, total-spent: u0, keys-count: u0 }
      (map-get? user-stats { user: user })))
  )
    (map-set user-stats
      { user: user }
      {
        total-calls: (+ (get total-calls current-stats) calls),
        total-spent: (+ (get total-spent current-stats) spent),
        keys-count: (get keys-count current-stats)
      }
    )
  )
)

;; Public functions
(define-public (create-api-key (key-id (string-ascii 64)) (quota uint))
  (let (
    (existing-key (map-get? api-keys { key-id: key-id }))
    (current-stats (default-to 
      { total-calls: u0, total-spent: u0, keys-count: u0 }
      (map-get? user-stats { user: tx-sender })))
  )
    (asserts! (is-none existing-key) err-already-exists)
    (asserts! (> quota u0) err-invalid-amount)
    (map-set api-keys
      { key-id: key-id }
      {
        owner: tx-sender,
        quota: quota,
        used: u0,
        balance: u0,
        active: true,
        created-at: block-height
      }
    )
    (map-set user-stats
      { user: tx-sender }
      (merge current-stats { keys-count: (+ (get keys-count current-stats) u1) })
    )
    (ok true)
  )
)

(define-public (add-balance (key-id (string-ascii 64)) (amount uint))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
  )
    (asserts! (is-eq (get owner key-data) tx-sender) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (map-set api-keys
      { key-id: key-id }
      (merge key-data { balance: (+ (get balance key-data) amount) })
    )
    (ok true)
  )
)

(define-public (record-api-call 
  (key-id (string-ascii 64)) 
  (endpoint (string-ascii 128)))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
    (call-cost (unwrap-panic (calculate-call-cost endpoint)))
    (current-balance (get balance key-data))
    (current-used (get used key-data))
    (current-quota (get quota key-data))
    (log-id (var-get total-api-calls))
  )
    (asserts! (get active key-data) err-unauthorized)
    (asserts! (< current-used current-quota) err-quota-exceeded)
    (asserts! (>= current-balance call-cost) err-insufficient-balance)
    
    (map-set api-keys
      { key-id: key-id }
      (merge key-data {
        used: (+ current-used u1),
        balance: (- current-balance call-cost)
      })
    )
    
    (map-set call-logs
      { log-id: log-id }
      {
        key-id: key-id,
        caller: tx-sender,
        endpoint: endpoint,
        timestamp: block-height,
        cost: call-cost
      }
    )
    
    (update-user-stats (get owner key-data) u1 call-cost)
    (var-set total-api-calls (+ log-id u1))
    (ok log-id)
  )
)

(define-public (update-quota (key-id (string-ascii 64)) (new-quota uint))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
  )
    (asserts! (is-eq (get owner key-data) tx-sender) err-unauthorized)
    (asserts! (> new-quota u0) err-invalid-amount)
    (map-set api-keys
      { key-id: key-id }
      (merge key-data { quota: new-quota })
    )
    (ok true)
  )
)

(define-public (toggle-key-status (key-id (string-ascii 64)))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
  )
    (asserts! (is-eq (get owner key-data) tx-sender) err-unauthorized)
    (map-set api-keys
      { key-id: key-id }
      (merge key-data { active: (not (get active key-data)) })
    )
    (ok true)
  )
)

(define-public (reset-usage (key-id (string-ascii 64)))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
  )
    (asserts! (is-eq (get owner key-data) tx-sender) err-unauthorized)
    (map-set api-keys
      { key-id: key-id }
      (merge key-data { used: u0 })
    )
    (ok true)
  )
)

(define-public (set-endpoint-pricing 
  (endpoint (string-ascii 128)) 
  (multiplier uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> multiplier u0) err-invalid-amount)
    (map-set endpoint-pricing
      { endpoint: endpoint }
      { price-multiplier: multiplier }
    )
    (ok true)
  )
)

(define-public (update-base-price (new-price uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-amount)
    (var-set base-price-per-call new-price)
    (ok true)
  )
)

(define-public (withdraw-balance (key-id (string-ascii 64)) (amount uint))
  (let (
    (key-data (unwrap! (map-get? api-keys { key-id: key-id }) err-not-found))
    (current-balance (get balance key-data))
  )
    (asserts! (is-eq (get owner key-data) tx-sender) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-balance amount) err-insufficient-balance)
    (map-set api-keys
      { key-id: key-id }
      (merge key-data { balance: (- current-balance amount) })
    )
    (ok true)
  )
)