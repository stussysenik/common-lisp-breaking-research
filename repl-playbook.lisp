;;; ────────────────────────────────────────────────
;;; repl-playbook.lisp — Copy-paste prompts for the breakdance-core REPL
;;; ────────────────────────────────────────────────
;;;
;;; Load the system first:
;;;   sbcl --load init.lisp
;;;   (in-package :breakdance-core)
;;;
;;; Then paste any block below.
;;; ────────────────────────────────────────────────

;; ——— See what moves exist ———
(loop for k being the hash-keys of *move-library* collect k)

;; ——— Build a windmill and watch it spin ———
(defparameter *wm* (make-skeleton
  '((:pelvis 0.0 0.15 0.0) (:spine 0.0 0.25 0.0) (:neck 0.0 0.3 0.0)
    (:head 0.0 0.15 0.1) (:nose 0.0 0.18 0.15)
    (:left-shoulder -0.2 0.35 0.0) (:right-shoulder 0.2 0.35 0.0)
    (:left-elbow -0.45 0.2 0.0) (:right-elbow 0.45 0.2 0.0)
    (:left-wrist -0.5 0.03 0.0) (:right-wrist 0.5 0.03 0.0)
    (:left-hip -0.1 0.15 0.0) (:right-hip 0.1 0.15 0.0)
    (:left-knee -0.15 0.6 0.2) (:right-knee 0.15 0.6 -0.2)
    (:left-ankle -0.15 1.1 0.35) (:right-ankle 0.15 1.1 -0.35)
    (:left-foot-index -0.15 1.1 0.45) (:right-foot-index 0.15 1.1 -0.45))
  :frame-number 1))
;; Manually give it spin velocity
(loop for part in '(:left-knee :right-knee :left-ankle :right-ankle :left-hip :right-hip)
      do (setf (jnt-vel (joint-at *wm* part))
               (list (* 4.0 (if (find part '(:left-knee :left-ankle :left-hip)) -1 1)) 0.0 2.0)))
(defparameter *phys* (compute-physics-frame *wm*))
(format t "Orientation: ~a | |L|: ~,1f | Stability: ~,2f | ω: ~,2f~%"
        (body-orientation *wm*) (physics-frame-angular-momentum-mag *phys*)
        (physics-frame-stability-score *phys*) (physics-frame-angular-velocity *phys*))
(multiple-value-bind (m c) (move-recognize *phys*)
  (format t "Recognized: ~a (~,0f%)~%" (move-name m) (* 100 c)))

;; ——— Who's winning this exchange? ———
(format t "Power counters Toprock: ~,2f~%" (counter-score :power :toprock))
(format t "Freeze counters Power: ~,2f~%" (counter-score :freezes :power))
(format t "Is that an entropy kill? ~a~%" (entropy-kill-p :freezes :power))

;; ——— How burn-worthy is this move? ———
(let* ((wm (find-move :windmill))
       (ebp (compute-ebp *phys* wm)))
  (format t "EBP: ~,2f~%" (expected-burn-probability ebp)))

;; ——— Would I crash? ———
(format t "Crash: ~a~%" (crash-detect *phys*))

;; ——— What band should I kill for a freeze? ———
(format t "Best band for freezes: ~a~%" (recommend-band-for-move :freezes))
(format t "Best move for sub-bass: ~a~%" (recommend-move-for-band :sub-bass))

;; ——— Build a beat grid, check if I'm on beat ———
(defparameter *grid* (detect-beats 110.0 30.0))
(format t "BPM: ~a, ~d beats~%" (beat-grid-bpm *grid*) (length (beat-grid-beats *grid*)))
(format t "On beat at t=1.0? ~a~%" (on-beat-p 1.0 *grid*))
(format t "On beat at t=1.09? ~a~%" (on-beat-p 1.09 *grid*))

;; ——— Register yourself ———
(defparameter *me* (make-dancer-profile :senik "B-Boy Senik" :crew "Floorlords" :preferred-category :power))
(register-dancer *me*)
(add-move-to-repertoire *me* :windmill :proficiency 0.9)
(add-move-to-repertoire *me* :air-flare :proficiency 0.7)
(format t "I know windmill: ~a | Air-flare: ~a~%" (knows-move-p *me* :windmill) (knows-move-p *me* :air-flare))

;; ——— Dancer rankings ———
(format t "~%Registered dancers: ~a~%" (list-dancers))

;; ——— Predict a matchup ———
(defparameter *opp* (make-dancer-profile :bogdan "B-Boy Bogdan" :preferred-category :toprock :current-rank 1550.0))
(register-dancer *opp*)
(multiple-value-bind (prob reason) (predict-battle-outcome *me* *opp*)
  (format t "Senik vs Bogdan: ~,0f% win probability — ~a~%" (* 100 prob) reason))

;; ——— Transition graph ———
(init-grammar)
(format t "Can go six-step -> windmill? ~a~%" (can-transition-p :six-step :windmill))
(format t "Can go windmill -> baby-freeze? ~a~%" (can-transition-p :windmill :baby-freeze))
(format t "Transitions from windmill: ~a~%" (transitions-from :windmill))
