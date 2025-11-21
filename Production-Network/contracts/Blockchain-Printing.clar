;; 3D Design Marketplace - Decentralized platform for trading 3D printable designs
;; and connecting with professional printing services
;; This smart contract enables creators to sell digital 3D models, buyers to purchase
;; design files, and facilitates connections with printing service providers for
;; physical production. Includes payment processing, rating systems, and order management.

;; Error constants for transaction validation and failure handling
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-INVALID-PRICE (err u400))
(define-constant ERR-INSUFFICIENT-FUNDS (err u402))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-STATUS (err u422))
(define-constant ERR-SELF-PURCHASE (err u403))
(define-constant ERR-INVALID-RATING (err u405))
(define-constant ERR-ORDER-NOT-COMPLETED (err u406))
(define-constant ERR-ALREADY-RATED (err u407))
(define-constant ERR-CONTRACT-PAUSED (err u503))
(define-constant ERR-INVALID-INPUT (err u408))

;; Administrative configuration constants
(define-constant contract-administrator tx-sender)
(define-constant max-commission-basis-points u1000)
(define-constant min-rating-value u1)
(define-constant max-rating-value u5)
(define-constant rating-scale-multiplier u100)

;; Design category enumeration for marketplace organization
(define-constant CATEGORY-ELECTRONICS u1)
(define-constant CATEGORY-AUTOMOTIVE u2)
(define-constant CATEGORY-HOME-GOODS u3)
(define-constant CATEGORY-TOYS-GAMES u4)
(define-constant CATEGORY-JEWELRY u5)
(define-constant CATEGORY-OTHER u6)

;; Order status lifecycle enumeration
(define-constant STATUS-PENDING u1)
(define-constant STATUS-IN-PROGRESS u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)
(define-constant STATUS-DISPUTED u5)

;; Transaction type classification
(define-constant TRANSACTION-DESIGN-PURCHASE u1)
(define-constant TRANSACTION-PRINT-SERVICE u2)

;; Default placeholder values for input sanitization
(define-constant placeholder-empty-string "")
(define-constant placeholder-name "Unknown")
(define-constant placeholder-description "No description")
(define-constant placeholder-ipfs-hash "QmdefaultHash")
(define-constant placeholder-location "Unknown")
(define-constant placeholder-notes "No notes")

;; String validation constraints
(define-constant max-name-length u64)
(define-constant max-description-length u256)
(define-constant min-string-length u0)

;; Platform operational state variables
(define-data-var contract-paused bool false)
(define-data-var platform-commission-rate uint u250)
(define-data-var total-platform-earnings uint u0)

;; Auto-incrementing unique identifiers for entities
(define-data-var next-available-design-id uint u1)
(define-data-var next-available-order-id uint u1)

;; Core data structure for 3D design listings in the marketplace
(define-map design-catalog uint {
    creator-principal: principal,
    title: (string-ascii 64),
    description: (string-ascii 256),
    category: uint,
    price-in-microstacks: uint,
    design-file-ipfs-hash: (string-ascii 64),
    preview-image-ipfs-hash: (string-ascii 64),
    is-available: bool,
    total-purchases: uint,
    average-rating-hundredths: uint,
    rating-count: uint,
    published-at-block: uint
})

;; Service provider business profile data structure
(define-map printer-service-registry principal {
    company-name: (string-ascii 64),
    service-details: (string-ascii 256),
    location: (string-ascii 64),
    hourly-rate-microstacks: uint,
    is-accepting-work: bool,
    fulfilled-orders: uint,
    average-rating-hundredths: uint,
    rating-count: uint,
    registered-at-block: uint
})

;; Order transaction ledger tracking all marketplace transactions
(define-map transaction-ledger uint {
    customer-principal: principal,
    vendor-principal: principal,
    design-reference: (optional uint),
    transaction-category: uint,
    payment-total-microstacks: uint,
    order-status: uint,
    initiated-at-block: uint,
    finalized-at-block: (optional uint),
    customer-notes: (string-ascii 256)
})

;; Ownership tracking for purchased digital designs
(define-map purchased-design-access {customer: principal, design: uint} bool)

;; Customer rating ledger for design purchases
(define-map customer-design-feedback {customer: principal, design: uint} uint)

;; Customer rating ledger for service providers
(define-map customer-printer-feedback {customer: principal, printer: principal} uint)

;; Input validation helper for standard string fields
(define-private (is-valid-string (input (string-ascii 256)))
    (and 
        (> (len input) min-string-length)
        (<= (len input) max-description-length)
        (not (is-eq input placeholder-empty-string))
    )
)

;; Input validation helper for name fields with stricter length requirements
(define-private (is-valid-name (input (string-ascii 64)))
    (and 
        (> (len input) min-string-length)
        (<= (len input) max-name-length)
        (not (is-eq input placeholder-empty-string))
    )
)

;; Input validation helper for IPFS content hash identifiers
(define-private (is-valid-ipfs-hash (input (string-ascii 64)))
    (and 
        (> (len input) min-string-length)
        (<= (len input) max-name-length)
        (not (is-eq input placeholder-empty-string))
    )
)

;; Input sanitization with fallback for name fields
(define-private (sanitize-name (input (string-ascii 64)))
    (if (is-valid-name input)
        input
        placeholder-name
    )
)

;; Input sanitization with fallback for description fields
(define-private (sanitize-description (input (string-ascii 256)))
    (if (is-valid-string input)
        input
        placeholder-description
    )
)

;; Input sanitization with fallback for IPFS hash fields
(define-private (sanitize-ipfs-hash (input (string-ascii 64)))
    (if (is-valid-ipfs-hash input)
        input
        placeholder-ipfs-hash
    )
)

;; Input sanitization with fallback for location fields
(define-private (sanitize-location (input (string-ascii 64)))
    (if (is-valid-name input)
        input
        placeholder-location
    )
)

;; Input sanitization with fallback for notes fields
(define-private (sanitize-notes (input (string-ascii 256)))
    (if (is-valid-string input)
        input
        placeholder-notes
    )
)

;; Access control verification for design file downloads
(define-private (buyer-owns-design (customer principal) (design-id uint))
    (and 
        (is-some (map-get? design-catalog design-id))
        (default-to false (map-get? purchased-design-access {customer: customer, design: design-id}))
    )
)

;; Read-only function to check contract operational status
(define-read-only (is-contract-paused)
    (var-get contract-paused)
)

;; Read-only function to retrieve current platform fee percentage
(define-read-only (get-platform-commission-rate)
    (var-get platform-commission-rate)
)

;; Read-only function to fetch complete design listing information
(define-read-only (fetch-design-info (design-id uint))
    (map-get? design-catalog design-id)
)

;; Read-only function to fetch printer service provider profile
(define-read-only (fetch-printer-profile (printer-principal principal))
    (map-get? printer-service-registry printer-principal)
)

;; Read-only function to fetch order transaction details
(define-read-only (fetch-order-info (order-id uint))
    (map-get? transaction-ledger order-id)
)

;; Read-only function to verify customer ownership of a design
(define-read-only (verify-design-ownership (customer principal) (design-id uint))
    (default-to false (map-get? purchased-design-access {customer: customer, design: design-id}))
)

;; Read-only function to retrieve customer's rating for a specific design
(define-read-only (fetch-customer-design-rating (customer principal) (design-id uint))
    (map-get? customer-design-feedback {customer: customer, design: design-id})
)

;; Read-only function to retrieve customer's rating for a service provider
(define-read-only (fetch-customer-printer-rating (customer principal) (printer-principal principal))
    (map-get? customer-printer-feedback {customer: customer, printer: printer-principal})
)

;; Read-only function to retrieve accumulated platform revenue
(define-read-only (fetch-platform-earnings)
    (var-get total-platform-earnings)
)

;; Administrative function to enable or disable contract operations
(define-public (set-contract-pause-state (should-pause bool))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (var-set contract-paused should-pause)
        (ok true)
    )
)

;; Administrative function to adjust platform commission rate (max 10%)
(define-public (adjust-commission-rate (new-rate-basis-points uint))
    (begin
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-rate-basis-points max-commission-basis-points) ERR-INVALID-PRICE)
        (var-set platform-commission-rate new-rate-basis-points)
        (ok true)
    )
)

;; Create and publish a new 3D design listing to the marketplace
(define-public (list-new-design 
    (title (string-ascii 64))
    (description (string-ascii 256))
    (category uint)
    (price-in-microstacks uint)
    (design-file-ipfs-hash (string-ascii 64))
    (preview-image-ipfs-hash (string-ascii 64))
)
    (let ((assigned-design-id (var-get next-available-design-id)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-valid-name title) ERR-INVALID-INPUT)
        (asserts! (is-valid-string description) ERR-INVALID-INPUT)
        (asserts! (is-valid-ipfs-hash design-file-ipfs-hash) ERR-INVALID-INPUT)
        (asserts! (is-valid-ipfs-hash preview-image-ipfs-hash) ERR-INVALID-INPUT)
        (asserts! (> price-in-microstacks u0) ERR-INVALID-PRICE)
        (asserts! (and (>= category CATEGORY-ELECTRONICS) (<= category CATEGORY-OTHER)) ERR-INVALID-STATUS)
        (map-set design-catalog assigned-design-id {
            creator-principal: tx-sender,
            title: (sanitize-name title),
            description: (sanitize-description description),
            category: category,
            price-in-microstacks: price-in-microstacks,
            design-file-ipfs-hash: (sanitize-ipfs-hash design-file-ipfs-hash),
            preview-image-ipfs-hash: (sanitize-ipfs-hash preview-image-ipfs-hash),
            is-available: true,
            total-purchases: u0,
            average-rating-hundredths: u0,
            rating-count: u0,
            published-at-block: block-height
        })
        (var-set next-available-design-id (+ assigned-design-id u1))
        (ok assigned-design-id)
    )
)

;; Update existing design listing metadata and availability
(define-public (update-design-listing
    (design-id uint)
    (title (string-ascii 64))
    (description (string-ascii 256))
    (price-in-microstacks uint)
    (is-available bool)
)
    (let ((current-design (unwrap! (map-get? design-catalog design-id) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq tx-sender (get creator-principal current-design)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-name title) ERR-INVALID-INPUT)
        (asserts! (is-valid-string description) ERR-INVALID-INPUT)
        (asserts! (> price-in-microstacks u0) ERR-INVALID-PRICE)
        (map-set design-catalog design-id (merge current-design {
            title: (sanitize-name title),
            description: (sanitize-description description),
            price-in-microstacks: price-in-microstacks,
            is-available: is-available
        }))
        (ok true)
    )
)

;; Register as a 3D printing service provider on the platform
(define-public (register-as-printer
    (company-name (string-ascii 64))
    (service-details (string-ascii 256))
    (location (string-ascii 64))
    (hourly-rate-microstacks uint)
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-none (map-get? printer-service-registry tx-sender)) ERR-ALREADY-EXISTS)
        (asserts! (is-valid-name company-name) ERR-INVALID-INPUT)
        (asserts! (is-valid-string service-details) ERR-INVALID-INPUT)
        (asserts! (is-valid-name location) ERR-INVALID-INPUT)
        (asserts! (> hourly-rate-microstacks u0) ERR-INVALID-PRICE)
        (map-set printer-service-registry tx-sender {
            company-name: (sanitize-name company-name),
            service-details: (sanitize-description service-details),
            location: (sanitize-location location),
            hourly-rate-microstacks: hourly-rate-microstacks,
            is-accepting-work: true,
            fulfilled-orders: u0,
            average-rating-hundredths: u0,
            rating-count: u0,
            registered-at-block: block-height
        })
        (ok true)
    )
)

;; Update printer service provider profile and availability status
(define-public (update-printer-profile
    (company-name (string-ascii 64))
    (service-details (string-ascii 256))
    (location (string-ascii 64))
    (hourly-rate-microstacks uint)
    (is-accepting-work bool)
)
    (let ((current-profile (unwrap! (map-get? printer-service-registry tx-sender) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-valid-name company-name) ERR-INVALID-INPUT)
        (asserts! (is-valid-string service-details) ERR-INVALID-INPUT)
        (asserts! (is-valid-name location) ERR-INVALID-INPUT)
        (asserts! (> hourly-rate-microstacks u0) ERR-INVALID-PRICE)
        (map-set printer-service-registry tx-sender (merge current-profile {
            company-name: (sanitize-name company-name),
            service-details: (sanitize-description service-details),
            location: (sanitize-location location),
            hourly-rate-microstacks: hourly-rate-microstacks,
            is-accepting-work: is-accepting-work
        }))
        (ok true)
    )
)

;; Purchase a 3D design file with automatic payment distribution
(define-public (purchase-design (design-id uint))
    (let (
        (design-info (unwrap! (map-get? design-catalog design-id) ERR-NOT-FOUND))
        (assigned-order-id (var-get next-available-order-id))
        (commission-amount (/ (* (get price-in-microstacks design-info) (var-get platform-commission-rate)) u10000))
        (creator-payment (- (get price-in-microstacks design-info) commission-amount))
    )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (get is-available design-info) ERR-INVALID-STATUS)
        (asserts! (not (is-eq tx-sender (get creator-principal design-info))) ERR-SELF-PURCHASE)
        (asserts! (not (verify-design-ownership tx-sender design-id)) ERR-ALREADY-EXISTS)
        (try! (stx-transfer? creator-payment tx-sender (get creator-principal design-info)))
        (try! (stx-transfer? commission-amount tx-sender (as-contract tx-sender)))
        (map-set purchased-design-access {customer: tx-sender, design: design-id} true)
        (map-set transaction-ledger assigned-order-id {
            customer-principal: tx-sender,
            vendor-principal: (get creator-principal design-info),
            design-reference: (some design-id),
            transaction-category: TRANSACTION-DESIGN-PURCHASE,
            payment-total-microstacks: (get price-in-microstacks design-info),
            order-status: STATUS-COMPLETED,
            initiated-at-block: block-height,
            finalized-at-block: (some block-height),
            customer-notes: "Design purchase"
        })
        (map-set design-catalog design-id (merge design-info {
            total-purchases: (+ (get total-purchases design-info) u1)
        }))
        (var-set total-platform-earnings (+ (var-get total-platform-earnings) commission-amount))
        (var-set next-available-order-id (+ assigned-order-id u1))
        (ok assigned-order-id)
    )
)

;; Request printing service without a marketplace design
(define-public (request-custom-print
    (printer-principal principal)
    (estimated-price-microstacks uint)
    (project-notes (string-ascii 256))
)
    (let (
        (printer-info (unwrap! (map-get? printer-service-registry printer-principal) ERR-NOT-FOUND))
        (assigned-order-id (var-get next-available-order-id))
    )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (get is-accepting-work printer-info) ERR-INVALID-STATUS)
        (asserts! (not (is-eq tx-sender printer-principal)) ERR-SELF-PURCHASE)
        (asserts! (is-valid-string project-notes) ERR-INVALID-INPUT)
        (asserts! (> estimated-price-microstacks u0) ERR-INVALID-PRICE)
        (map-set transaction-ledger assigned-order-id {
            customer-principal: tx-sender,
            vendor-principal: printer-principal,
            design-reference: none,
            transaction-category: TRANSACTION-PRINT-SERVICE,
            payment-total-microstacks: estimated-price-microstacks,
            order-status: STATUS-PENDING,
            initiated-at-block: block-height,
            finalized-at-block: none,
            customer-notes: (sanitize-notes project-notes)
        })
        (var-set next-available-order-id (+ assigned-order-id u1))
        (ok assigned-order-id)
    )
)

;; Request printing service using a purchased marketplace design
(define-public (request-print-with-design
    (printer-principal principal)
    (design-id uint)
    (estimated-price-microstacks uint)
    (project-notes (string-ascii 256))
)
    (let (
        (printer-info (unwrap! (map-get? printer-service-registry printer-principal) ERR-NOT-FOUND))
        (assigned-order-id (var-get next-available-order-id))
    )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (get is-accepting-work printer-info) ERR-INVALID-STATUS)
        (asserts! (not (is-eq tx-sender printer-principal)) ERR-SELF-PURCHASE)
        (asserts! (buyer-owns-design tx-sender design-id) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-string project-notes) ERR-INVALID-INPUT)
        (asserts! (> estimated-price-microstacks u0) ERR-INVALID-PRICE)
        (map-set transaction-ledger assigned-order-id {
            customer-principal: tx-sender,
            vendor-principal: printer-principal,
            design-reference: (some design-id),
            transaction-category: TRANSACTION-PRINT-SERVICE,
            payment-total-microstacks: estimated-price-microstacks,
            order-status: STATUS-PENDING,
            initiated-at-block: block-height,
            finalized-at-block: none,
            customer-notes: (sanitize-notes project-notes)
        })
        (var-set next-available-order-id (+ assigned-order-id u1))
        (ok assigned-order-id)
    )
)

;; Service provider updates the status of a print order
(define-public (update-order-status (order-id uint) (new-status uint))
    (let ((order-info (unwrap! (map-get? transaction-ledger order-id) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq tx-sender (get vendor-principal order-info)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (and (>= new-status STATUS-PENDING) (<= new-status STATUS-DISPUTED)) ERR-INVALID-STATUS)
        (map-set transaction-ledger order-id (merge order-info {
            order-status: new-status,
            finalized-at-block: (if (is-eq new-status STATUS-COMPLETED) 
                            (some block-height) 
                            (get finalized-at-block order-info))
        }))
        (if (is-eq new-status STATUS-COMPLETED)
            (let ((printer-info (unwrap! (map-get? printer-service-registry (get vendor-principal order-info)) ERR-NOT-FOUND)))
                (map-set printer-service-registry (get vendor-principal order-info) (merge printer-info {
                    fulfilled-orders: (+ (get fulfilled-orders printer-info) u1)
                }))
            )
            true
        )
        (ok true)
    )
)

;; Customer completes payment for an in-progress print order
(define-public (complete-print-payment (order-id uint))
    (let (
        (order-info (unwrap! (map-get? transaction-ledger order-id) ERR-NOT-FOUND))
        (commission-amount (/ (* (get payment-total-microstacks order-info) (var-get platform-commission-rate)) u10000))
        (printer-payment (- (get payment-total-microstacks order-info) commission-amount))
    )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq tx-sender (get customer-principal order-info)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get order-status order-info) STATUS-IN-PROGRESS) ERR-INVALID-STATUS)
        (try! (stx-transfer? printer-payment tx-sender (get vendor-principal order-info)))
        (try! (stx-transfer? commission-amount tx-sender (as-contract tx-sender)))
        (map-set transaction-ledger order-id (merge order-info {
            order-status: STATUS-COMPLETED,
            finalized-at-block: (some block-height)
        }))
        (var-set total-platform-earnings (+ (var-get total-platform-earnings) commission-amount))
        (ok true)
    )
)

;; Customer rates a purchased design (1-5 stars)
(define-public (rate-design (design-id uint) (rating uint))
    (let ((design-info (unwrap! (map-get? design-catalog design-id) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (verify-design-ownership tx-sender design-id) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (and (>= rating min-rating-value) (<= rating max-rating-value)) ERR-INVALID-RATING)
        (asserts! (is-none (fetch-customer-design-rating tx-sender design-id)) ERR-ALREADY-RATED)
        (map-set customer-design-feedback {customer: tx-sender, design: design-id} rating)
        (let (
            (current-rating-count (get rating-count design-info))
            (current-average (get average-rating-hundredths design-info))
            (new-rating-count (+ current-rating-count u1))
            (scaled-new-rating (* rating rating-scale-multiplier))
            (new-average (/ (+ (* current-average current-rating-count) scaled-new-rating) new-rating-count))
        )
            (map-set design-catalog design-id (merge design-info {
                average-rating-hundredths: new-average,
                rating-count: new-rating-count
            }))
        )
        (ok true)
    )
)

;; Customer rates a service provider after order completion (1-5 stars)
(define-public (rate-printer (printer-principal principal) (order-id uint) (rating uint))
    (let (
        (order-info (unwrap! (map-get? transaction-ledger order-id) ERR-NOT-FOUND))
        (printer-info (unwrap! (map-get? printer-service-registry printer-principal) ERR-NOT-FOUND))
    )
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (is-eq tx-sender (get customer-principal order-info)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (and (is-eq (get vendor-principal order-info) printer-principal) 
                      (is-eq (get order-status order-info) STATUS-COMPLETED)) ERR-ORDER-NOT-COMPLETED)
        (asserts! (and (>= rating min-rating-value) (<= rating max-rating-value)) ERR-INVALID-RATING)
        (asserts! (is-none (fetch-customer-printer-rating tx-sender printer-principal)) ERR-ALREADY-RATED)
        (map-set customer-printer-feedback {customer: tx-sender, printer: printer-principal} rating)
        (let (
            (current-rating-count (get rating-count printer-info))
            (current-average (get average-rating-hundredths printer-info))
            (new-rating-count (+ current-rating-count u1))
            (scaled-new-rating (* rating rating-scale-multiplier))
            (new-average (/ (+ (* current-average current-rating-count) scaled-new-rating) new-rating-count))
        )
            (map-set printer-service-registry printer-principal (merge printer-info {
                average-rating-hundredths: new-average,
                rating-count: new-rating-count
            }))
        )
        (ok true)
    )
)

;; Administrator withdraws accumulated platform commission fees
(define-public (withdraw-earnings (withdrawal-amount uint))
    (let ((available-balance (stx-get-balance (as-contract tx-sender))))
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= withdrawal-amount available-balance) ERR-INSUFFICIENT-FUNDS)
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender contract-administrator)))
        (ok true)
    )
)