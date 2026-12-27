;;; check.el --- Native Elisp invariant checks for GeoMacs -*- lexical-binding: t; -*-

;;; Commentary:
;; Replaces `check_emacs.py'.  Usage:
;;   emacs --batch --script scripts/check.el -- --repo <dir> [--emacs-config <dir>]

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'subr-x)

(defvar geo-gen-library-only t)
(load (expand-file-name "gen-keybindings.el"
                        (file-name-directory (or load-file-name buffer-file-name)))
      nil t)

(defconst geo-check-lazy-packages
  '(dape org org-agenda org-capture elfeed dirvish magit eglot consult embark
    embrace expreg iedit wgrep olivetti org-modern org-appear org-fragtog
    cdlatex org-cliplink ace-window apheleia consult-flymake consult-imenu
    consult-register diff-hl diff-hl-show-hunk jinx vertico-repeat winner
    yasnippet)
  "Lazy packages loaded in batch to verify bound commands are `commandp'.")

(defconst geo-check-editing-helpers
  '(geo-embrace-everywhere geo-embrace-add geo-embrace-delete geo-embrace-change
    geo-expreg-expand geo-expreg-contract geo-iedit-dwim geo-escape-normal)
  "Meow editing helper functions checked for existence.")

(defconst geo-check-editing-commands
  '(geo-embrace-add geo-embrace-delete geo-embrace-change
    geo-expreg-expand geo-expreg-contract geo-iedit-dwim geo-escape-normal)
  "Meow editing helper commands checked with `commandp'.")

(defun geo-check--read-file (path)
  "Return full contents of PATH as a string."
  (with-temp-buffer
    (insert-file-contents path)
    (buffer-string)))

(defun geo-check-modular-layout (emacs-dir)
  "Verify `lisp/*.el' headers, body sections, and absence of `:tangle' into `lisp/'."
  (let (errors
        (lisp-dir (expand-file-name "lisp" emacs-dir)))
    (dolist (file (directory-files lisp-dir t "\\.el\\'"))
      (let* ((name (file-name-nondirectory file))
             (text (geo-check--read-file file))
             (lines (split-string text "\n")))
        (unless (string-prefix-p ";;;" text)
          (push (format "layout: %s must start with `;;;'" name) errors))
        (unless (or (string= name "editing.el")
                    (cl-some (lambda (l) (string-prefix-p ";;; " l)) (cdr lines)))
          (push (format "layout: %s missing body `;;; ' section header" name) errors))
        (when (string-match-p ":tangle[[:space:]]+[^ \n]*lisp/" text)
          (push (format "layout: %s contains forbidden `:tangle' into lisp/" name) errors))))
    (nreverse errors)))

(defun geo-check-keybindings-parity (emacs-dir)
  "Verify `* Leader (SPC)' in `org/keybindings.org' matches `gen-keybindings.el'."
  (let* ((keys-el (expand-file-name "lisp/keys.el" emacs-dir))
         (org-file (expand-file-name "org/keybindings.org" emacs-dir))
         (expected (geo-gen-render-leader keys-el))
         (actual-full (geo-check--read-file org-file))
         (marker (string-search "* Leader (SPC)" actual-full)))
    (cond
     ((not marker)
      (list "parity: org/keybindings.org missing `* Leader (SPC)' heading"))
     ((not (string= (string-trim-right (substring actual-full marker))
                    (string-trim-right expected)))
      (list "parity: `* Leader (SPC)' in org/keybindings.org differs from gen-keybindings.el output"))
     (t nil))))

(defun geo-check-meow-macros (emacs-dir)
  "Verify Meow macro commands live in `meow-normal-state-keymap', never leader."
  (pcase-let* ((keys-el (expand-file-name "lisp/keys.el" emacs-dir))
               (`(,menus . ,keymaps) (geo-gen-parse-keys-el keys-el))
               (normal-defs (mapcar #'caddr (alist-get 'meow-normal-state-keymap keymaps)))
               (leader-defs (apply #'append
                                   (mapcar #'caddr (alist-get 'mode-specific-map keymaps))
                                   (mapcar (lambda (m) (mapcar #'caddr (cdr m))) menus)))
               (required '(kmacro-start-macro-or-insert-counter kmacro-end-or-call-macro))
               (errors nil))
    (dolist (cmd required)
      (unless (memq cmd normal-defs)
        (push (format "meow-macros: %s missing from meow-normal-state-keymap" cmd) errors))
      (when (memq cmd leader-defs)
        (push (format "meow-macros: %s must not be bound under leader menus" cmd) errors)))
    (nreverse errors)))

(defun geo-check-readme-links (repo)
  "Verify `[[file:...]]' links in `README.org' resolve to existing paths."
  (let ((readme (expand-file-name "README.org" repo))
        errors)
    (when (file-exists-p readme)
      (with-temp-buffer
        (insert-file-contents readme)
        (goto-char (point-min))
        (while (re-search-forward "\\[\\[file:\\([^]:]+\\)" nil t)
          (let ((target (match-string 1)))
            (unless (or (string-prefix-p "/" target)
                        (string-prefix-p "~" target)
                        (file-exists-p (expand-file-name target repo)))
              (push (format "readme: broken link file:%s" target) errors))))))
    (nreverse errors)))

(defun geo-check-runtime (emacs-dir emacs-config)
  "Load `init.el', verify zero warnings, lazy requires, `commandp', and ERT."
  (let* ((errors nil)
         (init (expand-file-name "init.el" emacs-config))
         (keys-el (expand-file-name "lisp/keys.el" emacs-dir))
         (parsed (geo-gen-parse-keys-el keys-el))
         (menus (car parsed))
         (keymaps (cdr parsed))
         (cmds (delete-dups
                (cl-loop for map-entry in (append (list (assq 'mode-specific-map keymaps)
                                                        (assq 'meow-normal-state-keymap keymaps))
                                                  menus)
                         append (cl-loop for (_k _l d) in (cdr map-entry)
                                         unless (or (assq d menus) (not (symbolp d)))
                                         collect d)))))
    (condition-case err
        (load init nil t)
      (error
       (push (format "startup: loading %s failed: %s" init (error-message-string err)) errors)))
    (when-let* ((wbuf (get-buffer "*Warnings*")))
      (let ((warnings (string-trim (with-current-buffer wbuf (buffer-string)))))
        (unless (string-empty-p warnings)
          (push (format "startup: non-empty *Warnings* buffer:\n%s" warnings) errors))))
    (dolist (pkg geo-check-lazy-packages)
      (condition-case err
          (require pkg)
        (error
         (push (format "require: %s failed: %s" pkg (error-message-string err)) errors))))
    (let ((bad (cl-remove-if #'commandp cmds)))
      (when bad
        (push (format "commands: not commandp: %s"
                      (mapconcat #'symbol-name bad ", "))
              errors)))
    (ert-deftest geo-check-editing-helpers-defined ()
      (dolist (sym geo-check-editing-helpers)
        (should (fboundp sym)))
      (dolist (cmd geo-check-editing-commands)
        (should (commandp cmd))))
    (ert-deftest geo-check-escape-normal-smoke ()
      (with-temp-buffer
        (insert "hello world")
        (goto-char (point-min))
        (should (fboundp 'geo-escape-normal))
        (geo-escape-normal)))
    (ert-deftest geo-check-cpp-ts-yas-setup ()
      (should (fboundp 'geo-cpp-ts-yas-setup))
      (should (memq #'geo-cpp-ts-yas-setup c++-ts-mode-hook))
      (let (activated)
        (cl-letf (((symbol-function 'yas-activate-extra-mode)
                   (lambda (mode) (push mode activated))))
          (geo-cpp-ts-yas-setup))
        (should (memq 'c++-mode activated))))
    (ert-deftest geo-check-elfeed-search-line-spacing ()
      (should (fboundp 'geo-elfeed-search-setup))
      (should (memq #'geo-elfeed-search-setup elfeed-search-mode-hook))
      (with-temp-buffer
        (cl-letf (((symbol-function 'olivetti-mode) #'ignore)
                  ((symbol-function 'hl-line-mode) #'ignore)
                  ((symbol-function 'geo-elfeed-search--render-chrome) #'ignore))
          (geo-elfeed-search-setup))
        (should (equal line-spacing 0.16))))
    (ert-deftest geo-check-svg-metrics-fractional-line-spacing ()
      (should (fboundp 'geo-svg-metrics))
      (let ((fake-info (make-vector 12 0)))
        (aset fake-info 2 16.0)
        (aset fake-info 11 10.0)
        (cl-letf (((symbol-function 'window-font-height) (lambda (&rest _) 20))
                  ((symbol-function 'frame-char-height) (lambda (&rest _) 20))
                  ((symbol-function 'face-attribute) (lambda (&rest _) 120))
                  ((symbol-function 'font-info) (lambda (&rest _) fake-info)))
          (with-temp-buffer
            (setq-local line-spacing 0.25)
            (should (equal (plist-get (geo-svg-metrics) :h) 25))
            (setq-local line-spacing 4)
            (should (equal (plist-get (geo-svg-metrics) :h) 24))
            (setq-local line-spacing nil)
            (should (equal (plist-get (geo-svg-metrics) :h) 20))))))
    (ert-deftest geo-check-tty-face-backgrounds ()
      (dolist (face '(line-number line-number-current-line margin))
        (let ((bg (face-attribute face :background nil t)))
          (should (member bg '(unspecified "unspecified-bg"))))))
    (let ((stats (ert-run-tests-batch)))
      (unless (zerop (ert-stats-completed-unexpected stats))
        (push (format "ert: %d unexpected test failure(s)"
                      (ert-stats-completed-unexpected stats))
              errors)))
    (nreverse errors)))

(defun geo-check-main ()
  "Run all GeoMacs checks from CLI arguments."
  (let* ((args (cdr (member "--" command-line-args)))
         (repo (cadr (member "--repo" args)))
         (emacs-config (cadr (member "--emacs-config" args)))
         (static-only (member "--static-only" args))
         (emacs-dir (and repo (expand-file-name "modules/programs/emacs" repo))))
    (unless (and repo emacs-dir (file-directory-p emacs-dir))
      (princ "Usage: emacs --batch --script check.el -- --repo <dir> [--emacs-config <dir>] [--static-only]\n")
      (kill-emacs 1))
    (let ((errors (append (geo-check-modular-layout emacs-dir)
                          (geo-check-keybindings-parity emacs-dir)
                          (geo-check-meow-macros emacs-dir)
                          (geo-check-readme-links repo)
                          (when (and (not static-only) emacs-config)
                            (geo-check-runtime emacs-dir emacs-config)))))
      (if errors
          (progn
            (dolist (err errors)
              (princ (format "FAIL: %s\n" err)))
            (kill-emacs 1))
        (princ "CHECK_OK\n")))))

(geo-check-main)

(provide 'check)
;;; check.el ends here
