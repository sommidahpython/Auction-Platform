(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_AUCTION_NOT_FOUND (err u101))
(define-constant ERR_AUCTION_ENDED (err u102))
(define-constant ERR_AUCTION_ACTIVE (err u103))
(define-constant ERR_BID_TOO_LOW (err u104))
(define-constant ERR_SELF_BID (err u105))
(define-constant ERR_INSUFFICIENT_FUNDS (err u106))
(define-constant ERR_WITHDRAWAL_FAILED (err u107))
(define-constant ERR_INVALID_DURATION (err u108))
(define-constant ERR_INVALID_START_PRICE (err u109))
(define-constant ERR_RESERVE_NOT_MET (err u110))
(define-constant ERR_ALREADY_WATCHING (err u111))
(define-constant ERR_NOT_WATCHING (err u112))
(define-constant ERR_BUY_NOW_UNAVAILABLE (err u113))
(define-constant ERR_INVALID_BUY_NOW (err u114))
(define-constant ERR_METADATA_NOT_FOUND (err u115))

(define-data-var auction-counter uint u0)
(define-constant EXTENSION_THRESHOLD u10)
(define-constant EXTENSION_BLOCKS u20)

(define-map auctions uint {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    start-price: uint,
    reserve-price: uint,
    current-price: uint,
    highest-bidder: (optional principal),
    start-block: uint,
    end-block: uint,
    active: bool,
    ended: bool,
    buy-now-price: (optional uint)
})

(define-map bids {auction-id: uint, bidder: principal} uint)
(define-map bidder-balances principal uint)
(define-map auction-funds uint uint)
(define-map watchlist {watcher: principal, auction-id: uint} {
    watched-at-block: uint,
    last-price-notified: uint
})
(define-map auction-watchers uint uint)
(define-map user-notifications {user: principal, auction-id: uint} {
    notification-type: (string-ascii 20),
    block-height: uint,
    price: uint
})

(define-read-only (get-auction-counter)
    (var-get auction-counter))

(define-read-only (get-auction (auction-id uint))
    (map-get? auctions auction-id))

(define-read-only (get-bid (auction-id uint) (bidder principal))
    (map-get? bids {auction-id: auction-id, bidder: bidder}))

(define-read-only (get-bidder-balance (bidder principal))
    (default-to u0 (map-get? bidder-balances bidder)))

(define-read-only (get-auction-funds (auction-id uint))
    (default-to u0 (map-get? auction-funds auction-id)))

(define-read-only (is-auction-active (auction-id uint))
    (match (map-get? auctions auction-id)
        auction (and 
            (get active auction)
            (not (get ended auction))
            (<= stacks-block-height (get end-block auction)))
        false))

(define-read-only (is-auction-ended (auction-id uint))
    (match (map-get? auctions auction-id)
        auction (or 
            (get ended auction)
            (> stacks-block-height (get end-block auction)))
        false))

(define-read-only (is-reserve-met (auction-id uint))
    (match (map-get? auctions auction-id)
        auction (>= (get current-price auction) (get reserve-price auction))
        false))

(define-read-only (needs-extension (auction-id uint))
    (match (map-get? auctions auction-id)
        auction (let ((blocks-remaining (- (get end-block auction) stacks-block-height)))
            (and 
                (get active auction)
                (<= blocks-remaining EXTENSION_THRESHOLD)
                (> blocks-remaining u0)))
        false))

(define-read-only (get-extension-info (auction-id uint))
    (ok {
        extension-threshold: EXTENSION_THRESHOLD,
        extension-blocks: EXTENSION_BLOCKS,
        needs-extension: (needs-extension auction-id)
    }))

(define-read-only (is-watching (watcher principal) (auction-id uint))
    (is-some (map-get? watchlist {watcher: watcher, auction-id: auction-id})))

(define-read-only (get-watchlist-entry (watcher principal) (auction-id uint))
    (map-get? watchlist {watcher: watcher, auction-id: auction-id}))

(define-read-only (get-auction-watcher-count (auction-id uint))
    (default-to u0 (map-get? auction-watchers auction-id)))

(define-read-only (get-user-notification (user principal) (auction-id uint))
    (map-get? user-notifications {user: user, auction-id: auction-id}))

(define-public (create-auction 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (start-price uint)
    (reserve-price uint)
    (duration uint)
    (buy-now-price (optional uint)))
    (let ((auction-id (+ (var-get auction-counter) u1))
          (end-block (+ stacks-block-height duration)))
        (asserts! (> start-price u0) ERR_INVALID_START_PRICE)
        (asserts! (>= reserve-price start-price) ERR_INVALID_START_PRICE)
        (asserts! (> duration u0) ERR_INVALID_DURATION)
        (match buy-now-price bn
            (asserts! (>= bn reserve-price) ERR_INVALID_BUY_NOW)
            true)
        (map-set auctions auction-id {
            creator: tx-sender,
            title: title,
            description: description,
            start-price: start-price,
            reserve-price: reserve-price,
            current-price: start-price,
            highest-bidder: none,
            start-block: stacks-block-height,
            end-block: end-block,
            active: true,
            ended: false,
            buy-now-price: buy-now-price
        })
        (var-set auction-counter auction-id)
        (ok auction-id)))

(define-public (place-bid (auction-id uint) (bid-amount uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
          (current-balance (get-bidder-balance tx-sender)))
        (asserts! (is-auction-active auction-id) ERR_AUCTION_ENDED)
        (asserts! (not (is-eq tx-sender (get creator auction))) ERR_SELF_BID)
        (asserts! (>= (+ current-balance (stx-get-balance tx-sender)) bid-amount) ERR_INSUFFICIENT_FUNDS)
        (asserts! (> bid-amount (get current-price auction)) ERR_BID_TOO_LOW)
        
        (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
        
        (match (get highest-bidder auction)
            previous-bidder (let ((previous-bid (get current-price auction)))
                (map-set bidder-balances previous-bidder 
                    (+ (get-bidder-balance previous-bidder) previous-bid)))
            true)
        
        (let ((extended-auction (if (needs-extension auction-id)
                (merge auction {
                    current-price: bid-amount,
                    highest-bidder: (some tx-sender),
                    end-block: (+ (get end-block auction) EXTENSION_BLOCKS)
                })
                (merge auction {
                    current-price: bid-amount,
                    highest-bidder: (some tx-sender)
                }))))
            (map-set auctions auction-id extended-auction)
            (map-set bids {auction-id: auction-id, bidder: tx-sender} bid-amount)
            (map-set auction-funds auction-id bid-amount)
            (ok true))))

(define-public (end-auction (auction-id uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND)))
        (asserts! (is-auction-ended auction-id) ERR_AUCTION_ACTIVE)
        (asserts! (not (get ended auction)) ERR_AUCTION_ENDED)
        
        (map-set auctions auction-id (merge auction {
            active: false,
            ended: true
        }))
        
        (match (get highest-bidder auction)
            winner (if (is-reserve-met auction-id)
                (let ((winning-amount (get current-price auction)))
                    (try! (as-contract (stx-transfer? winning-amount tx-sender (get creator auction))))
                    (map-delete auction-funds auction-id))
                (let ((winning-amount (get current-price auction)))
                    (map-set bidder-balances winner 
                        (+ (get-bidder-balance winner) winning-amount))
                    (map-delete auction-funds auction-id)))
            true)
        
        (ok true)))

(define-public (withdraw-funds)
    (let ((balance (get-bidder-balance tx-sender)))
        (asserts! (> balance u0) ERR_INSUFFICIENT_FUNDS)
        (map-delete bidder-balances tx-sender)
        (try! (as-contract (stx-transfer? balance tx-sender tx-sender)))
        (ok balance)))

(define-public (emergency-end-auction (auction-id uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get creator auction)) ERR_NOT_AUTHORIZED)
        (asserts! (get active auction) ERR_AUCTION_ENDED)
        
        (map-set auctions auction-id (merge auction {
            active: false,
            ended: true,
            end-block: stacks-block-height
        }))
        
        (match (get highest-bidder auction)
            winner (if (is-reserve-met auction-id)
                (let ((winning-amount (get current-price auction)))
                    (try! (as-contract (stx-transfer? winning-amount tx-sender (get creator auction))))
                    (map-delete auction-funds auction-id))
                (let ((winning-amount (get current-price auction)))
                    (map-set bidder-balances winner 
                        (+ (get-bidder-balance winner) winning-amount))
                    (map-delete auction-funds auction-id)))
            true)
        
        (ok true)))

(define-public (buy-now (auction-id uint) (amount uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
          (bn (unwrap! (get buy-now-price auction) ERR_BUY_NOW_UNAVAILABLE)))
        (asserts! (is-auction-active auction-id) ERR_AUCTION_ENDED)
        (asserts! (is-eq amount bn) ERR_INVALID_BUY_NOW)
        (try! (stx-transfer? amount tx-sender (get creator auction)))
        (match (get highest-bidder auction)
            previous-bidder (let ((previous-bid (get current-price auction)))
                (map-set bidder-balances previous-bidder 
                    (+ (get-bidder-balance previous-bidder) previous-bid)))
            true)
        (map-set auctions auction-id (merge auction {
            current-price: amount,
            highest-bidder: (some tx-sender),
            active: false,
            ended: true,
            end-block: stacks-block-height
        }))
        (map-delete auction-funds auction-id)
        (ok true)))

(define-read-only (get-auction-status (auction-id uint))
    (match (map-get? auctions auction-id)
        auction (ok {
            auction-id: auction-id,
            title: (get title auction),
            creator: (get creator auction),
            current-price: (get current-price auction),
            reserve-price: (get reserve-price auction),
            reserve-met: (is-reserve-met auction-id),
            highest-bidder: (get highest-bidder auction),
            blocks-remaining: (if (> (get end-block auction) stacks-block-height)
                (- (get end-block auction) stacks-block-height)
                u0),
            will-extend: (needs-extension auction-id),
            active: (is-auction-active auction-id),
            ended: (is-auction-ended auction-id)
        })
        ERR_AUCTION_NOT_FOUND))

(define-read-only (get-my-auctions)
    (ok u0))

(define-read-only (get-active-auctions) 
    (ok u0))

(define-public (bid-on-multiple (auction-ids (list 10 uint)) (bid-amounts (list 10 uint)))
    (ok true))

(define-public (watch-auction (auction-id uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
          (current-price (get current-price auction))
          (watcher-key {watcher: tx-sender, auction-id: auction-id}))
        (asserts! (not (is-watching tx-sender auction-id)) ERR_ALREADY_WATCHING)
        (map-set watchlist watcher-key {
            watched-at-block: stacks-block-height,
            last-price-notified: current-price
        })
        (map-set auction-watchers auction-id
            (+ (get-auction-watcher-count auction-id) u1))
        (ok true)))

(define-public (unwatch-auction (auction-id uint))
    (let ((watcher-key {watcher: tx-sender, auction-id: auction-id}))
        (asserts! (is-watching tx-sender auction-id) ERR_NOT_WATCHING)
        (map-delete watchlist watcher-key)
        (map-set auction-watchers auction-id
            (if (> (get-auction-watcher-count auction-id) u0)
                (- (get-auction-watcher-count auction-id) u1)
                u0))
        (ok true)))

(define-public (notify-price-change (auction-id uint) (new-price uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
          (notification-key {user: tx-sender, auction-id: auction-id}))
        (asserts! (is-watching tx-sender auction-id) ERR_NOT_WATCHING)
        (asserts! (> new-price u0) ERR_BID_TOO_LOW)
        (map-set user-notifications notification-key {
            notification-type: "price-change",
            block-height: stacks-block-height,
            price: new-price
        })
        (ok true)))

(define-public (notify-outbid (auction-id uint) (new-bidder principal) (new-price uint))
    (let ((auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
          (notification-key {user: tx-sender, auction-id: auction-id}))
        (asserts! (is-watching tx-sender auction-id) ERR_NOT_WATCHING)
        (asserts! (> new-price u0) ERR_BID_TOO_LOW)
        (map-set user-notifications notification-key {
            notification-type: "outbid",
            block-height: stacks-block-height,
            price: new-price
        })
        (ok true)))

(define-public (clear-notification (auction-id uint))
    (let ((notification-key {user: tx-sender, auction-id: auction-id}))
        (map-delete user-notifications notification-key)
        (ok true)))

(define-map auction-metadata {auction-id: uint, key: (string-ascii 32)} (string-ascii 200))
(define-map metadata-count uint uint)

(define-read-only (get-metadata (auction-id uint) (key (string-ascii 32)))
    (map-get? auction-metadata {auction-id: auction-id, key: key}))

(define-read-only (get-metadata-count (auction-id uint))
    (default-to u0 (map-get? metadata-count auction-id)))

(define-public (set-metadata (auction-id uint) (key (string-ascii 32)) (value (string-ascii 200)))
    (let (
        (auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
        (existing (map-get? auction-metadata {auction-id: auction-id, key: key}))
        (count (default-to u0 (map-get? metadata-count auction-id)))
    )
        (asserts! (is-eq tx-sender (get creator auction)) ERR_NOT_AUTHORIZED)
        (map-set auction-metadata {auction-id: auction-id, key: key} value)
        (if (is-some existing)
            (ok true)
            (begin
                (map-set metadata-count auction-id (+ count u1))
                (ok true)))))

(define-public (delete-metadata (auction-id uint) (key (string-ascii 32)))
    (let (
        (auction (unwrap! (map-get? auctions auction-id) ERR_AUCTION_NOT_FOUND))
        (existing (map-get? auction-metadata {auction-id: auction-id, key: key}))
        (count (default-to u0 (map-get? metadata-count auction-id)))
    )
        (asserts! (is-eq tx-sender (get creator auction)) ERR_NOT_AUTHORIZED)
        (asserts! (is-some existing) ERR_METADATA_NOT_FOUND)
        (map-delete auction-metadata {auction-id: auction-id, key: key})
        (if (> count u0)
            (begin
                (map-set metadata-count auction-id (- count u1))
                (ok true))
            (ok true))))
