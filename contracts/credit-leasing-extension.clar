(define-constant err-lease-not-found (err u200))
(define-constant err-lease-expired (err u201))
(define-constant err-lease-not-expired (err u202))
(define-constant err-lease-already-active (err u203))
(define-constant err-invalid-lease-duration (err u204))
(define-constant err-insufficient-lease-payment (err u205))
(define-constant err-not-lessor (err u206))
(define-constant err-not-lessee (err u207))
(define-constant err-lease-not-active (err u208))
(define-constant err-not-token-owner (err u209))
(define-constant err-invalid-amount (err u210))

(define-data-var lease-id-nonce uint u1)

(define-map credit-leases uint 
  {
    lessor: principal,
    lessee: (optional principal),
    token-id: uint,
    rental-price: uint,
    duration-blocks: uint,
    start-block: (optional uint),
    end-block: (optional uint),
    total-payment: uint,
    active: bool,
    completed: bool
  })

(define-map lease-offers uint
  {
    token-id: uint,
    lessor: principal,
    rental-price-per-block: uint,
    min-duration: uint,
    max-duration: uint,
    available: bool
  })

(define-public (create-lease-offer 
    (token-id uint) 
    (rental-price-per-block uint) 
    (min-duration uint) 
    (max-duration uint))
  (let 
    (
      (lease-id (var-get lease-id-nonce))
      (main-contract-owner (contract-call? .Carbon-Credit-NFT-Platform get-owner token-id))
    )
    (asserts! (is-ok main-contract-owner) (err u404))
    (asserts! (is-some (unwrap-panic main-contract-owner)) (err u404))
    (asserts! (is-eq tx-sender (unwrap-panic (unwrap-panic main-contract-owner))) err-not-token-owner)
    (asserts! (> rental-price-per-block u0) err-invalid-amount)
    (asserts! (and (> min-duration u0) (>= max-duration min-duration)) err-invalid-lease-duration)
    (map-set lease-offers lease-id
      {
        token-id: token-id,
        lessor: tx-sender,
        rental-price-per-block: rental-price-per-block,
        min-duration: min-duration,
        max-duration: max-duration,
        available: true
      })
    (var-set lease-id-nonce (+ lease-id u1))
    (ok lease-id)))

(define-public (accept-lease-offer (offer-id uint) (lease-duration uint))
  (let 
    (
      (offer (unwrap! (map-get? lease-offers offer-id) err-lease-not-found))
      (total-payment (* (get rental-price-per-block offer) lease-duration))
      (start-block stacks-block-height)
      (end-block (+ start-block lease-duration))
      (lease-id (var-get lease-id-nonce))
    )
    (asserts! (get available offer) err-lease-not-active)
    (asserts! (and (>= lease-duration (get min-duration offer)) 
                   (<= lease-duration (get max-duration offer))) err-invalid-lease-duration)
    (try! (stx-transfer? total-payment tx-sender (get lessor offer)))
    (map-set credit-leases lease-id
      {
        lessor: (get lessor offer),
        lessee: (some tx-sender),
        token-id: (get token-id offer),
        rental-price: (get rental-price-per-block offer),
        duration-blocks: lease-duration,
        start-block: (some start-block),
        end-block: (some end-block),
        total-payment: total-payment,
        active: true,
        completed: false
      })
    (map-set lease-offers offer-id (merge offer { available: false }))
    (var-set lease-id-nonce (+ lease-id u1))
    (ok lease-id)))

(define-public (claim-lease-offset (lease-id uint) (co2-amount uint))
  (let ((lease (unwrap! (map-get? credit-leases lease-id) err-lease-not-found)))
    (asserts! (is-eq tx-sender (unwrap! (get lessee lease) err-not-lessee)) err-not-lessee)
    (asserts! (get active lease) err-lease-not-active)
    (asserts! (<= stacks-block-height (unwrap! (get end-block lease) err-lease-expired)) err-lease-expired)
    (ok true)))

(define-public (terminate-lease (lease-id uint))
  (let ((lease (unwrap! (map-get? credit-leases lease-id) err-lease-not-found)))
    (asserts! (or (is-eq tx-sender (get lessor lease))
                  (is-eq tx-sender (unwrap! (get lessee lease) err-not-lessee))) err-not-token-owner)
    (asserts! (get active lease) err-lease-not-active)
    (map-set credit-leases lease-id (merge lease { active: false, completed: true }))
    (ok true)))

(define-read-only (get-lease-details (lease-id uint))
  (map-get? credit-leases lease-id))

(define-read-only (get-lease-offer (offer-id uint))
  (map-get? lease-offers offer-id))

(define-read-only (is-lease-active (lease-id uint))
  (let ((lease (map-get? credit-leases lease-id)))
    (match lease
      lease-info (and (get active lease-info) 
                     (> (unwrap-panic (get end-block lease-info)) stacks-block-height))
      false)))
