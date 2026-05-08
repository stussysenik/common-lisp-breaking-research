;;; ────────────────────────────────────────────────
;;; research/template.lisp
;;; ────────────────────────────────────────────────
;;;
;;; Template for daily research journal entries.
;;; Copy this file and rename to YYYY-MM-DD.lisp.
;;; All research files can (use-package :breakdance-core)
;;; to experiment with the symbolic engine.
;;;
;;; Usage from SBCL REPL:
;;;   (asdf:load-system :breakdance-core)
;;;   (use-package :breakdance-core)
;;;   (load "research/2026-05-08.lisp")
;;;
;;; ────────────────────────────────────────────────

(in-package :cl-user)

;; Ensure the core is loaded
(unless (find-package :breakdance-core)
  (asdf:load-system :breakdance-core))

(in-package :breakdance-core)


;;; ── [YYYY-MM-DD] — [Title / Focus of the day] ───

;; --- Key insight / thesis of the day ---
;; (write your main realization here)


;; --- Experiments ---

;; Example: define a new move not yet in the library
#+(or)
(define-move :cricket
  :category :power
  :description "Hopping on one hand while body is horizontal."
  :body-orientation :upright
  :physics-signature
    (:angular-velocity (between (1.0 3.0))
     :stability-score (< 0.5)
     :com-height (between (0.1 0.4)))
  :required-contact (:left-wrist)
  :difficulty 0.7)


;; --- Test a transition ---
#+(or)
(can-transition-p :six-step :windmill)


;; --- Create a test skeleton from fake coordinates ---
#+(or)
(let* ((test-joints
         '((:pelvis 0.0 0.9 0.0)
           (:spine 0.0 1.2 0.0)
           (:neck 0.0 1.5 0.0)
           (:head 0.0 1.65 0.0)
           (:nose 0.0 1.7 0.1)
           (:left-shoulder -0.2 1.5 0.0)
           (:right-shoulder 0.2 1.5 0.0)
           (:left-elbow -0.4 1.3 0.0)
           (:right-elbow 0.4 1.3 0.0)
           (:left-wrist -0.45 1.1 0.0)
           (:right-wrist 0.45 1.1 0.0)
           (:left-hip -0.1 0.9 0.0)
           (:right-hip 0.1 0.9 0.0)
           (:left-knee -0.1 0.45 0.0)
           (:right-knee 0.1 0.45 0.0)
           (:left-ankle -0.1 0.02 0.0)
           (:right-ankle 0.1 0.02 0.0)
           (:left-heel -0.1 0.0 0.05)
           (:right-heel 0.1 0.0 0.05)
           (:left-foot-index -0.1 0.02 0.15)
           (:right-foot-index 0.1 0.02 0.15)))
       (skeleton (make-skeleton test-joints :frame-number 1 :timestamp 0.0))
       (phys (compute-physics-frame skeleton))
       (recognized (move-recognize phys)))
  (format t "~%Orientation: ~a" (body-orientation skeleton))
  (format t "~%CoM: ~a" (physics-frame-center-of-mass phys))
  (format t "~%|L|: ~a" (physics-frame-angular-momentum-mag phys))
  (format t "~%Stability: ~a" (physics-frame-stability-score phys))
  (format t "~%Recognized: ~a" recognized))


;; --- Notes for tomorrow ---
;; (what to explore next)
