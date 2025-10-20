;; Charity Donations Contract
;; A transparent charity donation platform with milestone tracking

;; Error constants
(define-constant ERR-CHARITY-NOT-FOUND (err u1700))
(define-constant ERR-NOT-AUTHORIZED (err u1701))
(define-constant ERR-INSUFFICIENT-FUNDS (err u1702))
(define-constant ERR-CAMPAIGN-ENDED (err u1703))
(define-constant ERR-INVALID-AMOUNT (err u1704))
(define-constant ERR-MILESTONE-NOT-FOUND (err u1705))
(define-constant ERR-ALREADY-VERIFIED (err u1706))
(define-constant ERR-FUNDS_LOCKED (err u1707))

;; Constants
(define-constant CHARITY-ACTIVE u0)
(define-constant CHARITY-PAUSED u1)
(define-constant CHARITY-COMPLETED u2)
(define-constant CHARITY-SUSPENDED u3)

(define-constant MILESTONE-PENDING u0)
(define-constant MILESTONE-VERIFIED u1)
(define-constant MILESTONE-DISPUTED u2)

;; Data variables
(define-data-var campaign-counter uint u0)
(define-data-var platform-admin principal tx-sender)
(define-data-var service-fee uint u250) ;; 2.5% platform fee

;; Data maps
(define-map charity-campaigns
  { campaign-id: uint }
  {
    campaign-name: (string-utf8 100),
    campaign-description: (string-utf8 500),
    campaign-category: (string-utf8 50),
    campaign-organizer: principal,
    funding-goal: uint,
    current-raised: uint,
    deadline-block: uint,
    campaign-status: uint,
    registration-block: uint,
    is-verified: bool
  }
)

(define-map contributor-records
  { campaign-id: uint, contributor: principal }
  {
    amount-contributed: uint,
    contribution-count: uint,
    latest-contribution: uint,
    is-anonymous: bool
  }
)

(define-map contribution-log
  { campaign-id: uint, contribution-id: uint }
  {
    contributor: principal,
    contribution-amount: uint,
    contribution-timestamp: uint,
    contributor-message: (optional (string-utf8 200))
  }
)

(define-map campaign-goals
  { campaign-id: uint, goal-id: uint }
  {
    goal-description: (string-utf8 200),
    goal-target: uint,
    amount-needed: uint,
    goal-status: uint,
    proof-documentation: (optional (string-utf8 300)),
    verification-block: uint
  }
)

(define-map goal-approvals
  { campaign-id: uint, goal-id: uint, voter-address: principal }
  { vote-approved: bool, vote-timestamp: uint }
)

(define-map fund-disbursements
  { campaign-id: uint }
  { amount-disbursed: uint, latest-disbursement: uint }
)

(define-map contribution-counters
  { campaign-id: uint }
  { counter-value: uint }
)

;; Register a new charity
(define-public (register-charity
  (campaign-name (string-utf8 100))
  (campaign-description (string-utf8 500))
  (campaign-category (string-utf8 50))
  (funding-goal uint)
  (campaign-duration uint)
)
  (let
    (
      (campaign-id (+ (var-get campaign-counter) u1))
      (deadline-block (+ block-height campaign-duration))
    )
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)
    (asserts! (> campaign-duration u144) ERR-INVALID-AMOUNT) ;; Minimum 1 day
    
    (map-set charity-campaigns
      { campaign-id: campaign-id }
      {
        campaign-name: campaign-name,
        campaign-description: campaign-description,
        campaign-category: campaign-category,
        campaign-organizer: tx-sender,
        funding-goal: funding-goal,
        current-raised: u0,
        deadline-block: deadline-block,
        campaign-status: CHARITY-ACTIVE,
        registration-block: block-height,
        is-verified: false
      }
    )
    
    (map-set fund-disbursements
      { campaign-id: campaign-id }
      { amount-disbursed: u0, latest-disbursement: u0 }
    )
    
    (map-set contribution-counters
      { campaign-id: campaign-id }
      { counter-value: u0 }
    )
    
    (var-set campaign-counter campaign-id)
    (ok campaign-id)
  )
)

;; Make a donation
(define-public (donate 
  (campaign-id uint) 
  (contribution-amount uint) 
  (is-anonymous bool)
  (contributor-message (optional (string-utf8 200)))
)
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
      (prior-contribution (default-to 
        { amount-contributed: u0, contribution-count: u0, latest-contribution: u0, is-anonymous: false }
        (map-get? contributor-records { campaign-id: campaign-id, contributor: tx-sender })))
      (counter-info (unwrap! (map-get? contribution-counters { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
      (next-contribution-id (+ (get counter-value counter-info) u1))
    )
    (asserts! (> contribution-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get campaign-status campaign-info) CHARITY-ACTIVE) ERR-CAMPAIGN-ENDED)
    (asserts! (<= block-height (get deadline-block campaign-info)) ERR-CAMPAIGN-ENDED)
    (asserts! (>= (stx-get-balance tx-sender) contribution-amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer donation to contract
    (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))
    
    ;; Update charity raised amount
    (map-set charity-campaigns
      { campaign-id: campaign-id }
      (merge campaign-info { current-raised: (+ (get current-raised campaign-info) contribution-amount) })
    )
    
    ;; Update donor's donation record
    (map-set contributor-records
      { campaign-id: campaign-id, contributor: tx-sender }
      {
        amount-contributed: (+ (get amount-contributed prior-contribution) contribution-amount),
        contribution-count: (+ (get contribution-count prior-contribution) u1),
        latest-contribution: block-height,
        is-anonymous: is-anonymous
      }
    )
    
    ;; Record donation history
    (map-set contribution-log
      { campaign-id: campaign-id, contribution-id: next-contribution-id }
      {
        contributor: tx-sender,
        contribution-amount: contribution-amount,
        contribution-timestamp: block-height,
        contributor-message: contributor-message
      }
    )
    
    ;; Update donation counter
    (map-set contribution-counters
      { campaign-id: campaign-id }
      { counter-value: next-contribution-id }
    )
    
    (ok contribution-amount)
  )
)

;; Add milestone to charity
(define-public (add-milestone
  (campaign-id uint)
  (goal-id uint)
  (goal-description (string-utf8 200))
  (amount-needed uint)
)
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get campaign-organizer campaign-info)) ERR-NOT-AUTHORIZED)
    (asserts! (> amount-needed u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount-needed (get funding-goal campaign-info)) ERR-INVALID-AMOUNT)
    
    (map-set campaign-goals
      { campaign-id: campaign-id, goal-id: goal-id }
      {
        goal-description: goal-description,
        goal-target: (get funding-goal campaign-info),
        amount-needed: amount-needed,
        goal-status: MILESTONE-PENDING,
        proof-documentation: none,
        verification-block: u0
      }
    )
    
    (ok true)
  )
)

;; Submit milestone evidence
(define-public (submit-milestone-evidence
  (campaign-id uint)
  (goal-id uint)
  (proof-documentation (string-utf8 300))
)
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
      (goal-info (unwrap! (map-get? campaign-goals { campaign-id: campaign-id, goal-id: goal-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get campaign-organizer campaign-info)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get goal-status goal-info) MILESTONE-PENDING) ERR-ALREADY-VERIFIED)
    (asserts! (>= (get current-raised campaign-info) (get amount-needed goal-info)) ERR-INSUFFICIENT-FUNDS)
    
    (map-set campaign-goals
      { campaign-id: campaign-id, goal-id: goal-id }
      (merge goal-info { proof-documentation: (some proof-documentation) })
    )
    
    (ok true)
  )
)

;; Verify milestone (admin function)
(define-public (verify-milestone (campaign-id uint) (goal-id uint))
  (let
    (
      (goal-info (unwrap! (map-get? campaign-goals { campaign-id: campaign-id, goal-id: goal-id }) ERR-MILESTONE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get goal-status goal-info) MILESTONE-PENDING) ERR-ALREADY-VERIFIED)
    (asserts! (is-some (get proof-documentation goal-info)) ERR-MILESTONE-NOT-FOUND)
    
    (map-set campaign-goals
      { campaign-id: campaign-id, goal-id: goal-id }
      (merge goal-info { 
        goal-status: MILESTONE-VERIFIED,
        verification-block: block-height
      })
    )
    
    (ok true)
  )
)

;; Withdraw funds (milestone-based)
(define-public (withdraw-funds (campaign-id uint) (goal-id uint) (withdrawal-amount uint))
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
      (goal-info (unwrap! (map-get? campaign-goals { campaign-id: campaign-id, goal-id: goal-id }) ERR-MILESTONE-NOT-FOUND))
      (disbursement-info (unwrap! (map-get? fund-disbursements { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
      (fee-amount (/ (* withdrawal-amount (var-get service-fee)) u10000))
      (net-amount (- withdrawal-amount fee-amount))
    )
    (asserts! (is-eq tx-sender (get campaign-organizer campaign-info)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get goal-status goal-info) MILESTONE-VERIFIED) ERR-FUNDS_LOCKED)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= withdrawal-amount (- (get current-raised campaign-info) (get amount-disbursed disbursement-info))) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer funds to charity organizer
    (try! (as-contract (stx-transfer? net-amount tx-sender (get campaign-organizer campaign-info))))
    
    ;; Transfer platform fee
    (if (> fee-amount u0)
      (try! (as-contract (stx-transfer? fee-amount tx-sender (var-get platform-admin))))
      true
    )
    
    ;; Update withdrawal record
    (map-set fund-disbursements
      { campaign-id: campaign-id }
      {
        amount-disbursed: (+ (get amount-disbursed disbursement-info) withdrawal-amount),
        latest-disbursement: block-height
      }
    )
    
    (ok net-amount)
  )
)

;; Verify charity (admin function)
(define-public (verify-charity (campaign-id uint))
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR-NOT-AUTHORIZED)
    
    (map-set charity-campaigns
      { campaign-id: campaign-id }
      (merge campaign-info { is-verified: true })
    )
    
    (ok true)
  )
)

;; Pause/Resume charity
(define-public (update-charity-status (campaign-id uint) (updated-status uint))
  (let
    (
      (campaign-info (unwrap! (map-get? charity-campaigns { campaign-id: campaign-id }) ERR-CHARITY-NOT-FOUND))
    )
    (asserts! 
      (or 
        (is-eq tx-sender (get campaign-organizer campaign-info))
        (is-eq tx-sender (var-get platform-admin))
      ) 
      ERR-NOT-AUTHORIZED
    )
    (asserts! (<= updated-status u3) ERR-INVALID-AMOUNT)
    
    (map-set charity-campaigns
      { campaign-id: campaign-id }
      (merge campaign-info { campaign-status: updated-status })
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-charity (campaign-id uint))
  (map-get? charity-campaigns { campaign-id: campaign-id })
)

(define-read-only (get-donation (campaign-id uint) (contributor principal))
  (map-get? contributor-records { campaign-id: campaign-id, contributor: contributor })
)

(define-read-only (get-donation-history (campaign-id uint) (contribution-id uint))
  (map-get? contribution-log { campaign-id: campaign-id, contribution-id: contribution-id })
)

(define-read-only (get-milestone (campaign-id uint) (goal-id uint))
  (map-get? campaign-goals { campaign-id: campaign-id, goal-id: goal-id })
)

(define-read-only (get-charity-withdrawals (campaign-id uint))
  (map-get? fund-disbursements { campaign-id: campaign-id })
)

(define-read-only (get-charity-count)
  (var-get campaign-counter)
)

(define-read-only (get-platform-fee)
  (var-get service-fee)
)

(define-read-only (get-charity-progress (campaign-id uint))
  (match (map-get? charity-campaigns { campaign-id: campaign-id })
    campaign-info
      {
        raised-percentage: (/ (* (get current-raised campaign-info) u100) (get funding-goal campaign-info)),
        amount-remaining: (- (get funding-goal campaign-info) (get current-raised campaign-info)),
        time-remaining: (if (> (get deadline-block campaign-info) block-height) 
          (- (get deadline-block campaign-info) block-height) 
          u0),
        is-funded: (>= (get current-raised campaign-info) (get funding-goal campaign-info))
      }
    { raised-percentage: u0, amount-remaining: u0, time-remaining: u0, is-funded: false }
  )
)

(define-read-only (can-withdraw-funds (campaign-id uint) (goal-id uint))
  (match (map-get? campaign-goals { campaign-id: campaign-id, goal-id: goal-id })
    goal-info
      (and
        (is-eq (get goal-status goal-info) MILESTONE-VERIFIED)
        (match (map-get? charity-campaigns { campaign-id: campaign-id })
          campaign-info
            (>= (get current-raised campaign-info) (get amount-needed goal-info))
          false
        )
      )
    false
  )
)
