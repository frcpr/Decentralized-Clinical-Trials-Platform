;; PaymentEscrow Contract
;; Clarity v2
;; Manages escrow and automated payments for trial participants

(define-constant ERR-NOT-AUTHORIZED u400)
(define-constant ERR-INVALID-TRIAL-ID u401)
(define-constant ERR-INSUFFICIENT-FUNDS u402)
(define-constant ERR-TRIAL-NOT-FOUND u403)
(define-constant ERR-MILESTONE-NOT-COMPLETED u404)
(define-constant ERR-PAUSED u405)
(define-constant ERR-ALREADY-PAID u406)
(define-constant ERR-INVALID-AMOUNT u407)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var escrow-total uint u0)

;; Escrow data structure
(define-map escrows
  { trial-id: (buff 32) }
  {
    sponsor: principal,
    total-amount: uint,
    remaining-amount: uint,
    participant-count: uint
  }
)

;; Payment tracking
(define-map payments
  { trial-id: (buff 32), participant: principal, milestone-id: uint }
  { amount: uint, paid-at: uint }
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

;; Fund escrow for a trial
(define-public (fund-escrow (trial-id (buff 32)) (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (try! (stx-transfer? amount tx-sender (as-contract tx-sender))) (err ERR-INSUFFICIENT-FUNDS))
    (match (map-get? escrows { trial-id: trial-id })
      escrow
      (map-set escrows
        { trial-id: trial-id }
        (merge escrow
          {
            total-amount: (+ escrow .total-amount amount),
            remaining-amount: (+ escrow .remaining-amount amount)
          }
        )
      )
      (map-set escrows
        { trial-id: trial-id }
        {
          sponsor: tx-sender,
          total-amount: amount,
          remaining-amount: amount,
          participant-count: u0
        }
      )
    )
    (var-set escrow-total (+ (var-get escrow-total) amount))
    (ok true)
  )
)

;; Release payment to participant
(define-public (release-payment (trial-id (buff 32)) (participant principal) (milestone-id uint) (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? escrows { trial-id: trial-id })) (err ERR-TRIAL-NOT-FOUND))
    (asserts! (is-eq tx-sender (unwrap-panic (map-get? escrows { trial-id: trial-id }) .sponsor)) (err ERR-NOT-AUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (asserts! (>= (unwrap-panic (map-get? escrows { trial-id: trial-id }) .remaining-amount) amount) (err ERR-INSUFFICIENT-FUNDS))
    (asserts! (is-none (map-get? payments { trial-id: trial-id, participant: participant, milestone-id: milestone-id })) (err ERR-ALREADY-PAID))
    ;; Assume TrialManagement checks milestone completion
    (try! (as-contract (stx-transfer? amount tx-sender participant)))
    (map-set payments
      { trial-id: trial-id, participant: participant, milestone-id: milestone-id }
      { amount: amount, paid-at: block-height }
    )
    (map-set escrows
      { trial-id: trial-id }
      (merge (unwrap-panic (map-get? escrows { trial-id: trial-id }))
        { remaining-amount: (- (unwrap-panic (map-get? escrows { trial-id: trial-id }) .remaining-amount) amount) }
      )
    )
    (ok true)
  )
)

;; Refund remaining escrow
(define-public (refund-escrow (trial-id (buff 32)))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-trial-id trial-id) (err ERR-INVALID-TRIAL-ID))
    (asserts! (is-some (map-get? escrows { trial-id: trial-id })) (err ERR-TRIAL-NOT-FOUND))
    (asserts! (is-eq tx-sender (unwrap-panic (map-get? escrows { trial-id: trial-id }) .sponsor)) (err ERR-NOT-AUTHORIZED))
    (let
      (
        (escrow (unwrap-panic (map-get? escrows { trial-id: trial-id })))
        (amount escrow .remaining-amount)
      )
      (asserts! (> amount u0) (err ERR-INSUFFICIENT-FUNDS))
      (try! (as-contract (stx-transfer? amount tx-sender escrow .sponsor)))
      (map-set escrows
        { trial-id: trial-id }
        (merge escrow { remaining-amount: u0 })
      )
      (var-set escrow-total (- (var-get escrow-total) amount))
      (ok true)
    )
  )
)

;; Read-only: get escrow details
(define-read-only (get-escrow (trial-id (buff 32)))
  (match (map-get? escrows { trial-id: trial-id })
    escrow (ok escrow)
    (err ERR-TRIAL-NOT-FOUND)
  )
)

;; Read-only: get payment details
(define-read-only (get-payment (trial-id (buff 32)) (participant principal) (milestone-id uint))
  (match (map-get? payments { trial-id: trial-id, participant: participant, milestone-id: milestone-id })
    payment (ok payment)
    (err ERR-ALREADY-PAID)
  )
)

;; Read-only: get escrow total
(define-read-only (get-escrow-total)
  (ok (var-get escrow-total))
)

;; Read-only: check if paused
(define-read-only (is-paused)
  (ok (var-get paused))
)