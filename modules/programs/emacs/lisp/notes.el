;;; notes.el -*- lexical-binding: t -*-

;;; Org Core

(setq org-directory (directory-file-name geo-org-directory))

(defun geo-org-file (name)
  "Return the path of NAME inside the notes directory."
  (expand-file-name name org-directory))

(use-package org
  :defer t
  :custom
  (org-id-locations-file (geo-state-file "org-id-locations"))
  (org-persist-directory (geo-state-file "org-persist/"))
  (org-todo-keywords '((sequence "TODO(t)" "NEXT(n)" "WAIT(w@)" "|" "DONE(d!)" "CANCELLED(c@)")))
  (org-log-done 'time)
  (org-log-into-drawer t)
  (org-catch-invisible-edits 'show-and-error)
  (org-special-ctrl-a/e t)
  (org-insert-heading-respect-content t)
  :config
  (org-babel-do-load-languages 'org-babel-load-languages
                               '((emacs-lisp . t) (python . t) (C . t) (shell . t)
                                 (d2 . t) (mermaid . t)))
  (add-to-list 'org-src-lang-modes '("d2" . d2))
  (add-to-list 'org-src-lang-modes '("mermaid" . mermaid))
  (add-hook 'org-babel-after-execute-hook #'org-redisplay-inline-images)
  (setq org-confirm-babel-evaluate #'geo-org-confirm-babel-evaluate))

;; Auto-evaluate only `emacs-lisp', `d2', and `mermaid' inside `org-directory'
;; (excluding Syncthing attachments under `files/'); executable languages
;; (`shell', `python', `C', etc.) and external/remote buffers always prompt.
(defun geo-org-confirm-babel-evaluate (language _body)
  "Confirm Babel evaluation unless LANGUAGE is a safe notes block."
  (let* ((file (and buffer-file-name
                    (not (file-remote-p buffer-file-name))
                    (file-truename buffer-file-name)))
         (notes-dir (file-truename org-directory))
         (files-dir (file-truename (expand-file-name "files" notes-dir))))
    (not (and file
              (member language '("emacs-lisp" "d2" "mermaid"))
              (file-in-directory-p file notes-dir)
              (not (file-in-directory-p file files-dir))
              (not (string-prefix-p (file-name-as-directory files-dir) file))))))

(use-package d2-mode
  :mode "\\.d2\\'")

(use-package mermaid-mode
  :mode "\\.mmd\\'"
  :config
  ;; `mermaid-mode' defines its own `org-babel-execute:mermaid' that ignores
  ;; `ob-mermaid-default-config-file'; pass `geo-mermaid.json' to standalone
  ;; `.mmd' compiles and restore `ob-mermaid' as the Org Babel executor.
  (when (boundp 'geo-mermaid-config-file)
    (setq mermaid-flags (concat "-c " (shell-quote-argument geo-mermaid-config-file))))
  (setq mermaid-mmdc-location "geo-mmdc")
  (when-let* ((lib (locate-library "ob-mermaid")))
    (load lib nil t)))

(with-eval-after-load 'ob-d2
  ;; Route D2 blocks through `geo-d2' for unified G1 Modus Minimal dark styling.
  (setq ob-d2-command "geo-d2"
        org-babel-default-header-args:d2
        '((:results . "file")
          (:exports . "results"))))

(with-eval-after-load 'ob-mermaid
  (setq ob-mermaid-cli-path "geo-mmdc")
  (when (boundp 'geo-mermaid-config-file)
    (setq ob-mermaid-default-config-file geo-mermaid-config-file))
  (setq org-babel-default-header-args:mermaid
        '((:results . "file")
          (:exports . "results")
          (:background-color . "transparent"))))

;;; Org Appearance

(defface geo-org-faded
  '((t :inherit geo-faded :weight light))
  "Face for secondary text in notes, as NANO's faded face.")

(defface geo-org-salient
  '((t :inherit geo-salient :weight light))
  "Face for accented text in notes, as NANO's salient face.")

(defface geo-org-strong
  '((t :inherit geo-strong :weight medium))
  "Face for headings in notes, as NANO's strong face.")

(defconst geo-org-face-roles
  '((geo-org-faded
     org-archived org-block-begin-line org-block-end-line
     org-checkbox-statistics-done org-checkbox-statistics-todo org-clock-overlay
     org-code org-column org-column-title org-date org-date-selected org-default
     org-document-info org-document-info-keyword org-drawer
     org-ellipsis org-footnote org-formula org-headline-done org-latex-and-related
     org-list-dt org-macro org-meta-line org-mode-line-clock org-mode-line-clock-overrun
     org-priority org-property-value org-quote org-scheduled org-scheduled-previously
     org-sexp-date org-special-keyword org-table org-tag-group org-target org-time-grid
     org-verse)
    (geo-org-salient org-link org-todo)
    (geo-popout org-tag org-verbatim org-warning)
    (default org-done org-upcoming-deadline)
    ((geo-org-salient geo-org-strong) org-scheduled-today))
  "Org faces with the NANO role each one inherits.")

(defun geo-org-faces (&rest _)
  "Derive clean monospace Org faces from the active theme."
  (pcase-dolist (`(,role . ,faces) geo-org-face-roles)
    (dolist (face faces)
      (geo-reset-face face role)))
  (let* ((bg-main (or (modus-themes-get-color-value 'bg-main) "#0d0e1c"))
         (bg-dim (or (modus-themes-get-color-value 'bg-dim) (geo-shade 0.05)))
         (faded (or (geo-faded-color) (modus-themes-get-color-value 'fg-dim)))
         (block-bg (geo-mix-colors bg-dim bg-main 0.32)))
    (geo-set-face 'org-block :family geo-font :background block-bg :extend t
                  :box nil :overline nil :underline nil)
    (geo-set-face 'org-block-begin-line :inherit nil :family geo-font
                  :slant 'normal :weight 'semibold :background 'unspecified
                  :foreground faded :height 0.85 :extend nil
                  :box nil :overline nil :underline nil)
    (geo-set-face 'org-block-end-line :inherit nil :family geo-font
                  :background 'unspecified :foreground faded :height 0.85 :extend nil
                  :box nil :overline nil :underline nil))
  (dolist (face '(org-code org-verbatim org-table org-formula
                  org-checkbox org-checkbox-statistics-todo
                  org-checkbox-statistics-done org-meta-line
                  org-document-info-keyword org-special-keyword
                  org-property-value org-drawer org-date org-tag
                  org-indent org-hide org-modern-symbol org-modern-label))
    (geo-set-face face :family geo-font))
  (dolist (face '(org-code org-table))
    (geo-set-face face :family geo-font :weight 'regular
                   :foreground (if (eq face 'org-code)
                                   (or (modus-themes-get-color-value 'fg-alt)
                                       (geo-hex-color (face-foreground 'default nil t) 'fg-main))
                                 (or (geo-hex-color (face-foreground 'default nil t) 'fg-main)
                                     (modus-themes-get-color-value 'fg-main))))))

(defun geo-org-heading-faces (&rest _)
  "Keep Org titles and headings in monospace Lilex."
  (let ((text (geo-hex-color (face-foreground 'default nil t) 'fg-main))
        (faded (geo-faded-color)))
    (when (and (stringp text) (string-prefix-p "#" text))
      (pcase-dolist (`(,face . ,spec)
                     `((org-document-title :weight bold :height 1.5)
                       (org-level-1 :weight bold :height 1.2)
                       (org-level-2 :weight bold :height 1.15)
                       (org-level-3 :weight semibold :height 1.1)
                       (org-level-4 :weight semibold :height 1.05)
                       (org-level-5 :weight normal :height 1.0)
                       (org-level-6 :weight normal :height 1.0)
                       (org-level-7 :weight normal :height 1.0)
                       (org-level-8 :weight normal :height 1.0)))
        (face-spec-set face `((t :inherit fixed-pitch :family ,geo-font
                                 ,@spec :foreground ,text
                                 :background unspecified :slant normal
                                 :overline nil :underline nil :box nil))
                       'face-override-spec))
      (when (and (stringp faded) (string-prefix-p "#" faded))
        (face-spec-set 'org-ellipsis
                       `((t :inherit nil :foreground ,faded :underline nil))
                       'face-override-spec)))))

(add-hook 'enable-theme-functions #'geo-org-faces 95)
(add-hook 'enable-theme-functions #'geo-org-heading-faces 96)

(with-eval-after-load 'org
  (setq org-startup-with-inline-images t
        org-image-actual-width '(560)
        org-hide-emphasis-markers t
        org-pretty-entities t
        org-pretty-entities-include-sub-superscripts nil
        org-use-sub-superscripts '{}
        org-tags-column 0
        org-auto-align-tags nil
        org-fontify-done-headline t
        org-fontify-todo-headline nil
        org-fontify-quote-and-verse-blocks t
        org-fontify-whole-heading-line nil
        org-src-fontify-natively t
        org-edit-src-content-indentation 0
        org-src-preserve-indentation t
        org-src-tab-acts-natively t
        org-src-window-setup 'current-window
        org-highlight-latex-and-related '(latex)
        org-blank-before-new-entry '((heading . t) (plain-list-item . auto))
        org-hidden-keywords '(title author date)
        org-ellipsis "..."
        org-startup-indented nil
        org-hide-leading-stars nil
        org-adapt-indentation nil)
  (geo-org-faces)
  (geo-org-heading-faces))

(with-eval-after-load 'org-modern
  (geo-org-faces))

(defun geo-org-format-buffer ()
  "Realign every table and recount progress cookies in this buffer."
  (save-excursion
    (org-table-map-tables #'org-table-align t)
    (org-update-statistics-cookies 'all)))

(defun geo-org-setup-buffer ()
  "Wrap lines cleanly and keep Org tables and cookies tidy in Lilex."
  (visual-line-mode 1)
  (visual-wrap-prefix-mode 1)
  (add-hook 'before-save-hook #'geo-org-format-buffer nil t))

(add-hook 'org-mode-hook #'geo-org-setup-buffer)

(use-package org-modern
  :hook (org-mode . org-modern-mode)
  :custom
  (org-modern-star 'fold)
  (org-modern-fold-stars
   '(("◉" . "◯")
     ("│" . "└")
     (" │" . " └")
     (" │" . " └")))
  (org-modern-hide-stars "  ")
  (org-modern-table t)
  (org-modern-table-vertical 1)
  (org-modern-table-horizontal 0.2)
  (org-modern-block-fringe nil)
  (org-modern-horizontal-rule t)
  (org-modern-keyword t)
  ;; Keep `[X]'/`[ ]' in Lilex: ☑/☐ fall back to a tiny symbol font.
  (org-modern-checkbox nil)
  (org-modern-list '((?- . "•") (?+ . "◦") (?* . "▹"))))

(use-package org-appear
  :hook (org-mode . org-appear-mode)
  :custom
  (org-appear-trigger 'manual)
  (org-appear-autolinks t)
  (org-appear-autoemphasis t)
  (org-appear-autoentities t)
  (org-appear-inside-latex t)
  :config
  (defun geo-org-appear-meow-sync ()
    "Enable `org-appear' auto-reveal only while editing in Meow insert state."
    (if org-appear-mode
        (progn
          (add-hook 'meow-insert-enter-hook #'org-appear-manual-start nil t)
          (add-hook 'meow-insert-exit-hook #'org-appear-manual-stop nil t))
      (remove-hook 'meow-insert-enter-hook #'org-appear-manual-start t)
      (remove-hook 'meow-insert-exit-hook #'org-appear-manual-stop t)))
  (add-hook 'org-appear-mode-hook #'geo-org-appear-meow-sync)
  ;; Sync any buffer whose `org-appear-mode' autoload triggered this `:config'.
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (when (bound-and-true-p org-appear-mode)
        (geo-org-appear-meow-sync)))))

(use-package olivetti
  :commands olivetti-mode
  :custom
  (olivetti-body-width 88)
  (olivetti-minimum-body-width 72)
  (olivetti-style nil))

(add-hook 'nov-mode-hook #'olivetti-mode)

;;; Navigation & DWIM

(defun geo-org-cycle-only-current-subtree (&optional arg)
  "Toggle the local fold at point without cycling recursively deeper.
Use `S-TAB' for global cycling."
  (interactive "P")
  (unless (eq this-command 'org-shifttab)
    (save-excursion
      (org-beginning-of-line)
      (let (invisible-p)
        (when (and (org-at-heading-p)
                   (or org-cycle-open-archived-trees
                       (not (member org-archive-tag (org-get-tags))))
                   (or (not arg)
                       (setq invisible-p
                             (memq (get-char-property (line-end-position) 'invisible)
                                   '(outline org-fold-outline)))))
          (unless invisible-p
            (setq org-cycle-subtree-status 'subtree))
          (org-cycle-internal-local)
          t)))))

(defun geo-org-dwim-at-point ()
  "Act on the Org element at point, as Doom's RET does in normal state."
  (interactive)
  (let* ((context (org-element-context))
         (type (org-element-type context)))
    (while (and context (memq type '(verbatim code bold italic underline strike-through
                                     subscript superscript)))
      (setq context (org-element-parent context)
            type (org-element-type context)))
    (pcase type
      ((or 'headline 'inlinetask)
       (if (eq (org-element-property :todo-type context) 'done)
           (org-todo 'none)
         (org-todo (if (org-element-property :todo-type context) 'done 'todo))))
      ('link (org-open-at-point))
      ('footnote-reference (org-footnote-goto-definition (org-element-property :label context)))
      ('footnote-definition (org-footnote-goto-previous-reference
                             (org-element-property :label context)))
      ('timestamp (org-follow-timestamp-link))
      ('clock (org-clock-update-time-maybe))
      ((or 'table 'table-row 'table-cell)
       (if (org-at-TBLFM-p) (org-table-calc-current-TBLFM) (org-table-align)))
      ((or 'src-block 'inline-src-block 'babel-call 'inline-babel-call)
       (org-babel-execute-src-block))
      ('statistics-cookie (org-update-statistics-cookies nil))
      ((or 'item 'plain-list)
       (let ((item (if (eq type 'item) context (org-element-lineage context '(item) t))))
         (if (and item (org-element-property :checkbox item))
             (save-excursion
               (goto-char (org-element-property :begin item))
               (org-toggle-checkbox))
           (org-return))))
      ((or 'paragraph 'keyword)
       (let ((item (org-element-lineage context '(item))))
         (if (and item (org-element-property :checkbox item))
             (save-excursion
               (goto-char (org-element-property :begin item))
               (org-toggle-checkbox))
           (org-return))))
      (_ (org-return)))))

(defun geo-org-return ()
  "Act on the element at point in normal state; insert a newline otherwise."
  (interactive)
  (if (bound-and-true-p meow-normal-mode)
      (geo-org-dwim-at-point)
    (org-return)))

(with-eval-after-load 'org
  (add-hook 'org-tab-first-hook #'geo-org-cycle-only-current-subtree)
  (dolist (key '("M-<up>" "M-<down>" "M-<left>" "M-<right>"))
    (keymap-unset org-mode-map key t))
  (keymap-set org-mode-map "M-h" #'org-metaleft)
  (keymap-set org-mode-map "M-l" #'org-metaright)
  (keymap-set org-mode-map "M-H" #'org-shiftmetaleft)
  (keymap-set org-mode-map "M-L" #'org-shiftmetaright)
  (keymap-set org-mode-map "RET" #'geo-org-return))

;;; Plain Notes & Capture Helpers

(defun geo-notes-find ()
  "Find or create an Org note anywhere under `org-directory'."
  (interactive)
  (let* ((root (file-name-as-directory (expand-file-name org-directory)))
         (files (when (file-directory-p root)
                  (sort (mapcar (lambda (f) (file-relative-name f root))
                                (directory-files-recursively root "\\.org\\'"))
                        #'string-lessp)))
         (choice (string-trim (completing-read "Note: " files nil nil))))
    (when (string-empty-p choice)
      (user-error "No note name entered"))
    (let ((existing (expand-file-name choice root)))
      (if (and (member choice files) (file-exists-p existing))
          (find-file existing)
        (let* ((base (string-remove-suffix ".org" choice))
               (slug (string-trim
                      (replace-regexp-in-string "[^[:alnum:]]+" "-" (downcase base))
                      "-" "-"))
               (file (expand-file-name (concat (if (string-empty-p slug) "note" slug) ".org")
                                       root)))
          (make-directory root t)
          (if (file-exists-p file)
              (find-file file)
            (find-file file)
            (insert (format "#+title: %s\n\n" base))
            (goto-char (point-max))))))))

(defun geo-notes-search ()
  "Search the notes directory."
  (interactive)
  (consult-ripgrep org-directory))

(defun geo-org-paste-image ()
  "Save a PNG image from the Wayland clipboard to `files/' and insert a link."
  (interactive)
  (let ((has-png (with-temp-buffer
                   (and (zerop (call-process "wl-paste" nil t nil "--list-types"))
                        (progn (goto-char (point-min))
                               (re-search-forward "^image/png$" nil t))))))
    (unless has-png
      (user-error "No PNG image in clipboard"))
    (let* ((files-dir (geo-org-file "files/"))
           (slug (replace-regexp-in-string
                  "[^[:alnum:]_-]+" "-"
                  (downcase (file-name-base (or buffer-file-name "note")))))
           (dest (expand-file-name
                  (format "%s-%s.png" slug (format-time-string "%Y%m%d-%H%M%S"))
                  files-dir)))
      (make-directory files-dir t)
      (let ((status (with-temp-file dest
                      (set-buffer-multibyte nil)
                      (let ((coding-system-for-read 'no-conversion))
                        (call-process "wl-paste" nil t nil "--type" "image/png")))))
        (unless (and (zerop status)
                     (file-exists-p dest)
                     (> (file-attribute-size (file-attributes dest)) 0))
          (ignore-errors (delete-file dest))
          (error "Failed to save clipboard image via wl-paste")))
      (insert (format "[[file:%s]]" (file-relative-name dest)))
      (when (fboundp 'org-display-inline-images)
        (org-display-inline-images nil t)))))

(use-package org-cliplink
  :commands (org-cliplink org-cliplink-capture))

(use-package ox-pandoc
  :after ox)

(use-package ox-gfm
  :after ox)

;;; LaTeX Math & Previews

;; Render inline LaTeX previews as crisp SVGs cached under `~/.local/state/emacs/'
;; so `~/notes/' and Syncthing stay clean of generated `ltximg/' artifacts.
;; Use `dvilualatex' so previews honor `org-latex-compiler' (`lualatex' / `fontspec')
;; instead of aborting under pdfTeX `latex'.
(defun geo-org-latex-overlay-transparent (beg end _image &optional _imagetype)
  "Add `:mask 'heuristic' to SVG LaTeX preview overlays for PGTK transparency."
  (dolist (ov (overlays-in beg end))
    (when (eq (overlay-get ov 'org-overlay-type) 'org-latex-overlay)
      (let ((disp (overlay-get ov 'display)))
        (when (and (consp disp)
                   (eq (car disp) 'image)
                   (eq (plist-get (cdr disp) :type) 'svg)
                   (not (plist-get (cdr disp) :mask)))
          (overlay-put ov 'display
                       (cons 'image (plist-put (copy-sequence (cdr disp))
                                               :mask 'heuristic))))))))

(with-eval-after-load 'org
  (setq org-preview-latex-default-process 'dvisvgm
        org-preview-latex-image-directory (geo-state-file "ltximg/")
        org-format-latex-options
        (thread-first (copy-sequence org-format-latex-options)
          (plist-put :scale 1.85)
          (plist-put :foreground 'default)
          (plist-put :background "Transparent")))
  (advice-add 'org--make-preview-overlay :after #'geo-org-latex-overlay-transparent)
  (when-let* ((dvisvgm (copy-sequence (alist-get 'dvisvgm org-preview-latex-process-alist))))
    (plist-put dvisvgm :programs '("dvilualatex" "dvisvgm"))
    (plist-put dvisvgm :latex-compiler '("dvilualatex -interaction nonstopmode -output-directory %o %f"))
    (setf (alist-get 'dvisvgm org-preview-latex-process-alist) dvisvgm)))

;; Fast math input (`\` templates, `` ` `` Greek/symbols, `'` modifiers).
;; Org 9.8's `org-cdlatex-mode' leaves `TAB' unbound in `org-cdlatex-mode-map'
;; and calls `org-try-cdlatex-tab' inside `org-cycle-internal-local'; gate it on
;; Meow Insert state so Normal/Motion `TAB' keeps folding blocks and drawers.
(use-package cdlatex
  :commands (org-cdlatex-mode cdlatex-mode)
  :hook (org-mode . org-cdlatex-mode)
  :config
  (defun geo-org-try-cdlatex-tab (orig-fn)
    "Only expand CDLaTeX templates on `TAB' while in Meow insert state."
    (when (bound-and-true-p meow-insert-mode)
      (funcall orig-fn)))
  (advice-add 'org-try-cdlatex-tab :around #'geo-org-try-cdlatex-tab))

(use-package org-fragtog
  :hook (org-mode . org-fragtog-mode))

(defun geo-org-latex-preview-dwim (&optional arg)
  "Toggle LaTeX preview at point, or render the whole buffer with prefix ARG."
  (interactive "P")
  (require 'org)
  (if arg
      (org-latex-preview (if (equal arg '(64)) '(64) '(16)))
    (org-latex-preview)))
