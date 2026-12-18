;;; writing.el --- Prose drafting, typography, and novel workspace -*- lexical-binding: t -*-

;;; Commentary:

;; Writing environment for Org/Markdown prose and multi-file Binder novels:
;; prose-only word counting with session/novel totals, focus/typo/logos/olivetti
;; distractions-free framing, Harper Eglot linting, smooth typewriter recentering,
;; IBM Plex Serif mixed-pitch prose, Hemingway forward-only drafting,
;; palimpsest cuttings, WordNet thesaurus/dictionary, org-remark marginalia,
;; and dynamic multi-novel Binder project syncing.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(add-hook 'org-mode-hook #'visual-line-mode)

;;; Prose Word Counter & Session Goals

(defvar-local geo-word-count nil)
(defvar-local geo-word-key nil)
(defvar-local geo-word-start nil)
(defvar-local geo-word-added 0)
(defvar-local geo--saved-word-count nil)
(defvar geo-word-goal nil)
(defvar geo-word-session 0)
(defvar geo-words-banked 0)
(defvar geo-novel-words-banked nil
  "Alist mapping normalized novel root directories to banked session words.")
(defvar geo-word-progress 0)

(defun geo--writing-buffer-p ()
  "Return non-nil when the current buffer is a prose writing buffer."
  (derived-mode-p 'org-mode 'markdown-mode 'gfm-mode))

(defun geo--format-words (n)
  "Format integer N with thousands separators and a `w' suffix."
  (let* ((neg (< n 0))
         (digits (number-to-string (abs n)))
         (len (length digits))
         (parts nil)
         (i len))
    (while (> i 0)
      (let ((start (max 0 (- i 3))))
        (push (substring digits start i) parts)
        (setq i start)))
    (concat (if neg "-" "") (string-join parts ",") "w")))

(defun geo-prose-word-count (&optional beg end)
  "Count prose words between BEG and END, skipping markup and non-prose blocks.
Skips Org `#+...' keyword lines, `:PROPERTIES:' and `:LOGBOOK:' drawers,
`# ...' comment lines, `#+begin_src ... #+end_src' blocks, and counts only
the description part of `[[url][desc]]' Org links."
  (let ((start (or beg (point-min)))
        (finish (or end (point-max)))
        (src-buf (current-buffer)))
    (save-match-data
      (with-temp-buffer
        (insert-buffer-substring src-buf start finish)
        ;; Strip #+begin_src ... #+end_src blocks.
        (goto-char (point-min))
        (while (re-search-forward "^[ \t]*#\\+begin_src\\b" nil t)
          (let ((block-start (line-beginning-position)))
            (if (re-search-forward "^[ \t]*#\\+end_src\\b.*$" nil t)
                (delete-region block-start (min (point-max) (1+ (line-end-position))))
              (delete-region block-start (point-max)))))
        ;; Strip :PROPERTIES: and :LOGBOOK: drawers.
        (goto-char (point-min))
        (let ((case-fold-search t))
          (while (re-search-forward "^[ \t]*:\\(?:PROPERTIES\\|LOGBOOK\\):[ \t]*$" nil t)
            (let ((drawer-start (line-beginning-position)))
              (if (re-search-forward "^[ \t]*:END:[ \t]*$" nil t)
                  (delete-region drawer-start (min (point-max) (1+ (line-end-position))))
                (delete-region drawer-start (point-max))))))
        ;; Strip Org #+... keyword lines and # ... comment lines.
        (goto-char (point-min))
        (delete-matching-lines "^[ \t]*#\\(?:\\+\\|[ \t]\\|$\\)")
        ;; Replace [[url][desc]] with desc, and bare [[url]] with empty string.
        (goto-char (point-min))
        (while (re-search-forward "\\[\\[[^][]*\\]\\[\\([^][]*\\)\\]\\]" nil t)
          (replace-match "\\1" t nil))
        (goto-char (point-min))
        (while (re-search-forward "\\[\\[[^][]*\\]\\]" nil t)
          (replace-match "" t nil))
        (count-words (point-min) (point-max))))))

(defun geo--novel-root-key ()
  "Return normalized novel root path for the current buffer, or nil."
  (when-let* ((root (and (fboundp 'geo-novel-root) (geo-novel-root))))
    (file-name-as-directory (file-truename root))))

(defun geo-session-words ()
  "Return words added since the writing goal was set.
When inside a Binder novel, scope the count to buffers in that novel."
  (let ((novel (geo--novel-root-key)))
    (+ (if novel
           (or (alist-get novel geo-novel-words-banked 0 nil #'equal) 0)
         geo-words-banked)
       (seq-reduce
        (lambda (sum buffer)
          (with-current-buffer buffer
            (if (and (geo--writing-buffer-p)
                     (eql (car geo-word-start) geo-word-session)
                     (or (null novel)
                         (equal novel (geo--novel-root-key))))
                (+ sum geo-word-added)
              sum)))
        (buffer-list) 0))))

(defun geo-count-words (&optional force)
  "Recount the current writing buffer's prose words when text or narrowing changed.
With FORCE, recount anyway."
  (when (geo--writing-buffer-p)
    (let ((key (list (buffer-modified-tick) (point-min) (point-max))))
      (when (or force (not (equal key geo-word-key)))
        (let ((total (save-restriction (widen) (geo-prose-word-count))))
          (unless (eql (car geo-word-start) geo-word-session)
            (setq geo-word-start (cons geo-word-session total)))
          (when (null geo--saved-word-count)
            (setq geo--saved-word-count total))
          (setq geo-word-key key
                geo-word-count (geo-prose-word-count (point-min) (point-max))
                geo-word-added (- total (cdr geo-word-start))
                geo-word-progress (geo-session-words)))
        (force-mode-line-update)))))

(defun geo-bank-words ()
  "Keep a killed writing buffer's added words in the session total."
  (when (and (geo--writing-buffer-p)
             (eql (car geo-word-start) geo-word-session))
    (cl-incf geo-words-banked geo-word-added)
    (when-let* ((novel (geo--novel-root-key)))
      (cl-incf (alist-get novel geo-novel-words-banked 0 nil #'equal)
               geo-word-added))))

(defun geo--init-saved-word-count ()
  "Record initial prose word count when opening a writing file."
  (when (geo--writing-buffer-p)
    (setq geo--saved-word-count
          (save-restriction (widen) (geo-prose-word-count)))))

(defun geo--record-saved-word-count ()
  "Record net prose word delta to persistent writing history on save."
  (when (and buffer-file-name (geo--writing-buffer-p))
    (let* ((new-count (save-restriction (widen) (geo-prose-word-count)))
           (prev-count (or geo--saved-word-count new-count))
           (delta (- new-count prev-count))
           (novel (if-let* ((root (and (fboundp 'geo-novel-root) (geo-novel-root))))
                      (file-name-nondirectory (directory-file-name root))
                    "Notes")))
      (setq geo--saved-word-count new-count)
      (when (and (/= delta 0)
                 (fboundp 'geo-writing-history-record))
        (geo-writing-history-record novel delta)))))

(run-with-idle-timer 0.3 t #'geo-count-words)
(add-hook 'kill-buffer-hook #'geo-bank-words)
(add-hook 'find-file-hook #'geo--init-saved-word-count)
(add-hook 'after-save-hook #'geo--record-saved-word-count)

(defun geo-writing-goal (words)
  "Start a writing session that aims to add WORDS words; 0 ends it."
  (interactive (list (read-number "Words to write this session (0 to stop): "
                                  (or geo-word-goal 1000))))
  (setq geo-word-goal (and (> words 0) words)
        geo-word-session (1+ geo-word-session)
        geo-words-banked 0
        geo-novel-words-banked nil
        geo-word-progress 0)
  (geo-count-words t))

(defun geo-modeline-words ()
  "Return the prose word count, optional novel total, and session goal progress."
  (if (not geo-word-count)
      ""
    (let* ((active (or (not (fboundp 'geoline--active-p))
                       (geoline--active-p)))
           (base-face (if active 'geoline-faint 'geoline-faded))
           (novel-total (and (fboundp 'geo-novel-root)
                             (geo-novel-root)
                             (fboundp 'geo-novel-total-words)
                             (geo-novel-total-words)))
           (count-str (if novel-total
                          (format "%s · %s"
                                  (geo--format-words geo-word-count)
                                  (geo--format-words novel-total))
                        (geo--format-words geo-word-count))))
      (concat
       (propertize count-str 'face base-face)
       (when geo-word-goal
         (propertize (format " %+d/%d" geo-word-progress geo-word-goal)
                     'face (if (and active (>= geo-word-progress geo-word-goal))
                               'geo-salient
                             base-face)))))))

;;; Focus, Typo, Olivetti & Logos Framing

(use-package focus
  :commands focus-mode
  :custom
  (focus-mode-to-thing '((org-mode . paragraph)
                         (markdown-mode . paragraph)
                         (text-mode . paragraph)
                         (prog-mode . defun)))
  (focus-update-idle-delay 0.15)
  :config
  ;; Preserve Org's `C-c C-q' (`org-set-tags-command').
  (keymap-unset focus-mode-map "C-c C-q" t))

(defun geo-typo-disable-in-org ()
  "Return non-nil when `typo-mode' electricity should be suppressed in Org.
Skips `- ' list bullets, `---' horizontal rules, `|' tables, `<...>'
timestamps, `#+...' keywords, drawers, and `#+begin_src'/code/verbatim."
  (when (derived-mode-p 'org-mode)
    (let ((line (buffer-substring-no-properties
                 (line-beginning-position) (line-end-position)))
          (col (- (point) (line-beginning-position))))
      (or (string-match-p "\\`[ \t]*[-+*] \\|\\`[ \t]*[-+*]\\'" line)
          (string-match-p "\\`[ \t]*--+" line)
          (string-match-p "\\`[ \t]*|" line)
          (string-match-p "\\`[ \t]*#\\+" line)
          (string-match-p "\\`[ \t]*:[A-Za-z0-9_-]+:[ \t]*\\'" line)
          (and (fboundp 'org-at-timestamp-p) (org-at-timestamp-p 'lax))
          (and (fboundp 'org-in-src-block-p) (org-in-src-block-p))
          (and (fboundp 'org-at-property-p) (org-at-property-p))
          (and (fboundp 'org-in-regexp)
               (or (org-in-regexp "<[^>\n]+>")
                   (org-in-regexp "[~=][^~\n=]+[~=]")))))))

(use-package typo
  :commands typo-mode
  :config
  (add-to-list 'typo-disable-electricity-functions #'geo-typo-disable-in-org))

(use-package olivetti
  :commands olivetti-mode
  :custom
  (olivetti-body-width 88)
  (olivetti-minimum-body-width 72)
  (olivetti-style nil))

(use-package logos
  :bind (("C-x ]" . logos-forward-page-dwim)
         ("C-x [" . logos-backward-page-dwim))
  :custom
  (logos-outlines-are-pages t)
  (logos-outline-regexp-alist
   '((org-mode . "^\\*+ +")
     (markdown-mode . "^#+ +")
     (t . "^L")))
  (logos-hide-buffer-boundaries t)
  (logos-hide-fringe nil)
  (logos-olivetti t))

(add-hook 'nov-mode-hook #'olivetti-mode)

;;; Prose Linting, Typewriter Scroll & Writing Mode

(define-minor-mode geo-prose-lint-mode
  "Check prose with Harper (via Eglot + Flymake)."
  :lighter nil
  (if geo-prose-lint-mode
      (progn
        (flymake-mode 1)
        (when buffer-file-name
          (eglot-ensure)))
    (when-let* ((server (and (fboundp 'eglot-current-server) (eglot-current-server))))
      ;; Only shut down harper-ls when no other open buffer still uses it.
      (when (and (string-match-p
                  "harper-ls"
                  (mapconcat #'identity (process-command (jsonrpc--process server)) " "))
                 (fboundp 'eglot--managed-buffers)
                 (null (remq (current-buffer) (eglot--managed-buffers server))))
        (ignore-errors (eglot-shutdown server))))
    (flymake-mode -1)))

;; Smooth post-command recentering avoids fighting `ultra-scroll-mode' pixel
;; scrolling (unlike `scroll-margin 9999', which causes vertical jitter).
(defvar-local geo-typewriter--last-line nil)

(defun geo-typewriter--recenter ()
  "Recenter the cursor line vertically when point moves to a new line."
  (when (and geo-typewriter-mode
             (not (minibufferp))
             (eq (current-buffer) (window-buffer (selected-window))))
    (let ((line (line-number-at-pos)))
      (unless (eql line geo-typewriter--last-line)
        (setq geo-typewriter--last-line line)
        (recenter)))))

(define-minor-mode geo-typewriter-mode
  "Keep the cursor line centered vertically while writing."
  :lighter nil
  (if geo-typewriter-mode
      (progn
        (setq geo-typewriter--last-line nil)
        (add-hook 'post-command-hook #'geo-typewriter--recenter nil t)
        (geo-typewriter--recenter))
    (remove-hook 'post-command-hook #'geo-typewriter--recenter t)
    (kill-local-variable 'geo-typewriter--last-line)))

(defvar-local geo-writing--cdlatex-was-on nil)

(define-minor-mode geo-writing-mode
  "Write prose: dim all but the current paragraph, narrow cleanly with
Logos, type curly quotes and dashes, and check style with Harper."
  :lighter nil
  (let ((arg (if geo-writing-mode 1 -1)))
    (if geo-writing-mode
        (when (bound-and-true-p org-cdlatex-mode)
          (setq geo-writing--cdlatex-was-on t)
          (org-cdlatex-mode -1))
      (when geo-writing--cdlatex-was-on
        (setq geo-writing--cdlatex-was-on nil)
        (when (fboundp 'org-cdlatex-mode)
          (org-cdlatex-mode 1))))
    (focus-mode arg)
    (typo-mode arg)
    (logos-focus-mode arg)
    (geo-prose-lint-mode arg)))

;;; Serif Prose Mode (Mixed-Pitch Typography)

;; Measured OTF metrics show both `Lilex' and `IBM Plex Serif' share UPM=1000,
;; line=1.300, x=0.516, and cap=0.698; setting `:height 1.05' on the serif face
;; with `line-spacing 0.18' keeps prose airy while structural Org faces stay
;; strictly monospace in `fixed-pitch' (`Lilex').
(defconst geo-serif-fixed-faces
  '(org-table org-block org-code org-verbatim org-meta-line org-drawer
    org-special-keyword org-property-value org-checkbox
    org-level-1 org-level-2 org-level-3 org-level-4
    org-level-5 org-level-6 org-level-7 org-level-8
    org-document-title org-tag org-date
    geo-org-code-lineno-odd geo-org-code-lineno-even)
  "Structural and column-aligned Org faces kept in `fixed-pitch' under serif prose.")

(use-package mixed-pitch
  :commands mixed-pitch-mode
  :custom
  (mixed-pitch-set-height nil)
  :config
  (dolist (face geo-serif-fixed-faces)
    (add-to-list 'mixed-pitch-fixed-pitch-faces face)))

(defvar-local geo-serif-prose--cookies nil)

(define-minor-mode geo-serif-prose-mode
  "Render body prose in `geo-serif-font' while keeping Org structure monospace."
  :lighter nil
  (if geo-serif-prose-mode
      (let ((serif (or (bound-and-true-p geo-serif-font) "IBM Plex Serif")))
        (require 'mixed-pitch)
        (dolist (face geo-serif-fixed-faces)
          (add-to-list 'mixed-pitch-fixed-pitch-faces face))
        (setq-local line-spacing 0.18)
        (dolist (cookie geo-serif-prose--cookies)
          (face-remap-remove-relative cookie))
        (setq geo-serif-prose--cookies
              (list (face-remap-add-relative 'variable-pitch :family serif :height 1.05)))
        (mixed-pitch-mode 1)
        ;; `ui.el' sets `variable-pitch' to `geo-font', so `mixed-pitch-mode'
        ;; remaps `default' to `Lilex' unless we remap `default' afterward.
        (dolist (spec `((default :family ,serif :height 1.05)
                        (org-quote :family ,serif :slant italic :height 1.0)
                        (geo-org-quote-mark :family ,serif :weight bold :height 1.5)
                        (italic :family ,serif :slant italic)
                        (bold :family ,serif :weight bold)
                        (bold-italic :family ,serif :weight bold :slant italic)))
          (push (apply #'face-remap-add-relative (car spec) (cdr spec))
                geo-serif-prose--cookies))
        (jit-lock-refontify))
    (mixed-pitch-mode -1)
    (dolist (cookie geo-serif-prose--cookies)
      (face-remap-remove-relative cookie))
    (setq geo-serif-prose--cookies nil)
    (kill-local-variable 'line-spacing)
    (jit-lock-refontify)))

;;; Hemingway Forward-Only Drafting

(defconst geo-hemingway-blocked-commands
  '(delete-backward-char backward-delete-char backward-delete-char-untabify
    delete-char kill-word backward-kill-word kill-line kill-whole-line
    kill-region org-delete-backward-char org-delete-char org-kill-line
    undo undo-redo vundo
    meow-delete meow-backward-delete meow-kill meow-change
    meow-undo meow-replace)
  "Editing commands blocked while `geo-hemingway-mode' is active.")

(defun geo-hemingway--guard ()
  "Prevent backward editing, killing, or undo in `geo-hemingway-mode'."
  (when (memq this-command geo-hemingway-blocked-commands)
    (setq this-command #'ignore)
    (message "Hemingway mode: keep writing forward (SPC W h to unlock)")))

(define-minor-mode geo-hemingway-mode
  "Draft forward only by blocking delete, kill, cut, and undo commands."
  :lighter " Hem"
  (if geo-hemingway-mode
      (add-hook 'pre-command-hook #'geo-hemingway--guard nil t)
    (remove-hook 'pre-command-hook #'geo-hemingway--guard t)))

;;; Cuttings, Thesaurus, Dictionary & Marginalia

(use-package palimpsest
  :commands palimpsest-mode
  :custom
  (palimpsest-trash-file-suffix ".cuttings.org"))

(use-package synosaurus
  :commands (synosaurus-lookup synosaurus-choose-and-replace synosaurus-mode)
  :custom
  (synosaurus-backend 'synosaurus-backend-wordnet)
  (synosaurus-choose-method 'default))

(use-package wordnut
  :commands (wordnut-search wordnut-lookup-current-word))

(defun geo-org-remark-notes-file ()
  "Store remarks in `<novel>/.remarks.org' inside a Binder novel, else `marginalia.org'."
  (if-let* ((root (geo-novel-root)))
      (expand-file-name ".remarks.org" root)
    "marginalia.org"))

(use-package org-remark
  :commands (org-remark-mark org-remark-open org-remark-view-next
             org-remark-view-prev org-remark-remove org-remark-toggle
             org-remark-mode)
  :custom
  (org-remark-notes-file-name #'geo-org-remark-notes-file))

;;; Binder Multi-Novel Workspace

(use-package binder
  :commands (binder-mode binder-cd binder-add-file binder-next binder-previous
             binder-toggle-sidebar binder-toggle-notes binder-read
             binder-ensure-in-project)
  :custom
  (binder-default-file-extension "org")
  (binder-sidebar-hide-file-extensions t)
  :config
  (keymap-unset binder-mode-map "C-c '" t)
  (keymap-unset binder-mode-map "C-c ;" t))

(defun geo-novel-root ()
  "Return the Binder project directory holding this buffer's file, or nil."
  (and buffer-file-name
       (locate-dominating-file buffer-file-name ".binder.el")))

(defun geo-novel-sync-project (&rest _)
  "Sync `binder-project-directory' to the active window's novel project."
  (when-let* ((root (geo-novel-root)))
    (let ((norm-root (file-name-as-directory (file-truename root)))
          (norm-cur (and (bound-and-true-p binder-project-directory)
                         (file-name-as-directory
                          (file-truename binder-project-directory)))))
      (unless (equal norm-root norm-cur)
        (require 'binder)
        (binder-cd root)))))

(defun geo-novel-setup ()
  "Turn on Binder and writing mode in a novel's files."
  (when-let* ((root (geo-novel-root)))
    (binder-mode 1)
    (geo-novel-sync-project)
    (geo-writing-mode 1)))

(add-hook 'org-mode-hook #'geo-novel-setup)
(add-hook 'window-buffer-change-functions #'geo-novel-sync-project)
(add-hook 'find-file-hook #'geo-novel-sync-project)

(provide 'writing)
;;; writing.el ends here
