(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; GRAMMAR -- The Language of Flow
;;; ------------------------------------------------
;;;
;;; Breaking is a grammatical language:
;;;   Moves are nodes. Transitions are edges. Rounds are paths.
;;;
;;; "Flow is not a feeling; it is the conservation of momentum
;;;  through a sequence of logical transitions."
;;;
;;; The transition graph maps which moves can follow which,
;;; the energy cost of each transition, and the valid
;;; structural patterns of a round (toprock -> drop -> power -> freeze).
;;;
;;; Morphic Density = moves / second.
;;; Golden Path = sequence minimizing energy bleed while maximizing complexity.


;;; -- Transition Graph ----------------------------

(defparameter *transition-types*
  '(:continuous
    :modulation
    :drop
    :explosive
    :recovery
    :thread)
  "Types of transitions between breaking moves.")

(defstruct (transition (:constructor make-transition%)
                       (:predicate transition-p))
  "A directed edge in the move transition graph."
  from
  to
  type
  energy-bleed
  min-duration
  difficulty)

(defun make-transition (from to type &key
                                      (energy-bleed 0.0)
                                      (min-duration 0.0)
                                      (difficulty 0.0))
  (check-type type keyword)
  (assert (member type *transition-types*) (type)
          "Type must be one of *transition-types*")
  (make-transition% :from from
                    :to to
                    :type type
                    :energy-bleed energy-bleed
                    :min-duration min-duration
                    :difficulty difficulty))

(defparameter *transition-graph* (make-hash-table :test 'eq :size 256)
  "The move transition graph.")

(defun add-transition (transition)
  (let* ((from (transition-from transition))
         (existing (gethash from *transition-graph*)))
    (pushnew (cons (transition-to transition) transition)
             existing
             :key #'car
             :test #'eq)
    (setf (gethash from *transition-graph*) existing)))

(defun can-transition-p (from to)
  "Is it valid to transition from FROM to TO?"
  (let ((edges (gethash from *transition-graph*)))
    (when edges
      (find to edges :key #'car :test #'eq))))

(defun transitions-from (from)
  (gethash from *transition-graph*))

(defun transition-between (from to)
  (let ((edges (gethash from *transition-graph*)))
    (when edges
      (cdr (assoc to edges :test #'eq)))))

(defun transition-cost (from to)
  (let ((tr (transition-between from to)))
    (if tr (transition-energy-bleed tr) 1.0)))

(defun transition-difficulty-score (from to)
  (let ((tr (transition-between from to)))
    (if tr (transition-difficulty tr) 0.0)))

(defun transition-efficiency (from to)
  (- 1.0 (transition-cost from to)))


;;; -- Canonical Transition Rules ------------------

(defun init-transition-graph ()
  "Populate *transition-graph* with known valid breaking transitions."
  (clrhash *transition-graph*)

  (let ((toprock-moves '(:indian-step :salsa-step :two-step))
        (footwork-moves '(:six-step :three-step :cc))
        (power-moves '(:windmill :flare :air-flare :headspin :turtle
                       :halo :jack-hammer :ufo :zulu-spin))
        (freeze-moves '(:baby-freeze :handstand :hollowback :chair-freeze
                        :air-baby :elbow-freeze :pike)))

    ;; Internal transitions
    (flet ((add-all (moves type bleed duration difficulty)
             (loop for from in moves do
               (loop for to in moves
                     unless (eq from to)
                     do (add-transition
                         (make-transition from to type
                                          :energy-bleed bleed
                                          :min-duration duration
                                          :difficulty difficulty))))))
      (add-all toprock-moves :continuous 0.05 0.5 0.1)
      (add-all footwork-moves :continuous 0.08 0.3 0.15)
      (add-all power-moves :continuous 0.15 0.2 0.4))

    ;; Cross-category transitions
    (flet ((add-cross (from-moves to-moves type bleed duration difficulty)
             (loop for from in from-moves do
               (loop for to in to-moves
                     do (add-transition
                         (make-transition from to type
                                          :energy-bleed bleed
                                          :min-duration duration
                                          :difficulty difficulty))))))

      ;; Toprock -> Footwork (Drop)
      (add-cross toprock-moves footwork-moves :drop 0.1 0.5 0.15)
      ;; Toprock -> Power (Explosive)
      (add-cross toprock-moves power-moves :explosive 0.3 0.4 0.6)
      ;; Toprock -> Freeze (Modulation)
      (add-cross toprock-moves freeze-moves :modulation 0.15 0.6 0.25)
      ;; Footwork -> Power (Explosive)
      (add-cross footwork-moves power-moves :explosive 0.25 0.3 0.5)
      ;; Footwork -> Freeze (Recovery)
      (add-cross footwork-moves freeze-moves :recovery 0.08 0.4 0.2)
      ;; Footwork -> Toprock (Recovery)
      (add-cross footwork-moves toprock-moves :recovery 0.12 0.5 0.25)
      ;; Power -> Freeze (Recovery)
      (add-cross power-moves freeze-moves :recovery 0.35 0.4 0.6)
      ;; Power -> Footwork (Thread)
      (add-cross power-moves footwork-moves :thread 0.3 0.3 0.55)
      ;; Freeze -> Toprock (Recovery)
      (add-cross freeze-moves toprock-moves :recovery 0.15 0.6 0.3)
      ;; Freeze -> Footwork (Modulation)
      (add-cross freeze-moves footwork-moves :modulation 0.12 0.4 0.3)
      ;; Freeze -> Power (Explosive - rare)
      (add-cross freeze-moves power-moves :explosive 0.4 0.3 0.8))

    (values (hash-table-count *transition-graph*) 'ready)))


;;; -- Morphic Density -----------------------------

(defun morphic-density (move-sequence start-time end-time)
  "Moves per second in a sequence."
  (let ((n (length move-sequence)))
    (if (<= n 1)
        0.0
        (/ n (- end-time start-time)))))

(defun compute-morphic-density (move-sequence)
  "Moves per second over the entire sequence."
  (when move-sequence
    (let* ((start-ts (cdr (first move-sequence)))
           (end-ts (cdr (car (last move-sequence))))
           (duration (- end-ts start-ts)))
      (if (zerop duration)
          0.0
          (/ (length move-sequence) duration)))))


;;; -- Path Validation -----------------------------

(defun valid-path-p (move-sequence)
  "Check if a sequence of moves follows valid grammar rules."
  (loop for (from to) on move-sequence
        while to
        always (can-transition-p from to)))

(defun path-energy-bleed (move-sequence)
  "Total energy bleed over a sequence of transitions."
  (loop for (from to) on move-sequence
        while to
        sum (transition-cost from to)))

(defun path-complexity (move-sequence)
  "Sum of transition difficulties across the path."
  (loop for (from to) on move-sequence
        while to
        sum (transition-difficulty-score from to)))

(defun path-flow-score (move-sequence)
  "Composite flow score (0.0 - 1.0)."
  (when move-sequence
    (let ((bleed (path-energy-bleed move-sequence))
          (complexity (path-complexity move-sequence))
          (n (1- (length move-sequence))))
      (if (zerop n)
          1.0
          (let ((avg-bleed (/ bleed n))
                (avg-complexity (/ complexity n)))
            (+ (* 0.5 (- 1.0 (min avg-bleed 1.0)))
               (* 0.5 avg-complexity)))))))


;;; -- Golden Path ---------------------------------

(defun golden-path (from to &key (max-depth 5))
  "Find the optimal path (lowest energy bleed) from FROM to TO."
  (labels ((dfs (current path cost depth)
             (when (> depth max-depth)
               (return-from dfs (values nil most-positive-single-float)))
             (cond
               ((eq current to)
                (values (reverse (cons to path)) cost))
               (t
                (let ((edges (transitions-from current))
                      (best-path nil)
                      (best-cost most-positive-single-float))
                  (dolist (edge edges)
                    (let ((next (car edge))
                          (trans-cost (transition-energy-bleed (cdr edge))))
                      (unless (member next path :test #'eq)
                        (multiple-value-bind (found-path found-cost)
                            (dfs next (cons current path) (+ cost trans-cost) (1+ depth))
                          (when (and found-path (< found-cost best-cost))
                            (setf best-path found-path
                                  best-cost found-cost))))))
                  (values best-path best-cost))))))
    (when (can-transition-p from to)
      (return-from golden-path (values (list from to) (transition-cost from to))))
    (dfs from '() 0.0 0)))


;;; -- Transition Mid-Score ------------------------

(defun transition-mid-score (from to physics-at-transition)
  "How well did the actual transition execution match expected?"
  (let* ((trans (transition-between from to))
         (expected-bleed (if trans (transition-energy-bleed trans) 1.0))
         (actual-bleed (or (physics-frame-energy-bleed physics-at-transition) 0.0))
         (deviation (abs (- actual-bleed expected-bleed))))
    (max 0.0 (- 1.0 deviation))))


;;; -- Initialization ------------------------------

(defun init-grammar ()
  (init-transition-graph))
