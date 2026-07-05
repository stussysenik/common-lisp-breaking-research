(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; BURN — Expected Burn Potential & Steeze
;;; ------------------------------------------------
;;;
;;; "You don't win a battle by doing moves. You win by burning the cypher."
;;;
;;; EBP (Expected Burn Potential) is to breaking what xG (Expected Goals)
;;; is to soccer — a probabilistic model of how devastating a move is.
;;;
;;; A "burn" is when a move achieves domination over the opponent through
;;; pure technical mastery, surprise, and emotional impact.
;;;
;;; Crash: the antithesis of flow. A move that fails. We define crash
;;; taxonomy and detection so the system knows a fall from a freeze.
;;;
;;; Steeze: style executed with ease. The undefinable quality that
;;; separates a technician from an artist. We quantify it anyway.
;;;
;;; Response: call-and-response is the grammar of battle. One dancer
;;; speaks; the other answers. We measure the quality of that answer.
;;;
;;; From the founding principles:
;;;   "The ultimate measure is the burn — how thoroughly you destroyed
;;;    the opponent's momentum and claimed the cypher."
;;;
;;; Layers of the onion:
;;;   1. EBP = P(burn | move, context, opponent, music)
;;;   2. Crash = P(failure | move, execution-metrics)
;;;   3. Steeze = style · ease · impact
;;;   4. Response = quality(mirror, escalate, contrast)


;;; -- Crash Taxonomy -------------------------------

(defparameter *crash-types*
  '((:loss-of-balance   . "Center of mass exits support polygon during transition")
    (:energy-collapse    . "Sudden drop in total mechanical energy > 50%")
    (:collision          . "Body part intersects ground at unexpected velocity")
    (:over-rotation      . "Angular velocity exceeds move's safe range")
    (:under-rotation     . "Angular velocity insufficient for move completion")
    (:contact-failure    . "Required contact point loses ground connection")
    (:structural-failure . "Kinetic chain break — joint moves against hierarchy")
    (:musical-separation . "Phase sync lost — dancer drifts > 200ms from beat"))
  "Taxonomy of crash types. A crash is not a fall — it is a structural
   failure of the move system. Each type has a detection signature.")

(defstruct (crash-event (:constructor make-crash-event%)
                        (:predicate crash-event-p))
  "A detected crash event during a move execution."
  type          ; keyword from *crash-types*
  timestamp     ; seconds
  severity      ; 0.0 (minor) to 1.0 (catastrophic — move unrecoverable)
  description   ; human-readable description
  physics-frame ; the frame where crash was detected
  preceding-move ; what move was being attempted
  recovery-possible-p) ; can the dancer flow out of this?

(defun make-crash-event (type timestamp severity physics-frame
                         &key (description "") (preceding-move nil)
                           (recovery-possible-p t))
  (make-crash-event% :type type
                     :timestamp timestamp
                     :severity (clamp severity 0.0 1.0)
                     :description description
                     :physics-frame physics-frame
                     :preceding-move preceding-move
                     :recovery-possible-p recovery-possible-p))

(defun crash-detect (physics-frame &key (previous-physics nil) (current-move nil))
  "Detect if a crash occurred based on physics metrics.
   Returns a CRASH-EVENT or NIL.

   Detection checks, in order:
   1. Stability collapse (score drops > 0.5 in one frame)
   2. Energy collapse (total energy drops > 50%)
   3. CoM outside support polygon
   4. Angular velocity over-range"
  (let ((stability (physics-frame-stability-score physics-frame))
        (total-e (physics-frame-total-energy physics-frame))
        (ang-vel (physics-frame-angular-velocity physics-frame))
        (skeleton (physics-frame-skeleton physics-frame))
        (timestamp (physics-frame-timestamp physics-frame)))

    ;; Check 1: Stability collapse
    (when (and previous-physics
               (let ((prev-stab (physics-frame-stability-score previous-physics)))
                 (> (- prev-stab stability) 0.5)))
      (return-from crash-detect
        (make-crash-event :loss-of-balance timestamp
                          (min 1.0 (/ (- (physics-frame-stability-score previous-physics) stability) 0.5))
                          physics-frame
                          :description (format nil "Stability dropped from ~,2f to ~,2f"
                                              (physics-frame-stability-score previous-physics) stability)
                          :preceding-move current-move)))

    ;; Check 2: Energy collapse
    (when (and previous-physics
               (let ((prev-e (physics-frame-total-energy previous-physics)))
                 (and (> prev-e 10.0)
                      (> (/ (- prev-e total-e) prev-e) 0.5))))
      (return-from crash-detect
        (make-crash-event :energy-collapse timestamp 0.7 physics-frame
                          :description "Sudden energy collapse detected"
                          :preceding-move current-move)))

    ;; Check 3: CoM outside support polygon (if any support exists)
    (let* ((com (physics-frame-center-of-mass physics-frame))
           (support (physics-frame-support-base physics-frame)))
      (when (and support com
                 (> (length support) 2)
                 (not (com-over-support-p com support)))
        (return-from crash-detect
          (make-crash-event :loss-of-balance timestamp 0.6 physics-frame
                            :description "Center of mass outside support polygon"
                            :preceding-move current-move))))

    ;; Check 4: Angular velocity over safe range
    (when (> ang-vel 15.0)
      (return-from crash-detect
        (make-crash-event :over-rotation timestamp
                          (min 1.0 (/ ang-vel 20.0)) physics-frame
                          :description (format nil "Angular velocity ~,1f rad/s exceeds safe range" ang-vel)
                          :preceding-move current-move)))

    ;; Check 5: Required contacts lost (if we know the move)
    (when current-move
      (let ((required (move-required-contact current-move)))
        (when required
          (let ((lost (remove-if (lambda (part)
                                   (body-part-near-ground-p skeleton part :threshold 0.05))
                                 required)))
            (when lost
              (return-from crash-detect
                (make-crash-event :contact-failure timestamp 0.5 physics-frame
                                  :description (format nil "Lost contact: ~a" lost)
                                  :preceding-move current-move
                                  :recovery-possible-p (< (length lost) (length required)))))))))

    nil))


;;; -- Expected Burn Potential (EBP) ---------------

(defstruct (burn-model (:constructor make-burn-model%))
  "A calibrated model for computing Expected Burn Potential."
  difficulty-weight       ; weight of move difficulty in EBP
  surprise-weight         ; weight of unexpectedness
  velocity-weight         ; weight of angular velocity
  counter-weight          ; weight of counter-matrix advantage
  stability-penalty       ; penalty for low stability
  energy-bonus            ; bonus multiplier for high energy
  crowd-history-decay)    ; decay rate for crowd memory (0-1)

(defparameter *default-burn-model*
  (make-burn-model% :difficulty-weight 0.35
                    :surprise-weight 0.25
                    :velocity-weight 0.20
                    :counter-weight 0.15
                    :stability-penalty 0.05
                    :energy-bonus 1.5
                    :crowd-history-decay 0.9)
  "Default EBP model weights. Calibrated from observation:
   Difficulty is the primary driver (35%), followed by surprise (25%),
   velocity (20%), and counter-matrix advantage (15%).
   Stability penalty subtracts from the base score.")

(defstruct (expected-burn (:constructor make-expected-burn%))
  "The Expected Burn Potential of a move in context.
   EBP ∈ [0.0, 1.0] — the probability this move will 'burn' the opponent."
  probability     ; 0.0 to 1.0 — P(burn)
  difficulty-contribution
  velocity-contribution
  surprise-contribution
  counter-contribution
  raw-velocity     ; rad/s at execution
  move             ; the move being evaluated
  context)         ; battle context shorthand

(defun compute-ebp (physics-frame move &key
                                      (burn-model *default-burn-model*)
                                      (opponent-category nil)
                                      (sequence-history '())
                                      (crowd-temp 0.5))
  "Compute the Expected Burn Potential of MOVE given PHYSICS-FRAME.

   EBP = difficulty_weight · d + surprise_weight · s
       + velocity_weight · v + counter_weight · c
       - stability_penalty · (1 - stability)
       + crowd_bonus · crowd_temp

   where:
     d = move difficulty (0-1)
     s = surprise = 1 - P(move was expected from sequence history)
     v = normalized angular velocity
     c = counter-matrix advantage vs opponent
     crowd_temp = current crowd energy (0=cold, 1=peak hype)"
  (let* ((difficulty (move-difficulty move))
         (ang-vel (physics-frame-angular-velocity physics-frame))
         (stability (physics-frame-stability-score physics-frame))
         (total-e (physics-frame-total-energy physics-frame))

         ;; Surprise: how unexpected is this move?
         (surprise (compute-surprise move sequence-history))

         ;; Velocity contribution (normalized to [0,1])
         (vel-norm (min 1.0 (/ ang-vel 12.0)))

         ;; Counter advantage
         (counter-adv (if opponent-category
                          (let ((cs (counter-score (move-category move) opponent-category)))
                            (min 1.0 (/ cs 2.0)))
                          0.5))

         ;; Energy bonus: high-energy moves get a boost
         (energy-factor (min 1.0 (/ total-e 2000.0)))

         ;; Crowd bonus: crowd temperature amplifies everything
         (crowd-bonus (* crowd-temp 0.1))

         ;; Base EBP calculation
         (base-ebp
           (+ (* (burn-model-difficulty-weight burn-model) difficulty)
              (* (burn-model-surprise-weight burn-model) surprise)
              (* (burn-model-velocity-weight burn-model) vel-norm)
              (* (burn-model-counter-weight burn-model) counter-adv)
              (- (* (burn-model-stability-penalty burn-model) (- 1.0 stability)))
              (* (burn-model-energy-bonus burn-model) energy-factor 0.05)
              crowd-bonus)))

    (make-expected-burn%
     :probability (clamp base-ebp 0.0 1.0)
     :difficulty-contribution (* (burn-model-difficulty-weight burn-model) difficulty)
     :velocity-contribution (* (burn-model-velocity-weight burn-model) vel-norm)
     :surprise-contribution (* (burn-model-surprise-weight burn-model) surprise)
     :counter-contribution (* (burn-model-counter-weight burn-model) counter-adv)
     :raw-velocity ang-vel
     :move move
     :context (list :opponent-category opponent-category
                    :crowd-temp crowd-temp))))

(defun compute-surprise (move sequence-history)
  "How surprising is this move given the sequence so far?
   0.0 = entirely predictable, 1.0 = complete surprise.

   Based on:
   - Category switching (same → low surprise, freeze→power = high)
   - Move frequency in this dancer's history
   - Markov transition probability from previous move"
  (if (null sequence-history)
      0.5  ; neutral for first move
      (let* ((prev (first (last sequence-history)))
             (prev-cat (move-category prev))
             (this-cat (move-category move))

             ;; Category surprise: different category = more surprise
             (cat-surprise (if (eq prev-cat this-cat) 0.2 0.7))

             ;; Transition rarity: rare transitions = more surprise
             (trans-cost (transition-cost (move-name prev) (move-name move)))
             (trans-surprise (min 1.0 trans-cost))

             ;; Velocity change surprise (computed in real usage)
             ;; (placeholder — needs actual physics comparison)

             ;; Composite
             (composite (+ (* 0.4 cat-surprise)
                          (* 0.4 trans-surprise)
                          (* 0.2 0.3))))  ; baseline surprise floor
        (clamp composite 0.0 1.0))))


;;; -- Steeze ---------------------------------------

(defstruct (steeze-profile (:constructor make-steeze-profile%))
  "A steeze (style+ease) measurement for a move execution."
  efficiency     ; 0-1: energy efficiency (output / input)
  fluidity       ; 0-1: smoothness of transition (1 - normalized jerk)
  uniqueness     ; 0-1: how distinctive this execution is
  emotional-impact ; 0-1: estimated crowd/emotional response
  composite)     ; weighted composite 0-1

(defun compute-steeze (physics-frame move &key (previous-physics nil))
  "Compute the steeze score for a move execution.
   Steeze = 0.30 · efficiency + 0.25 · fluidity
          + 0.20 · uniqueness + 0.25 · emotional-impact

   Efficiency: energy conservation during execution
   Fluidity: stability maintained through movement
   Uniqueness: how much this deviates from 'textbook' execution
   Emotional-impact: difficulty × velocity / stability (simplified)"
  (let* ((stability (physics-frame-stability-score physics-frame))
         (ang-vel (physics-frame-angular-velocity physics-frame))
         (total-e (physics-frame-total-energy physics-frame))
         (difficulty (move-difficulty move))

         ;; Efficiency: how well energy is conserved
         ;; (1 - proportion of energy lost)
         (bleed (or (physics-frame-energy-bleed physics-frame) 0.0))
         (efficiency (if (> total-e 1.0)
                         (clamp (- 1.0 (/ (abs bleed) total-e)) 0.0 1.0)
                         0.8))

         ;; Fluidity: stability × (1 - normalized angular jerk)
         ;; Jerk = change in angular acceleration — simplified here as stability delta
         (fluidity (if previous-physics
                       (let ((stab-delta (abs (- stability
                                                 (physics-frame-stability-score previous-physics)))))
                         (* stability (clamp (- 1.0 (* stab-delta 2.0)) 0.0 1.0)))
                       stability))

         ;; Uniqueness: deviation from "textbook" difficulty-velocity ratio
         (textbook-vel (* difficulty 8.0))
         (uniqueness (clamp (/ (abs (- ang-vel textbook-vel)) 10.0) 0.0 1.0))

         ;; Emotional impact: simplified model
         (emotional-impact (clamp (* difficulty (/ ang-vel (max stability 0.01)) 0.1) 0.0 1.0))

         ;; Composite
         (composite (+ (* 0.30 efficiency)
                      (* 0.25 fluidity)
                      (* 0.20 uniqueness)
                      (* 0.25 emotional-impact))))

    (make-steeze-profile%
     :efficiency efficiency
     :fluidity fluidity
     :uniqueness uniqueness
     :emotional-impact emotional-impact
     :composite (clamp composite 0.0 1.0))))


;;; -- Response Model -------------------------------

(defstruct (response (:constructor make-response%))
  "A dancer's response to their opponent's move."
  from-move            ; what the opponent did
  to-move              ; how this dancer responded
  response-type        ; :mirror, :escalate, :contrast, :ignore, :thread
  quality              ; 0.0-1.0 how effective the response was
  ebp-delta            ; change in EBP from before to after response
  momentum-shift       ; change in battle momentum
  latency              ; seconds between opponent's move and response
  description)

(defparameter *response-types*
  '((:mirror    . "Answer with the same or similar move — 'I can do that too'")
    (:escalate  . "Answer with a harder move in same category — power for power")
    (:contrast  . "Answer with an opposing category — freeze counters power")
    (:ignore    . "Continue own flow, ignoring opponent — assertion of dominance")
    (:thread    . "Weave opponent's theme into own style — creative response"))
  "Taxonomy of response types in breaking battles.")

(defun analyze-response (opponent-move my-move physics-frame
                         &key (response-latency 0.0))
  "Analyze how well a move responds to the opponent's preceding move.
   Returns a RESPONSE struct with quality, type classification, and impact."
  (let* ((opp-cat (move-category opponent-move))
         (my-cat (move-category my-move))
         (opp-name (move-name opponent-move))
         (my-name (move-name my-move))
         (opp-diff (move-difficulty opponent-move))
         (my-diff (move-difficulty my-move))

         ;; Determine response type
         (resp-type
           (cond
             ((eq my-name opp-name) :mirror)
             ((and (eq my-cat opp-cat) (> my-diff opp-diff)) :escalate)
             ((and (eq opp-cat :power) (eq my-cat :freezes)) :contrast)
             ((and (eq my-cat opp-cat) (< my-diff opp-diff)) :ignore)
             (t :thread)))

         ;; Quality: how effective is this response?
         ;; Based on counter-matrix advantage, difficulty margin, and execution
         (counter-adv (counter-score my-cat opp-cat))
         (diff-margin (/ (max 0.01 (- my-diff opp-diff)) 1.0))
         (exec-quality (physics-frame-stability-score physics-frame))

         (quality
           (clamp (+ (* 0.4 (min counter-adv 2.0) 0.5)
                    (* 0.3 diff-margin)
                    (* 0.2 exec-quality)
                    (* 0.1 (clamp (- 1.0 (/ (min response-latency 2.0) 2.0)) 0.0 1.0))) ; faster = better
                  0.0 1.0))

         ;; Momentum shift
         (m-shift (momentum-shift my-cat opp-cat))

         ;; EBP delta (simplified)
         (ebp-delta (* my-diff counter-adv 0.5)))

    (make-response%
     :from-move opponent-move
     :to-move my-move
     :response-type resp-type
     :quality quality
     :ebp-delta ebp-delta
     :momentum-shift m-shift
     :latency response-latency
     :description (format nil "~a -> ~a : ~a response"
                         opp-name my-name
                         (cdr (assoc resp-type *response-types*))))))

(defun response-quality-score (opponent-move my-move physics-frame
                                &key (response-latency 0.0))
  "Shorthand: return just the quality score of a response."
  (let ((resp (analyze-response opponent-move my-move physics-frame
                                :response-latency response-latency)))
    (response-quality resp)))


;;; -- Crowd / Cypher Temperature -------------------

(defstruct (cypher-state (:constructor make-cypher-state%))
  "The collective energy state of the cypher / audience."
  temperature        ; 0.0 (dead) to 1.0 (peak hype)
  momentum           ; whose side the crowd favors: >0 = dancer-a, <0 = dancer-b
  recent-burns       ; list of (timestamp . burn-magnitude)
  noise-level        ; crowd volume estimate (0-1)
  engagement-rate)   ; what fraction of crowd is actively watching

(defparameter *global-cypher* (make-cypher-state%
                                :temperature 0.5
                                :momentum 0.0
                                :recent-burns '()
                                :noise-level 0.3
                                :engagement-rate 0.7)
  "Global cypher state — the living pulse of the crowd.")

(defun update-cypher-temperature (burn-magnitude &key (decay-rate 0.95))
  "Update cypher temperature after a burn event of BURN-MAGNITUDE (0-1).
   Temperature rises with burns, decays over time."
  (let* ((current (cypher-state-temperature *global-cypher*))
         (new-temp (+ (* current decay-rate)
                     (* burn-magnitude (- 1.0 decay-rate)))))
    (setf (cypher-state-temperature *global-cypher*) (clamp new-temp 0.0 1.0))
    (when (> burn-magnitude 0.3)
      (push (cons (get-universal-time) burn-magnitude)
            (cypher-state-recent-burns *global-cypher*)))
    (cypher-state-temperature *global-cypher*)))

(defun cypher-is-hot-p (&key (threshold 0.7))
  (> (cypher-state-temperature *global-cypher*) threshold))


;;; -- Initialization ------------------------------

(defun init-burn ()
  (values
   (length *crash-types*)
   (length *response-types*)
   'ready))
