;; Ethical Fashion Traceability Network
;; A comprehensive smart contract for tracking garments from raw materials to consumer

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-material-not-found (err u102))
(define-constant err-product-not-found (err u103))
(define-constant err-manufacturer-not-found (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-stage (err u106))
(define-constant err-checkpoint-not-found (err u107))
(define-constant err-invalid-quantity (err u108))
(define-constant err-not-registered (err u109))

;; Data Variables
(define-data-var material-id-nonce uint u0)
(define-data-var product-id-nonce uint u0)
(define-data-var checkpoint-id-nonce uint u0)
(define-data-var manufacturer-id-nonce uint u0)

;; Data Maps

;; Participant authorization
(define-map authorized-participants principal bool)

;; Material tracking
(define-map materials
  uint
  {
    material-type: (string-ascii 50),
    supplier: principal,
    origin-country: (string-ascii 50),
    origin-location: (string-ascii 100),
    certification: (string-ascii 100),
    quantity: uint,
    unit: (string-ascii 20),
    sustainability-score: uint,
    registered-at: uint,
    organic: bool,
    fair-trade: bool,
    recycled: bool
  }
)

;; Manufacturer registration
(define-map manufacturers
  uint
  {
    name: (string-ascii 100),
    owner: principal,
    facility-location: (string-ascii 100),
    country: (string-ascii 50),
    certifications: (string-ascii 200),
    capacity: uint,
    registered-at: uint,
    active: bool,
    labor-certified: bool,
    environmental-certified: bool
  }
)

;; Product records
(define-map products
  uint
  {
    product-name: (string-ascii 100),
    product-type: (string-ascii 50),
    material-id: uint,
    manufacturer-id: uint,
    batch-number: (string-ascii 50),
    production-date: uint,
    current-stage: (string-ascii 50),
    current-handler: principal,
    created-at: uint,
    completed: bool,
    final-destination: (optional (string-ascii 100))
  }
)

;; Supply chain checkpoints
(define-map checkpoints
  uint
  {
    product-id: uint,
    checkpoint-stage: (string-ascii 50),
    handler: principal,
    location: (string-ascii 100),
    timestamp: uint,
    quality-check: bool,
    quality-score: uint,
    notes: (string-ascii 200),
    verified: bool
  }
)

;; Product checkpoint history tracking
(define-map product-checkpoint-count uint uint)
(define-map product-checkpoints { product-id: uint, index: uint } uint)

;; Manufacturer lookup by owner
(define-map manufacturer-by-owner principal uint)

;; Material lookup by supplier
(define-map material-count-by-supplier principal uint)

;; Authorization Functions

(define-public (authorize-participant (participant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-participants participant true))
  )
)

(define-public (revoke-participant (participant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-participants participant))
  )
)

(define-read-only (is-authorized (participant principal))
  (default-to false (map-get? authorized-participants participant))
)

;; Material Registration Functions

(define-public (register-material
  (material-type (string-ascii 50))
  (origin-country (string-ascii 50))
  (origin-location (string-ascii 100))
  (certification (string-ascii 100))
  (quantity uint)
  (unit (string-ascii 20))
  (sustainability-score uint)
  (organic bool)
  (fair-trade bool)
  (recycled bool)
)
  (let
    (
      (material-id (+ (var-get material-id-nonce) u1))
    )
    (asserts! (is-authorized tx-sender) err-not-authorized)
    (asserts! (> quantity u0) err-invalid-quantity)
    (map-set materials material-id {
      material-type: material-type,
      supplier: tx-sender,
      origin-country: origin-country,
      origin-location: origin-location,
      certification: certification,
      quantity: quantity,
      unit: unit,
      sustainability-score: sustainability-score,
      registered-at: stacks-block-height,
      organic: organic,
      fair-trade: fair-trade,
      recycled: recycled
    })
    (var-set material-id-nonce material-id)
    (ok material-id)
  )
)

;; Manufacturer Registration Functions

(define-public (register-manufacturer
  (name (string-ascii 100))
  (facility-location (string-ascii 100))
  (country (string-ascii 50))
  (certifications (string-ascii 200))
  (capacity uint)
  (labor-certified bool)
  (environmental-certified bool)
)
  (let
    (
      (manufacturer-id (+ (var-get manufacturer-id-nonce) u1))
    )
    (asserts! (is-authorized tx-sender) err-not-authorized)
    (asserts! (is-none (map-get? manufacturer-by-owner tx-sender)) err-already-exists)
    (map-set manufacturers manufacturer-id {
      name: name,
      owner: tx-sender,
      facility-location: facility-location,
      country: country,
      certifications: certifications,
      capacity: capacity,
      registered-at: stacks-block-height,
      active: true,
      labor-certified: labor-certified,
      environmental-certified: environmental-certified
    })
    (map-set manufacturer-by-owner tx-sender manufacturer-id)
    (var-set manufacturer-id-nonce manufacturer-id)
    (ok manufacturer-id)
  )
)

(define-public (update-manufacturer-status (manufacturer-id uint) (active bool))
  (let
    (
      (manufacturer (unwrap! (map-get? manufacturers manufacturer-id) err-manufacturer-not-found))
    )
    (asserts! (is-eq tx-sender (get owner manufacturer)) err-not-authorized)
    (ok (map-set manufacturers manufacturer-id (merge manufacturer { active: active })))
  )
)

;; Product Creation and Management

(define-public (create-product
  (product-name (string-ascii 100))
  (product-type (string-ascii 50))
  (material-id uint)
  (manufacturer-id uint)
  (batch-number (string-ascii 50))
)
  (let
    (
      (product-id (+ (var-get product-id-nonce) u1))
      (material (unwrap! (map-get? materials material-id) err-material-not-found))
      (manufacturer (unwrap! (map-get? manufacturers manufacturer-id) err-manufacturer-not-found))
    )
    (asserts! (is-authorized tx-sender) err-not-authorized)
    (asserts! (get active manufacturer) err-not-authorized)
    (map-set products product-id {
      product-name: product-name,
      product-type: product-type,
      material-id: material-id,
      manufacturer-id: manufacturer-id,
      batch-number: batch-number,
      production-date: stacks-block-height,
      current-stage: "raw-material",
      current-handler: tx-sender,
      created-at: stacks-block-height,
      completed: false,
      final-destination: none
    })
    (map-set product-checkpoint-count product-id u0)
    (var-set product-id-nonce product-id)
    (ok product-id)
  )
)

;; Checkpoint Recording Functions

(define-public (add-checkpoint
  (product-id uint)
  (checkpoint-stage (string-ascii 50))
  (location (string-ascii 100))
  (quality-check bool)
  (quality-score uint)
  (notes (string-ascii 200))
)
  (let
    (
      (checkpoint-id (+ (var-get checkpoint-id-nonce) u1))
      (product (unwrap! (map-get? products product-id) err-product-not-found))
      (checkpoint-count (default-to u0 (map-get? product-checkpoint-count product-id)))
      (new-count (+ checkpoint-count u1))
    )
    (asserts! (is-authorized tx-sender) err-not-authorized)
    (asserts! (not (get completed product)) err-invalid-stage)
    (map-set checkpoints checkpoint-id {
      product-id: product-id,
      checkpoint-stage: checkpoint-stage,
      handler: tx-sender,
      location: location,
      timestamp: stacks-block-height,
      quality-check: quality-check,
      quality-score: quality-score,
      notes: notes,
      verified: true
    })
    (map-set product-checkpoints { product-id: product-id, index: new-count } checkpoint-id)
    (map-set product-checkpoint-count product-id new-count)
    (map-set products product-id (merge product {
      current-stage: checkpoint-stage,
      current-handler: tx-sender
    }))
    (var-set checkpoint-id-nonce checkpoint-id)
    (ok checkpoint-id)
  )
)

(define-public (complete-product (product-id uint) (final-destination (string-ascii 100)))
  (let
    (
      (product (unwrap! (map-get? products product-id) err-product-not-found))
    )
    (asserts! (is-authorized tx-sender) err-not-authorized)
    (asserts! (is-eq tx-sender (get current-handler product)) err-not-authorized)
    (ok (map-set products product-id (merge product {
      completed: true,
      final-destination: (some final-destination),
      current-stage: "delivered"
    })))
  )
)

;; Read-Only Query Functions

(define-read-only (get-material (material-id uint))
  (ok (unwrap! (map-get? materials material-id) err-material-not-found))
)

(define-read-only (get-manufacturer (manufacturer-id uint))
  (ok (unwrap! (map-get? manufacturers manufacturer-id) err-manufacturer-not-found))
)

(define-read-only (get-product (product-id uint))
  (ok (unwrap! (map-get? products product-id) err-product-not-found))
)

(define-read-only (get-checkpoint (checkpoint-id uint))
  (ok (unwrap! (map-get? checkpoints checkpoint-id) err-checkpoint-not-found))
)

(define-read-only (get-product-checkpoint-count (product-id uint))
  (ok (default-to u0 (map-get? product-checkpoint-count product-id)))
)

(define-read-only (get-product-checkpoint-at-index (product-id uint) (index uint))
  (ok (unwrap! (map-get? product-checkpoints { product-id: product-id, index: index }) err-checkpoint-not-found))
)

(define-read-only (get-manufacturer-by-owner (owner principal))
  (ok (unwrap! (map-get? manufacturer-by-owner owner) err-manufacturer-not-found))
)

(define-read-only (get-material-nonce)
  (ok (var-get material-id-nonce))
)

(define-read-only (get-product-nonce)
  (ok (var-get product-id-nonce))
)

(define-read-only (get-manufacturer-nonce)
  (ok (var-get manufacturer-id-nonce))
)

(define-read-only (get-checkpoint-nonce)
  (ok (var-get checkpoint-id-nonce))
)

;; Initialize contract owner as authorized
(map-set authorized-participants contract-owner true)

;; title: fashion-traceability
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

