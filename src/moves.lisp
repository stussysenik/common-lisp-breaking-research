(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; MOVES -- The Ontology of Breaking
;;; ------------------------------------------------
;;;
;;; Breakdancing has four pillars:
;;;   :toprock   -- standing, rhythmic, intro/transition
;;;   :downrock  -- footwork on the ground (6-step, CCs)
;;;   :power     -- high angular momentum (windmill, flare, air-flare)
;;;   :freezes   -- static balance points (baby freeze, hollowback)
;;;
;;; Each move is a symbol with:
;;;   - A physics signature (expected ranges for kinematics)
;;;   - Required contact points (which body parts touch ground)
;;;   - Body orientation (upright / inverted)
;;;   - Difficulty score (0.0 to 1.0)
;;;
;;; Move recognition = pattern matching physics frame against signatures.


;;; -- Move Categories -----------------------------

(defparameter *foundations* '(:toprock :downrock :power :freezes)
  "The four foundational categories of breaking moves.")

(defparameter *move-categories*
  '((:toprock  . "Standing rhythmic moves, introduction and transitions")
    (:downrock . "Floorwork and footwork, close to the ground")
    (:power    . "High angular momentum rotations and spins")
    (:freezes  . "Static balance poses, held positions"))
  "Categories with descriptions.")


;;; -- Move Structure ------------------------------

(defstruct (move (:constructor make-move%)
                 (:predicate move-p))
  "A breaking move definition."
  name              ; keyword symbol (:windmill, :six-step, etc.)
  category          ; :toprock, :downrock, :power, :freezes
  description       ; human-readable string
  body-orientation  ; :upright, :inverted, or nil (any)
  physics-signature ; alist of (metric op value) constraints
  required-contact  ; list of body parts that MUST contact ground
  optional-contact  ; list of body parts that CAN contact ground
  difficulty        ; 0.0 (easiest) to 1.0 (hardest)
  aliases           ; list of alternative names
  subcategory)      ; optional finer classification

(defun make-move (name category &key
                              (description "")
                              (body-orientation nil)
                              (physics-signature '())
                              (required-contact '())
                              (optional-contact '())
                              (difficulty 0.5)
                              (aliases '())
                              (subcategory nil))
  (check-type category keyword)
  (assert (member category *foundations*) (category)
          "Category must be one of *foundations*: ~a" *foundations*)
  (make-move% :name name
              :category category
              :description description
              :body-orientation body-orientation
              :physics-signature physics-signature
              :required-contact required-contact
              :optional-contact optional-contact
              :difficulty difficulty
              :aliases aliases
              :subcategory subcategory))

(defun move-category-p (move category)
  (eq (move-category move) category))

(defun move-difficulty-score (move)
  (move-difficulty move))


;;; -- DSL: define-move ----------------------------

(defmacro define-move (name &key category description body-orientation
                            physics-signature required-contact optional-contact
                            difficulty aliases subcategory)
  "Define a breaking move and register it in *move-library*."
  (let ((move-var (intern (format nil "*~a*" name))))
    `(progn
       (defparameter ,move-var
         (make-move ',name
                    ,(or category ':toprock)
                    :description ,(or description "")
                    :body-orientation ,body-orientation
                    :physics-signature ',physics-signature
                    :required-contact ',required-contact
                    :optional-contact ',optional-contact
                    :difficulty ,(or difficulty 0.5)
                    :aliases ',aliases
                    :subcategory ,subcategory))
       (register-move ,move-var))))


;;; -- Move Library --------------------------------

(defparameter *move-library* (make-hash-table :test 'eq :size 128)
  "Registry of all defined moves, keyed by move name (keyword).")

(defun register-move (move)
  (setf (gethash (move-name move) *move-library*) move))

(defun find-move (name)
  (gethash name *move-library*))


;;; -- Spatial Predicates --------------------------
;;;
;;; Composable boolean functions that inspect a skeleton or
;;; physics-frame and return true/false for specific conditions.
;;; These are the "vocabulary" used by move recognition.

;; Contact predicates
(defun body-part-height (skeleton part)
  "Return the Y (vertical) coordinate of PART."
  (let ((pos (joint-position skeleton part)))
    (when pos (second pos))))

(defun body-part-near-ground-p (skeleton part &key (threshold 0.05))
  "Is PART within threshold of y=0 (ground)?"
  (let ((h (body-part-height skeleton part)))
    (and h (< (abs h) threshold))))

(defun hand-plant-p (skeleton &key (threshold 0.05))
  "Is either hand on the ground?"
  (or (body-part-near-ground-p skeleton :left-wrist :threshold threshold)
      (body-part-near-ground-p skeleton :right-wrist :threshold threshold)))

(defun one-hand-only-p (skeleton &key (threshold 0.05))
  "Exactly one hand on the ground?"
  (let ((left (body-part-near-ground-p skeleton :left-wrist :threshold threshold))
        (right (body-part-near-ground-p skeleton :right-wrist :threshold threshold)))
    (xor left right)))

(defun two-hands-p (skeleton &key (threshold 0.05))
  "Both hands on the ground?"
  (and (body-part-near-ground-p skeleton :left-wrist :threshold threshold)
       (body-part-near-ground-p skeleton :right-wrist :threshold threshold)))

(defun no-hands-p (skeleton &key (threshold 0.05))
  "Neither hand on the ground?"
  (and (not (body-part-near-ground-p skeleton :left-wrist :threshold threshold))
       (not (body-part-near-ground-p skeleton :right-wrist :threshold threshold))))

(defun head-plant-p (skeleton &key (threshold 0.05))
  "Is the head on the ground?"
  (body-part-near-ground-p skeleton :head :threshold threshold))

(defun elbow-plant-p (skeleton &key (threshold 0.05))
  "Is either elbow on the ground?"
  (or (body-part-near-ground-p skeleton :left-elbow :threshold threshold)
      (body-part-near-ground-p skeleton :right-elbow :threshold threshold)))

(defun back-plant-p (skeleton &key (threshold 0.08))
  "Is the spine/pelvis near the ground? (back is on the floor)"
  (or (body-part-near-ground-p skeleton :spine :threshold threshold)
      (body-part-near-ground-p skeleton :pelvis :threshold threshold)))

(defun torso-near-ground-p (skeleton &key (threshold 0.15))
  "Is the torso within threshold of the ground?"
  (let ((spine-h (body-part-height skeleton :spine))
        (pelvis-h (body-part-height skeleton :pelvis)))
    (and spine-h pelvis-h
         (< (abs spine-h) threshold)
         (< (abs pelvis-h) threshold))))

;; Relative position predicates
(defun legs-above-head-p (skeleton)
  "Are both knees/ankles higher than the head? (inversion check)"
  (let ((head-h (body-part-height skeleton :head))
        (left-knee-h (body-part-height skeleton :left-knee))
        (right-knee-h (body-part-height skeleton :right-knee)))
    (and head-h left-knee-h right-knee-h
         (> left-knee-h head-h)
         (> right-knee-h head-h))))

(defun hips-above-shoulders-p (skeleton)
  "Are the hips higher than the shoulders? (partial inversion)"
  (let ((hip-h (body-part-height skeleton :left-hip))
        (shoulder-h (body-part-height skeleton :left-shoulder)))
    (and hip-h shoulder-h (> hip-h shoulder-h))))

(defun body-inverted-p (skeleton)
  "Is the body in an inverted state? (head or hands are foundation)"
  (or (head-plant-p skeleton)
      (and (two-hands-p skeleton)
           (or (legs-above-head-p skeleton)
               (hips-above-shoulders-p skeleton)))))

(defun hands-near-hips-p (skeleton &key (threshold 0.2))
  "Are the hands near the hips? (used in baby freeze detection)"
  (let ((lw (joint-position skeleton :left-wrist))
        (rw (joint-position skeleton :right-wrist))
        (lh (joint-position skeleton :left-hip))
        (rh (joint-position skeleton :right-hip)))
    (when (and lw rw lh rh)
      (let ((dist-l (distance-2d (list (first lw) (second lw))
                                 (list (first lh) (second lh))))
            (dist-r (distance-2d (list (first rw) (second rw))
                                 (list (first rh) (second rh)))))
        (or (< dist-l threshold) (< dist-r threshold))))))

;; Motion predicates
(defun spinning-p (physics-frame &key (angular-velocity-threshold 2.0))
  "Is there significant angular velocity? (power move check)"
  (> (physics-frame-angular-velocity physics-frame) angular-velocity-threshold))

(defun legs-spread-p (skeleton &key (threshold 0.5))
  "Are the legs spread apart? (windmill, flare check)"
  (let ((lk (joint-position skeleton :left-knee))
        (rk (joint-position skeleton :right-knee)))
    (when (and lk rk)
      (> (distance-2d (list (first lk) (third lk))
                      (list (first rk) (third rk)))
         threshold))))

(defun legs-tucked-p (skeleton &key (threshold 0.3))
  "Are the legs tucked close together? (compact position)"
  (let ((lk (joint-position skeleton :left-knee))
        (rk (joint-position skeleton :right-knee)))
    (when (and lk rk)
      (< (distance-2d (list (first lk) (third lk))
                      (list (first rk) (third rk)))
         threshold))))


;;; -- Move Recognition ----------------------------

(defun match-signature (value constraint)
  "Check if VALUE satisfies a physics CONSTRAINT.
   Constraint is a list: (op threshold).
   Op is one of: > < >= <= between."
  (destructuring-bind (op threshold) constraint
    (case op
      (>  (> value threshold))
      (<  (< value threshold))
      (>= (>= value threshold))
      (<= (<= value threshold))
      (between (and (>= value (first threshold))
                    (<= value (second threshold))))
      (otherwise nil))))

(defun check-physics-signature (physics-frame signature)
  "Check if a physics-frame matches all constraints in SIGNATURE.
   SIGNATURE is an alist of (metric op value) triples."
  (loop for (metric op threshold) in signature
        always (let ((value (case metric
                              (:angular-momentum-mag
                               (physics-frame-angular-momentum-mag physics-frame))
                              (:angular-velocity
                               (physics-frame-angular-velocity physics-frame))
                              (:moment-of-inertia
                               (physics-frame-moment-of-inertia physics-frame))
                              (:kinetic-energy
                               (physics-frame-kinetic-energy physics-frame))
                              (:potential-energy
                               (physics-frame-potential-energy physics-frame))
                              (:stability-score
                               (physics-frame-stability-score physics-frame))
                              (:com-height
                               (second (physics-frame-center-of-mass physics-frame)))
                              (:energy-bleed
                               (or (physics-frame-energy-bleed physics-frame) 0.0))
                              (otherwise nil))))
                 (when value
                   (match-signature value (list op threshold))))))

(defun check-required-contact (skeleton required-contacts &key (threshold 0.05))
  "Check if all REQUIRED-CONTACTS are touching the ground."
  (every (lambda (part)
           (body-part-near-ground-p skeleton part :threshold threshold))
         required-contacts))

(defun check-body-orientation (physics-frame move)
  "Check if the body orientation matches the move's requirement."
  (let ((required (move-body-orientation move)))
    (or (not required)
        (eq required (physics-frame-body-orientation physics-frame)))))

(defun move-recognize-p (physics-frame move &key (contact-threshold 0.05))
  "Does PHYSICS-FRAME match MOVE?
   Checks: body orientation, physics signature, required contact."
  (and (check-body-orientation physics-frame move)
       (check-physics-signature physics-frame (move-physics-signature move))
       (check-required-contact
        (physics-frame-skeleton physics-frame)
        (move-required-contact move)
        :threshold contact-threshold)))

(defun move-confidence (physics-frame move &key (contact-threshold 0.05))
  "Compute a confidence score (0.0-1.0) that PHYSICS-FRAME is MOVE.
   Different components weighted to produce a composite score."
  (let ((scores '())
        (skeleton (physics-frame-skeleton physics-frame)))
    ;; Orientation match: 0.0 or 1.0
    (when (move-body-orientation move)
      (push (if (check-body-orientation physics-frame move) 1.0 0.0) scores))
    ;; Physics signature match ratio
    (let* ((sig (move-physics-signature move))
           (n (floor (length sig) 3))
           (matched 0))
      (loop for (metric op threshold) on sig by #'cdddr
            for value = (case metric
                          (:angular-momentum-mag
                           (physics-frame-angular-momentum-mag physics-frame))
                          (:angular-velocity
                           (physics-frame-angular-velocity physics-frame))
                          (:moment-of-inertia
                           (physics-frame-moment-of-inertia physics-frame))
                          (:kinetic-energy
                           (physics-frame-kinetic-energy physics-frame))
                          (:stability-score
                           (physics-frame-stability-score physics-frame))
                          (:com-height
                           (second (physics-frame-center-of-mass physics-frame)))
                          (:energy-bleed
                           (or (physics-frame-energy-bleed physics-frame) 0.0))
                          (otherwise nil))
            when (and value (match-signature value (list op threshold)))
              do (incf matched))
      (when (> n 0)
        (push (/ (float matched) n) scores)))
    ;; Contact match ratio
    (let ((required (move-required-contact move)))
      (when required
        (let ((matched (count-if (lambda (part)
                                   (body-part-near-ground-p skeleton part
                                                            :threshold contact-threshold))
                                 required)))
          (push (/ (float matched) (length required)) scores))))
    ;; Average all component scores
    (if scores
        (/ (reduce #'+ scores) (length scores))
        0.0)))

(defun move-recognize (physics-frame &key (contact-threshold 0.05) (min-confidence 0.3))
  "Find the best-matching move in *move-library* for PHYSICS-FRAME.
   Returns (move confidence) or nil."
  (let ((best nil)
        (best-score 0.0))
    (maphash (lambda (name move)
               (declare (ignore name))
               (let ((score (move-confidence physics-frame move
                                             :contact-threshold contact-threshold)))
                 (when (> score best-score)
                   (setf best move
                         best-score score))))
             *move-library*)
    (if (>= best-score min-confidence)
        (values best best-score)
        nil)))


;;; ═══════════════════════════════════════════════════
;;; MOVE LIBRARY -- The Canonical Move Definitions
;;; ═══════════════════════════════════════════════════

;; -- Toprock --
(define-move :indian-step
  :category :toprock
  :description "Cross-stepping top rock with arm sway."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 1.0)
     :stability-score (> 0.7)
     :com-height (> 0.8))
  :required-contact (:left-foot-index :right-foot-index)
  :difficulty 0.2)

(define-move :salsa-step
  :category :toprock
  :description "Salsa-influenced top rock with hip movement."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 0.8)
     :stability-score (> 0.6)
     :com-height (> 0.8))
  :required-contact (:left-foot-index :right-foot-index)
  :difficulty 0.25)

(define-move :two-step
  :category :toprock
  :description "Basic two-step top rock pattern."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 0.5)
     :stability-score (> 0.8)
     :com-height (> 0.8))
  :required-contact (:left-foot-index :right-foot-index)
  :difficulty 0.1)

;; -- Downrock (Footwork) --
(define-move :six-step
  :category :downrock
  :description "Foundation footwork pattern -- 6 points of contact in sequence."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 1.5)
     :stability-score (> 0.5)
     :com-height (between (0.2 0.6)))
  :required-contact (:left-wrist :right-wrist :left-foot-index :right-foot-index)
  :difficulty 0.3)

(define-move :three-step
  :category :downrock
  :description "Compact 3-point footwork variation."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 1.0)
     :stability-score (> 0.6)
     :com-height (between (0.2 0.5)))
  :required-contact (:left-wrist :right-wrist :left-foot-index :right-foot-index)
  :difficulty 0.25)

(define-move :cc
  :category :downrock
  :description "Continuous circling footwork (CCs)."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (between (0.5 3.0))
     :stability-score (> 0.3)
     :com-height (between (0.1 0.5)))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.35)

(define-move :zulu-spin
  :category :downrock
  :description "Spinning on the back with legs cycling."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (> 1.5)
     :stability-score (< 0.5)
     :com-height (< 0.3))
  :required-contact (:pelvis :spine)
  :difficulty 0.4)

;; -- Power Moves --
(define-move :windmill
  :category :power
  :description "Continuous rolling on the back with spinning legs. L ≈ 100-300 kg⋅m^2/s."
  :body-orientation :inverted
  :physics-signature
    (:angular-momentum-mag (between (80.0 400.0))
     :angular-velocity (between (2.0 8.0))
     :stability-score (< 0.4)
     :com-height (< 0.4))
  :required-contact (:spine :pelvis)
  :optional-contact (:head :left-shoulder :right-shoulder)
  :difficulty 0.55)

(define-move :flare
  :category :power
  :description "Circling legs while supporting on hands in a V-sit. L ≈ 200-500 kg⋅m^2/s."
  :body-orientation :upright
  :physics-signature
    (:angular-momentum-mag (between (150.0 500.0))
     :angular-velocity (between (3.0 10.0))
     :stability-score (< 0.5)
     :com-height (between (0.2 0.6)))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.7)

(define-move :air-flare
  :category :power
  :description "Flare without hip touching ground -- full aerial. L > 400 kg⋅m^2/s."
  :body-orientation :inverted
  :physics-signature
    (:angular-momentum-mag (> 350.0)
     :angular-velocity (> 5.0)
     :stability-score (< 0.2)
     :com-height (> 0.4))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.95)

(define-move :headspin
  :category :power
  :description "Spinning on the head. Low CoM, high ω."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (> 4.0)
     :stability-score (< 0.3)
     :com-height (< 0.3))
  :required-contact (:head)
  :difficulty 0.65)

(define-move :turtle
  :category :power
  :description "Floating body on hands, rotating. One continuous hand replacement."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (between (1.0 4.0))
     :stability-score (< 0.5)
     :com-height (between (0.1 0.4)))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.45)

(define-move :halo
  :category :power
  :description "Headspin with hands -- tracing a halo around the head."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (> 3.0)
     :stability-score (< 0.3)
     :com-height (< 0.3))
  :required-contact (:head :left-wrist :right-wrist)
  :difficulty 0.75)

(define-move :jack-hammer
  :category :power
  :description "One-handed hopping while body floats parallel to ground."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 2.0)
     :stability-score (< 0.4)
     :com-height (between (0.1 0.4)))
  :required-contact (:left-wrist)
  :difficulty 0.8)

(define-move :ufo
  :category :power
  :description "Spinning in a crab position on one hand."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (between (2.0 6.0))
     :stability-score (< 0.3)
     :com-height (between (0.2 0.5)))
  :required-contact (:left-wrist :right-wrist :left-foot-index :right-foot-index)
  :difficulty 0.6)

;; -- Freezes --
(define-move :baby-freeze
  :category :freezes
  :description "Both hands on ground, head on ground, knees on elbows. Low CoM, zero velocity."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.9)
     :com-height (< 0.3))
  :required-contact (:left-wrist :right-wrist :head)
  :difficulty 0.3)

(define-move :handstand
  :category :freezes
  :description "Both hands on ground, body vertical, legs above head."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.85)
     :com-height (> 1.0))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.4)

(define-move :hollowback
  :category :freezes
  :description "Back arched, head and hands supporting, legs extended upward."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.8)
     :com-height (between (0.5 1.0)))
  :required-contact (:left-wrist :right-wrist :head)
  :difficulty 0.75)

(define-move :chair-freeze
  :category :freezes
  :description "One hand on ground, legs crossed in sitting position."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.9)
     :com-height (between (0.2 0.5)))
  :required-contact (:left-wrist :right-foot-index)
  :difficulty 0.35)

(define-move :air-baby
  :category :freezes
  :description "Baby freeze with no head contact. More strength required."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.85)
     :com-height (between (0.2 0.4)))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.6)

(define-move :elbow-freeze
  :category :freezes
  :description "Supported on one or both elbows with legs extended."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.85)
     :com-height (between (0.3 0.7)))
  :required-contact (:left-elbow :right-elbow)
  :difficulty 0.5)

(define-move :pike
  :category :freezes
  :description "Handstand with legs folded at the hips (pike position)."
  :body-orientation :inverted
  :physics-signature
    (:angular-velocity (< 0.1)
     :stability-score (> 0.85)
     :com-height (> 1.0))
  :required-contact (:left-wrist :right-wrist)
  :difficulty 0.55)


;;; -- Initialization ------------------------------

(defun init-moves ()
  (values (hash-table-count *move-library*) 'ready))
