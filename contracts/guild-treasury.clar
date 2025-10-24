;; Guild Treasury - Community Fund Management System
;; Decentralized treasury for guilds and communities

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-already-active (err u101))
(define-constant err-not-active (err u102))
(define-constant err-treasury-not-found (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-not-member (err u105))
(define-constant err-proposal-not-found (err u106))
(define-constant err-invalid-name (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-invalid-limit (err u109))
(define-constant err-invalid-id (err u110))
(define-constant err-not-admin (err u112))
(define-constant err-invalid-admin (err u113))
(define-constant err-expired (err u115))
(define-constant err-invalid-duration (err u116))

(define-data-var system-active bool false)
(define-data-var treasury-counter uint u0)
(define-data-var event-counter uint u0)

(define-map treasuries
  { treasury-id: uint }
  {
    name: (string-ascii 50),
    balance: uint,
    membership-fee: uint,
    withdrawal-cap: uint,
    members: (list 200 principal),
    admin: principal,
    active-period: uint,
    created-at: uint
  }
)

(define-map proposals
  { proposal-id: uint }
  {
    treasury-id: uint,
    recipient: principal,
    amount: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map events
  { event-id: uint }
  {
    event-type: (string-ascii 20),
    treasury-id: (optional uint),
    proposal-id: (optional uint),
    actor: (optional principal),
    value: (optional uint)
  }
)

(define-private (log-event (event-type (string-ascii 20)) (treasury-id (optional uint)) (proposal-id (optional uint)) (actor (optional principal)) (value (optional uint)))
  (let ((event-id (+ (var-get event-counter) u1)))
    (var-set event-counter event-id)
    (map-set events { event-id: event-id } { event-type: event-type, treasury-id: treasury-id, proposal-id: proposal-id, actor: actor, value: value })
    event-id
  )
)

(define-public (initialize-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get system-active)) err-already-active)
    (var-set system-active true)
    (log-event "initialize" none none none none)
    (ok true)
  )
)

(define-public (create-treasury (name (string-ascii 50)) (membership-fee uint) (withdrawal-cap uint) (admin principal) (active-period uint))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> (len name) u0) err-invalid-name)
    (asserts! (> membership-fee u0) err-invalid-amount)
    (asserts! (> withdrawal-cap membership-fee) err-invalid-limit)
    (asserts! (not (is-eq admin tx-sender)) err-invalid-admin)
    (asserts! (> active-period u0) err-invalid-duration)
    (let ((new-id (+ (var-get treasury-counter) u1)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (map-set treasuries { treasury-id: new-id } { name: name, balance: u0, membership-fee: membership-fee, withdrawal-cap: withdrawal-cap, members: (list), admin: admin, active-period: active-period, created-at: timestamp })
      (var-set treasury-counter new-id)
      (log-event "create-treasury" (some new-id) none (some admin) none)
      (ok new-id)
    )
  )
)

(define-public (join-treasury (treasury-id uint))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> treasury-id u0) err-invalid-id)
    (asserts! (<= treasury-id (var-get treasury-counter)) err-treasury-not-found)
    (let ((treasury (unwrap! (map-get? treasuries { treasury-id: treasury-id }) err-treasury-not-found)))
      (asserts! (is-eq (stx-transfer? (get membership-fee treasury) tx-sender (as-contract tx-sender)) (ok true)) err-insufficient-funds)
      (log-event "join-request" (some treasury-id) none (some tx-sender) none)
      (ok true)
    )
  )
)

(define-public (approve-member (treasury-id uint) (member principal))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> treasury-id u0) err-invalid-id)
    (asserts! (<= treasury-id (var-get treasury-counter)) err-treasury-not-found)
    (let ((treasury (unwrap! (map-get? treasuries { treasury-id: treasury-id }) err-treasury-not-found)))
      (asserts! (is-eq tx-sender (get admin treasury)) err-not-admin)
      (asserts! (not (is-eq member tx-sender)) err-invalid-admin)
      (map-set treasuries { treasury-id: treasury-id } (merge treasury { balance: (+ (get balance treasury) (get membership-fee treasury)), members: (unwrap! (as-max-len? (append (get members treasury) member) u200) err-treasury-not-found) }))
      (log-event "approve-member" (some treasury-id) none (some member) none)
      (ok true)
    )
  )
)

(define-public (create-proposal (treasury-id uint) (amount uint))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> treasury-id u0) err-invalid-id)
    (asserts! (<= treasury-id (var-get treasury-counter)) err-treasury-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    (let ((treasury (unwrap! (map-get? treasuries { treasury-id: treasury-id }) err-treasury-not-found)) (proposal-id (+ (var-get treasury-counter) u1)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-some (index-of (get members treasury) tx-sender)) err-not-member)
      (asserts! (<= amount (get withdrawal-cap treasury)) err-insufficient-funds)
      (asserts! (<= timestamp (+ (get created-at treasury) (get active-period treasury))) err-expired)
      (map-set proposals { proposal-id: proposal-id } { treasury-id: treasury-id, recipient: tx-sender, amount: amount, status: "pending", created-at: timestamp })
      (var-set treasury-counter proposal-id)
      (log-event "create-proposal" (some treasury-id) (some proposal-id) (some tx-sender) (some amount))
      (ok proposal-id)
    )
  )
)

(define-public (process-proposal (proposal-id uint) (approved bool))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> proposal-id u0) err-invalid-id)
    (asserts! (<= proposal-id (var-get treasury-counter)) err-proposal-not-found)
    (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-proposal-not-found)) (treasury (unwrap! (map-get? treasuries { treasury-id: (get treasury-id proposal) }) err-treasury-not-found)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-eq tx-sender (get admin treasury)) err-not-admin)
      (asserts! (<= timestamp (+ (get created-at proposal) (get active-period treasury))) err-expired)
      (if approved
        (begin
          (asserts! (>= (get balance treasury) (get amount proposal)) err-insufficient-funds)
          (map-set treasuries { treasury-id: (get treasury-id proposal) } (merge treasury { balance: (- (get balance treasury) (get amount proposal)) }))
          (unwrap! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))) err-insufficient-funds)
          (map-set proposals { proposal-id: proposal-id } (merge proposal { status: "approved" }))
          (log-event "process-proposal" (some (get treasury-id proposal)) (some proposal-id) (some (get recipient proposal)) (some (get amount proposal)))
        )
        (begin
          (map-set proposals { proposal-id: proposal-id } (merge proposal { status: "rejected" }))
          (log-event "process-proposal" (some (get treasury-id proposal)) (some proposal-id) (some (get recipient proposal)) none)
        )
      )
      (ok true)
    )
  )
)

(define-public (transfer-admin (treasury-id uint) (new-admin principal))
  (begin
    (asserts! (var-get system-active) err-not-active)
    (asserts! (> treasury-id u0) err-invalid-id)
    (asserts! (<= treasury-id (var-get treasury-counter)) err-treasury-not-found)
    (asserts! (not (is-eq new-admin tx-sender)) err-invalid-admin)
    (let ((treasury (unwrap! (map-get? treasuries { treasury-id: treasury-id }) err-treasury-not-found)))
      (asserts! (is-eq tx-sender (get admin treasury)) err-not-admin)
      (map-set treasuries { treasury-id: treasury-id } (merge treasury { admin: new-admin }))
      (log-event "transfer-admin" (some treasury-id) none (some new-admin) none)
      (ok true)
    )
  )
)

(define-read-only (get-treasury (treasury-id uint))
  (begin
    (asserts! (> treasury-id u0) err-invalid-id)
    (asserts! (<= treasury-id (var-get treasury-counter)) err-treasury-not-found)
    (ok (unwrap! (map-get? treasuries { treasury-id: treasury-id }) err-treasury-not-found))
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (begin
    (asserts! (> proposal-id u0) err-invalid-id)
    (asserts! (<= proposal-id (var-get treasury-counter)) err-proposal-not-found)
    (ok (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-proposal-not-found))
  )
)

(define-read-only (get-event (event-id uint))
  (begin
    (asserts! (> event-id u0) err-invalid-id)
    (asserts! (<= event-id (var-get event-counter)) err-treasury-not-found)
    (ok (unwrap! (map-get? events { event-id: event-id }) err-treasury-not-found))
  )
)

(define-read-only (get-event-count)
  (ok (var-get event-counter))
)