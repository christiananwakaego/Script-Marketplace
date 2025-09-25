;; Decentralized Script Marketplace Smart Contract
;; Allows writers to sell scripts with automated licensing and royalty distribution

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-SCRIPT-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u102))
(define-constant ERR-SCRIPT-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-LICENSE-TYPE (err u104))
(define-constant ERR-LICENSE-EXPIRED (err u105))
(define-constant ERR-SCRIPT-NOT-ACTIVE (err u106))
(define-constant ERR-INVALID-PRICE (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))
(define-constant ERR-ALREADY-PURCHASED (err u109))
(define-constant ERR-INVALID-ROYALTY-RATE (err u110))
(define-constant ERR-INVALID-INPUT (err u111))
(define-constant ERR-INVALID-RATING (err u112))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant PLATFORM-FEE-RATE u250) ;; 2.5% platform fee (250/10000)
(define-constant MAX-ROYALTY-RATE u1000) ;; 10% maximum royalty rate
(define-constant SECONDS-PER-DAY u86400)

;; License type constants
(define-constant LICENSE-PERSONAL u1)
(define-constant LICENSE-COMMERCIAL u2)
(define-constant LICENSE-EXCLUSIVE u3)
(define-constant LICENSE-UNLIMITED u4)

;; Data variables for contract management
(define-data-var next-script-id uint u1)
(define-data-var platform-treasury principal CONTRACT-OWNER)

;; Script metadata structure
(define-map scripts
    uint ;; script-id
    {
        author: principal,
        title: (string-utf8 100),
        description: (string-utf8 500),
        genre: (string-utf8 50),
        ipfs-hash: (string-ascii 64), ;; IPFS hash for script content
        personal-price: uint,
        commercial-price: uint,
        exclusive-price: uint,
        royalty-rate: uint, ;; Basis points (100 = 1%)
        is-active: bool,
        created-at: uint,
        total-sales: uint
    }
)

;; License purchases tracking
(define-map licenses
    {script-id: uint, buyer: principal, license-type: uint}
    {
        purchase-date: uint,
        expiry-date: (optional uint),
        is-active: bool,
        amount-paid: uint
    }
)

;; Author earnings tracking
(define-map author-earnings
    principal
    {
        total-earned: uint,
        withdrawable: uint,
        total-withdrawn: uint
    }
)

;; Platform statistics
(define-map platform-stats
    (string-ascii 20)
    uint
)

;; Script reviews and ratings
(define-map script-reviews
    {script-id: uint, reviewer: principal}
    {
        rating: uint, ;; 1-5 stars
        review: (string-utf8 300),
        timestamp: uint
    }
)

;; Helper function to validate string input (non-empty)
(define-private (is-valid-string-utf8 (input (string-utf8 500)))
    (> (len input) u0)
)

;; Helper function to validate ASCII string input (non-empty and proper format)
(define-private (is-valid-ascii-string (input (string-ascii 64)))
    (and 
        (> (len input) u0)
        (<= (len input) u64)
    )
)

;; Helper function to validate IPFS hash format (basic validation)
(define-private (is-valid-ipfs-hash (hash (string-ascii 64)))
    (and 
        (>= (len hash) u44) ;; Minimum IPFS hash length
        (<= (len hash) u64) ;; Maximum length we support
        (> (len hash) u0)
    )
)

;; Helper function to validate principal (not contract address)
(define-private (is-valid-principal (addr principal))
    (not (is-eq addr (as-contract tx-sender)))
)

;; Helper function to validate license type
(define-private (is-valid-license-type (license-type uint))
    (or 
        (is-eq license-type LICENSE-PERSONAL)
        (is-eq license-type LICENSE-COMMERCIAL)
        (is-eq license-type LICENSE-EXCLUSIVE)
        (is-eq license-type LICENSE-UNLIMITED)
    )
)

;; Helper function to validate rating (1-5 stars)
(define-private (is-valid-rating (rating uint))
    (and (>= rating u1) (<= rating u5))
)

;; Helper function to get price based on license type
(define-private (get-script-price (script-id uint) (license-type uint))
    (match (map-get? scripts script-id)
        script-data
        (if (is-eq license-type LICENSE-PERSONAL)
            (ok (get personal-price script-data))
            (if (is-eq license-type LICENSE-COMMERCIAL)
                (ok (get commercial-price script-data))
                (if (or (is-eq license-type LICENSE-EXCLUSIVE) 
                        (is-eq license-type LICENSE-UNLIMITED))
                    (ok (get exclusive-price script-data))
                    ERR-INVALID-LICENSE-TYPE
                )
            )
        )
        ERR-SCRIPT-NOT-FOUND
    )
)

;; Helper function to calculate platform fee
(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM-FEE-RATE) u10000)
)

;; Helper function to calculate author payment
(define-private (calculate-author-payment (amount uint))
    (- amount (calculate-platform-fee amount))
)

;; Helper function to update author earnings
(define-private (update-author-earnings (author principal) (amount uint))
    (let ((current-earnings (default-to {total-earned: u0, withdrawable: u0, total-withdrawn: u0}
                                      (map-get? author-earnings author))))
        (map-set author-earnings author
            {
                total-earned: (+ (get total-earned current-earnings) amount),
                withdrawable: (+ (get withdrawable current-earnings) amount),
                total-withdrawn: (get total-withdrawn current-earnings)
            }
        )
    )
)

;; Public function to list a new script
(define-public (list-script 
    (title (string-utf8 100))
    (description (string-utf8 500))
    (genre (string-utf8 50))
    (ipfs-hash (string-ascii 64))
    (personal-price uint)
    (commercial-price uint)
    (exclusive-price uint)
    (royalty-rate uint))
    (let ((script-id (var-get next-script-id)))
        ;; Input validation
        (asserts! (is-valid-string-utf8 title) ERR-INVALID-INPUT)
        (asserts! (is-valid-string-utf8 description) ERR-INVALID-INPUT)
        (asserts! (is-valid-string-utf8 genre) ERR-INVALID-INPUT)
        (asserts! (is-valid-ipfs-hash ipfs-hash) ERR-INVALID-INPUT)
        
        ;; Price validation
        (asserts! (> personal-price u0) ERR-INVALID-PRICE)
        (asserts! (> commercial-price u0) ERR-INVALID-PRICE)
        (asserts! (> exclusive-price u0) ERR-INVALID-PRICE)
        (asserts! (<= royalty-rate MAX-ROYALTY-RATE) ERR-INVALID-ROYALTY-RATE)
        (asserts! (is-none (map-get? scripts script-id)) ERR-SCRIPT-ALREADY-EXISTS)
        
        (map-set scripts script-id
            {
                author: tx-sender,
                title: title,
                description: description,
                genre: genre,
                ipfs-hash: ipfs-hash,
                personal-price: personal-price,
                commercial-price: commercial-price,
                exclusive-price: exclusive-price,
                royalty-rate: royalty-rate,
                is-active: true,
                created-at: block-height,
                total-sales: u0
            }
        )
        
        (var-set next-script-id (+ script-id u1))
        (ok script-id)
    )
)

;; Public function to purchase a script license
(define-public (purchase-license (script-id uint) (license-type uint))
    (let (
        (script-data (unwrap! (map-get? scripts script-id) ERR-SCRIPT-NOT-FOUND))
        (price (unwrap! (get-script-price script-id license-type) ERR-INVALID-LICENSE-TYPE))
        (platform-fee (calculate-platform-fee price))
        (author-payment (calculate-author-payment price))
        (license-key {script-id: script-id, buyer: tx-sender, license-type: license-type})
    )
        (asserts! (get is-active script-data) ERR-SCRIPT-NOT-ACTIVE)
        (asserts! (is-valid-license-type license-type) ERR-INVALID-LICENSE-TYPE)
        (asserts! (is-none (map-get? licenses license-key)) ERR-ALREADY-PURCHASED)
        
        ;; Transfer payment from buyer to contract
        (unwrap! (stx-transfer? price tx-sender (as-contract tx-sender)) ERR-TRANSFER-FAILED)
        
        ;; Transfer author payment
        (unwrap! (as-contract (stx-transfer? author-payment tx-sender (get author script-data))) ERR-TRANSFER-FAILED)
        
        ;; Transfer platform fee to treasury
        (unwrap! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-treasury))) ERR-TRANSFER-FAILED)
        
        ;; Record the license purchase
        (map-set licenses license-key
            {
                purchase-date: block-height,
                expiry-date: (if (or (is-eq license-type LICENSE-EXCLUSIVE) 
                                   (is-eq license-type LICENSE-UNLIMITED))
                               none
                               (some (+ block-height (* u365 SECONDS-PER-DAY)))), ;; 1 year for personal/commercial
                is-active: true,
                amount-paid: price
            }
        )
        
        ;; Update script sales count
        (map-set scripts script-id
            (merge script-data {total-sales: (+ (get total-sales script-data) u1)})
        )
        
        ;; Update author earnings
        (update-author-earnings (get author script-data) author-payment)
        
        (ok true)
    )
)

;; Public function for authors to withdraw earnings
(define-public (withdraw-earnings)
    (let ((earnings (unwrap! (map-get? author-earnings tx-sender) ERR-UNAUTHORIZED-ACCESS)))
        (asserts! (> (get withdrawable earnings) u0) ERR-INSUFFICIENT-PAYMENT)
        
        (unwrap! (as-contract (stx-transfer? (get withdrawable earnings) tx-sender tx-sender)) ERR-TRANSFER-FAILED)
        
        (map-set author-earnings tx-sender
            {
                total-earned: (get total-earned earnings),
                withdrawable: u0,
                total-withdrawn: (+ (get total-withdrawn earnings) (get withdrawable earnings))
            }
        )
        
        (ok (get withdrawable earnings))
    )
)

;; Public function to update script status
(define-public (update-script-status (script-id uint) (is-active bool))
    (let ((script-data (unwrap! (map-get? scripts script-id) ERR-SCRIPT-NOT-FOUND)))
        (asserts! (is-eq tx-sender (get author script-data)) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set scripts script-id
            (merge script-data {is-active: is-active})
        )
        
        (ok true)
    )
)

;; Public function to add script review
(define-public (add-review (script-id uint) (rating uint) (review (string-utf8 300)))
    (let (
        (script-data (unwrap! (map-get? scripts script-id) ERR-SCRIPT-NOT-FOUND))
        (review-key {script-id: script-id, reviewer: tx-sender})
        (has-license (is-some (map-get? licenses {script-id: script-id, buyer: tx-sender, license-type: LICENSE-PERSONAL})))
    )
        (asserts! (get is-active script-data) ERR-SCRIPT-NOT-ACTIVE)
        (asserts! (is-valid-rating rating) ERR-INVALID-RATING)
        (asserts! (is-valid-string-utf8 review) ERR-INVALID-INPUT)
        (asserts! has-license ERR-UNAUTHORIZED-ACCESS) ;; Only license holders can review
        
        (map-set script-reviews review-key
            {
                rating: rating,
                review: review,
                timestamp: block-height
            }
        )
        
        (ok true)
    )
)

;; Public function to update platform treasury (only contract owner)
(define-public (update-platform-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-principal new-treasury) ERR-INVALID-INPUT)
        (var-set platform-treasury new-treasury)
        (ok true)
    )
)

;; Read-only function to get script details
(define-read-only (get-script-details (script-id uint))
    (map-get? scripts script-id)
)

;; Read-only function to check license status
(define-read-only (get-license-status (script-id uint) (buyer principal) (license-type uint))
    (match (map-get? licenses {script-id: script-id, buyer: buyer, license-type: license-type})
        license-data
        (let ((is-expired (match (get expiry-date license-data)
                            expiry (> block-height expiry)
                            false)))
            (some {
                is-valid: (and (get is-active license-data) (not is-expired)),
                purchase-date: (get purchase-date license-data),
                expiry-date: (get expiry-date license-data),
                amount-paid: (get amount-paid license-data)
            })
        )
        none
    )
)

;; Read-only function to get author earnings
(define-read-only (get-author-earnings (author principal))
    (map-get? author-earnings author)
)

;; Read-only function to get script review
(define-read-only (get-script-review (script-id uint) (reviewer principal))
    (map-get? script-reviews {script-id: script-id, reviewer: reviewer})
)

;; Read-only function to verify license validity
(define-read-only (verify-license (script-id uint) (buyer principal) (license-type uint))
    (match (get-license-status script-id buyer license-type)
        license-status (get is-valid license-status)
        false
    )
)

;; Read-only function to get next script ID
(define-read-only (get-next-script-id)
    (var-get next-script-id)
)

;; Read-only function to get platform treasury
(define-read-only (get-platform-treasury)
    (var-get platform-treasury)
)