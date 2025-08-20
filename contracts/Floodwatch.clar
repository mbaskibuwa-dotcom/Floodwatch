;; title: Floodwatch
;; version: 1.0.0
;; summary: Community-driven drainage inspection tracker with reward tokens
;; description: Smart contract for tracking drainage inspections, community reporting, and distributing reward tokens

(define-fungible-token flood-token)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))

(define-data-var next-inspection-id uint u1)
(define-data-var total-reward-pool uint u0)
(define-data-var inspection-reward uint u100)
(define-data-var verification-reward uint u50)

(define-map inspections 
  { inspection-id: uint }
  {
    inspector: principal,
    location: (string-ascii 100),
    status: (string-ascii 20),
    severity: uint,
    description: (string-ascii 500),
    timestamp: uint,
    verified: bool,
    verifier: (optional principal),
    verification-timestamp: (optional uint)
  }
)

(define-map inspector-stats
  { inspector: principal }
  {
    total-inspections: uint,
    verified-inspections: uint,
    reputation-score: uint,
    total-earned: uint
  }
)

(define-map location-history
  { location: (string-ascii 100) }
  {
    total-reports: uint,
    last-inspection: uint,
    average-severity: uint
  }
)

(define-map verifier-privileges
  { verifier: principal }
  { is-authorized: bool }
)

(define-public (mint-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-mint? flood-token amount recipient))
    (var-set total-reward-pool (+ (var-get total-reward-pool) amount))
    (ok amount)
  )
)

(define-public (submit-inspection 
  (location (string-ascii 100))
  (status (string-ascii 20))
  (severity uint)
  (description (string-ascii 500))
)
  (let
    (
      (inspection-id (var-get next-inspection-id))
      (current-block stacks-block-height)
    )
    (asserts! (> severity u0) ERR_INVALID_AMOUNT)
    (asserts! (<= severity u10) ERR_INVALID_AMOUNT)
    
    (map-set inspections
      { inspection-id: inspection-id }
      {
        inspector: tx-sender,
        location: location,
        status: status,
        severity: severity,
        description: description,
        timestamp: current-block,
        verified: false,
        verifier: none,
        verification-timestamp: none
      }
    )
    
    (update-inspector-stats tx-sender)
    (update-location-history location severity)
    
    (var-set next-inspection-id (+ inspection-id u1))
    
    (try! (ft-mint? flood-token (var-get inspection-reward) tx-sender))
    
    (update-inspector-earnings tx-sender (var-get inspection-reward))
    
    (ok inspection-id)
  )
)

(define-public (verify-inspection (inspection-id uint))
  (let
    (
      (inspection-data (unwrap! (map-get? inspections { inspection-id: inspection-id }) ERR_NOT_FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized-verifier tx-sender) ERR_UNAUTHORIZED)
    (asserts! (not (get verified inspection-data)) ERR_ALREADY_EXISTS)
    (asserts! (not (is-eq tx-sender (get inspector inspection-data))) ERR_UNAUTHORIZED)
    
    (map-set inspections
      { inspection-id: inspection-id }
      (merge inspection-data {
        verified: true,
        verifier: (some tx-sender),
        verification-timestamp: (some current-block)
      })
    )
    
    (let ((inspector (get inspector inspection-data)))
      (update-verified-count inspector)
      (update-inspector-earnings inspector (var-get verification-reward))
      (try! (ft-mint? flood-token (var-get verification-reward) inspector))
    )
    
    (ok true)
  )
)

(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set verifier-privileges { verifier: verifier } { is-authorized: true })
    (ok true)
  )
)

(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set verifier-privileges { verifier: verifier } { is-authorized: false })
    (ok true)
  )
)

(define-public (transfer-tokens (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-transfer? flood-token amount tx-sender recipient))
    (ok amount)
  )
)

(define-public (update-reward-amounts (inspection-amount uint) (verification-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> inspection-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> verification-amount u0) ERR_INVALID_AMOUNT)
    (var-set inspection-reward inspection-amount)
    (var-set verification-reward verification-amount)
    (ok true)
  )
)

(define-read-only (get-inspection (inspection-id uint))
  (map-get? inspections { inspection-id: inspection-id })
)

(define-read-only (get-inspector-stats (inspector principal))
  (default-to
    { total-inspections: u0, verified-inspections: u0, reputation-score: u0, total-earned: u0 }
    (map-get? inspector-stats { inspector: inspector })
  )
)

(define-read-only (get-location-stats (location (string-ascii 100)))
  (default-to
    { total-reports: u0, last-inspection: u0, average-severity: u0 }
    (map-get? location-history { location: location })
  )
)

(define-read-only (get-token-balance (account principal))
  (ft-get-balance flood-token account)
)

(define-read-only (get-total-supply)
  (ft-get-supply flood-token)
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (get is-authorized (map-get? verifier-privileges { verifier: verifier })))
)

(define-read-only (get-reward-amounts)
  {
    inspection-reward: (var-get inspection-reward),
    verification-reward: (var-get verification-reward)
  }
)

(define-read-only (get-recent-inspections (limit uint))
  (let
    (
      (current-id (var-get next-inspection-id))
      (start-id (if (> current-id limit) (- current-id limit) u1))
    )
    (if (>= start-id current-id)
      (list)
      (map get-inspection-summary (unwrap-panic (as-max-len? (list start-id (+ start-id u1) (+ start-id u2) (+ start-id u3) (+ start-id u4)) u5)))
    )
  )
)

(define-private (update-inspector-stats (inspector principal))
  (let
    (
      (current-stats (get-inspector-stats inspector))
      (new-total (+ (get total-inspections current-stats) u1))
      (new-reputation (calculate-reputation new-total (get verified-inspections current-stats)))
    )
    (map-set inspector-stats
      { inspector: inspector }
      (merge current-stats {
        total-inspections: new-total,
        reputation-score: new-reputation
      })
    )
  )
)

(define-private (update-verified-count (inspector principal))
  (let
    (
      (current-stats (get-inspector-stats inspector))
      (new-verified (+ (get verified-inspections current-stats) u1))
      (new-reputation (calculate-reputation (get total-inspections current-stats) new-verified))
    )
    (map-set inspector-stats
      { inspector: inspector }
      (merge current-stats {
        verified-inspections: new-verified,
        reputation-score: new-reputation
      })
    )
  )
)

(define-private (update-inspector-earnings (inspector principal) (amount uint))
  (let
    (
      (current-stats (get-inspector-stats inspector))
      (new-earned (+ (get total-earned current-stats) amount))
    )
    (map-set inspector-stats
      { inspector: inspector }
      (merge current-stats { total-earned: new-earned })
    )
  )
)

(define-private (update-location-history (location (string-ascii 100)) (severity uint))
  (let
    (
      (current-history (get-location-stats location))
      (new-total (+ (get total-reports current-history) u1))
      (current-avg (get average-severity current-history))
      (new-avg (/ (+ (* current-avg (- new-total u1)) severity) new-total))
    )
    (map-set location-history
      { location: location }
      {
        total-reports: new-total,
        last-inspection: stacks-block-height,
        average-severity: new-avg
      }
    )
  )
)

(define-private (calculate-reputation (total uint) (verified uint))
  (if (is-eq total u0)
    u0
    (/ (* verified u100) total)
  )
)



(define-private (get-inspection-summary (inspection-id uint))
  (match (map-get? inspections { inspection-id: inspection-id })
    inspection-data {
      inspection-id: inspection-id,
      inspector: (get inspector inspection-data),
      location: (get location inspection-data),
      status: (get status inspection-data),
      severity: (get severity inspection-data),
      timestamp: (get timestamp inspection-data),
      verified: (get verified inspection-data)
    }
    {
      inspection-id: inspection-id,
      inspector: 'SP000000000000000000002Q6VF78,
      location: "unknown",
      status: "unknown",
      severity: u0,
      timestamp: u0,
      verified: false
    }
  )
)
