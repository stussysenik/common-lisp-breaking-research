(defpackage #:breakdance-core
  (:use #:cl #:alexandria #:serapeum)
  (:nicknames #:bd)
  (:shadow #:position #:vector #:position-vector)
  (:export

   ;; -- ANATOMY --
   #:*body-part*
   #:*kinetic-chain-hierarchy*
   #:*joint-anatomy*
   #:*bone-anatomy*
   #:body-part-name
   #:body-part-parent
   #:body-part-children
   #:bone-between
   #:kinetic-chain-rank
   #:make-body-part
   #:make-joint
   #:make-bone
   #:make-skeleton
   #:skeleton-p
   #:joint-position
   #:joint-velocity
   #:joint-acceleration
   #:skeleton-joints
   #:skeleton-bones
   #:joint-at
   #:gravity-aligned-p
   #:guess-orientation
   #:body-orientation
   #:body-orientation-p
   #:orientation
   #:upright-p
   #:inverted-p
   #:load-bearing-parts
   #:foundation-parts
   #:expression-parts
   ;; Three body model variants
   #:*upright-role-map*
   #:*inverted-role-map*
   #:body-role-for
   ;; Contact classification
   #:support-polygon
   #:contact-points
   #:contact-body-parts

   ;; -- PHYSICS --
   #:center-of-mass
   #:mass
   #:mass-kg
   #:*body-part-masses*
   #:angular-momentum
   #:moment-of-inertia
   #:angular-velocity
   #:energy-bleed
   #:kinetic-energy
   #:potential-energy
   #:total-mechanical-energy
   #:energy-change
   #:support-base
   #:stability-score
   #:com-over-support-p
   #:instability-direction
   ;; Physics frame
   #:physics-frame
   #:make-physics-frame
   #:physics-frame-p
   #:frame-timestamp
   #:frame-skeleton
   #:compute-physics-frame

   ;; -- MOVES --
   #:*move-categories*
   #:*foundations*
   #:move
   #:make-move
   #:move-name
   #:move-category
   #:move-physics-signature
   #:move-required-contact
   #:move-body-orientation
   #:move-difficulty
   #:move-difficulty-score
   #:move-recognize
   #:move-recognize-p
   #:move-confidence
   #:define-move
   #:*move-library*
   #:find-move
   #:move-p
   #:move-category-p
   ;; Spatial predicates
   #:hand-plant-p
   #:head-plant-p
   #:elbow-plant-p
   #:back-plant-p
   #:torso-near-ground-p
   #:legs-above-head-p
   #:hips-above-shoulders-p
   #:body-inverted-p
   #:spinning-p
   #:angular-velocity-threshold
   #:hands-near-hips-p
   #:one-hand-only-p
   #:two-hands-p
   #:no-hands-p
   #:legs-spread-p
   #:legs-tucked-p

   ;; -- GRAMMAR --
   #:transition
   #:make-transition
   #:transition-p
   #:transition-from
   #:transitions-from
   #:transition-to
   #:transition-cost
   #:transition-energy-bleed
   #:transition-min-duration
   #:can-transition-p
   #:transition-difficulty
   #:transition-difficulty-score
   #:*transition-graph*
   #:morphic-density
   #:compute-morphic-density
   #:valid-path-p
   #:path-flow-score
   #:golden-path
   #:path-energy-bleed
   #:path-complexity
   #:transition-type
   #:*transition-types*
   #:transition-mid-score
   #:transition-efficiency

   ;; -- BATTLE --
   #:battle-state
   #:make-battle-state
   #:battle-state-p
   #:battle-round
   #:battle-dancer
   #:current-move
   #:move-sequence
   #:opponent-state
   #:counter-matrix
   #:*counter-matrix-weights*
   #:counter-score
   #:recommend-counter
   #:trivium-score
   #:trivium-component
   #:*trivium-weights*
   #:tech-score
   #:style-score
   #:musicality-score
   #:complexity-score
   #:battle-score
   #:round-outcome
   #:momentum-shift
   #:entropy-kill-p

   ;; -- RHYTHM --
   #:beat
   #:make-beat
   #:beat-p
   #:beat-timestamp
   #:beat-strength
   #:beat-grid
   #:make-beat-grid
   #:beat-grid-p
   #:beat-grid-bpm
   #:beat-grid-beats
   #:detect-beats
   #:phase-sync
   #:compute-phase-sync
   #:on-beat-p
   #:beat-alignment-score
   #:rhythm-heatmap
   #:musical-phrase
   #:*rhythm-patterns*
   #:tempo-match
   #:beat-division
   #:syncopation-score

    ;; -- SKELETON FRAME (from Python bridge) --
    #:skeleton-frame
    #:make-skeleton-frame
    #:skeleton-frame-p
    #:frame-number
    #:frame-timestamp
    #:frame-joint-positions
    #:frame-joint-velocities
    #:joint-world-position
    #:joint-world-velocity

    ;; -- BURN --
    #:*crash-types*
    #:crash-event
    #:make-crash-event
    #:crash-event-p
    #:crash-detect
    #:expected-burn
    #:make-expected-burn
    #:burn-model
    #:*default-burn-model*
    #:compute-ebp
    #:steeze-profile
    #:make-steeze-profile
    #:compute-steeze
    #:response
    #:make-response
    #:analyze-response
    #:response-quality
    #:response-quality-score
    #:*response-types*
    #:cypher-state
    #:make-cypher-state
    #:*global-cypher*
    #:update-cypher-temperature
    #:cypher-is-hot-p
    #:compute-surprise
    #:init-burn

    ;; -- PSYCHOACOUSTICS --
    #:*frequency-bands*
    #:*frequency-dominance-map*
    #:*kill-types*
    #:beat-kill
    #:make-beat-kill
    #:beat-kill-p
    #:frequency-frame
    #:make-frequency-frame
    #:frequency-frame-p
    #:band-move-congruence
    #:*band-move-congruence*
    #:recommend-band-for-move
    #:detect-beat-kill
    #:music-congruence
    #:make-music-congruence
    #:compute-music-congruence
    #:compute-band-congruence
    #:phase-boundary-alignment
    #:*frequency-emotion-map*
    #:frequency-emotion
    #:dominant-emotions-for-band
    #:recommend-move-for-band
    #:psychoacoustic-profile
    #:make-psychoacoustic-profile
    #:analyze-psychoacoustic-style
    #:init-psychoacoustics

    ;; -- KNOWLEDGE-HOUSE --
    #:dancer-profile
    #:make-dancer-profile
    #:dancer-profile-p
    #:knows-move-p
    #:move-proficiency
    #:add-move-to-repertoire
    #:identify-signature-moves
    #:update-dancer-after-battle
    #:*dancer-registry*
    #:register-dancer
    #:find-dancer
    #:list-dancers
    #:battle-record
    #:make-battle-record
    #:battle-record-p
    #:round-result
    #:make-round-result
    #:round-strategy
    #:make-round-strategy
    #:battle-game
    #:make-battle-game
    #:compute-round-payoff
    #:dominant-strategy
    #:compute-mixed-strategy-nash
    #:analyze-battle-game
    #:brace-battle
    #:make-brace-battle
    #:brace-dancer
    #:make-brace-dancer
    #:brace-round
    #:make-brace-round
    #:import-brace-battle
    #:head-to-head-record
    #:predict-battle-outcome
    #:init-knowledge-house))
