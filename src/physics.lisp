(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; PHYSICS -- The Conservation Laws of Breaking
;;; ------------------------------------------------
;;;
;;; Breaking is measurable physics:
;;;   L = I*ω           -- angular momentum
;;;   E_k = ½mv^2        -- kinetic energy
;;;   E_g = mgh          -- gravitational potential
;;;   ΔE = E(t2) - E(t1) -- energy bleed
;;;
;;; This file defines the physics TYPES and REASONING layer.
;;; Actual computation may happen in Python (NumPy) or
;;; in Lisp itself for small experiments.
;;;
;;; From the notebook: "Max Angular Momentum (L) recorded: 565.49 kg*m^2/s"
;;;   Tech Score weighting: 40% Momentum, 30% Stability, 30% Efficiency


;;; -- Mass Distribution ---------------------------

;; Approximate relative masses of body segments (fraction of total body mass).
;; Based on anthropometric data (Dempster / Zatsiorsky).
(defparameter *body-part-masses*
  '((:head+neck  . 0.081)
    (:torso       . 0.497)
    (:pelvis      . 0.142)
    (:left-upper-arm  . 0.028)
    (:right-upper-arm . 0.028)
    (:left-forearm    . 0.016)
    (:right-forearm   . 0.016)
    (:left-hand       . 0.006)
    (:right-hand      . 0.006)
    (:left-thigh      . 0.100)
    (:right-thigh     . 0.100)
    (:left-shank      . 0.046)
    (:right-shank     . 0.046)
    (:left-foot       . 0.014)
    (:right-foot      . 0.014))
  "Relative mass of body segments as fraction of total body mass.")

(defun mass-kg (body-part total-mass)
  "Return approximate mass in kg for a body part given TOTAL-MASS in kg."
  (let ((frac (or (cdr (assoc body-part *body-part-masses*)) 0.0)))
    (* total-mass frac)))


;;; -- Center of Mass ------------------------------

(defun center-of-mass (skeleton &key (total-mass 70.0))
  "Compute center of mass from a skeleton.
   Uses segment COM positions approximated as joint midpoints.
   Returns (cx cy cz) in world coordinates."
  (let ((weighted-sum '(0.0 0.0 0.0))
        (total-weight 0.0))
    (loop for (segment . fraction) in *body-part-masses*
          for com = (segment-com-position skeleton segment)
          when com
            do (let ((w (* fraction total-mass)))
                 (setf weighted-sum
                       (mapcar (lambda (s c) (+ s (* w c)))
                               weighted-sum com))
                 (incf total-weight w)))
    (if (zerop total-weight)
        '(0.0 0.0 0.0)
        (mapcar (lambda (s) (/ s total-weight)) weighted-sum))))

(defun segment-com-position (skeleton segment)
  "Approximate segment center-of-mass position from skeleton.
   For limbs, returns midpoint of the two defining joints.
   For torso, returns midpoint of pelvis and neck."
  (case segment
    (:head+neck  (or (joint-position skeleton :head)
                     (joint-position skeleton :nose)))
    (:torso       (let ((pelvis (joint-position skeleton :pelvis))
                        (neck (joint-position skeleton :neck)))
                    (when (and pelvis neck)
                      (midpoint pelvis neck))))
    (:pelvis      (joint-position skeleton :pelvis))
    (:left-upper-arm  (midpoint-joint skeleton :left-shoulder :left-elbow))
    (:right-upper-arm (midpoint-joint skeleton :right-shoulder :right-elbow))
    (:left-forearm    (midpoint-joint skeleton :left-elbow :left-wrist))
    (:right-forearm   (midpoint-joint skeleton :right-elbow :right-wrist))
    (:left-hand       (joint-position skeleton :left-wrist))
    (:right-hand      (joint-position skeleton :right-wrist))
    (:left-thigh      (midpoint-joint skeleton :left-hip :left-knee))
    (:right-thigh     (midpoint-joint skeleton :right-hip :right-knee))
    (:left-shank      (midpoint-joint skeleton :left-knee :left-ankle))
    (:right-shank     (midpoint-joint skeleton :right-knee :right-ankle))
    (:left-foot       (joint-position skeleton :left-ankle))
    (:right-foot      (joint-position skeleton :right-ankle))
    (otherwise nil)))

(defun midpoint (p1 p2)
  (mapcar (lambda (a b) (/ (+ a b) 2.0)) p1 p2))

(defun midpoint-joint (skeleton part1 part2)
  (let ((p1 (joint-position skeleton part1))
        (p2 (joint-position skeleton part2)))
    (when (and p1 p2)
      (midpoint p1 p2))))


;;; -- Angular Momentum ----------------------------

;; L = I*ω
;; For each segment: compute angular momentum about CoM or segment axis.
;; Simplified: segment as point mass rotating around the body's CoM.

(defun angular-momentum-about (skeleton axis-point &key (total-mass 70.0))
  "Compute total angular momentum about AXIS-POINT (e.g., CoM).
   Returns (lx ly lz) -- the angular momentum vector."
  ;; L = Σ(r_i × m_i v_i) for each segment i about axis-point
  (let ((l '(0.0 0.0 0.0)))
    (loop for (segment . fraction) in *body-part-masses*
          for com = (segment-com-position skeleton segment)
          for vel = (segment-velocity skeleton segment)
          when (and com vel)
            do (let* ((r (mapcar (lambda (c a) (- c a)) com axis-point))
                      (m (* fraction total-mass))
                      (p (mapcar (lambda (v) (* m v)) vel))
                      (cross (cross-product r p)))
                 (setf l (mapcar #'+ l cross))))
    l))

(defun segment-velocity (skeleton segment)
  "Approximate segment velocity from nearest joint velocity."
  (case segment
    (:head+neck  (or (joint-velocity skeleton :head)
                     (joint-velocity skeleton :neck)))
    (:torso       (let ((pv (joint-velocity skeleton :pelvis))
                        (nv (joint-velocity skeleton :neck)))
                    (when (and pv nv)
                      (midpoint pv nv))))
    (:pelvis      (joint-velocity skeleton :pelvis))
    (:left-upper-arm  (midpoint-velocity skeleton :left-shoulder :left-elbow))
    (:right-upper-arm (midpoint-velocity skeleton :right-shoulder :right-elbow))
    (:left-forearm    (midpoint-velocity skeleton :left-elbow :left-wrist))
    (:right-forearm   (midpoint-velocity skeleton :right-elbow :right-wrist))
    (:left-hand       (joint-velocity skeleton :left-wrist))
    (:right-hand      (joint-velocity skeleton :right-wrist))
    (:left-thigh      (midpoint-velocity skeleton :left-hip :left-knee))
    (:right-thigh     (midpoint-velocity skeleton :right-hip :right-knee))
    (:left-shank      (midpoint-velocity skeleton :left-knee :left-ankle))
    (:right-shank     (midpoint-velocity skeleton :right-knee :right-ankle))
    (:left-foot       (joint-velocity skeleton :left-ankle))
    (:right-foot      (joint-velocity skeleton :right-ankle))
    (otherwise nil)))

(defun midpoint-velocity (skeleton part1 part2)
  (let ((v1 (joint-velocity skeleton part1))
        (v2 (joint-velocity skeleton part2)))
    (when (and v1 v2)
      (midpoint v1 v2))))

(defun angular-momentum-magnitude (skeleton &key (total-mass 70.0))
  "Scalar magnitude of angular momentum about CoM."
  (let* ((com (center-of-mass skeleton :total-mass total-mass))
         (l (angular-momentum-about skeleton com :total-mass total-mass)))
    (vector-norm l)))

(defun moment-of-inertia-about (skeleton axis-point &key (total-mass 70.0))
  "Scalar moment of inertia about AXIS-POINT.
   I = Σ(m_i * r_i^2) -- point mass approximation."
  (loop for (segment . fraction) in *body-part-masses*
        for com = (segment-com-position skeleton segment)
        when com
          sum (let* ((r (mapcar (lambda (c a) (- c a)) com axis-point))
                     (r^2 (+ (expt (first r) 2) (expt (second r) 2) (expt (third r) 2))))
                (* fraction total-mass r^2))))

(defun angular-velocity-about (skeleton axis-point &key (total-mass 70.0))
  "Approximate angular velocity about AXIS-POINT.
   ω = L / I (simplified scalar form)."
  (let ((l (angular-momentum-magnitude skeleton :total-mass total-mass))
        (i (moment-of-inertia-about skeleton axis-point :total-mass total-mass)))
    (if (zerop i) 0.0 (/ l i))))


;;; -- Energy --------------------------------------

(defun kinetic-energy (skeleton &key (total-mass 70.0))
  "Compute total kinetic energy E_k = ½ Σ m_i v_i^2."
  (loop for (segment . fraction) in *body-part-masses*
        for vel = (segment-velocity skeleton segment)
        when vel
          sum (let* ((v^2 (+ (expt (first vel) 2)
                            (expt (second vel) 2)
                            (expt (third vel) 2)))
                     (m (* fraction total-mass)))
                (* 0.5 m v^2))))

(defun potential-energy (skeleton &key (total-mass 70.0) (g 9.81) (reference-height 0.0))
  "Compute gravitational potential energy E_g = mgh.
   Height measured relative to REFERENCE-HEIGHT (usually ground at y=0)."
  (loop for (segment . fraction) in *body-part-masses*
        for com = (segment-com-position skeleton segment)
        when com
          sum (let* ((h (second com))  ; y-coordinate is height
                     (h-rel (- h reference-height))
                     (m (* fraction total-mass)))
                (* m g (max h-rel 0.0)))))

(defun total-mechanical-energy (skeleton &key (total-mass 70.0))
  "E_total = E_kinetic + E_potential."
  (+ (kinetic-energy skeleton :total-mass total-mass)
     (potential-energy skeleton :total-mass total-mass)))

(defun energy-bleed (skeleton-previous skeleton-current &key (total-mass 70.0))
  "Energy bleed = energy lost between consecutive frames.
   Positive = energy was lost (dissipated as heat/sound/floor).
   Negative = energy was added (muscular work)."
  (- (total-mechanical-energy skeleton-previous :total-mass total-mass)
     (total-mechanical-energy skeleton-current :total-mass total-mass)))


;;; -- Stability -----------------------------------

(defun support-base (skeleton)
  "Compute the support base — the convex hull of body parts
   within 3cm of the ground plane. Returns list of (x z) points."
  (let ((contacts '()))
    (maphash (lambda (part joint)
               (declare (ignore part))
               (when (< (abs (second (jnt-pos joint))) 0.03)
                 (push (list (first (jnt-pos joint))
                             (third (jnt-pos joint)))
                       contacts)))
             (skeleton-joints skeleton))
    contacts))

(defun stability-score (skeleton &key (total-mass 70.0))
  "Compute stability: how well is CoM positioned over the support base?
   Returns 0.0 (unstable/crashing) to 1.0 (perfectly centered).
   Measures distance from CoM projection to support polygon centroid."
  (let* ((com (center-of-mass skeleton :total-mass total-mass))
         (base (support-base skeleton)))
    (if (null base)
        0.0
        (let* ((com-xz (list (first com) (third com)))
               (centroid (polygon-centroid base))
               (dist (distance-2d com-xz centroid))
               (base-radius (max-support-radius base centroid)))
          (if (zerop base-radius)
              0.0
              (max 0.0 (- 1.0 (/ dist base-radius))))))))

(defun polygon-centroid (points)
  "Simple average of 2D points."
  (if (null points)
      '(0.0 0.0)
      (let ((n (length points)))
        (list (/ (reduce #'+ (mapcar #'first points)) (float n))
              (/ (reduce #'+ (mapcar #'second points)) (float n))))))

(defun distance-2d (p1 p2)
  (sqrt (+ (expt (- (first p1) (first p2)) 2)
           (expt (- (second p1) (second p2)) 2))))

(defun max-support-radius (base centroid)
  "Maximum distance from centroid to any support point."
  (reduce #'max (mapcar (lambda (p) (distance-2d p centroid)) base)
          :initial-value 0.0))

(defun instability-direction (skeleton &key (total-mass 70.0))
  "Direction the dancer is falling -- vector from support centroid to COM projection.
   Returns (dx dz) on the ground plane."
  (let* ((com (center-of-mass skeleton :total-mass total-mass))
         (base (support-base skeleton)))
    (when base
      (let* ((com-xz (list (first com) (third com)))
             (centroid (polygon-centroid base)))
        (list (- (first com-xz) (first centroid))
              (- (second com-xz) (second centroid)))))))


;;; -- Physics Frame -- Bundled Computation ---------

(defstruct (physics-frame (:constructor make-physics-frame%))
  "All physics metrics for a single skeleton frame.
   Computed once, cached for move recognition and scoring."
  skeleton            ; the skeleton this was computed from
  timestamp           ; seconds
  center-of-mass      ; (cx cy cz)
  angular-momentum    ; (lx ly lz)
  angular-momentum-mag ; scalar |L|
  angular-velocity    ; scalar ω
  moment-of-inertia   ; scalar I
  kinetic-energy      ; scalar E_k
  potential-energy    ; scalar E_g
  total-energy        ; scalar E_total
  energy-bleed        ; scalar ΔE from previous frame (nil if first frame)
  support-base        ; list of (x z) ground contacts
  stability-score     ; 0.0 - 1.0
  instability-dir     ; (dx dz) or nil
  body-orientation)   ; :upright or :inverted

(defun compute-physics-frame (skeleton &key (total-mass 70.0)
                                          (previous-physics nil))
  "Compute all physics metrics for a skeleton frame.
   If PREVIOUS-PHYSICS is provided, energy-bleed is calculated."
  (let* ((com (center-of-mass skeleton :total-mass total-mass))
         (l-vec (angular-momentum-about skeleton com :total-mass total-mass))
         (l-mag (vector-norm l-vec))
         (i (moment-of-inertia-about skeleton com :total-mass total-mass))
         (omega (if (zerop i) 0.0 (/ l-mag i)))
         (ek (kinetic-energy skeleton :total-mass total-mass))
         (eg (potential-energy skeleton :total-mass total-mass))
         (et (+ ek eg))
         (bleed (when previous-physics
                  (- (physics-frame-total-energy previous-physics) et)))
         (base (support-base skeleton))
         (stab (stability-score skeleton :total-mass total-mass))
         (inst (instability-direction skeleton :total-mass total-mass))
         (orient (body-orientation skeleton)))
    (make-physics-frame%
     :skeleton skeleton
     :timestamp (skeleton-timestamp skeleton)
     :center-of-mass com
     :angular-momentum l-vec
     :angular-momentum-mag l-mag
     :angular-velocity omega
     :moment-of-inertia i
     :kinetic-energy ek
     :potential-energy eg
     :total-energy et
     :energy-bleed bleed
     :support-base base
     :stability-score stab
     :instability-dir inst
     :body-orientation orient)))


;;; -- Utility: Cross Product ----------------------

(defun cross-product (a b)
  "3D cross product: a × b."
  (list (- (* (second a) (third b)) (* (third a) (second b)))
        (- (* (third a) (first b)) (* (first a) (third b)))
        (- (* (first a) (second b)) (* (second a) (first b)))))
