;; Dynamic Subscription Billing - Usage Oracle Contract
;; Ingests usage metrics to compute charges for subscription billing

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u2000))
(define-constant ERR-INVALID-USAGE (err u2001))
(define-constant ERR-USER-NOT-FOUND (err u2002))
(define-constant ERR-BILLING-PERIOD-NOT-FOUND (err u2003))
(define-constant ERR-INSUFFICIENT-BALANCE (err u2004))
(define-constant ERR-PAYMENT-FAILED (err u2005))
(define-constant ERR-OVERAGE-LIMIT-EXCEEDED (err u2006))
(define-constant ERR-INVALID-METRIC-TYPE (err u2007))
(define-constant ERR-DUPLICATE-USAGE-RECORD (err u2008))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-OVERAGE-MULTIPLIER u10) ;; 10x base quota maximum overage
(define-constant PRECISION-FACTOR u1000000) ;; For decimal calculations

;; Billing modes
(define-constant BILLING-PREPAID u1)
(define-constant BILLING-POSTPAID u2)

;; Payment status constants
(define-constant PAYMENT-PENDING u0)
(define-constant PAYMENT-COMPLETED u1)
(define-constant PAYMENT-FAILED u2)

;; Usage metric types
(define-constant METRIC-API-CALLS u1)
(define-constant METRIC-DATA-TRANSFER u2)
(define-constant METRIC-STORAGE u3)
(define-constant METRIC-COMPUTE u4)
(define-constant METRIC-CUSTOM u5)

;; User usage tracking
(define-map user-usage-records
    { user: principal, billing-period: uint, metric-type: uint }
    {
        total-usage: uint,
        overage-usage: uint,
        last-updated: uint,
        record-count: uint
    }
)

;; Individual usage entries for detailed tracking
(define-map usage-entries
    { user: principal, entry-id: uint }
    {
        metric-type: uint,
        usage-amount: uint,
        timestamp: uint,
        billing-period: uint,
        cost-per-unit: uint,
        total-cost: uint,
        description: (string-ascii 100)
    }
)

;; Billing calculations for users
(define-map billing-calculations
    { user: principal, billing-period: uint }
    {
        base-fee: uint,
        usage-charges: uint,
        overage-charges: uint,
        total-amount: uint,
        quota-used: uint,
        quota-limit: uint,
        billing-mode: uint,
        calculation-date: uint,
        payment-status: uint
    }
)

;; User account balances (for prepaid users)
(define-map user-balances
    { user: principal }
    {
        balance: uint,
        reserved-amount: uint,
        last-payment: uint,
        total-deposited: uint,
        total-spent: uint
    }
)

;; Overage rate configurations
(define-map overage-rates
    { metric-type: uint }
    {
        rate-per-unit: uint,
        max-overage-factor: uint,
        enabled: bool,
        updated-at: uint
    }
)

;; Usage analytics aggregations
(define-map usage-analytics
    { user: principal, period-start: uint, period-end: uint }
    {
        total-api-calls: uint,
        total-data-transfer: uint,
        total-storage: uint,
        peak-usage-day: uint,
        average-daily-usage: uint,
        cost-efficiency-score: uint
    }
)

;; Global variables
(define-data-var next-entry-id uint u1)
(define-data-var total-usage-records uint u0)
(define-data-var total-revenue-generated uint u0)
(define-data-var current-billing-period uint u1)

;; Private functions
(define-private (is-contract-owner (user principal))
    (is-eq user CONTRACT-OWNER)
)

(define-private (is-valid-metric-type (metric-type uint))
    (and (>= metric-type METRIC-API-CALLS) (<= metric-type METRIC-CUSTOM))
)

(define-private (calculate-overage-cost (overage-amount uint) (metric-type uint) (base-rate uint))
    (match (map-get? overage-rates { metric-type: metric-type })
        overage-config
            (if (get enabled overage-config)
                (* overage-amount (get rate-per-unit overage-config))
                (* overage-amount base-rate)
            )
        (* overage-amount base-rate) ;; Default to base rate if no specific overage rate
    )
)

(define-private (get-current-period-usage (user principal) (metric-type uint))
    (default-to
        { total-usage: u0, overage-usage: u0, last-updated: u0, record-count: u0 }
        (map-get? user-usage-records 
            { user: user, billing-period: (var-get current-billing-period), metric-type: metric-type }
        )
    )
)

(define-private (update-usage-analytics (user principal) (metric-type uint) (usage-amount uint))
    (let (
        (period-start (* (var-get current-billing-period) u30)) ;; Assuming 30-day periods
        (period-end (+ (* (var-get current-billing-period) u30) u29))
        (current-analytics (default-to
            { total-api-calls: u0, total-data-transfer: u0, total-storage: u0, 
              peak-usage-day: u0, average-daily-usage: u0, cost-efficiency-score: u0 }
            (map-get? usage-analytics { user: user, period-start: period-start, period-end: period-end })
        ))
    )
        (map-set usage-analytics
            { user: user, period-start: period-start, period-end: period-end }
            (if (is-eq metric-type METRIC-API-CALLS)
                (merge current-analytics { total-api-calls: (+ (get total-api-calls current-analytics) usage-amount) })
                (if (is-eq metric-type METRIC-DATA-TRANSFER)
                    (merge current-analytics { total-data-transfer: (+ (get total-data-transfer current-analytics) usage-amount) })
                    (if (is-eq metric-type METRIC-STORAGE)
                        (merge current-analytics { total-storage: (+ (get total-storage current-analytics) usage-amount) })
                        current-analytics
                    )
                )
            )
        )
    )
)

(define-private (process-prepaid-payment (user principal) (amount uint))
    (match (map-get? user-balances { user: user })
        balance-data
            (if (>= (get balance balance-data) amount)
                (begin
                    (map-set user-balances
                        { user: user }
                        {
                            balance: (- (get balance balance-data) amount),
                            reserved-amount: (get reserved-amount balance-data),
                            last-payment: stacks-block-height,
                            total-deposited: (get total-deposited balance-data),
                            total-spent: (+ (get total-spent balance-data) amount)
                        }
                    )
                    (ok true)
                )
                ERR-INSUFFICIENT-BALANCE
            )
        ERR-USER-NOT-FOUND
    )
)

;; Public functions

;; Initialize overage rate for a metric type (contract owner only)
(define-public (set-overage-rate (metric-type uint) (rate-per-unit uint) (max-factor uint))
    (begin
        (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
        (asserts! (is-valid-metric-type metric-type) ERR-INVALID-METRIC-TYPE)
        (asserts! (> rate-per-unit u0) ERR-INVALID-USAGE)
        
        (map-set overage-rates
            { metric-type: metric-type }
            {
                rate-per-unit: rate-per-unit,
                max-overage-factor: max-factor,
                enabled: true,
                updated-at: stacks-block-height
            }
        )
        (ok true)
    )
)

;; Record usage for a user
(define-public (record-usage 
    (user principal) 
    (metric-type uint) 
    (usage-amount uint)
    (cost-per-unit uint)
    (description (string-ascii 100))
)
    (let (
        (entry-id (var-get next-entry-id))
        (billing-period (var-get current-billing-period))
        (current-usage (get-current-period-usage user metric-type))
        (new-total-usage (+ (get total-usage current-usage) usage-amount))
        (total-cost (* usage-amount cost-per-unit))
    )
        (asserts! (is-valid-metric-type metric-type) ERR-INVALID-METRIC-TYPE)
        (asserts! (> usage-amount u0) ERR-INVALID-USAGE)
        
        ;; Record the individual usage entry
        (map-set usage-entries
            { user: user, entry-id: entry-id }
            {
                metric-type: metric-type,
                usage-amount: usage-amount,
                timestamp: stacks-block-height,
                billing-period: billing-period,
                cost-per-unit: cost-per-unit,
                total-cost: total-cost,
                description: description
            }
        )
        
        ;; Update aggregated usage records
        (map-set user-usage-records
            { user: user, billing-period: billing-period, metric-type: metric-type }
            {
                total-usage: new-total-usage,
                overage-usage: (get overage-usage current-usage), ;; Will be calculated in billing
                last-updated: stacks-block-height,
                record-count: (+ (get record-count current-usage) u1)
            }
        )
        
        ;; Update analytics
        (update-usage-analytics user metric-type usage-amount)
        
        ;; Update global counters
        (var-set next-entry-id (+ entry-id u1))
        (var-set total-usage-records (+ (var-get total-usage-records) u1))
        
        (ok entry-id)
    )
)

;; Calculate billing for a user in the current period
(define-public (calculate-billing (user principal) (quota-limit uint) (base-fee uint) (billing-mode uint))
    (let (
        (billing-period (var-get current-billing-period))
        (api-usage (get-current-period-usage user METRIC-API-CALLS))
        (data-usage (get-current-period-usage user METRIC-DATA-TRANSFER))
        (storage-usage (get-current-period-usage user METRIC-STORAGE))
        (total-quota-used (+ (+ (get total-usage api-usage) (get total-usage data-usage)) (get total-usage storage-usage)))
        (overage-amount (if (> total-quota-used quota-limit) (- total-quota-used quota-limit) u0))
        (overage-charges (calculate-overage-cost overage-amount METRIC-API-CALLS base-fee))
        (usage-charges u0) ;; Base usage is covered by base fee
        (total-amount (+ base-fee (+ usage-charges overage-charges)))
    )
        (asserts! (> quota-limit u0) ERR-INVALID-USAGE)
        
        ;; Store billing calculation
        (map-set billing-calculations
            { user: user, billing-period: billing-period }
            {
                base-fee: base-fee,
                usage-charges: usage-charges,
                overage-charges: overage-charges,
                total-amount: total-amount,
                quota-used: total-quota-used,
                quota-limit: quota-limit,
                billing-mode: billing-mode,
                calculation-date: stacks-block-height,
                payment-status: PAYMENT-PENDING
            }
        )
        
        ;; Process payment based on billing mode
        (if (is-eq billing-mode BILLING-PREPAID)
            (match (process-prepaid-payment user total-amount)
                success (begin
                    (map-set billing-calculations
                        { user: user, billing-period: billing-period }
                        (merge 
                            (unwrap-panic (map-get? billing-calculations { user: user, billing-period: billing-period }))
                            { payment-status: PAYMENT-COMPLETED }
                        )
                    )
                    (var-set total-revenue-generated (+ (var-get total-revenue-generated) total-amount))
                    (ok total-amount)
                )
                error-code (err error-code)
            )
            ;; For postpaid, just return the amount to be billed
            (begin
                (var-set total-revenue-generated (+ (var-get total-revenue-generated) total-amount))
                (ok total-amount)
            )
        )
    )
)

;; Add funds to user balance (for prepaid users)
(define-public (add-user-balance (user principal) (amount uint))
    (let (
        (current-balance (default-to
            { balance: u0, reserved-amount: u0, last-payment: u0, total-deposited: u0, total-spent: u0 }
            (map-get? user-balances { user: user })
        ))
    )
        (asserts! (> amount u0) ERR-INVALID-USAGE)
        
        (map-set user-balances
            { user: user }
            {
                balance: (+ (get balance current-balance) amount),
                reserved-amount: (get reserved-amount current-balance),
                last-payment: stacks-block-height,
                total-deposited: (+ (get total-deposited current-balance) amount),
                total-spent: (get total-spent current-balance)
            }
        )
        (ok true)
    )
)

;; Process postpaid payment
(define-public (process-postpaid-payment (user principal) (billing-period uint) (amount uint))
    (match (map-get? billing-calculations { user: user, billing-period: billing-period })
        billing-data
            (begin
                (asserts! (is-eq (get total-amount billing-data) amount) ERR-PAYMENT-FAILED)
                
                (map-set billing-calculations
                    { user: user, billing-period: billing-period }
                    (merge billing-data { payment-status: PAYMENT-COMPLETED })
                )
                (ok true)
            )
        ERR-BILLING-PERIOD-NOT-FOUND
    )
)

;; Advance to next billing period (contract owner only)
(define-public (advance-billing-period)
    (begin
        (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
        (var-set current-billing-period (+ (var-get current-billing-period) u1))
        (ok (var-get current-billing-period))
    )
)

;; Read-only functions

;; Get user usage for current period
(define-read-only (get-user-usage (user principal) (metric-type uint))
    (map-get? user-usage-records 
        { user: user, billing-period: (var-get current-billing-period), metric-type: metric-type }
    )
)

;; Get user billing calculation
(define-read-only (get-billing-calculation (user principal) (billing-period uint))
    (map-get? billing-calculations { user: user, billing-period: billing-period })
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
    (map-get? user-balances { user: user })
)

;; Get usage analytics
(define-read-only (get-usage-analytics (user principal) (period-start uint) (period-end uint))
    (map-get? usage-analytics { user: user, period-start: period-start, period-end: period-end })
)

;; Get overage rate configuration
(define-read-only (get-overage-rate (metric-type uint))
    (map-get? overage-rates { metric-type: metric-type })
)

;; Get current billing period
(define-read-only (get-current-billing-period)
    (var-get current-billing-period)
)

;; Get total revenue generated
(define-read-only (get-total-revenue)
    (var-get total-revenue-generated)
)

;; Get total usage records
(define-read-only (get-total-usage-records)
    (var-get total-usage-records)
)

;; Get usage entry details
(define-read-only (get-usage-entry (user principal) (entry-id uint))
    (map-get? usage-entries { user: user, entry-id: entry-id })
)
