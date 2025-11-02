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
(define-constant ERR_REVIEW_ALREADY_EXISTS (err u109))
(define-constant ERR_CANNOT_REVIEW_OWN_EQUIPMENT (err u110))
(define-constant ERR_INVALID_RATING (err u111))

(define-constant ERR_INVALID_PRICE_DATA (err u200))
(define-constant ERR_NO_PRICING_DATA (err u201))

(define-constant ERR_INCIDENT_ALREADY_REPORTED (err u300))
(define-constant ERR_INVALID_SEVERITY (err u301))
(define-constant ERR_MAINTENANCE_NOT_FOUND (err u302))

(define-constant ERR_ALREADY_IN_QUEUE (err u400))
(define-constant ERR_QUEUE_NOT_FOUND (err u401))
(define-constant ERR_QUEUE_EMPTY (err u402))
(define-constant ERR_NOT_IN_QUEUE (err u403))

(define-data-var next-queue-entry-id uint u1)

(define-data-var next-price-event-id uint u1)

(define-data-var next-review-id uint u1)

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

(define-map equipment-reviews
  { review-id: uint }
  {
    equipment-id: uint,
    rental-id: uint,
    reviewer: principal,
    rating: uint,
    review-text: (string-ascii 500),
    block-height: uint
  }
)

(define-map rental-reviews
  { rental-id: uint }
  { review-id: uint }
)

(define-map equipment-rating-stats
  { equipment-id: uint }
  {
    total-rating: uint,
    review-count: uint,
    average-rating: uint
  }
)

(define-public (submit-equipment-review (rental-id uint) (rating uint) (review-text (string-ascii 500)))
  (let
    (
      (rental-data (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
      (equipment-id (get equipment-id rental-data))
      (review-id (var-get next-review-id))
      (current-stats (default-to { total-rating: u0, review-count: u0, average-rating: u0 } 
                                 (map-get? equipment-rating-stats { equipment-id: equipment-id })))
      (new-total-rating (+ (get total-rating current-stats) rating))
      (new-review-count (+ (get review-count current-stats) u1))
      (new-average-rating (/ new-total-rating new-review-count))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    (asserts! (is-eq (get renter rental-data) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get is-completed rental-data) ERR_RENTAL_NOT_ACTIVE)
    (asserts! (not (is-eq (get owner rental-data) tx-sender)) ERR_CANNOT_REVIEW_OWN_EQUIPMENT)
    (asserts! (is-none (map-get? rental-reviews { rental-id: rental-id })) ERR_REVIEW_ALREADY_EXISTS)
    (map-set equipment-reviews
      { review-id: review-id }
      {
        equipment-id: equipment-id,
        rental-id: rental-id,
        reviewer: tx-sender,
        rating: rating,
        review-text: review-text,
        block-height: stacks-block-height
      }
    )
    (map-set rental-reviews
      { rental-id: rental-id }
      { review-id: review-id }
    )
    (map-set equipment-rating-stats
      { equipment-id: equipment-id }
      {
        total-rating: new-total-rating,
        review-count: new-review-count,
        average-rating: new-average-rating
      }
    )
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

(define-read-only (get-equipment-rating-stats (equipment-id uint))
  (map-get? equipment-rating-stats { equipment-id: equipment-id })
)

(define-read-only (get-equipment-review (review-id uint))
  (map-get? equipment-reviews { review-id: review-id })
)

(define-read-only (get-rental-review (rental-id uint))
  (match (map-get? rental-reviews { rental-id: rental-id })
    review-info (map-get? equipment-reviews { review-id: (get review-id review-info) })
    none
  )
)

(define-map equipment-demand-metrics
  { equipment-id: uint }
  {
    rental-count-30d: uint,
    last-rental-block: uint,
    total-revenue: uint,
    demand-score: uint
  }
)

(define-map seasonal-pricing-data
  { equipment-type: (string-ascii 50), season-block: uint }
  {
    avg-daily-rate: uint,
    rental-volume: uint,
    price-trend: uint
  }
)

(define-map price-recommendations
  { equipment-id: uint }
  {
    suggested-rate: uint,
    confidence-score: uint,
    last-updated: uint,
    market-factor: uint
  }
)

(define-public (update-demand-metrics (equipment-id uint) (rental-cost uint))
  (let
    (
      (current-metrics (default-to 
        { rental-count-30d: u0, last-rental-block: u0, total-revenue: u0, demand-score: u0 }
        (map-get? equipment-demand-metrics { equipment-id: equipment-id })))
      (blocks-since-last (- stacks-block-height (get last-rental-block current-metrics)))
      (new-rental-count (+ (get rental-count-30d current-metrics) u1))
      (new-total-revenue (+ (get total-revenue current-metrics) rental-cost))
      (demand-score (calculate-demand-score new-rental-count blocks-since-last))
    )
    (map-set equipment-demand-metrics
      { equipment-id: equipment-id }
      {
        rental-count-30d: new-rental-count,
        last-rental-block: stacks-block-height,
        total-revenue: new-total-revenue,
        demand-score: demand-score
      }
    )
    (try! (generate-price-recommendation equipment-id))
    (ok true)
  )
)

(define-private (calculate-demand-score (rental-count uint) (blocks-since-last uint))
  (let
    (
      (frequency-score (if (< (* rental-count u10) u100) (* rental-count u10) u100))
      (recency-bonus (if (< blocks-since-last u4320) u20 u0))
      (total-score (+ frequency-score recency-bonus))
    )
    (if (< total-score u100) total-score u100)
  )
)

(define-private (generate-price-recommendation (equipment-id uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
      (demand-data (unwrap! (map-get? equipment-demand-metrics { equipment-id: equipment-id }) ERR_NO_PRICING_DATA))
      (current-rate (get daily-rate equipment-data))
      (demand-score (get demand-score demand-data))
      (price-multiplier (+ u100 (/ demand-score u5)))
      (suggested-rate (/ (* current-rate price-multiplier) u100))
      (confidence-score (if (< (+ demand-score u20) u100) (+ demand-score u20) u100))
    )
    (map-set price-recommendations
      { equipment-id: equipment-id }
      {
        suggested-rate: suggested-rate,
        confidence-score: confidence-score,
        last-updated: stacks-block-height,
        market-factor: price-multiplier
      }
    )
    (ok true)
  )
)

(define-read-only (get-price-recommendation (equipment-id uint))
  (map-get? price-recommendations { equipment-id: equipment-id })
)

(define-read-only (get-demand-metrics (equipment-id uint))
  (map-get? equipment-demand-metrics { equipment-id: equipment-id })
)

(define-read-only (get-market-overview (equipment-type (string-ascii 50)))
  (map-get? seasonal-pricing-data { equipment-type: equipment-type, season-block: (/ stacks-block-height u43200) })
)

(define-data-var next-incident-id uint u1)

(define-map equipment-incidents
  { incident-id: uint }
  {
    equipment-id: uint,
    rental-id: uint,
    reporter: principal,
    incident-type: (string-ascii 50),
    severity: uint,
    description: (string-ascii 500),
    reported-block: uint,
    is-resolved: bool,
    resolution-notes: (optional (string-ascii 300))
  }
)

(define-map equipment-maintenance-log
  { equipment-id: uint, incident-id: uint }
  { exists: bool }
)

(define-map equipment-condition-score
  { equipment-id: uint }
  {
    current-score: uint,
    total-incidents: uint,
    last-inspection: uint
  }
)

(define-public (report-equipment-incident (equipment-id uint) (rental-id uint) (incident-type (string-ascii 50)) (severity uint) (description (string-ascii 500)))
  (let
    (
      (incident-id (var-get next-incident-id))
      (rental-data (unwrap! (map-get? rentals { rental-id: rental-id }) ERR_RENTAL_NOT_FOUND))
    )
    (asserts! (and (>= severity u1) (<= severity u5)) ERR_INVALID_SEVERITY)
    (asserts! (or (is-eq (get renter rental-data) tx-sender) (is-eq (get owner rental-data) tx-sender)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get equipment-id rental-data) equipment-id) ERR_EQUIPMENT_NOT_FOUND)
    (map-set equipment-incidents
      { incident-id: incident-id }
      {
        equipment-id: equipment-id,
        rental-id: rental-id,
        reporter: tx-sender,
        incident-type: incident-type,
        severity: severity,
        description: description,
        reported-block: stacks-block-height,
        is-resolved: false,
        resolution-notes: none
      }
    )
    (map-set equipment-maintenance-log
      { equipment-id: equipment-id, incident-id: incident-id }
      { exists: true }
    )
    (update-equipment-condition equipment-id severity)
    (var-set next-incident-id (+ incident-id u1))
    (ok incident-id)
  )
)

(define-public (resolve-incident (incident-id uint) (resolution-notes (string-ascii 300)))
  (let
    (
      (incident-data (unwrap! (map-get? equipment-incidents { incident-id: incident-id }) ERR_MAINTENANCE_NOT_FOUND))
    )
    (asserts! (is-eq (get reporter incident-data) tx-sender) ERR_NOT_AUTHORIZED)
    (map-set equipment-incidents
      { incident-id: incident-id }
      (merge incident-data { is-resolved: true, resolution-notes: (some resolution-notes) })
    )
    (ok true)
  )
)

(define-private (update-equipment-condition (equipment-id uint) (severity uint))
  (let
    (
      (current-condition (default-to { current-score: u100, total-incidents: u0, last-inspection: u0 } 
                                    (map-get? equipment-condition-score { equipment-id: equipment-id })))
      (score-reduction (* severity u5))
      (new-score (if (>= (get current-score current-condition) score-reduction) 
                     (- (get current-score current-condition) score-reduction) 
                     u0))
      (new-incident-count (+ (get total-incidents current-condition) u1))
    )
    (map-set equipment-condition-score
      { equipment-id: equipment-id }
      {
        current-score: new-score,
        total-incidents: new-incident-count,
        last-inspection: stacks-block-height
      }
    )
    true
  )
)

(define-read-only (get-equipment-incident (incident-id uint))
  (map-get? equipment-incidents { incident-id: incident-id })
)

(define-read-only (get-equipment-condition (equipment-id uint))
  (map-get? equipment-condition-score { equipment-id: equipment-id })
)

(define-constant ERR_INVALID_LOYALTY_TIER (err u112))

(define-data-var next-loyalty-event-id uint u1)

(define-map renter-owner-loyalty
  { renter: principal, owner: principal }
  {
    total-rentals: uint,
    total-spent: uint,
    current-tier: uint,
    last-rental-block: uint
  }
)

(define-map loyalty-tier-config
  { tier-level: uint }
  {
    min-rentals: uint,
    discount-percentage: uint,
    tier-name: (string-ascii 20)
  }
)

(define-public (configure-loyalty-tier (tier-level uint) (min-rentals uint) (discount-percentage uint) (tier-name (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= discount-percentage u30) ERR_INVALID_LOYALTY_TIER)
    (map-set loyalty-tier-config
      { tier-level: tier-level }
      {
        min-rentals: min-rentals,
        discount-percentage: discount-percentage,
        tier-name: tier-name
      }
    )
    (ok true)
  )
)

(define-public (record-loyalty-rental (owner principal) (rental-cost uint))
  (let
    (
      (current-loyalty (default-to 
        { total-rentals: u0, total-spent: u0, current-tier: u0, last-rental-block: u0 }
        (map-get? renter-owner-loyalty { renter: tx-sender, owner: owner })))
      (new-rental-count (+ (get total-rentals current-loyalty) u1))
      (new-total-spent (+ (get total-spent current-loyalty) rental-cost))
      (new-tier (determine-loyalty-tier new-rental-count))
    )
    (map-set renter-owner-loyalty
      { renter: tx-sender, owner: owner }
      {
        total-rentals: new-rental-count,
        total-spent: new-total-spent,
        current-tier: new-tier,
        last-rental-block: stacks-block-height
      }
    )
    (ok new-tier)
  )
)

(define-private (determine-loyalty-tier (rental-count uint))
  (if (>= rental-count u10) u3
    (if (>= rental-count u5) u2
      (if (>= rental-count u2) u1 u0)))
)

(define-read-only (get-loyalty-discount (renter principal) (owner principal) (base-rate uint))
  (let
    (
      (loyalty-data (map-get? renter-owner-loyalty { renter: renter, owner: owner }))
    )
    (match loyalty-data
      data (let ((tier (get current-tier data)))
        (match (map-get? loyalty-tier-config { tier-level: tier })
          tier-info (ok (/ (* base-rate (get discount-percentage tier-info)) u100))
          (ok u0)))
      (ok u0))
  )
)

(define-read-only (get-loyalty-status (renter principal) (owner principal))
  (map-get? renter-owner-loyalty { renter: renter, owner: owner })
)

(define-map equipment-waitlist-queue
  { equipment-id: uint, position: uint }
  {
    entry-id: uint,
    renter: principal,
    desired-duration: uint,
    max-price: uint,
    joined-block: uint,
    is-active: bool
  }
)

(define-map queue-membership
  { renter: principal, equipment-id: uint }
  { position: uint }
)

(define-map queue-metadata
  { equipment-id: uint }
  {
    queue-length: uint,
    next-position: uint
  }
)

(define-public (join-equipment-queue (equipment-id uint) (desired-duration uint) (max-price uint))
  (let
    (
      (equipment-data (unwrap! (map-get? equipment { equipment-id: equipment-id }) ERR_EQUIPMENT_NOT_FOUND))
      (entry-id (var-get next-queue-entry-id))
      (queue-meta (default-to { queue-length: u0, next-position: u0 } 
                              (map-get? queue-metadata { equipment-id: equipment-id })))
      (new-position (get next-position queue-meta))
    )
    (asserts! (is-none (map-get? queue-membership { renter: tx-sender, equipment-id: equipment-id })) ERR_ALREADY_IN_QUEUE)
    (asserts! (> desired-duration u0) ERR_INVALID_DURATION)
    (map-set equipment-waitlist-queue
      { equipment-id: equipment-id, position: new-position }
      {
        entry-id: entry-id,
        renter: tx-sender,
        desired-duration: desired-duration,
        max-price: max-price,
        joined-block: stacks-block-height,
        is-active: true
      }
    )
    (map-set queue-membership
      { renter: tx-sender, equipment-id: equipment-id }
      { position: new-position }
    )
    (map-set queue-metadata
      { equipment-id: equipment-id }
      { queue-length: (+ (get queue-length queue-meta) u1), next-position: (+ new-position u1) }
    )
    (var-set next-queue-entry-id (+ entry-id u1))
    (ok new-position)
  )
)

(define-public (leave-equipment-queue (equipment-id uint))
  (let
    (
      (membership (unwrap! (map-get? queue-membership { renter: tx-sender, equipment-id: equipment-id }) ERR_NOT_IN_QUEUE))
      (position (get position membership))
      (queue-entry (unwrap! (map-get? equipment-waitlist-queue { equipment-id: equipment-id, position: position }) ERR_QUEUE_NOT_FOUND))
    )
    (map-set equipment-waitlist-queue
      { equipment-id: equipment-id, position: position }
      (merge queue-entry { is-active: false })
    )
    (map-delete queue-membership { renter: tx-sender, equipment-id: equipment-id })
    (ok true)
  )
)

(define-read-only (get-queue-position (renter principal) (equipment-id uint))
  (map-get? queue-membership { renter: renter, equipment-id: equipment-id })
)

(define-read-only (get-queue-length (equipment-id uint))
  (match (map-get? queue-metadata { equipment-id: equipment-id })
    meta (ok (get queue-length meta))
    (ok u0)
  )
)

(define-read-only (peek-next-in-queue (equipment-id uint))
  (map-get? equipment-waitlist-queue { equipment-id: equipment-id, position: u0 })
)