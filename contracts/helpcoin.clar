;; HelpCoin - Crisis Relief Token System
;; A decentralized micro-donation coordination platform for humanitarian crises

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-EXPIRED (err u102))
(define-constant ERR-CAMPAIGN-CLOSED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-WITHDRAWAL-LIMIT-EXCEEDED (err u106))
(define-constant ERR-NOT-COORDINATOR (err u107))
(define-constant ERR-ALREADY-COORDINATOR (err u108))
(define-constant ERR-CAMPAIGN-ACTIVE (err u109))
(define-constant ERR-INVALID-DEADLINE (err u110))
(define-constant ERR-CONTRACT-PAUSED (err u111))
(define-constant ERR-INVALID-GOAL (err u112))
(define-constant ERR-SELF-REMOVAL (err u113))

;; Withdrawal limit per transaction (10,000 STX)
(define-constant MAX-WITHDRAWAL-AMOUNT u10000000000)

;; Minimum donation amount (0.1 STX)
(define-constant MIN-DONATION-AMOUNT u100000)

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var emergency-pause bool false)

;; Data Maps

;; Campaign structure
(define-map campaigns
  { campaign-id: uint }
  {
    coordinator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    goal-amount: uint,
    deadline: uint,
    total-raised: uint,
    total-withdrawn: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Track donations per campaign per donor
(define-map donations
  { campaign-id: uint, donor: principal }
  { amount: uint }
)

;; Track authorized coordinators
(define-map coordinators
  { coordinator: principal }
  { authorized: bool, campaigns-created: uint }
)

;; Track total donations per campaign (aggregate)
(define-map campaign-totals
  { campaign-id: uint }
  { total-donors: uint, total-amount: uint }
)

;; Private Functions

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if address is authorized coordinator
(define-private (is-authorized-coordinator (address principal))
  (default-to false (get authorized (map-get? coordinators { coordinator: address })))
)

;; Check if campaign exists
(define-private (campaign-exists (campaign-id uint))
  (is-some (map-get? campaigns { campaign-id: campaign-id }))
)

;; Check if campaign is active and not expired
(define-private (is-campaign-active (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (and
        (get is-active campaign)
        (< burn-block-height (get deadline campaign))
      )
    false
  )
)

;; Get campaign or return error
(define-private (get-campaign-or-fail (campaign-id uint))
  (ok (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
)

;; Public Functions

;; Initialize contract owner as first coordinator
(map-set coordinators
  { coordinator: CONTRACT-OWNER }
  { authorized: true, campaigns-created: u0 }
)

;; Create a new relief campaign
(define-public (create-campaign
  (title (string-ascii 100))
  (description (string-utf8 500))
  (goal-amount uint)
  (duration-blocks uint)
)
  (let
    (
      (campaign-id (+ (var-get campaign-counter) u1))
      (deadline (+ burn-block-height duration-blocks))
      (coordinator-data (unwrap! (map-get? coordinators { coordinator: tx-sender }) ERR-NOT-COORDINATOR))
    )
    ;; Check if contract is paused
    (asserts! (not (var-get emergency-pause)) ERR-CONTRACT-PAUSED)
    
    ;; Check if caller is authorized coordinator
    (asserts! (get authorized coordinator-data) ERR-NOT-AUTHORIZED)
    
    ;; Validate inputs
    (asserts! (> goal-amount u0) ERR-INVALID-GOAL)
    (asserts! (> duration-blocks u0) ERR-INVALID-DEADLINE)
    
    ;; Create campaign
    (map-set campaigns
      { campaign-id: campaign-id }
      {
        coordinator: tx-sender,
        title: title,
        description: description,
        goal-amount: goal-amount,
        deadline: deadline,
        total-raised: u0,
        total-withdrawn: u0,
        is-active: true,
        created-at: burn-block-height
      }
    )
    
    ;; Initialize campaign totals
    (map-set campaign-totals
      { campaign-id: campaign-id }
      { total-donors: u0, total-amount: u0 }
    )
    
    ;; Update coordinator stats
    (map-set coordinators
      { coordinator: tx-sender }
      {
        authorized: true,
        campaigns-created: (+ (get campaigns-created coordinator-data) u1)
      }
    )
    
    ;; Increment counter
    (var-set campaign-counter campaign-id)
    
    (ok campaign-id)
  )
)

;; Donate to a campaign
(define-public (donate-to-campaign (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
      (current-donation (default-to { amount: u0 } (map-get? donations { campaign-id: campaign-id, donor: tx-sender })))
      (campaign-total (unwrap! (map-get? campaign-totals { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
    )
    ;; Check if contract is paused
    (asserts! (not (var-get emergency-pause)) ERR-CONTRACT-PAUSED)
    
    ;; Check if campaign is active
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    (asserts! (< burn-block-height (get deadline campaign)) ERR-CAMPAIGN-EXPIRED)
    
    ;; Validate amount
    (asserts! (>= amount MIN-DONATION-AMOUNT) ERR-INVALID-AMOUNT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update donation record
    (map-set donations
      { campaign-id: campaign-id, donor: tx-sender }
      { amount: (+ (get amount current-donation) amount) }
    )
    
    ;; Update campaign totals
    (map-set campaign-totals
      { campaign-id: campaign-id }
      {
        total-donors: (if (is-eq (get amount current-donation) u0)
                        (+ (get total-donors campaign-total) u1)
                        (get total-donors campaign-total)),
        total-amount: (+ (get total-amount campaign-total) amount)
      }
    )
    
    ;; Update campaign raised amount
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { total-raised: (+ (get total-raised campaign) amount) })
    )
    
    (ok true)
  )
)

;; Withdraw funds from campaign
(define-public (withdraw-funds (campaign-id uint) (amount uint) (recipient principal))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
      (available-funds (- (get total-raised campaign) (get total-withdrawn campaign)))
    )
    ;; Check if contract is paused
    (asserts! (not (var-get emergency-pause)) ERR-CONTRACT-PAUSED)
    
    ;; Check if caller is campaign coordinator
    (asserts! (is-eq tx-sender (get coordinator campaign)) ERR-NOT-AUTHORIZED)
    
    ;; Check if campaign is still active
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    
    ;; Validate amount
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount MAX-WITHDRAWAL-AMOUNT) ERR-WITHDRAWAL-LIMIT-EXCEEDED)
    (asserts! (<= amount available-funds) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer STX from contract to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update campaign withdrawn amount
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { total-withdrawn: (+ (get total-withdrawn campaign) amount) })
    )
    
    (ok true)
  )
)

;; Close a campaign
(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
    )
    ;; Check if caller is campaign coordinator or contract owner
    (asserts! (or
      (is-eq tx-sender (get coordinator campaign))
      (is-contract-owner)
    ) ERR-NOT-AUTHORIZED)
    
    ;; Check if campaign is active
    (asserts! (get is-active campaign) ERR-CAMPAIGN-CLOSED)
    
    ;; Close campaign
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { is-active: false })
    )
    
    (ok true)
  )
)

;; Add a new coordinator
(define-public (add-coordinator (new-coordinator principal))
  (begin
    ;; Only contract owner can add coordinators
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    
    ;; Check if already a coordinator
    (asserts! (not (is-authorized-coordinator new-coordinator)) ERR-ALREADY-COORDINATOR)
    
    ;; Add coordinator
    (map-set coordinators
      { coordinator: new-coordinator }
      { authorized: true, campaigns-created: u0 }
    )
    
    (ok true)
  )
)

;; Remove a coordinator
(define-public (remove-coordinator (coordinator-address principal))
  (begin
    ;; Only contract owner can remove coordinators
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    
    ;; Cannot remove contract owner
    (asserts! (not (is-eq coordinator-address CONTRACT-OWNER)) ERR-SELF-REMOVAL)
    
    ;; Check if coordinator exists
    (asserts! (is-authorized-coordinator coordinator-address) ERR-NOT-COORDINATOR)
    
    ;; Remove coordinator authorization
    (map-set coordinators
      { coordinator: coordinator-address }
      { authorized: false, campaigns-created: u0 }
    )
    
    (ok true)
  )
)

;; Toggle emergency pause
(define-public (toggle-emergency-pause)
  (begin
    ;; Only contract owner can toggle pause
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    
    ;; Toggle pause state
    (var-set emergency-pause (not (var-get emergency-pause)))
    
    (ok (var-get emergency-pause))
  )
)

;; Read-Only Functions

;; Get campaign information
(define-read-only (get-campaign-info (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

;; Get donation amount for a specific donor
(define-read-only (get-donation-amount (campaign-id uint) (donor principal))
  (default-to u0 (get amount (map-get? donations { campaign-id: campaign-id, donor: donor })))
)

;; Get total donations for a campaign
(define-read-only (get-total-donations (campaign-id uint))
  (map-get? campaign-totals { campaign-id: campaign-id })
)

;; Check if address is coordinator
(define-read-only (is-coordinator (address principal))
  (is-authorized-coordinator address)
)

;; Get coordinator info
(define-read-only (get-coordinator-info (address principal))
  (map-get? coordinators { coordinator: address })
)

;; Get current campaign counter
(define-read-only (get-campaign-counter)
  (var-get campaign-counter)
)

;; Get emergency pause status
(define-read-only (get-emergency-pause-status)
  (var-get emergency-pause)
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Get available funds for a campaign
(define-read-only (get-available-funds (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (ok (- (get total-raised campaign) (get total-withdrawn campaign)))
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Check if campaign has reached goal
(define-read-only (has-reached-goal (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (ok (>= (get total-raised campaign) (get goal-amount campaign)))
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Get campaign progress percentage (multiplied by 100 for precision)
(define-read-only (get-campaign-progress (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (if (> (get goal-amount campaign) u0)
        (ok (/ (* (get total-raised campaign) u10000) (get goal-amount campaign)))
        (ok u0)
      )
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Check if campaign is expired
(define-read-only (is-campaign-expired (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (ok (>= burn-block-height (get deadline campaign)))
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Get blocks remaining until deadline
(define-read-only (get-blocks-until-deadline (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign
      (if (< burn-block-height (get deadline campaign))
        (ok (- (get deadline campaign) burn-block-height))
        (ok u0)
      )
    ERR-CAMPAIGN-NOT-FOUND
  )
)

