(define-non-fungible-token carbon-credit uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-listing-not-found (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-credit-already-retired (err u104))
(define-constant err-invalid-verifier (err u105))
(define-constant err-already-verified (err u106))
(define-constant err-not-verified (err u107))
(define-constant err-invalid-amount (err u108))

(define-constant err-escrow-not-found (err u109))
(define-constant err-escrow-expired (err u110))
(define-constant err-escrow-not-expired (err u111))
(define-constant err-escrow-already-released (err u112))

(define-data-var escrow-id-nonce uint u1)

(define-data-var token-id-nonce uint u1)
(define-data-var platform-fee uint u250)

(define-map token-metadata uint 
  {
    project-name: (string-ascii 64),
    credit-type: (string-ascii 32),
    co2-amount: uint,
    location: (string-ascii 64),
    verification-date: uint,
    verifier: principal,
    retired: bool,
    retirement-date: (optional uint)
  })

(define-map credit-listings uint 
  {
    seller: principal,
    price: uint,
    active: bool
  })

(define-map verified-verifiers principal bool)

(define-map company-profiles principal 
  {
    name: (string-ascii 64),
    total-purchased: uint,
    total-retired: uint,
    verified: bool
  })

(define-map project-totals (string-ascii 64) uint)

(define-public (get-last-token-id)
  (ok (- (var-get token-id-nonce) u1)))

(define-read-only (get-token-uri (token-id uint))
  (ok none))

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? carbon-credit token-id)))

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-not-token-owner)
    (let ((token-info (unwrap! (map-get? token-metadata token-id) (err u404))))
      (asserts! (not (get retired token-info)) err-credit-already-retired)
      (nft-transfer? carbon-credit token-id sender recipient))))

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set verified-verifiers verifier true))))

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete verified-verifiers verifier))))

(define-read-only (is-verified-verifier (verifier principal))
  (default-to false (map-get? verified-verifiers verifier)))

(define-public (register-company (name (string-ascii 64)))
  (ok (map-set company-profiles tx-sender 
    {
      name: name,
      total-purchased: u0,
      total-retired: u0,
      verified: true
    })))

(define-public (mint-carbon-credit 
    (recipient principal)
    (project-name (string-ascii 64))
    (credit-type (string-ascii 32))
    (co2-amount uint)
    (location (string-ascii 64)))
  (let 
    (
      (token-id (var-get token-id-nonce))
      (current-block stacks-block-height)
    )
    (asserts! (is-verified-verifier tx-sender) err-invalid-verifier)
    (asserts! (> co2-amount u0) err-invalid-amount)
    (try! (nft-mint? carbon-credit token-id recipient))
    (map-set token-metadata token-id 
      {
        project-name: project-name,
        credit-type: credit-type,
        co2-amount: co2-amount,
        location: location,
        verification-date: current-block,
        verifier: tx-sender,
        retired: false,
        retirement-date: none
      })
    (map-set project-totals project-name 
      (+ (default-to u0 (map-get? project-totals project-name)) co2-amount))
    (var-set token-id-nonce (+ token-id u1))
    (ok token-id)))

(define-public (list-for-sale (token-id uint) (price uint))
  (let ((token-owner (unwrap! (nft-get-owner? carbon-credit token-id) (err u404))))
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (let ((token-info (unwrap! (map-get? token-metadata token-id) (err u404))))
      (asserts! (not (get retired token-info)) err-credit-already-retired)
      (asserts! (> price u0) err-invalid-amount)
      (ok (map-set credit-listings token-id 
        {
          seller: tx-sender,
          price: price,
          active: true
        })))))

(define-public (cancel-listing (token-id uint))
  (let ((listing (unwrap! (map-get? credit-listings token-id) err-listing-not-found)))
    (asserts! (is-eq tx-sender (get seller listing)) err-not-token-owner)
    (ok (map-set credit-listings token-id 
      (merge listing { active: false })))))

(define-public (purchase-credit (token-id uint))
  (let 
    (
      (listing (unwrap! (map-get? credit-listings token-id) err-listing-not-found))
      (token-owner (unwrap! (nft-get-owner? carbon-credit token-id) (err u404)))
      (token-info (unwrap! (map-get? token-metadata token-id) (err u404)))
      (sale-price (get price listing))
      (platform-fee-amount (/ (* sale-price (var-get platform-fee)) u10000))
      (seller-amount (- sale-price platform-fee-amount))
    )
    (asserts! (get active listing) err-listing-not-found)
    (asserts! (not (get retired token-info)) err-credit-already-retired)
    (asserts! (not (is-eq tx-sender token-owner)) err-not-token-owner)
    
    (try! (stx-transfer? sale-price tx-sender token-owner))
    (try! (nft-transfer? carbon-credit token-id token-owner tx-sender))
    
    (map-set credit-listings token-id 
      (merge listing { active: false }))
    
    (let ((buyer-profile (default-to 
      { name: "", total-purchased: u0, total-retired: u0, verified: false }
      (map-get? company-profiles tx-sender))))
      (map-set company-profiles tx-sender 
        (merge buyer-profile 
          { total-purchased: (+ (get total-purchased buyer-profile) (get co2-amount token-info)) })))
    
    (ok token-id)))

(define-public (retire-credit (token-id uint))
  (let 
    (
      (token-owner (unwrap! (nft-get-owner? carbon-credit token-id) (err u404)))
      (token-info (unwrap! (map-get? token-metadata token-id) (err u404)))
    )
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (asserts! (not (get retired token-info)) err-credit-already-retired)
    
    (map-set token-metadata token-id 
      (merge token-info 
        { 
          retired: true,
          retirement-date: (some stacks-block-height)
        }))
    
    (let ((company-profile (default-to 
      { name: "", total-purchased: u0, total-retired: u0, verified: false }
      (map-get? company-profiles tx-sender))))
      (map-set company-profiles tx-sender 
        (merge company-profile 
          { total-retired: (+ (get total-retired company-profile) (get co2-amount token-info)) })))
    
    (ok token-id)))

(define-public (batch-retire-credits (token-ids (list 50 uint)))
  (let ((results (map retire-credit token-ids)))
    (ok (len results))))

(define-read-only (get-token-metadata (token-id uint))
  (map-get? token-metadata token-id))

(define-read-only (get-credit-listing (token-id uint))
  (map-get? credit-listings token-id))

(define-read-only (get-company-profile (company principal))
  (map-get? company-profiles company))

(define-read-only (get-project-total (project-name (string-ascii 64)))
  (default-to u0 (map-get? project-totals project-name)))

(define-read-only (get-platform-fee)
  (var-get platform-fee))

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount)
    (ok (var-set platform-fee new-fee))))

(define-read-only (get-total-supply)
  (- (var-get token-id-nonce) u1))

(define-read-only (get-active-listings)
  (ok u0))

(define-read-only (calculate-carbon-footprint (company principal))
  (let ((profile (map-get? company-profiles company)))
    (match profile
      company-data 
        (if (>= (get total-retired company-data) (get total-purchased company-data))
          (ok u0)
          (ok (- (get total-purchased company-data) (get total-retired company-data))))
      (ok u0))))

(define-public (verify-credit (token-id uint))
  (let ((token-info (unwrap! (map-get? token-metadata token-id) (err u404))))
    (asserts! (is-verified-verifier tx-sender) err-invalid-verifier)
    (asserts! (not (get retired token-info)) err-credit-already-retired)
    (ok token-id)))

(define-read-only (get-credits-by-type (credit-type (string-ascii 32)))
  (ok u0))

(define-read-only (is-credit-retired (token-id uint))
  (let ((token-info (map-get? token-metadata token-id)))
    (match token-info
      info (ok (get retired info))
      (ok false))))


(define-map escrow-deposits uint
  {
    buyer: principal,
    seller: principal,
    token-id: uint,
    amount: uint,
    deposit-block: uint,
    expiry-block: uint,
    released: bool,
    refunded: bool
  })

(define-public (create-escrow-deposit (seller principal) (token-id uint) (amount uint) (duration-blocks uint))
  (let 
    (
      (escrow-id (var-get escrow-id-nonce))
      (current-block stacks-block-height)
      (expiry-block (+ current-block duration-blocks))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set escrow-deposits escrow-id
      {
        buyer: tx-sender,
        seller: seller,
        token-id: token-id,
        amount: amount,
        deposit-block: current-block,
        expiry-block: expiry-block,
        released: false,
        refunded: false
      })
    (var-set escrow-id-nonce (+ escrow-id u1))
    (ok escrow-id)))

(define-public (release-escrow (escrow-id uint))
  (let ((deposit (unwrap! (map-get? escrow-deposits escrow-id) err-escrow-not-found)))
    (asserts! (is-eq tx-sender (get seller deposit)) err-not-token-owner)
    (asserts! (not (get released deposit)) err-escrow-already-released)
    (asserts! (not (get refunded deposit)) err-escrow-already-released)
    (asserts! (<= stacks-block-height (get expiry-block deposit)) err-escrow-expired)
    (try! (as-contract (stx-transfer? (get amount deposit) tx-sender (get seller deposit))))
    (map-set escrow-deposits escrow-id (merge deposit { released: true }))
    (ok true)))

(define-public (refund-escrow (escrow-id uint))
  (let ((deposit (unwrap! (map-get? escrow-deposits escrow-id) err-escrow-not-found)))
    (asserts! (is-eq tx-sender (get buyer deposit)) err-not-token-owner)
    (asserts! (not (get released deposit)) err-escrow-already-released)
    (asserts! (not (get refunded deposit)) err-escrow-already-released)
    (asserts! (> stacks-block-height (get expiry-block deposit)) err-escrow-not-expired)
    (try! (as-contract (stx-transfer? (get amount deposit) tx-sender (get buyer deposit))))
    (map-set escrow-deposits escrow-id (merge deposit { refunded: true }))
    (ok true)))

(define-public (complete-escrow-purchase (escrow-id uint))
  (let ((deposit (unwrap! (map-get? escrow-deposits escrow-id) err-escrow-not-found)))
    (asserts! (is-eq tx-sender (get seller deposit)) err-not-token-owner)
    (asserts! (not (get released deposit)) err-escrow-already-released)
    (asserts! (not (get refunded deposit)) err-escrow-already-released)
    (asserts! (<= stacks-block-height (get expiry-block deposit)) err-escrow-expired)
    (try! (nft-transfer? carbon-credit (get token-id deposit) tx-sender (get buyer deposit)))
    (try! (as-contract (stx-transfer? (get amount deposit) tx-sender (get seller deposit))))
    (map-set escrow-deposits escrow-id (merge deposit { released: true }))
    (ok true)))

(define-read-only (get-escrow-deposit (escrow-id uint))
  (map-get? escrow-deposits escrow-id))

(define-read-only (get-escrow-status (escrow-id uint))
  (let ((deposit (map-get? escrow-deposits escrow-id)))
    (match deposit
      info (ok {
        active: (and (not (get released info)) (not (get refunded info))),
        expired: (> stacks-block-height (get expiry-block info)),
        blocks-remaining: (if (> (get expiry-block info) stacks-block-height)
                           (- (get expiry-block info) stacks-block-height)
                           u0)
      })
      (err u404))))


(define-map credit-purchase-history 
  { owner: principal, token-id: uint }
  {
    purchase-price: uint,
    purchase-block: uint,
    current-market-price: uint,
    last-price-update: uint
  })

(define-map portfolio-snapshots principal
  {
    total-credits: uint,
    total-value: uint,
    snapshot-block: uint,
    avg-purchase-price: uint
  })

(define-public (record-credit-purchase (token-id uint) (purchase-price uint))
  (let ((token-owner (unwrap! (nft-get-owner? carbon-credit token-id) (err u404))))
    (asserts! (is-eq tx-sender token-owner) err-not-token-owner)
    (ok (map-set credit-purchase-history 
      { owner: tx-sender, token-id: token-id }
      {
        purchase-price: purchase-price,
        purchase-block: stacks-block-height,
        current-market-price: purchase-price,
        last-price-update: stacks-block-height
      }))))

(define-public (update-market-price (token-id uint) (new-price uint))
  (let ((token-info (unwrap! (map-get? token-metadata token-id) (err u404))))
    (asserts! (is-verified-verifier tx-sender) err-invalid-verifier)
    (asserts! (> new-price u0) err-invalid-amount)
    (let ((token-owner (unwrap! (nft-get-owner? carbon-credit token-id) (err u404))))
      (let ((existing-record (map-get? credit-purchase-history { owner: token-owner, token-id: token-id })))
        (match existing-record
          record (begin
            (map-set credit-purchase-history 
              { owner: token-owner, token-id: token-id }
              (merge record { current-market-price: new-price, last-price-update: stacks-block-height }))
            (ok true))
          (ok false))))))

(define-public (create-portfolio-snapshot)
  (let ((owned-credits (get-company-owned-credits tx-sender)))
    (begin
      (map-set portfolio-snapshots tx-sender
        {
          total-credits: (get total-credits owned-credits),
          total-value: (get total-value owned-credits),
          snapshot-block: stacks-block-height,
          avg-purchase-price: (if (> (get total-credits owned-credits) u0)
            (/ (get total-value owned-credits) (get total-credits owned-credits))
            u0)
        })
      (ok true))))

(define-read-only (get-company-owned-credits (company principal))
  (let ((company-profile (map-get? company-profiles company)))
    (match company-profile
      profile (let ((portfolio-result (calculate-portfolio-value company)))
        {
          total-credits: (get total-purchased profile),
          total-value: (get total-value portfolio-result),
          retired-credits: (get total-retired profile)
        })
      { total-credits: u0, total-value: u0, retired-credits: u0 })))

(define-read-only (calculate-portfolio-value (owner principal))
  (fold portfolio-value-accumulator (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
    { owner: owner, total-value: u0 }))

(define-read-only (portfolio-value-accumulator (token-id uint) (acc { owner: principal, total-value: uint }))
  (let ((token-owner-opt (nft-get-owner? carbon-credit token-id)))
    (match token-owner-opt
      token-owner 
        (if (is-eq token-owner (get owner acc))
          (let ((purchase-record (map-get? credit-purchase-history { owner: token-owner, token-id: token-id })))
            (match purchase-record
              record { owner: (get owner acc), total-value: (+ (get total-value acc) (get current-market-price record)) }
              acc))
          acc)
      acc)))

(define-read-only (get-credit-performance (token-id uint))
  (let ((token-owner (nft-get-owner? carbon-credit token-id)))
    (match token-owner
      owner (let ((purchase-record (map-get? credit-purchase-history { owner: owner, token-id: token-id })))
        (match purchase-record
          record (ok {
            purchase-price: (get purchase-price record),
            current-price: (get current-market-price record),
            performance: (if (> (get current-market-price record) (get purchase-price record))
              (/ (* (- (get current-market-price record) (get purchase-price record)) u10000) (get purchase-price record))
              u0),
            blocks-held: (- stacks-block-height (get purchase-block record))
          })
          (err u404)))
      (err u404))))

(define-read-only (get-portfolio-snapshot (company principal))
  (map-get? portfolio-snapshots company))
