;; Pharmacy Benefit Management Smart Contract
;; A comprehensive platform for managing pharmacy benefits, formulary management,
;; prior authorization workflows, claims processing, and cost optimization
;; for healthcare organizations and pharmacy benefit managers.

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-CLAIM-DENIED (err u105))
(define-constant ERR-EXPIRED (err u106))
(define-constant ERR-NOT-ELIGIBLE (err u107))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Benefit tier levels
(define-constant TIER-GENERIC u1)
(define-constant TIER-PREFERRED-BRAND u2)
(define-constant TIER-NON-PREFERRED-BRAND u3)
(define-constant TIER-SPECIALTY u4)

;; Authorization status
(define-constant AUTH-PENDING u0)
(define-constant AUTH-APPROVED u1)
(define-constant AUTH-DENIED u2)

;; Data structures
(define-map benefit-members
  { member-id: uint }
  {
    member-principal: principal,
    member-name: (string-ascii 100),
    plan-id: uint,
    enrollment-date: uint,
    status: (string-ascii 20),
    deductible-met: uint,
    annual-max-benefit: uint,
    claims-ytd-count: uint,
    claims-ytd-amount: uint
  }
)

(define-map benefit-plans
  { plan-id: uint }
  {
    plan-name: (string-ascii 100),
    plan-type: (string-ascii 50),
    annual-deductible: uint,
    max-annual-benefit: uint,
    generic-copay: uint,
    preferred-brand-copay: uint,
    non-preferred-copay: uint,
    specialty-copay: uint,
    mail-order-discount: uint,
    plan-active: bool
  }
)

(define-map drug-formulary
  { drug-id: uint }
  {
    drug-name: (string-ascii 100),
    generic-name: (string-ascii 100),
    ndc-number: (string-ascii 20),
    tier-level: uint,
    prior-auth-required: bool,
    quantity-limits: uint,
    days-supply-limit: uint,
    preferred-status: bool,
    therapeutic-class: (string-ascii 50),
    formulary-status: (string-ascii 20)
  }
)

(define-map prior-authorizations
  { auth-id: uint }
  {
    member-id: uint,
    drug-id: uint,
    prescriber-info: (string-ascii 100),
    request-date: uint,
    auth-status: uint,
    approval-date: uint,
    expiration-date: uint,
    denial-reason: (string-ascii 200),
    clinical-justification: (string-ascii 300)
  }
)

(define-map pharmacy-claims
  { claim-id: uint }
  {
    member-id: uint,
    pharmacy-id: uint,
    drug-id: uint,
    prescription-date: uint,
    quantity-dispensed: uint,
    days-supply: uint,
    ingredient-cost: uint,
    dispensing-fee: uint,
    member-copay: uint,
    plan-paid-amount: uint,
    claim-status: (string-ascii 20)
  }
)

(define-map pharmacy-network
  { pharmacy-id: uint }
  {
    pharmacy-name: (string-ascii 100),
    pharmacy-address: (string-ascii 200),
    pharmacy-type: (string-ascii 50),
    network-tier: (string-ascii 20),
    contract-rate: uint,
    preferred-status: bool,
    mail-order-eligible: bool,
    specialty-services: bool,
    active-status: bool
  }
)

(define-map cost-sharing-tiers
  { tier-id: uint }
  {
    tier-name: (string-ascii 50),
    copay-amount: uint,
    coinsurance-percent: uint,
    deductible-applies: bool,
    out-of-pocket-max: uint,
    tier-description: (string-ascii 200)
  }
)

;; Counter variables
(define-data-var next-member-id uint u1)
(define-data-var next-plan-id uint u1)
(define-data-var next-drug-id uint u1)
(define-data-var next-auth-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var next-pharmacy-id uint u1)
(define-data-var next-tier-id uint u1)

;; Administrative functions
(define-public (enroll-member
    (member-name (string-ascii 100))
    (plan-id uint)
    (annual-max-benefit uint))
  (let ((member-id (var-get next-member-id)))
    (asserts! (> (len member-name) u0) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? benefit-plans { plan-id: plan-id })) ERR-NOT-FOUND)
    (map-set benefit-members
      { member-id: member-id }
      {
        member-principal: tx-sender,
        member-name: member-name,
        plan-id: plan-id,
        enrollment-date: stacks-block-height,
        status: "active",
        deductible-met: u0,
        annual-max-benefit: annual-max-benefit,
        claims-ytd-count: u0,
        claims-ytd-amount: u0
      })
    (var-set next-member-id (+ member-id u1))
    (ok member-id)))

(define-public (create-benefit-plan
    (plan-name (string-ascii 100))
    (plan-type (string-ascii 50))
    (annual-deductible uint)
    (max-annual-benefit uint)
    (generic-copay uint)
    (preferred-brand-copay uint)
    (non-preferred-copay uint)
    (specialty-copay uint)
    (mail-order-discount uint))
  (let ((plan-id (var-get next-plan-id)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len plan-name) u0) ERR-INVALID-INPUT)
    (map-set benefit-plans
      { plan-id: plan-id }
      {
        plan-name: plan-name,
        plan-type: plan-type,
        annual-deductible: annual-deductible,
        max-annual-benefit: max-annual-benefit,
        generic-copay: generic-copay,
        preferred-brand-copay: preferred-brand-copay,
        non-preferred-copay: non-preferred-copay,
        specialty-copay: specialty-copay,
        mail-order-discount: mail-order-discount,
        plan-active: true
      })
    (var-set next-plan-id (+ plan-id u1))
    (ok plan-id)))

(define-public (add-drug-to-formulary
    (drug-name (string-ascii 100))
    (generic-name (string-ascii 100))
    (ndc-number (string-ascii 20))
    (tier-level uint)
    (prior-auth-required bool)
    (quantity-limits uint)
    (days-supply-limit uint)
    (therapeutic-class (string-ascii 50)))
  (let ((drug-id (var-get next-drug-id)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len drug-name) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= tier-level u1) (<= tier-level u4)) ERR-INVALID-INPUT)
    (map-set drug-formulary
      { drug-id: drug-id }
      {
        drug-name: drug-name,
        generic-name: generic-name,
        ndc-number: ndc-number,
        tier-level: tier-level,
        prior-auth-required: prior-auth-required,
        quantity-limits: quantity-limits,
        days-supply-limit: days-supply-limit,
        preferred-status: (if (is-eq tier-level TIER-GENERIC) true false),
        therapeutic-class: therapeutic-class,
        formulary-status: "active"
      })
    (var-set next-drug-id (+ drug-id u1))
    (ok drug-id)))

(define-public (request-prior-authorization
    (member-id uint)
    (drug-id uint)
    (prescriber-info (string-ascii 100))
    (clinical-justification (string-ascii 300)))
  (let ((auth-id (var-get next-auth-id)))
    (asserts! (is-some (map-get? benefit-members { member-id: member-id })) ERR-NOT-FOUND)
    (asserts! (is-some (map-get? drug-formulary { drug-id: drug-id })) ERR-NOT-FOUND)
    (map-set prior-authorizations
      { auth-id: auth-id }
      {
        member-id: member-id,
        drug-id: drug-id,
        prescriber-info: prescriber-info,
        request-date: stacks-block-height,
        auth-status: AUTH-PENDING,
        approval-date: u0,
        expiration-date: u0,
        denial-reason: "",
        clinical-justification: clinical-justification
      })
    (var-set next-auth-id (+ auth-id u1))
    (ok auth-id)))

(define-public (process-authorization
    (auth-id uint)
    (approval-decision bool)
    (expiration-date uint)
    (denial-reason (string-ascii 200)))
  (match (map-get? prior-authorizations { auth-id: auth-id })
    auth-data
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
      (asserts! (is-eq (get auth-status auth-data) AUTH-PENDING) ERR-INVALID-INPUT)
      (map-set prior-authorizations
        { auth-id: auth-id }
        (merge auth-data {
          auth-status: (if approval-decision AUTH-APPROVED AUTH-DENIED),
          approval-date: (if approval-decision stacks-block-height u0),
          expiration-date: (if approval-decision expiration-date u0),
          denial-reason: (if approval-decision "" denial-reason)
        }))
      (ok approval-decision))
    ERR-NOT-FOUND))

(define-public (submit-pharmacy-claim
    (member-id uint)
    (pharmacy-id uint)
    (drug-id uint)
    (quantity-dispensed uint)
    (days-supply uint)
    (ingredient-cost uint)
    (dispensing-fee uint))
  (let ((claim-id (var-get next-claim-id)))
    (match (map-get? benefit-members { member-id: member-id })
      member-data
      (match (map-get? drug-formulary { drug-id: drug-id })
        drug-data
        (let ((copay-amount (calculate-copay (get tier-level drug-data) (get plan-id member-data))))
          (map-set pharmacy-claims
            { claim-id: claim-id }
            {
              member-id: member-id,
              pharmacy-id: pharmacy-id,
              drug-id: drug-id,
              prescription-date: stacks-block-height,
              quantity-dispensed: quantity-dispensed,
              days-supply: days-supply,
              ingredient-cost: ingredient-cost,
              dispensing-fee: dispensing-fee,
              member-copay: copay-amount,
              plan-paid-amount: (- (+ ingredient-cost dispensing-fee) copay-amount),
              claim-status: "processed"
            })
          (var-set next-claim-id (+ claim-id u1))
          (ok claim-id))
        ERR-NOT-FOUND)
      ERR-NOT-FOUND)))

(define-public (add-pharmacy-to-network
    (pharmacy-name (string-ascii 100))
    (pharmacy-address (string-ascii 200))
    (pharmacy-type (string-ascii 50))
    (network-tier (string-ascii 20))
    (contract-rate uint)
    (preferred-status bool)
    (mail-order-eligible bool)
    (specialty-services bool))
  (let ((pharmacy-id (var-get next-pharmacy-id)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len pharmacy-name) u0) ERR-INVALID-INPUT)
    (map-set pharmacy-network
      { pharmacy-id: pharmacy-id }
      {
        pharmacy-name: pharmacy-name,
        pharmacy-address: pharmacy-address,
        pharmacy-type: pharmacy-type,
        network-tier: network-tier,
        contract-rate: contract-rate,
        preferred-status: preferred-status,
        mail-order-eligible: mail-order-eligible,
        specialty-services: specialty-services,
        active-status: true
      })
    (var-set next-pharmacy-id (+ pharmacy-id u1))
    (ok pharmacy-id)))

;; Private helper functions
(define-private (calculate-copay (tier-level uint) (plan-id uint))
  (match (map-get? benefit-plans { plan-id: plan-id })
    plan-data
    (if (is-eq tier-level TIER-GENERIC)
      (get generic-copay plan-data)
      (if (is-eq tier-level TIER-PREFERRED-BRAND)
        (get preferred-brand-copay plan-data)
        (if (is-eq tier-level TIER-NON-PREFERRED-BRAND)
          (get non-preferred-copay plan-data)
          (get specialty-copay plan-data))))
    u0))

;; Read-only functions
(define-read-only (get-member (member-id uint))
  (map-get? benefit-members { member-id: member-id }))

(define-read-only (get-benefit-plan (plan-id uint))
  (map-get? benefit-plans { plan-id: plan-id }))

(define-read-only (get-drug-info (drug-id uint))
  (map-get? drug-formulary { drug-id: drug-id }))

(define-read-only (get-prior-authorization (auth-id uint))
  (map-get? prior-authorizations { auth-id: auth-id }))

(define-read-only (get-pharmacy-claim (claim-id uint))
  (map-get? pharmacy-claims { claim-id: claim-id }))

(define-read-only (get-pharmacy (pharmacy-id uint))
  (map-get? pharmacy-network { pharmacy-id: pharmacy-id }))

(define-read-only (get-next-member-id)
  (var-get next-member-id))

(define-read-only (get-next-drug-id)
  (var-get next-drug-id))

(define-read-only (get-contract-owner)
  CONTRACT-OWNER)
