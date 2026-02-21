;; title: rooftop_solar_energy_cooperative
;; version: 1.0.0
;; summary: Smart contract for Rooftop Solar Energy Cooperative

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-INVALID-AMOUNT u400)
(define-constant ERR-ALREADY-EXISTS u409)

(define-data-var total-energy-produced uint u0)
(define-data-var total-members uint u0)
(define-data-var contract-owner principal tx-sender)

(define-map members
  {member-id: principal}
  {rooftop-capacity: uint, energy-produced: uint, joined-at: uint, active: bool}
)

(define-map energy-credits
  {member-id: principal}
  {balance: uint, last-updated: uint}
)

(define-map distribution-records
  {distribution-id: uint}
  {timestamp: uint, total-amount: uint, member-count: uint}
)

(define-data-var next-distribution-id uint u0)

(define-public (join-cooperative (rooftop-capacity uint))
  (let ((member tx-sender))
    (if (is-some (map-get? members {member-id: member}))
      (err ERR-ALREADY-EXISTS)
      (begin
        (map-set members
          {member-id: member}
          {rooftop-capacity: rooftop-capacity, energy-produced: u0, joined-at: burn-block-height, active: true}
        )
        (map-set energy-credits
          {member-id: member}
          {balance: u0, last-updated: burn-block-height}
        )
        (var-set total-members (+ (var-get total-members) u1))
        (ok true)
      )
    )
  )
)

(define-public (record-energy-production (amount uint))
  (let ((member tx-sender))
    (if (is-none (map-get? members {member-id: member}))
      (err ERR-NOT-FOUND)
      (let ((member-data (unwrap! (map-get? members {member-id: member}) (err ERR-NOT-FOUND))))
        (map-set members
          {member-id: member}
          {rooftop-capacity: (get rooftop-capacity member-data), energy-produced: (+ (get energy-produced member-data) amount), joined-at: (get joined-at member-data), active: (get active member-data)}
        )
        (var-set total-energy-produced (+ (var-get total-energy-produced) amount))
        (ok amount)
      )
    )
  )
)

(define-public (distribute-credits (total-credits uint))
  (let ((caller tx-sender) (dist-id (var-get next-distribution-id)))
    (if (not (is-eq caller (var-get contract-owner)))
      (err ERR-UNAUTHORIZED)
      (begin
        (map-set distribution-records
          {distribution-id: dist-id}
          {timestamp: burn-block-height, total-amount: total-credits, member-count: (var-get total-members)}
        )
        (var-set next-distribution-id (+ dist-id u1))
        (ok dist-id)
      )
    )
  )
)

(define-public (claim-credits (amount uint))
  (let ((member tx-sender) (credit-data (unwrap! (map-get? energy-credits {member-id: member}) (err ERR-NOT-FOUND))))
    (if (<= amount (get balance credit-data))
      (begin
        (map-set energy-credits
          {member-id: member}
          {balance: (- (get balance credit-data) amount), last-updated: burn-block-height}
        )
        (ok amount)
      )
      (err ERR-INVALID-AMOUNT)
    )
  )
)

(define-public (leave-cooperative)
  (let ((member tx-sender) (member-data (unwrap! (map-get? members {member-id: member}) (err ERR-NOT-FOUND))))
    (begin
      (map-set members
        {member-id: member}
        {rooftop-capacity: (get rooftop-capacity member-data), energy-produced: (get energy-produced member-data), joined-at: (get joined-at member-data), active: false}
      )
      (var-set total-members (- (var-get total-members) u1))
      (ok true)
    )
  )
)

(define-read-only (get-member-info (member-id principal))
  (map-get? members {member-id: member-id})
)

(define-read-only (get-member-credits (member-id principal))
  (map-get? energy-credits {member-id: member-id})
)

(define-read-only (get-cooperative-stats)
  {total-energy: (var-get total-energy-produced), total-members: (var-get total-members), total-distributions: (var-get next-distribution-id)}
)
