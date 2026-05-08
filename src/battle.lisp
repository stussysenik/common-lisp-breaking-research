(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; BATTLE -- The Strategic Layer
;;; ------------------------------------------------
;;;
;;; Breaking battles are not just sequences of moves -- they are
;;; strategic exchanges. A dancer "counters" their opponent's state.
;;;
;;; "Winning is about countering entropy. If the opponent is in a
;;;  state of high-entropy (Power), you counter with zero-velocity
;;;  stability (Freeze) to 'kill' their momentum."
;;;
;;; From the notebook:
;;;   Battle Matrix (Counter Matrix):
;;;            Toprock  Footwork  Power  Freeze
;;;   Toprock    1.0      1.0      0.8    1.2
;;;   Footwork   1.0      1.0      1.2    0.8
;;;   Power      1.2      0.8      1.0    0.5
;;;   Freeze     0.8      1.2      1.5    1.0
;;;
;;; TRIVIUM Scoring:
;;;   All six body layers synchronized with music.
;;;   Hips drive on beat, core transfers cleanly,
;;;   foundation holds solid, expression adds flavor = 100 TRIVIUM score.


;;; -- Counter Matrix ------------------------------

(defparameter *counter-matrix-weights*
  '((:toprock  . ((:toprock  . 1.0) (:downrock . 1.0) (:power . 0.8) (:freezes . 1.2)))
    (:downrock . ((:toprock  . 1.0) (:downrock . 1.0) (:power . 1.2) (:freezes . 0.8)))
    (:power    . ((:toprock  . 1.2) (:downrock . 0.8) (:power . 1.0) (:freezes . 0.5)))
    (:freezes  . ((:toprock  . 0.8) (:downrock . 1.2) (:power . 1.5) (:freezes . 1.0))))
  "Strategic counter matrix weights.
   Value > 1.0 = row category counters column category.
   Value < 1.0 = row category is weak against column category.
   From the Colab notebook: Pillar 4 -- Strategic Layer.")

(defun counter-score (my-move-category opponent-move-category)
  "How well does a move of MY-MOVE-CATEGORY counter OPPONENT-MOVE-CATEGORY?
   Result > 1.0 means MY move has strategic advantage."
  (let ((row (assoc my-move-category *counter-matrix-weights*)))
    (when row
      (or (cdr (assoc opponent-move-category (cdr row))) 1.0))))

(defun recommend-counter (opponent-move-category)
  "Given the opponent's current move category, which category
   gives the strongest counter? Returns (category score)."
  (let ((best-category nil)
        (best-score 0.0))
    (loop for (cat . entries) in *counter-matrix-weights*
          for score = (cdr (assoc opponent-move-category entries))
          when (> score best-score)
            do (setf best-category cat
                     best-score score))
    (values best-category best-score)))

(defun entropy-kill-p (my-category opponent-category)
  "Am I performing an 'entropy kill'? (Freeze countering Power).
   Classic breaking strategy: killing opponent's momentum with stasis."
  (and (eq my-category :freezes)
       (eq opponent-category :power)))

(defun momentum-shift (my-category opponent-category)
  "Direction of momentum shift. Positive = I'm gaining advantage.
   Based on counter matrix."
  (let ((my-score (counter-score my-category opponent-category))
        (their-score (counter-score opponent-category my-category)))
    (- my-score their-score)))


;;; -- Battle State --------------------------------

(defstruct (battle-state (:constructor make-battle-state%))
  "The current state of a breaking battle between two dancers."
  round-number
  dancer-a               ; keyword -- dancer identifier
  dancer-b               ; keyword -- dancer identifier
  a-current-move         ; current recognized move for dancer A
  b-current-move         ; current recognized move for dancer B
  a-move-sequence        ; list of (move . timestamp) for dancer A
  b-move-sequence        ; list of (move . timestamp) for dancer B
  a-physics-frame        ; most recent physics frame for A
  b-physics-frame        ; most recent physics frame for B
  a-score                ; cumulative score for A
  b-score                ; cumulative score for B
  momentum               ; > 0 = A has momentum, < 0 = B has momentum
  exchange-count         ; number of back-and-forth exchanges
  timestamp)             ; current time in battle

(defun make-battle-state (dancer-a dancer-b &key (round-number 1))
  (make-battle-state% :round-number round-number
                      :dancer-a dancer-a
                      :dancer-b dancer-b
                      :a-move-sequence '()
                      :b-move-sequence '()
                      :a-score 0.0
                      :b-score 0.0
                      :momentum 0.0
                      :exchange-count 0
                      :timestamp 0.0))


;;; -- TRIVIUM Scoring -----------------------------

(defparameter *trivium-weights*
  '((:technique    . 0.40)   ; 40% -- physics-based execution quality
    (:stability    . 0.30)   ; 30% -- control and balance
    (:efficiency   . 0.30))  ; 30% -- energy conservation
  "TRIVIUM component weights. From notebook:
   Tech Score = 40% Momentum, 30% Stability, 30% Efficiency.")

(defun trivium-component (physics-frame component)
  "Compute one component of the TRIVIUM score from a physics frame."
  (ecase component
    (:technique
     ;; Technique = angular momentum magnitude normalized to [0,1]
     ;; Higher momentum = better technique in breaking context
     (let ((l (physics-frame-angular-momentum-mag physics-frame)))
       (min 1.0 (/ l 600.0))))    ; 600 kg*m^2/s ≈ max reasonable L
    (:stability
     ;; Stability = direct stability score (already 0-1)
     (physics-frame-stability-score physics-frame))
    (:efficiency
     ;; Efficiency = 1 - (energy bleed / total energy)
     (let ((bleed (or (physics-frame-energy-bleed physics-frame) 0.0))
           (total (physics-frame-total-energy physics-frame)))
       (if (zerop total)
           1.0
           (max 0.0 (- 1.0 (/ (abs bleed) total))))))))

(defun tech-score (physics-frame)
  "Compute the technical score for a physics frame.
   Weighted combination of TRIVIUM components."
  (+ (* (trivium-component physics-frame :technique)  0.40)
     (* (trivium-component physics-frame :stability)  0.30)
     (* (trivium-component physics-frame :efficiency) 0.30)))

(defun style-score (move-sequence &key (opponent-sequence '()))
  "Style score based on variety, creativity, and contrast with opponent.
   Variety = entropy of move category distribution.
   Contrast = how much your categories differ from opponent's."
  (let ((cats (mapcar (lambda (m) (move-category (find-move (car m))))
                       move-sequence))
        (opp-cats (mapcar (lambda (m) (move-category (find-move (car m))))
                          opponent-sequence)))
    ;; Category variety: how many distinct categories used
    (let* ((unique (length (remove-duplicates cats)))
           (max-cats (length *foundations*))
           (variety (/ unique (float max-cats))))
      ;; Contrast with opponent: entropy of counter positions
      (let ((contrast 0.5))  ; base: neutral
        (when (and cats opp-cats)
          (let ((my-last (first (last cats)))
                (opp-last (first (last opp-cats))))
            (setf contrast (/ (counter-score my-last opp-last) 2.0))))
        (+ (* 0.6 variety) (* 0.4 (min contrast 1.0)))))))

(defun complexity-score (move-sequence)
  "Complexity based on move difficulties and transition difficulties."
  (when move-sequence
    (let ((move-avg (loop for (move . _) in move-sequence
                          for m = (find-move move)
                          when m
                            sum (move-difficulty m) into total
                            and count t into n
                          finally (return (if (zerop n) 0.0 (/ total n)))))
          (trans-avg (path-complexity
                       (mapcar #'car move-sequence))))
      (let* ((n (max 1 (1- (length move-sequence))))
             (norm-trans (/ trans-avg n)))
        (+ (* 0.5 move-avg) (* 0.5 norm-trans))))))

(defun battle-score (battle-state &key (music-sync 0.5))
  "Overall battle score considering: technique + style + musicality + complexity.
   Returns (a-score b-score)."
  (let* ((a-tech (if (battle-state-a-physics-frame battle-state)
                     (tech-score (battle-state-a-physics-frame battle-state))
                     0.0))
         (b-tech (if (battle-state-b-physics-frame battle-state)
                     (tech-score (battle-state-b-physics-frame battle-state))
                     0.0))
         (a-style (style-score (battle-state-a-move-sequence battle-state)
                               :opponent-sequence (battle-state-b-move-sequence battle-state)))
         (b-style (style-score (battle-state-b-move-sequence battle-state)
                               :opponent-sequence (battle-state-a-move-sequence battle-state)))
         (a-complex (complexity-score (battle-state-a-move-sequence battle-state)))
         (b-complex (complexity-score (battle-state-b-move-sequence battle-state))))
    ;; Weighted composite:
    ;; Technique 35%, Style 20%, Complexity 20%, Musicality 15%, Strategy 10%
    (let ((strategy-a (if (and (battle-state-a-current-move battle-state)
                               (battle-state-b-current-move battle-state))
                          (counter-score
                           (move-category (battle-state-a-current-move battle-state))
                           (move-category (battle-state-b-current-move battle-state)))
                          0.5))
          (strategy-b (if (and (battle-state-a-current-move battle-state)
                               (battle-state-b-current-move battle-state))
                          (counter-score
                           (move-category (battle-state-b-current-move battle-state))
                           (move-category (battle-state-a-current-move battle-state)))
                          0.5)))
      (values
       (+ (* a-tech 0.35) (* a-style 0.20) (* a-complex 0.20)
          (* music-sync 0.15) (* (min strategy-a 1.0) 0.10))
       (+ (* b-tech 0.35) (* b-style 0.20) (* b-complex 0.20)
          (* music-sync 0.15) (* (min strategy-b 1.0) 0.10))))))

(defun round-outcome (battle-state)
  "Who won this round? Returns :A, :B, or :DRAW."
  (multiple-value-bind (a b) (battle-score battle-state)
    (let ((diff (- a b)))
      (cond
        ((> diff 0.05) :a)
        ((< diff -0.05) :b)
        (t :draw)))))


;;; -- Initialization ------------------------------

(defun init-battle ()
  (values
   (length *counter-matrix-weights*)
   (length *trivium-weights*)
   'ready))
