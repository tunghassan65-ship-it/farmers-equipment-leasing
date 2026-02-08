;; Farmers' Equipment Leasing Smart Contract
;; Manages agricultural equipment rentals with on-chain records

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EQUIPMENT-NOT-FOUND (err u101))
(define-constant ERR-EQUIPMENT-NOT-AVAILABLE (err u102))
(define-constant ERR-LEASE-NOT-FOUND (err u103))
(define-constant ERR-LEASE-ALREADY-ACTIVE (err u104))
(define-constant ERR-LEASE-NOT-ACTIVE (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-INVALID-DURATION (err u107))
(define-constant ERR-PAYMENT-FAILED (err u108))
(define-constant ERR-ALREADY-COMPLETED (err u109))
(define-constant ERR-INSUFFICIENT-DEPOSIT (err u110))
(define-constant ERR-EQUIPMENT-IN-USE (err u111))
(define-constant ERR-INVALID-STATUS (err u112))
(define-constant ERR-UNAUTHORIZED-LESSEE (err u113))
(define-constant ERR-LEASE-NOT-COMPLETED (err u114))
(define-constant ERR-DISPUTE-ACTIVE (err u115))
(define-constant ERR-INVALID-RATE (err u116))
(define-constant ERR-ALREADY-EXISTS (err u117))

;; Equipment status constants
(define-constant STATUS-AVAILABLE u1)
(define-constant STATUS-LEASED u2)
(define-constant STATUS-MAINTENANCE u3)
(define-constant STATUS-RETIRED u4)

;; Lease status constants
(define-constant LEASE-STATUS-PENDING u1)
(define-constant LEASE-STATUS-ACTIVE u2)
(define-constant LEASE-STATUS-COMPLETED u3)
(define-constant LEASE-STATUS-CANCELLED u4)
(define-constant LEASE-STATUS-DISPUTED u5)

;; Data Variables
(define-data-var equipment-id-nonce uint u0)
(define-data-var lease-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var minimum-lease-duration uint u24) ;; 24 hours minimum
(define-data-var maximum-lease-duration uint u720) ;; 30 days maximum

;; Data Maps
(define-map equipment
  { equipment-id: uint }
  {
    owner: principal,
    equipment-type: (string-ascii 50),
    description: (string-ascii 200),
    hourly-rate: uint,
    daily-rate: uint,
    security-deposit: uint,
    status: uint,
    total-hours-leased: uint,
    maintenance-date: uint,
    location: (string-ascii 100),
    created-at: uint
  }
)

(define-map leases
  { lease-id: uint }
  {
    equipment-id: uint,
    lessor: principal,
    lessee: principal,
    start-time: uint,
    end-time: uint,
    hourly-rate: uint,
    daily-rate: uint,
    security-deposit: uint,
    total-amount-paid: uint,
    status: uint,
    is-hourly: bool,
    lease-duration: uint,
    created-at: uint
  }
)

(define-map payment-records
  { lease-id: uint, payment-index: uint }
  {
    amount: uint,
    paid-at: uint,
    payer: principal
  }
)

(define-map disputes
  { lease-id: uint }
  {
    filed-by: principal,
    reason: (string-ascii 200),
    filed-at: uint,
    resolved: bool,
    resolution: (string-ascii 200)
  }
)

(define-map owner-equipment-count
  { owner: principal }
  { count: uint }
)

(define-map lessee-lease-count
  { lessee: principal }
  { count: uint }
)

(define-map equipment-revenue
  { equipment-id: uint }
  { total-revenue: uint }
)

;; Private Functions

(define-private (is-equipment-owner (equipment-id uint) (caller principal))
  (match (map-get? equipment { equipment-id: equipment-id })
    equip (is-eq (get owner equip) caller)
    false
  )
)

(define-private (calculate-lease-cost (rate uint) (duration uint) (is-hourly bool))
  (if is-hourly
    (* rate duration)
    (* rate (/ (+ duration u23) u24)) ;; Round up to nearest day
  )
)

(define-private (increment-equipment-count (owner principal))
  (let
    (
      (current-count (default-to u0 (get count (map-get? owner-equipment-count { owner: owner }))))
    )
    (map-set owner-equipment-count
      { owner: owner }
      { count: (+ current-count u1) }
    )
  )
)

(define-private (increment-lease-count (lessee principal))
  (let
    (
      (current-count (default-to u0 (get count (map-get? lessee-lease-count { lessee: lessee }))))
    )
    (map-set lessee-lease-count
      { lessee: lessee }
      { count: (+ current-count u1) }
    )
  )
)

(define-private (update-equipment-revenue (equipment-id uint) (amount uint))
  (let
    (
      (current-revenue (default-to u0 (get total-revenue (map-get? equipment-revenue { equipment-id: equipment-id }))))
    )
    (map-set equipment-revenue
      { equipment-id: equipment-id }
      { total-revenue: (+ current-revenue amount) }
    )
  )
)

;; Public Functions

;; Equipment Management

(define-public (register-equipment 
    (equipment-type (string-ascii 50))
    (description (string-ascii 200))
    (hourly-rate uint)
    (daily-rate uint)
    (security-deposit uint)
    (location (string-ascii 100))
  )
  (let
    (
      (new-equipment-id (+ (var-get equipment-id-nonce) u1))
    )
    (asserts! (> hourly-rate u0) ERR-INVALID-RATE)
    (asserts! (> daily-rate u0) ERR-INVALID-RATE)
    (asserts! (> security-deposit u0) ERR-INVALID-AMOUNT)
    
    (map-set equipment
      { equipment-id: new-equipment-id }
      {
        owner: tx-sender,
        equipment-type: equipment-type,
        description: description,
        hourly-rate: hourly-rate,
        daily-rate: daily-rate,
        security-deposit: security-deposit,
        status: STATUS-AVAILABLE,
        total-hours-leased: u0,
        maintenance-date: u0,
        location: location,
        created-at: burn-block-height
      }
    )
    
    (var-set equipment-id-nonce new-equipment-id)
    (increment-equipment-count tx-sender)
    (ok new-equipment-id)
  )
)

(define-public (update-equipment-status (equipment-id uint) (new-status uint))
  (let
    (
      (equip (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
    )
    (asserts! (is-equipment-owner equipment-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-status STATUS-RETIRED) ERR-INVALID-STATUS)
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip { status: new-status })
    )
    (ok true)
  )
)

(define-public (update-equipment-rates
    (equipment-id uint)
    (new-hourly-rate uint)
    (new-daily-rate uint)
    (new-security-deposit uint)
  )
  (let
    (
      (equip (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
    )
    (asserts! (is-equipment-owner equipment-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> new-hourly-rate u0) ERR-INVALID-RATE)
    (asserts! (> new-daily-rate u0) ERR-INVALID-RATE)
    (asserts! (> new-security-deposit u0) ERR-INVALID-AMOUNT)
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip {
        hourly-rate: new-hourly-rate,
        daily-rate: new-daily-rate,
        security-deposit: new-security-deposit
      })
    )
    (ok true)
  )
)

(define-public (schedule-maintenance (equipment-id uint) (maintenance-block uint))
  (let
    (
      (equip (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
    )
    (asserts! (is-equipment-owner equipment-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> maintenance-block burn-block-height) ERR-INVALID-DURATION)
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip {
        maintenance-date: maintenance-block,
        status: STATUS-MAINTENANCE
      })
    )
    (ok true)
  )
)

;; Lease Management

(define-public (create-lease
    (equipment-id uint)
    (duration-hours uint)
    (is-hourly bool)
  )
  (let
    (
      (equip (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
      (new-lease-id (+ (var-get lease-id-nonce) u1))
      (rate (if is-hourly (get hourly-rate equip) (get daily-rate equip)))
      (total-cost (calculate-lease-cost rate duration-hours is-hourly))
    )
    (asserts! (is-eq (get status equip) STATUS-AVAILABLE) ERR-EQUIPMENT-NOT-AVAILABLE)
    (asserts! (>= duration-hours (var-get minimum-lease-duration)) ERR-INVALID-DURATION)
    (asserts! (<= duration-hours (var-get maximum-lease-duration)) ERR-INVALID-DURATION)
    
    (try! (stx-transfer? (get security-deposit equip) tx-sender (as-contract tx-sender)))
    
    (map-set leases
      { lease-id: new-lease-id }
      {
        equipment-id: equipment-id,
        lessor: (get owner equip),
        lessee: tx-sender,
        start-time: burn-block-height,
        end-time: (+ burn-block-height duration-hours),
        hourly-rate: (get hourly-rate equip),
        daily-rate: (get daily-rate equip),
        security-deposit: (get security-deposit equip),
        total-amount-paid: u0,
        status: LEASE-STATUS-ACTIVE,
        is-hourly: is-hourly,
        lease-duration: duration-hours,
        created-at: burn-block-height
      }
    )
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip { status: STATUS-LEASED })
    )
    
    (var-set lease-id-nonce new-lease-id)
    (increment-lease-count tx-sender)
    (ok new-lease-id)
  )
)

(define-public (make-lease-payment (lease-id uint) (amount uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (equipment-id (get equipment-id lease-data))
      (lessor (get lessor lease-data))
      (platform-fee (/ (* amount (var-get platform-fee-percentage)) u100))
      (lessor-payment (- amount platform-fee))
    )
    (asserts! (is-eq tx-sender (get lessee lease-data)) ERR-UNAUTHORIZED-LESSEE)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? lessor-payment tx-sender lessor))
    (try! (stx-transfer? platform-fee tx-sender CONTRACT-OWNER))
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data {
        total-amount-paid: (+ (get total-amount-paid lease-data) amount)
      })
    )
    
    (update-equipment-revenue equipment-id amount)
    (ok true)
  )
)

(define-public (complete-lease (lease-id uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (equip (unwrap! (map-get? equipment { equipment-id: (get equipment-id lease-data) }) ERR-EQUIPMENT-NOT-FOUND))
      (lessee (get lessee lease-data))
      (security-deposit (get security-deposit lease-data))
      (equipment-id (get equipment-id lease-data))
    )
    (asserts! (or 
      (is-eq tx-sender lessee)
      (is-eq tx-sender (get lessor lease-data))
    ) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    (asserts! (>= burn-block-height (get end-time lease-data)) ERR-LEASE-NOT-COMPLETED)
    
    (try! (as-contract (stx-transfer? security-deposit tx-sender lessee)))
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: LEASE-STATUS-COMPLETED })
    )
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip {
        status: STATUS-AVAILABLE,
        total-hours-leased: (+ (get total-hours-leased equip) (get lease-duration lease-data))
      })
    )
    
    (ok true)
  )
)

(define-public (cancel-lease (lease-id uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (equip (unwrap! (map-get? equipment { equipment-id: (get equipment-id lease-data) }) ERR-EQUIPMENT-NOT-FOUND))
      (lessor (get lessor lease-data))
      (lessee (get lessee lease-data))
      (security-deposit (get security-deposit lease-data))
      (equipment-id (get equipment-id lease-data))
      (elapsed-time (- burn-block-height (get start-time lease-data)))
      (rate (if (get is-hourly lease-data) (get hourly-rate lease-data) (get daily-rate lease-data)))
      (usage-cost (calculate-lease-cost rate elapsed-time (get is-hourly lease-data)))
      (refund-amount (if (>= security-deposit usage-cost)
        (- security-deposit usage-cost)
        u0
      ))
      (payment-to-lessor (if (> usage-cost security-deposit)
        usage-cost
        (- security-deposit refund-amount)
      ))
    )
    (asserts! (or
      (is-eq tx-sender lessor)
      (is-eq tx-sender lessee)
    ) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    
    (if (> refund-amount u0)
      (try! (as-contract (stx-transfer? refund-amount tx-sender lessee)))
      true
    )
    
    (if (> payment-to-lessor u0)
      (try! (as-contract (stx-transfer? payment-to-lessor tx-sender lessor)))
      true
    )
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: LEASE-STATUS-CANCELLED })
    )
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip {
        status: STATUS-AVAILABLE,
        total-hours-leased: (+ (get total-hours-leased equip) elapsed-time)
      })
    )
    
    (ok true)
  )
)

(define-public (extend-lease (lease-id uint) (additional-hours uint))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (new-end-time (+ (get end-time lease-data) additional-hours))
    )
    (asserts! (is-eq tx-sender (get lessee lease-data)) ERR-UNAUTHORIZED-LESSEE)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    (asserts! (> additional-hours u0) ERR-INVALID-DURATION)
    (asserts! (<= (+ (get lease-duration lease-data) additional-hours) (var-get maximum-lease-duration)) ERR-INVALID-DURATION)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data {
        end-time: new-end-time,
        lease-duration: (+ (get lease-duration lease-data) additional-hours)
      })
    )
    
    (ok true)
  )
)

;; Dispute Management

(define-public (file-dispute (lease-id uint) (reason (string-ascii 200)))
  (let
    (
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
    )
    (asserts! (or
      (is-eq tx-sender (get lessee lease-data))
      (is-eq tx-sender (get lessor lease-data))
    ) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-ACTIVE) ERR-LEASE-NOT-ACTIVE)
    
    (map-set disputes
      { lease-id: lease-id }
      {
        filed-by: tx-sender,
        reason: reason,
        filed-at: burn-block-height,
        resolved: false,
        resolution: ""
      }
    )
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: LEASE-STATUS-DISPUTED })
    )
    
    (ok true)
  )
)

(define-public (resolve-dispute
    (lease-id uint)
    (resolution (string-ascii 200))
    (refund-to-lessee uint)
    (payment-to-lessor uint)
  )
  (let
    (
      (dispute-data (unwrap! (map-get? disputes { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (lease-data (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (equip (unwrap! (map-get? equipment { equipment-id: (get equipment-id lease-data) }) ERR-EQUIPMENT-NOT-FOUND))
      (lessee (get lessee lease-data))
      (lessor (get lessor lease-data))
      (equipment-id (get equipment-id lease-data))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status lease-data) LEASE-STATUS-DISPUTED) ERR-INVALID-STATUS)
    (asserts! (not (get resolved dispute-data)) ERR-ALREADY-COMPLETED)
    
    (if (> refund-to-lessee u0)
      (try! (as-contract (stx-transfer? refund-to-lessee tx-sender lessee)))
      true
    )
    
    (if (> payment-to-lessor u0)
      (try! (as-contract (stx-transfer? payment-to-lessor tx-sender lessor)))
      true
    )
    
    (map-set disputes
      { lease-id: lease-id }
      (merge dispute-data {
        resolved: true,
        resolution: resolution
      })
    )
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease-data { status: LEASE-STATUS-COMPLETED })
    )
    
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equip { status: STATUS-AVAILABLE })
    )
    
    (ok true)
  )
)

;; Administrative Functions

(define-public (update-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-fee-percentage u20) ERR-INVALID-AMOUNT) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

(define-public (update-lease-duration-limits (min-duration uint) (max-duration uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> max-duration min-duration) ERR-INVALID-DURATION)
    (var-set minimum-lease-duration min-duration)
    (var-set maximum-lease-duration max-duration)
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-equipment (equipment-id uint))
  (map-get? equipment { equipment-id: equipment-id })
)

(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-dispute (lease-id uint))
  (map-get? disputes { lease-id: lease-id })
)

(define-read-only (get-owner-equipment-count (owner principal))
  (default-to u0 (get count (map-get? owner-equipment-count { owner: owner })))
)

(define-read-only (get-lessee-lease-count (lessee principal))
  (default-to u0 (get count (map-get? lessee-lease-count { lessee: lessee })))
)

(define-read-only (get-equipment-revenue (equipment-id uint))
  (default-to u0 (get total-revenue (map-get? equipment-revenue { equipment-id: equipment-id })))
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

(define-read-only (get-lease-duration-limits)
  {
    minimum: (var-get minimum-lease-duration),
    maximum: (var-get maximum-lease-duration)
  }
)

(define-read-only (calculate-total-lease-cost (equipment-id uint) (duration-hours uint) (is-hourly bool))
  (match (map-get? equipment { equipment-id: equipment-id })
    equip
      (let
        (
          (rate (if is-hourly (get hourly-rate equip) (get daily-rate equip)))
        )
        (ok (calculate-lease-cost rate duration-hours is-hourly))
      )
    ERR-EQUIPMENT-NOT-FOUND
  )
)

(define-read-only (is-equipment-available (equipment-id uint))
  (match (map-get? equipment { equipment-id: equipment-id })
    equip (ok (is-eq (get status equip) STATUS-AVAILABLE))
    ERR-EQUIPMENT-NOT-FOUND
  )
)

(define-read-only (get-active-lease-for-equipment (equipment-id uint))
  (let
    (
      (equip (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR-EQUIPMENT-NOT-FOUND))
    )
    (ok (is-eq (get status equip) STATUS-LEASED))
  )
)

;; title: equipment-leasing
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

