(define-constant err-not-authorized (err u400))
(define-constant err-verification-not-found (err u401))
(define-constant err-invalid-parameters (err u402))
(define-constant err-duplicate-verification (err u403))
(define-constant err-audit-locked (err u404))

(define-data-var verification-id-nonce uint u1)

(define-map auditor-registry principal
  {
    organization: (string-ascii 64),
    accreditation-level: uint,
    active: bool,
    registration-block: uint
  })

(define-map verification-records uint
  {
    token-id: uint,
    auditor: principal,
    verification-status: (string-ascii 32),
    methodology: (string-ascii 64),
    verification-block: uint,
    expiry-block: uint,
    findings: (string-ascii 128),
    locked: bool
  })

(define-map credit-verification-index uint (list 20 uint))

(define-map cross-platform-registry
  { token-id: uint, external-id: (string-ascii 64) }
  {
    platform-name: (string-ascii 32),
    registry-url: (string-ascii 128),
    registration-block: uint,
    verified: bool
  })

(define-public (register-auditor (auditor principal) (organization (string-ascii 64)) (level uint))
  (begin
    (asserts! (and (> level u0) (<= level u5)) err-invalid-parameters)
    (ok (map-set auditor-registry auditor
      {
        organization: organization,
        accreditation-level: level,
        active: true,
        registration-block: stacks-block-height
      }))))

(define-public (submit-verification 
    (token-id uint) 
    (status (string-ascii 32)) 
    (methodology (string-ascii 64))
    (duration-blocks uint)
    (findings (string-ascii 128)))
  (let
    (
      (verification-id (var-get verification-id-nonce))
      (auditor-info (unwrap! (map-get? auditor-registry tx-sender) err-not-authorized))
      (existing-verifications (default-to (list) (map-get? credit-verification-index token-id)))
    )
    (asserts! (get active auditor-info) err-not-authorized)
    (asserts! (> duration-blocks u0) err-invalid-parameters)
    (map-set verification-records verification-id
      {
        token-id: token-id,
        auditor: tx-sender,
        verification-status: status,
        methodology: methodology,
        verification-block: stacks-block-height,
        expiry-block: (+ stacks-block-height duration-blocks),
        findings: findings,
        locked: false
      })
    (map-set credit-verification-index token-id
      (unwrap-panic (as-max-len? (append existing-verifications verification-id) u20)))
    (var-set verification-id-nonce (+ verification-id u1))
    (ok verification-id)))

(define-public (lock-audit-record (verification-id uint))
  (let ((record (unwrap! (map-get? verification-records verification-id) err-verification-not-found)))
    (asserts! (is-eq tx-sender (get auditor record)) err-not-authorized)
    (asserts! (not (get locked record)) err-audit-locked)
    (ok (map-set verification-records verification-id (merge record { locked: true })))))

(define-public (register-external-platform 
    (token-id uint) 
    (external-id (string-ascii 64))
    (platform-name (string-ascii 32))
    (registry-url (string-ascii 128)))
  (let ((token-metadata (contract-call? .Carbon-Credit-NFT-Platform get-token-metadata token-id)))
    (asserts! (is-some token-metadata) err-invalid-parameters)
    (ok (map-set cross-platform-registry 
      { token-id: token-id, external-id: external-id }
      {
        platform-name: platform-name,
        registry-url: registry-url,
        registration-block: stacks-block-height,
        verified: false
      }))))

(define-read-only (get-verification-history (token-id uint))
  (map-get? credit-verification-index token-id))

(define-read-only (get-verification-record (verification-id uint))
  (map-get? verification-records verification-id))

(define-read-only (get-auditor-details (auditor principal))
  (map-get? auditor-registry auditor))

(define-read-only (get-external-registration (token-id uint) (external-id (string-ascii 64)))
  (map-get? cross-platform-registry { token-id: token-id, external-id: external-id }))

(define-read-only (is-verification-valid (verification-id uint))
  (let ((record (map-get? verification-records verification-id)))
    (match record
      info (and (< stacks-block-height (get expiry-block info)) (get locked info))
      false)))
