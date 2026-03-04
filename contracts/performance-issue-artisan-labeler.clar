;; title: performance-issue-artisan-labeler
;; version: 1.0.0
;; summary: Rebrands performance issues as thoughtfully paced user experiences
;; description: This contract provides sophisticated language transformation capabilities
;;              that turn technical debt and slow code execution into artistic design
;;              choices with euphemistic narratives and creative interpretations.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ISSUE-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-LABELED (err u202))
(define-constant ERR-INVALID-RATING (err u203))
(define-constant ERR-EMPTY-DESCRIPTION (err u204))
(define-constant ERR-INVALID-DURATION (err u205))
(define-constant ERR-ALREADY-ENDORSED (err u206))
(define-constant MAX-ARTISAN-RATING u10)
(define-constant MIN-ARTISAN-RATING u1)
(define-constant SLOW-THRESHOLD u1000)

;; Data Variables
(define-data-var issue-counter uint u0)
(define-data-var total-labels-created uint u0)
(define-data-var total-endorsements uint u0)
(define-data-var labeling-enabled bool true)
(define-data-var creativity-multiplier uint u100)

;; Data Maps
;; Stores performance issue details
(define-map performance-issues
  { issue-id: uint }
  {
    reporter: principal,
    technical-description: (string-ascii 256),
    duration-ms: uint,
    severity-level: uint,
    reported-at: uint,
    is-labeled: bool
  }
)

;; Stores artisan labels (creative rebranding)
(define-map artisan-labels
  { issue-id: uint }
  {
    artisan: principal,
    creative-narrative: (string-ascii 256),
    euphemism-quality: uint,
    labeled-at: uint,
    total-endorsements: uint,
    artistic-rating: uint
  }
)

;; Tracks user endorsements for labels
(define-map label-endorsements
  { issue-id: uint, endorser: principal }
  { endorsed: bool, endorsed-at: uint, rating: uint }
)

;; Tracks labeling statistics per artisan
(define-map artisan-statistics
  { artisan: principal }
  {
    total-issues-reported: uint,
    total-labels-created: uint,
    average-artistic-rating: uint,
    total-endorsements-received: uint
  }
)

;; Stores performance categories and their creative names
(define-map performance-categories
  { duration-ms: uint }
  { category-name: (string-ascii 64) }
)

;; Public Functions

;; Report a new performance issue
(define-public (report-performance-issue 
    (description (string-ascii 256)) 
    (duration-ms uint) 
    (severity uint))
  (let
    (
      (issue-id (+ (var-get issue-counter) u1))
      (current-stats (default-to 
        { total-issues-reported: u0, total-labels-created: u0, average-artistic-rating: u0, total-endorsements-received: u0 }
        (map-get? artisan-statistics { artisan: tx-sender })
      ))
    )
    (asserts! (> (len description) u0) ERR-EMPTY-DESCRIPTION)
    (asserts! (> duration-ms u0) ERR-INVALID-DURATION)
    (asserts! (and (>= severity u1) (<= severity u5)) ERR-NOT-AUTHORIZED)
    
    ;; Store issue details
    (map-set performance-issues
      { issue-id: issue-id }
      {
        reporter: tx-sender,
        technical-description: description,
        duration-ms: duration-ms,
        severity-level: severity,
        reported-at: stacks-block-height,
        is-labeled: false
      }
    )
    
    ;; Update artisan statistics
    (map-set artisan-statistics
      { artisan: tx-sender }
      (merge current-stats { 
        total-issues-reported: (+ (get total-issues-reported current-stats) u1) 
      })
    )
    
    ;; Increment counter
    (var-set issue-counter issue-id)
    (ok issue-id)
  )
)

;; Create an artisan label for a performance issue
(define-public (label-performance-issue 
    (issue-id uint) 
    (creative-narrative (string-ascii 256)))
  (let
    (
      (issue-data (unwrap! (map-get? performance-issues { issue-id: issue-id }) ERR-ISSUE-NOT-FOUND))
      (current-stats (default-to 
        { total-issues-reported: u0, total-labels-created: u0, average-artistic-rating: u0, total-endorsements-received: u0 }
        (map-get? artisan-statistics { artisan: tx-sender })
      ))
      (euphemism-score (calculate-euphemism-quality (get duration-ms issue-data)))
    )
    (asserts! (var-get labeling-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-labeled issue-data)) ERR-ALREADY-LABELED)
    (asserts! (> (len creative-narrative) u0) ERR-EMPTY-DESCRIPTION)
    
    ;; Create artisan label
    (map-set artisan-labels
      { issue-id: issue-id }
      {
        artisan: tx-sender,
        creative-narrative: creative-narrative,
        euphemism-quality: euphemism-score,
        labeled-at: stacks-block-height,
        total-endorsements: u0,
        artistic-rating: u0
      }
    )
    
    ;; Mark issue as labeled
    (map-set performance-issues
      { issue-id: issue-id }
      (merge issue-data { is-labeled: true })
    )
    
    ;; Update artisan statistics
    (map-set artisan-statistics
      { artisan: tx-sender }
      (merge current-stats { 
        total-labels-created: (+ (get total-labels-created current-stats) u1) 
      })
    )
    
    ;; Increment total labels
    (var-set total-labels-created (+ (var-get total-labels-created) u1))
    (ok true)
  )
)

;; Endorse an artisan label with a rating
(define-public (endorse-label (issue-id uint) (rating uint))
  (let
    (
      (label (unwrap! (map-get? artisan-labels { issue-id: issue-id }) ERR-ISSUE-NOT-FOUND))
      (existing-endorsement (map-get? label-endorsements { issue-id: issue-id, endorser: tx-sender }))
      (artisan-stats (unwrap! (map-get? artisan-statistics { artisan: (get artisan label) }) ERR-NOT-AUTHORIZED))
    )
    (asserts! (and (>= rating MIN-ARTISAN-RATING) (<= rating MAX-ARTISAN-RATING)) ERR-INVALID-RATING)
    (asserts! (is-none existing-endorsement) ERR-ALREADY-ENDORSED)
    
    ;; Store endorsement
    (map-set label-endorsements
      { issue-id: issue-id, endorser: tx-sender }
      { endorsed: true, endorsed-at: stacks-block-height, rating: rating }
    )
    
    ;; Update label with new rating
    (let
      (
        (new-total-endorsements (+ (get total-endorsements label) u1))
        (current-total-rating (* (get artistic-rating label) (get total-endorsements label)))
        (new-artistic-rating (/ (+ current-total-rating rating) new-total-endorsements))
      )
      (map-set artisan-labels
        { issue-id: issue-id }
        (merge label {
          total-endorsements: new-total-endorsements,
          artistic-rating: new-artistic-rating
        })
      )
      
      ;; Update artisan statistics
      (map-set artisan-statistics
        { artisan: (get artisan label) }
        (merge artisan-stats {
          total-endorsements-received: (+ (get total-endorsements-received artisan-stats) u1),
          average-artistic-rating: new-artistic-rating
        })
      )
    )
    
    (var-set total-endorsements (+ (var-get total-endorsements) u1))
    (ok true)
  )
)

;; Add a performance category mapping
(define-public (add-performance-category (duration-ms uint) (category-name (string-ascii 64)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set performance-categories
      { duration-ms: duration-ms }
      { category-name: category-name }
    )
    (ok true)
  )
)

;; Toggle labeling system (admin only)
(define-public (toggle-labeling-system)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set labeling-enabled (not (var-get labeling-enabled)))
    (ok (var-get labeling-enabled))
  )
)

;; Update creativity multiplier (admin only)
(define-public (update-creativity-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set creativity-multiplier new-multiplier)
    (ok true)
  )
)

;; Read-only Functions

;; Get performance issue details
(define-read-only (get-performance-issue (issue-id uint))
  (map-get? performance-issues { issue-id: issue-id })
)

;; Get artisan label
(define-read-only (get-issue-label (issue-id uint))
  (map-get? artisan-labels { issue-id: issue-id })
)

;; Get user endorsement
(define-read-only (get-user-endorsement (issue-id uint) (user principal))
  (map-get? label-endorsements { issue-id: issue-id, endorser: user })
)

;; Get artisan statistics
(define-read-only (get-artisan-stats (artisan principal))
  (map-get? artisan-statistics { artisan: artisan })
)

;; Get performance category
(define-read-only (get-performance-category (duration-ms uint))
  (map-get? performance-categories { duration-ms: duration-ms })
)

;; Get total issues reported
(define-read-only (get-total-issues)
  (ok (var-get issue-counter))
)

;; Get total labels created
(define-read-only (get-total-labels)
  (ok (var-get total-labels-created))
)

;; Get total endorsements
(define-read-only (get-total-endorsements)
  (ok (var-get total-endorsements))
)

;; Check if labeling is enabled
(define-read-only (is-labeling-enabled)
  (ok (var-get labeling-enabled))
)

;; Get creativity multiplier
(define-read-only (get-creativity-multiplier)
  (ok (var-get creativity-multiplier))
)

;; Check if issue is labeled
(define-read-only (is-issue-labeled (issue-id uint))
  (match (map-get? performance-issues { issue-id: issue-id })
    issue-data (ok (get is-labeled issue-data))
    (ok false)
  )
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

;; Private Functions

;; Calculate euphemism quality score based on performance duration
(define-private (calculate-euphemism-quality (duration-ms uint))
  (if (>= duration-ms SLOW-THRESHOLD)
    ;; The slower it is, the more creative the euphemism needs to be
    (/ (* duration-ms (var-get creativity-multiplier)) u1000)
    ;; Fast operations get base quality score
    (var-get creativity-multiplier)
  )
)

