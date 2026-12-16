;;; deus-line.el --- Minimal modal status line -*- lexical-binding: t; -*-

;;; Commentary:

;; Native minimal mode-line for DeusEmachina at the bottom of each window:
;; - Surface (`ui.el`): darker quiet strip (`60%` `bg-dim` over `bg-main`) on the
;;   active window with balanced vertical padding and zero borders; unfocused
;;   splits recede onto a darker `25%` strip.
;; - Left: fixed-slot Polygon Progression Meow state (`○' normal, `△' insert,
;;   `◇' motion, `⬠' keypad, `⬡' beacon), subdued 2px vertical RO/MOD/RW hairline,
;;   `buffer-name', and dimmed `Mode · project <branch> ▴A▿D' context.
;; - Right (`mode-line-format-right-align'): transient macro dot & `iedit' count,
;;   capture/sheet/words context, Flymake counters (silent when clean, Octicon
;;   sync while checking), and `line:col:scroll'.

;;; Code:

(require 'cl-lib)

(defvar flymake-mode-line-counters)
(defvar iedit-occurrences-overlays)

(declare-function nerd-icons-mdicon "nerd-icons" (icon-name &rest args))
(declare-function nerd-icons-octicon "nerd-icons" (icon-name &rest args))
(declare-function pdf-cache-number-of-pages "pdf-cache" ())
(declare-function pdf-view-current-page "pdf-view" (&optional window))
(declare-function project-root "project" (project))

(defgroup deus-line nil
  "Minimal modal status line for DeusEmachina."
  :group 'mode-line)

;;; Faces

(defface deus-line-buffer-name
  '((t :weight semibold))
  "Face for the buffer name in an active `deus-line'.")

(defface deus-line-position
  '((t :weight regular))
  "Face for `line:col:scroll' coordinates in an active `deus-line'.")

(defface deus-line-faded
  '((t :inherit shadow))
  "Face for secondary text and inactive elements in `deus-line'.")

(defface deus-line-faint
  '((t :inherit shadow))
  "Face for subtle prefixes, middot separators, and dimmed metadata in `deus-line'.")

(defface deus-line-symbol-faded
  '((t :inherit deus-line-faded))
  "Face for inactive Polygon Progression mode symbols in `deus-line'.")

(defface deus-line-italic-faded
  '((t :inherit deus-line-faded :slant italic))
  "Italic faded face for inactive VC branch names and metadata in `deus-line'.")

(defface deus-line-status-rw
  '((t :inherit shadow))
  "Face for the clean read-write vertical hairline in `deus-line'.")

(defface deus-line-status-mod
  '((t :inherit error))
  "Face for the modified vertical hairline in `deus-line'.")

(defface deus-line-status-ro
  '((t :inherit font-lock-type-face))
  "Face for the read-only vertical hairline in `deus-line'.")

(defface deus-line-status-inactive
  '((t :inherit shadow))
  "Face for the inactive window vertical hairline in `deus-line'.")

(defface deus-line-status-narrow
  '((t :inherit font-lock-type-face :weight semibold))
  "Face for the narrowed indicator `nrw' in `deus-line'.")

(defface deus-line-macro
  '((t :inherit error :weight bold))
  "Face for macro recording dot badge in `deus-line'.")

(defface deus-line-iedit
  '((t :inherit font-lock-constant-face :weight semibold))
  "Face for active iedit occurrence count in `deus-line'.")

(defface deus-line-meow-normal
  '((t :inherit font-lock-keyword-face))
  "Face for Meow Normal symbol `○' in `deus-line'.")

(defface deus-line-meow-insert
  '((t :inherit success))
  "Face for Meow Insert symbol `△' in `deus-line'.")

(defface deus-line-meow-motion
  '((t :inherit font-lock-type-face))
  "Face for Meow Motion symbol `◇' in `deus-line'.")

(defface deus-line-meow-keypad
  '((t :inherit warning))
  "Face for Meow Keypad symbol `⬠' in `deus-line'.")

(defface deus-line-meow-beacon
  '((t :inherit font-lock-constant-face))
  "Face for Meow Beacon symbol `⬡' in `deus-line'.")

(defface deus-line-vc-branch
  '((t :inherit font-lock-keyword-face :slant italic))
  "Face for the VCS branch name in `deus-line'.")

(defface deus-line-vc-edited
  '((t :inherit warning :weight bold))
  "Face for VCS modified indicator `+' in `deus-line'.")

(defface deus-line-vc-conflict
  '((t :inherit font-lock-builtin-face :weight bold))
  "Face for VCS conflict/removed indicator `!' in `deus-line'.")

(defface deus-line-check-ok
  '((t :inherit success))
  "Face for clean Flymake status in `deus-line'.")

(defface deus-line-check-error
  '((t :inherit error :weight bold))
  "Face for Flymake error count in `deus-line'.")

(defface deus-line-check-warning
  '((t :inherit warning :weight bold))
  "Face for Flymake warning count in `deus-line'.")

(defface deus-line-check-note
  '((t :inherit font-lock-type-face))
  "Face for Flymake note count in `deus-line'.")

;;; Padding & Window State

;; 29px height at 72% ascent yields 21px ascent + 8px descent, matching
;; Noto Sans Math's 8px descent so FreeSans (△) and Noto Sans Math both lock
;; `window-mode-line-height' to 29px across all states.
(defconst deus-line--pad
  (propertize " " 'display '(space :width (0) :height (29) :ascent 72))
  "Zero-width vertical cushion giving the bar balanced top/bottom padding.")

(defun deus-line--active-p ()
  "Return non-nil when the current mode-line window and frame are active."
  (and (mode-line-window-selected-p)
       (not (eq (frame-focus-state) nil))))

(defun deus-line--face (face &optional active-only)
  "Return FACE when window is active, or `deus-line-faded' unless ACTIVE-ONLY."
  (if (deus-line--active-p)
      face
    (if active-only face 'deus-line-faded)))

(defun deus-line--symbol-face (face)
  "Return symbol FACE when window is active, or a faded variant."
  (if (deus-line--active-p)
      face
    (if-let* (((eq face 'deus-line-meow-insert))
              (fg (face-foreground 'deus-line-symbol-faded nil t)))
        (list :inherit 'deus-line-meow-insert :foreground fg)
      'deus-line-symbol-faded)))

;;; Left Segments

(defconst deus-line--meow-states
  '((normal "○" . deus-line-meow-normal)
    (insert "△" . deus-line-meow-insert)
    (motion "◇" . deus-line-meow-motion)
    (keypad "⬠" . deus-line-meow-keypad)
    (beacon "⬡" . deus-line-meow-beacon))
  "Polygon Progression `(STATE GLYPH . FACE)' table for Meow indicators.")

(defvar deus-line--meow-slot-cache (make-hash-table :test 'eq :weakness 'key)
  "Per-frame cache mapping FRAME to `(FONT-KEY . GLYPH-PADS-ALIST)'.")

;; Noto Sans Math is proportional (`⬡' 826, `○' 838, `⬠' 872, `◇' 938 UPM),
;; and FreeSans (`△') has its own metrics, so bare glyphs shift following
;; mode-line items horizontally on state changes.  Measure each glyph in
;; `(FACE mode-line)' so `:height 0.96' applies, then center its ink bounds
;; inside one fixed even-pixel slot.
(defun deus-line--meow-slots ()
  "Return cached per-frame `(GLYPH LEFT-PAD . RIGHT-PAD)' pixel spacers."
  (when (display-graphic-p)
    (let* ((frame (selected-frame))
           (key (list (face-font 'mode-line frame)
                      (face-font 'deus-line-meow-normal frame)
                      (face-font 'deus-line-meow-insert frame)))
           (cached (gethash frame deus-line--meow-slot-cache)))
      (if (and cached (equal (car cached) key))
          (cdr cached)
        (let ((metrics
               (mapcar
                (lambda (entry)
                  (let* ((glyph (cadr entry))
                         (face (cddr entry))
                         (sample (propertize glyph 'face (list face 'mode-line)))
                         (font (ignore-errors (font-at 0 nil sample)))
                         (gv (and font (ignore-errors (font-get-glyphs font 0 1 glyph))))
                         (g (and (vectorp gv) (> (length gv) 0) (aref gv 0)))
                         (adv (if g (aref g 4) (string-pixel-width sample)))
                         (lb (if g (aref g 5) 0))
                         (rb (if g (aref g 6) adv)))
                    (list glyph adv lb rb)))
                deus-line--meow-states)))
          (when (seq-every-p (lambda (m) (> (nth 1 m) 0)) metrics)
            (let* ((max-adv (apply #'max (mapcar (lambda (m) (nth 1 m)) metrics)))
                   (slot-w (+ max-adv (logand max-adv 1)))
                   (target-mid (/ slot-w 2.0))
                   (make-pad (lambda (px)
                               (if (> px 0)
                                   (propertize " " 'display `(space :width (,px)))
                                 "")))
                   (table
                    (mapcar
                     (lambda (m)
                       (pcase-let* ((`(,glyph ,adv ,lb ,rb) m)
                                    (ink-mid (/ (+ lb rb) 2.0))
                                    (left (max 0 (min (- slot-w adv)
                                                      (floor (- target-mid ink-mid)))))
                                    (right (- slot-w adv left)))
                         (cons glyph (cons (funcall make-pad left)
                                           (funcall make-pad right)))))
                     metrics)))
              (puthash frame (cons key table) deus-line--meow-slot-cache)
              table)))))))

(defun deus-line--meow ()
  "Render the active Meow state centered inside a fixed-width slot."
  (let* ((state (and (bound-and-true-p meow-mode)
                     (bound-and-true-p meow--current-state)))
         (entry (assq state deus-line--meow-states))
         (glyph (if entry (cadr entry) "○"))
         (face (if entry
                   (deus-line--symbol-face (cddr entry))
                 'deus-line-symbol-faded))
         (rendered (propertize glyph 'face face))
         (pads (cdr (assoc glyph (deus-line--meow-slots)))))
    (if pads
        (concat (car pads) rendered (cdr pads))
      rendered)))

(defun deus-line--icon (name face &optional fallback family)
  "Render icon NAME in FAMILY (`md' or `oct') with FACE, or FALLBACK."
  (let ((fn (if (eq family 'oct) #'nerd-icons-octicon #'nerd-icons-mdicon)))
    (if (fboundp fn)
        (funcall fn name :face face :v-adjust 0.0)
      (propertize (or fallback "") 'face face))))

(defun deus-line--live ()
  "Render transient macro recording dot or iedit occurrence count."
  (let* ((macro-face (deus-line--face 'deus-line-macro))
         (iedit-face (deus-line--face 'deus-line-iedit))
         (macro (when defining-kbd-macro
                  (deus-line--icon "nf-md-circle_medium" macro-face "●")))
         (iedit (when (and (bound-and-true-p iedit-mode)
                           (bound-and-true-p iedit-occurrences-overlays))
                  (concat (deus-line--icon "nf-md-find_replace" iedit-face)
                          (propertize (format " %d" (length iedit-occurrences-overlays))
                                      'face iedit-face))))
         (items (seq-filter #'identity (list macro iedit))))
    (when items
      (string-join items "  "))))

(defvar-local deus-line--project-cache nil
  "Cached project directory name for the current buffer.")

(defvar-local deus-line--vc-cache nil
  "Cached `(BRANCH STATE ADDED DELETED)' list for the current buffer.")

(defun deus-line--git-numstat (file)
  "Return `(ADDED . DELETED)' line counts against HEAD for FILE, or nil."
  (when (and file (file-exists-p file))
    (ignore-errors
      (let* ((default-directory (file-name-directory file))
             (rel (file-relative-name file))
             (lines (process-lines "git" "diff" "HEAD" "--numstat" "--" rel))
             (line (car lines)))
        (when (and line (string-match "\\`\\([0-9]+\\)\t\\([0-9]+\\)\t" line))
          (cons (string-to-number (match-string 1 line))
                (string-to-number (match-string 2 line))))))))

(defun deus-line--context-refresh (&rest _)
  "Refresh cached project name and VC branch/state/diff off redisplay."
  (setq deus-line--project-cache
        (when-let* ((proj (ignore-errors (project-current nil))))
          (file-name-nondirectory (directory-file-name (project-root proj)))))
  (when-let* ((file (buffer-file-name (buffer-base-buffer))))
    (setq deus-line--vc-cache
          (when-let* ((backend (ignore-errors (vc-backend file))))
            (let* ((branch (or (and (eq backend 'Git)
                                    (require 'vc-git nil t)
                                    (fboundp 'vc-git--symbolic-ref)
                                    (vc-git--symbolic-ref file))
                               (and (boundp 'vc-mode)
                                    (stringp vc-mode)
                                    (string-match "[:@-]\\(.+\\)\\'" vc-mode)
                                    (match-string 1 vc-mode))
                               "HEAD"))
                   (st (ignore-errors (vc-state file backend)))
                   (diff (and (eq backend 'Git) (deus-line--git-numstat file))))
              (list branch st (or (car diff) 0) (or (cdr diff) 0)))))))

(defun deus-line--dirvish-side-p ()
  "Return non-nil when the current window holds a `dirvish-side' sidebar."
  (and (derived-mode-p 'dired-mode)
       (or (string-prefix-p " *SIDE ::" (buffer-name))
           (eq (window-parameter nil 'window-side) 'left))))

(defun deus-line--status-bar ()
  "Render a subdued 2px vertical hairline for RO / MOD / RW state."
  (let* ((active (deus-line--active-p))
         (side (deus-line--dirvish-side-p))
         (face (cond ((not active) 'deus-line-status-inactive)
                     ((and buffer-read-only (not side)) 'deus-line-status-ro)
                     ((buffer-modified-p) 'deus-line-status-mod)
                     (t 'deus-line-status-rw))))
    (if (display-graphic-p)
        (propertize " " 'display '(space :width (2) :height (14) :ascent 82) 'face face)
      (propertize "│" 'face face))))

(defconst deus-line--mode-aliases
  '((emacs-lisp-mode . "Elisp")
    (lisp-interaction-mode . "Elisp")
    (lisp-mode . "Lisp")
    (dired-mode . "Dired")
    (fundamental-mode . "Fundamental")
    (org-mode . "Org")
    (magit-status-mode . "Magit")
    (go-ts-mode . "Go")
    (go-mod-ts-mode . "GoMod")
    (rust-ts-mode . "Rust")
    (zig-ts-mode . "Zig")
    (python-ts-mode . "Python")
    (ruby-ts-mode . "Ruby")
    (ruby-mode . "Ruby")
    (typescript-ts-mode . "TypeScript")
    (tsx-ts-mode . "TSX")
    (js-ts-mode . "JavaScript")
    (c-ts-mode . "C")
    (c++-ts-mode . "C++")
    (nix-ts-mode . "Nix")
    (bash-ts-mode . "Shell")
    (fish-mode . "Fish")
    (markdown-mode . "Markdown")
    (gfm-mode . "Markdown")
    (templ-ts-mode . "Templ")
    (web-mode . "Web"))
  "Concise major-mode labels.")

(defun deus-line--major-mode ()
  "Render concise major-mode label without minor lighter suffixes."
  (or (alist-get major-mode deus-line--mode-aliases)
      (let* ((raw (string-trim (format-mode-line mode-name)))
             (clean (car (split-string raw "/"))))
        (unless (string-empty-p clean) clean))))

(defun deus-line--vc-context (name special)
  "Render `project <branch-icon> branch ▴A▿D' for the `deus-line' metadata slot."
  (let* ((proj (and (not special)
                    deus-line--project-cache
                    (not (equal name deus-line--project-cache))
                    deus-line--project-cache))
         (entry (and (not special)
                     (or deus-line--vc-cache
                         (and (buffer-file-name)
                              (stringp (bound-and-true-p vc-mode))
                              (progn (deus-line--context-refresh) deus-line--vc-cache)))))
         (branch (nth 0 entry))
         (st (nth 1 entry))
         (added (or (nth 2 entry) 0))
         (deleted (or (nth 3 entry) 0))
         (icon (deus-line--icon "nf-md-source_branch" 'deus-line-faint "⎇"))
         (diff-str (cond
                    ((> (+ added deleted) 0)
                     (concat " "
                             (when (> added 0) (format "▴%d" added))
                             (when (> deleted 0) (format "▿%d" deleted))))
                    ((memq st '(conflict removed missing)) " !")
                    ((memq st '(edited added needs-update needs-merge)) " +")
                    (t ""))))
    (cond
     ((and proj branch)
      (concat (propertize (concat proj " ") 'face 'deus-line-faint)
              icon
              (propertize (concat " " branch diff-str) 'face 'deus-line-faint)))
     (branch
      (concat icon
              (propertize (concat " " branch diff-str) 'face 'deus-line-faint)))
     (proj (propertize proj 'face 'deus-line-faint)))))

(defun deus-line--buffer ()
  "Render `buffer-name  Mode · project <branch-icon> branch ▴A▿D'."
  (let* ((active (deus-line--active-p))
         (side (deus-line--dirvish-side-p))
         (special (or side (derived-mode-p 'org-agenda-mode 'org-capture-mode)))
         (name (cond (side "Files")
                     ((derived-mode-p 'org-agenda-mode) "Agenda")
                     ((derived-mode-p 'org-capture-mode) "Capture")
                     (t (buffer-name))))
         (mode (when-let* ((m (deus-line--major-mode)))
                 (propertize m 'face 'deus-line-faint)))
         (nrw (when (buffer-narrowed-p)
                (propertize "nrw" 'face (deus-line--face 'deus-line-status-narrow))))
         (vc (unless side (deus-line--vc-context name special)))
         (lsp (when (and (not side) (bound-and-true-p eglot--managed-mode))
                (propertize "lsp" 'face 'deus-line-faint)))
         (items (seq-filter (lambda (s) (and s (not (string-empty-p s))))
                            (list mode nrw vc lsp)))
         (meta (when items
                 (concat (propertize "  " 'face 'deus-line-faint)
                         (string-join items (propertize " · " 'face 'deus-line-faint))))))
    (concat (propertize name 'face (if active 'deus-line-buffer-name 'deus-line-faded))
            (or meta ""))))

;;; Right Segments

(defun deus-line--position ()
  "Render `line:col:scroll' coordinates or PDF page count."
  (let ((face (if (deus-line--active-p) 'deus-line-position 'deus-line-faint)))
    (cond
     ((derived-mode-p 'pdf-view-mode)
      (when-let* ((cur (ignore-errors (pdf-view-current-page)))
                  (total (ignore-errors (pdf-cache-number-of-pages))))
        (propertize (format "Page %d/%d" cur total) 'face face)))
     ((or (derived-mode-p 'org-agenda-mode 'org-capture-mode)
          (deus-line--dirvish-side-p))
      "")
     (t
      (let ((coord (string-trim (format-mode-line "%l:%c")))
            (scroll (string-trim (format-mode-line "%p"))))
        (propertize (concat coord ":" scroll) 'face face))))))

(with-eval-after-load 'flymake
  (customize-set-variable 'flymake-suppress-zero-counters t)
  (customize-set-variable 'flymake-mode-line-counter-format
                          '("" flymake-mode-line-error-counter
                            flymake-mode-line-warning-counter
                            flymake-mode-line-note-counter ""))
  (customize-set-variable 'flymake-mode-line-format
                          '(" " flymake-mode-line-counters)))

(defun deus-line--flymake ()
  "Render Flymake counters and Set B Octicon busy cue; silent when clean."
  (when (bound-and-true-p flymake-mode)
    (let* ((active (deus-line--active-p))
           (running (and (fboundp 'flymake-running-backends)
                         (flymake-running-backends)))
           (reported (and (fboundp 'flymake-reporting-backends)
                          (flymake-reporting-backends)))
           (counters (string-trim (format-mode-line flymake-mode-line-counters))))
      (cond
       ((not (string-empty-p counters))
        (if active counters (propertize counters 'face 'deus-line-faded)))
       ((and running (cl-set-difference running reported))
        (deus-line--icon "nf-oct-sync" 'deus-line-faint "..." 'oct))))))

(defun deus-line--capture-hint ()
  "Render save/cancel keys inside `org-capture-mode'."
  (when (derived-mode-p 'org-capture-mode)
    (propertize "C-c C-c save · C-c C-k cancel" 'face 'deus-line-italic-faded)))

(defun deus-line--sheet ()
  "Render the active worksheet tab name and index in `deus-sheet-mode'."
  (when (bound-and-true-p deus-sheet-current)
    (let* ((names (bound-and-true-p deus-sheet-names))
           (idx (and names (cl-position deus-sheet-current names :test #'equal)))
           (label (if (and idx (> (length names) 1))
                      (format "%s [%d/%d]" deus-sheet-current (1+ idx) (length names))
                    deus-sheet-current)))
      (propertize label 'face 'deus-line-faint))))

(defun deus-line--words ()
  "Render Org/Markdown word count and writing goal progress when non-empty."
  (when (and (derived-mode-p 'org-mode 'markdown-mode)
             (fboundp 'deus-modeline-words))
    (let ((words (deus-modeline-words)))
      (unless (string-empty-p words) words))))

(defun deus-line--right ()
  "Join right-side `deus-line' context, Flymake counters, and cursor position."
  (if (deus-line--dirvish-side-p)
      (propertize "? help" 'face 'deus-line-faint)
    (let* ((non-empty (lambda (s) (and s (not (string-empty-p s)))))
           (ctx-items (seq-filter non-empty
                                  (list (deus-line--capture-hint)
                                        (deus-line--sheet)
                                        (deus-line--words))))
           (ctx (when ctx-items
                  (string-join ctx-items (propertize " · " 'face 'deus-line-faint))))
           (groups (seq-filter non-empty
                               (list (deus-line--live) ctx (deus-line--flymake) (deus-line--position)))))
      (if groups
          (string-join groups "  ")
        ""))))

(defconst deus-line--format
  `((:eval (if (display-graphic-p) "  " " "))
    (:eval (when (display-graphic-p) deus-line--pad))
    (:eval (deus-line--meow))
    (:eval (if (display-graphic-p) "  " " "))
    (:eval (deus-line--status-bar))
    (:eval (if (display-graphic-p) "  " " "))
    (:eval (deus-line--buffer))
    "  "
    mode-line-format-right-align
    (:eval (deus-line--right))
    (:eval (if (display-graphic-p) "  " " ")))
  "Compiled `mode-line-format' specification for `deus-line-mode'.")

(defun deus-line--refresh-focus (&rest _)
  "Redraw mode-lines when frame focus changes."
  (force-mode-line-update t))

;;;###autoload
(define-minor-mode deus-line-mode
  "Toggle `deus-line', the minimal modal mode-line for DeusEmachina."
  :global t
  :group 'mode-line
  (if deus-line-mode
      (progn
        (line-number-mode 1)
        (column-number-mode 1)
        (setq-default mode-line-format deus-line--format)
        (dolist (buf (buffer-list))
          (with-current-buffer buf
            (deus-line--context-refresh)
            (when (and (local-variable-p 'mode-line-format) mode-line-format)
              (setq mode-line-format deus-line--format))))
        (add-hook 'find-file-hook #'deus-line--context-refresh)
        (add-hook 'after-save-hook #'deus-line--context-refresh)
        (add-hook 'vc-checkin-hook #'deus-line--context-refresh)
        (add-hook 'dired-mode-hook #'deus-line--context-refresh)
        (with-eval-after-load 'magit
          (add-hook 'magit-post-refresh-hook #'deus-line--context-refresh))
        (add-function :after after-focus-change-function #'deus-line--refresh-focus)
        (dolist (hook '(embark-collect-mode-hook pdf-annot-list-mode-hook))
          (add-hook hook #'mode-line-invisible-mode))
        (force-mode-line-update t))
    (remove-hook 'find-file-hook #'deus-line--context-refresh)
    (remove-hook 'after-save-hook #'deus-line--context-refresh)
    (remove-hook 'vc-checkin-hook #'deus-line--context-refresh)
    (remove-hook 'dired-mode-hook #'deus-line--context-refresh)
    (remove-hook 'magit-post-refresh-hook #'deus-line--context-refresh)
    (remove-function after-focus-change-function #'deus-line--refresh-focus)
    (force-mode-line-update t)))

(deus-line-mode 1)

(provide 'deus-line)
;;; deus-line.el ends here
