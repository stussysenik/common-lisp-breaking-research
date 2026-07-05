(in-package #:breakdance-core)


;;; ------------------------------------------------
;;; PSYCHOACOUSTICS — Music Theory & Kill-The-Beat
;;; ------------------------------------------------
;;;
;;; "Breaking is movement married to music. You don't just move
;;;  TO the beat — you KILL the beat. And how you kill it depends
;;;  on whether you're riding the bass, cracking the snare, or
;;;  threading through the hi-hats."
;;;
;;; The psychoacoustic layer bridges music signal analysis with
;;; movement grammar. It answers: does the dancer hear the music
;;; the same way the crowd does, and are they exploiting the
;;; psychoacoustic properties of different frequency bands?
;;;
;;; Core insight:
;;;   Lows (20-250 Hz)  → felt in the body, not heard → POWER moves
;;;   Mids (250-2k Hz)  → rhythmic intelligibility     → FOOTWORK
;;;   Highs (2k-20k Hz) → articulation, sharpness      → FREEZES, hits
;;;
;;; "Kill-the-beat" theory:
;;;   A dancer doesn't just hit "the beat" — they hit
;;;   specific frequency events within the beat.
;;;   Killing the bass = landing a power move on the 808.
;;;   Killing the snare = hitting a freeze on the backbeat.
;;;   Killing the hi-hat = threading footwork on 16th notes.
;;;
;;; From the notebook:
;;;   "Build a rhythm heatmap as an Insight Engine.
;;;    During the powermove section, how many of the dancer's
;;;    movements aligned with the beat?"
;;;
;;; We extend that to: which frequency band did they align to,
;;; and was it the RIGHT band for that move?


;;; -- Frequency Band Taxonomy ---------------------

(defparameter *frequency-bands*
  '((:sub-bass    (20 60)    "Physical rumble — felt through the floor")
    (:bass        (60 250)   "The pocket — bass drum, 808, low synths")
    (:low-mids    (250 500)  "Warmth — toms, lower keys, body of the sound")
    (:mids        (500 2000) "Presence — snare, vocals, guitars, rhythmic core")
    (:high-mids   (2000 6000) "Attack — hi-hats, claps, articulation")
    (:highs       (6000 20000) "Air — cymbals, shimmer, sibilance"))
  "Psychoacoustic frequency bands with perceptual descriptions.
   Breaking-relevant: sub-bass through high-mids are the performance ranges.
   Highs are ambient/texture — rarely the target of a kill-the-beat event.")

(defparameter *frequency-dominance-map*
  `((:sub-bass  . :weight)     ;; felt as physical force
    (:bass      . :pocket)     ;; rhythmic foundation, the groove
    (:low-mids  . :warmth)     ;; emotional tone, body of music
    (:mids      . :presence)   ;; attention-grabbing, intelligible
    (:high-mids . :attack)     ;; transient sharpness, precision
    (:highs     . :air))       ;; atmosphere, space
  "How each frequency band is perceived — its psychoacoustic quality.
   This determines which moves 'belong' in which band.")


;;; -- Kill-The-Beat Target Types ------------------

(defparameter *kill-types*
  '((:bass-kill      . "Landing a move exactly on a bass/sub-bass event — the heaviest kill")
    (:snare-kill     . "Hitting a freeze or accent on the snare/clap — sharp, definitive")
    (:hi-hat-thread  . "Flowing footwork through 16th-note hi-hat patterns — complex, smooth")
    (:vocal-sync     . "Matching movement to vocal phrasing — storytelling, emotional")
    (:break-kill     . "Exploiting a break (drum solo) with pure power — maximum energy")
    (:drop-kill      . "Timing a move transition to a song structure change — musical intelligence")
    (:syncopation-kill . "Hitting off-beat accents — funky, unexpected, sophisticated"))
  "Types of kill-the-beat events.
   Each represents a different way a dancer can 'kill' a moment in the music.
   The best dancers combine multiple kill types in a single round.")

(defstruct (beat-kill (:constructor make-beat-kill%))
  "A detected kill-the-beat event — when a dancer precisely
   synchronizes a movement peak with a musical event."
  timestamp           ; when it happened
  kill-type           ; from *kill-types*
  frequency-band      ; which band was targeted
  move                ; what move executed at this moment
  precision           ; 0-1: temporal precision of the hit
  power               ; 0-1: impact/power of the move at this moment
  psychoacoustic-bonus ; additional score for band-move congruence
  total-score)        ; composite kill quality

(defun make-beat-kill (timestamp kill-type frequency-band move
                       precision power &key (psychoacoustic-bonus 0.0))
  (make-beat-kill%
   :timestamp timestamp
   :kill-type kill-type
   :frequency-band frequency-band
   :move move
   :precision (clamp precision 0.0 1.0)
   :power (clamp power 0.0 1.0)
   :psychoacoustic-bonus (clamp psychoacoustic-bonus 0.0 1.0)
   :total-score (clamp (+ (* precision 0.45)
                          (* power 0.35)
                          (* psychoacoustic-bonus 0.20))
                       0.0 1.0)))


;;; -- Band-Move Congruence Matrix -----------------

(defparameter *band-move-congruence*
  `((:power    . ((:sub-bass . 1.0) (:bass . 0.9) (:low-mids . 0.4)
                  (:mids . 0.2) (:high-mids . 0.1) (:highs . 0.0)))
    (:downrock . ((:sub-bass . 0.3) (:bass . 0.6) (:low-mids . 0.9)
                  (:mids . 0.8) (:high-mids . 0.5) (:highs . 0.1)))
    (:toprock  . ((:sub-bass . 0.4) (:bass . 0.7) (:low-mids . 0.8)
                  (:mids . 1.0) (:high-mids . 0.6) (:highs . 0.2)))
    (:freezes  . ((:sub-bass . 0.2) (:bass . 0.3) (:low-mids . 0.5)
                  (:mids . 0.9) (:high-mids . 1.0) (:highs . 0.7))))
  "Congruence matrix: how well each move category aligns with each frequency band.
   1.0 = perfect alignment (kill-the-beat bonus maxes).
   0.0 = no alignment (dancer fighting the music).

   Theory:
   - Power moves → sub-bass/bass (felt, not heard — rotational force)
   - Downrock/footwork → low-mids/mids (rhythmic, intelligible)
   - Toprock → mids (groove, presence — the dance you see)
   - Freezes → high-mids/highs (sharp, precise — the punctuation)")

(defun band-move-congruence (move-category frequency-band)
  "How well does MOVE-CATEGORY align with FREQUENCY-BAND?
   Returns 0.0 (mismatched) to 1.0 (perfect congruence)."
  (let ((entry (assoc move-category *band-move-congruence*)))
    (if entry
        (or (cdr (assoc frequency-band (cdr entry))) 0.5)
        0.5)))

(defun recommend-band-for-move (move-category)
  "Given a move category, which frequency band is the best target?
   Returns (band congruence)."
  (let ((entry (assoc move-category *band-move-congruence*)))
    (when entry
      (reduce (lambda (a b)
                (if (> (cdr a) (cdr b)) a b))
              (cdr entry)))))


;;; -- Music-Movement Congruence Score -------------

(defstruct (music-congruence (:constructor make-music-congruence%))
  "Overall music-movement congruence for a round."
  beat-alignment        ; 0-1: fraction of move peaks on-beat
  band-congruence       ; 0-1: how well moves matched band energy
  kill-count            ; number of kill-the-beat events
  kill-density          ; kills per second
  phrase-awareness      ; 0-1: alignment with 8/16 bar phrases
  composite)            ; weighted composite

(defun compute-music-congruence (move-sequence beat-grid
                                 &key (kill-events '())
                                   (phrase-starts '())
                                   (frequency-data nil))
  "Compute how well a move sequence aligns with the music.
   MOVE-SEQUENCE: list of (move-name . timestamp)
   BEAT-GRID: the musical beat structure
   KILL-EVENTS: detected kill-the-beat events
   PHRASE-STARTS: timestamps of phrase boundaries
   FREQUENCY-DATA: optional per-frame frequency band energy levels"
  (let* ((timestamps (mapcar #'cdr move-sequence))
         (n (length timestamps))

         ;; Beat alignment
         (beat-align (beat-alignment-score timestamps beat-grid))

         ;; Band congruence (if frequency data available)
         (band-cong (if frequency-data
                        (compute-band-congruence move-sequence frequency-data)
                        0.5))

         ;; Kill density
         (duration (if (> n 1)
                       (- (cdr (car (last move-sequence)))
                          (cdr (first move-sequence)))
                       1.0))
         (kill-count (length kill-events))
         (kill-density (/ kill-count (max 0.1 duration)))

         ;; Phrase awareness
         (phrase-aware (if phrase-starts
                           (phase-boundary-alignment move-sequence phrase-starts)
                           0.5))

         ;; Composite
         (composite (+ (* 0.35 beat-align)
                      (* 0.25 band-cong)
                      (* 0.20 (min 1.0 kill-density))
                      (* 0.20 phrase-aware))))

    (make-music-congruence%
     :beat-alignment beat-align
     :band-congruence band-cong
     :kill-count kill-count
     :kill-density kill-density
     :phrase-awareness phrase-aware
     :composite (clamp composite 0.0 1.0))))

(defun compute-band-congruence (move-sequence frequency-data)
  "Compute how well move categories match the dominant frequency band at each moment.
   FREQUENCY-DATA: alist of (timestamp . ((:bass . 0.8) (:mids . 0.3) ...)).
   Returns 0.0 (completely mismatched) to 1.0 (perfectly matched)."
  (let ((scores '()))
    (dolist (entry move-sequence)
      (let* ((timestamp (cdr entry))
             (move (find-move (car entry)))
             (cat (when move (move-category move)))
             (band-data (find-if (lambda (fd)
                                   (< (abs (- (car fd) timestamp)) 0.1))
                                 frequency-data)))
        (when (and cat band-data)
          ;; Find dominant band at this timestamp
          (let* ((bands (cdr band-data))
                 (dominant (reduce (lambda (a b)
                                     (if (> (cdr a) (cdr b)) a b))
                                   bands))
                 (dominant-band (car dominant))
                 (congruence (band-move-congruence cat dominant-band)))
            (push congruence scores)))))
    (if scores
        (/ (reduce #'+ scores) (length scores))
        0.5)))

(defun phase-boundary-alignment (move-sequence phrase-starts)
  "How well do move changes align with phrase boundaries (8/16 bars)?
   Returns 0.0 (no alignment) to 1.0 (every phrase boundary matched)."
  (if (null phrase-starts)
      0.5
      (let* ((moves (mapcar #'cdr move-sequence))
             (aligned 0))
        (dolist (ps phrase-starts)
          (when (find-if (lambda (m)
                           (< (abs (- m ps)) 0.3))
                         moves)
            (incf aligned)))
        (/ (float aligned) (max 1 (length phrase-starts))))))


;;; -- Per-Frame Frequency Analysis (Symbolic) ------

(defstruct (frequency-frame (:constructor make-frequency-frame%))
  "Symbolic representation of frequency content at one moment.
   The actual FFT/Spectral analysis happens in Python (librosa, essentia).
   This is the symbolic layer that reasons about the results."
  timestamp
  bands        ; alist: (band-keyword . energy 0-1)
  dominant-band
  spectral-centroid  ; brightness of the sound
  spectral-flux      ; rate of change (onset detection)
  rms-energy         ; overall loudness
  is-onset-p         ; is this a note onset?
  is-downbeat-p      ; is this a downbeat?
  beat-confidence)   ; how certain is beat detection here?

(defun make-frequency-frame (timestamp band-energies &key
                                              (spectral-centroid 1000.0)
                                              (spectral-flux 0.0)
                                              (rms-energy 0.0)
                                              (is-onset-p nil)
                                              (is-downbeat-p nil)
                                              (beat-confidence 0.0))
  (let* ((bands band-energies)
         (dominant (if bands
                       (reduce (lambda (a b)
                                 (if (> (cdr a) (cdr b)) a b))
                               bands)
                       '(:mids . 0.0))))
    (make-frequency-frame%
     :timestamp timestamp
     :bands bands
     :dominant-band (car dominant)
     :spectral-centroid spectral-centroid
     :spectral-flux spectral-flux
     :rms-energy rms-energy
     :is-onset-p is-onset-p
     :is-downbeat-p is-downbeat-p
     :beat-confidence beat-confidence)))


;;; -- Kill-The-Beat Detection ---------------------

(defun detect-beat-kill (physics-frame frequency-frame move beat-grid
                         &key (precision-threshold 0.08))
  "Detect if a kill-the-beat event occurred at this moment.
   Returns a BEAT-KILL or NIL.

   Detection logic:
   1. Check temporal proximity to nearest beat
   2. Check if move peak aligns with frequency onset
   3. Check band-move congruence
   4. Score the precision and power"
  (let* ((timestamp (physics-frame-timestamp physics-frame))
         (nearest (nearest-beat timestamp beat-grid)))

    (unless nearest
      (return-from detect-beat-kill nil))

    (let* ((beat-ts (beat-timestamp nearest))
           (offset (abs (- timestamp beat-ts)))
           (precision (if (< offset precision-threshold)
                          (- 1.0 (/ offset precision-threshold))
                          0.0)))

      (when (< precision 0.3)
        (return-from detect-beat-kill nil))

      ;; Determine kill type based on beat properties and frequency
      (let* ((beat-strength (beat-strength nearest))
             (beat-pos (beat-position nearest))
             (dominant-band (frequency-frame-dominant-band frequency-frame))
             (move-cat (move-category move))
             (band-cong (band-move-congruence move-cat dominant-band))
              (ang-vel (physics-frame-angular-velocity physics-frame))
              (power (min 1.0 (/ ang-vel 10.0)))

             ;; Classify kill type
             (kill-type
               (cond
                 ((and (> beat-strength 0.9) (= beat-pos 1)
                       (member dominant-band '(:sub-bass :bass)))
                  :bass-kill)
                 ((and (> beat-strength 0.7) (member beat-pos '(2 4))
                       (member dominant-band '(:mids :high-mids)))
                  :snare-kill)
                 ((and (< beat-strength 0.6)
                       (member dominant-band '(:high-mids :highs)))
                  :hi-hat-thread)
                 ((and (> offset 0.03)
                       (not (= beat-pos 1)))
                  :syncopation-kill)
                 (t :bass-kill)))  ; default

             (total-score (clamp (+ (* precision 0.45)
                                   (* power 0.35)
                                   (* band-cong 0.20))
                                0.0 1.0)))

        (when (> total-score 0.4)
          (make-beat-kill timestamp kill-type dominant-band move
                         precision power
                         :psychoacoustic-bonus band-cong))))))


;;; -- Frequency Emotional Valence -----------------

(defparameter *frequency-emotion-map*
  `((:sub-bass  . ((:power     . 0.95) (:aggression . 0.90) (:tension . 0.85)
                   (:release   . 0.30) (:joy       . 0.20) (:calm  . 0.05)))
    (:bass      . ((:power     . 0.85) (:groove    . 0.90) (:confidence . 0.80)
                   (:aggression . 0.60) (:tension  . 0.50) (:joy   . 0.40)))
    (:low-mids  . ((:warmth    . 0.90) (:groove    . 0.80) (:confidence . 0.70)
                   (:joy       . 0.60) (:tension   . 0.40) (:aggression . 0.30)))
    (:mids      . ((:presence  . 0.95) (:confidence . 0.85) (:joy    . 0.75)
                   (:energy    . 0.80) (:aggression . 0.50) (:tension . 0.45)))
    (:high-mids . ((:attack    . 0.95) (:energy    . 0.85) (:precision . 0.90)
                   (:tension   . 0.70) (:excitement . 0.80) (:calm  . 0.10)))
    (:highs     . ((:air       . 0.90) (:space     . 0.85) (:clarity   . 0.90)
                   (:calm      . 0.40) (:ethereal  . 0.80) (:tension    . 0.20))))
  "Emotional valence of each frequency band.
   How the crowd FEELS when the music emphasizes different bands.
   This maps to which moves the crowd expects/desires at each moment.")

(defun frequency-emotion (band emotion)
  "Get the emotional valence of EMOTION for FREQUENCY-BAND."
  (let* ((entry (assoc band *frequency-emotion-map*))
         (val (when entry (cdr (assoc emotion (cdr entry))))))
    (or val 0.3)))

(defun dominant-emotions-for-band (band &key (threshold 0.7))
  "What emotions are strongly associated with this frequency band?"
  (let ((entry (assoc band *frequency-emotion-map*)))
    (when entry
      (loop for (emotion . valence) in (cdr entry)
            when (> valence threshold)
              collect emotion))))

(defun recommend-move-for-band (band)
  "Given the dominant frequency band, recommend the best move category.
   Uses the band-move congruence matrix to find the optimal pairing."
  (let ((best-cat nil)
        (best-score 0.0))
    (loop for (cat . bands) in *band-move-congruence*
          for score = (cdr (assoc band bands))
          when (> score best-score)
            do (setf best-cat cat
                     best-score score))
    (values best-cat best-score)))


;;; -- Psychoacoustic Strategy Analyzer ------------

(defstruct (psychoacoustic-profile (:constructor make-psychoacoustic-profile%))
  "A dancer's psychoacoustic profile — how they use music."
  bass-kill-rate       ; fraction of moves that kill bass
  snare-kill-rate      ; fraction of moves that kill snare
  hi-hat-thread-rate   ; fraction of moves that thread hi-hats
  band-variety         ; entropy of frequency band usage
  dominant-band        ; which band they favor
  musical-intelligence ; composite: how musically sophisticated
  is-pocket-dancer-p   ; do they stay in the pocket (bass) or float (highs)?
  description)

(defun analyze-psychoacoustic-style (beat-kills)
  "Build a psychoacoustic profile from a list of beat-kill events.
   Reveals the dancer's musical personality."
  (let ((n (length beat-kills)))
    (if (zerop n)
        (make-psychoacoustic-profile%
         :bass-kill-rate 0.0
         :snare-kill-rate 0.0
         :hi-hat-thread-rate 0.0
         :band-variety 0.0
         :dominant-band :mids
         :musical-intelligence 0.0
         :is-pocket-dancer-p nil
         :description "No musical data available")
        (let* ((bass-count (count :bass-kill beat-kills :key #'beat-kill-kill-type))
               (snare-count (count :snare-kill beat-kills :key #'beat-kill-kill-type))
               (hihat-count (count :hi-hat-thread beat-kills :key #'beat-kill-kill-type))
               (sync-count (count :syncopation-kill beat-kills :key #'beat-kill-kill-type))

               (band-counts (make-hash-table :test 'eq))
               (total-score (reduce #'+ (mapcar #'beat-kill-total-score beat-kills)))
               (avg-score (/ total-score n)))

          ;; Count band usage (must run before dominant-band is computed)
          (dolist (bk beat-kills)
            (let ((band (beat-kill-frequency-band bk)))
              (incf (gethash band band-counts 0))))

          (let* ((dominant-band (reduce (lambda (a b)
                                          (if (> (cdr a) (cdr b)) a b))
                                        (loop for k being the hash-keys of band-counts
                                                using (hash-value v)
                                              collect (cons k v))
                                        :initial-value '(:mids . 0)))

                 ;; Band variety (entropy-like)
                 (band-variety (/ (hash-table-count band-counts) 6.0))

                 (musical-intelligence
                   (clamp (+ (* avg-score 0.5)
                            (* band-variety 0.3)
                            (* (/ sync-count (max 1 n)) 0.2))
                          0.0 1.0))

                 (is-pocket-p (> bass-count (* n 0.5))))

            (make-psychoacoustic-profile%
             :bass-kill-rate (/ bass-count (float n))
             :snare-kill-rate (/ snare-count (float n))
             :hi-hat-thread-rate (/ hihat-count (float n))
             :band-variety band-variety
             :dominant-band (car dominant-band)
             :musical-intelligence musical-intelligence
             :is-pocket-dancer-p is-pocket-p
             :description
             (cond
               (is-pocket-p "Pocket dancer — rides the bass, physically dominant")
               ((> musical-intelligence 0.8) "Musically sophisticated — multi-band awareness")
               ((> (/ hihat-count (float n)) 0.4) "Float dancer — threads hi-hats, technically precise")
               (t "Balanced — adapts band targeting to the moment"))))))))


;;; -- Initialization ------------------------------

(defun init-psychoacoustics ()
  (values
   (length *frequency-bands*)
   (length *kill-types*)
   (length *band-move-congruence*)
   'ready))
