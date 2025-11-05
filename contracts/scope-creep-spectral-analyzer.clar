;; Scope Creep Spectral Analyzer
;; Detects requirements that materialize after demo day
;; This contract tracks and analyzes scope changes and feature additions post-demo

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-approved (err u204))
(define-constant err-already-rejected (err u205))

;; Data Variables
(define-data-var requirement-counter uint u0)
(define-data-var change-request-counter uint u0)
(define-data-var total-scope-impact uint u0)

;; Data Maps
;; Track new requirements that appear after demos
(define-map requirements
  { requirement-id: uint }
  {
    project-id: (string-ascii 50),
    title: (string-utf8 200),
    description: (string-utf8 500),
    source: (string-ascii 50),
    priority: uint,
    estimated-effort: uint,
    actual-effort: uint,
    demo-reference: (string-ascii 100),
    requested-by: principal,
    requested-at: uint,
    status: (string-ascii 20),
    approved: bool,
    approved-by: (optional principal),
    completed: bool
  }
)

;; Track scope change requests
(define-map change-requests
  { change-id: uint }
  {
    project-id: (string-ascii 50),
    change-type: (string-ascii 50),
    description: (string-utf8 500),
    impact-score: uint,
    timeline-impact: uint,
    budget-impact: uint,
    requested-at: uint,
    requester: principal,
    status: (string-ascii 20),
    decision-notes: (optional (string-utf8 500))
  }
)

;; Track project scope metrics
(define-map project-scope-metrics
  { project-id: (string-ascii 50) }
  {
    initial-requirements: uint,
    added-requirements: uint,
    removed-requirements: uint,
    total-change-requests: uint,
    approved-changes: uint,
    rejected-changes: uint,
    total-timeline-impact: uint,
    total-budget-impact: uint,
    scope-creep-index: uint,
    last-updated: uint
  }
)

;; Track demo statistics
(define-map demo-stats
  { demo-id: (string-ascii 100) }
  {
    project-id: (string-ascii 50),
    demo-date: uint,
    requirements-before: uint,
    requirements-after: uint,
    change-requests-triggered: uint,
    attendees-count: uint
  }
)

;; Track stakeholder request patterns
(define-map stakeholder-patterns
  { stakeholder: principal }
  {
    total-requests: uint,
    approved-requests: uint,
    rejected-requests: uint,
    average-impact-score: uint,
    last-request-at: uint
  }
)

;; Read-only functions
(define-read-only (get-requirement (requirement-id uint))
  (map-get? requirements { requirement-id: requirement-id })
)

(define-read-only (get-change-request (change-id uint))
  (map-get? change-requests { change-id: change-id })
)

(define-read-only (get-project-metrics (project-id (string-ascii 50)))
  (map-get? project-scope-metrics { project-id: project-id })
)

(define-read-only (get-demo-stats (demo-id (string-ascii 100)))
  (map-get? demo-stats { demo-id: demo-id })
)

(define-read-only (get-stakeholder-pattern (stakeholder principal))
  (map-get? stakeholder-patterns { stakeholder: stakeholder })
)

(define-read-only (get-requirement-counter)
  (ok (var-get requirement-counter))
)

(define-read-only (get-change-request-counter)
  (ok (var-get change-request-counter))
)

(define-read-only (get-total-scope-impact)
  (ok (var-get total-scope-impact))
)

(define-read-only (calculate-scope-creep-percentage (project-id (string-ascii 50)))
  (let
    (
      (metrics (map-get? project-scope-metrics { project-id: project-id }))
    )
    (match metrics
      project-metrics
        (let
          (
            (initial (get initial-requirements project-metrics))
            (added (get added-requirements project-metrics))
          )
          (if (> initial u0)
            (ok (/ (* added u100) initial))
            (ok u0)
          )
        )
      (ok u0)
    )
  )
)

;; Public functions
;; Submit a new requirement after demo
(define-public (submit-requirement
  (project-id (string-ascii 50))
  (title (string-utf8 200))
  (description (string-utf8 500))
  (source (string-ascii 50))
  (priority uint)
  (estimated-effort uint)
  (demo-reference (string-ascii 100))
  )
  (let
    (
      (new-requirement-id (+ (var-get requirement-counter) u1))
      (current-height stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (and (> priority u0) (<= priority u5)) err-invalid-input)
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (> (len project-id) u0) err-invalid-input)
    
    ;; Store requirement
    (map-set requirements
      { requirement-id: new-requirement-id }
      {
        project-id: project-id,
        title: title,
        description: description,
        source: source,
        priority: priority,
        estimated-effort: estimated-effort,
        actual-effort: u0,
        demo-reference: demo-reference,
        requested-by: tx-sender,
        requested-at: current-height,
        status: "pending",
        approved: false,
        approved-by: none,
        completed: false
      }
    )
    
    ;; Update counters
    (var-set requirement-counter new-requirement-id)
    
    ;; Update project metrics
    (update-project-requirement-count project-id current-height)
    
    ;; Update stakeholder patterns
    (update-stakeholder-request-count tx-sender current-height)
    
    (ok new-requirement-id)
  )
)

;; Submit a scope change request
(define-public (submit-change-request
  (project-id (string-ascii 50))
  (change-type (string-ascii 50))
  (description (string-utf8 500))
  (impact-score uint)
  (timeline-impact uint)
  (budget-impact uint)
  )
  (let
    (
      (new-change-id (+ (var-get change-request-counter) u1))
      (current-height stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (and (> impact-score u0) (<= impact-score u10)) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (> (len project-id) u0) err-invalid-input)
    
    ;; Store change request
    (map-set change-requests
      { change-id: new-change-id }
      {
        project-id: project-id,
        change-type: change-type,
        description: description,
        impact-score: impact-score,
        timeline-impact: timeline-impact,
        budget-impact: budget-impact,
        requested-at: current-height,
        requester: tx-sender,
        status: "pending",
        decision-notes: none
      }
    )
    
    ;; Update counters
    (var-set change-request-counter new-change-id)
    (var-set total-scope-impact (+ (var-get total-scope-impact) impact-score))
    
    ;; Update project metrics
    (update-project-change-count project-id timeline-impact budget-impact current-height)
    
    (ok new-change-id)
  )
)

;; Approve a requirement (contract owner only)
(define-public (approve-requirement
  (requirement-id uint)
  )
  (let
    (
      (requirement (unwrap! (map-get? requirements { requirement-id: requirement-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get approved requirement)) err-already-approved)
    
    ;; Update requirement
    (map-set requirements
      { requirement-id: requirement-id }
      (merge requirement {
        approved: true,
        approved-by: (some tx-sender),
        status: "approved"
      })
    )
    
    ;; Update stakeholder patterns
    (update-stakeholder-approval (get requested-by requirement) true)
    
    ;; Update project metrics for approved change
    (increment-approved-changes (get project-id requirement))
    
    (ok true)
  )
)

;; Reject a requirement (contract owner only)
(define-public (reject-requirement
  (requirement-id uint)
  )
  (let
    (
      (requirement (unwrap! (map-get? requirements { requirement-id: requirement-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get approved requirement)) err-already-approved)
    
    ;; Update requirement
    (map-set requirements
      { requirement-id: requirement-id }
      (merge requirement {
        status: "rejected"
      })
    )
    
    ;; Update stakeholder patterns
    (update-stakeholder-approval (get requested-by requirement) false)
    
    ;; Update project metrics for rejected change
    (increment-rejected-changes (get project-id requirement))
    
    (ok true)
  )
)

;; Record demo statistics
(define-public (record-demo-stats
  (demo-id (string-ascii 100))
  (project-id (string-ascii 50))
  (demo-date uint)
  (requirements-before uint)
  (requirements-after uint)
  (attendees-count uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= requirements-after requirements-before) err-invalid-input)
    
    (map-set demo-stats
      { demo-id: demo-id }
      {
        project-id: project-id,
        demo-date: demo-date,
        requirements-before: requirements-before,
        requirements-after: requirements-after,
        change-requests-triggered: (- requirements-after requirements-before),
        attendees-count: attendees-count
      }
    )
    
    (ok true)
  )
)

;; Mark requirement as completed
(define-public (complete-requirement
  (requirement-id uint)
  (actual-effort uint)
  )
  (let
    (
      (requirement (unwrap! (map-get? requirements { requirement-id: requirement-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get requested-by requirement)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (get approved requirement) err-invalid-input)
    (asserts! (not (get completed requirement)) err-invalid-input)
    
    ;; Update requirement
    (map-set requirements
      { requirement-id: requirement-id }
      (merge requirement {
        actual-effort: actual-effort,
        completed: true,
        status: "completed"
      })
    )
    
    (ok true)
  )
)

;; Private helper functions
(define-private (update-project-requirement-count (project-id (string-ascii 50)) (height uint))
  (let
    (
      (current-metrics (default-to
        { initial-requirements: u0, added-requirements: u0, removed-requirements: u0,
          total-change-requests: u0, approved-changes: u0, rejected-changes: u0,
          total-timeline-impact: u0, total-budget-impact: u0, scope-creep-index: u0,
          last-updated: u0 }
        (map-get? project-scope-metrics { project-id: project-id })
      ))
    )
    (map-set project-scope-metrics
      { project-id: project-id }
      (merge current-metrics {
        added-requirements: (+ (get added-requirements current-metrics) u1),
        last-updated: height
      })
    )
    true
  )
)

(define-private (update-project-change-count (project-id (string-ascii 50)) (timeline uint) (budget uint) (height uint))
  (let
    (
      (current-metrics (default-to
        { initial-requirements: u0, added-requirements: u0, removed-requirements: u0,
          total-change-requests: u0, approved-changes: u0, rejected-changes: u0,
          total-timeline-impact: u0, total-budget-impact: u0, scope-creep-index: u0,
          last-updated: u0 }
        (map-get? project-scope-metrics { project-id: project-id })
      ))
    )
    (map-set project-scope-metrics
      { project-id: project-id }
      (merge current-metrics {
        total-change-requests: (+ (get total-change-requests current-metrics) u1),
        total-timeline-impact: (+ (get total-timeline-impact current-metrics) timeline),
        total-budget-impact: (+ (get total-budget-impact current-metrics) budget),
        last-updated: height
      })
    )
    true
  )
)

(define-private (increment-approved-changes (project-id (string-ascii 50)))
  (let
    (
      (current-metrics (default-to
        { initial-requirements: u0, added-requirements: u0, removed-requirements: u0,
          total-change-requests: u0, approved-changes: u0, rejected-changes: u0,
          total-timeline-impact: u0, total-budget-impact: u0, scope-creep-index: u0,
          last-updated: u0 }
        (map-get? project-scope-metrics { project-id: project-id })
      ))
    )
    (map-set project-scope-metrics
      { project-id: project-id }
      (merge current-metrics {
        approved-changes: (+ (get approved-changes current-metrics) u1)
      })
    )
    true
  )
)

(define-private (increment-rejected-changes (project-id (string-ascii 50)))
  (let
    (
      (current-metrics (default-to
        { initial-requirements: u0, added-requirements: u0, removed-requirements: u0,
          total-change-requests: u0, approved-changes: u0, rejected-changes: u0,
          total-timeline-impact: u0, total-budget-impact: u0, scope-creep-index: u0,
          last-updated: u0 }
        (map-get? project-scope-metrics { project-id: project-id })
      ))
    )
    (map-set project-scope-metrics
      { project-id: project-id }
      (merge current-metrics {
        rejected-changes: (+ (get rejected-changes current-metrics) u1)
      })
    )
    true
  )
)

(define-private (update-stakeholder-request-count (stakeholder principal) (height uint))
  (let
    (
      (current-pattern (default-to
        { total-requests: u0, approved-requests: u0, rejected-requests: u0,
          average-impact-score: u0, last-request-at: u0 }
        (map-get? stakeholder-patterns { stakeholder: stakeholder })
      ))
    )
    (map-set stakeholder-patterns
      { stakeholder: stakeholder }
      (merge current-pattern {
        total-requests: (+ (get total-requests current-pattern) u1),
        last-request-at: height
      })
    )
    true
  )
)

(define-private (update-stakeholder-approval (stakeholder principal) (approved bool))
  (let
    (
      (current-pattern (default-to
        { total-requests: u0, approved-requests: u0, rejected-requests: u0,
          average-impact-score: u0, last-request-at: u0 }
        (map-get? stakeholder-patterns { stakeholder: stakeholder })
      ))
    )
    (if approved
      (map-set stakeholder-patterns
        { stakeholder: stakeholder }
        (merge current-pattern {
          approved-requests: (+ (get approved-requests current-pattern) u1)
        })
      )
      (map-set stakeholder-patterns
        { stakeholder: stakeholder }
        (merge current-pattern {
          rejected-requests: (+ (get rejected-requests current-pattern) u1)
        })
      )
    )
    true
  )
)

;; title: scope-creep-spectral-analyzer
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

