;; DataAccess Contract
;; Clarity v2
;; Manages patient data access permissions and sharing for clinical trials

(define-constant ERR-NOT-AUTHORIZED u300)
(define-constant ERR-INVALID-TRIAL-ID u301)
(define-constant ERR-NO-CONSENT u302)
(define-constant ERR-INVALID-ACCESS-LEVEL u303)
(define-constant ERR-REQUEST-EXISTS u304)
(define-constant ERR-REQUEST-NOT-FOUND u305)
(define-constant ERR-PAUSED u306)
(define-constant ERR-NOT-REGISTERED u307)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var request-count uint u0)

;; Access request data structure
(define-map access-requests
  { request-id: uint }
  {
    trial-id: (buff 32),
    patient: principal,
    requester: principal,
    access-level: uint, ;; 0 = none, 1 = anonymized, 2 = full
    status: uint, ;; 0 = pending, 1 = approved, 2 = rejected
    requested-at: uint,
    responded-at: (optional uint)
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

;; Request data access
(define-public (request-access (trial-id (buff 32)) (patient principal) (access-level uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (<= access-level u2) (err ERR-INVALID-ACCESS-LEVEL))
    (asserts! (not (is-eq patient 'SP000000000000000000002Q6VF78)) (err ERR-NOT-AUTHORIZED))
    (let
      (
        (request-id (+ (var-get request-count) u1))
        (key { patient: patient, trial-id: trial-id })
      )
      ;; Assume PatientRegistry contract checks registration and consent
      (map-set access-requests
        { request-id: request-id }
        {
          trial-id: trial-id,
          patient: patient,
          requester: tx-sender,
          access-level: access-level,
          status: u0,
          requested-at: block-height,
          responded-at: none
        }
      )
      (var-set request-count request-id)
      (ok request-id)
    )
  )
)

;; Approve access request
(define-public (approve-access (request-id uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? access-requests { request-id: request-id })) (err ERR-REQUEST-NOT-FOUND))
    (let
      (
        (request (unwrap-panic (map-get? access-requests { request-id: request-id })))
      )
      (asserts! (is-eq tx-sender request .patient) (err ERR-NOT-AUTHORIZED))
      (asserts! (is-eq request .status u0) (err ERR-REQUEST-EXISTS))
      (map-set access-requests
        { request-id: request-id }
        (merge request { status: u1, responded-at: (some block-height) })
      )
      (ok true)
    )
  )
)

;; Reject access request
(define-public (reject-access (request-id uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? access-requests { request-id: request-id })) (err ERR-REQUEST-NOT-FOUND))
    (let
      (
        (request (unwrap-panic (map-get? access-requests { request-id: request-id })))
      )
      (asserts! (is-eq tx-sender request .patient) (err ERR-NOT-AUTHORIZED))
      (asserts! (is-eq request .status u0) (err ERR-REQUEST-EXISTS))
      (map-set access-requests
        { request-id: request-id }
        (merge request { status: u2, responded-at: (some block-height) })
      )
      (ok true)
    )
  )
)

;; Revoke access
(define-public (revoke-access (request-id uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? access-requests { request-id: request-id })) (err ERR-REQUEST-NOT-FOUND))
    (let
      (
        (request (unwrap-panic (map-get? access-requests { request-id: request-id })))
      )
      (asserts! (is-eq tx-sender request .patient) (err ERR-NOT-AUTHORIZED))
      (asserts! (is-eq request .status u1) (err ERR-REQUEST-NOT-FOUND))
      (map-set access-requests
        { request-id: request-id }
        (merge request { status: u2, responded-at: (some block-height) })
      )
      (ok true)
    )
  )
)

;; Read-only: get access request
(define-read-only (get-access-request (request-id uint))
  (match (map-get? access-requests { request-id: request-id })
    request (ok request)
    (err ERR-REQUEST-NOT-FOUND)
  )
)

;; Read-only: get request count
(define-read-only (get-request-count)
  (ok (var-get request-count))
)

;; Read-only: check if paused
(define-read-only (is-paused)
  (ok (var-get paused))
)

;; Read-only: get admin
(define-read-only (get-admin)
  (ok (var-get admin))
)