(define-constant err-not-owner (err u300))
(define-constant err-already-staked (err u301))
(define-constant err-stake-not-found (err u302))
(define-constant err-stake-locked (err u303))
(define-constant err-invalid-tier (err u304))
(define-constant err-credit-retired (err u305))
(define-constant err-invalid-token (err u306))

(define-data-var stake-id-nonce uint u1)
(define-data-var reward-pool-balance uint u1000000)

(define-map credit-stakes uint
  {
    staker: principal,
    token-id: uint,
    stake-amount: uint,
    stake-tier: uint,
    start-block: uint,
    unlock-block: uint,
    reward-multiplier: uint,
    claimed: bool
  })

(define-map staker-positions principal (list 50 uint))

(define-map tier-config uint
  {
    duration-blocks: uint,
    reward-multiplier: uint,
    min-stake: uint
  })

(define-private (initialize-tiers)
  (begin
    (map-set tier-config u1 { duration-blocks: u4320, reward-multiplier: u110, min-stake: u100 })
    (map-set tier-config u2 { duration-blocks: u12960, reward-multiplier: u130, min-stake: u100 })
    (map-set tier-config u3 { duration-blocks: u25920, reward-multiplier: u160, min-stake: u100 })
    true))

(define-public (stake-credit (token-id uint) (tier uint))
  (let
    (
      (stake-id (var-get stake-id-nonce))
      (tier-info (unwrap! (map-get? tier-config tier) err-invalid-tier))
      (token-owner-result (contract-call? .Carbon-Credit-NFT-Platform get-owner token-id))
      (token-metadata (contract-call? .Carbon-Credit-NFT-Platform get-token-metadata token-id))
    )
    (asserts! (is-ok token-owner-result) err-invalid-token)
    (let ((owner-opt (unwrap-panic token-owner-result)))
      (asserts! (is-some owner-opt) err-invalid-token)
      (asserts! (is-eq tx-sender (unwrap-panic owner-opt)) err-not-owner))
    (asserts! (is-some token-metadata) err-invalid-token)
    (let ((metadata (unwrap-panic token-metadata)))
      (asserts! (not (get retired metadata)) err-credit-retired))
    (map-set credit-stakes stake-id
      {
        staker: tx-sender,
        token-id: token-id,
        stake-amount: u1,
        stake-tier: tier,
        start-block: stacks-block-height,
        unlock-block: (+ stacks-block-height (get duration-blocks tier-info)),
        reward-multiplier: (get reward-multiplier tier-info),
        claimed: false
      })
    (var-set stake-id-nonce (+ stake-id u1))
    (ok stake-id)))

(define-public (unstake-credit (stake-id uint))
  (let ((stake (unwrap! (map-get? credit-stakes stake-id) err-stake-not-found)))
    (asserts! (is-eq tx-sender (get staker stake)) err-not-owner)
    (asserts! (>= stacks-block-height (get unlock-block stake)) err-stake-locked)
    (asserts! (not (get claimed stake)) err-already-staked)
    (map-set credit-stakes stake-id (merge stake { claimed: true }))
    (ok (get token-id stake))))

(define-public (calculate-rewards (stake-id uint))
  (let ((stake (unwrap! (map-get? credit-stakes stake-id) err-stake-not-found)))
    (let
      (
        (blocks-staked (- stacks-block-height (get start-block stake)))
        (base-reward u100)
        (multiplied-reward (/ (* base-reward (get reward-multiplier stake)) u100))
      )
      (ok multiplied-reward))))

(define-read-only (get-stake-info (stake-id uint))
  (map-get? credit-stakes stake-id))

(define-read-only (get-tier-details (tier uint))
  (map-get? tier-config tier))

(define-read-only (is-stake-unlocked (stake-id uint))
  (let ((stake (map-get? credit-stakes stake-id)))
    (match stake
      stake-info (>= stacks-block-height (get unlock-block stake-info))
      false)))

