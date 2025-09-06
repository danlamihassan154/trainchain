;; Trainchain Credential Registry Contract
;; A comprehensive NFT-based apprenticeship credential system

;; ===========================
;; CONSTANTS & ERRORS
;; ===========================

(define-constant contract-owner tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-RECIPIENT (err u103))
(define-constant ERR-CREDENTIAL-EXPIRED (err u104))
(define-constant ERR-CREDENTIAL-REVOKED (err u105))
(define-constant ERR-CANNOT-TRANSFER (err u106))
(define-constant ERR-INVALID-AUTHORITY (err u107))

;; ===========================
;; DATA STRUCTURES
;; ===========================

;; NFT definition for credentials
(define-non-fungible-token apprentice-credential uint)

;; Credential metadata structure
(define-map credential-metadata
  { credential-id: uint }
  {
    credential-type: (string-utf8 64),
    issuer: principal,
    recipient: principal,
    issue-date: uint,
    expiration-date: (optional uint),
    skill-level: uint,
    institution: (string-utf8 128),
    description: (string-utf8 256),
    is-revoked: bool,
    revocation-reason: (optional (string-utf8 128))
  }
)

;; Track authorized credential issuers
(define-map authorized-issuers
  { issuer: principal }
  { 
    authority-level: uint,
    institution-name: (string-utf8 128),
    is-active: bool,
    authorized-by: principal,
    authorization-date: uint
  }
)

;; Track credential ownership history
(define-map credential-ownership-history
  { credential-id: uint, index: uint }
  {
    previous-owner: principal,
    new-owner: principal,
    transfer-date: uint,
    transfer-reason: (string-utf8 128)
  }
)

;; Global counters and settings
(define-data-var credential-id-counter uint u0)
(define-data-var total-credentials-issued uint u0)
(define-data-var transfer-enabled bool false)
(define-data-var batch-minting-enabled bool true)

;; ===========================
;; AUTHORIZATION FUNCTIONS
;; ===========================

(define-read-only (is-contract-owner (user principal))
  (is-eq user contract-owner)
)

(define-read-only (is-authorized-issuer (issuer principal))
  (match (map-get? authorized-issuers { issuer: issuer })
    auth-data (get is-active auth-data)
    false
  )
)

(define-read-only (get-issuer-authority-level (issuer principal))
  (match (map-get? authorized-issuers { issuer: issuer })
    auth-data (get authority-level auth-data)
    u0
  )
)

;; ===========================
;; AUTHORITY MANAGEMENT
;; ===========================

(define-public (add-authorized-issuer 
                 (new-issuer principal) 
                 (authority-level uint) 
                 (institution-name (string-utf8 128)))
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> authority-level u0) ERR-INVALID-AUTHORITY)
    (asserts! (<= authority-level u10) ERR-INVALID-AUTHORITY)
    
    ;; Check if issuer already exists
    (asserts! (is-none (map-get? authorized-issuers { issuer: new-issuer })) ERR-ALREADY-EXISTS)
    
    ;; Add the new issuer
    (map-set authorized-issuers
      { issuer: new-issuer }
      {
        authority-level: authority-level,
        institution-name: institution-name,
        is-active: true,
        authorized-by: tx-sender,
        authorization-date: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (revoke-issuer-authority (issuer principal))
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    
    (match (map-get? authorized-issuers { issuer: issuer })
      existing-data
        (begin
          (map-set authorized-issuers
            { issuer: issuer }
            (merge existing-data { is-active: false })
          )
          (ok true)
        )
      ERR-NOT-FOUND
    )
  )
)

;; ===========================
;; CORE NFT FUNCTIONS
;; ===========================

(define-public (mint-credential
                 (recipient principal)
                 (credential-type (string-utf8 64))
                 (skill-level uint)
                 (institution (string-utf8 128))
                 (description (string-utf8 256))
                 (expiration-date (optional uint)))
  (let
    (
      (new-credential-id (+ (var-get credential-id-counter) u1))
      (current-block stacks-block-height)
    )
    (begin
      ;; Authorization checks
      (asserts! (is-authorized-issuer tx-sender) ERR-UNAUTHORIZED)
      (asserts! (> skill-level u0) ERR-INVALID-RECIPIENT)
      (asserts! (<= skill-level u10) ERR-INVALID-RECIPIENT)
      
      ;; Validate expiration date if provided
      (asserts!
        (match expiration-date
          exp-date (> exp-date current-block)
          true
        )
        ERR-CREDENTIAL-EXPIRED
      )
      
      ;; Mint the NFT
      (try! (nft-mint? apprentice-credential new-credential-id recipient))
      
      ;; Store credential metadata
      (map-set credential-metadata
        { credential-id: new-credential-id }
        {
          credential-type: credential-type,
          issuer: tx-sender,
          recipient: recipient,
          issue-date: current-block,
          expiration-date: expiration-date,
          skill-level: skill-level,
          institution: institution,
          description: description,
          is-revoked: false,
          revocation-reason: none
        }
      )
      
      ;; Update counters
      (var-set credential-id-counter new-credential-id)
      (var-set total-credentials-issued (+ (var-get total-credentials-issued) u1))
      
      (ok new-credential-id)
    )
  )
)

;; ===========================
;; CREDENTIAL VERIFICATION
;; ===========================

(define-read-only (verify-credential (credential-id uint))
  (match (map-get? credential-metadata { credential-id: credential-id })
    credential-data
      (let
        (
          (current-owner (nft-get-owner? apprentice-credential credential-id))
          (is-expired 
            (match (get expiration-date credential-data)
              exp-date (<= exp-date stacks-block-height)
              false
            )
          )
        )
        (ok {
          is-valid: (and 
            (is-some current-owner)
            (not (get is-revoked credential-data))
            (not is-expired)
          ),
          owner: current-owner,
          metadata: credential-data,
          is-expired: is-expired
        })
      )
    ERR-NOT-FOUND
  )
)

(define-read-only (get-credential-metadata (credential-id uint))
  (map-get? credential-metadata { credential-id: credential-id })
)

(define-read-only (get-credential-owner (credential-id uint))
  (nft-get-owner? apprentice-credential credential-id)
)

;; ===========================
;; CREDENTIAL MANAGEMENT
;; ===========================

(define-public (revoke-credential 
                 (credential-id uint) 
                 (revocation-reason (string-utf8 128)))
  (match (map-get? credential-metadata { credential-id: credential-id })
    credential-data
      (begin
        ;; Only issuer or contract owner can revoke
        (asserts! 
          (or 
            (is-eq tx-sender (get issuer credential-data))
            (is-contract-owner tx-sender)
          ) 
          ERR-UNAUTHORIZED
        )
        
        ;; Update credential metadata to mark as revoked
        (map-set credential-metadata
          { credential-id: credential-id }
          (merge credential-data {
            is-revoked: true,
            revocation-reason: (some revocation-reason)
          })
        )
        
        (ok true)
      )
    ERR-NOT-FOUND
  )
)

(define-public (transfer-credential (credential-id uint) (new-owner principal))
  (let
    (
      (current-owner (unwrap! (nft-get-owner? apprentice-credential credential-id) ERR-NOT-FOUND))
    )
    (begin
      ;; Check if transfers are enabled globally
      (asserts! (var-get transfer-enabled) ERR-CANNOT-TRANSFER)
      
      ;; Only current owner can transfer
      (asserts! (is-eq tx-sender current-owner) ERR-UNAUTHORIZED)
      
      ;; Transfer the NFT
      (try! (nft-transfer? apprentice-credential credential-id current-owner new-owner))
      
      ;; Record the transfer in history
      (map-set credential-ownership-history
        { credential-id: credential-id, index: u0 }
        {
          previous-owner: current-owner,
          new-owner: new-owner,
          transfer-date: stacks-block-height,
          transfer-reason: u"Manual Transfer"
        }
      )
      
      (ok true)
    )
  )
)

;; ===========================
;; BATCH OPERATIONS
;; ===========================

(define-public (batch-mint-credentials
                 (recipients (list 50 principal))
                 (credential-type (string-utf8 64))
                 (skill-level uint)
                 (institution (string-utf8 128))
                 (description (string-utf8 256))
                 (expiration-date (optional uint)))
  (begin
    (asserts! (var-get batch-minting-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-authorized-issuer tx-sender) ERR-UNAUTHORIZED)
    
    ;; Use fold to mint credentials for each recipient
    (fold batch-mint-helper recipients (ok u0))
  )
)

(define-private (batch-mint-helper (recipient principal) (previous-result (response uint uint)))
  (match previous-result
    success-val
      (match (mint-credential 
               recipient
               u"Batch Certificate"
               u1
               u"Batch Institution"
               u"Batch minted credential"
               none)
        new-id (ok (+ success-val u1))
        error-val (err error-val)
      )
    error-val (err error-val)
  )
)

;; ===========================
;; ADMINISTRATIVE FUNCTIONS
;; ===========================

(define-public (toggle-transfer-enabled)
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (var-set transfer-enabled (not (var-get transfer-enabled)))
    (ok (var-get transfer-enabled))
  )
)

(define-public (toggle-batch-minting)
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (var-set batch-minting-enabled (not (var-get batch-minting-enabled)))
    (ok (var-get batch-minting-enabled))
  )
)

;; ===========================
;; READ-ONLY FUNCTIONS
;; ===========================

(define-read-only (get-total-supply)
  (var-get total-credentials-issued)
)

(define-read-only (get-next-credential-id)
  (+ (var-get credential-id-counter) u1)
)

(define-read-only (is-transfer-enabled)
  (var-get transfer-enabled)
)

(define-read-only (is-batch-minting-enabled)
  (var-get batch-minting-enabled)
)

(define-read-only (get-issuer-info (issuer principal))
  (map-get? authorized-issuers { issuer: issuer })
)

(define-read-only (get-credential-ownership-history (credential-id uint) (index uint))
  (map-get? credential-ownership-history { credential-id: credential-id, index: index })
)

;; ===========================
;; CONTRACT INITIALIZATION
;; ===========================

;; Initialize contract owner as the first authorized issuer
(map-set authorized-issuers
  { issuer: contract-owner }
  {
    authority-level: u10,
    institution-name: u"Trainchain Foundation",
    is-active: true,
    authorized-by: contract-owner,
    authorization-date: stacks-block-height
  }
)
