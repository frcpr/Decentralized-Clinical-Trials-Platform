;; OracleIntegration Contract
;; Clarity v2
;; Manages off-chain data integration for trial verification and updates

(define-constant ERR-NOT-AUTHORIZED u500)
(define-constant ERR-INVALID-ORACLE u501)
(define-constant ERR-INVALID-DATA-ID u502)
(define-constant ERR-DATA-NOT-FOUND u503)
(define-constant ERR-PAUSED u504)
(define-constant ERR-INVALID-DATA u505)
(define-constant ERR-ORACLE-NOT-REGISTERED u506)

;; Contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var oracle-count uint u0)

;; Oracle data structure
(define-map oracles
  { oracle-id: principal }
  {
    registered-at: uint,
    is-active: bool,
    update-count: uint
  }
)

;; Off-chain data storage
(define-map data-feeds
  { data-id: (buff 32) }
  {
    oracle: principal,
    trial-id: (buff 32),
    data-type: uint, ;; 0 = health record, 1 = trial result, 2 = attendance
    value: (buff 256),
    timestamp: uint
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

;; Private helper: validate data-id
(define-private (is-valid-data-id (data-id (buff 32)))
  (not (is-eq data-id 0x0000000000000000000000000000000000000000000000000000000000000000))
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

;; Register an oracle
(define-public (register-oracle (oracle principal))
  (begin
    (ensure-not-paused)
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (is-eq oracle 'SP000000000000000000002Q6VF78)) (err ERR-INVALID-ORACLE))
    (asserts! (is-none (map-get? oracles { oracle-id: oracle })) (err ERR-ORACLE-NOT-REGISTERED))
    (map-set oracles
      { oracle-id: oracle }
      {
        registered-at: block-height,
        is-active: true,
        update-count: u0
      }
    )
    (var-set oracle-count (+ (var-get oracle-count) u1))
    (ok true)
  )
)

;; Deactivate an oracle
(define-public (deactivate-oracle (oracle principal))
  (begin
    (ensure-not-paused)
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (is-some (map-get? oracles { oracle-id: oracle })) (err ERR-ORACLE-NOT-REGISTERED))
    (map-set oracles
      { oracle-id: oracle }
      (merge (unwrap-panic (map-get? oracles { oracle-id: oracle }))
        { is-active: false }
      )
    )
    (ok true)
  )
)

;; Submit data feed
(define-public (submit-data (data-id (buff 32)) (trial-id (buff 32)) (data-type uint) (value (buff 256)))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-data-id data-id) (err ERR-INVALID-DATA-ID))
    (asserts! (is-some (map-get? oracles { oracle-id: tx-sender })) (err ERR-ORACLE-NOT-REGISTERED))
    (asserts! (unwrap-panic (map-get? oracles { oracle-id: tx-sender }) .is-active) (err ERR-NOT-AUTHORIZED))
    (asserts! (<= data-type u2) (err ERR-INVALID-DATA))
    (map-set data-feeds
      { data-id: data-id }
      {
        oracle: tx-sender,
        trial-id: trial-id,
        data-type: data-type,
        value: value,
        timestamp: block-height
      }
    )
    (map-set oracles
      { oracle-id: tx-sender }
      (merge (unwrap-panic (map-get? oracles { oracle-id: tx-sender }))
        { update-count: (+ (unwrap-panic (map-get? oracles { oracle-id: tx-sender }) .update-count) u1) }
      )
    )
    (ok true)
  )
)

;; Update data feed
(define-public (update-data (data-id (buff 32)) (value (buff 256)))
  (begin
    (ensure-not-paused)
    (asserts! (is-valid-data-id data-id) (err ERR-INVALID-DATA-ID))
    (asserts! (is-some (map-get? data-feeds { data-id: data-id })) (err ERR-DATA-NOT-FOUND))
    (asserts! (is-eq tx-sender (unwrap-panic (map-get? data-feeds { data-id: data-id }) .oracle)) (err ERR-NOT-AUTHORIZED))
    (map-set data-feeds
      { data-id: data-id }
      (merge (unwrap-panic (map-get? data-feeds { data-id: data-id }))
        { value: value, timestamp: block-height }
      )
    )
    (map-set oracles
      { oracle-id: tx-sender }
      (merge (unwrap-panic (map-get? oracles { oracle-id: tx-sender }))
        { update-count: (+ (unwrap-panic (map-get? oracles { oracle-id: tx-sender }) .update-count) u1) }
      )
    )
    (ok true)
  )
)

;; Read-only: get oracle details
(define-read-only (get-oracle (oracle principal))
  (match (map-get? oracles { oracle-id: oracle })
    oracle-data (ok oracle-data)
    (err ERR-ORACLE-NOT-REGISTERED)
  )
)

;; Read-only: get data feed
(define-read-only (get-data-feed (data-id (buff 32)))
  (match (map-get? data-feeds { data-id: data-id })
    data (ok data)
    (err ERR-DATA-NOT-FOUND)
  )
)

;; Read-only: get oracle count
(define-read-only (get-oracle-count)
  (ok (var-get oracle-count))
)

;; Read-only: check if paused
(define-read-only (is-paused)
  (ok (var-get paused))
)