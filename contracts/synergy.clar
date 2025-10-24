;; Synergy Pools - Collaborative Investment Platform
;; Enable groups to pool resources and manage collective investments

(define-constant deployer tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-active (err u101))
(define-constant err-inactive (err u102))
(define-constant err-pool-missing (err u103))
(define-constant err-low-balance (err u104))
(define-constant err-not-investor (err u105))
(define-constant err-request-missing (err u106))
(define-constant err-bad-title (err u107))
(define-constant err-bad-stake (err u108))
(define-constant err-bad-threshold (err u109))
(define-constant err-bad-pool-id (err u110))
(define-constant err-bad-request-id (err u111))
(define-constant err-not-manager (err u112))
(define-constant err-bad-manager (err u113))
(define-constant err-log-missing (err u114))
(define-constant err-timeout (err u115))
(define-constant err-bad-timeframe (err u116))

(define-data-var platform-live bool false)
(define-data-var pool-index uint u0)
(define-data-var log-index uint u0)

(define-map investment-pools
  { pool-id: uint }
  {
    title: (string-ascii 50),
    funds: uint,
    stake-amount: uint,
    payout-limit: uint,
    investors: (list 200 principal),
    manager: principal,
    timeframe: uint,
    launch-time: uint
  }
)

(define-map payout-requests
  { request-id: uint }
  {
    pool-id: uint,
    payee: principal,
    payout: uint,
    state: (string-ascii 20),
    request-time: uint
  }
)

(define-map transaction-logs
  { log-id: uint }
  {
    operation: (string-ascii 20),
    pool-id: (optional uint),
    request-id: (optional uint),
    user: (optional principal),
    amount: (optional uint)
  }
)

(define-private (add-log (operation (string-ascii 20)) (pool-id (optional uint)) (request-id (optional uint)) (user (optional principal)) (amount (optional uint)))
  (let ((log-id (+ (var-get log-index) u1)))
    (var-set log-index log-id)
    (map-set transaction-logs { log-id: log-id } { operation: operation, pool-id: pool-id, request-id: request-id, user: user, amount: amount })
    log-id
  )
)

(define-public (activate-platform)
  (begin
    (asserts! (is-eq tx-sender deployer) err-unauthorized)
    (asserts! (not (var-get platform-live)) err-active)
    (var-set platform-live true)
    (add-log "activate" none none none none)
    (ok true)
  )
)

(define-public (launch-pool (title (string-ascii 50)) (stake-amount uint) (payout-limit uint) (manager principal) (timeframe uint))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> (len title) u0) err-bad-title)
    (asserts! (> stake-amount u0) err-bad-stake)
    (asserts! (> payout-limit stake-amount) err-bad-threshold)
    (asserts! (not (is-eq manager tx-sender)) err-bad-manager)
    (asserts! (> timeframe u0) err-bad-timeframe)
    (let ((new-pool-id (+ (var-get pool-index) u1)) (now (unwrap-panic (get-block-info? time u0))))
      (map-set investment-pools { pool-id: new-pool-id } { title: title, funds: u0, stake-amount: stake-amount, payout-limit: payout-limit, investors: (list), manager: manager, timeframe: timeframe, launch-time: now })
      (var-set pool-index new-pool-id)
      (add-log "launch-pool" (some new-pool-id) none (some manager) none)
      (ok new-pool-id)
    )
  )
)

(define-public (stake-in-pool (pool-id uint))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> pool-id u0) err-bad-pool-id)
    (asserts! (<= pool-id (var-get pool-index)) err-pool-missing)
    (let ((pool (unwrap! (map-get? investment-pools { pool-id: pool-id }) err-pool-missing)))
      (asserts! (is-eq (stx-transfer? (get stake-amount pool) tx-sender (as-contract tx-sender)) (ok true)) err-low-balance)
      (add-log "stake-request" (some pool-id) none (some tx-sender) none)
      (ok true)
    )
  )
)

(define-public (confirm-investor (pool-id uint) (investor principal))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> pool-id u0) err-bad-pool-id)
    (asserts! (<= pool-id (var-get pool-index)) err-pool-missing)
    (let ((pool (unwrap! (map-get? investment-pools { pool-id: pool-id }) err-pool-missing)))
      (asserts! (is-eq tx-sender (get manager pool)) err-not-manager)
      (asserts! (not (is-eq investor tx-sender)) err-bad-manager)
      (map-set investment-pools { pool-id: pool-id } (merge pool { funds: (+ (get funds pool) (get stake-amount pool)), investors: (unwrap! (as-max-len? (append (get investors pool) investor) u200) err-pool-missing) }))
      (add-log "confirm-investor" (some pool-id) none (some investor) none)
      (ok true)
    )
  )
)

(define-public (file-payout-request (pool-id uint) (payout uint))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> pool-id u0) err-bad-pool-id)
    (asserts! (<= pool-id (var-get pool-index)) err-pool-missing)
    (asserts! (> payout u0) err-bad-request-id)
    (let ((pool (unwrap! (map-get? investment-pools { pool-id: pool-id }) err-pool-missing)) (request-id (+ (var-get pool-index) u1)) (now (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-some (index-of (get investors pool) tx-sender)) err-not-investor)
      (asserts! (<= payout (get payout-limit pool)) err-low-balance)
      (asserts! (<= now (+ (get launch-time pool) (get timeframe pool))) err-timeout)
      (map-set payout-requests { request-id: request-id } { pool-id: pool-id, payee: tx-sender, payout: payout, state: "review", request-time: now })
      (var-set pool-index request-id)
      (add-log "file-request" (some pool-id) (some request-id) (some tx-sender) (some payout))
      (ok request-id)
    )
  )
)

(define-public (handle-payout (request-id uint) (approve bool))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> request-id u0) err-bad-pool-id)
    (asserts! (<= request-id (var-get pool-index)) err-request-missing)
    (let ((request (unwrap! (map-get? payout-requests { request-id: request-id }) err-request-missing)) (pool (unwrap! (map-get? investment-pools { pool-id: (get pool-id request) }) err-pool-missing)) (now (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-eq tx-sender (get manager pool)) err-not-manager)
      (asserts! (<= now (+ (get request-time request) (get timeframe pool))) err-timeout)
      (if approve
        (begin
          (asserts! (>= (get funds pool) (get payout request)) err-low-balance)
          (map-set investment-pools { pool-id: (get pool-id request) } (merge pool { funds: (- (get funds pool) (get payout request)) }))
          (unwrap! (as-contract (stx-transfer? (get payout request) tx-sender (get payee request))) err-low-balance)
          (map-set payout-requests { request-id: request-id } (merge request { state: "completed" }))
          (add-log "handle-payout" (some (get pool-id request)) (some request-id) (some (get payee request)) (some (get payout request)))
        )
        (begin
          (map-set payout-requests { request-id: request-id } (merge request { state: "denied" }))
          (add-log "handle-payout" (some (get pool-id request)) (some request-id) (some (get payee request)) none)
        )
      )
      (ok true)
    )
  )
)

(define-public (reassign-manager (pool-id uint) (new-manager principal))
  (begin
    (asserts! (var-get platform-live) err-inactive)
    (asserts! (> pool-id u0) err-bad-pool-id)
    (asserts! (<= pool-id (var-get pool-index)) err-pool-missing)
    (asserts! (not (is-eq new-manager tx-sender)) err-bad-manager)
    (let ((pool (unwrap! (map-get? investment-pools { pool-id: pool-id }) err-pool-missing)))
      (asserts! (is-eq tx-sender (get manager pool)) err-not-manager)
      (map-set investment-pools { pool-id: pool-id } (merge pool { manager: new-manager }))
      (add-log "reassign-manager" (some pool-id) none (some new-manager) none)
      (ok true)
    )
  )
)

(define-read-only (fetch-pool (pool-id uint))
  (begin
    (asserts! (> pool-id u0) err-bad-pool-id)
    (asserts! (<= pool-id (var-get pool-index)) err-pool-missing)
    (ok (unwrap! (map-get? investment-pools { pool-id: pool-id }) err-pool-missing))
  )
)

(define-read-only (fetch-request (request-id uint))
  (begin
    (asserts! (> request-id u0) err-bad-pool-id)
    (asserts! (<= request-id (var-get pool-index)) err-request-missing)
    (ok (unwrap! (map-get? payout-requests { request-id: request-id }) err-request-missing))
  )
)

(define-read-only (fetch-log (log-id uint))
  (begin
    (asserts! (> log-id u0) err-bad-pool-id)
    (asserts! (<= log-id (var-get log-index)) err-log-missing)
    (ok (unwrap! (map-get? transaction-logs { log-id: log-id }) err-log-missing))
  )
)

(define-read-only (total-logs)
  (ok (var-get log-index))
)