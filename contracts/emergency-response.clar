;; title: emergency-response
;; version: 1.0.0
;; summary: Emergency response management and ambulance allocation system
;; description: This contract manages emergency requests, automatic ambulance allocation,
;;              response tracking, cost calculation, and performance metrics

;; ERROR CONSTANTS
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-EMERGENCY-NOT-FOUND (err u201))
(define-constant ERR-AMBULANCE-NOT-AVAILABLE (err u202))
(define-constant ERR-INVALID-PRIORITY (err u203))
(define-constant ERR-INVALID-STATUS (err u204))
(define-constant ERR-ALREADY-DISPATCHED (err u205))
(define-constant ERR-PAYMENT-FAILED (err u206))

;; PRIORITY CONSTANTS
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; EMERGENCY STATUS CONSTANTS
(define-constant STATUS-PENDING u1)
(define-constant STATUS-DISPATCHED u2)
(define-constant STATUS-EN-ROUTE u3)
(define-constant STATUS-ON-SCENE u4)
(define-constant STATUS-TRANSPORTING u5)
(define-constant STATUS-COMPLETED u6)
(define-constant STATUS-CANCELLED u7)

;; COST CONSTANTS (in microSTX)
(define-constant BASE-COST u1000000) ;; 1 STX base cost
(define-constant PRIORITY-MULTIPLIER u500000) ;; 0.5 STX per priority level
(define-constant DISTANCE-RATE u10000) ;; 0.01 STX per distance unit

;; CONTRACT DATA
(define-data-var contract-owner principal tx-sender)
(define-data-var emergency-fund principal tx-sender)

;; EMERGENCY REQUEST DATA
(define-map emergency-requests
  { emergency-id: uint }
  {
    caller: principal,
    location-x: int,
    location-y: int,
    priority: uint,
    description: (string-ascii 200),
    status: uint,
    allocated-ambulance: uint,
    request-time: uint,
    dispatch-time: uint,
    arrival-time: uint,
    completion-time: uint,
    total-cost: uint,
    payment-status: bool
  }
)

;; RESPONSE METRICS DATA
(define-map response-metrics
  { emergency-id: uint }
  {
    response-time: uint,
    travel-time: uint,
    on-scene-time: uint,
    total-duration: uint,
    distance-traveled: int
  }
)

;; AMBULANCE ALLOCATION LOG
(define-map allocation-log
  { emergency-id: uint, timestamp: uint }
  {
    ambulance-id: uint,
    allocation-reason: (string-ascii 100),
    distance: int,
    operator: principal
  }
)

;; BILLING RECORDS
(define-map billing-records
  { emergency-id: uint }
  {
    base-cost: uint,
    priority-cost: uint,
    distance-cost: uint,
    total-cost: uint,
    payment-method: (string-ascii 20),
    paid: bool
  }
)

;; DATA VARIABLES
(define-data-var next-emergency-id uint u1)
(define-data-var total-emergencies uint u0)
(define-data-var total-completed uint u0)
(define-data-var total-revenue uint u0)

;; CREATE EMERGENCY REQUEST
(define-public (create-emergency (location-x int)
                                (location-y int)
                                (priority uint)
                                (description (string-ascii 200)))
  (let
    (
      (emergency-id (var-get next-emergency-id))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    ;; Verify priority is valid
    (asserts! (and (>= priority PRIORITY-LOW) (<= priority PRIORITY-CRITICAL)) ERR-INVALID-PRIORITY)
    ;; Create emergency record
    (map-set emergency-requests
      { emergency-id: emergency-id }
      {
        caller: tx-sender,
        location-x: location-x,
        location-y: location-y,
        priority: priority,
        description: description,
        status: STATUS-PENDING,
        allocated-ambulance: u0,
        request-time: current-time,
        dispatch-time: u0,
        arrival-time: u0,
        completion-time: u0,
        total-cost: u0,
        payment-status: false
      }
    )
    ;; Update counters
    (var-set next-emergency-id (+ emergency-id u1))
    (var-set total-emergencies (+ (var-get total-emergencies) u1))
    ;; Print event
    (print { event: "emergency-created", emergency-id: emergency-id, priority: priority, caller: tx-sender })
    ;; Try to auto-dispatch if possible
    (try! (auto-dispatch emergency-id))
    (ok emergency-id)
  )
)

;; AUTO-DISPATCH AMBULANCE
(define-public (auto-dispatch (emergency-id uint))
  (let
    (
      (emergency-data (unwrap! (map-get? emergency-requests { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (nearest-result (contract-call? .ambulance-registry find-nearest-ambulance 
                                     (get location-x emergency-data) 
                                     (get location-y emergency-data)))
    )
    ;; Verify emergency is still pending
    (asserts! (is-eq (get status emergency-data) STATUS-PENDING) ERR-ALREADY-DISPATCHED)
    ;; Check if we found an available ambulance
    (asserts! (> (get nearest-id nearest-result) u0) ERR-AMBULANCE-NOT-AVAILABLE)
    ;; Update emergency status
    (map-set emergency-requests
      { emergency-id: emergency-id }
      (merge emergency-data {
        status: STATUS-DISPATCHED,
        allocated-ambulance: (get nearest-id nearest-result),
        dispatch-time: current-time
      })
    )
    ;; Update ambulance status to busy
    (try! (contract-call? .ambulance-registry update-status 
                         (get nearest-id nearest-result) 
                         u2 ;; STATUS-BUSY
                         "Dispatched to emergency"))
    ;; Record allocation
    (map-set allocation-log
      { emergency-id: emergency-id, timestamp: current-time }
      {
        ambulance-id: (get nearest-id nearest-result),
        allocation-reason: "Auto-dispatch nearest available",
        distance: (get min-distance nearest-result),
        operator: tx-sender
      }
    )
    ;; Print event
    (print { event: "ambulance-dispatched", emergency-id: emergency-id, ambulance-id: (get nearest-id nearest-result) })
    (ok (get nearest-id nearest-result))
  )
)

;; UPDATE EMERGENCY STATUS
(define-public (update-emergency-status (emergency-id uint) (new-status uint))
  (let
    (
      (emergency-data (unwrap! (map-get? emergency-requests { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (ambulance-data (unwrap-panic (contract-call? .ambulance-registry get-ambulance (get allocated-ambulance emergency-data))))
    )
    ;; Only ambulance operator can update status
    (asserts! (is-eq tx-sender (get operator ambulance-data)) ERR-NOT-AUTHORIZED)
    ;; Verify status is valid
    (asserts! (and (>= new-status STATUS-PENDING) (<= new-status STATUS-CANCELLED)) ERR-INVALID-STATUS)
    ;; Update emergency based on status
    (if (is-eq new-status STATUS-ON-SCENE)
      (map-set emergency-requests
        { emergency-id: emergency-id }
        (merge emergency-data { status: new-status, arrival-time: current-time })
      )
      (if (is-eq new-status STATUS-COMPLETED)
        (begin
          (map-set emergency-requests
            { emergency-id: emergency-id }
            (merge emergency-data { status: new-status, completion-time: current-time })
          )
          ;; Calculate final cost and metrics
          (try! (calculate-final-cost emergency-id))
          (try! (calculate-response-metrics emergency-id))
          ;; Free up ambulance
          (try! (contract-call? .ambulance-registry update-status 
                               (get allocated-ambulance emergency-data) 
                               u1 ;; STATUS-AVAILABLE
                               "Emergency completed"))
          ;; Update completion counter
          (var-set total-completed (+ (var-get total-completed) u1))
        )
        (map-set emergency-requests
          { emergency-id: emergency-id }
          (merge emergency-data { status: new-status })
        )
      )
    )
    ;; Print event
    (print { event: "status-updated", emergency-id: emergency-id, new-status: new-status })
    (ok true)
  )
)

;; CALCULATE FINAL COST
(define-private (calculate-final-cost (emergency-id uint))
  (let
    (
      (emergency-data (unwrap! (map-get? emergency-requests { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (distance (get min-distance (contract-call? .ambulance-registry find-nearest-ambulance 
                                                 (get location-x emergency-data) 
                                                 (get location-y emergency-data))))
      (base-cost BASE-COST)
      (priority-cost (* (get priority emergency-data) PRIORITY-MULTIPLIER))
      (distance-cost (* (to-uint distance) DISTANCE-RATE))
      (total-cost (+ base-cost priority-cost distance-cost))
    )
    ;; Record billing information
    (map-set billing-records
      { emergency-id: emergency-id }
      {
        base-cost: base-cost,
        priority-cost: priority-cost,
        distance-cost: distance-cost,
        total-cost: total-cost,
        payment-method: "STX",
        paid: false
      }
    )
    ;; Update emergency record with cost
    (map-set emergency-requests
      { emergency-id: emergency-id }
      (merge emergency-data { total-cost: total-cost })
    )
    (ok total-cost)
  )
)

;; CALCULATE RESPONSE METRICS
(define-private (calculate-response-metrics (emergency-id uint))
  (let
    (
      (emergency-data (unwrap! (map-get? emergency-requests { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (response-time (- (get dispatch-time emergency-data) (get request-time emergency-data)))
      (travel-time (- (get arrival-time emergency-data) (get dispatch-time emergency-data)))
      (on-scene-time (- (get completion-time emergency-data) (get arrival-time emergency-data)))
      (total-duration (- (get completion-time emergency-data) (get request-time emergency-data)))
      (distance-traveled (get min-distance (contract-call? .ambulance-registry find-nearest-ambulance 
                                                          (get location-x emergency-data) 
                                                          (get location-y emergency-data))))
    )
    ;; Store metrics
    (map-set response-metrics
      { emergency-id: emergency-id }
      {
        response-time: response-time,
        travel-time: travel-time,
        on-scene-time: on-scene-time,
        total-duration: total-duration,
        distance-traveled: distance-traveled
      }
    )
    (ok true)
  )
)

;; PROCESS PAYMENT
(define-public (process-payment (emergency-id uint))
  (let
    (
      (emergency-data (unwrap! (map-get? emergency-requests { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (billing-data (unwrap! (map-get? billing-records { emergency-id: emergency-id }) ERR-EMERGENCY-NOT-FOUND))
      (total-cost (get total-cost billing-data))
    )
    ;; Only emergency caller can pay
    (asserts! (is-eq tx-sender (get caller emergency-data)) ERR-NOT-AUTHORIZED)
    ;; Transfer payment to emergency fund
    (try! (stx-transfer? total-cost tx-sender (var-get emergency-fund)))
    ;; Update payment status
    (map-set emergency-requests
      { emergency-id: emergency-id }
      (merge emergency-data { payment-status: true })
    )
    (map-set billing-records
      { emergency-id: emergency-id }
      (merge billing-data { paid: true })
    )
    ;; Update revenue
    (var-set total-revenue (+ (var-get total-revenue) total-cost))
    ;; Print event
    (print { event: "payment-processed", emergency-id: emergency-id, amount: total-cost })
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS

;; GET EMERGENCY INFO
(define-read-only (get-emergency (emergency-id uint))
  (map-get? emergency-requests { emergency-id: emergency-id })
)

;; GET RESPONSE METRICS
(define-read-only (get-response-metrics (emergency-id uint))
  (map-get? response-metrics { emergency-id: emergency-id })
)

;; GET BILLING INFO
(define-read-only (get-billing-info (emergency-id uint))
  (map-get? billing-records { emergency-id: emergency-id })
)

;; GET ALLOCATION LOG
(define-read-only (get-allocation-log (emergency-id uint) (timestamp uint))
  (map-get? allocation-log { emergency-id: emergency-id, timestamp: timestamp })
)

;; GET PENDING EMERGENCIES
(define-read-only (get-pending-emergencies)
  (filter is-pending (list
    u1 u2 u3 u4 u5 u6 u7 u8 u9 u10
    u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
  ))
)

;; CHECK IF EMERGENCY IS PENDING
(define-read-only (is-pending (emergency-id uint))
  (match (map-get? emergency-requests { emergency-id: emergency-id })
    emergency (is-eq (get status emergency) STATUS-PENDING)
    false
  )
)

;; GET SYSTEM STATS
(define-read-only (get-system-stats)
  {
    total-emergencies: (var-get total-emergencies),
    total-completed: (var-get total-completed),
    total-revenue: (var-get total-revenue),
    next-emergency-id: (var-get next-emergency-id),
    completion-rate: (if (> (var-get total-emergencies) u0)
                      (/ (* (var-get total-completed) u100) (var-get total-emergencies))
                      u0)
  }
)

;; CALCULATE COST ESTIMATE
(define-read-only (estimate-cost (priority uint) (distance-estimate int))
  (let
    (
      (base BASE-COST)
      (priority-addon (* priority PRIORITY-MULTIPLIER))
      (distance-addon (* (to-uint distance-estimate) DISTANCE-RATE))
    )
    (+ base priority-addon distance-addon)
  )
)

;; GET AVERAGE RESPONSE TIME
(define-read-only (get-average-response-time)
  ;; This is a simplified version - in practice you'd iterate through all metrics
  (if (> (var-get total-completed) u0)
    (/ u3600 (var-get total-completed)) ;; Simplified calculation
    u0
  )
)
