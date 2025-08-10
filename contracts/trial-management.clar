;; TrialManagement Contract
;; Clarity v2
;; Manages clinical trial creation, enrollment, and milestone tracking

(define-constant ERR-NOT-AUTHORIZED u200)
(define-constant ERR-INVALID-TRIAL-ID u201)
(define-constant ERR-TRIAL-EXISTS u202)
(define-constant ERR-TRIAL-NOT-FOUND u203)
(define-constant ERR-NOT-ENROLLED u204)
(define-constant ERR-ALREADY-ENROLLED u205)
(define-constant ERR-PAUSED u206)
(define-constant ERR-INVALID-MILESTONE u207)
(define-constant ERR-MILESTONE-NOT-DUE u208)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var trial-count uint u0)

;; Trial data structure
(define-map trials
  { trial-id: (buff 32) }
  {
    creator: principal,
    created-at: uint,
    status: uint, ;; 0 = draft, 1 = active, 2 = completed, 3 = canceled
    milestone-count: uint,
    participant-count: uint
  }
)

;; Participant enrollment
(define-map enrollments
  { trial-id: (buff 32), participant: principal }
  { enrolled-at: uint }
)

;; Milestone data
(define-map milestones
  { trial-id: (buff 32), milestone-id: uint }
  {
    description: (string-ascii 100),
    due-block: uint,
    completed: bool,
    completed-at: (optional uint)
  }
)

;; Private helper: is-admin
(define-private (is-admin)
  (is-eq tx-sender (var-get admin))
)

;; Private helper: ensure not paused
(define-private (ensure-not-paused)
  (asserts! (not (var-get paused)) (err ERR-PAUSED))
)

;; Private helper: validate trial-id
(define-private (is-valid-trial-id (trial-id (buff 32)))
  (not (is-eq trial-id 0x0000000000000000000000000000000000000000000000000000000000000000))
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (is-eq new-admin 'SP000000000000000000002Q6VF78)) (err ERR-NOT-AUTHORIZED))
    (var-set admin new-admin)
    (ok true)
  )
)

;; Pause/unpause the contract
(define-public (set-paused (pause bool))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (var-set paused pause)
    (ok pause)
  )
)

;; Create a new trial
(define-public (create-trial (trial-id (buff 32)) (milestone-count uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-none (map-get? trials { trial-id: trial-id })) (err ERR-TRIAL-EXISTS))
    (asserts! (> milestone-count u0) (err ERR-INVALID-MILESTONE))
    (map-set trials
      { trial-id: trial-id }
      {
        creator: tx-sender,
        created-at: block-height,
        status: u0,
        milestone-count: milestone-count,
        participant-count: u0
      }
    )
    (var-set trial-count (+ (var-get trial-count) u1))
    (ok true)
  )
)

;; Add milestone to a trial
(define-public (add-milestone (trial-id (buff 32)) (milestone-id uint) (description (string-ascii 100)) (due-block uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? trials { trial-id: trial-id })) (err ERR-TRIAL-NOT-FOUND))
    (asserts! (is-eq tx-sender (unwrap-panic (map-get? trials { trial-id: trial-id }) .creator)) (err ERR-NOT-AUTHORIZED))
    (asserts! (<= milestone-id (unwrap-panic (map-get? trials { trial-id: trial-id }) .milestone-count)) (err ERR-INVALID-MILESTONE))
    (map-set milestones
      { trial-id: trial-id, milestone-id: milestone-id }
      {
        description: description,
        due-block: due-block,
        completed: false,
        completed-at: none
      }
    )
    (ok true)
  )
)

;; Enroll in a trial
(define-public (enroll (trial-id (buff 32)))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? trials { trial-id: trial-id })) (err ERR-TRIAL-NOT-FOUND))
    (asserts! (is-eq (unwrap-panic (map-get? trials { trial-id: trial-id }) .status) u1) (err ERR-MILESTONE-NOT-DUE))
    (asserts! (is-none (map-get? enrollments { trial-id: trial-id, participant: tx-sender })) (err ERR-ALREADY-ENROLLED))
    (map-set enrollments
      { trial-id: trial-id, participant: tx-sender }
      { enrolled-at: block-height }
    )
    (map-set trials
      { trial-id: trial-id }
      (merge (unwrap-panic (map-get? trials { trial-id: trial-id }))
        { participant-count: (+ (unwrap-panic (map-get? trials { trial-id: trial-id }) .participant-count) u1) }
      )
    )
    (ok true)
  )
)

;; Complete a milestone
(define-public (complete-milestone (trial-id (buff 32)) (milestone-id uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? trials { trial-id: trial-id })) (err ERR-TRIAL-NOT-FOUND))
    (asserts! (is-eq tx-sender (unwrap-panic (map-get? trials { trial-id: trial-id }) .creator)) (err ERR-NOT-AUTHORIZED))
    (asserts! (is-some (map-get? milestones { trial-id: trial-id, milestone-id: milestone-id })) (err ERR-INVALID-MILESTONE))
    (asserts! (>= block-height (unwrap-panic (map-get? milestones { trial-id: trial-id, milestone-id: milestone-id }) .due-block)) (err ERR-MILESTONE-NOT-DUE))
    (map-set milestones
      { trial-id: trial-id, milestone-id: milestone-id }
      (merge (unwrap-panic (map-get? milestones { trial-id: trial-id, milestone-id: milestone-id }))
        { completed: true, completed-at: (some block-height) }
      )
    )
    (ok true)
  )
)

;; Read-only: get trial details
(define-read-only (get-trial (trial-id (buff 32)))
  (match (map-get? trials { trial-id: trial-id })
    trial (ok trial)
    (err ERR-TRIAL-NOT-FOUND)
  )
)

;; Read-only: get milestone details
(define-read-only (get-milestone (trial-id (buff 32)) (milestone-id uint))
  (match (map-get? milestones { trial-id: trial-id, milestone-id: milestone-id })
    milestone (ok milestone)
    (err ERR-INVALID-MILESTONE)
  )
)

;; Read-only: is enrolled
(define-read-only (is-enrolled (trial-id (buff 32)) (participant principal))
  (ok (is-some (map-get? enrollments { trial-id: trial-id, participant: participant })))
)

;; Read-only: get trial count
(define-read-only (get-trial-count)
  (ok (var-get trial-count))
)