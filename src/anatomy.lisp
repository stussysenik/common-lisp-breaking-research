(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; ANATOMY -- The Body in Breaking
;;; ------------------------------------------------
;;;
;;; Three coexisting body models:
;;;   1. Gravity-relative body (single model, dynamic orientation)
;;;   2. Dual role maps (explicit upright/inverted function assignments)
;;;   3. Contact-classification system (load-bearing per frame)
;;;
;;; The skeleton is shared -- joints and bones in a human topology.
;;; Each model interprets the same skeleton differently.
;;;
;;; Kinetic Chain Hierarchy (Mar 24 breakthrough):
;;;   0. Hips          – engine (center of power)
;;;   1. Core/Spine    – transmission
;;;   2. Hands + Head  – foundation (when inverted)
;;;   3. Shoulders     – secondary engine
;;;   4. Legs          – expression
;;;   5. Feet          – foundation (when upright)


;;; -- Joint and Bone Primitives -------------------

(deftype body-part () 'keyword)

(defparameter *body-part*
  '(:nose :left-eye-inner :left-eye :left-eye-outer
    :right-eye-inner :right-eye :right-eye-outer
    :left-ear :right-ear :mouth-left :mouth-right
    :left-shoulder :right-shoulder
    :left-elbow :right-elbow
    :left-wrist :right-wrist
    :left-pinky :right-pinky
    :left-index :right-index
    :left-thumb :right-thumb
    :left-hip :right-hip
    :left-knee :right-knee
    :left-ankle :right-ankle
    :left-heel :right-heel
    :left-foot-index :right-foot-index
    :spine :neck :head :pelvis)
  "The full set of body parts in the MediaPipe-compatible skeleton topology.")

(defparameter *body-part-names*
  '((:nose . "Nose")
    (:left-shoulder . "Left Shoulder")
    (:right-shoulder . "Right Shoulder")
    (:left-elbow . "Left Elbow")
    (:right-elbow . "Right Elbow")
    (:left-wrist . "Left Wrist")
    (:right-wrist . "Right Wrist")
    (:left-pinky . "Left Pinky")
    (:right-pinky . "Right Pinky")
    (:left-index . "Left Index")
    (:right-index . "Right Index")
    (:left-thumb . "Left Thumb")
    (:right-thumb . "Right Thumb")
    (:left-hip . "Left Hip")
    (:right-hip . "Right Hip")
    (:left-knee . "Left Knee")
    (:right-knee . "Right Knee")
    (:left-ankle . "Left Ankle")
    (:right-ankle . "Right Ankle")
    (:left-heel . "Left Heel")
    (:right-heel . "Right Heel")
    (:left-foot-index . "Left Foot Index")
    (:right-foot-index . "Right Foot Index")
    (:spine . "Spine")
    (:neck . "Neck")
    (:head . "Head")
    (:pelvis . "Pelvis")))

(defparameter *joint-parents*
  '((:pelvis . nil)
    (:spine . :pelvis)
    (:neck . :spine)
    (:head . :neck)
    (:nose . :head)
    (:left-hip . :pelvis)
    (:right-hip . :pelvis)
    (:left-knee . :left-hip)
    (:right-knee . :right-hip)
    (:left-ankle . :left-knee)
    (:right-ankle . :right-knee)
    (:left-heel . :left-ankle)
    (:right-heel . :right-ankle)
    (:left-foot-index . :left-ankle)
    (:right-foot-index . :right-ankle)
    (:left-shoulder . :neck)
    (:right-shoulder . :neck)
    (:left-elbow . :left-shoulder)
    (:right-elbow . :right-shoulder)
    (:left-wrist . :left-elbow)
    (:right-wrist . :right-elbow)
    (:left-pinky . :left-wrist)
    (:right-pinky . :right-wrist)
    (:left-index . :left-wrist)
    (:right-index . :right-wrist)
    (:left-thumb . :left-wrist)
    (:right-thumb . :right-wrist))
  "Parent-child hierarchy in the kinematic tree. nil = root.")

(defparameter *bones*
  '((:spine :pelvis)
    (:neck :spine)
    (:head :neck)
    (:nose :head)
    (:left-shoulder :neck)
    (:left-elbow :left-shoulder)
    (:left-wrist :left-elbow)
    (:left-pinky :left-wrist)
    (:left-index :left-wrist)
    (:left-thumb :left-wrist)
    (:right-shoulder :neck)
    (:right-elbow :right-shoulder)
    (:right-wrist :right-elbow)
    (:right-pinky :right-wrist)
    (:right-index :right-wrist)
    (:right-thumb :right-wrist)
    (:left-hip :pelvis)
    (:left-knee :left-hip)
    (:left-ankle :left-knee)
    (:left-heel :left-ankle)
    (:left-foot-index :left-ankle)
    (:right-hip :pelvis)
    (:right-knee :right-hip)
    (:right-ankle :right-knee)
    (:right-heel :right-ankle)
    (:right-foot-index :right-ankle))
  "Bones defined as (child-joint parent-joint) pairs.")


;;; -- Kinetic Chain Hierarchy ---------------------

(defparameter *kinetic-chain-hierarchy*
  '((0 :hips (:left-hip :right-hip :pelvis))
    (1 :core/spine (:spine :neck))
    (2 :hands+head (:left-wrist :right-wrist
                    :left-pinky :right-pinky
                    :left-index :right-index
                    :left-thumb :right-thumb
                    :head :nose))
    (3 :shoulders (:left-shoulder :right-shoulder
                   :left-elbow :right-elbow))
    (4 :legs (:left-knee :right-knee :left-ankle :right-ankle))
    (5 :feet (:left-heel :right-heel
              :left-foot-index :right-foot-index)))
  "Kinetic chain hierarchy (Mar 24 breakthrough).
   Rank 0 = engine, 5 = tertiary. Breaking is hip-driven.")

(defun kinetic-chain-rank (part)
  "Return the kinetic chain rank (0-5) for BODY-PART."
  (loop for (rank label parts) in *kinetic-chain-hierarchy*
        when (member part parts)
          return rank))


;;; -- Skeleton: The Shared Representation ---------

(defstruct (joint (:constructor make-joint%)
                  (:conc-name jnt-))
  "A single joint in a skeleton at one instant."
  id                        ; keyword body-part
  pos                       ; (x y z) in world coordinates
  (vel '(0.0 0.0 0.0))      ; (vx vy vz)
  (acc '(0.0 0.0 0.0)))

(defun make-joint (id position &key (velocity '(0.0 0.0 0.0))
                                 (acceleration '(0.0 0.0 0.0)))
  (make-joint% :id id :pos position
               :vel velocity :acc acceleration))

(defstruct (bone (:constructor make-bone%))
  "A bone connecting two joints."
  from  ; child joint keyword
  to)   ; parent joint keyword

(defun make-bone (from to)
  (make-bone% :from from :to to))

(defstruct (skeleton (:constructor make-skeleton%))
  "The full skeleton at one instant."
  joints    ; hash: body-part -> joint
  bones     ; list of bones
  timestamp ; seconds
  frame-number)

(defun make-skeleton (joint-alist &key (timestamp 0.0) (frame-number 0))
  "Create a skeleton from an alist of (body-part . (x y z)) entries.
   Automatically populates bones from *bones*."
  (let ((joints (make-hash-table :test 'eq :size 64)))
    (loop for (part . pos) in joint-alist
          do (setf (gethash part joints) (make-joint part pos)))
    (make-skeleton% :joints joints
                    :bones (loop for (from to) in *bones*
                                 collect (make-bone from to))
                    :timestamp timestamp
                    :frame-number frame-number)))

(defun joint-at (skeleton part)
  "Get the joint for PART in SKELETON."
  (gethash part (skeleton-joints skeleton)))

(defun joint-position (skeleton part)
  (let ((j (joint-at skeleton part)))
    (when j (jnt-pos j))))

(defun joint-velocity (skeleton part)
  (let ((j (joint-at skeleton part)))
    (when j (jnt-vel j))))


;;; ═══════════════════════════════════════════════════
;;; MODEL 1: Gravity-Relative Body (Single Model)
;;; ═══════════════════════════════════════════════════
;;;
;;; One body model. At each frame we determine orientation
;;; (:upright or :inverted) based on the spine vector
;;; relative to the gravity vector. Roles shift dynamically.

(defparameter *gravity-vector* '(0.0 -9.81 0.0)
  "World gravity vector (pointing down in Y, which is used as height).")

(defun spine-axis (skeleton)
  "Compute the spine direction vector from pelvis to neck."
  (let ((pelvis (joint-position skeleton :pelvis))
        (neck (joint-position skeleton :neck)))
    (when (and pelvis neck)
      (mapcar (lambda (n p) (- n p)) neck pelvis))))

(defun dot-product (a b)
  (reduce #'+ (mapcar #'* a b)))

(defun vector-norm (v)
  (sqrt (reduce #'+ (mapcar (lambda (x) (* x x)) v))))

(defun normalized (v)
  (let ((n (vector-norm v)))
    (unless (zerop n)
      (mapcar (lambda (x) (/ x n)) v))))

(defun gravity-aligned-p (skeleton &key (threshold 0.5))
  "Is the spine roughly anti-aligned with gravity (i.e., upright)?
   Spine points UP, gravity points DOWN — upright means dot < -threshold."
  (let ((spine (spine-axis skeleton)))
    (when spine
      (let* ((norm-spine (normalized spine))
             (norm-grav (normalized *gravity-vector*))
             (dot (dot-product norm-spine norm-grav)))
        (< dot (- threshold))))))

(defun body-orientation (skeleton)
  "Returns :upright or :inverted based on spine-gravity alignment."
  (if (gravity-aligned-p skeleton :threshold 0.0)
      :upright
      :inverted))

(defun upright-p (skeleton)
  (eq (body-orientation skeleton) :upright))

(defun inverted-p (skeleton)
  (eq (body-orientation skeleton) :inverted))

(defun load-bearing-parts (skeleton &key (ground-y 0.0) (tolerance 0.05))
  "Return list of body parts within tolerance of the ground plane.
   Only for the gravity-relative model: finds what's nearest to ground."
  (let ((parts '()))
    (maphash (lambda (part joint)
               (when (< (abs (- (second (jnt-pos joint)) ground-y)) tolerance)
                 (let ((vel (jnt-vel joint)))
                   (when (< (vector-norm vel) 0.1)
                     (push part parts)))))
             (skeleton-joints skeleton))
    (remove-duplicates parts)))


;;; ═══════════════════════════════════════════════════
;;; MODEL 2: Dual Role Maps (Upright vs Inverted)
;;; ═══════════════════════════════════════════════════
;;;
;;; Body parts have DIFFERENT functions depending on
;;; whether the dancer is upright or inverted.
;;; Hands = foundation when inverted / expression when upright.
;;; Feet  = foundation when upright / expression when inverted.

(defparameter *upright-role-map*
  '((:foundation . (:left-heel :right-heel :left-foot-index :right-foot-index))
    (:engine     . (:left-hip :right-hip :pelvis))
    (:transmission . (:spine :neck))
    (:pivot      . (:head))
    (:expression . (:left-wrist :right-wrist :left-elbow :right-elbow
                    :left-shoulder :right-shoulder :left-knee :right-knee
                    :left-ankle :right-ankle))
    (:secondary  . (:left-shoulder :right-shoulder)))
  "Functional roles when the body is UPRIGHT.
   Feet are foundation, head is pivot, arms are expression.")

(defparameter *inverted-role-map*
  '((:foundation . (:left-wrist :right-wrist :left-elbow :right-elbow
                    :left-pinky :right-pinky :left-index :right-index
                    :left-thumb :right-thumb :head))
    (:engine     . (:left-hip :right-hip :pelvis :left-shoulder :right-shoulder))
    (:transmission . (:spine :neck))
    (:pivot      . (:head :neck))
    (:expression . (:left-knee :right-knee :left-ankle :right-ankle
                    :left-heel :right-heel :left-foot-index :right-foot-index))
    (:secondary  . (:left-shoulder :right-shoulder)))
  "Functional roles when the body is INVERTED.
   Hands + head are foundation, legs are expression.
   This is the key insight that makes breaking HMR unique.")

(defun body-role-for (part orientation)
  "Return the functional role of PART given ORIENTATION (:upright or :inverted)."
  (let ((role-map (ecase orientation
                    (:upright *upright-role-map*)
                    (:inverted *inverted-role-map*))))
    (loop for (role . parts) in role-map
          when (member part parts)
            return role)))

(defun foundation-parts (skeleton)
  "Return body parts serving as foundation given current orientation."
  (let* ((orient (body-orientation skeleton))
         (role-map (ecase orient
                     (:upright *upright-role-map*)
                     (:inverted *inverted-role-map*))))
    (cdr (assoc :foundation role-map))))

(defun expression-parts (skeleton)
  "Return body parts serving as expression given current orientation."
  (let* ((orient (body-orientation skeleton))
         (role-map (ecase orient
                     (:upright *upright-role-map*)
                     (:inverted *inverted-role-map*))))
    (cdr (assoc :expression role-map))))


;;; ═══════════════════════════════════════════════════
;;; MODEL 3: Contact Classification System
;;; ═══════════════════════════════════════════════════
;;;
;;; Don't classify upright vs inverted at all.
;;; Instead: for each frame, determine which body parts
;;; are in contact with the ground (or other surfaces).
;;; These are "load-bearing."
;;;
;;; This is the Mar 24 breakthrough idea -- potentially the
;;; core contribution of the entire project.

(defstruct (contact-point (:constructor make-contact-point%))
  "A single contact between a body part and a surface."
  part      ; keyword -- body part in contact
  position  ; (x y z) world position of contact
  normal    ; (nx ny nz) surface normal at contact
  force     ; estimated contact force (placeholder)
  timestamp)

(defun make-contact-point (part position normal &key (force 0.0) (timestamp 0.0))
  (make-contact-point% :part part :position position
                       :normal normal :force force :timestamp timestamp))

(defun support-polygon (contact-points)
  "Compute the convex hull (support polygon) from body parts contacting
   the ground. Returns a list of (x z) points on the ground plane."
  ;; Ground plane = Y = 0. Extract X,Z from positions at Y≈0.
  (let ((ground-contacts
          (remove-if-not (lambda (cp)
                           (< (abs (second (contact-point-position cp))) 0.02))
                         contact-points)))
    (mapcar (lambda (cp)
              (list (first (contact-point-position cp))
                    (third (contact-point-position cp))))
            ground-contacts)))

(defun com-over-support-p (com-position support-polygon)
  "Is the center-of-mass projected over the support polygon?
   COM is (x y z), support-polygon is list of (x z) on ground.
   Uses ray-casting (even-odd rule) for 2D point-in-polygon."
  (let ((px (first com-position))
        (pz (third com-position)))
    (flet ((ray-intersects (ax az bx bz)
             (and (or (< az pz) (< bz pz))
                  (not (and (< az pz) (< bz pz)))
                  (< px (/ (+ (* (- bx ax) (- pz az))
                              (* ax (- bz az)))
                           (- bz az))))))
      (let ((intersections 0))
        (loop for ((ax az) (bx bz)) on (append support-polygon
                                               (list (first support-polygon)))
              while bx
              when (ray-intersects ax az bx bz)
                do (incf intersections))
        (oddp intersections)))))

(defun contact-body-parts (skeleton &key (ground-y 0.0) (tolerance 0.03))
  "Model 3: Find all body parts touching (or within tolerance of) the ground.
   No upright/inverted classification — pure contact detection."
  (let ((contacts '()))
    (maphash (lambda (part joint)
               (when (< (abs (- (second (jnt-pos joint)) ground-y)) tolerance)
                 (push part contacts)))
             (skeleton-joints skeleton))
    contacts))


;;; -- Skeleton Frame (from Python bridge) ---------

(defstruct (skeleton-frame (:constructor make-skeleton-frame%))
  "A full frame of joint positions from the Python perception layer.
   The bridge sends these as S-expressions or JSON into the Lisp engine."
  frame-number
  timestamp
  joint-positions   ; hash: body-part -> (x y z)
  joint-velocities  ; hash: body-part -> (vx vy vz) [computed by python or lisp]
  )

(defun make-skeleton-frame (frame-number timestamp joint-alist
                            &key (joint-velocities (make-hash-table :test 'eq)))
  "Create a skeleton frame from Python bridge data.
   JOINT-ALIST is ((:left-wrist 0.5 0.3 0.1) ...)."
  (let ((positions (make-hash-table :test 'eq :size 64)))
    (loop for (part x y z) in joint-alist
          do (setf (gethash part positions) (list (float x) (float y) (float z))))
    (make-skeleton-frame% :frame-number frame-number
                          :timestamp timestamp
                          :joint-positions positions
                          :joint-velocities joint-velocities)))

(defun joint-world-position (frame part)
  (gethash part (skeleton-frame-joint-positions frame)))

(defun joint-world-velocity (frame part)
  (gethash part (skeleton-frame-joint-velocities frame)))


;;; -- Initialization ------------------------------

(defun init-anatomy ()
  "Verify anatomical structures are loaded."
  (values
   (length *body-part*)
   (length *bones*)
   (length *kinetic-chain-hierarchy*)
   'ready))
