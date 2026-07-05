;; Smoke test for breakdance-core
(in-package :breakdance-core)

;; Create a windmill skeleton (back on ground, legs spinning with velocity)
(defparameter *windmill-skel*
  (make-skeleton
   '((:pelvis 0.0 0.15 0.0) (:spine 0.0 0.2 0.0) (:neck 0.0 0.25 0.0)
     (:head 0.0 0.1 0.1)
     (:left-shoulder -0.2 0.3 0.0) (:right-shoulder 0.2 0.3 0.0)
     (:left-elbow -0.4 0.15 0.0) (:right-elbow 0.4 0.15 0.0)
     (:left-wrist -0.45 0.02 0.0) (:right-wrist 0.45 0.02 0.0)
     (:left-hip -0.1 0.15 0.0) (:right-hip 0.1 0.15 0.0)
     (:left-knee -0.1 0.6 0.2) (:right-knee 0.1 0.6 -0.2)
     (:left-ankle -0.1 1.1 0.3) (:right-ankle 0.1 1.1 -0.3)
     (:left-heel -0.1 1.12 0.35) (:right-heel 0.1 1.12 -0.35)
     (:left-foot-index -0.1 1.1 0.4) (:right-foot-index 0.1 1.1 -0.4))
   :frame-number 1 :timestamp 0.0))

;; Manually set velocities on legs for spinning (windmill)
(let ((lk (joint-at *windmill-skel* :left-knee))
      (rk (joint-at *windmill-skel* :right-knee))
      (la (joint-at *windmill-skel* :left-ankle))
      (ra (joint-at *windmill-skel* :right-ankle))
      (sp (joint-at *windmill-skel* :spine)))
  (setf (jnt-vel lk) '(-3.0 0.0 0.0))
  (setf (jnt-vel rk) '(3.0 0.0 0.0))
  (setf (jnt-vel la) '(-5.0 0.0 0.0))
  (setf (jnt-vel ra) '(5.0 0.0 0.0))
  (setf (jnt-vel sp) '(0.0 0.0 2.0)))

;; Compute physics
(defparameter *phys* (compute-physics-frame *windmill-skel* :total-mass 70.0))

;; Recognize move
(multiple-value-bind (move conf) (move-recognize *phys*)
  (format t "~%Move: ~a (~,0f%)~%" (move-name move) (* 100 conf)))

;; EBP
(let ((move (find-move :windmill)))
  (when move
    (let ((ebp (compute-ebp *phys* move)))
      (format t "EBP: ~,2f (difficulty ~,2f, velocity ~,2f, surprise ~,2f)~%"
              (expected-burn-probability ebp)
              (expected-burn-difficulty-contribution ebp)
              (expected-burn-velocity-contribution ebp)
              (expected-burn-surprise-contribution ebp)))))

;; Crash detection
(let ((crash (crash-detect *phys*)))
  (format t "Crash: ~a~%" (if crash (crash-event-type crash) "none")))

;; Steeze
(let ((move (find-move :windmill)))
  (when move
    (let ((steeze (compute-steeze *phys* move)))
      (format t "Steeze: ~,2f (eff ~,2f, fluid ~,2f, unique ~,2f, impact ~,2f)~%"
              (steeze-profile-composite steeze)
              (steeze-profile-efficiency steeze)
              (steeze-profile-fluidity steeze)
              (steeze-profile-uniqueness steeze)
              (steeze-profile-emotional-impact steeze)))))

;; Band-move congruence
(format t "Band-move: Power->sub-bass=~,2f, Power->high-mids=~,2f~%"
        (band-move-congruence :power :sub-bass)
        (band-move-congruence :power :high-mids))

;; Create a dancer
(defparameter *b-boy-test* (make-dancer-profile :senik "B-Boy Senik"
                                                 :crew "Floorlords"
                                                 :preferred-category :power))
(register-dancer *b-boy-test*)
(add-move-to-repertoire *b-boy-test* :windmill :proficiency 0.9)
(format t "Dancer: ~a, knows windmill: ~a~%"
        (dancer-profile-name *b-boy-test*)
        (knows-move-p *b-boy-test* :windmill))

(format t "~%=== ALL SMOKE TESTS PASSED ===~%")
