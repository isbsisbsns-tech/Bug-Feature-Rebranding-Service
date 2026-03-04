;; title: crash-to-easter-egg-converter
;; version: 1.0.0
;; summary: Transforms application crashes into delightful easter egg moments
;; description: This contract maintains a registry of crash patterns and their creative
;;              reinterpretations, allowing developers to present unexpected behavior
;;              as intentional user surprises with blockchain-based transparency.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CRASH-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-CONVERTED (err u102))
(define-constant ERR-INVALID-RATING (err u103))
(define-constant ERR-ALREADY-RATED (err u104))
(define-constant ERR-EMPTY-DESCRIPTION (err u105))
(define-constant ERR-INVALID-SEVERITY (err u106))
(define-constant MAX-RATING u10)
(define-constant MIN-RATING u1)

;; Data Variables
(define-data-var crash-counter uint u0)
(define-data-var total-conversions uint u0)
(define-data-var total-ratings uint u0)
(define-data-var conversion-enabled bool true)

;; Data Maps
;; Stores crash event details
(define-map crash-registry
  { crash-id: uint }
  {
    reporter: principal,
    crash-description: (string-ascii 256),
    severity: uint,
    timestamp: uint,
    is-converted: bool
  }
)

;; Stores easter egg conversions
(define-map easter-egg-conversions
  { crash-id: uint }
  {
    converter: principal,
    easter-egg-narrative: (string-ascii 256),
    conversion-timestamp: uint,
    creativity-score: uint,
    total-votes: uint
  }
)

;; Tracks user ratings for conversions
(define-map conversion-ratings
  { crash-id: uint, rater: principal }
  { rating: uint, rated-at: uint }
)

;; Tracks conversion statistics per user
(define-map user-conversion-stats
  { user: principal }
  {
    total-crashes-reported: uint,
    total-conversions-made: uint,
    average-creativity-score: uint
  }
)

;; Public Functions

;; Register a new crash event
(define-public (register-crash (description (string-ascii 256)) (severity uint))
  (let
    (
      (crash-id (+ (var-get crash-counter) u1))
      (current-stats (default-to 
        { total-crashes-reported: u0, total-conversions-made: u0, average-creativity-score: u0 }
        (map-get? user-conversion-stats { user: tx-sender })
      ))
    )
    (asserts! (> (len description) u0) ERR-EMPTY-DESCRIPTION)
    (asserts! (and (>= severity u1) (<= severity u5)) ERR-INVALID-SEVERITY)
    
    ;; Store crash details
    (map-set crash-registry
      { crash-id: crash-id }
      {
        reporter: tx-sender,
        crash-description: description,
        severity: severity,
        timestamp: stacks-block-height,
        is-converted: false
      }
    )
    
    ;; Update user statistics
    (map-set user-conversion-stats
      { user: tx-sender }
      (merge current-stats { total-crashes-reported: (+ (get total-crashes-reported current-stats) u1) })
    )
    
    ;; Increment counter
    (var-set crash-counter crash-id)
    (ok crash-id)
  )
)

;; Convert a crash to an easter egg narrative
(define-public (convert-to-easter-egg (crash-id uint) (narrative (string-ascii 256)))
  (let
    (
      (crash-data (unwrap! (map-get? crash-registry { crash-id: crash-id }) ERR-CRASH-NOT-FOUND))
      (current-stats (default-to 
        { total-crashes-reported: u0, total-conversions-made: u0, average-creativity-score: u0 }
        (map-get? user-conversion-stats { user: tx-sender })
      ))
    )
    (asserts! (var-get conversion-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-converted crash-data)) ERR-ALREADY-CONVERTED)
    (asserts! (> (len narrative) u0) ERR-EMPTY-DESCRIPTION)
    
    ;; Create easter egg conversion
    (map-set easter-egg-conversions
      { crash-id: crash-id }
      {
        converter: tx-sender,
        easter-egg-narrative: narrative,
        conversion-timestamp: stacks-block-height,
        creativity-score: u0,
        total-votes: u0
      }
    )
    
    ;; Mark crash as converted
    (map-set crash-registry
      { crash-id: crash-id }
      (merge crash-data { is-converted: true })
    )
    
    ;; Update user statistics
    (map-set user-conversion-stats
      { user: tx-sender }
      (merge current-stats { total-conversions-made: (+ (get total-conversions-made current-stats) u1) })
    )
    
    ;; Increment total conversions
    (var-set total-conversions (+ (var-get total-conversions) u1))
    (ok true)
  )
)

;; Rate a conversion's creativity
(define-public (rate-conversion (crash-id uint) (rating uint))
  (let
    (
      (conversion (unwrap! (map-get? easter-egg-conversions { crash-id: crash-id }) ERR-CRASH-NOT-FOUND))
      (existing-rating (map-get? conversion-ratings { crash-id: crash-id, rater: tx-sender }))
    )
    (asserts! (and (>= rating MIN-RATING) (<= rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (is-none existing-rating) ERR-ALREADY-RATED)
    
    ;; Store the rating
    (map-set conversion-ratings
      { crash-id: crash-id, rater: tx-sender }
      { rating: rating, rated-at: stacks-block-height }
    )
    
    ;; Update conversion scores
    (let
      (
        (new-total-votes (+ (get total-votes conversion) u1))
        (new-creativity-score (/ (+ (* (get creativity-score conversion) (get total-votes conversion)) rating) new-total-votes))
      )
      (map-set easter-egg-conversions
        { crash-id: crash-id }
        (merge conversion {
          creativity-score: new-creativity-score,
          total-votes: new-total-votes
        })
      )
    )
    
    (var-set total-ratings (+ (var-get total-ratings) u1))
    (ok true)
  )
)

;; Toggle conversion system (admin only)
(define-public (toggle-conversion-system)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set conversion-enabled (not (var-get conversion-enabled)))
    (ok (var-get conversion-enabled))
  )
)

;; Read-only Functions

;; Get crash details
(define-read-only (get-crash-details (crash-id uint))
  (map-get? crash-registry { crash-id: crash-id })
)

;; Get easter egg conversion
(define-read-only (get-easter-egg (crash-id uint))
  (map-get? easter-egg-conversions { crash-id: crash-id })
)

;; Get user rating for a conversion
(define-read-only (get-user-rating (crash-id uint) (user principal))
  (map-get? conversion-ratings { crash-id: crash-id, rater: user })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-conversion-stats { user: user })
)

;; Get total crashes registered
(define-read-only (get-total-crashes)
  (ok (var-get crash-counter))
)

;; Get total conversions made
(define-read-only (get-total-conversions)
  (ok (var-get total-conversions))
)

;; Get total ratings submitted
(define-read-only (get-total-ratings)
  (ok (var-get total-ratings))
)

;; Check if conversion system is enabled
(define-read-only (is-conversion-enabled)
  (ok (var-get conversion-enabled))
)

;; Check if crash has been converted
(define-read-only (is-crash-converted (crash-id uint))
  (match (map-get? crash-registry { crash-id: crash-id })
    crash-data (ok (get is-converted crash-data))
    (ok false)
  )
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

