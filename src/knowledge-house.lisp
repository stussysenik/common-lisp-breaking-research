(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; KNOWLEDGE-HOUSE — Dancer Profiles & Game Theory
;;; ------------------------------------------------
;;;
;;; "Every b-boy and b-girl builds a knowledge house — an accumulated
;;;  vocabulary of moves, transitions, counters, and battle instincts.
;;;  This is not just a repertoire; it's a fingerprint. A way of seeing
;;;  the cypher that is uniquely theirs."
;;;
;;; The Knowledge House model captures:
;;;   1. What a dancer KNOWS (move repertoire)
;;;   2. What a dancer PREFERS (signature moves, go-to counters)
;;;   3. How a dancer LEARNS (battle history, adaptations)
;;;   4. How a dancer PLAYS (game-theoretic strategy in rounds)
;;;
;;; Game Theory Extension:
;;;   A 2-round battle is a sequential game with imperfect information.
;;;   Round 1: establish presence, probe opponent
;;;   Round 2: exploit revealed information, dominate
;;;
;;;   We model this with:
;;;   - Move selection as mixed strategy
;;;   - Counter-matrix as payoff function
;;;   - Round learning as Bayesian updating
;;;
;;; BRACE Dataset Integration:
;;;   BRACE (Breakdancing Research and Analysis Competition Environment)
;;;   provides standardized battle data. This module defines the symbolic
;;;   representation for importing BRACE-formatted data into the Lisp engine.


;;; -- Dancer Profile / Knowledge House ------------

(defstruct (dancer-profile (:constructor make-dancer-profile%))
  "A breaking dancer's accumulated knowledge — their 'house'."
  id                ; unique keyword identifier
  name              ; human-readable name
  crew              ; crew affiliation
  nationality       ; keyword
  style-signature   ; list of keywords describing their style
  years-experience  ; float
  move-repertoire   ; hash: move-name -> proficiency (0-1)
  signature-moves   ; list of (move-name . frequency) that define them
  preferred-category ; which category they favor
  counter-preferences ; hash: opponent-category -> preferred-counter-category
  battle-history    ; list of battle-record structs
  current-rank      ; ELO-style ranking score
  peak-rank         ; best ranking achieved
  psychoacoustic-profile ; their music usage pattern
  power-move-count  ; how many distinct power moves they've landed
  freeze-count      ; how many distinct freezes they've executed
  total-battles     ; total battles fought
  total-rounds      ; total rounds danced
  win-rate          ; wins / total battles
  adaptability      ; 0-1: how much they change strategy between rounds
  creativity-score  ; 0-1: move variety / repetition ratio
  description)

(defun make-dancer-profile (id name &key
                                        (crew nil)
                                        (nationality :international)
                                        (style-signature '())
                                        (years-experience 0.0)
                                        (preferred-category :toprock)
                                        (current-rank 1500.0)
                                        (description ""))
  (make-dancer-profile%
   :id id
   :name name
   :crew crew
   :nationality nationality
   :style-signature style-signature
   :years-experience years-experience
   :move-repertoire (make-hash-table :test 'eq :size 64)
   :signature-moves '()
   :preferred-category preferred-category
   :counter-preferences (make-hash-table :test 'eq :size 8)
   :battle-history '()
   :current-rank current-rank
   :peak-rank current-rank
   :psychoacoustic-profile nil
   :power-move-count 0
   :freeze-count 0
   :total-battles 0
   :total-rounds 0
   :win-rate 0.0
   :adaptability 0.5
   :creativity-score 0.5
   :description description))

(defun add-move-to-repertoire (dancer move-name &key (proficiency 1.0))
  "Add a move to a dancer's knowledge house with proficiency."
  (setf (gethash move-name (dancer-profile-move-repertoire dancer))
        (clamp proficiency 0.0 1.0)))

(defun knows-move-p (dancer move-name)
  "Does DANCER know this move?"
  (let ((prof (gethash move-name (dancer-profile-move-repertoire dancer))))
    (and prof (> prof 0.0))))

(defun move-proficiency (dancer move-name)
  (gethash move-name (dancer-profile-move-repertoire dancer) 0.0))

(defun identify-signature-moves (dancer &key (min-frequency 3) (top-n 5))
  "Identify a dancer's signature moves from battle history.
   Signature moves are those used significantly more than average."
  (let* ((history (dancer-profile-battle-history dancer))
         (move-counts (make-hash-table :test 'eq))
         (total-moves 0))
    ;; Count move usage across all battles
    (dolist (battle history)
      (dolist (entry (battle-record-move-sequence battle))
        (let ((move (car entry)))
          (incf (gethash move move-counts 0))
          (incf total-moves))))
    ;; Find moves used significantly more than average
    (let* ((avg (if (zerop (hash-table-count move-counts))
                    0
                    (/ total-moves (hash-table-count move-counts))))
           (signatures
             (loop for move being the hash-keys of move-counts
                     using (hash-value count)
                   for freq = (/ count total-moves)
                   when (and (> count min-frequency)
                             (> freq (* avg 0.02)))
                     collect (cons move freq))))
      (setf (dancer-profile-signature-moves dancer)
            (subseq (sort signatures #'> :key #'cdr)
                    0 (min top-n (length signatures))))
      (dancer-profile-signature-moves dancer))))

(defun update-dancer-after-battle (dancer won-p battle-record)
  "Update a dancer's profile after a battle."
  (push battle-record (dancer-profile-battle-history dancer))
  (incf (dancer-profile-total-battles dancer))
  (incf (dancer-profile-total-rounds dancer)
        (length (battle-record-rounds battle-record)))

  ;; Update win rate
  (let ((wins (count-if (lambda (br)
                         (let ((id (dancer-profile-id dancer)))
                           (or (and (eq (battle-record-winner br) :a)
                                    (eq (battle-record-dancer-a br) id))
                               (and (eq (battle-record-winner br) :b)
                                    (eq (battle-record-dancer-b br) id)))))
                       (dancer-profile-battle-history dancer))))
    (setf (dancer-profile-win-rate dancer)
          (/ wins (dancer-profile-total-battles dancer))))

  ;; Update rank (ELO-style, simplified)
  (let* ((current (dancer-profile-current-rank dancer))
         (change (if won-p 32 -32))
         (new-rank (+ current change)))
    (setf (dancer-profile-current-rank dancer) new-rank)
    (when (> new-rank (dancer-profile-peak-rank dancer))
      (setf (dancer-profile-peak-rank dancer) new-rank)))

  ;; Update move counts
  (dolist (entry (battle-record-move-sequence battle-record))
    (let* ((move-name (car entry))
           (move (find-move move-name)))
      (when move
        (case (move-category move)
          (:power (incf (dancer-profile-power-move-count dancer)))
          (:freezes (incf (dancer-profile-freeze-count dancer)))))))

  ;; Update adaptability (how much strategy changes between rounds)
  (let ((rounds (battle-record-round-strategies battle-record)))
    (when (> (length rounds) 1)
      (let ((changes 0))
        (loop for (r1 r2) on (mapcar #'round-strategy-dominant-category rounds)
              while r2
              when (not (eq r1 r2))
                do (incf changes))
        (setf (dancer-profile-adaptability dancer)
              (clamp (/ changes (float (1- (length rounds)))) 0.0 1.0)))))

  ;; Update creativity (move variety)
  (let ((moves (mapcar #'car (battle-record-move-sequence battle-record)))
        (total (length (battle-record-move-sequence battle-record))))
    (when (> total 0)
      (let ((unique (length (remove-duplicates moves))))
        (setf (dancer-profile-creativity-score dancer)
              (/ unique (float total))))))

  dancer)


;;; -- Battle Record -------------------------------

(defstruct (battle-record (:constructor make-battle-record%))
  "Full record of a completed battle."
  id
  dancer-a
  dancer-b
  date
  event
  rounds             ; list of round-result structs
  winner             ; :a, :b, or :draw
  move-sequence      ; combined (move-name . timestamp) for both dancers
  round-strategies   ; list of round-strategy structs
  game-theory-model) ; post-hoc game theory analysis

(defstruct (round-result (:constructor make-round-result%))
  "Result of a single round in a battle."
  round-number
  dancer-a-moves   ; list of (move-name . timestamp)
  dancer-b-moves   ; list of (move-name . timestamp)
  a-ebps           ; list of EBP scores for dancer A
  b-ebps           ; list of EBP scores for dancer B
  a-kills          ; beat-kill events for A
  b-kills          ; beat-kill events for B
  a-score          ; composite TRIVIUM+EBP score
  b-score          ; composite TRIVIUM+EBP score
  winner           ; :a, :b, or :draw
  momentum-graph)  ; sequence of momentum values

(defstruct (round-strategy (:constructor make-round-strategy%))
  "The strategic profile of a single round."
  dancer
  round-number
  dominant-category     ; most-used category
  category-distribution ; hash: category -> count
  avg-ebp               ; average EBP achieved
  max-ebp               ; peak EBP in round
  response-type         ; dominant response type
  adaptation-from-previous ; how much strategy changed from previous round
  entropy)              ; unpredictability of move selection


;;; -- Game Theory: Round-Based Battle Analysis ----

(defstruct (battle-game (:constructor make-battle-game%))
  "Game-theoretic model of a 2-round breaking battle.

   Round 1: Simultaneous move (imperfect information)
     - Dancer A selects category c_a1
     - Dancer B selects category c_b1
     - Payoff = counter-matrix(c_a1, c_b1)

   Round 2: Sequential with observation
     - Both dancers observed Round 1 outcome
     - Dancer A selects c_a2 based on what they learned about B
     - Dancer B selects c_b2 based on what they learned about A
     - Payoff = counter-matrix(c_a2, c_b2)

   Total: sum of round payoffs"
  dancer-a-profile
  dancer-b-profile
  round-1-outcome    ; (a-payoff b-payoff)
  round-2-outcome    ; (a-payoff b-payoff)
  nash-equilibrium   ; computed mixed-strategy equilibrium
  dominance-analysis ; who had strategic advantage
  expected-value-a   ; overall expected payoff for A
  expected-value-b)  ; overall expected payoff for B

(defun compute-round-payoff (category-a category-b)
  "Compute the payoff for dancer A when A uses CATEGORY-A and B uses CATEGORY-B.
   Payoff = counter-score(A, B) — counter-score(B, A).
   Positive = A wins the exchange. Negative = B wins."
  (let ((a-vs-b (counter-score category-a category-b))
        (b-vs-a (counter-score category-b category-a)))
    (values (- a-vs-b b-vs-a)
            (- b-vs-a a-vs-b))))

(defun dominant-strategy (dancer-profile opponent-profile
                          &key (round 1) (previous-round-outcome nil))
  "Compute the dominant strategy for a dancer given what they know.
   Returns (category expected-payoff).

   Round 1: play to own strengths, probe opponent
   Round 2: exploit revealed opponent preferences"
  (declare (ignore opponent-profile))
  (let ((categories *foundations*)
        (preferred (dancer-profile-preferred-category dancer-profile)))
    (if (= round 1)
        ;; Round 1: default to preferred category with exploration
        (let* ((explore-prob 0.2)
               (best-payoff 0.0)
               (best-cat preferred))
          (dolist (cat categories)
            (let ((payoff (counter-score cat :toprock))) ; neutral opponent assumption
              (when (> payoff best-payoff)
                (setf best-payoff payoff
                      best-cat cat))))
          (values best-cat best-payoff))

        ;; Round 2: exploit Round 1 information
        (let* ((opp-cat (if previous-round-outcome
                            (round-strategy-dominant-category previous-round-outcome)
                            :toprock))
               (best-payoff 0.0)
               (best-cat preferred))
          (dolist (cat categories)
            (let ((payoff (counter-score cat opp-cat)))
              (when (> payoff best-payoff)
                (setf best-payoff payoff
                      best-cat cat))))
          (values best-cat best-payoff)))))

(defun compute-mixed-strategy-nash (payoff-matrix)
  "Compute mixed-strategy Nash equilibrium for a 4×4 category game.

   PAYOFF-MATRIX: 4×4 matrix of (a-payoff b-payoff) for each category pair.
   Returns (a-mixed-strategy b-mixed-strategy expected-payoffs).

   Simplified: uniform distribution when no pure equilibrium exists.
   Full Nash computation would require linear programming (future)."
  ;; For now, return a reasonable approximation:
  ;; Each dancer weighs categories by their average payoff
  (let* ((categories *foundations*)
         (n 4)
         (a-avg-payoffs (make-array 4 :initial-element 0.0))
         (b-avg-payoffs (make-array 4 :initial-element 0.0)))
    ;; Sum payoffs for each row/column
    (loop for i from 0 below 4
          for cat-a in categories
          do (loop for j from 0 below 4
                   for cat-b in categories
                   for payoff = (nth (+ (* i 4) j) payoff-matrix)
                   do (incf (aref a-avg-payoffs i) (car payoff))
                      (incf (aref b-avg-payoffs j) (cdr payoff))))
    ;; Normalize to probability distributions
    (let* ((a-sum (reduce #'+ (map 'list #'identity a-avg-payoffs)))
           (b-sum (reduce #'+ (map 'list #'identity b-avg-payoffs)))
           (a-strategy (if (zerop a-sum)
                           (make-list 4 :initial-element 0.25)
                           (map 'list (lambda (x) (/ x a-sum)) a-avg-payoffs)))
           (b-strategy (if (zerop b-sum)
                           (make-list 4 :initial-element 0.25)
                           (map 'list (lambda (x) (/ x b-sum)) b-avg-payoffs))))
      (values a-strategy b-strategy
              (/ (reduce #'+ (map 'list #'identity a-avg-payoffs)) 4.0)
              (/ (reduce #'+ (map 'list #'identity b-avg-payoffs)) 4.0)))))

(defun analyze-battle-game (profile-a profile-b
                            &key (round-1-a-cat nil) (round-1-b-cat nil)
                              (round-2-a-cat nil) (round-2-b-cat nil))
  "Full game-theoretic analysis of a 2-round battle.

   Returns a BATTLE-GAME struct with complete strategic analysis."
  (declare)
  (let* ((categories *foundations*)
         (n 4)
         ;; Build full payoff matrix
         (payoff-matrix
           (loop for i from 0 below n
                 for cat-a in categories
                 append (loop for j from 0 below n
                              for cat-b in categories
                              collect (multiple-value-list
                                       (compute-round-payoff cat-a cat-b)))))

         ;; Round 1 payoffs
         (r1-payoff (if (and round-1-a-cat round-1-b-cat)
                        (multiple-value-list (compute-round-payoff round-1-a-cat round-1-b-cat))
                        '(0.0 0.0)))
         ;; Round 2 payoffs
         (r2-payoff (if (and round-2-a-cat round-2-b-cat)
                        (multiple-value-list (compute-round-payoff round-2-a-cat round-2-b-cat))
                        '(0.0 0.0)))

         ;; Nash equilibrium
         (nash (multiple-value-list (compute-mixed-strategy-nash payoff-matrix)))

         ;; Expected values
         (ev-a (+ (first r1-payoff) (first r2-payoff)))
         (ev-b (+ (second r1-payoff) (second r2-payoff)))

         ;; Dominance analysis
         (dominance (cond
                      ((> ev-a 0.5) :a-dominant)
                      ((< ev-b -0.5) :b-dominant)
                      ((and (> ev-a 0.2) (< ev-b -0.2)) :a-advantage)
                      ((and (< ev-a -0.2) (> ev-b 0.2)) :b-advantage)
                      (t :balanced))))

    (make-battle-game%
     :dancer-a-profile profile-a
     :dancer-b-profile profile-b
     :round-1-outcome r1-payoff
     :round-2-outcome r2-payoff
     :nash-equilibrium (list (first nash) (second nash))
     :dominance-analysis dominance
     :expected-value-a ev-a
     :expected-value-b ev-b)))


;;; -- BRACE Dataset Integration -------------------

;; BRACE = Breakdancing Research and Analysis Competition Environment
;; Standard format for breaking battle data exchange.
;; This module defines the Lisp representation and import paths.

(defstruct (brace-battle (:constructor make-brace-battle%))
  "A battle in BRACE dataset format."
  battle-id
  video-file
  audio-file
  skeleton-data-file    ; path to 3D skeleton sequence
  beat-grid-data-file   ; path to beat grid JSON
  frequency-data-file   ; path to per-frame frequency analysis
  dancer-a              ; BRACE dancer struct
  dancer-b              ; BRACE dancer struct
  rounds                ; list of BRACE round structs
  judges-scores         ; list of judge scorecards
  metadata)             ; alist of extra info

(defstruct (brace-dancer (:constructor make-brace-dancer%))
  "A dancer in the BRACE dataset."
  id
  name
  crew
  country
  stance)  ; :orthodox or :southpaw (dominant rotation direction)

(defstruct (brace-round (:constructor make-brace-round%))
  "A round in a BRACE-recorded battle."
  round-number
  start-timestamp
  end-timestamp
  dancer-a-moves    ; labeled move intervals
  dancer-b-moves    ; labeled move intervals
  skeleton-frames-a ; sequence of skeleton-frame structs for A
  skeleton-frames-b ; sequence of skeleton-frame structs for B
  physics-frames-a  ; computed physics-frame sequence for A
  physics-frames-b  ; computed physics-frame sequence for B
  trivium-score-a
  trivium-score-b
  judge-scores)



;;; -- Global Dancer Registry ----------------------

(defparameter *dancer-registry* (make-hash-table :test 'eq :size 256)
  "Global registry of all known dancer profiles.")

(defun register-dancer (profile)
  (setf (gethash (dancer-profile-id profile) *dancer-registry*) profile))

(defun find-dancer (id)
  (gethash id *dancer-registry*))

(defun list-dancers (&key (category nil) (min-rank 0.0))
  (let ((dancers '()))
    (maphash (lambda (id profile)
               (declare (ignore id))
               (when (and (or (not category)
                              (eq category (dancer-profile-preferred-category profile)))
                          (>= (dancer-profile-current-rank profile) min-rank))
                 (push profile dancers)))
             *dancer-registry*)
    (sort dancers #'> :key #'dancer-profile-current-rank)))


(defun import-brace-battle (brace-data)
  "Import a BRACE-format battle into the breakdance-core system.
   BRACE-DATA is a plist with BRACE standard keys.

   This is the bridge between the Python signal pipeline and
   the Lisp reasoning engine. Skeleton data comes in as S-expressions,
   gets converted to physics frames, then fed into move recognition,
   EBP computation, and battle analysis."
  (destructuring-bind (&key battle-id video audio skeletons beats frequencies
                            dancer-a dancer-b rounds judges &allow-other-keys)
      brace-data
    (declare (ignore video audio))

    ;; Create dancer profiles if new
    (let* ((profile-a (or (gethash (getf dancer-a :id) *dancer-registry*)
                          (let ((p (make-dancer-profile
                                     (getf dancer-a :id)
                                     (getf dancer-a :name)
                                     :crew (getf dancer-a :crew)
                                     :nationality (getf dancer-a :country))))
                            (register-dancer p)
                            p)))
           (profile-b (or (gethash (getf dancer-b :id) *dancer-registry*)
                          (let ((p (make-dancer-profile
                                     (getf dancer-b :id)
                                     (getf dancer-b :name)
                                     :crew (getf dancer-b :crew)
                                     :nationality (getf dancer-b :country))))
                            (register-dancer p)
                            p)))

           ;; Parse beat grid (from JSON/plist)
           (beat-grid (when beats
                        (make-beat-grid
                         (getf beats :bpm)
                         (loop for b in (getf beats :beats)
                               collect (make-beat (getf b :timestamp)
                                                  (getf b :strength)
                                                  (getf b :position)
                                                  (getf b :bar))))))

           ;; Build physics frames from skeleton sequences
           (all-a-physics '())
           (all-b-physics '())
           (all-a-moves '())
           (all-b-moves '())
           (all-kill-events '()))

      ;; Process rounds
      (dolist (round rounds)
        (let* ((rnum (getf round :round-number))
               (a-frames (getf round :skeleton-frames-a))
               (b-frames (getf round :skeleton-frames-b))
               (prev-phys-a nil)
               (prev-phys-b nil)
               (a-round-physics '())
               (b-round-physics '())
               (a-round-moves '())
               (b-round-moves '()))

          ;; Convert skeleton frames to physics frames
          (dolist (sf a-frames)
            (let* ((joint-alist (getf sf :joints))
                   (ts (getf sf :timestamp))
                   (fn (getf sf :frame-number))
                   (skeleton (make-skeleton joint-alist
                                            :timestamp ts
                                            :frame-number fn))
                   (phys (compute-physics-frame skeleton
                                                :previous-physics prev-phys-a))
                   (move (move-recognize phys :min-confidence 0.2)))
              (push phys a-round-physics)
              (when move
                (push (cons (move-name move) ts) a-round-moves))
              (setf prev-phys-a phys)))

          (dolist (sf b-frames)
            (let* ((joint-alist (getf sf :joints))
                   (ts (getf sf :timestamp))
                   (fn (getf sf :frame-number))
                   (skeleton (make-skeleton joint-alist
                                            :timestamp ts
                                            :frame-number fn))
                   (phys (compute-physics-frame skeleton
                                                :previous-physics prev-phys-b))
                   (move (move-recognize phys :min-confidence 0.2)))
              (push phys b-round-physics)
              (when move
                (push (cons (move-name move) ts) b-round-moves))
              (setf prev-phys-b phys)))

          ;; Reverse (we were pushing to front)
          (setf a-round-physics (nreverse a-round-physics)
                b-round-physics (nreverse b-round-physics)
                a-round-moves (nreverse a-round-moves)
                b-round-moves (nreverse b-round-moves))

          ;; Detect kill-the-beat events
          (when beat-grid
            (dolist (phys a-round-physics)
              (when (and beat-grid (getf round :frequency-frames))
                (let ((ff (find-if (lambda (f)
                                     (< (abs (- (frequency-frame-timestamp f)
                                                (physics-frame-timestamp phys)))
                                        0.05))
                                   (getf round :frequency-frames))))
                  (when ff
                    (let ((moves (remove-if-not
                                   (lambda (m)
                                     (< (abs (- (cdr m) (physics-frame-timestamp phys))) 0.05))
                                   a-round-moves)))
                      (when moves
                        (let ((move (find-move (caar moves))))
                          (when move
                            (let ((kill (detect-beat-kill phys ff move beat-grid)))
                              (when kill
                                (push (list :a kill) all-kill-events)))))))))))

          ;; Compute EBP for each recognized move
          (let* ((a-ebps
                  (loop for (move-name . ts) in a-round-moves
                        for phys = (find ts a-round-physics
                                        :key #'physics-frame-timestamp
                                        :test (lambda (a b)
                                                (< (abs (- a b)) 0.05)))
                        for move = (find-move move-name)
                        when (and phys move)
                          collect (compute-ebp phys move))))
                (b-ebps
                  (loop for (move-name . ts) in b-round-moves
                        for phys = (find ts b-round-physics
                                        :key #'physics-frame-timestamp
                                        :test (lambda (a b)
                                                (< (abs (- a b)) 0.05)))
                        for move = (find-move move-name)
                        when (and phys move)
                          collect (compute-ebp phys move))))

            ;; Accumulate
            (setf all-a-physics (append all-a-physics a-round-physics)
                  all-b-physics (append all-b-physics b-round-physics)
                  all-a-moves (append all-a-moves a-round-moves)
                  all-b-moves (append all-b-moves b-round-moves))

            ;; Update dancer profiles with round data
            (let* ((a-avg-score (if a-ebps
                                  (/ (reduce #'+ a-ebps :key #'expected-burn-probability)
                                     (length a-ebps))
                                  0.0))
                  (b-avg-score (if b-ebps
                                  (/ (reduce #'+ b-ebps :key #'expected-burn-probability)
                                     (length b-ebps))
                                  0.0)))
              ;; TODO: store round results for battle record
              (declare (ignore a-avg-score b-avg-score))))))

      ;; Return the enriched data
      (values
       (make-brace-battle%
        :battle-id battle-id
        :video-file nil
        :audio-file nil
        :skeleton-data-file skeletons
        :beat-grid-data-file beats
        :frequency-data-file frequencies
        :dancer-a (make-brace-dancer%
                    :id (getf dancer-a :id)
                    :name (getf dancer-a :name)
                    :crew (getf dancer-a :crew)
                    :country (getf dancer-a :country)
                    :stance (or (getf dancer-a :stance) :orthodox))
        :dancer-b (make-brace-dancer%
                    :id (getf dancer-b :id)
                    :name (getf dancer-b :name)
                    :crew (getf dancer-b :crew)
                    :country (getf dancer-b :country)
                    :stance (or (getf dancer-b :stance) :orthodox))
        :rounds rounds
        :judges-scores judges
        :metadata (list :total-moves-a (length all-a-moves)
                        :total-moves-b (length all-b-moves)
                        :kill-events all-kill-events))
       profile-a
       profile-b))))


;;; -- Head-to-Head Analysis -----------------------

(defun head-to-head-record (dancer-a-id dancer-b-id)
  "Get the battle history between two specific dancers."
  (let ((profile-a (find-dancer dancer-a-id)))
    (when profile-a
      (remove-if-not (lambda (battle)
                       (eq (battle-record-dancer-b battle) dancer-b-id))
                     (dancer-profile-battle-history profile-a)))))

(defun predict-battle-outcome (profile-a profile-b)
  "Predict the outcome of a battle between two dancers.
   Uses ELO-style ranking + game-theoretic advantage.
   Returns (probability-a-wins reason)."
  (let* ((rank-a (dancer-profile-current-rank profile-a))
         (rank-b (dancer-profile-current-rank profile-b))
         (elo-diff (- rank-a rank-b))
         (elo-prob (/ 1.0 (+ 1.0 (expt 10.0 (/ (- elo-diff) 400.0)))))

         ;; Game theory advantage
         (pref-a (dancer-profile-preferred-category profile-a))
         (pref-b (dancer-profile-preferred-category profile-b))
         (game-adv (counter-score pref-a pref-b))
         (game-prob (/ game-adv (+ game-adv (counter-score pref-b pref-a))))

         ;; Style clash factor
         (style-adv (if (eq (dancer-profile-preferred-category profile-a) :freezes)
                        (if (eq (dancer-profile-preferred-category profile-b) :power)
                            1.2 1.0)
                        1.0))

         ;; Composite prediction
         (composite (+ (* elo-prob 0.5)
                      (* game-prob 0.3)
                      (* style-adv 0.2)))
         (probability (clamp composite 0.0 1.0))

         (reason (cond
                   ((> elo-diff 100) "Significant ranking advantage")
                   ((> game-adv 1.3) "Strong strategic counter")
                   ((> style-adv 1.1) "Style matchup advantage")
                   ((< elo-diff -100) "Opponent has ranking advantage")
                   (t "Close matchup — comes down to execution"))))

    (values probability reason)))


;;; -- Initialization ------------------------------

(defun init-knowledge-house ()
  (values
   (hash-table-count *dancer-registry*)
   (list-dancers)
   'ready))
