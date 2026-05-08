(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; RHYTHM -- Musicality & Phase Sync
;;; ------------------------------------------------
;;;
;;; "Breaking is not just movement -- it is movement married to music."
;;;
;;; The rhythm layer evaluates how well a dancer's motion aligns
;;; with the musical beat, phrase structure, and dynamics.
;;;
;;; From the notebook:
;;;   "During the powermove section, how many of the dancer's movements
;;;    aligned with the beat? Build a rhythm heatmap as an Insight Engine."
;;;
;;; Key concepts:
;;;   - Beat grid: timestamped beat positions
;;;   - Phase sync: temporal offset between movement peaks and beats
;;;   - Beat alignment: per-frame match quality
;;;   - Rhythm heatmap: density of hit-vs-miss beat alignments
;;;   - Musical phrase: 8-bar / 16-bar structural unit


;;; -- Beat Representation -------------------------

(defstruct (beat (:constructor make-beat%)
                 (:predicate beat-p))
  "A single musical beat."
  timestamp  ; seconds from start
  strength   ; 0.0-1.0 (downbeat=1.0, off-beat=0.5, etc.)
  position   ; position in bar: 1, 2, 3, 4
  bar)       ; bar number

(defun make-beat (timestamp strength position bar)
  (make-beat% :timestamp timestamp
              :strength strength
              :position position
              :bar bar))

(defstruct (beat-grid (:constructor make-beat-grid%)
                      (:predicate beat-grid-p))
  "A musical beat grid extracted from audio."
  bpm      ; beats per minute
  beats    ; list of beat structs
  time-signature) ; e.g., '(4 4)

(defun make-beat-grid (bpm beats &key (time-signature '(4 4)))
  (make-beat-grid% :bpm bpm :beats beats :time-signature time-signature))


;;; -- Beat Detection (Symbolic, not signal-processing) --

(defun detect-beats (bpm duration-seconds &key (start-time 0.0) (start-bar 1))
  "Generate a symbolic beat grid from BPM and DURATION.
   This is the symbolic representation -- actual audio beat detection
   happens in Python (librosa, madmom, etc.) and feeds results here."
  (let* ((beat-interval (/ 60.0 bpm))
         (n-beats (floor (/ duration-seconds beat-interval)))
         (beats (loop for i from 0 below n-beats
                      for ts = (+ start-time (* i beat-interval))
                      for position = (1+ (mod i 4))
                      for bar = (+ start-bar (floor i 4))
                      for strength = (if (= position 1) 1.0
                                        (if (= position 3) 0.7 0.5))
                      collect (make-beat ts strength position bar))))
    (make-beat-grid bpm beats)))


;;; -- Phase Sync ----------------------------------

(defun nearest-beat (timestamp beat-grid)
  "Find the nearest beat in BEAT-GRID to TIMESTAMP."
  (let ((beats (beat-grid-beats beat-grid)))
    (when beats
      (reduce (lambda (a b)
                (if (< (abs (- timestamp (beat-timestamp a)))
                       (abs (- timestamp (beat-timestamp b))))
                    a b))
              beats))))

(defun phase-offset (timestamp beat-grid)
  "How far (in seconds) is TIMESTAMP from the nearest beat?
   Positive = after beat, Negative = before beat."
  (let ((beat (nearest-beat timestamp beat-grid)))
    (when beat
      (- timestamp (beat-timestamp beat)))))

(defun on-beat-p (timestamp beat-grid &key (tolerance 0.08))
  "Is TIMESTAMP aligned with a beat within tolerance (seconds)?"
  (let ((offset (phase-offset timestamp beat-grid)))
    (when offset
      (< (abs offset) tolerance))))

(defun beat-alignment-score (timestamps beat-grid)
  "What fraction of TIMESTAMPS land on a beat?
   Returns 0.0 (none aligned) to 1.0 (all aligned)."
  (let ((n (length timestamps)))
    (if (zerop n)
        0.0
        (/ (count-if (lambda (ts) (on-beat-p ts beat-grid)) timestamps)
           (float n)))))

(defun compute-phase-sync (move-peak-timestamps beat-grid)
  "Average phase offset (seconds) of movement peaks from beats.
   Positive = dancer is late. Negative = dancer anticipates beat.
   Also returns consistency (std deviation of offsets)."
  (let ((offsets (loop for ts in move-peak-timestamps
                       for offset = (phase-offset ts beat-grid)
                       when offset
                         collect offset)))
    (if offsets
        (let* ((n (length offsets))
               (mean (/ (reduce #'+ offsets) n))
               (variance (/ (reduce #'+ (mapcar (lambda (o) (expt (- o mean) 2)) offsets))
                            n))
               (stddev (sqrt variance)))
          (values mean stddev))
        (values 0.0 0.0))))


;;; -- Rhythm Heatmap ------------------------------

(defstruct rhythm-heatmap-cell
  "One cell in a rhythm heatmap."
  beat-index
  timestamp
  aligned-frames  ; count of frames aligned to this beat
  total-frames    ; total frames in this beat's window
  alignment-ratio ; aligned / total
  avg-energy)     ; mean kinetic energy during this beat window

(defun rhythm-heatmap (frame-timestamps frame-energies beat-grid)
  "Build a rhythm heatmap: for each beat, what fraction of frames are aligned?
   FRAME-TIMESTAMPS: timestamps of skeleton frames.
   FRAME-ENERGIES: kinetic energy at each frame (used for movement detection).
   BEAT-GRID: the musical beat structure."
  (let ((beats (beat-grid-beats beat-grid))
        (heatmap '()))
    (dolist (beat beats)
      (let* ((ts (beat-timestamp beat))
             (interval (* 0.5 (/ 60.0 (beat-grid-bpm beat-grid))))
             (window-start (- ts interval))
             (window-end (+ ts interval))
             (frame-count 0)
             (aligned-count 0)
             (energy-sum 0.0))
        (loop for fts in frame-timestamps
              for energy in frame-energies
              when (<= window-start fts window-end)
                do (incf frame-count)
                   (when (< (abs (- fts ts)) 0.08)
                     (incf aligned-count))
                   (incf energy-sum energy))
        (push (make-rhythm-heatmap-cell
               :beat-index (beats-index beat beats)
               :timestamp ts
               :aligned-frames aligned-count
               :total-frames frame-count
               :alignment-ratio (if (zerop frame-count) 0.0
                                    (/ (float aligned-count) frame-count))
               :avg-energy (if (zerop frame-count) 0.0
                               (/ energy-sum frame-count)))
              heatmap)))
    (nreverse heatmap)))

(defun beats-index (beat beats)
  (1+ (cl:position beat beats :test #'eq)))


;;; -- Musical Phrase ------------------------------

(defparameter *rhythm-patterns*
  '((:standard . ((:downbeat . 1.0) (:snare . 0.8) (:hi-hat . 0.5)))
    (:breakbeat . ((:downbeat . 1.0) (:off-beat . 0.7) (:sixteenth . 0.4)))
    (:funk . ((:one . 1.0) (:two . 0.6) (:three . 0.7) (:four . 0.8))))
  "Rhythmic emphasis patterns for different musical styles.
   Breaking music typically follows funk/breakbeat patterns.")

(defun musical-phrase (beat-grid &key (bars 8))
  "Extract a musical phrase (8 or 16 bars) from the beat grid."
  (let* ((start-bar (beat-bar (first (beat-grid-beats beat-grid))))
         (end-bar (+ start-bar bars)))
    (remove-if-not (lambda (b)
                     (<= (beat-bar b) end-bar))
                   (beat-grid-beats beat-grid))))

(defun tempo-match (dance-bpm track-bpm &key (tolerance 5.0))
  "How well does the dancer's tempo match the track?
   Returns 0.0 (mismatched) to 1.0 (perfect)."
  (let ((diff (abs (- dance-bpm track-bpm))))
    (if (<= diff tolerance)
        (- 1.0 (/ diff tolerance))
        0.0)))

(defun beat-division (bpm &key (division 4))
  "Return beat subdivision intervals for a given BPM.
   division=4 -> sixteenth notes, division=2 -> eighth notes, division=1 -> quarter."
  (let ((quarter (/ 60.0 bpm)))
    (/ quarter division)))

(defun syncopation-score (move-onset-timestamps beat-grid)
  "How much syncopation (off-beat emphasis) is in the move onsets?
   0.0 = all movements land on downbeats (simple).
   1.0 = all movements land on off-beats/syncopations (complex, funky).
   Based on offset from nearest strong beat."
  (let ((scores (loop for ts in move-onset-timestamps
                      for beat = (nearest-beat ts beat-grid)
                      when beat
                        collect (let ((offset (abs (- ts (beat-timestamp beat))))
                                      (interval (/ 60.0 (beat-grid-bpm beat-grid))))
                                  ;; Normalize: offset of half-beat (= max syncopation) = 1.0
                                  (min 1.0 (/ (* 2.0 offset) interval))))))
    (if scores
        (/ (reduce #'+ scores) (length scores))
        0.0)))


;;; -- Initialization ------------------------------

(defun init-rhythm ()
  (values (length *rhythm-patterns*) 'ready))
