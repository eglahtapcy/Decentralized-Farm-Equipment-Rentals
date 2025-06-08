(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_EQUIPMENT_NOT_FOUND (err u101))
(define-constant ERR_EQUIPMENT_NOT_AVAILABLE (err u102))
(define-constant ERR_RENTAL_NOT_FOUND (err u103))
(define-constant ERR_RENTAL_NOT_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u105))
(define-constant ERR_RENTAL_EXPIRED (err u106))
(define-constant ERR_INVALID_DURATION (err u107))
(define-constant ERR_EQUIPMENT_ALREADY_EXISTS (err u108))

(define-data-var next-equipment-id uint u1)
(define-data-var next-rental-id uint u1)

(define-map equipment
  { equipment-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    daily-rate: uint,
    is-available: bool,
    location: (string-ascii 200),
    equipment-type: (string-ascii 50)
  }
)

(define-map rentals
  { rental-id: uint }
  {
    equipment-id: uint,
    renter: principal,
    owner: principal,
    start-block: uint,
    end-block: uint,
    total-cost: uint,
    is-active: bool,
    is-completed: bool,
    security-deposit: uint
  }
)

(define-map user-equipment
  { owner: principal, equipment-id: uint }
  { exists: bool }
)

(define-map active-rentals
  { equipment-id: uint }
  { rental-id: uint }
)

(define-map user-rental-history
  { user: principal, rental-id: uint }
  { exists: bool }
)

(define-public (register-equipment (name (string-ascii 100)) (description (string-ascii 500)) (daily-rate uint) (location (string-ascii 200)) (equipment-type (string-ascii 50)))
  (let
    (
      (equipment-id (var-get next-equipment-id))
    )
    (asserts! (> daily-rate u0) ERR_INSUFFICIENT_PAYMENT)
    (map-set equipment
      { equipment-id: equipment-id }
      {
        owner: tx-sender,
        name: name,
        description: description,
        daily-rate: daily-rate,
        is-available: true,
        location: location,
        equipment-type: equipment-type
      }
    )
    (map-set user-equipment
      { owner: tx-sender, equipment-id: equipment-id }
      { exists: true }
    )
    (var-set next-equipment-id (+ equipment-id u1))
    (ok equipment-id)
  )
)

(define-public (update-equipment-availability (equipment-id uint) (is-available bool))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
    )
    (asserts! (is-eq (get owner equipment-data) tx-sender) ERR_NOT_AUTHORIZED)
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: is-available })
    )
    (ok true)
  )
)

(define-public (rent-equipment (equipment-id uint) (duration-blocks uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
      (rental-id (var-get next-rental-id))
      (daily-rate (get daily-rate equipment-data))
      (days (/ duration-blocks u144))
      (total-cost (* daily-rate (if (> days u1) days u1)))
      (security-deposit (/ total-cost u2))
      (total-payment (+ total-cost security-deposit))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (get is-available equipment-data) ERR_EQUIPMENT_NOT_AVAILABLE)
    (asserts! (> duration-blocks u0) ERR_INVALID_DURATION)
    (asserts! (not (is-eq (get owner equipment-data) tx-sender)) ERR_NOT_AUTHORIZED)
    (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
    (map-set rentals
      { rental-id: rental-id }
      {
        equipment-id: equipment-id,
        renter: tx-sender,
        owner: (get owner equipment-data),
        start-block: start-block,
        end-block: end-block,
        total-cost: total-cost,
        is-active: true,
        is-completed: false,
        security-deposit: security-deposit
      }
    )
    (map-set active-rentals
      { equipment-id: equipment-id }
      { rental-id: rental-id }
    )
    (map-set user-rental-history
      { user: tx-sender, rental-id: rental-id }
      { exists: true }
    )
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: false })
    )
    (var-set next-rental-id (+ rental-id u1))
    (ok rental-id)
  )
)
(define-public (complete-rental (rental-id uint))
  (let
    (
      (rental-data (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
      (equipment-id (get equipment-id rental-data))
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
    )
    (asserts! (get is-active rental-data) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (or (is-eq (get renter rental-data) tx-sender) (is-eq (get owner rental-data) tx-sender)) ERR_NOT_AUTHORIZED)
    (try! (as-contract (stx-transfer? (get total-cost rental-data) tx-sender (get owner rental-data))))
    (try! (as-contract (stx-transfer? (get security-deposit rental-data) tx-sender (get renter rental-data))))
    (map-set rentals
      { rental-id: rental-id }
      (merge rental-data { is-active: false, is-completed: true })
    )
    (map-delete active-rentals { equipment-id: equipment-id })
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: true })
    )
    (ok true)
  )
)

(define-public (claim-overdue-rental (rental-id uint))
  (let
    (
      (rental-data (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
      (equipment-id (get equipment-id rental-data))
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
    )
    (asserts! (get is-active rental-data) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (is-eq (get owner rental-data) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (> stacks-block-height (get end-block rental-data)) ERR_RENTAL_EXPIRED)
    (try! (as-contract (stx-transfer? (+ (get total-cost rental-data) (get security-deposit rental-data)) tx-sender (get owner rental-data))))
    (map-set rentals
      { rental-id: rental-id }
      (merge rental-data { is-active: false, is-completed: true })
    )
    (map-delete active-rentals { equipment-id: equipment-id })
    (map-set equipment
      { equipment-id: equipment-id }
      (merge equipment-data { is-available: true })
    )
    (ok true)
  )
)

(define-read-only (get-equipment (equipment-id uint))
  (map-get? equipment { equipment-id: equipment-id })
)

(define-read-only (get-rental (rental-id uint))
  (map-get? rentals { rental-id: rental-id })
)

(define-read-only (get-active-rental-for-equipment (equipment-id uint))
  (match (map-get? active-rentals { equipment-id: equipment-id })
    rental-info (map-get? rentals { rental-id: (get rental-id rental-info) })
    none
  )
)

(define-read-only (is-equipment-available (equipment-id uint))
  (match (map-get? equipment { equipment-id: equipment-id })
    equipment-data (get is-available equipment-data)
    false
  )
)

(define-read-only (get-equipment-owner (equipment-id uint))
  (match (map-get? equipment { equipment-id: equipment-id })
    equipment-data (some (get owner equipment-data))
    none
  )
)

(define-read-only (get-rental-status (rental-id uint))
  (match (map-get? rentals { rental-id: rental-id })
    rental-data 
    {
      is-active: (get is-active rental-data),
      is-completed: (get is-completed rental-data),
      is-overdue: (and (get is-active rental-data) (> stacks-block-height (get end-block rental-data)))
    }
    { is-active: false, is-completed: false, is-overdue: false }
  )
)

(define-read-only (get-next-equipment-id)
  (var-get next-equipment-id)
)

(define-read-only (get-next-rental-id)
  (var-get next-rental-id)
)
