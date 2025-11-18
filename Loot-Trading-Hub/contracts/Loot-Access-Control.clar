;; Loot Box Economy Manager
;; Manages configurable loot box types with dynamic pricing, supply controls, temporal availability windows, purchase tracking, and administrative governance for a fantasy gaming economy

(define-constant contract-owner tx-sender)

(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-SYSTEM-PAUSED (err u103))
(define-constant ERR-NOT-AVAILABLE (err u104))
(define-constant ERR-SUPPLY-EXCEEDED (err u105))
(define-constant ERR-PRICE-INVALID (err u106))
(define-constant ERR-SUPPLY-INVALID (err u107))
(define-constant ERR-TIMEFRAME-INVALID (err u108))
(define-constant ERR-PRINCIPAL-INVALID (err u109))
(define-constant ERR-STRING-INVALID (err u110))

(define-constant box-id-common u1)
(define-constant box-id-warrior u2)
(define-constant box-id-mage u3)
(define-constant box-id-archer u4)
(define-constant box-id-legendary u5)

(define-constant max-supply-cap u1000000)
(define-constant max-price-limit u100000000)
(define-constant min-price-limit u1000000)

(define-data-var next-box-id uint u6)
(define-data-var global-pause-enabled bool false)

(define-map loot-box-configs
  { box-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    price-microstx: uint,
    max-supply: uint,
    minted-count: uint,
    available-from: uint,
    available-until: uint,
    is-active: bool,
    is-paused: bool,
    created-at: uint,
    updated-at: uint,
    rarity-weights: (list 5 uint),
    bonus-multiplier: uint
  }
)

(define-map admin-permissions principal bool)

(define-map purchase-statistics
  { box-id: uint }
  {
    total-purchases: uint,
    total-openings: uint,
    revenue-collected: uint,
    last-purchase-time: uint
  }
)

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-admin)
  (or (is-contract-owner) (default-to false (map-get? admin-permissions tx-sender)))
)

(define-private (is-valid-principal (principal-address principal))
  (and 
    (not (is-eq principal-address contract-owner))
    (not (is-eq principal-address (as-contract tx-sender)))
  )
)

(define-private (box-exists (box-id uint))
  (is-some (map-get? loot-box-configs { box-id: box-id }))
)

(define-private (is-valid-name (text (string-ascii 50)))
  (> (len text) u0)
)

(define-private (is-valid-description (text (string-ascii 200)))
  (> (len text) u0)
)

(define-read-only (get-box-details (box-id uint))
  (let
    (
      (config (map-get? loot-box-configs { box-id: box-id }))
      (stats (map-get? purchase-statistics { box-id: box-id }))
    )
    (match config
      box-data (ok {
        configuration: box-data,
        statistics: (default-to {
          total-purchases: u0,
          total-openings: u0,
          revenue-collected: u0,
          last-purchase-time: u0
        } stats)
      })
      ERR-NOT-FOUND
    )
  )
)

(define-read-only (get-all-boxes)
  (ok (list 
    (get-box-details box-id-common)
    (get-box-details box-id-warrior)
    (get-box-details box-id-mage)
    (get-box-details box-id-archer)
    (get-box-details box-id-legendary)
  ))
)

(define-read-only (is-purchasable (box-id uint))
  (let
    (
      (config (unwrap! (map-get? loot-box-configs { box-id: box-id }) ERR-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (system-paused (var-get global-pause-enabled))
    )
    (ok (and
      (get is-active config)
      (not (get is-paused config))
      (not system-paused)
      (>= current-time (get available-from config))
      (<= current-time (get available-until config))
      (< (get minted-count config) (get max-supply config))
    ))
  )
)

(define-read-only (get-price (box-id uint))
  (match (map-get? loot-box-configs { box-id: box-id })
    config (ok (get price-microstx config))
    ERR-NOT-FOUND
  )
)

(define-read-only (get-remaining-supply (box-id uint))
  (match (map-get? loot-box-configs { box-id: box-id })
    config (ok (- (get max-supply config) (get minted-count config)))
    ERR-NOT-FOUND
  )
)

(define-public (add-admin (admin-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-valid-principal admin-address) ERR-PRINCIPAL-INVALID)
    (ok (map-set admin-permissions admin-address true))
  )
)

(define-public (remove-admin (admin-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-valid-principal admin-address) ERR-PRINCIPAL-INVALID)
    (ok (map-delete admin-permissions admin-address))
  )
)

(define-public (create-box-type 
  (name (string-ascii 50))
  (description (string-ascii 200))
  (price-microstx uint)
  (max-supply uint)
  (available-from uint)
  (available-until uint)
  (rarity-weights (list 5 uint))
  (bonus-multiplier uint)
)
  (let
    (
      (new-id (var-get next-box-id))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (is-valid-name name) ERR-STRING-INVALID)
    (asserts! (is-valid-description description) ERR-STRING-INVALID)
    (asserts! (and (>= price-microstx min-price-limit) (<= price-microstx max-price-limit)) ERR-PRICE-INVALID)
    (asserts! (and (> max-supply u0) (<= max-supply max-supply-cap)) ERR-SUPPLY-INVALID)
    (asserts! (< available-from available-until) ERR-TIMEFRAME-INVALID)
    (asserts! (is-eq (len rarity-weights) u5) ERR-INVALID-INPUT)
    (asserts! (> bonus-multiplier u0) ERR-INVALID-INPUT)
    
    (map-set loot-box-configs
      { box-id: new-id }
      {
        name: name,
        description: description,
        price-microstx: price-microstx,
        max-supply: max-supply,
        minted-count: u0,
        available-from: available-from,
        available-until: available-until,
        is-active: true,
        is-paused: false,
        created-at: current-time,
        updated-at: current-time,
        rarity-weights: rarity-weights,
        bonus-multiplier: bonus-multiplier
      }
    )
    
    (map-set purchase-statistics
      { box-id: new-id }
      {
        total-purchases: u0,
        total-openings: u0,
        revenue-collected: u0,
        last-purchase-time: u0
      }
    )
    
    (var-set next-box-id (+ new-id u1))
    (ok new-id)
  )
)

(define-public (update-price (box-id uint) (new-price uint))
  (let
    (
      (config (unwrap! (map-get? loot-box-configs { box-id: box-id }) ERR-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (box-exists box-id) ERR-NOT-FOUND)
    (asserts! (and (>= new-price min-price-limit) (<= new-price max-price-limit)) ERR-PRICE-INVALID)
    
    (ok (map-set loot-box-configs
      { box-id: box-id }
      (merge config { 
        price-microstx: new-price,
        updated-at: current-time
      })
    ))
  )
)

(define-public (update-availability 
  (box-id uint) 
  (new-max-supply uint) 
  (new-start uint) 
  (new-end uint)
  (active-status bool)
)
  (let
    (
      (config (unwrap! (map-get? loot-box-configs { box-id: box-id }) ERR-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (box-exists box-id) ERR-NOT-FOUND)
    (asserts! (and (> new-max-supply u0) (<= new-max-supply max-supply-cap)) ERR-SUPPLY-INVALID)
    (asserts! (< new-start new-end) ERR-TIMEFRAME-INVALID)
    (asserts! (>= new-max-supply (get minted-count config)) ERR-SUPPLY-INVALID)
    
    (ok (map-set loot-box-configs
      { box-id: box-id }
      (merge config { 
        max-supply: new-max-supply,
        available-from: new-start,
        available-until: new-end,
        is-active: active-status,
        updated-at: current-time
      })
    ))
  )
)

(define-public (set-pause-state (box-id uint) (paused bool))
  (let
    (
      (config (unwrap! (map-get? loot-box-configs { box-id: box-id }) ERR-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (box-exists box-id) ERR-NOT-FOUND)
    
    (ok (map-set loot-box-configs
      { box-id: box-id }
      (merge config { 
        is-paused: paused,
        updated-at: current-time
      })
    ))
  )
)

(define-public (set-global-pause (paused bool))
  (begin
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (ok (var-set global-pause-enabled paused))
  )
)

(define-public (record-purchase (box-id uint) (quantity uint))
  (let
    (
      (config (unwrap! (map-get? loot-box-configs { box-id: box-id }) ERR-NOT-FOUND))
      (stats (default-to {
        total-purchases: u0,
        total-openings: u0,
        revenue-collected: u0,
        last-purchase-time: u0
      } (map-get? purchase-statistics { box-id: box-id })))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (new-minted (+ (get minted-count config) quantity))
      (revenue (+ (get revenue-collected stats) (* quantity (get price-microstx config))))
    )
    (asserts! (box-exists box-id) ERR-NOT-FOUND)
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    (asserts! (<= new-minted (get max-supply config)) ERR-SUPPLY-EXCEEDED)
    
    (map-set loot-box-configs
      { box-id: box-id }
      (merge config { minted-count: new-minted })
    )
    
    (map-set purchase-statistics
      { box-id: box-id }
      (merge stats {
        total-purchases: (+ (get total-purchases stats) quantity),
        revenue-collected: revenue,
        last-purchase-time: current-time
      })
    )
    
    (ok true)
  )
)

(define-public (record-opening (box-id uint) (quantity uint))
  (let
    (
      (stats (default-to {
        total-purchases: u0,
        total-openings: u0,
        revenue-collected: u0,
        last-purchase-time: u0
      } (map-get? purchase-statistics { box-id: box-id })))
    )
    (asserts! (box-exists box-id) ERR-NOT-FOUND)
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    
    (ok (map-set purchase-statistics
      { box-id: box-id }
      (merge stats {
        total-openings: (+ (get total-openings stats) quantity)
      })
    ))
  )
)

(define-private (setup-initial-boxes)
  (begin
    (map-set loot-box-configs
      { box-id: box-id-common }
      {
        name: "Common Loot Box",
        description: "Basic loot box with common items and small chance for rare drops",
        price-microstx: u5000000,
        max-supply: u100000,
        minted-count: u0,
        available-from: u0,
        available-until: u999999999999,
        is-active: true,
        is-paused: false,
        created-at: u0,
        updated-at: u0,
        rarity-weights: (list u6000 u2500 u1000 u400 u100),
        bonus-multiplier: u100
      }
    )
    
    (map-set loot-box-configs
      { box-id: box-id-warrior }
      {
        name: "Warrior Loot Box",
        description: "Warrior-themed box with weapons and armor",
        price-microstx: u10000000,
        max-supply: u50000,
        minted-count: u0,
        available-from: u0,
        available-until: u999999999999,
        is-active: true,
        is-paused: false,
        created-at: u0,
        updated-at: u0,
        rarity-weights: (list u5000 u3000 u1500 u500 u100),
        bonus-multiplier: u110
      }
    )
    
    (map-set loot-box-configs
      { box-id: box-id-mage }
      {
        name: "Mage Loot Box",
        description: "Magical items and spell components",
        price-microstx: u10000000,
        max-supply: u50000,
        minted-count: u0,
        available-from: u0,
        available-until: u999999999999,
        is-active: true,
        is-paused: false,
        created-at: u0,
        updated-at: u0,
        rarity-weights: (list u5000 u3000 u1500 u500 u100),
        bonus-multiplier: u110
      }
    )
    
    (map-set loot-box-configs
      { box-id: box-id-archer }
      {
        name: "Archer Loot Box",
        description: "Ranged weapons and agility gear",
        price-microstx: u10000000,
        max-supply: u50000,
        minted-count: u0,
        available-from: u0,
        available-until: u999999999999,
        is-active: true,
        is-paused: false,
        created-at: u0,
        updated-at: u0,
        rarity-weights: (list u5000 u3000 u1500 u500 u100),
        bonus-multiplier: u110
      }
    )
    
    (map-set loot-box-configs
      { box-id: box-id-legendary }
      {
        name: "Legendary Loot Box",
        description: "Premium box with guaranteed rare items",
        price-microstx: u50000000,
        max-supply: u10000,
        minted-count: u0,
        available-from: u0,
        available-until: u999999999999,
        is-active: true,
        is-paused: false,
        created-at: u0,
        updated-at: u0,
        rarity-weights: (list u2000 u3000 u3000 u1500 u500),
        bonus-multiplier: u150
      }
    )
    
    (map-set purchase-statistics { box-id: box-id-common } {
      total-purchases: u0, total-openings: u0, revenue-collected: u0, last-purchase-time: u0
    })
    (map-set purchase-statistics { box-id: box-id-warrior } {
      total-purchases: u0, total-openings: u0, revenue-collected: u0, last-purchase-time: u0
    })
    (map-set purchase-statistics { box-id: box-id-mage } {
      total-purchases: u0, total-openings: u0, revenue-collected: u0, last-purchase-time: u0
    })
    (map-set purchase-statistics { box-id: box-id-archer } {
      total-purchases: u0, total-openings: u0, revenue-collected: u0, last-purchase-time: u0
    })
    (map-set purchase-statistics { box-id: box-id-legendary } {
      total-purchases: u0, total-openings: u0, revenue-collected: u0, last-purchase-time: u0
    })
  )
)

(setup-initial-boxes)