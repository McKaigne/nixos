;;; geoline.el --- Minimal modal status line -*- lexical-binding: t; -*-

;;; Commentary:

;; Native minimal mode-line for GeoMacs at the bottom of each window:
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

(defgroup geoline nil
  "Minimal modal status line for GeoMacs."
  :group 'mode-line)

;;; Faces

(defface geoline-buffer-name
  '((t :weight semibold))
  "Face for the buffer name in an active `geoline'.")

(defface geoline-position
  '((t :weight regular))
  "Face for `line:col:scroll' coordinates in an active `geoline'.")

(defface geoline-faded
  '((t :inherit shadow))
  "Face for secondary text and inactive elements in `geoline'.")

(defface geoline-faint
  '((t :inherit shadow))
  "Face for subtle prefixes, middot separators, and dimmed metadata in `geoline'.")

(defface geoline-symbol-faded
  '((t :inherit geoline-faded))
  "Face for inactive Polygon Progression mode symbols in `geoline'.")

(defface geoline-italic-faded
  '((t :inherit geoline-faded :slant italic))
  "Italic faded face for inactive VC branch names and metadata in `geoline'.")

(defface geoline-status-rw
  '((t :inherit shadow))
  "Face for the clean read-write vertical hairline in `geoline'.")

(defface geoline-status-mod
  '((t :inherit warning))
  "Face for the modified vertical hairline in `geoline'.")

(defface geoline-status-ro
  '((t :inherit font-lock-constant-face))
  "Face for the read-only vertical hairline in `geoline'.")

(defface geoline-status-inactive
  '((t :inherit shadow))
  "Face for the inactive window vertical hairline in `geoline'.")

(defface geoline-status-narrow
  '((t :inherit font-lock-type-face :weight semibold))
  "Face for the narrowed indicator `nrw' in `geoline'.")

(defface geoline-macro
  '((t :inherit error :weight bold))
  "Face for macro recording dot badge in `geoline'.")

(defface geoline-iedit
  '((t :inherit font-lock-constant-face :weight semibold))
  "Face for active iedit occurrence count in `geoline'.")

(defface geoline-meow-normal
  '((t :inherit font-lock-keyword-face))
  "Face for Meow Normal symbol `○' in `geoline'.")

(defface geoline-meow-insert
  '((t :inherit success))
  "Face for Meow Insert symbol `△' in `geoline'.")

(defface geoline-meow-motion
  '((t :inherit font-lock-type-face))
  "Face for Meow Motion symbol `◇' in `geoline'.")

(defface geoline-meow-keypad
  '((t :inherit warning))
  "Face for Meow Keypad symbol `⬠' in `geoline'.")

(defface geoline-meow-beacon
  '((t :inherit font-lock-constant-face))
  "Face for Meow Beacon symbol `⬡' in `geoline'.")

(defface geoline-vc-branch
  '((t :inherit font-lock-keyword-face :slant italic))
  "Face for the VCS branch name in `geoline'.")

(defface geoline-vc-edited
  '((t :inherit warning :weight bold))
  "Face for VCS modified indicator `+' in `geoline'.")

(defface geoline-vc-conflict
  '((t :inherit font-lock-builtin-face :weight bold))
  "Face for VCS conflict/removed indicator `!' in `geoline'.")

(defface geoline-check-ok
  '((t :inherit success))
  "Face for clean Flymake status in `geoline'.")

(defface geoline-check-error
  '((t :inherit error :weight bold))
  "Face for Flymake error count in `geoline'.")

(defface geoline-check-warning
  '((t :inherit warning :weight bold))
  "Face for Flymake warning count in `geoline'.")

(defface geoline-check-note
  '((t :inherit font-lock-type-face))
  "Face for Flymake note count in `geoline'.")

;;; Padding & Window State

;; 29px height at 72% ascent yields 21px ascent + 8px descent, matching
;; Noto Sans Math's 8px descent so FreeSans (△) and Noto Sans Math both lock
;; `window-mode-line-height' to 29px across all states.
(defconst geoline--pad
  (propertize " " 'display '(space :width (0) :height (29) :ascent 72))
  "Zero-width vertical cushion giving the bar balanced top/bottom padding.")

(defvar-local geo--header-line-padded nil
  "Last `header-line-format' value already wrapped with `geoline--pad'.")

(defun geoline--contains-pad-p (form)
  "Return non-nil when header-line FORM already contains `geoline--pad'."
  (or (eq form geoline--pad)
      (and (consp form)
           (or (geoline--contains-pad-p (car form))
               (geoline--contains-pad-p (cdr form))))))

(defun geo-pad-header-line (&rest _)
  "Lock GUI `header-line-format' height to 29px to match `geoline'."
  (when (and (display-graphic-p)
             header-line-format
             (not (derived-mode-p 'dirvish-mode))
             (not (eq header-line-format geo--header-line-padded))
             (not (geoline--contains-pad-p header-line-format)))
    (setq-local header-line-format (list geoline--pad " " header-line-format))
    (setq-local geo--header-line-padded header-line-format)))

(defun geoline--active-p ()
  "Return non-nil when the current mode-line window and frame are active."
  (and (mode-line-window-selected-p)
       (not (eq (frame-focus-state) nil))))

(defun geoline--face (face &optional active-only)
  "Return FACE when window is active, or `geoline-faded' unless ACTIVE-ONLY."
  (if (geoline--active-p)
      face
    (if active-only face 'geoline-faded)))

(defun geoline--symbol-face (face)
  "Return symbol FACE when window is active, or a faded variant."
  (if (geoline--active-p)
      face
    (if-let* (((eq face 'geoline-meow-insert))
              (fg (face-foreground 'geoline-symbol-faded nil t)))
        (list :inherit 'geoline-meow-insert :foreground fg)
      'geoline-symbol-faded)))

;;; Left Segments

(defconst geoline--meow-states
  '((normal "○" . geoline-meow-normal)
    (insert "△" . geoline-meow-insert)
    (motion "◇" . geoline-meow-motion)
    (keypad "⬠" . geoline-meow-keypad)
    (beacon "⬡" . geoline-meow-beacon))
  "Polygon Progression `(STATE GLYPH . FACE)' table for Meow indicators.")

(defvar geoline--meow-slot-cache (make-hash-table :test 'eq :weakness 'key)
  "Per-frame cache mapping FRAME to `(FONT-KEY . GLYPH-PADS-ALIST)'.")

;; Noto Sans Math is proportional (`⬡' 826, `○' 838, `⬠' 872, `◇' 938 UPM),
;; and FreeSans (`△') has its own metrics, so bare glyphs shift following
;; mode-line items horizontally on state changes.  Measure each glyph in
;; `(FACE mode-line)' so `:height 0.96' applies, then center its ink bounds
;; inside one fixed even-pixel slot.
(defun geoline--meow-slots ()
  "Return cached per-frame `(GLYPH LEFT-PAD . RIGHT-PAD)' pixel spacers."
  (when (display-graphic-p)
    (let* ((frame (selected-frame))
           (key (list (face-font 'mode-line frame)
                      (face-font 'geoline-meow-normal frame)
                      (face-font 'geoline-meow-insert frame)))
           (cached (gethash frame geoline--meow-slot-cache)))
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
                geoline--meow-states)))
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
              (puthash frame (cons key table) geoline--meow-slot-cache)
              table)))))))

(defun geoline--meow ()
  "Render the active Meow state centered inside a fixed-width slot."
  (let* ((state (and (bound-and-true-p meow-mode)
                     (bound-and-true-p meow--current-state)))
         (entry (assq state geoline--meow-states))
         (glyph (if entry (cadr entry) "○"))
         (face (if entry
                   (geoline--symbol-face (cddr entry))
                 'geoline-symbol-faded))
         (rendered (propertize glyph 'face face))
         (pads (cdr (assoc glyph (geoline--meow-slots)))))
    (if pads
        (concat (car pads) rendered (cdr pads))
      rendered)))

(defun geoline--icon (name face &optional fallback family)
  "Render icon NAME in FAMILY (`md' or `oct') with FACE, or FALLBACK."
  (let ((fn (if (eq family 'oct) #'nerd-icons-octicon #'nerd-icons-mdicon)))
    (if (fboundp fn)
        (funcall fn name :face face :v-adjust 0.0)
      (propertize (or fallback "") 'face face))))

(defun geoline--live ()
  "Render transient macro recording dot or iedit occurrence count."
  (let* ((macro-face (geoline--face 'geoline-macro))
         (iedit-face (geoline--face 'geoline-iedit))
         (macro (when defining-kbd-macro
                  (geoline--icon "nf-md-circle_medium" macro-face "●")))
         (iedit (when (and (bound-and-true-p iedit-mode)
                           (bound-and-true-p iedit-occurrences-overlays))
                  (concat (geoline--icon "nf-md-find_replace" iedit-face)
                          (propertize (format " %d" (length iedit-occurrences-overlays))
                                      'face iedit-face))))
         (items (seq-filter #'identity (list macro iedit))))
    (when items
      (string-join items "  "))))

(defvar-local geoline--project-cache nil
  "Cached project directory name for the current buffer.")

(defvar-local geoline--vc-cache nil
  "Cached `(BRANCH STATE ADDED DELETED)' list for the current buffer.")

(defun geoline--git-numstat (file)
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

(defun geoline--context-refresh (&rest _)
  "Refresh cached project name and VC branch/state/diff off redisplay."
  (setq geoline--project-cache
        (when-let* ((proj (ignore-errors (project-current nil))))
          (file-name-nondirectory (directory-file-name (project-root proj)))))
  (when-let* ((file (buffer-file-name (buffer-base-buffer))))
    (setq geoline--vc-cache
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
                   (diff (and (eq backend 'Git) (geoline--git-numstat file))))
              (list branch st (or (car diff) 0) (or (cdr diff) 0)))))))

(defun geoline--dirvish-side-p ()
  "Return non-nil when the current window holds a `dirvish-side' sidebar."
  (and (derived-mode-p 'dired-mode)
       (or (string-prefix-p " *SIDE ::" (buffer-name))
           (eq (window-parameter nil 'window-side) 'left))))

(defun geoline--status-bar ()
  "Render a subdued 2px vertical hairline for RO / MOD / RW state."
  (let* ((active (geoline--active-p))
         (side (geoline--dirvish-side-p))
         ;; Only file-visiting buffers (including indirect clones) have unsaved
         ;; edits; non-file buffers (`ghostel', `eshell', `agent-shell') stay RW.
         (modified (and (buffer-file-name (buffer-base-buffer))
                        (buffer-modified-p)))
         (face (cond ((not active) 'geoline-status-inactive)
                     ((and buffer-read-only (not side)) 'geoline-status-ro)
                     (modified 'geoline-status-mod)
                     (t 'geoline-status-rw))))
    (if (display-graphic-p)
        (propertize " " 'display '(space :width (2) :height (14) :ascent 82) 'face face)
      (propertize "│" 'face face))))

(defconst geoline--mode-aliases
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
    (d2-mode . "D2")
    (mermaid-mode . "Mermaid")
    (templ-ts-mode . "Templ")
    (typst-ts-mode . "Typst")
    (web-mode . "Web")
    (elfeed-search-mode . "Elfeed")
    (elfeed-show-mode . "Article")
    (biblio-selection-mode . "Biblio")
    (binder-sidebar-mode . "Chapters")
    (binder-notes-mode . "Draft")
    (geo-novel-organizer-mode . "Novel")
    (geo-writing-report-mode . "Prose")
    (geo-writing-history-mode . "Streak")
    (wordnut-mode . "WordNet")
    (dictionary-mode . "Dictionary"))
  "Concise major-mode labels.")

(defun geoline--major-mode ()
  "Render concise major-mode label without minor lighter suffixes."
  (or (alist-get major-mode geoline--mode-aliases)
      (let* ((raw (string-trim (format-mode-line mode-name)))
             (clean (car (split-string raw "/"))))
        (unless (string-empty-p clean) clean))))

(defun geoline--vc-context (name special)
  "Render `project <branch-icon> branch ▴A▿D' for the `geoline' metadata slot."
  (let* ((proj (and (not special)
                    geoline--project-cache
                    (not (equal name geoline--project-cache))
                    geoline--project-cache))
         (entry (and (not special)
                     (or geoline--vc-cache
                         (and (buffer-file-name)
                              (stringp (bound-and-true-p vc-mode))
                              (progn (geoline--context-refresh) geoline--vc-cache)))))
         (branch (nth 0 entry))
         (st (nth 1 entry))
         (added (or (nth 2 entry) 0))
         (deleted (or (nth 3 entry) 0))
         (icon (geoline--icon "nf-md-source_branch" 'geoline-faint "⎇"))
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
      (concat (propertize (concat proj " ") 'face 'geoline-faint)
              icon
              (propertize (concat " " branch diff-str) 'face 'geoline-faint)))
     (branch
      (concat icon
              (propertize (concat " " branch diff-str) 'face 'geoline-faint)))
     (proj (propertize proj 'face 'geoline-faint)))))

(defun geoline--buffer ()
  "Render `buffer-name  Mode · project <branch-icon> branch ▴A▿D'."
  (let* ((active (geoline--active-p))
         (side (geoline--dirvish-side-p))
         (special (or side (derived-mode-p 'org-agenda-mode 'org-capture-mode
                                           'elfeed-search-mode
                                           'geo-novel-organizer-mode
                                           'geo-writing-report-mode
                                           'geo-writing-history-mode
                                           'binder-sidebar-mode
                                           'binder-notes-mode)))
         (name (cond (side "Files")
                     ((derived-mode-p 'org-agenda-mode) "Agenda")
                     ((derived-mode-p 'org-capture-mode) "Capture")
                     ((derived-mode-p 'elfeed-search-mode) "Feeds")
                     ((derived-mode-p 'geo-novel-organizer-mode) "Organizer")
                     ((derived-mode-p 'geo-writing-report-mode) "Report")
                     ((derived-mode-p 'geo-writing-history-mode) "History")
                     ((derived-mode-p 'binder-sidebar-mode) "Binder")
                     ((derived-mode-p 'binder-notes-mode) "Chapter Notes")
                     (t (buffer-name))))
         (mode (when-let* ((m (geoline--major-mode)))
                 (propertize m 'face 'geoline-faint)))
         (nrw (when (buffer-narrowed-p)
                (propertize "nrw" 'face (geoline--face 'geoline-status-narrow))))
         (vc (unless side (geoline--vc-context name special)))
         (lsp (when (and (not side) (bound-and-true-p eglot--managed-mode))
                (propertize "lsp" 'face 'geoline-faint)))
         (items (seq-filter (lambda (s) (and s (not (string-empty-p s))))
                            (list mode nrw vc lsp)))
         (meta (when items
                 (concat (propertize "  " 'face 'geoline-faint)
                         (string-join items (propertize " · " 'face 'geoline-faint))))))
    (concat (propertize name 'face (if active 'geoline-buffer-name 'geoline-faded))
            (or meta ""))))

;;; Right Segments

(defun geoline--position ()
  "Render `line:col:scroll' coordinates or PDF page count."
  (let ((face (if (geoline--active-p) 'geoline-position 'geoline-faint)))
    (cond
     ((derived-mode-p 'pdf-view-mode)
      (when-let* ((cur (ignore-errors (pdf-view-current-page)))
                  (total (ignore-errors (pdf-cache-number-of-pages))))
        (propertize (format "Page %d/%d" cur total) 'face face)))
     ((or (derived-mode-p 'org-agenda-mode 'org-capture-mode)
          (geoline--dirvish-side-p))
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

(defun geoline--flymake ()
  "Render Flymake counters and Set B Octicon busy cue; silent when clean."
  (when (bound-and-true-p flymake-mode)
    (let* ((active (geoline--active-p))
           (running (and (fboundp 'flymake-running-backends)
                         (flymake-running-backends)))
           (reported (and (fboundp 'flymake-reporting-backends)
                          (flymake-reporting-backends)))
           (counters (string-trim (format-mode-line flymake-mode-line-counters))))
      (cond
       ((not (string-empty-p counters))
        (if active counters (propertize counters 'face 'geoline-faded)))
       ((and running (cl-set-difference running reported))
        (geoline--icon "nf-oct-sync" 'geoline-faint "..." 'oct))))))

(defun geoline--capture-hint ()
  "Render save/cancel keys inside `org-capture-mode'."
  (when (derived-mode-p 'org-capture-mode)
    (propertize "C-c C-c save · C-c C-k cancel" 'face 'geoline-italic-faded)))

(defun geoline--sheet ()
  "Render the active worksheet tab name and index in `geo-sheet-mode'."
  (when (bound-and-true-p geo-sheet-current)
    (let* ((names (bound-and-true-p geo-sheet-names))
           (idx (and names (cl-position geo-sheet-current names :test #'equal)))
           (label (if (and idx (> (length names) 1))
                      (format "%s [%d/%d]" geo-sheet-current (1+ idx) (length names))
                    geo-sheet-current)))
      (propertize label 'face 'geoline-faint))))

(defun geoline--words ()
  "Render Org/Markdown word count and writing goal progress when non-empty."
  (when (and (derived-mode-p 'org-mode 'markdown-mode)
             (fboundp 'geo-modeline-words))
    (let ((words (geo-modeline-words)))
      (unless (string-empty-p words) words))))

(defun geoline--right ()
  "Join right-side `geoline' context, Flymake counters, and cursor position."
  (if (geoline--dirvish-side-p)
      (propertize "? help" 'face 'geoline-faint)
    (let* ((non-empty (lambda (s) (and s (not (string-empty-p s)))))
           (ctx-items (seq-filter non-empty
                                  (list (geoline--capture-hint)
                                        (geoline--sheet)
                                        (geoline--words))))
           (ctx (when ctx-items
                  (string-join ctx-items (propertize " · " 'face 'geoline-faint))))
           (groups (seq-filter non-empty
                               (list (geoline--live) ctx (geoline--flymake) (geoline--position)))))
      (if groups
          (string-join groups "  ")
        ""))))

(defconst geoline--format
  `((:eval (if (display-graphic-p) "  " " "))
    (:eval (when (display-graphic-p) geoline--pad))
    (:eval (geoline--meow))
    (:eval (if (display-graphic-p) "  " " "))
    (:eval (geoline--status-bar))
    (:eval (if (display-graphic-p) "  " " "))
    (:eval (geoline--buffer))
    "  "
    mode-line-format-right-align
    (:eval (geoline--right))
    (:eval (if (display-graphic-p) "  " " ")))
  "Compiled `mode-line-format' specification for `geoline-mode'.")

(defun geoline--refresh-focus (&rest _)
  "Redraw mode-lines when frame focus changes."
  (force-mode-line-update t))

;;;###autoload
(define-minor-mode geoline-mode
  "Toggle `geoline', the minimal modal mode-line for GeoMacs."
  :global t
  :group 'mode-line
  (if geoline-mode
      (progn
        (line-number-mode 1)
        (column-number-mode 1)
        (setq-default mode-line-format geoline--format)
        (dolist (buf (buffer-list))
          (with-current-buffer buf
            (geoline--context-refresh)
            (when (and (local-variable-p 'mode-line-format) mode-line-format)
              (setq mode-line-format geoline--format))
            (geo-pad-header-line)))
        (add-hook 'find-file-hook #'geoline--context-refresh)
        (add-hook 'after-save-hook #'geoline--context-refresh)
        (add-hook 'vc-checkin-hook #'geoline--context-refresh)
        (add-hook 'dired-mode-hook #'geoline--context-refresh)
        (add-hook 'after-change-major-mode-hook #'geo-pad-header-line)
        (add-hook 'window-configuration-change-hook #'geo-pad-header-line)
        (add-hook 'buffer-list-update-hook #'geo-pad-header-line)
        (with-eval-after-load 'magit
          (add-hook 'magit-post-refresh-hook #'geoline--context-refresh))
        (with-eval-after-load 'binder
          (advice-add 'binder-sidebar-refresh :after #'geo-pad-header-line)
          (advice-add 'binder-notes-refresh :after #'geo-pad-header-line))
        (add-function :after after-focus-change-function #'geoline--refresh-focus)
        (dolist (hook '(embark-collect-mode-hook pdf-annot-list-mode-hook))
          (add-hook hook #'mode-line-invisible-mode))
        (force-mode-line-update t))
    (remove-hook 'find-file-hook #'geoline--context-refresh)
    (remove-hook 'after-save-hook #'geoline--context-refresh)
    (remove-hook 'vc-checkin-hook #'geoline--context-refresh)
    (remove-hook 'dired-mode-hook #'geoline--context-refresh)
    (remove-hook 'after-change-major-mode-hook #'geo-pad-header-line)
    (remove-hook 'window-configuration-change-hook #'geo-pad-header-line)
    (remove-hook 'buffer-list-update-hook #'geo-pad-header-line)
    (remove-hook 'magit-post-refresh-hook #'geoline--context-refresh)
    (remove-function after-focus-change-function #'geoline--refresh-focus)
    (force-mode-line-update t)))

(geoline-mode 1)

(provide 'geoline)
;;; geoline.el ends here
