;;Forge Gaming Platform
;; A decentralized gaming ecosystem managing mystical artifacts, chronicle achievements, and essence rewards

;; Constants and Error Codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ARTIFACT-EXISTS (err u101))
(define-constant ERR-INVALID-PARAMETERS (err u102))
(define-constant ERR-ARTIFACT-NOT-FOUND (err u103))
(define-constant ERR-CHRONICLE-LIMIT-EXCEEDED (err u104))

;; Define forge administrator
(define-data-var forge-master principal tx-sender)

;; Token for mystical essence rewards
(define-fungible-token mystical-essence)

;; NFT for ethereal artifacts
(define-non-fungible-token ethereal-artifact { artifact-id: uint })

;; Data Maps
(define-map artifact-registry
    { artifact-id: uint }
    {
        designation: (string-ascii 50),
        essence-tier: uint,
        arcane-potency: uint,
        keeper: principal
    }
)

(define-map chronicle-records
    { chronicler: principal }
    {
        milestone-count: uint,
        cumulative-valor: uint,
        latest-chronicle: uint
    }
)

(define-map essence-reserves
    { guardian: principal }
    { accumulated-essence: uint }
)

;; Data validation functions
(define-private (is-valid-artifact-id (artifact-id uint))
    (and 
        (>= artifact-id u1)
        (<= artifact-id u50000)
    )
)

(define-private (is-valid-essence-tier (tier uint))
    (and 
        (>= tier u1)
        (<= tier u7)
    )
)

(define-private (is-valid-arcane-potency (potency uint))
    (and 
        (>= potency u1)
        (<= potency u150)
    )
)

(define-private (is-valid-valor-score (valor uint))
    (and 
        (>= valor u1)
        (<= valor u2000)
    )
)

;; Forge new ethereal artifact NFT
(define-public (forge-ethereal-artifact (artifact-id uint) (designation (string-ascii 50)) (essence-tier uint) (arcane-potency uint))
    (let ((artifact-keeper tx-sender))
        (begin
            ;; Check forge authorization
            (asserts! (is-eq tx-sender (var-get forge-master)) ERR-NOT-AUTHORIZED)
            
            ;; Validate forging parameters
            (asserts! (is-valid-artifact-id artifact-id) ERR-INVALID-PARAMETERS)
            (asserts! (is-valid-essence-tier essence-tier) ERR-INVALID-PARAMETERS)
            (asserts! (is-valid-arcane-potency arcane-potency) ERR-INVALID-PARAMETERS)
            
            ;; Ensure artifact uniqueness
            (asserts! (is-none (map-get? artifact-registry { artifact-id: artifact-id })) ERR-ARTIFACT-EXISTS)
            
            ;; Forge the ethereal artifact
            (try! (nft-mint? ethereal-artifact { artifact-id: artifact-id } artifact-keeper))
            
            ;; Register artifact in the registry
            (map-set artifact-registry
                { artifact-id: artifact-id }
                {
                    designation: designation,
                    essence-tier: essence-tier,
                    arcane-potency: arcane-potency,
                    keeper: artifact-keeper
                }
            )
            (ok true)
        )
    )
)

;; Chronicle player milestone
(define-public (chronicle-milestone (chronicle-id uint) (valor-gained uint))
    (let (
        (current-chronicles (default-to { milestone-count: u0, cumulative-valor: u0, latest-chronicle: u0 }
            (map-get? chronicle-records { chronicler: tx-sender })))
    )
        (begin
            ;; Validate valor score
            (asserts! (is-valid-valor-score valor-gained) ERR-INVALID-PARAMETERS)
            
            ;; Update chronicle records
            (map-set chronicle-records
                { chronicler: tx-sender }
                {
                    milestone-count: (+ (get milestone-count current-chronicles) u1),
                    cumulative-valor: (+ (get cumulative-valor current-chronicles) valor-gained),
                    latest-chronicle: chronicle-id
                }
            )
            
            ;; Calculate and distribute mystical essence
            (let ((essence-reward (* valor-gained u15)))
                (asserts! (<= essence-reward u30000) ERR-CHRONICLE-LIMIT-EXCEEDED)
                (try! (distribute-mystical-essence tx-sender essence-reward))
            )
            (ok true)
        )
    )
)

;; Distribute mystical essence rewards
(define-private (distribute-mystical-essence (guardian principal) (essence-amount uint))
    (ft-mint? mystical-essence essence-amount guardian)
)

;; Transfer ethereal artifact custody
(define-public (transfer-artifact-custody (artifact-id uint) (new-keeper principal))
    (begin
        ;; Validate artifact identifier
        (asserts! (is-valid-artifact-id artifact-id) ERR-INVALID-PARAMETERS)
        
        ;; Retrieve artifact details and verify existence
        (let ((artifact-data (unwrap! (map-get? artifact-registry { artifact-id: artifact-id }) ERR-ARTIFACT-NOT-FOUND)))
            (begin
                ;; Verify current custody
                (asserts! (is-eq (get keeper artifact-data) tx-sender) ERR-NOT-AUTHORIZED)
                
                ;; Execute artifact transfer
                (try! (nft-transfer? ethereal-artifact { artifact-id: artifact-id } tx-sender new-keeper))
                
                ;; Update custody records
                (map-set artifact-registry
                    { artifact-id: artifact-id }
                    (merge artifact-data { keeper: new-keeper })
                )
                (ok true)
            )
        )
    )
)

;; Read-only chronicle inquiry functions
(define-read-only (get-chronicler-records (chronicler principal))
    (map-get? chronicle-records { chronicler: chronicler })
)

(define-read-only (get-artifact-details (artifact-id uint))
    (map-get? artifact-registry { artifact-id: artifact-id })
)

(define-read-only (get-essence-balance (guardian principal))
    (ft-get-balance mystical-essence guardian)
)

(define-read-only (get-forge-master)
    (var-get forge-master)
)

;; Contract initialization sequence
(begin
    ;; Initialize the mystical essence treasury
    (try! (ft-mint? mystical-essence u5000000 (var-get forge-master)))
    (ok true)
)