;;; notes.el -*- lexical-binding: t -*-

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

(defface geo-org-example
  '((t :inherit geo-faded))
  "Face for published-book example block body text.")

(defface geo-org-example-bar
  '((t :inherit geo-faded))
  "Face for the 1px vertical bar on the left of example blocks.")

(defface geo-org-quote-mark
  '((t :inherit nil))
  "Face for oversized serif opening and closing quote marks.")

(defface geo-org-quote-attribution
  '((t :inherit geo-faded))
  "Face for attribution lines at the bottom of Org quote blocks.")

(defface geo-org-transclusion-bar
  '((t :inherit geo-salient))
  "Face for the 1px inline vertical hairline on transcluded prose.")

(defface geo-org-transclusion-source-bar
  '((t :inherit geo-faded))
  "Face for the 1px inline vertical hairline on transclusion source prose.")

(defface geo-org-code-odd
  '((t :extend t))
  "Face for odd lines inside Org `#+begin_src' blocks.")

(defface geo-org-code-even
  '((t :extend t))
  "Face for even lines inside Org `#+begin_src' blocks.")

(defface geo-org-code-lineno-odd
  '((t :inherit geo-faded))
  "Face for line numbers on odd lines inside Org `#+begin_src' blocks.")

(defface geo-org-code-lineno-even
  '((t :inherit geo-faded))
  "Face for line numbers on even lines inside Org `#+begin_src' blocks.")

(defface geo-org-prop-row
  '((t :extend t))
  "Face for frontmatter property card rows in Org buffers.")

(defface geo-org-prop-key
  '((t :inherit geo-faded))
  "Face for frontmatter property keys in Org buffers.")

(defface geo-org-prop-val
  '((t :inherit default))
  "Face for frontmatter property values in Org buffers.")

(defface geo-org-prop-header
  '((t :inherit geo-faded :weight semibold))
  "Face for the frontmatter PROPERTIES card header.")

(defface geo-org-table-header
  '((t :inherit geo-strong :extend t))
  "Face for Org table header rows.")

(defface geo-org-table-row
  '((t :inherit default))
  "Face for transparent Org table data rows.")

(defface geo-org-table-sep
  '((t :inherit geo-faded))
  "Face for subtle vertical separators inside Org tables.")

(defun geo-org-faces (&rest _)
  "Derive Org faces from the NANO roles, as NANO Emacs does."
  (pcase-dolist (`(,role . ,faces) geo-org-face-roles)
    (dolist (face faces)
      (geo-reset-face face role)))
  (let* ((bg-main (or (modus-themes-get-color-value 'bg-main) "#0d0e1c"))
         (bg-dim (or (modus-themes-get-color-value 'bg-dim) (geo-shade 0.05)))
         (faded (or (geo-faded-color) (modus-themes-get-color-value 'fg-dim)))
         (fg-dim (or (modus-themes-get-color-value 'fg-dim) faded))
         (border (or (modus-themes-get-color-value 'border) faded))
         (salient (or (modus-themes-get-color-value 'blue-warmer) "#79a8ff"))
         (green (or (modus-themes-get-color-value 'green-cooler) "#11c777"))
         (text (or (modus-themes-get-color-value 'fg-main)
                   (geo-hex-color (face-foreground 'default nil t) 'fg-main)))
         (block-bg (geo-mix-colors bg-dim bg-main 0.32)))
    (geo-set-face 'org-block :family geo-font :background block-bg :extend t
                  :box nil :overline nil :underline nil)
    (geo-set-face 'org-block-begin-line :inherit nil :family geo-font
                  :slant 'normal :weight 'semibold :background 'unspecified
                  :foreground faded :height 0.85 :extend nil
                  :box nil :overline nil :underline nil)
    (geo-set-face 'org-block-end-line :inherit nil :family geo-font
                  :background 'unspecified :foreground bg-main :height 0.35 :extend nil
                  :box nil :overline nil :underline nil)
    (geo-set-face 'org-quote :inherit nil :family geo-italic-font :slant 'italic
                  :weight 'regular :height 1.0 :foreground text
                  :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-quote-mark :inherit nil :family geo-font
                  :slant 'normal :weight 'bold :height 1.5
                  :foreground faded :background 'unspecified)
    (geo-set-face 'geo-org-quote-attribution :inherit nil :family geo-font
                  :slant 'normal :weight 'regular :height 0.92
                  :foreground faded :background 'unspecified)
    (geo-set-face 'geo-org-example :inherit nil :family geo-font :weight 'regular
                  :foreground faded :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-example-bar :inherit nil :background (geo-shade 0.30))
    (geo-set-face 'geo-org-transclusion-bar :inherit nil
                  :background (geo-mix-colors salient bg-main 0.45))
    (geo-set-face 'geo-org-transclusion-source-bar :inherit nil
                  :background (geo-mix-colors green bg-main 0.45))
    (let ((odd-bg (geo-mix-colors bg-dim bg-main 0.24))
          (even-bg (geo-mix-colors bg-dim bg-main 0.48))
          (lineno-fg (geo-mix-colors faded bg-main 0.55)))
      (geo-set-face 'geo-org-code-odd :inherit nil :family geo-font :weight 'regular
                    :background odd-bg :extend t)
      (geo-set-face 'geo-org-code-even :inherit nil :family geo-font :weight 'regular
                    :background even-bg :extend t)
      (geo-set-face 'geo-org-code-lineno-odd :inherit nil :family geo-font :height 0.90
                    :foreground lineno-fg :background odd-bg)
      (geo-set-face 'geo-org-code-lineno-even :inherit nil :family geo-font :height 0.90
                    :foreground lineno-fg :background even-bg))
    (geo-set-face 'geo-org-prop-row :inherit nil :family geo-font
                  :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-prop-key :inherit nil :family geo-font
                  :height 0.92 :foreground faded :background 'unspecified)
    (geo-set-face 'geo-org-prop-val :inherit nil :family geo-font
                  :height 0.94 :foreground text :background 'unspecified)
    (geo-set-face 'geo-org-prop-header :inherit nil :family geo-font
                  :height 0.84 :weight 'semibold
                  :foreground fg-dim :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-table-header :inherit nil :family geo-font
                  :weight 'bold :foreground text
                  :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-table-row :inherit nil :family geo-font
                  :weight 'regular :background 'unspecified :extend nil)
    (geo-set-face 'geo-org-table-sep :inherit nil :family geo-font
                  :foreground faded :background 'unspecified))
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
                                     (modus-themes-get-color-value 'fg-main)))))
  (dolist (face '(org-document-title
                  org-level-1 org-level-2 org-level-3 org-level-4
                  org-level-5 org-level-6 org-level-7 org-level-8))
    (geo-set-face face :family geo-font)))

(add-hook 'enable-theme-functions #'geo-org-faces 95)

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
        org-blank-before-new-entry '((heading . t) (plain-list-item . auto)))
  (geo-org-faces))

(with-eval-after-load 'org-modern
  (geo-org-faces))

(defun geo-org-setup-buffer ()
  "Wrap lines cleanly and keep Org tables and cookies tidy in Lilex."
  (visual-line-mode 1)
  (visual-wrap-prefix-mode 1)
  (add-hook 'before-save-hook #'geo-org-format-buffer nil t))

(defun geo-org-format-buffer ()
  "Realign every table and recount progress cookies in this buffer."
  (save-excursion
    (org-table-map-tables #'org-table-align t)
    (org-update-statistics-cookies 'all)))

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
  (org-modern-todo nil)
  (org-modern-tag nil)
  (org-modern-priority nil)
  (org-modern-timestamp nil)
  (org-modern-progress nil)
  (org-modern-table nil)
  (org-modern-table-vertical 1)
  (org-modern-table-horizontal 0.2)
  (org-modern-block-name '(("src" "" "")
                           ("quote" "" "")
                           ("example" "" "")
                           ("verse" "" "")
                           (t . t)))
  (org-modern-block-fringe nil)
  (org-modern-horizontal-rule t)
  (org-modern-keyword t)
  ;; Keep `[X]'/`[ ]' in Lilex: ☑/☐ fall back to a tiny symbol font.
  (org-modern-checkbox nil)
  (org-modern-radio-target
   (list (concat " " (nerd-icons-codicon "nf-cod-broadcast" :v-adjust 0.0) " ") t " "))
  (org-modern-list '((?- . "•") (?+ . "◦") (?* . "▹"))))

(use-package valign
  :commands valign-mode
  :custom
  (valign-fancy-bar t))

(defun geo-org-heading-faces (&rest _)
  "Keep Org titles and headings in monospace Lilex matching the book-mode scale."
  (let ((text (geo-hex-color (face-foreground 'default nil t) 'fg-main))
        (faded (geo-faded-color)))
    (when (and (stringp text) (string-prefix-p "#" text))
      (pcase-dolist (`(,face . ,spec)
                     `((org-document-title :weight bold :height 1.5)
                       (org-level-1 :weight bold :height 1.2)
                       (org-level-2 :weight bold :height 1.2)
                       (org-level-3 :weight semibold :height 1.2)
                       (org-level-4 :weight semibold :height 1.2)
                       (org-level-5 :weight normal :height 1.2)
                       (org-level-6 :weight normal :height 1.2)
                       (org-level-7 :weight normal :height 1.2)
                       (org-level-8 :weight normal :height 1.2)))
        (face-spec-set face `((t :inherit fixed-pitch :family ,geo-font
                                 ,@spec :foreground ,text
                                 :background unspecified :slant normal
                                 :overline nil :underline nil :box nil))
                       'face-override-spec))
      (when (and (stringp faded) (string-prefix-p "#" faded))
        (face-spec-set 'org-ellipsis
                       `((t :inherit nil :foreground ,faded :underline nil))
                       'face-override-spec)))))

(add-hook 'enable-theme-functions #'geo-org-heading-faces 96)
(with-eval-after-load 'org
  (geo-org-heading-faces)
  (setq org-hidden-keywords '(title author date)
        org-ellipsis "..."
        org-startup-indented nil
        org-hide-leading-stars nil
        org-adapt-indentation nil)
  (add-hook 'org-tab-first-hook #'geo-org-cycle-only-current-subtree))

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
  (unless (geo-org-edit-property-at-point)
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
        (_ (org-return))))))

(defun geo-org-return ()
  "Act on the element at point in normal state; insert a newline otherwise."
  (interactive)
  (if (bound-and-true-p meow-normal-mode)
      (geo-org-dwim-at-point)
    (org-return)))

(with-eval-after-load 'org
  (dolist (key '("M-<up>" "M-<down>" "M-<left>" "M-<right>"))
    (keymap-unset org-mode-map key t))
  (keymap-set org-mode-map "M-h" #'org-metaleft)
  (keymap-set org-mode-map "M-l" #'org-metaright)
  (keymap-set org-mode-map "M-H" #'org-shiftmetaleft)
  (keymap-set org-mode-map "M-L" #'org-shiftmetaright)
  (keymap-set org-mode-map "RET" #'geo-org-return))

(defun geo-org-progress-tag (cookie)
  "Return a filled knockout progress pill for COOKIE, like [2/5] or [40%]."
  (when (display-graphic-p)
    (let* ((text (substring cookie 1 -1))
           (value (if (string-suffix-p "%" text)
                      (/ (string-to-number text) 100.0)
                    (pcase-let ((`(,done ,total) (split-string text "/")))
                      (/ (float (string-to-number done)) (max 1 (string-to-number total)))))))
      (geo-svg-progress text value
                         (if (>= value 1)
                             (geo-faded-color)
                           (geo-hex-color (face-foreground 'default nil t) 'fg-main))))))

(defun geo-org-date-tag (date)
  "Return a filled knockout pill for timestamp DATE, faded when inactive."
  (when (display-graphic-p)
    (geo-svg-tag (substring date 1 -1)
                  (if (string-prefix-p "<" date)
                      (geo-hex-color (face-foreground 'default nil t) 'fg-main)
                    (geo-faded-color))
                  t)))

(defun geo-org-priority-tag (cookie)
  "Return a filled knockout pill for priority COOKIE using monochrome intensity."
  (when (display-graphic-p)
    (let ((priority (substring cookie 2 -1)))
      (geo-svg-tag priority
                    (pcase priority
                      ("A" (geo-hex-color (face-foreground 'default nil t) 'fg-main))
                      ("B" (geo-shade 0.72))
                      (_ (geo-faded-color)))
                    t))))

(defun geo-org-todo-tag (keyword)
  "Return the tag for the heading's todo KEYWORD."
  (when (display-graphic-p)
    (geo-keyword-tag keyword)))

(defun geo-org-heading-tag (tag)
  "Return a faded filled knockout pill for TAG at heading end."
  (when (and (display-graphic-p)
             (save-match-data
               (save-excursion
                 (goto-char (match-beginning 1))
                 (and (org-at-heading-p)
                      (looking-at-p ":\\(?:[[:alnum:]_@#%]+:\\)+[ \t]*$")))))
    (if (string-prefix-p ":noexport" tag)
        (geo-org-split-tag "NO" "EXPORT" 'geo-faded)
      (geo-svg-tag (string-trim tag ":" ":") (geo-faded-color) t))))

(defun geo-org-split-tag (prefix text role)
  "Return a filled knockout split pill with PREFIX and TEXT styled after ROLE."
  (when (display-graphic-p)
    (geo-svg-split-tag prefix text
                        (if (eq role 'geo-faded)
                            (geo-faded-color)
                          (geo-hex-color (face-foreground role nil t) 'fg-main)))))

(defun geo-org-plain-tag (label)
  "Return a faded filled knockout pill showing LABEL."
  (when (display-graphic-p)
    (geo-svg-tag label (geo-faded-color) t)))

(defun geo-org-checkbox-tag (box)
  "Return a minimal SVG checkbox for list marker BOX (`[ ]', `[-]', `[X]')."
  (when (and (display-graphic-p)
             (fboundp 'geo-svg-checkbox)
             (not (get-text-property (match-beginning 1) 'src-block)))
    (geo-svg-checkbox
     (pcase box
       ("[ ]" 'empty)
       ("[-]" 'partial)
       ("[X]" 'done)))))

(defun geo-org-noexport-tag (_) (geo-org-split-tag "NO" "EXPORT" 'geo-faded))
(defun geo-org-pdf-tag (_) (geo-org-plain-tag "PDF"))
(defun geo-org-doi-tag (_) (geo-org-plain-tag "DOI"))
(defun geo-org-url-tag (tag) (geo-org-split-tag "URL" (substring tag 4) 'default))
(defun geo-org-fig-tag (tag) (geo-org-split-tag "FIG" (substring tag 4) 'geo-faded))

(defun geo-org-svg-tags ()
  "Draw todo keywords, priorities, progress, dates, citations, and tags as svg tags."
  (geo-svg-tags
   '(("\\(:[[:alnum:]_@#%]+\\)" geo-org-heading-tag)
     ("\\(:[[:alnum:]_@#%]+:\\)[ \t]*$" geo-org-heading-tag)
     ("\\(:noexport:\\)" geo-org-noexport-tag)
     ("\\(\\[PDF\\]\\)" geo-org-pdf-tag)
     ("\\(\\[DOI\\]\\)" geo-org-doi-tag)
     ("\\(url:[A-Za-z0-9./_-]+\\)" geo-org-url-tag)
     ("\\(fig:[A-Za-z0-9_-]+\\)" geo-org-fig-tag)
     ("\\(<[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}[^>\n]*>\\)" geo-org-date-tag)
     ("\\(\\[[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}[^]\n]*\\]\\)" geo-org-date-tag)
     ("\\(\\[#[A-Z0-9]\\]\\)" geo-org-priority-tag)
     ("\\(\\[[0-9]+/[0-9]+\\]\\)" geo-org-progress-tag)
     ("\\(\\[[0-9]\\{1,3\\}%\\]\\)" geo-org-progress-tag)
     ("^[ \t]*[0-9]+[.)] \\(\\[ \\]\\)" geo-org-checkbox-tag)
     ("^[ \t]*[0-9]+[.)] \\(\\[-\\]\\)" geo-org-checkbox-tag)
     ("^[ \t]*[0-9]+[.)] \\(\\[X\\]\\)" geo-org-checkbox-tag)
     ("^\\*+ \\(TODO\\|NEXT\\|WAIT\\|DONE\\|CANCELLED\\)\\_>" geo-org-todo-tag))))

(add-hook 'org-mode-hook #'geo-org-svg-tags)

;;; Published-Book Blocks

(defvar-local geo-org--revealed-delimiter nil
  "Cons (BEG . END) of a book-block delimiter line currently revealed for editing.")

(defun geo-org--delimiter-should-reveal-p (bol eol)
  "Return non-nil when point is on [BOL, EOL] in Meow insert state."
  (and (bound-and-true-p meow-insert-mode)
       (<= bol (point) eol)))

(defun geo-org--strip-block-face (beg end replacement)
  "Remove `org-block' from `face' text properties between BEG and END.
Replace cleared or empty faces with REPLACEMENT."
  (let ((pos beg))
    (while (< pos end)
      (let* ((next (next-single-property-change pos 'face nil end))
             (face (get-text-property pos 'face))
             (cleaned
              (cond
               ((eq face 'org-block) replacement)
               ((and (listp face) (not (keywordp (car face))) (memq 'org-block face))
                (let ((rest (remq 'org-block face)))
                  (cond ((null rest) replacement)
                        ((null (cdr rest)) (car rest))
                        (t rest))))
               ((null face) replacement)
               (t face))))
        (unless (equal cleaned face)
          (with-silent-modifications
            (put-text-property pos next 'face cleaned)))
        (setq pos next)))))

(defun geo-org--make-book-overlay (beg end &rest props)
  "Create an evaporating `geo-book-block' overlay over BEG..END with PROPS."
  (let ((ov (make-overlay beg end)))
    (overlay-put ov 'geo-book-block t)
    (overlay-put ov 'evaporate t)
    (while props
      (overlay-put ov (pop props) (pop props)))
    ov))

(defun geo-org--format-commas (n)
  "Format integer N with thousands separators."
  (let* ((digits (number-to-string (abs n)))
         (i (length digits))
         (parts nil))
    (while (> i 0)
      (let ((start (max 0 (- i 3))))
        (push (substring digits start i) parts)
        (setq i start)))
    (concat (if (< n 0) "-" "") (string-join parts ","))))

(defconst geo-org--prop-regexp
  "^[ \t]*#\\+\\(filetags\\|bibliography\\|date\\|category\\|status\\|target\\|cast\\|place\\|setting\\|genre\\|arc\\|beat\\|mood\\|merged-into\\|timeline\\|threads\\|pov\\|deadline\\|author\\|subtitle\\):[ \t]*\\(.*\\)$"
  "Regexp matching Org frontmatter properties rendered as a card.")

(defun geo-org--read-keyword (key)
  "Return the trimmed value of Org `#+KEY:' in the current buffer, or \"\"."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (let ((case-fold-search t)
            (re (format "^[ \t]*#\\+%s:[ \t]*\\(.*\\)$" (regexp-quote key))))
        (if (re-search-forward re nil t)
            (string-trim (match-string-no-properties 1))
          "")))))

(defun geo-org--set-keyword (key value)
  "Set Org `#+KEY:' to VALUE in the current buffer and refresh card styling."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (let* ((case-fold-search t)
             (re (format "^[ \t]*#\\+%s:[ \t]*.*$" (regexp-quote key)))
             (line (format "#+%s: %s" (downcase key) (string-trim (or value "")))))
        (if (re-search-forward re nil t)
            (replace-match line t t)
          (goto-char (point-min))
          (when (looking-at "^[ \t]*:PROPERTIES:[ \t]*\n")
            (re-search-forward "^[ \t]*:END:[ \t]*\n?" nil t))
          (while (looking-at "^[ \t]*#\\+[A-Za-z0-9_@-]+:")
            (forward-line 1))
          (insert line "\n")))))
  (when (fboundp 'jit-lock-refontify)
    (jit-lock-refontify (point-min) (min (point-max) (+ (point-min) 2048)))))

(defun geo-org--roam-all-tags ()
  "Return sorted list of all tags in the Org-roam vault and current buffer."
  (let* ((cur-raw (geo-org--read-keyword "filetags"))
         (cur (split-string cur-raw ":" t "[ \t]+"))
         (db-tags
          (when (and (fboundp 'org-roam-db-query)
                     (boundp 'org-roam-db-location)
                     org-roam-db-location
                     (file-exists-p org-roam-db-location))
            (ignore-errors
              (mapcar #'car (org-roam-db-query [:select :distinct [tag] :from tags]))))))
    (sort (delete-dups (delq nil (append cur db-tags))) #'string-lessp)))

(defun geo-org--edit-filetags ()
  "Edit `#+filetags:' using vault-wide multi-select completion."
  (interactive)
  (let* ((cur-raw (geo-org--read-keyword "filetags"))
         (cur (split-string cur-raw ":" t "[ \t]+"))
         (candidates (geo-org--roam-all-tags))
         (initial (if cur (string-join cur ",") nil))
         (picked (completing-read-multiple
                  "Tags (comma-separated, RET to confirm): "
                  candidates nil nil initial))
         (clean (delete-dups
                 (seq-filter (lambda (s) (not (string-empty-p s)))
                             (mapcar (lambda (s) (replace-regexp-in-string "[: \t]+" "" s))
                                     picked))))
         (formatted (if clean (concat ":" (string-join clean ":") ":") "")))
    (geo-org--set-keyword "filetags" formatted)
    (message "Tags: %s" (if (string-empty-p formatted) "(none)" formatted))))

(defun geo-org-edit-property (key &optional target-buf)
  "Interactively edit Org metadata KEY in TARGET-BUF (defaults to current buffer)."
  (interactive (list (completing-read
                      "Property: "
                      '("filetags" "status" "cast" "place" "arc" "beat" "mood" "threads"
                        "genre" "setting" "category" "date" "deadline" "target"
                        "bibliography" "subtitle")
                      nil nil)))
  (with-current-buffer (or target-buf (current-buffer))
    (let* ((k (downcase (string-trim key)))
           (cur (geo-org--read-keyword k))
           (novel-root (and (fboundp 'geo-novel-root) (geo-novel-root)))
           (novel-vals (lambda (field)
                         (when (and novel-root (fboundp 'geo-novel--collect-field-values))
                           (geo-novel--collect-field-values novel-root field)))))
      (pcase k
        ((or "filetags" "tags")
         (geo-org--edit-filetags))
        ("status"
         (let* ((choices (if (and novel-root (boundp 'geo-novel-statuses))
                             geo-novel-statuses
                           '("seed" "draft" "wip" "evergreen" "done" "archived")))
                (val (completing-read "Status: " choices nil nil cur)))
           (geo-org--set-keyword "status" val)))
        ((or "cast" "threads")
         (let* ((cands (funcall novel-vals k))
                (prompt (if (equal k "cast")
                            "Cast (seen/mentioned): "
                          "Threads (setups/payoffs): "))
                (val-list (completing-read-multiple
                           prompt cands nil nil cur))
                (clean (delete-dups
                        (seq-filter (lambda (x) (not (string-empty-p x)))
                                    (mapcar #'string-trim val-list)))))
           (geo-org--set-keyword k (string-join clean ", "))))
        ((or "place" "setting" "arc" "mood" "genre")
         (let* ((cands (funcall novel-vals k))
                (val (completing-read (format "%s: " (capitalize k))
                                      cands nil nil cur)))
           (geo-org--set-keyword k val)))
        ("target"
         (let* ((num (if (string-match-p "\\`[0-9]+\\'" cur)
                         (string-to-number cur)
                       2500))
                (val (read-number "Target word count: " num)))
           (geo-org--set-keyword "target" (number-to-string val))))
        ((or "date" "deadline")
         (let ((val (if (fboundp 'org-read-date)
                        (org-read-date nil nil nil (format "%s: " (capitalize k)))
                      (read-string (format "%s (YYYY-MM-DD): " (capitalize k)) cur))))
           (geo-org--set-keyword k val)))
        (_
         (let ((val (read-string (format "%s: " (capitalize k)) cur)))
           (geo-org--set-keyword k val))))
      (when (and (buffer-file-name) (buffer-modified-p))
        (save-buffer))
      (when (and novel-root (fboundp 'geo-novel--refresh-open-organizers))
        (geo-novel--refresh-open-organizers novel-root)))))

(defun geo-org-edit-property-at-point ()
  "If point is on an Obsidian Properties Card line, edit that property."
  (interactive)
  (when (derived-mode-p 'org-mode)
    (save-excursion
      (forward-line 0)
      (when (and (looking-at geo-org--prop-regexp)
                 (not (get-text-property (match-beginning 0) 'src-block)))
        (let ((key (downcase (match-string-no-properties 1))))
          (geo-org-edit-property key)
          t)))))

(defun geo-org--retitle ()
  "Update `#+title:' of the current Org note."
  (interactive)
  (let* ((cur (geo-org--read-keyword "title"))
         (new (string-trim (read-string "Title: " cur))))
    (unless (string-empty-p new)
      (geo-org--set-keyword "title" new)
      (when (and (buffer-file-name) (buffer-modified-p))
        (save-buffer)))))

(defun geo-org--meta-preview (key &optional empty)
  "Return a short formatted preview of `#+KEY:' for Transient menus."
  (let ((v (geo-org--read-keyword key)))
    (if (string-empty-p v)
        (propertize (or empty "—") 'face 'shadow)
      (propertize (truncate-string-to-width v 26 nil nil "…")
                  'face 'font-lock-keyword-face))))

;;;###autoload
(defun geo-org-meta-dispatch ()
  "Open the streamlined metadata & note studio (or Novel Studio inside a novel)."
  (interactive)
  (if (and (fboundp 'geo-novel-root) (geo-novel-root)
           (fboundp 'geo-novel-meta-dispatch))
      (call-interactively #'geo-novel-meta-dispatch)
    (require 'transient)
    (geo-org--meta-transient)))

(require 'transient)

(transient-define-prefix geo-org--meta-transient ()
  "Streamlined metadata and Zettelkasten studio for Org-roam notes."
  [:description
   (lambda ()
     (concat (propertize "Note Studio" 'face 'transient-heading)
             "  ·  "
             (geo-org--meta-preview "title" (buffer-name))))
   ["Metadata"
    ("t" (lambda () (format "tags       %s" (geo-org--meta-preview "filetags")))
     (lambda () (interactive) (geo-org-edit-property "filetags")) :transient t)
    ("n" (lambda () (format "title      %s" (geo-org--meta-preview "title")))
     geo-org--retitle :transient t)
    ("s" (lambda () (format "status     %s" (geo-org--meta-preview "status")))
     (lambda () (interactive) (geo-org-edit-property "status")) :transient t)
    ("c" (lambda () (format "category   %s" (geo-org--meta-preview "category")))
     (lambda () (interactive) (geo-org-edit-property "category")) :transient t)
    ("b" (lambda () (format "bib        %s" (geo-org--meta-preview "bibliography")))
     (lambda () (interactive) (geo-org-edit-property "bibliography")) :transient t)
    ("d" (lambda () (format "date       %s" (geo-org--meta-preview "date")))
     (lambda () (interactive) (geo-org-edit-property "date")) :transient t)
    ("p" "custom #+key:" (lambda () (interactive) (call-interactively #'geo-org-edit-property)) :transient t)]
   ["Roam & Export"
    ("a" "add alias" org-roam-alias-add)
    ("A" "remove alias" org-roam-alias-remove)
    ("r" "add ref" org-roam-ref-add)
    ("i" "insert link" org-roam-node-insert)
    ("l" "backlinks" org-roam-buffer-toggle)
    ("L" "LaTeX preview" geo-org-latex-preview-dwim)
    ("e" "export" org-export-dispatch)]])

(defun geo-org--fontify-book-blocks (beg end)
  "Apply published-book styling to quote/example blocks, checklists, and filetags.
Uses overlays for `line-prefix' and `wrap-prefix' so `visual-wrap-prefix-mode'
text-property resets cannot erase them, and respects Meow insert reveal."
  (when (derived-mode-p 'org-mode)
    (save-match-data
      (save-excursion
        (let* ((case-fold-search t)
               (faded (or (geo-faded-color) "#86868e"))
               (region-beg
                (progn
                  (goto-char beg)
                  (forward-line 0)
                  (while (and (> (point) (point-min))
                              (save-excursion
                                (forward-line -1)
                                (or (looking-at-p geo-org--prop-regexp)
                                    (looking-at-p "^[ \t]*|"))))
                    (forward-line -1))
                  (or (save-excursion
                        (when (re-search-backward
                               "^[ \t]*#\\+\\(?:begin\\|end\\)_\\(?:quote\\|example\\|src\\)\\_>\\|^\\*+ "
                               nil t)
                          (when (looking-at-p "^[ \t]*#\\+begin_")
                            (point))))
                      (point))))
               (region-end
                (progn
                  (goto-char end)
                  (unless (bolp) (forward-line 1))
                  (while (and (< (point) (point-max))
                              (or (looking-at-p geo-org--prop-regexp)
                                  (looking-at-p "^[ \t]*|")))
                    (forward-line 1))
                  (or (save-excursion
                        (when (re-search-forward
                               "^[ \t]*#\\+\\(?:begin\\|end\\)_\\(?:quote\\|example\\|src\\)\\_>\\|^\\*+ "
                               nil t)
                          (if (save-excursion
                                (goto-char (match-beginning 0))
                                (looking-at-p "^[ \t]*#\\+end_"))
                              (line-end-position)
                            (match-beginning 0))))
                      (point)))))
          (dolist (ov (overlays-in region-beg (min (point-max) (1+ region-end))))
            (when (overlay-get ov 'geo-book-block)
              (delete-overlay ov)))
          ;; 1. Quote, example, and src blocks
          (goto-char region-beg)
          (while (re-search-forward
                  "^[ \t]*#\\+begin_\\(quote\\|example\\|src\\)\\(?:[ \t].*\\)?$"
                  region-end t)
            (let ((begin-bol (match-beginning 0))
                  (begin-eol (match-end 0))
                  (kind (downcase (match-string-no-properties 1)))
                  (body-beg (line-beginning-position 2)))
              (when (and (re-search-forward
                          (format "^\\*+ \\|^[ \t]*#\\+end_%s\\(?:[ \t].*\\)?$" kind)
                          nil t)
                         (save-excursion
                           (goto-char (match-beginning 0))
                           (looking-at-p "^[ \t]*#\\+end_")))
                (let ((end-bol (match-beginning 0))
                      (end-eol (match-end 0)))
                  (when (> end-eol region-end)
                    (setq region-end end-eol))
                  (pcase kind
                    ("quote"
                     (when (< body-beg end-bol)
                       (let (non-empty quote-lines attrib-line)
                         (save-excursion
                           (goto-char body-beg)
                           (while (< (point) end-bol)
                             (let* ((lbol (line-beginning-position))
                                    (leol (line-end-position))
                                    (trimmed (string-trim (buffer-substring-no-properties lbol leol))))
                               (when (> (length trimmed) 0)
                                 (push (list lbol leol trimmed) non-empty)))
                             (forward-line 1)))
                         (setq non-empty (nreverse non-empty))
                         (if (and (>= (length non-empty) 2)
                                  (string-match-p
                                   "^[ \t]*\\(?:—\\|–\\|--\\|-\\)[ \t]+.+"
                                   (nth 2 (car (last non-empty)))))
                             (setq attrib-line (car (last non-empty))
                                   quote-lines (butlast non-empty))
                           (setq quote-lines non-empty))
                         (geo-org--strip-block-face
                          body-beg (if attrib-line (car attrib-line) end-bol) 'org-quote)
                         (dolist (ql quote-lines)
                           (pcase-let ((`(,lbol ,leol ,trimmed) ql))
                             (if (display-graphic-p)
                                 (let* ((has-open (and (eq ql (car quote-lines))
                                                       (not (string-match-p "\\`[\"“]" trimmed))))
                                        (has-close (and (eq ql (car (last quote-lines)))
                                                        (not (string-match-p "[\"”]\\'" trimmed))))
                                        (sample (concat
                                                 (when has-open (propertize "“ " 'face 'geo-org-quote-mark))
                                                 (propertize trimmed 'face 'org-quote)
                                                 (when has-close (propertize " ”" 'face 'geo-org-quote-mark))))
                                        (half-px (/ (string-pixel-width sample (current-buffer)) 2))
                                        (wrap-px (/ (string-pixel-width (propertize trimmed 'face 'org-quote)
                                                                        (current-buffer))
                                                    2))
                                        (lprefix (propertize " " 'display `(space :align-to (- center (,half-px)))))
                                        (wprefix (propertize " " 'display `(space :align-to (- center (,wrap-px))))))
                                   (geo-org--make-book-overlay
                                    lbol leol
                                    'line-prefix lprefix
                                    'wrap-prefix wprefix))
                               (let* ((base-half (max 4 (/ (min (length trimmed) 68) 2)))
                                      (half (if (and (= (length quote-lines) 1)
                                                     (not (string-match-p "\\`[\"“]" trimmed)))
                                                (1+ base-half)
                                              base-half))
                                      (lprefix (propertize " " 'display `(space :align-to (- center ,half))))
                                      (wprefix (propertize " " 'display `(space :align-to (- center ,(min 32 half))))))
                                 (geo-org--make-book-overlay
                                  lbol leol
                                  'line-prefix lprefix
                                  'wrap-prefix wprefix)))))
                         (when quote-lines
                           (pcase-let ((`(,fbol ,feol ,ftrimmed) (car quote-lines))
                                       (`(,lbol ,leol ,ltrimmed) (car (last quote-lines))))
                             (unless (string-match-p "\\`[\"“]" ftrimmed)
                               (let ((fpos (save-excursion
                                             (goto-char fbol)
                                             (skip-chars-forward " \t" feol)
                                             (point))))
                                 (geo-org--make-book-overlay
                                  fpos (min feol (1+ fpos))
                                  'before-string (propertize "“ " 'face 'geo-org-quote-mark))))
                             (unless (string-match-p "[\"”]\\'" ltrimmed)
                               (let ((lpos (save-excursion
                                             (goto-char leol)
                                             (skip-chars-backward " \t" lbol)
                                             (point))))
                                 (geo-org--make-book-overlay
                                  (max lbol (1- lpos)) lpos
                                  'after-string (propertize " ”" 'face 'geo-org-quote-mark))))))
                         (when attrib-line
                           (pcase-let ((`(,abol ,aeol ,_atrimmed) attrib-line))
                             (with-silent-modifications
                               (put-text-property abol aeol 'face 'geo-org-quote-attribution))
                             (unless (geo-org--delimiter-should-reveal-p abol aeol)
                               (save-excursion
                                 (goto-char abol)
                                 (when (re-search-forward "^[ \t]*\\(--\\|-\\)[ \t]+" aeol t)
                                   (geo-org--make-book-overlay
                                    (match-beginning 1) (match-end 1)
                                    'display "—"))))))))
                     (if (geo-org--delimiter-should-reveal-p begin-bol begin-eol)
                         (with-silent-modifications
                           (remove-text-properties begin-bol begin-eol '(display nil)))
                       (geo-org--make-book-overlay
                        begin-bol (min (point-max) (1+ begin-eol))
                        'face 'org-block-end-line
                        'invisible t))
                     (if (geo-org--delimiter-should-reveal-p end-bol end-eol)
                         (with-silent-modifications
                           (remove-text-properties end-bol end-eol '(display nil)))
                       (geo-org--make-book-overlay
                        end-bol (min (point-max) (1+ end-eol))
                        'face 'org-block-end-line
                        'invisible t)))
                    ("example"
                     (when (< body-beg end-bol)
                       (geo-org--strip-block-face body-beg end-bol 'geo-org-example)
                       (let ((prefix (concat "  "
                                             (propertize " "
                                                         'display '(space :width (1))
                                                         'face 'geo-org-example-bar)
                                             "  ")))
                         (geo-org--make-book-overlay
                          body-beg end-bol
                          'line-prefix prefix
                          'wrap-prefix prefix)))
                     (if (geo-org--delimiter-should-reveal-p begin-bol begin-eol)
                         (with-silent-modifications
                           (remove-text-properties begin-bol begin-eol '(display nil)))
                       (geo-org--make-book-overlay
                        begin-bol (min (point-max) (1+ begin-eol))
                        'face 'org-block-end-line
                        'invisible t))
                     (if (geo-org--delimiter-should-reveal-p end-bol end-eol)
                         (with-silent-modifications
                           (remove-text-properties end-bol end-eol '(display nil)))
                       (geo-org--make-book-overlay
                        end-bol (min (point-max) (1+ end-eol))
                        'face 'org-block-end-line
                        'invisible t)))
                    ("src"
                     (if (geo-org--delimiter-should-reveal-p begin-bol begin-eol)
                         (with-silent-modifications
                           (remove-text-properties begin-bol begin-eol '(display nil)))
                       (let* ((lang (save-excursion
                                      (goto-char begin-bol)
                                      (if (looking-at "^[ \t]*#\\+begin_src[ \t]+\\([^ \t\n]+\\)")
                                          (upcase (match-string-no-properties 1))
                                        "CODE")))
                              (icon (cond
                                     ((fboundp 'geo-codicon)
                                      (geo-codicon "nf-cod-code" 'geo-org-prop-header))
                                     ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
                                      (nerd-icons-codicon "nf-cod-code" :face 'geo-org-prop-header :v-adjust 0.0))
                                     (t ""))))
                         (geo-org--make-book-overlay
                          begin-bol (min (point-max) (1+ begin-eol))
                          'face 'geo-org-prop-header)
                         (geo-org--make-book-overlay
                          begin-bol begin-eol
                          'display ""
                          'after-string
                          (concat (propertize "  " 'face 'geo-org-prop-header)
                                  icon
                                  (propertize (concat (if (string-empty-p icon) "" "  ") lang)
                                              'face 'geo-org-prop-header)))))
                     (if (geo-org--delimiter-should-reveal-p end-bol end-eol)
                         (with-silent-modifications
                           (remove-text-properties end-bol end-eol '(display nil)))
                       (geo-org--make-book-overlay
                        end-bol (min (point-max) (1+ end-eol))
                        'face 'org-block-end-line)
                       (geo-org--make-book-overlay
                        end-bol end-eol
                        'display ""))
                     (when (< body-beg end-bol)
                       (geo-org--strip-block-face body-beg end-bol nil)
                       (let* ((nlines (max 1 (count-lines body-beg end-bol)))
                              (num-w (max 2 (length (number-to-string nlines))))
                              (num-fmt (format " %%%dd  " num-w))
                              (wrap-str (make-string (+ num-w 3) ?\s))
                              (i 1))
                         (save-excursion
                           (goto-char body-beg)
                           (while (< (point) end-bol)
                             (let* ((lbol (line-beginning-position))
                                    (lend (min end-bol (line-beginning-position 2)))
                                    (odd-p (cl-oddp i))
                                    (bg-face (if odd-p 'geo-org-code-odd 'geo-org-code-even))
                                    (lineno-face (if odd-p 'geo-org-code-lineno-odd 'geo-org-code-lineno-even)))
                               (geo-org--make-book-overlay
                                lbol lend
                                'face bg-face
                                'line-prefix (propertize (format num-fmt i) 'face lineno-face)
                                'wrap-prefix (propertize wrap-str 'face lineno-face)))
                             (setq i (1+ i))
                             (forward-line 1)))))))))))
          ;; 2. Unordered checklists: replace `- [X]' bullet + box with SVG checkbox
          (when (and (display-graphic-p) (fboundp 'geo-svg-checkbox))
            (goto-char region-beg)
            (while (re-search-forward
                    "^[ \t]*\\([-+*] \\(\\[[ X-]\\]\\)\\)\\(?: \\|$\\)"
                    region-end t)
              (let ((lbol (line-beginning-position))
                    (leol (line-end-position))
                    (mb (match-beginning 1))
                    (me (match-end 1))
                    (box (match-string-no-properties 2)))
                (unless (or (get-text-property mb 'src-block)
                            (geo-org--delimiter-should-reveal-p lbol leol))
                  (when-let* ((state (pcase box
                                       ("[ ]" 'empty)
                                       ("[-]" 'partial)
                                       ("[X]" 'done))))
                    (geo-org--make-book-overlay
                     mb me
                     'display (geo-svg-checkbox state)))))))
          ;; 3. Unified Obsidian-style frontmatter PROPERTIES card
          (goto-char region-beg)
          (while (re-search-forward geo-org--prop-regexp region-end t)
            (if (get-text-property (match-beginning 0) 'src-block)
                (forward-line 1)
              (let ((prop-lines nil))
                (beginning-of-line)
                (while (and (< (point) region-end)
                            (looking-at geo-org--prop-regexp)
                            (not (get-text-property (match-beginning 0) 'src-block)))
                  (push (list (match-beginning 0)
                              (match-end 0)
                              (downcase (match-string-no-properties 1))
                              (string-trim (match-string-no-properties 2)))
                        prop-lines)
                  (forward-line 1))
                (setq prop-lines (nreverse prop-lines))
                (let ((last-idx (1- (length prop-lines)))
                      (idx 0))
                  (dolist (pl prop-lines)
                    (pcase-let ((`(,lbol ,leol ,key ,val) pl))
                      (unless (geo-org--delimiter-should-reveal-p lbol leol)
                        (geo-org--make-book-overlay
                         lbol (min (point-max) (1+ leol))
                         'face 'geo-org-prop-row)
                        (let* ((display-key (if (equal key "filetags") "tags" key))
                               (icon-name (pcase key
                                            ("filetags" "nf-cod-tag")
                                            ("status" "nf-cod-pulse")
                                            ("bibliography" "nf-cod-book")
                                            ("date" "nf-cod-calendar")
                                            ("deadline" "nf-cod-watch")
                                            ("category" "nf-cod-symbol_property")
                                            ("target" "nf-cod-milestone")
                                            ("cast" "nf-cod-organization")
                                            ("place" "nf-cod-location")
                                            ("setting" "nf-cod-globe")
                                            ("genre" "nf-cod-library")
                                            ("arc" "nf-cod-compass")
                                            ("beat" "nf-cod-sparkle")
                                            ("mood" "nf-cod-heart")
                                            ("merged-into" "nf-cod-git_merge")
                                            ("timeline" "nf-cod-history")
                                            ("threads" "nf-cod-references")
                                            ("pov" "nf-cod-account")
                                            ("author" "nf-cod-person")
                                            (_ "nf-cod-symbol_property")))
                               (icon (cond
                                      ((fboundp 'geo-codicon)
                                       (geo-codicon icon-name 'geo-org-prop-key))
                                      ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
                                       (nerd-icons-codicon icon-name :face 'geo-org-prop-key :v-adjust 0.0))
                                      (t "")))
                               (left-col (concat (propertize "  " 'face 'geo-org-prop-row)
                                                 icon
                                                 (propertize (concat (if (string-empty-p icon) "" "  ") display-key)
                                                             'face 'geo-org-prop-key)))
                               (spacer (propertize " " 'display '(space :align-to 18)
                                                   'face 'geo-org-prop-row))
                               (right-col
                                (cond
                                 ((string-empty-p val)
                                  (propertize "—" 'face 'geo-org-prop-key))
                                 ((and (equal key "status")
                                       (display-graphic-p)
                                       (fboundp 'geo-svg-tag))
                                  (let ((pill-col (pcase (downcase val)
                                                    ("done" "#11c777")
                                                    ("revise" "#fec43f")
                                                    ("draft" "#79a8ff")
                                                    ("scene" "#b6a0ff")
                                                    ((or "used" "notes") "#86868e")
                                                    (_ "#86868e"))))
                                    (propertize (upcase val)
                                                'display (geo-svg-tag (upcase val) pill-col t))))
                                 ((and (equal key "filetags")
                                       (display-graphic-p)
                                       (fboundp 'geo-svg-tag))
                                  (let ((tags (split-string val ":" t "[ \t]+")))
                                    (if tags
                                        (mapconcat
                                         (lambda (tag)
                                           (propertize tag
                                                       'display (geo-svg-tag tag faded t)
                                                       'face 'geo-org-prop-row))
                                         tags
                                         (propertize " " 'display '(space :width (5))
                                                     'face 'geo-org-prop-row))
                                      (propertize "—" 'face 'geo-org-prop-key))))
                                 ((equal key "bibliography")
                                  (propertize (file-name-nondirectory val) 'face 'geo-org-prop-val))
                                 ((and (equal key "target")
                                       (string-match-p "\\`[0-9]+\\'" val))
                                  (propertize (format "%s words"
                                                      (geo-org--format-commas (string-to-number val)))
                                              'face 'geo-org-prop-val))
                                 (t
                                  (propertize val 'face 'geo-org-prop-val))))
                               (header-str (when (= idx 0)
                                             (concat
                                              (propertize "  " 'face 'geo-org-prop-header)
                                              (cond
                                               ((fboundp 'geo-codicon)
                                                (geo-codicon "nf-cod-list_selection" 'geo-org-prop-header))
                                               ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
                                                (nerd-icons-codicon "nf-cod-list_selection"
                                                                    :face 'geo-org-prop-header
                                                                    :v-adjust 0.0))
                                               (t ""))
                                              (propertize "  PROPERTIES\n" 'face 'geo-org-prop-header)))))
                          (apply #'geo-org--make-book-overlay
                                 lbol leol
                                 'display ""
                                 'after-string (concat left-col spacer right-col)
                                 (when header-str
                                   (list 'before-string header-str))))))
                    (cl-incf idx))))))
          ;; 4. Obsidian Org Tables
          (goto-char region-beg)
          (while (re-search-forward "^[ \t]*|.*$" region-end t)
            (if (get-text-property (match-beginning 0) 'src-block)
                (forward-line 1)
              (let ((trows nil)
                    (hline-re "^[ \t]*|[-+]+|[ \t]*$"))
                (beginning-of-line)
                (while (and (< (point) region-end)
                            (looking-at "^[ \t]*|.*$")
                            (not (get-text-property (match-beginning 0) 'src-block)))
                  (push (list (line-beginning-position)
                              (line-end-position)
                              (looking-at-p hline-re))
                        trows)
                  (forward-line 1))
                (setq trows (nreverse trows))
                (let* ((has-header (and (>= (length trows) 2)
                                        (not (nth 2 (nth 0 trows)))
                                        (nth 2 (nth 1 trows))))
                       (data-idx 0)
                       (row-idx 0))
                  (dolist (tr trows)
                    (pcase-let ((`(,lbol ,leol ,is-hline) tr))
                      (unless (geo-org--delimiter-should-reveal-p lbol leol)
                        (if is-hline
                            (geo-org--make-book-overlay
                             lbol (min (point-max) (1+ leol))
                             'invisible t)
                          (let* ((is-hdr (and has-header (= row-idx 0)))
                                 (row-face (if is-hdr 'geo-org-table-header 'geo-org-table-row)))
                            (unless is-hdr (cl-incf data-idx))
                            (geo-org--make-book-overlay
                             lbol (min (point-max) (1+ leol))
                             'face row-face)
                            ;; Preserve 1-cell Lilex monospace widths on bars.
                            (save-excursion
                              (goto-char lbol)
                              (let ((pipes nil))
                                (while (search-forward "|" leol t)
                                  (push (cons (match-beginning 0) (match-end 0)) pipes))
                                (setq pipes (nreverse pipes))
                                (when pipes
                                  (let ((first-p (car pipes))
                                        (last-p (car (last pipes))))
                                    (geo-org--make-book-overlay
                                     (car first-p) (cdr first-p)
                                     'display (propertize " " 'face row-face))
                                    (when (not (equal first-p last-p))
                                      (geo-org--make-book-overlay
                                       (car last-p) (cdr last-p)
                                       'display ""))
                                    (dolist (mid (butlast (cdr pipes)))
                                      (geo-org--make-book-overlay
                                       (car mid) (cdr mid)
                                       'display (propertize " " 'face row-face)))))))))))
                    (cl-incf row-idx))))))
          (cons 'jit-lock-bounds (cons region-beg region-end)))))))

(defun geo-org--book-blocks-sync-reveal ()
  "Reveal book-block delimiters, checklists, or filetags while editing in Meow insert state."
  (when (derived-mode-p 'org-mode)
    (let* ((case-fold-search t)
           (cur (when (and (bound-and-true-p meow-insert-mode)
                           (save-excursion
                             (forward-line 0)
                             (or (eq (get-text-property (point) 'face) 'geo-org-quote-attribution)
                                 (looking-at-p
                                  (concat "^[ \t]*#\\+\\(?:begin\\|end\\)_\\(?:quote\\|example\\|src\\)\\_>"
                                          "\\|^[ \t]*#\\+\\(?:filetags\\|bibliography\\|date\\|category\\|status\\|target\\|cast\\|place\\|setting\\|genre\\|arc\\|beat\\|mood\\|merged-into\\|timeline\\|threads\\|pov\\|deadline\\|author\\|subtitle\\):"
                                          "\\|^[ \t]*[-+*] \\[[ X-]\\]\\(?: \\|$\\)"
                                          "\\|^[ \t]*|")))))
                  (cons (line-beginning-position) (line-end-position)))))
      (when (and geo-org--revealed-delimiter
                 (not (equal geo-org--revealed-delimiter cur)))
        (let ((old geo-org--revealed-delimiter))
          (setq geo-org--revealed-delimiter nil)
          (jit-lock-refontify (car old) (min (point-max) (1+ (cdr old))))))
      (when (and cur (not (equal geo-org--revealed-delimiter cur)))
        (setq geo-org--revealed-delimiter cur)
        (dolist (ov (overlays-in (car cur) (min (point-max) (1+ (cdr cur)))))
          (when (and (overlay-get ov 'geo-book-block)
                     (>= (overlay-start ov) (car cur))
                     (<= (overlay-end ov) (min (point-max) (1+ (cdr cur)))))
            (delete-overlay ov)))
        (with-silent-modifications
          (remove-text-properties (car cur) (cdr cur) '(display nil)))))))

(defun geo-org--book-blocks-post-command ()
  "Keep delimiter reveal synchronized while moving in Meow insert state."
  (when (or geo-org--revealed-delimiter (bound-and-true-p meow-insert-mode))
    (geo-org--book-blocks-sync-reveal)))

(defun geo-org-book-blocks ()
  "Enable published-book styling for Org quote and example blocks."
  (add-hook 'jit-lock-functions #'geo-org--fontify-book-blocks 'append t)
  (jit-lock-register #'geo-org--fontify-book-blocks)
  (add-hook 'meow-insert-enter-hook #'geo-org--book-blocks-sync-reveal nil t)
  (add-hook 'meow-insert-exit-hook #'geo-org--book-blocks-sync-reveal nil t)
  (add-hook 'post-command-hook #'geo-org--book-blocks-post-command nil t))

(add-hook 'org-mode-hook #'geo-org-book-blocks)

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

(use-package org-tidy
  :hook (org-mode . org-tidy-mode)
  :custom
  (org-tidy-properties-style 'invisible)
  (org-tidy-general-drawer-flag nil))

;;; Zettelkasten (Org-roam)

(defun geo-roam-template (key type &optional body immediate)
  "Return an Org-roam capture template for TYPE under KEY.
With BODY, seed the note body; with IMMEDIATE, finish capture at once."
  (let ((template (if (and body (string-search "%?" body))
                      body
                    (concat (or body "") "%?"))))
    `(,key ,type plain ,template
           :target (file+head "${slug}.org"
                              ,(format "#+title: ${title}\n#+filetags: :%s:\n#+startup: content\n\n" type))
           ,@(when immediate '(:immediate-finish t))
           :unnarrowed t)))

(use-package org-roam
  :after org
  :demand t
  :custom
  (org-roam-directory (geo-org-file "roam/"))
  (org-roam-db-location (geo-state-file "org-roam.db"))
  (org-roam-extract-new-file-path "${slug}.org")
  (org-roam-completion-everywhere t)
  (org-roam-node-display-template
   (concat "${title:*} " (propertize "${tags:30}" 'face 'shadow)))
  (org-roam-capture-templates
   (list (geo-roam-template "p" "permanent")
         (geo-roam-template "l" "literature" "- Source :: %?\n\n")
         (geo-roam-template "c" "course"
                            "- Course :: %?\n- Topic :: \n\n* Key Ideas\n\n* Examples\n\n* Questions\n")
         (geo-roam-template "d" "doc"
                            "#+options: toc:2 num:nil\n\n* Overview\n%?\n\n* Architecture\n\n* References\n")
         (geo-roam-template "i" "index")))
  :config
  ;; Surface explicit backlinks, ROAM_REFS links, and plain-text mentions so
  ;; connections emerge naturally without manual upkeep.
  (setq org-roam-mode-sections
        (list #'org-roam-backlinks-section
              #'org-roam-reflinks-section
              #'org-roam-unlinked-references-section))
  (add-to-list 'display-buffer-alist
               '("\\`\\*org-roam\\*\\'"
                 (display-buffer-in-side-window)
                 (side . right)
                 (slot . 0)
                 (window-width . 0.3)))
  (org-roam-db-autosync-mode 1))

(defun geo-roam-insert-immediate ()
  "Insert an `id:' link to a note, creating a permanent stub silently if needed."
  (interactive)
  (org-roam-node-insert nil :templates (list (geo-roam-template "p" "permanent" nil t))))

(defun geo-roam-find-index ()
  "Open or create an `:index:' MOC note."
  (interactive)
  (org-roam-node-find
   nil nil
   (lambda (node) (member "index" (org-roam-node-tags node)))
   nil
   :templates (list (geo-roam-template "i" "index"))))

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

(use-package org-roam-dailies
  :after org-roam
  :commands (org-roam-dailies-goto-today
             org-roam-dailies-goto-date
             org-roam-dailies-capture-today)
  :custom
  (org-roam-dailies-directory "daily/")
  (org-roam-dailies-capture-templates
   '(("d" "default" entry
      "* %<%H:%M> %?"
      :target (file+head+olp "%<%Y-%m-%d>.org"
                             "#+title: %<%Y-%m-%d %a>\n#+filetags: :daily:\n#+startup: content\n\n* Fleeting\n"
                             ("Fleeting")))))
  :config
  (make-directory (expand-file-name org-roam-dailies-directory org-roam-directory) t))

(use-package consult-org-roam
  :after org-roam
  :demand t
  :init
  (defvar org-roam-buffer-open-buffer-list nil)
  :config
  (consult-org-roam-mode 1))

(use-package org-roam-ui
  :defer t
  :custom
  (org-roam-ui-open-on-start t))

(defun geo-notes-search ()
  "Search the notes directory."
  (interactive)
  (consult-ripgrep org-directory))

(use-package ox-pandoc
  :after ox)

(use-package ox-epub
  :after ox)

(use-package ox-gfm
  :after ox)

(use-package org-transclusion
  :after org
  :commands (org-transclusion-add
             org-transclusion-add-all
             org-transclusion-remove
             org-transclusion-remove-all
             org-transclusion-mode
             org-transclusion-open-source
             org-transclusion-live-sync-start)
  :custom
  (org-transclusion-exclude-elements '(property-drawer keyword))
  :config
  (defun geo-org-transclusion-propertize ()
    "Render transcluded prose with a clean 1px inline vertical hairline."
    (if (not (display-graphic-p))
        (propertize "| " 'face 'org-transclusion)
      (concat (propertize " " 'display '(space :width (1)) 'face 'geo-org-transclusion-bar)
              (propertize " " 'display '(space :width (10))))))
  (defun geo-org-transclusion-propertize-source ()
    "Render transclusion source prose with a clean 1px inline vertical hairline."
    (if (not (display-graphic-p))
        (propertize "| " 'face 'org-transclusion-source)
      (concat (propertize " " 'display '(space :width (1)) 'face 'geo-org-transclusion-source-bar)
              (propertize " " 'display '(space :width (10))))))
  (advice-add 'org-transclusion-propertize-transclusion :override #'geo-org-transclusion-propertize)
  (advice-add 'org-transclusion-propertize-source :override #'geo-org-transclusion-propertize-source))

(use-package org-cliplink
  :commands (org-cliplink org-cliplink-capture))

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
