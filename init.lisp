;;; ────────────────────────────────────────────────
;;; init.lisp — One-shot setup for SBCL + Breakdance-Core
;;; ────────────────────────────────────────────────
;;;
;;; Load this file once to configure ASDF and load
;;; the breakdance-core system.
;;;
;;; From the REPL:
;;;   (load "~/quicklisp/setup.lisp")            ; if not already loaded
;;;   (load "init.lisp")
;;;
;;; Or from the shell:
;;;   sbcl --load init.lisp
;;; ────────────────────────────────────────────────

(in-package :cl-user)

;; Ensure Quicklisp is available
#-quicklisp
(let ((setup (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname))))
  (when (probe-file setup)
    (load setup)))

;; Install dependencies if missing
(handler-case
    (ql:quickload '(:alexandria :serapeum :cl-ppcre) :verbose nil)
  (error ()
    (format t "~%WARNING: Could not load dependencies via Quicklisp.~%")
    (format t "Make sure Quicklisp is installed: https://www.quicklisp.org/beta/~%")))

;; Register the project with ASDF
(pushnew (truename "./") asdf:*central-registry* :test #'equal)

;; Load the system
(handler-case
    (progn
      (format t "~%Loading breakdance-core...~%")
      (asdf:load-system :breakdance-core)
      (format t "~%breakdance-core loaded successfully.~%")
      (let ((moves (find-symbol "*MOVE-LIBRARY*" "BREAKDANCE-CORE"))
            (parts (find-symbol "*BODY-PART*" "BREAKDANCE-CORE"))
            (trans (find-symbol "*TRANSITION-GRAPH*" "BREAKDANCE-CORE")))
        (format t "~d moves defined, ~d body parts, ~d transition rules~%"
                (hash-table-count (symbol-value moves))
                (length (symbol-value parts))
                (hash-table-count (symbol-value trans))))
      (format t "~%Try: (use-package :breakdance-core)~%")
      (format t "     (in-package :breakdance-core)~%")
      (format t "     (init-battle) (init-grammar) (init-moves)~%~%"))
  (error (e)
    (format t "~%ERROR loading breakdance-core: ~a~%" e)
    (format t "~%Try manually in the REPL:~%")
    (format t "  (pushnew (truename \"./\") asdf:*central-registry* :test #'equal)~%")
    (format t "  (asdf:load-system :breakdance-core)~%")))
