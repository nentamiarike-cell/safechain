;; SafeChain - Supply Chain Compliance Oracle
;; A comprehensive smart contract for validating customs and safety data in supply chains

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-jurisdiction (err u105))
(define-constant err-not-oracle (err u106))
(define-constant err-product-not-registered (err u107))
(define-constant err-invalid-certification (err u108))
(define-constant err-expired-certification (err u109))
(define-constant err-invalid-customs-data (err u110))

;; Compliance status codes
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-rejected u2)
(define-constant status-under-review u3)
(define-constant status-expired u4)

;; Data Variables
(define-data-var product-counter uint u0)
(define-data-var oracle-counter uint u0)
(define-data-var compliance-event-counter uint u0)
(define-data-var certification-counter uint u0)

;; Data Maps

;; Oracle management
(define-map oracles
  principal
  {
    authorized: bool,
    reputation-score: uint,
    verifications-count: uint,
    registered-at: uint
  }
)

;; Product registration
(define-map products
  uint
  {
    owner: principal,
    product-name: (string-ascii 100),
    hs-code: (string-ascii 20),
    manufacturer: (string-ascii 100),
    origin-country: (string-ascii 50),
    registered-at: uint,
    active: bool
  }
)

;; Customs clearance data
(define-map customs-clearance
  { product-id: uint, jurisdiction: (string-ascii 50) }
  {
    clearance-id: (string-ascii 100),
    status: uint,
    customs-value: uint,
    tariff-code: (string-ascii 20),
    inspector: principal,
    inspection-date: uint,
    expiry-date: uint,
    documentation-hash: (string-ascii 64),
    approved-by: (optional principal)
  }
)

;; Safety certifications
(define-map safety-certifications
  uint
  {
    product-id: uint,
    certification-type: (string-ascii 50),
    issuing-authority: (string-ascii 100),
    certification-number: (string-ascii 100),
    issue-date: uint,
    expiry-date: uint,
    status: uint,
    verified-by: (optional principal),
    documentation-hash: (string-ascii 64)
  }
)

;; Compliance status per jurisdiction
(define-map compliance-status
  { product-id: uint, jurisdiction: (string-ascii 50) }
  {
    overall-status: uint,
    customs-cleared: bool,
    safety-certified: bool,
    regulatory-compliant: bool,
    last-updated: uint,
    updated-by: principal,
    notes: (string-ascii 200)
  }
)

;; Compliance event history
(define-map compliance-events
  uint
  {
    product-id: uint,
    event-type: (string-ascii 50),
    jurisdiction: (string-ascii 50),
    timestamp: uint,
    oracle: principal,
    status-change: uint,
    description: (string-ascii 200)
  }
)

;; Product owner mapping
(define-map product-ownership
  { owner: principal, index: uint }
  uint
)

;; Oracle statistics
(define-map oracle-statistics
  principal
  {
    total-verifications: uint,
    approved-count: uint,
    rejected-count: uint,
    last-activity: uint
  }
)

;; Read-only functions

(define-read-only (get-product (product-id uint))
  (map-get? products product-id)
)

(define-read-only (get-customs-clearance (product-id uint) (jurisdiction (string-ascii 50)))
  (map-get? customs-clearance { product-id: product-id, jurisdiction: jurisdiction })
)

(define-read-only (get-safety-certification (cert-id uint))
  (map-get? safety-certifications cert-id)
)

(define-read-only (get-compliance-status (product-id uint) (jurisdiction (string-ascii 50)))
  (map-get? compliance-status { product-id: product-id, jurisdiction: jurisdiction })
)

(define-read-only (get-compliance-event (event-id uint))
  (map-get? compliance-events event-id)
)

(define-read-only (is-oracle (address principal))
  (match (map-get? oracles address)
    oracle-data (get authorized oracle-data)
    false
  )
)

(define-read-only (get-oracle-info (address principal))
  (map-get? oracles address)
)

(define-read-only (get-oracle-statistics (address principal))
  (map-get? oracle-statistics address)
)

(define-read-only (get-product-counter)
  (var-get product-counter)
)

(define-read-only (get-certification-counter)
  (var-get certification-counter)
)

(define-read-only (is-product-owner (product-id uint) (address principal))
  (match (map-get? products product-id)
    product-data (is-eq (get owner product-data) address)
    false
  )
)

;; Private helper functions

(define-private (is-valid-status (status uint))
  (or
    (is-eq status status-pending)
    (is-eq status status-approved)
    (is-eq status status-rejected)
    (is-eq status status-under-review)
    (is-eq status status-expired)
  )
)

;; Public functions

;; Oracle management
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? oracles oracle)) err-already-exists)
    (map-set oracles oracle {
      authorized: true,
      reputation-score: u100,
      verifications-count: u0,
      registered-at: burn-block-height
    })
    (map-set oracle-statistics oracle {
      total-verifications: u0,
      approved-count: u0,
      rejected-count: u0,
      last-activity: burn-block-height
    })
    (var-set oracle-counter (+ (var-get oracle-counter) u1))
    (ok true)
  )
)

(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? oracles oracle)) err-not-found)
    (map-delete oracles oracle)
    (ok true)
  )
)

;; Product registration
(define-public (register-product
  (product-name (string-ascii 100))
  (hs-code (string-ascii 20))
  (manufacturer (string-ascii 100))
  (origin-country (string-ascii 50))
)
  (let
    (
      (new-product-id (+ (var-get product-counter) u1))
    )
    (map-set products new-product-id {
      owner: tx-sender,
      product-name: product-name,
      hs-code: hs-code,
      manufacturer: manufacturer,
      origin-country: origin-country,
      registered-at: burn-block-height,
      active: true
    })
    (var-set product-counter new-product-id)
    (ok new-product-id)
  )
)

(define-public (update-product-status (product-id uint) (active bool))
  (let
    (
      (product (unwrap! (map-get? products product-id) err-not-found))
    )
    (asserts! (is-eq (get owner product) tx-sender) err-unauthorized)
    (map-set products product-id
      (merge product { active: active })
    )
    (ok true)
  )
)

;; Customs clearance operations
(define-public (submit-customs-clearance
  (product-id uint)
  (jurisdiction (string-ascii 50))
  (clearance-id (string-ascii 100))
  (customs-value uint)
  (tariff-code (string-ascii 20))
  (expiry-date uint)
  (documentation-hash (string-ascii 64))
)
  (begin
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (asserts! (is-some (map-get? products product-id)) err-product-not-registered)
    (map-set customs-clearance
      { product-id: product-id, jurisdiction: jurisdiction }
      {
        clearance-id: clearance-id,
        status: status-pending,
        customs-value: customs-value,
        tariff-code: tariff-code,
        inspector: tx-sender,
        inspection-date: burn-block-height,
        expiry-date: expiry-date,
        documentation-hash: documentation-hash,
        approved-by: none
      }
    )
    (unwrap-panic (record-compliance-event
      product-id
      "customs-submitted"
      jurisdiction
      status-pending
      "Customs clearance submitted for review"
    ))
    (ok true)
  )
)

(define-public (approve-customs-clearance
  (product-id uint)
  (jurisdiction (string-ascii 50))
)
  (let
    (
      (clearance (unwrap! (map-get? customs-clearance { product-id: product-id, jurisdiction: jurisdiction }) err-not-found))
    )
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (map-set customs-clearance
      { product-id: product-id, jurisdiction: jurisdiction }
      (merge clearance {
        status: status-approved,
        approved-by: (some tx-sender)
      })
    )
    (unwrap-panic (update-compliance-status-customs product-id jurisdiction true))
    (unwrap-panic (record-compliance-event
      product-id
      "customs-approved"
      jurisdiction
      status-approved
      "Customs clearance approved"
    ))
    (unwrap-panic (increment-oracle-stats tx-sender true))
    (ok true)
  )
)

(define-public (reject-customs-clearance
  (product-id uint)
  (jurisdiction (string-ascii 50))
  (reason (string-ascii 200))
)
  (let
    (
      (clearance (unwrap! (map-get? customs-clearance { product-id: product-id, jurisdiction: jurisdiction }) err-not-found))
    )
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (map-set customs-clearance
      { product-id: product-id, jurisdiction: jurisdiction }
      (merge clearance {
        status: status-rejected,
        approved-by: (some tx-sender)
      })
    )
    (unwrap-panic (update-compliance-status-customs product-id jurisdiction false))
    (unwrap-panic (record-compliance-event
      product-id
      "customs-rejected"
      jurisdiction
      status-rejected
      reason
    ))
    (unwrap-panic (increment-oracle-stats tx-sender false))
    (ok true)
  )
)

;; Safety certification operations
(define-public (submit-safety-certification
  (product-id uint)
  (certification-type (string-ascii 50))
  (issuing-authority (string-ascii 100))
  (certification-number (string-ascii 100))
  (issue-date uint)
  (expiry-date uint)
  (documentation-hash (string-ascii 64))
)
  (let
    (
      (new-cert-id (+ (var-get certification-counter) u1))
    )
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (asserts! (is-some (map-get? products product-id)) err-product-not-registered)
    (asserts! (> expiry-date burn-block-height) err-invalid-certification)
    (map-set safety-certifications new-cert-id {
      product-id: product-id,
      certification-type: certification-type,
      issuing-authority: issuing-authority,
      certification-number: certification-number,
      issue-date: issue-date,
      expiry-date: expiry-date,
      status: status-pending,
      verified-by: none,
      documentation-hash: documentation-hash
    })
    (var-set certification-counter new-cert-id)
    (ok new-cert-id)
  )
)

(define-public (verify-safety-certification (cert-id uint))
  (let
    (
      (certification (unwrap! (map-get? safety-certifications cert-id) err-not-found))
    )
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (asserts! (> (get expiry-date certification) burn-block-height) err-expired-certification)
    (map-set safety-certifications cert-id
      (merge certification {
        status: status-approved,
        verified-by: (some tx-sender)
      })
    )
    (unwrap-panic (increment-oracle-stats tx-sender true))
    (ok true)
  )
)

(define-public (reject-safety-certification (cert-id uint))
  (let
    (
      (certification (unwrap! (map-get? safety-certifications cert-id) err-not-found))
    )
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (map-set safety-certifications cert-id
      (merge certification {
        status: status-rejected,
        verified-by: (some tx-sender)
      })
    )
    (unwrap-panic (increment-oracle-stats tx-sender false))
    (ok true)
  )
)

;; Compliance status management
(define-public (update-compliance-status-full
  (product-id uint)
  (jurisdiction (string-ascii 50))
  (overall-status uint)
  (customs-cleared bool)
  (safety-certified bool)
  (regulatory-compliant bool)
  (notes (string-ascii 200))
)
  (begin
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (asserts! (is-some (map-get? products product-id)) err-product-not-registered)
    (asserts! (is-valid-status overall-status) err-invalid-status)
    (map-set compliance-status
      { product-id: product-id, jurisdiction: jurisdiction }
      {
        overall-status: overall-status,
        customs-cleared: customs-cleared,
        safety-certified: safety-certified,
        regulatory-compliant: regulatory-compliant,
        last-updated: burn-block-height,
        updated-by: tx-sender,
        notes: notes
      }
    )
    (unwrap-panic (record-compliance-event
      product-id
      "status-updated"
      jurisdiction
      overall-status
      notes
    ))
    (ok true)
  )
)

(define-private (update-compliance-status-customs
  (product-id uint)
  (jurisdiction (string-ascii 50))
  (cleared bool)
)
  (let
    (
      (existing-status (default-to
        {
          overall-status: status-pending,
          customs-cleared: false,
          safety-certified: false,
          regulatory-compliant: false,
          last-updated: burn-block-height,
          updated-by: tx-sender,
          notes: ""
        }
        (map-get? compliance-status { product-id: product-id, jurisdiction: jurisdiction })
      ))
    )
    (map-set compliance-status
      { product-id: product-id, jurisdiction: jurisdiction }
      (merge existing-status {
        customs-cleared: cleared,
        last-updated: burn-block-height,
        updated-by: tx-sender
      })
    )
    (ok true)
  )
)

;; Event recording
(define-private (record-compliance-event
  (product-id uint)
  (event-type (string-ascii 50))
  (jurisdiction (string-ascii 50))
  (status-change uint)
  (description (string-ascii 200))
)
  (let
    (
      (new-event-id (+ (var-get compliance-event-counter) u1))
    )
    (map-set compliance-events new-event-id {
      product-id: product-id,
      event-type: event-type,
      jurisdiction: jurisdiction,
      timestamp: burn-block-height,
      oracle: tx-sender,
      status-change: status-change,
      description: description
    })
    (var-set compliance-event-counter new-event-id)
    (ok true)
  )
)

;; Oracle statistics
(define-private (increment-oracle-stats (oracle principal) (approved bool))
  (let
    (
      (stats (default-to
        {
          total-verifications: u0,
          approved-count: u0,
          rejected-count: u0,
          last-activity: burn-block-height
        }
        (map-get? oracle-statistics oracle)
      ))
    )
    (map-set oracle-statistics oracle {
      total-verifications: (+ (get total-verifications stats) u1),
      approved-count: (if approved (+ (get approved-count stats) u1) (get approved-count stats)),
      rejected-count: (if approved (get rejected-count stats) (+ (get rejected-count stats) u1)),
      last-activity: burn-block-height
    })
    (ok true)
  )
)

;; Batch operations for efficiency
(define-public (batch-approve-certifications (cert-ids (list 10 uint)))
  (begin
    (asserts! (is-oracle tx-sender) err-not-oracle)
    (ok (map verify-safety-certification cert-ids))
  )
)

;; title: supply-chain-compliance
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

