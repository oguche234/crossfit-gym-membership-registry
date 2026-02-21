;; title: crossfit_gym_membership_registry
;; version: 1.0.0
;; summary: Smart contract for CrossFit Gym Membership Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ERR-MEMBERSHIP-INACTIVE u401)

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MEMBERSHIP-ACTIVE u1)
(define-constant MEMBERSHIP-INACTIVE u0)

(define-data-var total-members uint u0)
(define-data-var gym-name (string-ascii 100) "CrossFit Elite")

(define-map members
  { member-id: principal }
  {
    name: (string-ascii 50),
    email: (string-ascii 100),
    status: uint,
    tier: (string-ascii 20),
    join-date: uint,
    expiry-date: uint
  }
)

(define-map member-balance
  { member-id: principal }
  { balance: uint }
)

(define-map membership-tiers
  { tier-name: (string-ascii 20) }
  {
    monthly-fee: uint,
    class-limit: uint,
    description: (string-ascii 100)
  }
)

(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (member-exists (member principal))
  (is-some (map-get? members { member-id: member }))
)

(define-public (register-member
  (member principal)
  (name (string-ascii 50))
  (email (string-ascii 100))
  (tier (string-ascii 20))
)
  (begin
    (asserts! (not (member-exists member)) (err ERR-ALREADY-EXISTS))
    (asserts! (is-some (map-get? membership-tiers { tier-name: tier })) (err ERR-INVALID-INPUT))
    (map-set members
      { member-id: member }
      {
        name: name,
        email: email,
        status: MEMBERSHIP-ACTIVE,
        tier: tier,
        join-date: burn-block-height,
        expiry-date: (+ burn-block-height u525600)
      }
    )
    (map-set member-balance { member-id: member } { balance: u0 })
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

(define-public (renew-membership
  (member principal)
  (months uint)
)
  (let
    (
      (member-data (map-get? members { member-id: member }))
      (renewal-blocks (+ burn-block-height (* months u43800)))
    )
    (match member-data
      record (begin
        (asserts! (or (is-eq tx-sender member) (is-owner)) (err ERR-UNAUTHORIZED))
        (map-set members
          { member-id: member }
          (merge record { expiry-date: renewal-blocks })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (add-membership-tier
  (tier-name (string-ascii 20))
  (monthly-fee uint)
  (class-limit uint)
  (description (string-ascii 100))
)
  (begin
    (asserts! (is-owner) (err ERR-UNAUTHORIZED))
    (map-set membership-tiers
      { tier-name: tier-name }
      {
        monthly-fee: monthly-fee,
        class-limit: class-limit,
        description: description
      }
    )
    (ok true)
  )
)

(define-public (deactivate-membership
  (member principal)
)
  (let
    ((member-data (map-get? members { member-id: member })))
    (match member-data
      record (begin
        (asserts! (is-owner) (err ERR-UNAUTHORIZED))
        (map-set members
          { member-id: member }
          (merge record { status: MEMBERSHIP-INACTIVE })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (add-member-balance
  (member principal)
  (amount uint)
)
  (let
    ((current-balance (map-get? member-balance { member-id: member })))
    (begin
      (asserts! (is-owner) (err ERR-UNAUTHORIZED))
      (asserts! (member-exists member) (err ERR-NOT-FOUND))
      (match current-balance
        balance (map-set member-balance
          { member-id: member }
          { balance: (+ (get balance balance) amount) }
        )
        (map-set member-balance { member-id: member } { balance: amount })
      )
      (ok true)
    )
  )
)

(define-read-only (get-member-info (member principal))
  (map-get? members { member-id: member })
)

(define-read-only (get-member-balance (member principal))
  (map-get? member-balance { member-id: member })
)

(define-read-only (get-tier-info (tier-name (string-ascii 20)))
  (map-get? membership-tiers { tier-name: tier-name })
)
