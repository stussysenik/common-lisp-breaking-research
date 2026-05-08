# Breakdance Core

> *"We aren't just judging a dance; we are measuring the conservation of energy in a high-entropy environment."*

A **symbolic reasoning engine for breakdance** — the grammar layer of a computer vision system that understands breaking not as pixel patterns but as a formal language of physics, anatomy, and strategy.

Built in Common Lisp as an evolving **digital garden**: executable research that grows with each new insight about the sport.

---

## Table of Contents

- [What is this?](#what-is-this)
- [Why Common Lisp?](#why-common-lisp)
- [Architecture](#architecture)
  - [The Four Layers](#the-four-layers)
  - [The Three Body Models](#the-three-body-models)
  - [Project Structure](#project-structure)
- [Quick Start](#quick-start)
  - [Loading the System](#loading-the-system)
  - [First Experiment](#first-experiment)
- [The REPL as Research Medium](#the-repl-as-research-medium)
  - [Why the REPL Changes Everything](#why-the-repl-changes-everything)
  - [Workflow Patterns](#workflow-patterns)
  - [Daily Research Journal](#daily-research-journal)
- [How to Think About This Project](#how-to-think-about-this-project)
- [The Bigger Picture](#the-bigger-picture)
- [Development Philosophy](#development-philosophy)
  - [What We Don't Constrain](#what-we-dont-constrain)
  - [What We Do Commit To](#what-we-do-commit-to)
- [Dependencies](#dependencies)
- [License](#license)

---

## What is this?

Breaking (breakdance) is the only Olympic sport judged on a "feeling." The Trivium judging system — while sophisticated — is ultimately subjective. Human eyes cannot accurately track rotational velocity during 900-degree rotations, nor quantify the energy bleed when a dancer's center of mass drifts outside their support polygon.

This project asks: **what if we could make that "feeling" computable?**

Not by training a neural network to output classification labels ("this is 90% likely a Windmill"), but by building a symbolic model of breaking as a physical and grammatical system:

- **Moves** are defined by their kinematic signatures (angular momentum, center of mass, body orientation)
- **Transitions** are edges in a category-theoretic graph with measurable energy costs
- **Battles** are strategic exchanges governed by a counter matrix (entropy vs. stability)
- **Flow** is not a vibe — it is morphic density through a transition graph

The Python/C++ layer handles pixels (MediaPipe, RTMPose, WHAC — extracting skeleton coordinates from video). **This** layer handles *understanding*. It is the brain that receives a stream of joint positions and reasons: "The dancer is in an Air Flare, but the transition from the previous Drop was 2 frames late, and the center of gravity is 5% too high for optimal rotation."

---

## Why Common Lisp?

> *"Common Lisp is a medium for thought." — Mark Watson*

Most CV research hard-codes assumptions into Python class hierarchies. When you discover that your body model is wrong (e.g., breaking is *inverted* — hands are foundation, head is pivot), you refactor for days.

In Common Lisp, you redefine the class in the REPL while the system is running. You never restart. Your knowledge compounds.

**The stack is deliberate:**

| Layer | Language | Role |
|-------|----------|------|
| Signal (Vision) | Python / C++ / CUDA | Pixel → skeleton coordinates |
| **Grammar (Reasoning)** | **Common Lisp** | **Coordinates → understanding** |
| Formalization | Coalton (future) | Type-locked truths about breaking |

We are in **Phase 2**: building the grammar layer first, without waiting for the vision pipeline to be perfect. This lets us formalize the research and discover the "sauce" — the deep patterns that make breaking *breaking* — without getting bogged down in pixel math.

---

## Architecture

### The Four Layers

The system models breaking as a stack of four reasoning layers, each building on the one below:

```
 ┌─────────────────────────────────────────┐
 │  4. STRATEGIC   Battle matrix,          │
 │                 TRIVIUM scoring,        │
 │                 entropy-kill detection  │
 ├─────────────────────────────────────────┤
 │  3. GRAMMAR     Transition graph,       │
 │                 morphic density,        │
 │                 golden path search      │
 ├─────────────────────────────────────────┤
 │  2. PHYSICS     Angular momentum,       │
 │                 energy bleed, CoM,      │
 │                 support polygon         │
 ├─────────────────────────────────────────┤
 │  1. ANATOMY     Skeleton topology,      │
 │                 kinetic chain,          │
 │                 contact classification  │
 └─────────────────────────────────────────┘
```

**Layer 1 — Anatomy** (`src/anatomy.lisp`): The body. 37 joints in MediaPipe-compatible topology, 26 bones, a 6-level kinetic chain hierarchy (hips→core→hands+head→shoulders→legs→feet). Three coexisting body models for experimentation.

**Layer 2 — Physics** (`src/physics.lisp`): The conservation laws. Center of mass from segment-weighted anthropometry. Angular momentum (L = I·ω). Energy bleed (ΔE between frames). Support polygon stability scoring. Each frame produces a `physics-frame` struct that bundles all metrics.

**Layer 3 — Grammar** (`src/grammar.lisp`): The language of flow. 22 named moves as nodes in a directed transition graph with 12 transition types (continuous, modulation, drop, explosive, recovery, thread). Morphic density (moves/sec). Golden path search (DFS minimizing energy bleed). Flow scoring (50% efficiency + 50% complexity).

**Layer 4 — Strategic** (`src/battle.lisp`): The battle. A 4×4 counter matrix (Toprock/Footwork/Power/Freeze) encoding the rock-paper-scissors of breaking. TRIVIUM scoring (technique 35%, style 20%, complexity 20%, musicality 15%, strategy 10%). Entropy-kill detection (Freeze countering Power). Momentum tracking.

**Layer 5 — Rhythm** (`src/rhythm.lisp`): The music. Beat grids, phase sync (temporal offset between movement peaks and beats), rhythm heatmaps, syncopation scoring.

### The Three Body Models

A key architectural decision: **all three body models coexist**. They interpret the same skeleton data through different lenses:

1. **Gravity-Relative Model** — One body. At each frame, orientation (:upright or :inverted) is determined dynamically from the spine-gravity angle. Roles shift: hands can be foundation or expression.

2. **Dual Role Maps** — Two explicit maps (`*upright-role-map*`, `*inverted-role-map*`). When upright: feet=foundation, arms=expression. When inverted: hands+head=foundation, legs=expression. This captures the fundamental insight that breaking is an inverted art form.

3. **Contact-Classification Model** — No upright/inverted classification. Pure physics: which body parts are within tolerance of the ground plane? This is potentially **the core contribution** of the research — HMR models have never been fine-tuned on breaking data where contact classification is what defines the move.

All three models are available simultaneously. Experiments can test which best captures the phenomenon.

### Project Structure

```
breakdance-core.asd          # ASDF system definition
src/
  package.lisp               # Package, 140+ exported symbols, nickname :bd
  anatomy.lisp               # Layer 1: Body models, skeleton, kinetic chain
  physics.lisp               # Layer 2: Conservation laws, physics-frame
  moves.lisp                 # Move ontology, recognition, spatial predicates
  grammar.lisp               # Layer 3: Transition graph, flow analysis
  battle.lisp                # Layer 4: Counter matrix, TRIVIUM scoring
  rhythm.lisp                # Layer 5: Beat grids, phase sync, musicality
research/
  template.lisp              # Daily journal scaffold
```

Files load in dependency order (serial). Each layer sees everything below it.

---

## Quick Start

### Loading the System

```bash
# Clone the repository
git clone <this-repo-url>
cd common-lisp-breaking-research

# Start SBCL
sbcl
```

```lisp
;; In the REPL:
(load "~/quicklisp/setup.lisp")           ; if not already loaded
(pushnew (truename "./") asdf:*central-registry* :test #'equal)
(asdf:load-system :breakdance-core)
(use-package :breakdance-core)

;; Verify
(format t "~d moves defined, ~d body parts"
        (hash-table-count *move-library*)
        (length *body-part*))
```

### First Experiment

```lisp
;; Create a skeleton from fake coordinates (standing upright)
(defparameter *test-skeleton*
  (make-skeleton
   '((:pelvis 0.0 0.9 0.0)   (:spine 0.0 1.2 0.0)   (:neck 0.0 1.5 0.0)
     (:head 0.0 1.65 0.0)      (:nose 0.0 1.7 0.1)
     (:left-shoulder -0.2 1.5 0.0)   (:right-shoulder 0.2 1.5 0.0)
     (:left-elbow -0.4 1.3 0.0)      (:right-elbow 0.4 1.3 0.0)
     (:left-wrist -0.45 1.1 0.0)     (:right-wrist 0.45 1.1 0.0)
     (:left-hip -0.1 0.9 0.0)        (:right-hip 0.1 0.9 0.0)
     (:left-knee -0.1 0.45 0.0)      (:right-knee 0.1 0.45 0.0)
     (:left-ankle -0.1 0.02 0.0)     (:right-ankle 0.1 0.02 0.0)
     (:left-heel -0.1 0.0 0.05)      (:right-heel 0.1 0.0 0.05)
     (:left-foot-index -0.1 0.02 0.15) (:right-foot-index 0.1 0.02 0.15))
   :frame-number 1 :timestamp 0.0))

;; Compute physics
(defparameter *phys* (compute-physics-frame *test-skeleton*))

;; What does the system see?
(format t "Orientation: ~a~%" (body-orientation *test-skeleton*))
(format t "CoM: ~a~%" (physics-frame-center-of-mass *phys*))
(format t "Angular momentum: ~a~%" (physics-frame-angular-momentum-mag *phys*))
(format t "Stability: ~,2f~%" (physics-frame-stability-score *phys*))

;; Recognize the move
(multiple-value-bind (move confidence) (move-recognize *phys*)
  (format t "Recognized: ~a (~,0f%)~%"
          (move-name move) (* 100 confidence)))

;; Check transitions
(format t "indian-step -> six-step: ~a~%" (can-transition-p :indian-step :six-step))

;; Find the best counter
(multiple-value-bind (category score) (recommend-counter :power)
  (format t "Best counter to Power: ~a (score: ~,1f)~%" category score))
```

---

## The REPL as Research Medium

### Why the REPL Changes Everything

In most languages, you write code → compile → run → observe → stop → edit → repeat. Each cycle takes minutes. Your mental model decays between cycles.

In Common Lisp, the REPL is a **conversation with a living system**. You don't "run" programs — you grow them:

1. **Redefine anything live.** Change a move definition, a physics formula, or the entire body model. The system updates immediately. No restart required.

2. **Inspect running state.** Pause mid-computation, examine every variable, modify it, resume. Like a debugger that you live inside.

3. **Compose experiments interactively.** Test a hypothesis in 30 seconds: define a skeleton, compute physics, recognize the move, evaluate the transition — all as one flowing session.

4. **The image is your laboratory.** Keep the Lisp process running for days or weeks. Your research compounds. Every definition, every test, every insight stays alive.

### Workflow Patterns

**Exploratory mode** (discovering the problem):

```lisp
;; "What does a handstand look like as physics?"
(use-package :breakdance-core)

;; Define a test skeleton (hands on ground, legs up)
(defparameter *handstand*
  (make-skeleton
   '((:pelvis 0.0 1.8 0.0) (:spine 0.0 2.0 0.0) (:neck 0.0 2.2 0.0)
     (:head 0.0 2.3 0.0)
     (:left-wrist -0.2 0.0 0.0) (:right-wrist 0.2 0.0 0.0)
     (:left-elbow -0.2 0.3 0.0) (:right-elbow 0.2 0.3 0.0)
     (:left-shoulder -0.2 0.6 0.0) (:right-shoulder 0.2 0.6 0.0)
     (:left-hip -0.15 1.6 0.0) (:right-hip 0.15 1.6 0.0)
     (:left-knee -0.15 2.1 0.0) (:right-knee 0.15 2.1 0.0)
     (:left-ankle -0.15 2.6 0.0) (:right-ankle 0.15 2.6 0.0)
     (:left-foot-index -0.15 2.65 0.15) (:right-foot-index 0.15 2.65 0.15))
   :timestamp 0.0))

;; Inspect
(body-orientation *handstand*)   ; => :INVERTED
(foundation-parts *handstand*)   ; => parts acting as foundation

;; Compute physics
(defparameter *hs-phys* (compute-physics-frame *handstand*))
(physics-frame-stability-score *hs-phys*)  ; How stable is this handstand?

;; What move is this?
(move-recognize *hs-phys*)
```

**Doodle-driven development:**

```lisp
;; "I think a Windmill needs at least 2 rad/s angular velocity"
;; Check the current definition:
(describe (find-move :windmill))

;; Change it — live:
(setf (move-physics-signature (find-move :windmill))
      '(:angular-momentum-mag (between 80.0 400.0)
        :angular-velocity (> 2.0)
        :stability-score (< 0.4)
        :com-height (< 0.4)))

;; Immediately re-test with your skeleton
(move-recognize *hs-phys*)
```

**Type-and-reflect:**

```lisp
;; After each experiment, jot a one-liner in your journal:
;; "Handstand stability drops 40% when CoM is >2cm off wrist centerline"

;; Or save a named experiment:
(defparameter *exp-001-off-axis-handstand*
  `(:hypothesis "CoM offset causes instability"
    :result ,(physics-frame-stability-score *hs-phys*)
    :notes "Test with varying wrist positions (0.1, 0.2, 0.3 offset)"))
```

### Daily Research Journal

Copy `research/template.lisp` to `research/YYYY-MM-DD.lisp`. Each day's file can `(use-package :breakdance-core)` and experiment freely. Over time, this becomes a **provable provenance trail** — every insight traceable to the exact experiment that produced it.

```lisp
;; research/2026-05-08.lisp
(in-package :breakdance-core)

;; Today's thesis: "The Baby Freeze is not defined by contact points alone —
;;  it's defined by the *tension* between the grounded head and elevated hips."

(defparameter *today-idea*
  '(:move :baby-freeze
    :insight "Hips-shoulder angle > 45deg is the distinguishing signature"
    :to-test "Define angular constraint between :pelvis and :left-shoulder"))

;; Write the test:
(defun hip-shoulder-angle (skeleton)
  "Angle between pelvis-shoulder vector and the ground plane."
  ...)
```

---

## How to Think About This Project

This is not a "codebase" in the traditional sense. It's a **formalized model of reality** expressed in executable notation.

The Lisp code **is** the research paper. Every function, every struct, every parameter is a claim about how breaking works. The claims are testable: feed them skeleton data, observe the output, refine.

**The digital garden metaphor:** Like a garden, this project is never "complete." New files are planted. Old definitions are pruned. Cross-connections grow between layers. The system becomes more interconnected — and more truthful — over time.

**The provenance chain:**

1. **Notion notes** → raw observations, daily logs, paper summaries
2. **Lisp source files** → formalized claims, executable definitions
3. **REPL experiments** → hypothesis testing, parameter tuning
4. **Research journal** → dated entries linking experiments to insights
5. **Python pipeline** (future) → feeds real skeleton data into this brain

Everything traces back to the founding question (July 7, 2025): *"Does this make dancers more connected to breaking's culture and more expressive of their individual artistry?"*

---

## The Bigger Picture

This project targets **ICPR / SIGGRAPH / CVPR** level research contribution. The novel angle:

> Most CV-for-sports does classification ("90% chance this is a kick"). This project does **interpretation**: "The AI identifies this as a Windmill, but notes the transition from the previous Drop was 2 frames late, and the center of gravity was 5% too high for optimal rotation."

The technical standard: this grammar layer is designed to eventually feed a real-time broadcast HUD for events like Red Bull BC One and the Olympic Games. The system extracts objective "Tech Scores" from raw video with <20ms latency, measuring angular momentum, center of mass stability, and musical phase sync.

---

## Development Philosophy

### What We Don't Constrain

- **The body model is not final.** Three models coexist for a reason — the "correct" representation may be a synthesis or something entirely different.
- **Move definitions are hypotheses, not facts.** Every physics signature in `moves.lisp` can be refined as we learn more about the kinematics of each move.
- **The transition graph is approximate.** Real breaking grammar is more nuanced than a static graph. Musicality, style, and improvisation add edges we haven't encoded yet.
- **Scoring weights are experimental.** TRIVIUM component weights (35/20/20/15/10) are a starting point.
- **The entire system is falsifiable.** Feed it data, observe where it fails, refine. This is science, not software.

### What We Do Commit To

- **Executable documentation.** The code must run. Claims must be testable.
- **Layered architecture.** New insights slot into the right layer without restructuring.
- **REPL-first workflow.** The system is designed for interactive exploration.
- **Provenance.** Every change traces to an experiment or insight with a date.

---

## Dependencies

- **SBCL** (Steel Bank Common Lisp) 2.2+
- **Quicklisp** — package manager
- **Alexandria** — utility library
- **Serapeum** — extended utility library
- **cl-ppcre** — regex (for future data parsing)

Install with:

```lisp
(ql:quickload '("alexandria" "serapeum" "cl-ppcre"))
```

---

## License

All rights reserved. This is active research — contact the author before use.
