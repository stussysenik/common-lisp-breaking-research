(defsystem "breakdance-core"
  :description "Symbolic breaking engine — grammar layer for breakdance computer vision"
  :version "0.1.0"
  :author "Senik"
  :license "All rights reserved"
  :depends-on ("alexandria"
               "serapeum"
               "cl-ppcre")
  :serial t
  :components ((:module "src"
                :components ((:file "package")
                             (:file "anatomy")
                             (:file "physics")
                             (:file "moves")
                             (:file "grammar")
                             (:file "battle")
                             (:file "rhythm")
                             (:file "burn")
                             (:file "psychoacoustics")
                             (:file "knowledge-house")))))
