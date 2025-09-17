;; Dynamic Subscription Billing - Plan and Quota Management Contract
;; Defines plans, quotas, rollover policies, and overage rates for subscription billing

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u1000))
(define-constant ERR-PLAN-NOT-FOUND (err u1001))
(define-constant ERR-PLAN-EXISTS (err u1002))
(define-constant ERR-INVALID-PLAN-DATA (err u1003))
(define-constant ERR-USER-NOT-SUBSCRIBED (err u1004))
(define-constant ERR-ALREADY-SUBSCRIBED (err u1005))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u1006))
(define-constant ERR-INVALID-QUOTA (err u1007))
(define-constant ERR-SUBSCRIPTION-EXPIRED (err u1008))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Plan status constants
(define-constant PLAN-ACTIVE u1)
(define-constant PLAN-INACTIVE u0)

;; Rollover policy constants
(define-constant ROLLOVER-NONE u0)
(define-constant ROLLOVER-PARTIAL u1)
(define-constant ROLLOVER-FULL u2)

;; Data structures for subscription plans
(define-map subscription-plans
    { plan-id: uint }
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        base-fee: uint,
        quota-limit: uint,
        overage-rate: uint,
        billing-period: uint,
        rollover-policy: uint,
        max-rollover-amount: uint,
        status: uint,
        created-at: uint,
        updated-at: uint
    }
)

;; User subscriptions mapping
(define-map user-subscriptions
    { user: principal }
    {
        plan-id: uint,
        subscription-start: uint,
        subscription-end: uint,
        current-quota: uint,
        used-quota: uint,
        rollover-quota: uint,
        total-paid: uint,
        status: uint,
        auto-renew: bool
    }
)

;; Plan usage statistics
(define-map plan-stats
    { plan-id: uint }
    {
        total-subscribers: uint,
        active-subscribers: uint,
        total-revenue: uint,
        created-by: principal
    }
)

;; User payment history
(define-map payment-history
    { user: principal, payment-id: uint }
    {
        amount: uint,
        plan-id: uint,
        payment-type: (string-ascii 20),
        timestamp: uint,
        status: uint
    }
)

;; Global variables
(define-data-var next-plan-id uint u1)
(define-data-var next-payment-id uint u1)
(define-data-var total-plans uint u0)
(define-data-var total-active-subscriptions uint u0)

;; Private functions
(define-private (is-contract-owner (user principal))
    (is-eq user CONTRACT-OWNER)
)

(define-private (is-plan-active (plan-id uint))
    (match (map-get? subscription-plans { plan-id: plan-id })
        plan-data (is-eq (get status plan-data) PLAN-ACTIVE)
        false
    )
)

(define-private (calculate-rollover-amount (current-quota uint) (used-quota uint) (rollover-policy uint) (max-rollover uint))
    (if (is-eq rollover-policy ROLLOVER-NONE)
        u0
        (let ((unused-quota (- current-quota used-quota)))
            (if (is-eq rollover-policy ROLLOVER-FULL)
                (if (< unused-quota max-rollover) unused-quota max-rollover)
                (let ((partial-rollover (/ unused-quota u2)))
                    (if (< partial-rollover max-rollover) partial-rollover max-rollover)
                )
            )
        )
    )
)

(define-private (is-subscription-valid (user principal))
    (match (map-get? user-subscriptions { user: user })
        subscription-data 
            (and 
                (>= stacks-block-height (get subscription-start subscription-data))
                (<= stacks-block-height (get subscription-end subscription-data))
                (is-eq (get status subscription-data) u1)
            )
        false
    )
)

(define-private (update-plan-stats (plan-id uint) (revenue-change uint) (subscriber-change int))
    (match (map-get? plan-stats { plan-id: plan-id })
        current-stats
            (begin
                (map-set plan-stats 
                    { plan-id: plan-id }
                    {
                        total-subscribers: (get total-subscribers current-stats),
                        active-subscribers: (if (> subscriber-change 0)
                            (+ (get active-subscribers current-stats) (to-uint subscriber-change))
                            (if (< (get active-subscribers current-stats) (to-uint (- subscriber-change)))
                                u0
                                (- (get active-subscribers current-stats) (to-uint (- subscriber-change)))
                            )
                        ),
                        total-revenue: (+ (get total-revenue current-stats) revenue-change),
                        created-by: (get created-by current-stats)
                    }
                )
                true
            )
        false
    )
)

;; Public functions

;; Create a new subscription plan (only contract owner)
(define-public (create-plan 
    (name (string-ascii 50))
    (description (string-ascii 200))
    (base-fee uint)
    (quota-limit uint)
    (overage-rate uint)
    (billing-period uint)
    (rollover-policy uint)
    (max-rollover-amount uint)
)
    (let ((plan-id (var-get next-plan-id)))
        (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
        (asserts! (> quota-limit u0) ERR-INVALID-PLAN-DATA)
        (asserts! (> billing-period u0) ERR-INVALID-PLAN-DATA)
        (asserts! (<= rollover-policy ROLLOVER-FULL) ERR-INVALID-PLAN-DATA)
        (asserts! (is-none (map-get? subscription-plans { plan-id: plan-id })) ERR-PLAN-EXISTS)
        
        (map-set subscription-plans
            { plan-id: plan-id }
            {
                name: name,
                description: description,
                base-fee: base-fee,
                quota-limit: quota-limit,
                overage-rate: overage-rate,
                billing-period: billing-period,
                rollover-policy: rollover-policy,
                max-rollover-amount: max-rollover-amount,
                status: PLAN-ACTIVE,
                created-at: stacks-block-height,
                updated-at: stacks-block-height
            }
        )
        
        (map-set plan-stats
            { plan-id: plan-id }
            {
                total-subscribers: u0,
                active-subscribers: u0,
                total-revenue: u0,
                created-by: tx-sender
            }
        )
        
        (var-set next-plan-id (+ plan-id u1))
        (var-set total-plans (+ (var-get total-plans) u1))
        (ok plan-id)
    )
)

;; Update an existing plan (only contract owner)
(define-public (update-plan
    (plan-id uint)
    (base-fee (optional uint))
    (quota-limit (optional uint))
    (overage-rate (optional uint))
    (rollover-policy (optional uint))
    (max-rollover-amount (optional uint))
    (status (optional uint))
)
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (match (map-get? subscription-plans { plan-id: plan-id })
        plan-data
            (begin
                (map-set subscription-plans
                    { plan-id: plan-id }
                    {
                        name: (get name plan-data),
                        description: (get description plan-data),
                        base-fee: (default-to (get base-fee plan-data) base-fee),
                        quota-limit: (default-to (get quota-limit plan-data) quota-limit),
                        overage-rate: (default-to (get overage-rate plan-data) overage-rate),
                        billing-period: (get billing-period plan-data),
                        rollover-policy: (default-to (get rollover-policy plan-data) rollover-policy),
                        max-rollover-amount: (default-to (get max-rollover-amount plan-data) max-rollover-amount),
                        status: (default-to (get status plan-data) status),
                        created-at: (get created-at plan-data),
                        updated-at: stacks-block-height
                    }
                )
                (ok true)
            )
        ERR-PLAN-NOT-FOUND
    )
)

;; Subscribe a user to a plan
(define-public (subscribe-to-plan (user principal) (plan-id uint) (payment-amount uint))
    (let ((payment-id (var-get next-payment-id)))
        (asserts! (is-plan-active plan-id) ERR-PLAN-NOT-FOUND)
        (asserts! (is-none (map-get? user-subscriptions { user: user })) ERR-ALREADY-SUBSCRIBED)
        
        (match (map-get? subscription-plans { plan-id: plan-id })
            plan-data
                (begin
                    (asserts! (>= payment-amount (get base-fee plan-data)) ERR-INSUFFICIENT-PAYMENT)
                    
                    (map-set user-subscriptions
                        { user: user }
                        {
                            plan-id: plan-id,
                            subscription-start: stacks-block-height,
                            subscription-end: (+ stacks-block-height (get billing-period plan-data)),
                            current-quota: (get quota-limit plan-data),
                            used-quota: u0,
                            rollover-quota: u0,
                            total-paid: payment-amount,
                            status: u1,
                            auto-renew: false
                        }
                    )
                    
                    (map-set payment-history
                        { user: user, payment-id: payment-id }
                        {
                            amount: payment-amount,
                            plan-id: plan-id,
                            payment-type: "subscription",
                            timestamp: stacks-block-height,
                            status: u1
                        }
                    )
                    
                    (update-plan-stats plan-id payment-amount 1)
                    (var-set next-payment-id (+ payment-id u1))
                    (var-set total-active-subscriptions (+ (var-get total-active-subscriptions) u1))
                    (ok true)
                )
            ERR-PLAN-NOT-FOUND
        )
    )
)

;; Cancel subscription
(define-public (cancel-subscription (user principal))
    (match (map-get? user-subscriptions { user: user })
        subscription-data
            (begin
                (map-set user-subscriptions
                    { user: user }
                    (merge subscription-data { status: u0 })
                )
                (update-plan-stats (get plan-id subscription-data) u0 -1)
                (var-set total-active-subscriptions (- (var-get total-active-subscriptions) u1))
                (ok true)
            )
        ERR-USER-NOT-SUBSCRIBED
    )
)

;; Read-only functions

;; Get plan details
(define-read-only (get-plan-details (plan-id uint))
    (map-get? subscription-plans { plan-id: plan-id })
)

;; Get user subscription
(define-read-only (get-user-subscription (user principal))
    (map-get? user-subscriptions { user: user })
)

;; Get plan statistics
(define-read-only (get-plan-stats (plan-id uint))
    (map-get? plan-stats { plan-id: plan-id })
)

;; Get user's remaining quota
(define-read-only (get-remaining-quota (user principal))
    (match (map-get? user-subscriptions { user: user })
        subscription-data
            (if (is-subscription-valid user)
                (some (- (get current-quota subscription-data) (get used-quota subscription-data)))
                none
            )
        none
    )
)

;; Check if user has valid subscription
(define-read-only (has-valid-subscription (user principal))
    (is-subscription-valid user)
)

;; Get total active subscriptions
(define-read-only (get-total-active-subscriptions)
    (var-get total-active-subscriptions)
)

;; Get total plans
(define-read-only (get-total-plans)
    (var-get total-plans)
)
