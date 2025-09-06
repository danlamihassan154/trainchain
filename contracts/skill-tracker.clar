;; Trainchain Skill Tracker Contract
;; Manages skill-based tokens and achievement tracking for apprenticeship programs

;; ===========================
;; CONSTANTS & ERRORS
;; ===========================

(define-constant contract-owner tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INSUFFICIENT-BALANCE (err u203))
(define-constant ERR-INVALID-SKILL-LEVEL (err u204))
(define-constant ERR-SKILL-LOCKED (err u205))
(define-constant ERR-INVALID-PREREQUISITE (err u206))
(define-constant ERR-ACHIEVEMENT-NOT-UNLOCKED (err u207))

;; ===========================
;; DATA STRUCTURES
;; ===========================

;; Fungible token for skill points
(define-fungible-token skill-points)

;; Skill category definitions
(define-map skill-categories
  { category-id: uint }
  {
    name: (string-utf8 64),
    description: (string-utf8 256),
    created-by: principal,
    is-active: bool,
    prerequisite-category: (optional uint)
  }
)

;; Individual skill definitions within categories
(define-map skills
  { skill-id: uint }
  {
    skill-name: (string-utf8 64),
    category-id: uint,
    difficulty-level: uint,
    points-required: uint,
    max-level: uint,
    description: (string-utf8 256),
    is-active: bool,
    created-by: principal
  }
)

;; User skill progress tracking
(define-map user-skill-progress
  { user: principal, skill-id: uint }
  {
    current-level: uint,
    points-earned: uint,
    last-updated: uint,
    completion-date: (optional uint),
    mentor: (optional principal),
    progress-notes: (string-utf8 256)
  }
)

;; Achievement badges system
(define-map achievements
  { achievement-id: uint }
  {
    name: (string-utf8 64),
    description: (string-utf8 256),
    required-skills: (list 10 uint),
    points-reward: uint,
    badge-icon: (string-utf8 128),
    is-active: bool,
    created-by: principal
  }
)

;; User achievement tracking
(define-map user-achievements
  { user: principal, achievement-id: uint }
  {
    unlocked-date: uint,
    verified-by: principal,
    verification-notes: (string-utf8 256)
  }
)

;; Mentorship relationships
(define-map mentorships
  { mentor: principal, apprentice: principal }
  {
    start-date: uint,
    end-date: (optional uint),
    skills-focus: (list 5 uint),
    status: (string-utf8 32),
    notes: (string-utf8 256)
  }
)

;; Global counters
(define-data-var skill-id-counter uint u0)
(define-data-var category-id-counter uint u0)
(define-data-var achievement-id-counter uint u0)
(define-data-var total-skill-points-issued uint u0)

;; System settings
(define-data-var skill-points-per-level uint u10)
(define-data-var max-skill-level uint u10)
(define-data-var mentorship-enabled bool true)

;; ===========================
;; AUTHORIZATION FUNCTIONS
;; ===========================

(define-read-only (is-contract-owner (user principal))
  (is-eq user contract-owner)
)

(define-read-only (is-mentor (user principal) (apprentice principal))
  (is-some (map-get? mentorships { mentor: user, apprentice: apprentice }))
)

;; ===========================
;; SKILL CATEGORY MANAGEMENT
;; ===========================

(define-public (create-skill-category 
                 (name (string-utf8 64))
                 (description (string-utf8 256))
                 (prerequisite-category (optional uint)))
  (let
    (
      (new-category-id (+ (var-get category-id-counter) u1))
    )
    (begin
      (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
      
      ;; Validate prerequisite category exists if provided
      (asserts!
        (match prerequisite-category
          prereq-id (is-some (map-get? skill-categories { category-id: prereq-id }))
          true
        )
        ERR-INVALID-PREREQUISITE
      )
      
      ;; Create the new category
      (map-set skill-categories
        { category-id: new-category-id }
        {
          name: name,
          description: description,
          created-by: tx-sender,
          is-active: true,
          prerequisite-category: prerequisite-category
        }
      )
      
      (var-set category-id-counter new-category-id)
      (ok new-category-id)
    )
  )
)

;; ===========================
;; SKILL MANAGEMENT
;; ===========================

(define-public (create-skill
                 (skill-name (string-utf8 64))
                 (category-id uint)
                 (difficulty-level uint)
                 (points-required uint)
                 (max-level uint)
                 (description (string-utf8 256)))
  (let
    (
      (new-skill-id (+ (var-get skill-id-counter) u1))
    )
    (begin
      (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
      (asserts! (> difficulty-level u0) ERR-INVALID-SKILL-LEVEL)
      (asserts! (<= difficulty-level u5) ERR-INVALID-SKILL-LEVEL)
      (asserts! (> max-level u0) ERR-INVALID-SKILL-LEVEL)
      (asserts! (<= max-level u20) ERR-INVALID-SKILL-LEVEL)
      
      ;; Verify category exists
      (asserts! (is-some (map-get? skill-categories { category-id: category-id })) ERR-NOT-FOUND)
      
      ;; Create the skill
      (map-set skills
        { skill-id: new-skill-id }
        {
          skill-name: skill-name,
          category-id: category-id,
          difficulty-level: difficulty-level,
          points-required: points-required,
          max-level: max-level,
          description: description,
          is-active: true,
          created-by: tx-sender
        }
      )
      
      (var-set skill-id-counter new-skill-id)
      (ok new-skill-id)
    )
  )
)

;; ===========================
;; SKILL PROGRESS TRACKING
;; ===========================

(define-public (award-skill-points
                 (user principal)
                 (skill-id uint)
                 (points uint)
                 (mentor (optional principal))
                 (notes (string-utf8 256)))
  (let
    (
      (skill-data (unwrap! (map-get? skills { skill-id: skill-id }) ERR-NOT-FOUND))
      (current-progress (default-to
        {
          current-level: u0,
          points-earned: u0,
          last-updated: u0,
          completion-date: none,
          mentor: none,
          progress-notes: u""
        }
        (map-get? user-skill-progress { user: user, skill-id: skill-id })
      ))
      (new-points (+ (get points-earned current-progress) points))
      (new-level (/ new-points (get points-required skill-data)))
      (max-allowed-level (get max-level skill-data))
      (final-level (if (<= new-level max-allowed-level) new-level max-allowed-level))
    )
    (begin
      ;; Authorization: contract owner or verified mentor
      (asserts! 
        (or 
          (is-contract-owner tx-sender)
          (match mentor
            mentor-principal (and 
              (is-eq tx-sender mentor-principal)
              (is-mentor mentor-principal user)
            )
            false
          )
        )
        ERR-UNAUTHORIZED
      )
      
      ;; Update skill progress
      (map-set user-skill-progress
        { user: user, skill-id: skill-id }
        {
          current-level: final-level,
          points-earned: new-points,
          last-updated: stacks-block-height,
          completion-date: 
            (if (>= final-level max-allowed-level)
              (some stacks-block-height)
              (get completion-date current-progress)
            ),
          mentor: mentor,
          progress-notes: notes
        }
      )
      
      ;; Award skill points tokens
      (try! (ft-mint? skill-points points user))
      (var-set total-skill-points-issued (+ (var-get total-skill-points-issued) points))
      
      (ok { new-level: final-level, points-awarded: points })
    )
  )
)

;; ===========================
;; ACHIEVEMENT SYSTEM
;; ===========================

(define-public (create-achievement
                 (name (string-utf8 64))
                 (description (string-utf8 256))
                 (required-skills (list 10 uint))
                 (points-reward uint)
                 (badge-icon (string-utf8 128)))
  (let
    (
      (new-achievement-id (+ (var-get achievement-id-counter) u1))
    )
    (begin
      (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
      
      ;; Create achievement
      (map-set achievements
        { achievement-id: new-achievement-id }
        {
          name: name,
          description: description,
          required-skills: required-skills,
          points-reward: points-reward,
          badge-icon: badge-icon,
          is-active: true,
          created-by: tx-sender
        }
      )
      
      (var-set achievement-id-counter new-achievement-id)
      (ok new-achievement-id)
    )
  )
)

(define-public (unlock-achievement
                 (user principal)
                 (achievement-id uint)
                 (verification-notes (string-utf8 256)))
  (let
    (
      (achievement-data (unwrap! (map-get? achievements { achievement-id: achievement-id }) ERR-NOT-FOUND))
    )
    (begin
      (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
      
      ;; Check if user already has this achievement
      (asserts! 
        (is-none (map-get? user-achievements { user: user, achievement-id: achievement-id }))
        ERR-ALREADY-EXISTS
      )
      
      ;; Verify user meets skill requirements (simplified check)
      (asserts! (check-skill-requirements user (get required-skills achievement-data)) ERR-ACHIEVEMENT-NOT-UNLOCKED)
      
      ;; Grant achievement
      (map-set user-achievements
        { user: user, achievement-id: achievement-id }
        {
          unlocked-date: stacks-block-height,
          verified-by: tx-sender,
          verification-notes: verification-notes
        }
      )
      
      ;; Award bonus skill points
      (try! (ft-mint? skill-points (get points-reward achievement-data) user))
      (var-set total-skill-points-issued (+ (var-get total-skill-points-issued) (get points-reward achievement-data)))
      
      (ok true)
    )
  )
)

;; ===========================
;; MENTORSHIP SYSTEM
;; ===========================

(define-public (establish-mentorship
                 (apprentice principal)
                 (skills-focus (list 5 uint))
                 (notes (string-utf8 256)))
  (begin
    (asserts! (var-get mentorship-enabled) ERR-UNAUTHORIZED)
    
    ;; Create mentorship relationship
    (map-set mentorships
      { mentor: tx-sender, apprentice: apprentice }
      {
        start-date: stacks-block-height,
        end-date: none,
        skills-focus: skills-focus,
        status: u"Active",
        notes: notes
      }
    )
    
    (ok true)
  )
)

(define-public (end-mentorship (apprentice principal))
  (match (map-get? mentorships { mentor: tx-sender, apprentice: apprentice })
    mentorship-data
      (begin
        (map-set mentorships
          { mentor: tx-sender, apprentice: apprentice }
          (merge mentorship-data {
            end-date: (some stacks-block-height),
            status: u"Completed"
          })
        )
        (ok true)
      )
    ERR-NOT-FOUND
  )
)

;; ===========================
;; READ-ONLY FUNCTIONS
;; ===========================

(define-read-only (get-skill-points-balance (user principal))
  (ft-get-balance skill-points user)
)

(define-read-only (get-user-skill-progress (user principal) (skill-id uint))
  (map-get? user-skill-progress { user: user, skill-id: skill-id })
)

(define-read-only (get-skill-info (skill-id uint))
  (map-get? skills { skill-id: skill-id })
)

(define-read-only (get-category-info (category-id uint))
  (map-get? skill-categories { category-id: category-id })
)

(define-read-only (get-achievement-info (achievement-id uint))
  (map-get? achievements { achievement-id: achievement-id })
)

(define-read-only (get-user-achievement (user principal) (achievement-id uint))
  (map-get? user-achievements { user: user, achievement-id: achievement-id })
)

(define-read-only (get-mentorship-info (mentor principal) (apprentice principal))
  (map-get? mentorships { mentor: mentor, apprentice: apprentice })
)

(define-read-only (get-total-skills-created)
  (var-get skill-id-counter)
)

(define-read-only (get-total-categories-created)
  (var-get category-id-counter)
)

(define-read-only (get-total-achievements-created)
  (var-get achievement-id-counter)
)

(define-read-only (get-total-skill-points-issued)
  (var-get total-skill-points-issued)
)

;; ===========================
;; UTILITY FUNCTIONS
;; ===========================

(define-private (check-skill-requirements (user principal) (required-skills (list 10 uint)))
  (let
    (
      (check-results (map check-single-skill-requirement required-skills))
    )
    ;; Simplified: return true for now (would need more complex logic for full implementation)
    true
  )
)

(define-private (check-single-skill-requirement (skill-id uint))
  ;; Simplified skill requirement check
  (is-some (map-get? skills { skill-id: skill-id }))
)

;; ===========================
;; ADMINISTRATIVE FUNCTIONS
;; ===========================

(define-public (toggle-mentorship-system)
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (var-set mentorship-enabled (not (var-get mentorship-enabled)))
    (ok (var-get mentorship-enabled))
  )
)

(define-public (update-skill-points-per-level (new-amount uint))
  (begin
    (asserts! (is-contract-owner tx-sender) ERR-UNAUTHORIZED)
    (var-set skill-points-per-level new-amount)
    (ok true)
  )
)

