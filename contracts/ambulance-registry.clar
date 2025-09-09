;; title: ambulance-registry
;; version: 1.0.0
;; summary: Ambulance registration and management system for transparent emergency response
;; description: This contract manages ambulance registration, operator certification,
;;              availability status, location tracking, and equipment inventory

;; ERROR CONSTANTS
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-AMBULANCE-NOT-FOUND (err u101))
(define-constant ERR-AMBULANCE-EXISTS (err u102))
(define-constant ERR-OPERATOR-NOT-FOUND (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-INVALID-LOCATION (err u105))
(define-constant ERR-INVALID-EQUIPMENT-LEVEL (err u106))

;; STATUS CONSTANTS
(define-constant STATUS-AVAILABLE u1)
(define-constant STATUS-BUSY u2)
(define-constant STATUS-MAINTENANCE u3)
(define-constant STATUS-OFFLINE u4)

;; EQUIPMENT LEVEL CONSTANTS
(define-constant EQUIPMENT-BASIC u1)
(define-constant EQUIPMENT-ADVANCED u2)
(define-constant EQUIPMENT-CRITICAL u3)

;; CONTRACT OWNER
(define-data-var contract-owner principal tx-sender)

;; AMBULANCE DATA STRUCTURE
(define-map ambulances
  { ambulance-id: uint }
  {
    operator: principal,
    license-plate: (string-ascii 12),
    model: (string-ascii 50),
    year: uint,
    status: uint,
    location-x: int,
    location-y: int,
    equipment-level: uint,
    last-maintenance: uint,
    registration-date: uint,
    active: bool
  }
)

;; OPERATOR CERTIFICATION DATA
(define-map operators
  { operator: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 20),
    certification-level: uint,
    certified-since: uint,
    active: bool,
    ambulance-count: uint
  }
)

;; AMBULANCE STATUS HISTORY
(define-map status-history
  { ambulance-id: uint, timestamp: uint }
  {
    old-status: uint,
    new-status: uint,
    operator: principal,
    reason: (string-ascii 100)
  }
)

;; LOCATION HISTORY FOR TRACKING
(define-map location-history
  { ambulance-id: uint, timestamp: uint }
  {
    location-x: int,
    location-y: int,
    operator: principal
  }
)

;; DATA VARIABLES
(define-data-var next-ambulance-id uint u1)
(define-data-var total-ambulances uint u0)
(define-data-var total-operators uint u0)

;; REGISTER NEW AMBULANCE
(define-public (register-ambulance (operator principal) 
                                   (license-plate (string-ascii 12))
                                   (model (string-ascii 50))
                                   (year uint)
                                   (equipment-level uint))
  (let
    (
      (ambulance-id (var-get next-ambulance-id))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    ;; Verify operator exists
    (asserts! (is-some (map-get? operators { operator: operator })) ERR-OPERATOR-NOT-FOUND)
    ;; Verify equipment level is valid
    (asserts! (and (>= equipment-level EQUIPMENT-BASIC) (<= equipment-level EQUIPMENT-CRITICAL)) ERR-INVALID-EQUIPMENT-LEVEL)
    ;; Store ambulance data
    (map-set ambulances
      { ambulance-id: ambulance-id }
      {
        operator: operator,
        license-plate: license-plate,
        model: model,
        year: year,
        status: STATUS-OFFLINE,
        location-x: 0,
        location-y: 0,
        equipment-level: equipment-level,
        last-maintenance: current-time,
        registration-date: current-time,
        active: true
      }
    )
    ;; Update operator ambulance count
    (match (map-get? operators { operator: operator })
      operator-data (map-set operators
                      { operator: operator }
                      (merge operator-data { ambulance-count: (+ (get ambulance-count operator-data) u1) })
                    )
      false
    )
    ;; Update counters
    (var-set next-ambulance-id (+ ambulance-id u1))
    (var-set total-ambulances (+ (var-get total-ambulances) u1))
    ;; Print event
    (print { event: "ambulance-registered", ambulance-id: ambulance-id, operator: operator })
    (ok ambulance-id)
  )
)

;; REGISTER OPERATOR
(define-public (register-operator (operator principal)
                                  (name (string-ascii 100))
                                  (license-number (string-ascii 20))
                                  (certification-level uint))
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    ;; Only contract owner can register operators
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    ;; Verify operator doesn't exist
    (asserts! (is-none (map-get? operators { operator: operator })) ERR-OPERATOR-NOT-FOUND)
    ;; Store operator data
    (map-set operators
      { operator: operator }
      {
        name: name,
        license-number: license-number,
        certification-level: certification-level,
        certified-since: current-time,
        active: true,
        ambulance-count: u0
      }
    )
    ;; Update counter
    (var-set total-operators (+ (var-get total-operators) u1))
    ;; Print event
    (print { event: "operator-registered", operator: operator, name: name })
    (ok true)
  )
)

;; UPDATE AMBULANCE STATUS
(define-public (update-status (ambulance-id uint) (new-status uint) (reason (string-ascii 100)))
  (let
    (
      (ambulance-data (unwrap! (map-get? ambulances { ambulance-id: ambulance-id }) ERR-AMBULANCE-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (old-status (get status ambulance-data))
    )
    ;; Verify caller is the operator
    (asserts! (is-eq tx-sender (get operator ambulance-data)) ERR-NOT-AUTHORIZED)
    ;; Verify status is valid
    (asserts! (and (>= new-status STATUS-AVAILABLE) (<= new-status STATUS-OFFLINE)) ERR-INVALID-STATUS)
    ;; Update ambulance status
    (map-set ambulances
      { ambulance-id: ambulance-id }
      (merge ambulance-data { status: new-status })
    )
    ;; Record status change history
    (map-set status-history
      { ambulance-id: ambulance-id, timestamp: current-time }
      {
        old-status: old-status,
        new-status: new-status,
        operator: tx-sender,
        reason: reason
      }
    )
    ;; Print event
    (print { event: "status-updated", ambulance-id: ambulance-id, old-status: old-status, new-status: new-status })
    (ok true)
  )
)

;; UPDATE AMBULANCE LOCATION
(define-public (update-location (ambulance-id uint) (location-x int) (location-y int))
  (let
    (
      (ambulance-data (unwrap! (map-get? ambulances { ambulance-id: ambulance-id }) ERR-AMBULANCE-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    ;; Verify caller is the operator
    (asserts! (is-eq tx-sender (get operator ambulance-data)) ERR-NOT-AUTHORIZED)
    ;; Update ambulance location
    (map-set ambulances
      { ambulance-id: ambulance-id }
      (merge ambulance-data { location-x: location-x, location-y: location-y })
    )
    ;; Record location history
    (map-set location-history
      { ambulance-id: ambulance-id, timestamp: current-time }
      {
        location-x: location-x,
        location-y: location-y,
        operator: tx-sender
      }
    )
    ;; Print event
    (print { event: "location-updated", ambulance-id: ambulance-id, location-x: location-x, location-y: location-y })
    (ok true)
  )
)

;; UPDATE MAINTENANCE RECORD
(define-public (update-maintenance (ambulance-id uint))
  (let
    (
      (ambulance-data (unwrap! (map-get? ambulances { ambulance-id: ambulance-id }) ERR-AMBULANCE-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    ;; Verify caller is the operator
    (asserts! (is-eq tx-sender (get operator ambulance-data)) ERR-NOT-AUTHORIZED)
    ;; Update maintenance record
    (map-set ambulances
      { ambulance-id: ambulance-id }
      (merge ambulance-data { last-maintenance: current-time, status: STATUS-MAINTENANCE })
    )
    ;; Print event
    (print { event: "maintenance-updated", ambulance-id: ambulance-id, timestamp: current-time })
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; GET AMBULANCE INFO
(define-read-only (get-ambulance (ambulance-id uint))
  (map-get? ambulances { ambulance-id: ambulance-id })
)

;; GET OPERATOR INFO
(define-read-only (get-operator (operator principal))
  (map-get? operators { operator: operator })
)

;; GET AVAILABLE AMBULANCES
(define-read-only (get-available-ambulances)
  (filter is-available (list
    u1 u2 u3 u4 u5 u6 u7 u8 u9 u10
    u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
  ))
)

;; CHECK IF AMBULANCE IS AVAILABLE
(define-read-only (is-available (ambulance-id uint))
  (match (map-get? ambulances { ambulance-id: ambulance-id })
    ambulance (and (get active ambulance) (is-eq (get status ambulance) STATUS-AVAILABLE))
    false
  )
)

;; CALCULATE DISTANCE BETWEEN TWO POINTS (Manhattan distance)
(define-read-only (calculate-distance (x1 int) (y1 int) (x2 int) (y2 int))
  (+ (if (> x1 x2) (- x1 x2) (- x2 x1))
     (if (> y1 y2) (- y1 y2) (- y2 y1))
  )
)

;; FIND NEAREST AVAILABLE AMBULANCE
(define-read-only (find-nearest-ambulance (emergency-x int) (emergency-y int))
  (let
    (
      (initial-acc { nearest-id: u0, min-distance: 999999, target-x: emergency-x, target-y: emergency-y })
    )
    (fold find-nearest-helper
      (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
      initial-acc
    )
  )
)

;; HELPER FUNCTION FOR FINDING NEAREST AMBULANCE
(define-read-only (find-nearest-helper (ambulance-id uint) (acc { nearest-id: uint, min-distance: int, target-x: int, target-y: int }))
  (match (map-get? ambulances { ambulance-id: ambulance-id })
    ambulance
      (if (and (get active ambulance) (is-eq (get status ambulance) STATUS-AVAILABLE))
        (let
          (
            (distance (calculate-distance 
                        (get location-x ambulance) 
                        (get location-y ambulance) 
                        (get target-x acc) 
                        (get target-y acc)
                      ))
          )
          (if (< distance (get min-distance acc))
            { nearest-id: ambulance-id, min-distance: distance, target-x: (get target-x acc), target-y: (get target-y acc) }
            acc
          )
        )
        acc
      )
    acc
  )
)

;; GET TOTAL STATS
(define-read-only (get-stats)
  {
    total-ambulances: (var-get total-ambulances),
    total-operators: (var-get total-operators),
    next-id: (var-get next-ambulance-id)
  }
)

;; GET STATUS HISTORY
(define-read-only (get-status-history (ambulance-id uint) (timestamp uint))
  (map-get? status-history { ambulance-id: ambulance-id, timestamp: timestamp })
)

;; GET LOCATION HISTORY
(define-read-only (get-location-history (ambulance-id uint) (timestamp uint))
  (map-get? location-history { ambulance-id: ambulance-id, timestamp: timestamp })
)
