;; PatientRegistry Contract
;; Clarity v2
;; Manages patient registration, consent, and profile for clinical trials

(define-constant ERR-NOT-AUTHORIZED u100)
(define-constant ERR-ALREADY-REGISTERED u101)
(define-constant ERR-NOT-REGISTERED u102)
(define-constant ERR-INVALID-TRIAL-ID u103)
(define-constant ERR-ZERO-ADDRESS u104)
(define-constant ERR-PAUSED u105)
(define-constant ERR-CONSENT-ALREADY-GIVEN u106)
(define-constant ERR-CONSENT-NOT-GIVEN u107)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var patient-count uint u0)

;; Patient data structure
(define-map patients
  { patient: principal }
  {
    is-registered: bool,
    registration-timestamp: uint,
    last-updated: uint
  }
)

;; Consent mapping: tracks patient consent for specific trials
(define-map consents
  { patient: principal, trial-id: (buff 32) }
  {
    consented: bool,
    timestamp: uint,
    data-access-level: uint ;; 0 = none, 1 = anonymized, 2 = full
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
    (asserts! (not (is-eq new-admin 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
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

;; Register a patient
(define-public (register-patient)
  (begin
    (ensure-not-paused)
    (asserts! (not (is-eq tx-sender 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (asserts! (is-none (map-get? patients { patient: tx-sender })) (err ERR-ALREADY-REGISTERED))
    (map-set patients
      { patient: tx-sender }
      {
        is-registered: true,
        registration-timestamp: block-height,
        last-updated: block-height
      }
    )
    (var-set patient-count (+ (var-get patient-count) u1))
    (ok true)
  )
)

;; Update patient profile
(define-public (update-profile)
  (begin
    (ensure-not-paused)
    (asserts! (is-some (map-get? patients { patient: tx-sender })) (err ERR-NOT-REGISTERED))
    (map-set patients
      { patient: tx-sender }
      {
        is-registered: true,
        registration-timestamp: (unwrap-panic (map-get? patients { patient: tx-sender }) .registration-timestamp),
        last-updated: block-height
      }
    )
    (ok true)
  )
)

;; Give consent for a trial
(define-public (give-consent (trial-id (buff 32)) (access-level uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? patients { patient: tx-sender })) (err ERR-NOT-REGISTERED))
    (asserts! (<= access-level u2) (err u108)) ;; Max access level is 2
    (asserts! (is-none (map-get? consents { patient: tx-sender, trial-id: trial-id })) (err ERR-CONSENT-ALREADY-GIVEN))
    (map-set consents
      { patient: tx-sender, trial-id: trial-id }
      {
        consented: true,
        timestamp: block-height,
        data-access-level: access-level
      }
    )
    (ok true)
  )
)

;; Revoke consent for a trial
(define-public (revoke-consent (trial-id (buff 32)))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? patients { patient: tx-sender })) (err ERR-NOT-REGISTERED))
    (asserts! (is-some (map-get? consents { patient: tx-sender, trial-id: trial-id })) (err ERR-CONSENT-NOT-GIVEN))
    (map-delete consents { patient: tx-sender, trial-id: trial-id })
    (ok true)
  )
)

;; Read-only: check if patient is registered
(define-read-only (is-registered (patient principal))
  (ok (is-some (map-get? patients { patient: patient })))
)

;; Read-only: get patient profile
(define-read-only (get-patient-profile (patient principal))
  (match (map-get? patients { patient: patient })
    profile (ok profile)
    (err ERR-NOT-REGISTERED)
  )
)

;; Read-only: get consent status
(define-read-only (get-consent-status (patient principal) (trial-id (buff 32)))
  (match (map-get? consents { patient: patient, trial-id: trial-id })
    consent (ok consent)
    (err ERR-CONSENT-NOT-GIVEN)
  )
)

;; Read-only: get patient count
(define-read-only (get-patient-count)
  (ok (var-get patient-count))
)

;; Read-only: get admin
(define-read-only (get-admin)
  (ok (var-get admin))
)

;; Read-only: check if paused
(define-read-only (is-paused)
  (ok (var-get paused))
)