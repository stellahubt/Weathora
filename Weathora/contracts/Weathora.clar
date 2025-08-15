;; WeatherNet - Decentralized Weather Data Oracle
;; A robust weather monitoring system for temperature, humidity, and atmospheric data

;; Constants
(define-constant WEATHER-STATION-OPERATOR tx-sender)
(define-constant ERR-ACCESS-DENIED (err u200))
(define-constant ERR-STATION-EXISTS (err u201))
(define-constant ERR-STATION-OFFLINE (err u202))
(define-constant ERR-INVALID-READING (err u203))
(define-constant ERR-OUTDATED-DATA (err u204))
(define-constant ERR-INSUFFICIENT-BOND (err u205))
(define-constant ERR-STATION-INACTIVE (err u206))
(define-constant ERR-EXTREME-VARIANCE (err u207))
(define-constant ERR-INVALID-LOCATION (err u208))
(define-constant ERR-INVALID-PRECISION (err u209))

;; Minimum bond required to become a weather station (in microSTX)
(define-constant MIN-STATION-BOND u1000000) ;; 1 STX

;; Maximum age for weather data (in blocks)
(define-constant MAX-READING-AGE u144) ;; ~24 hours

;; Maximum allowed reading variance percentage (basis points)
(define-constant MAX-VARIANCE u2000) ;; 20%

;; Maximum precision places allowed
(define-constant MAX-PRECISION u18)

;; Maximum reading value (to prevent overflow)
(define-constant MAX-READING-VALUE u340282366920938463463374607431768211455) ;; uint max

;; Data Variables
(define-data-var network-operational bool true)
(define-data-var total-stations uint u0)
(define-data-var chief-meteorologist (optional principal) none)

;; Whitelist of monitored locations
(define-map monitored-locations (string-ascii 32) bool)

;; Data Maps
;; Weather station registry
(define-map weather-stations
    principal
    {
        is-operational: bool,
        bond-amount: uint,
        reliability-score: uint,
        total-readings: uint,
        last-report-height: uint
    }
)

;; Weather readings for different locations
(define-map weather-readings
    (string-ascii 32) ;; location code
    {
        reading: uint,
        precision: uint,
        last-update: uint,
        reading-count: uint,
        station: principal
    }
)

;; Aggregated weather data
(define-map aggregated-readings
    (string-ascii 32) ;; location code
    {
        median-reading: uint,
        average-reading: uint,
        min-reading: uint,
        max-reading: uint,
        precision: uint,
        last-aggregation: uint,
        data-points: uint,
        confidence-level: uint
    }
)

;; Reading submissions for aggregation
(define-map reading-submissions
    {location: (string-ascii 32), station: principal}
    {
        reading: uint,
        timestamp: uint,
        processed: bool
    }
)

;; Station bonds
(define-map station-bonds
    principal
    uint
)

;; Input validation functions

;; Validate location code - only alphanumeric characters allowed
(define-read-only (is-valid-location (location (string-ascii 32)))
    (let (
        (location-length (len location))
    )
    (and
        (> location-length u0)
        (<= location-length u32)
        ;; Check if location is in monitored list (if whitelist is being used)
        (default-to true (map-get? monitored-locations location))
        ;; Additional checks can be added here for character validation
    ))
)

;; Validate precision parameter
(define-read-only (is-valid-precision (precision uint))
    (and
        (>= precision u0)
        (<= precision MAX-PRECISION)
    )
)

;; Validate reading parameter
(define-read-only (is-valid-reading (reading uint))
    (and
        (> reading u0)
        (<= reading MAX-READING-VALUE)
    )
)

;; Read-only functions

;; Get weather station information
(define-read-only (get-station-info (station principal))
    (map-get? weather-stations station)
)

;; Get weather reading for a location
(define-read-only (get-weather-reading (location (string-ascii 32)))
    (if (is-valid-location location)
        (map-get? weather-readings location)
        none
    )
)

;; Get aggregated reading for a location
(define-read-only (get-aggregated-reading (location (string-ascii 32)))
    (if (is-valid-location location)
        (map-get? aggregated-readings location)
        none
    )
)

;; Get latest reading with staleness check
(define-read-only (get-latest-reading (location (string-ascii 32)))
    (if (is-valid-location location)
        (match (map-get? aggregated-readings location)
            reading-data 
            (if (> (- stacks-block-height (get last-aggregation reading-data)) MAX-READING-AGE)
                (err ERR-OUTDATED-DATA)
                (ok {
                    reading: (get median-reading reading-data),
                    precision: (get precision reading-data),
                    timestamp: (get last-aggregation reading-data),
                    confidence: (get confidence-level reading-data)
                })
            )
            (err ERR-STATION-OFFLINE)
        )
        (err ERR-INVALID-LOCATION)
    )
)

;; Check if network is operational
(define-read-only (is-network-operational)
    (var-get network-operational)
)

;; Get total number of stations
(define-read-only (get-total-stations)
    (var-get total-stations)
)

;; Check if station is operational and has sufficient bond
(define-read-only (is-valid-station (station principal))
    (match (map-get? weather-stations station)
        station-data
        (and 
            (get is-operational station-data)
            (>= (get bond-amount station-data) MIN-STATION-BOND)
        )
        false
    )
)

;; Calculate reading variance between two readings
(define-read-only (calculate-variance (reading1 uint) (reading2 uint))
    (let (
        (higher (if (> reading1 reading2) reading1 reading2))
        (lower (if (> reading1 reading2) reading2 reading1))
        (diff (- higher lower))
        (variance (* (/ diff lower) u10000))
    )
    variance)
)

;; Admin functions

;; Add location to monitored list (only station operator)
(define-public (add-monitored-location (location (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender WEATHER-STATION-OPERATOR) ERR-ACCESS-DENIED)
        (asserts! (> (len location) u0) ERR-INVALID-LOCATION)
        (map-set monitored-locations location true)
        (ok true)
    )
)

;; Remove location from monitored list (only station operator)
(define-public (remove-monitored-location (location (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender WEATHER-STATION-OPERATOR) ERR-ACCESS-DENIED)
        (map-delete monitored-locations location)
        (ok true)
    )
)

;; Public functions

;; Register as a weather station
(define-public (register-station)
    (let (
        (station tx-sender)
        (bond-amount (stx-get-balance tx-sender))
    )
    (asserts! (var-get network-operational) ERR-ACCESS-DENIED)
    (asserts! (is-none (map-get? weather-stations station)) ERR-STATION-EXISTS)
    (asserts! (>= bond-amount MIN-STATION-BOND) ERR-INSUFFICIENT-BOND)
    
    ;; Transfer bond to contract
    (try! (stx-transfer? MIN-STATION-BOND tx-sender (as-contract tx-sender)))
    
    ;; Register station
    (map-set weather-stations station {
        is-operational: true,
        bond-amount: MIN-STATION-BOND,
        reliability-score: u100,
        total-readings: u0,
        last-report-height: stacks-block-height
    })
    
    ;; Track bond
    (map-set station-bonds station MIN-STATION-BOND)
    
    ;; Update total stations
    (var-set total-stations (+ (var-get total-stations) u1))
    
    (ok true))
)

;; Decommission station
(define-public (decommission-station)
    (let (
        (station tx-sender)
        (station-data (unwrap! (map-get? weather-stations station) ERR-STATION-OFFLINE))
        (bond (get bond-amount station-data))
    )
    (asserts! (var-get network-operational) ERR-ACCESS-DENIED)
    (asserts! (get is-operational station-data) ERR-STATION-INACTIVE)
    
    ;; Deactivate station
    (map-set weather-stations station (merge station-data {is-operational: false}))
    
    ;; Return bond
    (try! (as-contract (stx-transfer? bond tx-sender station)))
    
    ;; Remove bond tracking
    (map-delete station-bonds station)
    
    ;; Update total stations
    (var-set total-stations (- (var-get total-stations) u1))
    
    (ok true))
)

;; Submit weather reading with comprehensive input validation
(define-public (submit-reading (location (string-ascii 32)) (reading uint) (precision uint))
    (let (
        (station tx-sender)
        (station-data (unwrap! (map-get? weather-stations station) ERR-STATION-OFFLINE))
    )
    ;; Comprehensive input validation
    (asserts! (var-get network-operational) ERR-ACCESS-DENIED)
    (asserts! (get is-operational station-data) ERR-STATION-INACTIVE)
    (asserts! (is-valid-location location) ERR-INVALID-LOCATION)
    (asserts! (is-valid-reading reading) ERR-INVALID-READING)
    (asserts! (is-valid-precision precision) ERR-INVALID-PRECISION)
    
    ;; Check for reasonable reading variance if previous reading exists
    (match (map-get? weather-readings location)
        existing-reading
        (let ((variance (calculate-variance reading (get reading existing-reading))))
            (asserts! (<= variance MAX-VARIANCE) ERR-EXTREME-VARIANCE)
        )
        true ;; No existing reading, allow any reading
    )
    
    ;; Update weather reading with validated inputs
    (map-set weather-readings location {
        reading: reading,
        precision: precision,
        last-update: stacks-block-height,
        reading-count: (match (map-get? weather-readings location)
            existing (+ (get reading-count existing) u1)
            u1
        ),
        station: station
    })
    
    ;; Record submission for aggregation with validated inputs
    (map-set reading-submissions {location: location, station: station} {
        reading: reading,
        timestamp: stacks-block-height,
        processed: false
    })
    
    ;; Update station stats
    (map-set weather-stations station (merge station-data {
        total-readings: (+ (get total-readings station-data) u1),
        last-report-height: stacks-block-height
    }))
    
    (ok true))
)