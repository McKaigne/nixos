;;; ui.el -*- lexical-binding: t -*-

;;; Frame & Typography

(add-to-list 'default-frame-alist `(alpha-background . ,geo-glass))
(add-to-list 'default-frame-alist '(borders-respect-alpha-background . t))
(defconst geo-popup-alpha 92
  "Background opacity percentage for floating popups and child frames.")
(set-fringe-mode '(6 . 6))
(setq-default line-spacing 0.05)
(setq x-underline-at-descent-line t
      underline-minimum-offset 2)

(defun geo-prose-line-spacing ()
  "Use editorial leading in long-form prose and documentation."
  (setq-local line-spacing 0.1))

(dolist (hook '(org-mode-hook markdown-mode-hook nov-mode-hook
                help-mode-hook helpful-mode-hook devdocs-mode-hook
                Info-mode-hook Man-mode-hook))
  (add-hook hook #'geo-prose-line-spacing))

(defun geo-elfeed-line-spacing ()
  "Use generous editorial leading in Elfeed article reading buffers."
  (setq-local line-spacing 0.15))

(add-hook 'elfeed-show-mode-hook #'geo-elfeed-line-spacing)

(defun geo-dense-line-spacing ()
  "Use Lilex's natural leading (~1.36x em) in scannable lists, tables, and prompts."
  (setq-local line-spacing 0))

(dolist (hook '(dired-mode-hook csv-mode-hook geo-sheet-mode-hook
                sqlite-mode-hook minibuffer-setup-hook))
  (add-hook hook #'geo-dense-line-spacing))

(set-face-attribute 'default nil :family geo-font :weight 'regular)
(set-face-attribute 'fixed-pitch nil :family geo-font)
(set-face-attribute 'fixed-pitch-serif nil :family geo-font)
(set-face-attribute 'variable-pitch nil :family geo-font)

(defun geo-fontsets (&optional frame)
  "Ensure Nerd icons, braille and emoji glyphs resolve cleanly on FRAME."
  (when (display-graphic-p frame)
    (set-fontset-font t '(#xe000 . #xffdd) (font-spec :family "Symbols Nerd Font Mono") frame 'prepend)
    (set-fontset-font t '(#xf0000 . #xfffff) (font-spec :family "Symbols Nerd Font Mono") frame 'prepend)
    (set-fontset-font t '(#xe000 . #xffdd) (font-spec :family geo-icon-font) frame 'prepend)
    (set-fontset-font t '(#xf0000 . #xfffff) (font-spec :family geo-icon-font) frame 'prepend)
    ;; Lilex has no Braille glyphs; DejaVu Sans renders clean empty U+2800 with no guide dots.
    (set-fontset-font t '(#x2800 . #x28ff) (font-spec :family "DejaVu Sans") frame 'prepend)
    (set-fontset-font t 'emoji (font-spec :family "Noto Color Emoji") frame 'prepend)))

(add-hook 'after-make-frame-functions #'geo-fontsets)
(add-to-list 'face-font-rescale-alist '("DejaVu Sans" . 0.82))
(geo-fontsets)

(use-package nerd-icons
  :demand t
  :custom
  (nerd-icons-font-family geo-icon-font)
  (nerd-icons-color-icons nil)
  :config
  (setq nerd-icons-color-icons nil))

(with-eval-after-load 'nerd-icons
  (setq nerd-icons-color-icons nil))

(defun geo-icon (name face &optional family fallback v-adjust)
  "Render Nerd Icon NAME in FAMILY (`cod', `md', or `oct') styled with FACE.
Falls back to FALLBACK (default \"\") in non-graphical frames.  Explicitly
preserves `:family' and `:inherit' so `nerd-icons-color-icons' nil never
strips the face or lets buffer faces bleed onto icons."
  (let ((fn (pcase family
              ('md #'nerd-icons-mdicon)
              ('oct #'nerd-icons-octicon)
              (_ #'nerd-icons-codicon))))
    (if (and (display-graphic-p) (fboundp fn))
        (let* ((raw (funcall fn name :v-adjust (or v-adjust 0.0)))
               (fam (or (plist-get (get-text-property 0 'face raw) :family)
                        "Symbols Nerd Font Mono")))
          (propertize (substring-no-properties raw)
                      'face (list :family fam :inherit face)
                      'display (get-text-property 0 'display raw)
                      'rear-nonsticky t))
      (propertize (or fallback "") 'face face))))

;;; Frame Flattening & Spacious Padding

(defvar geo-flat-faces
  '(tab-bar tab-bar-tab tab-bar-tab-inactive tab-line tab-line-tab
    tab-line-tab-active tab-line-tab-inactive tab-line-tab-current))

(defun geo-set-face-override (face spec)
  "Apply face override SPEC on FACE only when it differs from the active override."
  (unless (equal (get face 'face-override-spec) spec)
    (face-spec-set face spec 'face-override-spec)))

;; Use `face-override-spec' and hook `after-make-frame-functions' as well as
;; `server-after-make-frame-hook' and `enable-theme-functions' (depth 85, after
;; `spacious-padding' at 0 and before `geo-transparent-background' at 90).
;; Skipping child frames preserves popup overrides like `geo-corfu-match-fringe'.
(defun geo-flatten-frame (&optional frame-or-theme &rest _)
  "Give bars, fringes and dividers the theme's background, with no borders."
  (unless (and (framep frame-or-theme) (frame-parent frame-or-theme))
    (let ((background (or (let ((bg (face-background 'default (seq-find #'display-graphic-p
                                                                       (frame-list))
                                                     t)))
                            (and (stringp bg) (string-match-p "\\`#[[:xdigit:]]\\{6\\}\\'" bg) bg))
                          (and (fboundp 'modus-themes-get-color-value)
                               (modus-themes-get-color-value 'bg-main))))
          (border (and (fboundp 'modus-themes-get-color-value)
                       (modus-themes-get-color-value 'border))))
      (when (and (stringp background) (string-match-p "\\`#[[:xdigit:]]\\{6\\}\\'" background))
        (dolist (face geo-flat-faces)
          (when (facep face)
            (set-face-attribute face nil :background background :box nil
                                :overline nil :underline nil)))
        (dolist (face '(mode-line-highlight header-line-highlight))
          (when (facep face)
            (set-face-attribute face nil :box nil)))
        (dolist (face '(fringe internal-border))
          (geo-set-face-override face `((t :background ,background))))
        (geo-set-face-override 'vertical-border
                               `((t :foreground ,(or border background)
                                    :background ,background)))
        (dolist (face '(window-divider window-divider-first-pixel window-divider-last-pixel))
          (geo-set-face-override face `((t :foreground ,background
                                           :background ,background))))))))

(add-hook 'enable-theme-functions #'geo-flatten-frame 85)
(add-hook 'after-make-frame-functions #'geo-flatten-frame 85)
(add-hook 'server-after-make-frame-hook #'geo-flatten-frame 85)

;; `spacious-padding-set-faces' queries `default' on `selected-frame', which
;; falls back to `"black"' on `initial_terminal' or TTY frames (including
;; `after-make-frame-functions' before the new GUI frame is selected).
;; Evaluate inside a graphical frame or temporarily resolve `bg-main'/`fg-main'.
(defun geo-spacious-padding-set-faces (orig &rest args)
  "Run `spacious-padding-set-faces' with resolved theme colors, never \"black\"."
  (if-let* ((frame (or (and (display-graphic-p) (selected-frame))
                       (seq-find #'display-graphic-p (frame-list)))))
      (with-selected-frame frame
        (apply orig args))
    (when-let* (((fboundp 'modus-themes-get-color-value))
                (bg (modus-themes-get-color-value 'bg-main)))
      (let* ((frame (selected-frame))
             (fg (modus-themes-get-color-value 'fg-main))
             (cur-bg (face-attribute 'default :background frame))
             (cur-fg (face-attribute 'default :foreground frame)))
        (set-face-attribute 'default frame :background bg)
        (when fg (set-face-attribute 'default frame :foreground fg))
        (unwind-protect
            (apply orig args)
          (set-face-attribute 'default frame :background cur-bg :foreground cur-fg)
          (when (fboundp 'geo-transparent-background)
            (geo-transparent-background)))))))

(use-package spacious-padding
  :demand t
  :custom
  (spacious-padding-widths '(:internal-border-width 24 :header-line-width 0
                             :mode-line-width 0 :tab-width 0
                             :right-divider-width 1 :scroll-bar-width 0
                             :fringe-width 6))
  :config
  (advice-add 'spacious-padding-set-faces :around #'geo-spacious-padding-set-faces)
  (spacious-padding-mode 1))

;;; Shared Semantic Faces & Color Helpers

(defface geo-faded
  '((t :inherit shadow))
  "Face for secondary text: paths, annotations and hints.")

(defface geo-salient
  '((t :inherit font-lock-function-name-face))
  "Face for text that should stand out with the theme's accent.")

(defface geo-popout
  '((t :inherit error))
  "Face for text that must catch the eye.")

(defface geo-strong
  '((t :weight semibold))
  "Face for structural text such as headings.")

(defface geo-subtle
  '((t :inherit highlight))
  "Face for a background that sets an area apart.")

(defface geo-pulse
  '((t :inherit geo-subtle))
  "Face for the pulse that marks the line after a jump.")

(defface geo-dirvish-guide-bar
  '((t :inherit geo-faded))
  "Face for flush 1px vertical subtree guide bars in Dirvish.")

(defface geo-card-row
  '((t :inherit default :extend t))
  "Face for full-width card rows in Obsidian-style property and feed cards.")

(defface geo-card-header
  '((t :inherit geo-faded :weight semibold))
  "Face for tracked micro-headers above card blocks.")

(defface geo-card-sub-header
  '((t :inherit geo-faded :weight semibold))
  "Face for column label sub-headers inside fused card headers.")

(defface geo-card-key
  '((t :inherit geo-faded))
  "Face for card key labels and muted metadata.")

(defface geo-card-val
  '((t :inherit default))
  "Face for card values.")

(defface geo-tty-border
  '((t :inherit shadow))
  "Face of window dividers and child frame borders in a terminal.")

(defvar geo-label-cache (make-hash-table :test #'equal))

(defun geo-mix-colors (color base amount)
  "Mix hex COLOR into hex BASE by AMOUNT, from 0 to 1."
  (let ((rgb (and (stringp color) (color-values-from-color-spec color)))
        (under (and (stringp base) (color-values-from-color-spec base))))
    (if (and rgb under)
        (apply #'format "#%02x%02x%02x"
               (cl-mapcar (lambda (a b) (round (/ (+ (* amount a) (* (- 1 amount) b)) 257.0)))
                          rgb under))
      color)))

(defun geo-hex-color (color fallback)
  "Return COLOR when it is a #RRGGBB hex string, else modus palette FALLBACK."
  (if (and (stringp color) (string-match-p "\\`#[[:xdigit:]]\\{6\\}\\'" color))
      color
    (and (fboundp 'modus-themes-get-color-value)
         (modus-themes-get-color-value fallback))))

(defun geo-shade (amount)
  "Return the theme's text color mixed into its background by AMOUNT."
  (geo-mix-colors
   (geo-hex-color (face-foreground 'default nil t) 'fg-main)
   (geo-hex-color (face-background 'default nil t) 'bg-main)
   amount))

(defun geo-faded-color ()
  "Return the theme's text color faded halfway into the background."
  (geo-shade 0.5))

;;; SVG Pills

(defun geo-svg-cached (key draw)
  "Return the image for KEY in the window's font, calling DRAW to make it."
  (let ((key (list key (window-font-width) (window-font-height) line-spacing)))
    (or (gethash key geo-label-cache)
        (puthash key (funcall draw) geo-label-cache))))

(defun geo-svg-metrics ()
  "Return font metrics plist for status pills in the current window."
  (let* ((fh (window-font-height))
         ;; Fractional `line-spacing' is a ratio of the font height, not pixels.
         (extra (cond ((integerp line-spacing) line-spacing)
                      ((floatp line-spacing) (* fh line-spacing))
                      (t 0)))
         (ch (+ fh extra))
         (pt (* (/ (face-attribute 'default :height nil t) 10.0)
                (/ (float fh) (frame-char-height))))
         (info (font-info (format "%s-%.1f" geo-font pt)))
         (fsize (* (aref info 2) 0.80))
         (tcw (* (aref info 11) 0.88))
         (h (max 20 (round ch))))
    (list :h h :fsize fsize :tcw tcw)))

(defun geo-svg-tag (label color &optional filled font-family)
  "Return an SVG pill showing LABEL in COLOR, FILLED or hollow (transparent).
Optional FONT-FAMILY overrides `geo-font'."
  (let ((family (or font-family geo-font)))
    (geo-svg-cached
     (list 'tag label color filled family)
     (lambda ()
       (require 'svg)
       (let* ((m (geo-svg-metrics))
              (h (plist-get m :h))
              (fsize (plist-get m :fsize))
              (tcw (plist-get m :tcw))
              (w (max 28 (round (+ (* (length label) tcw) 14))))
              (r 5.5)
              (page (or (geo-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
              (svg (svg-create (* w 2) (* h 2)
                               :viewBox (format "0 0 %d %d" w h))))
         (if filled
             (svg-rectangle svg 0 0 w h :fill color :rx r)
           (svg-rectangle svg 0.5 0.5 (- w 1.0) (- h 1.0)
                          :fill "none" :stroke color :stroke-width 1
                          :stroke-opacity "0.65" :rx (- r 0.5)))
         (svg-text svg label
                   :font-family family
                   :font-weight (if filled 700 600)
                   :font-size (format "%.2f" fsize)
                   :letter-spacing "0.04em"
                   :text-anchor "middle"
                   :dominant-baseline "central"
                   :fill (if filled page color)
                   :x (/ w 2.0) :y (+ (/ h 2.0) 0.5))
         (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic))))))

;;; Declarative Modus Theme Customizations

;; Expand `modus-themes-with-colors' during standalone byte-compilation and
;; Emacs's JIT native-comp worker, where `etc/themes/' is not on `load-path'.
(eval-when-compile
  (let ((load-path (cons (expand-file-name "themes" data-directory) load-path)))
    (require 'modus-themes)))

(defun geo-apply-theme-faces (&optional _theme &rest _)
  "Apply GeoMacs face overrides declaratively onto `modus-vivendi-tinted'.
`custom-theme-set-faces' registers specs on the theme itself, so Emacs themes
lazy packages automatically as soon as they load — no `with-eval-after-load'
hook list required."
  (when (and (bound-and-true-p custom-enabled-themes)
             (fboundp 'modus-themes-with-colors))
    (clrhash geo-label-cache)
    (let ((theme (car custom-enabled-themes)))
      (modus-themes-with-colors
        (let* ((faded (geo-mix-colors fg-main bg-main 0.5))
               (subtle (geo-mix-colors fg-main bg-main 0.07))
               (strong (geo-mix-colors fg-main bg-main 0.16))
               (hl-bg (geo-mix-colors fg-main bg-main 0.04))
               (hl-bg-inactive (geo-mix-colors fg-main bg-main 0.02))
               (bg-bar-active (geo-mix-colors bg-dim bg-main 0.60))
               (bg-bar-inactive (geo-mix-colors bg-dim bg-main 0.25))
               (popup-hl (geo-mix-colors fg-main bg-dim 0.06))
               (block-bg (geo-mix-colors bg-dim bg-main 0.32))
               (strip-rw (geo-mix-colors border bg-bar-active 0.45))
               (strip-inact (geo-mix-colors border bg-bar-inactive 0.22))
               (guide-bg (geo-mix-colors fg-main bg-main 0.30))
               (salient fg-link)
               (popout err))
          (setq pdf-view-midnight-colors (cons fg-main bg-main))
          (custom-theme-set-faces
           theme
           ;; Core semantic roles & typography
           `(geo-faded ((t :inherit nil :foreground ,faded)))
           `(geo-salient ((t :inherit nil :foreground ,salient)))
           `(geo-popout ((t :inherit nil :foreground ,popout)))
           `(geo-strong ((t :inherit nil :family ,geo-bold-font :foreground ,fg-main :weight semibold)))
           `(geo-subtle ((t :inherit nil :background ,subtle)))
           `(geo-pulse ((t :inherit nil :background ,strong :extend t)))
           `(geo-tty-border ((t :foreground ,border)))
           `(bold ((t :inherit geo-strong :family ,geo-bold-font :weight bold)))
           `(bold-italic ((t :inherit geo-strong :family ,geo-bold-italic-font :weight bold :slant italic)))
           `(italic ((t :inherit geo-faded :family ,geo-italic-font :weight regular :slant italic)))
           `(font-lock-comment-face ((t :inherit modus-themes-slant :family ,geo-italic-font :foreground ,comment :weight regular :slant italic)))
           `(font-lock-comment-delimiter-face ((t :inherit font-lock-comment-face)))
           `(font-lock-doc-face ((t :family ,geo-italic-font :foreground ,docstring :weight regular :slant italic)))
           `(font-lock-doc-markup-face ((t :family ,geo-italic-font :foreground ,docstring :weight regular :slant italic)))
           ;; Highlights, chrome, gutters, cursors
           `(hl-line ((t :inherit nil :background ,hl-bg :extend t)))
           `(highlight ((t :inherit nil :background ,hl-bg :extend t)))
           `(secondary-selection ((t :inherit nil :background ,bg-dim :foreground unspecified :extend nil)))
           `(fill-column-indicator ((t :foreground ,bg-inactive :background unspecified)))
           `(minibuffer-prompt ((t :inherit geo-faded :foreground unspecified :weight normal)))
           `(cursor ((t :background ,fg-main)))
           `(line-number ((t :inherit default :family ,geo-font :foreground ,fg-dim :background unspecified)))
           `(line-number-current-line ((t :inherit line-number :family ,geo-font :foreground ,fg-main :background unspecified :weight bold)))
           `(margin ((t :inherit default :background unspecified)))
           `(mode-line ((t :inherit nil :family ,geo-font :height 0.96 :background ,bg-bar-active :foreground ,fg-main :box nil :overline nil :underline nil)))
           `(mode-line-active ((t :inherit mode-line)))
           `(header-line ((t :inherit mode-line)))
           `(mode-line-inactive ((t :inherit nil :family ,geo-font :height 0.96 :background ,bg-bar-inactive :foreground ,faded :box nil :overline nil :underline nil)))
           `(header-line-inactive ((t :inherit mode-line-inactive)))
           `(child-frame-border ((t :background ,border)))
           ;; Vertico, Orderless, Marginalia, Consult, Corfu, Eldoc, Which-key
           `(vertico-current ((t :inherit nil :background ,hl-bg :extend t)))
           `(consult-preview-line ((t :inherit nil :background ,hl-bg :extend t)))
           `(vertico-group-title ((t :inherit geo-faded :weight semibold :slant normal)))
           `(vertico-group-separator ((t :inherit geo-faded :strike-through nil)))
           `(orderless-match-face-0 ((t :inherit nil :background unspecified :foreground ,salient :weight bold)))
           `(orderless-match-face-1 ((t :inherit nil :background unspecified :foreground ,salient :weight bold)))
           `(orderless-match-face-2 ((t :inherit nil :background unspecified :foreground ,salient :weight bold)))
           `(orderless-match-face-3 ((t :inherit nil :background unspecified :foreground ,salient :weight bold)))
           `(completions-common-part ((t :inherit nil :background unspecified :foreground ,salient :weight bold)))
           `(marginalia-key ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold)))
           `(marginalia-documentation ((t :inherit geo-faded :family ,geo-font :weight normal :slant normal)))
           `(marginalia-file-priv-dir ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-exec ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-link ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-no ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-other ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-rare ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-read ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-file-priv-write ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-mode ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-size ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-date ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-type ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-value ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-version ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-char ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-list ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-number ((t :inherit geo-faded :family ,geo-font)))
           `(marginalia-installed ((t :inherit geo-faded :family ,geo-font)))
           `(corfu-default ((t :family ,geo-font :slant normal :background ,bg-dim :foreground ,fg-main)))
           `(corfu-popupinfo ((t :inherit corfu-default :family ,geo-font :weight regular :slant normal :background ,bg-dim :foreground ,fg-main :height 1.0)))
           `(corfu-current ((t :inherit nil :family ,geo-font :slant normal :background ,popup-hl :foreground ,fg-main :weight bold)))
           `(corfu-bar ((t :background ,fg-dim)))
           `(corfu-border ((t :background ,border)))
           `(corfu-annotations ((t :inherit nil :family ,geo-font :foreground ,fg-dim :slant normal)))
           `(corfu-deprecated ((t :inherit geo-faded :foreground unspecified :strike-through t)))
           `(completion-preview ((t :inherit geo-faded :foreground unspecified)))
           `(completion-preview-common ((t :inherit geo-faded :foreground unspecified :underline nil)))
           `(completion-preview-exact ((t :inherit geo-faded :foreground unspecified :underline t)))
           `(eldoc-box-body ((t :inherit nil :family ,geo-font :weight regular :slant normal :background ,bg-dim :foreground ,fg-main)))
           `(eldoc-box-border ((t :background ,border)))
           `(which-key-key-face ((t :inherit nil :family ,geo-font :foreground ,salient :weight bold)))
           `(which-key-separator-face ((t :inherit geo-faded)))
           `(which-key-group-description-face ((t :inherit geo-strong :family ,geo-font)))
           `(which-key-command-description-face ((t :inherit nil :family ,geo-font :foreground ,fg-main)))
           `(which-key-note-face ((t :inherit geo-faded)))
           `(which-key-special-key-face ((t :inherit geo-faded)))
           ;; Meow, Avy, Ace-window, Iedit, Wgrep, Embrace
           `(meow-normal-cursor ((t :background ,fg-main)))
           `(meow-unknown-cursor ((t :background ,fg-main)))
           `(meow-insert-cursor ((t :background ,fg-main)))
           `(meow-beacon-cursor ((t :background ,fg-main)))
           `(meow-motion-cursor ((t :background ,fg-main)))
           `(meow-keypad-cursor ((t :background ,fg-main)))
           `(meow-beacon-fake-cursor ((t :inherit nil :background ,magenta-cooler :foreground ,bg-main :weight bold :extend nil)))
           `(meow-beacon-fake-selection ((t :inherit nil :background ,bg-lavender :foreground ,fg-main :box (:line-width (-1 . -1) :color ,magenta-cooler))))
           `(meow-position-highlight-number ((t :inherit nil :family ,geo-font :background unspecified :box nil :height unspecified :foreground ,fg-dim :weight regular)))
           `(meow-position-highlight-number-1 ((t :inherit meow-position-highlight-number)))
           `(meow-position-highlight-reverse-number-1 ((t :inherit meow-position-highlight-number)))
           `(meow-position-highlight-number-2 ((t :inherit nil :family ,geo-font :background unspecified :box nil :height unspecified :foreground ,faded :weight regular)))
           `(meow-position-highlight-reverse-number-2 ((t :inherit meow-position-highlight-number-2)))
           `(meow-position-highlight-number-3 ((t :inherit meow-position-highlight-number-2)))
           `(meow-position-highlight-reverse-number-3 ((t :inherit meow-position-highlight-number-2)))
           `(meow-region-cursor-1 ((t :inherit nil :background ,bg-blue-intense :foreground ,fg-main)))
           `(meow-region-cursor-2 ((t :inherit nil :background ,bg-completion :foreground ,fg-main)))
           `(meow-region-cursor-3 ((t :inherit nil :background ,bg-blue-subtle :foreground ,fg-main)))
           `(meow-search-highlight ((t :inherit nil :background ,bg-hover :foreground unspecified :weight unspecified)))
           `(meow-search-indicator ((t :inherit nil :family ,geo-font :foreground ,fg-dim :weight regular)))
           `(meow-cheatsheet-highlight ((t :inherit meow-cheatsheet-command :foreground ,blue-cooler :weight bold)))
           `(meow-keypad-cannot-display ((t :inherit geo-faded :foreground unspecified)))
           `(avy-background-face ((t :inherit nil :foreground ,faded :background unspecified)))
           `(avy-lead-face ((t :inherit nil :family ,geo-font :background unspecified :box nil :foreground ,salient :weight bold)))
           `(avy-lead-face-0 ((t :inherit nil :family ,geo-font :background unspecified :box nil :foreground ,magenta-cooler :weight bold)))
           `(avy-lead-face-1 ((t :inherit nil :family ,geo-font :background unspecified :box nil :foreground ,fg-dim :weight regular)))
           `(avy-lead-face-2 ((t :inherit nil :family ,geo-font :background unspecified :box nil :foreground ,salient :weight bold)))
           `(avy-goto-char-timer-face ((t :inherit nil :background ,bg-hover :foreground unspecified :weight unspecified)))
           `(aw-background-face ((t :inherit nil :foreground ,faded :background unspecified)))
           `(aw-leading-char-face ((t :inherit nil :family ,geo-font :background unspecified :box nil :foreground ,salient :weight bold :height 1.8)))
           `(iedit-occurrence ((t :inherit nil :background ,bg-lavender :foreground ,fg-main :box (:line-width (-1 . -1) :color ,magenta-cooler))))
           `(iedit-read-only-occurrence ((t :inherit nil :background ,bg-dim :foreground ,fg-dim :box (:line-width (-1 . -1) :color ,border))))
           `(wgrep-face ((t :inherit nil :background ,bg-blue-subtle :foreground ,fg-main)))
           `(wgrep-file-face ((t :inherit nil :background ,bg-dim :foreground ,blue-cooler)))
           `(wgrep-done-face ((t :inherit nil :foreground ,cyan-cooler :background unspecified)))
           `(wgrep-delete-face ((t :inherit nil :foreground ,magenta-warmer :strike-through t :background unspecified)))
           `(wgrep-reject-face ((t :inherit nil :foreground ,magenta-warmer :weight bold :background unspecified)))
           `(embrace-help-key-face ((t :inherit nil :family ,geo-font :foreground ,salient :weight bold)))
           `(embrace-help-separator-face ((t :inherit nil :family ,geo-font :foreground ,faded)))
           `(embrace-help-pair-face ((t :inherit nil :family ,geo-font :foreground ,fg-main :background ,hl-bg :weight semibold)))
           `(embrace-help-mark-func-face ((t :inherit nil :family ,geo-font :foreground ,fg-dim)))
           ;; Dired & Dirvish
           `(dired-header ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold)))
           `(dired-directory ((t :inherit nil :foreground ,fg-main :weight semibold)))
           `(nerd-icons-dired-dir-face ((t :inherit nil :foreground ,fg-main :weight semibold)))
           `(dirvish-hl-line ((t :inherit nil :background ,hl-bg :extend t)))
           `(dirvish-hl-line-inactive ((t :inherit nil :background ,hl-bg-inactive :extend t)))
           `(geo-dirvish-guide-bar ((t :inherit nil :background ,guide-bg)))
           `(dirvish-file-size ((t :inherit geo-faded :foreground unspecified :family ,geo-font)))
           `(dirvish-file-time ((t :inherit geo-faded :foreground unspecified :family ,geo-font)))
           `(dirvish-subtree-state ((t :inherit geo-faded :foreground unspecified)))
           `(dirvish-subtree-guide ((t :inherit geo-faded :foreground unspecified)))
           `(dirvish-collapse-dir-face ((t :inherit geo-faded :foreground unspecified)))
           `(dirvish-collapse-empty-dir-face ((t :inherit geo-faded :foreground unspecified)))
           `(dirvish-inactive ((t :inherit geo-faded :foreground unspecified)))
           `(dirvish-free-space ((t :inherit geo-salient :foreground unspecified)))
           `(dirvish-media-info-heading ((t :inherit geo-strong :foreground unspecified)))
           `(dirvish-media-info-property-key ((t :inherit geo-faded :foreground unspecified :family ,geo-font :weight medium :slant normal)))
           `(dirvish-vc-edited-state ((t :inherit nil :background unspecified :foreground ,yellow-warmer)))
           `(dirvish-vc-added-state ((t :inherit nil :background unspecified :foreground ,fg-dim)))
           `(dirvish-vc-removed-state ((t :inherit nil :background unspecified :foreground ,popout)))
           `(dirvish-vc-missing-state ((t :inherit nil :background unspecified :foreground ,popout)))
           `(dirvish-vc-conflict-state ((t :inherit nil :background unspecified :foreground ,popout)))
           `(dirvish-vc-needs-merge-face ((t :inherit nil :background unspecified :foreground ,popout)))
           `(dirvish-vc-locked-state ((t :inherit nil :background unspecified :foreground ,blue-cooler)))
           `(dirvish-vc-needs-update-state ((t :inherit nil :background unspecified :foreground ,blue-cooler)))
           `(dirvish-vc-unregistered-face ((t :inherit nil :background unspecified :foreground ,fg-dim)))
           ;; Flymake, Sideline, Eglot, Compilation, CSV, DevDocs, Bookmark, Dictionary
           `(flymake-error-fringe ((t :foreground ,popout :background unspecified)))
           `(flymake-warning-fringe ((t :foreground ,yellow-warmer :background unspecified)))
           `(flymake-note-fringe ((t :foreground ,cyan-cooler :background unspecified)))
           `(eglot-code-action-indicator-face ((t :foreground ,fg-dim :background unspecified :weight regular)))
           `(sideline-default ((t :inherit nil :family ,geo-italic-font :slant italic :foreground ,fg-dim :background unspecified)))
           `(sideline-backend ((t :inherit nil :family ,geo-italic-font :slant italic :foreground ,faded :background unspecified)))
           `(sideline-flymake-error ((t :inherit nil :family ,geo-italic-font :slant italic :foreground ,red-faint :background unspecified :weight regular)))
           `(sideline-flymake-warning ((t :inherit nil :family ,geo-italic-font :slant italic :foreground ,yellow-faint :background unspecified :weight regular)))
           `(sideline-flymake-note ((t :inherit nil :family ,geo-italic-font :slant italic :foreground ,cyan-faint :background unspecified :weight regular)))
           `(compilation-error ((t :family ,geo-font :foreground ,red-cooler :weight bold)))
           `(compilation-warning ((t :family ,geo-font :foreground ,yellow-warmer :weight bold)))
           `(compilation-info ((t :family ,geo-font :foreground ,green-cooler :weight semibold)))
           `(csv-separator-face ((t :foreground ,fg-dim)))
           `(devdocs-code-block ((t :inherit nil :family ,geo-font :background ,subtle :extend t)))
           `(bookmark-face ((t :inherit nil :foreground ,(geo-mix-colors salient bg-main 0.75) :background ,bg-main)))
           `(olivetti-fringe ((t :inherit nil :background unspecified)))
           `(dictionary-word-definition-face ((t :inherit nil :family ,geo-font :foreground ,fg-main)))
           `(dictionary-word-entry-face ((t :inherit geo-strong)))
           `(dictionary-reference-face ((t :inherit link)))
           `(dictionary-button-face ((t :inherit nil :family ,geo-font :foreground ,salient :weight semibold)))
           ;; Geoline (Polygon Progression Meow shapes pinned to Noto Sans Math / FreeSans)
           `(geoline-buffer-name ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold)))
           `(geoline-position ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight regular)))
           `(geoline-faded ((t :inherit nil :family ,geo-font :foreground ,fg-dim :weight regular)))
           `(geoline-faint ((t :inherit nil :family ,geo-font :foreground ,faded :weight regular)))
           `(geoline-italic-faded ((t :inherit nil :family ,geo-italic-font :foreground ,faded :weight regular :slant italic)))
           `(geoline-symbol-faded ((t :inherit nil :family "Noto Sans Math" :height 1.05 :foreground ,faded :weight regular :slant normal)))
           `(geoline-status-rw ((t :inherit nil :family ,geo-font :foreground ,strip-rw :background ,strip-rw)))
           `(geoline-status-inactive ((t :inherit nil :family ,geo-font :foreground ,strip-inact :background ,strip-inact)))
           `(geoline-status-mod ((t :inherit nil :family ,geo-font :foreground ,yellow-warmer :background unspecified)))
           `(geoline-status-ro ((t :inherit nil :family ,geo-font :foreground ,magenta-cooler :background unspecified)))
           `(geoline-status-narrow ((t :inherit nil :family ,geo-font :foreground ,cyan-cooler :weight semibold)))
           `(geoline-macro ((t :inherit nil :family ,geo-font :foreground ,red-cooler :weight bold)))
           `(geoline-iedit ((t :inherit nil :family ,geo-font :foreground ,magenta-cooler :weight semibold)))
           ;; Semantic Meow state colors: normal blue, insert green, motion silver,
           ;; keypad amber, beacon coral.  FreeSans `△' matches Noto Sans Math stroke.
           `(geoline-meow-normal ((t :inherit nil :family "Noto Sans Math" :height 1.05 :foreground ,blue-warmer :weight regular :slant normal)))
           `(geoline-meow-insert ((t :inherit nil :family "FreeSans" :height 1.05 :foreground ,green-cooler :weight regular :slant normal)))
           `(geoline-meow-motion ((t :inherit nil :family "Noto Sans Math" :height 1.05 :foreground ,fg-dim :weight regular :slant normal)))
           `(geoline-meow-keypad ((t :inherit nil :family "Noto Sans Math" :height 1.05 :foreground ,yellow-warmer :weight regular :slant normal)))
           `(geoline-meow-beacon ((t :inherit nil :family "Noto Sans Math" :height 1.05 :foreground ,red-cooler :weight regular :slant normal)))
           `(geoline-vc-branch ((t :inherit nil :family ,geo-italic-font :foreground ,blue-warmer :slant italic)))
           `(geoline-vc-edited ((t :inherit nil :family ,geo-font :foreground ,yellow-warmer :weight bold)))
           `(geoline-vc-conflict ((t :inherit nil :family ,geo-font :foreground ,magenta-warmer :weight bold)))
           `(geoline-diff-added ((t :inherit nil :family ,geo-font :foreground ,green-cooler :weight regular)))
           `(geoline-diff-deleted ((t :inherit nil :family ,geo-font :foreground ,red-faint :weight regular)))
           `(geoline-check-ok ((t :inherit nil :family ,geo-font :foreground ,green-cooler :weight regular)))
           `(geoline-check-error ((t :inherit nil :family ,geo-font :foreground ,red-faint :weight bold)))
           `(geoline-check-warning ((t :inherit nil :family ,geo-font :foreground ,yellow-warmer :weight bold)))
           `(geoline-check-note ((t :inherit nil :family ,geo-font :foreground ,green-cooler :weight bold)))
           ;; Org, Org Modern, Org Agenda, Outline, Markdown
           `(org-document-title ((t :inherit fixed-pitch :family ,geo-font :weight bold :height 1.5 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-1 ((t :inherit fixed-pitch :family ,geo-font :weight bold :height 1.2 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-2 ((t :inherit fixed-pitch :family ,geo-font :weight bold :height 1.15 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-3 ((t :inherit fixed-pitch :family ,geo-font :weight semibold :height 1.1 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-4 ((t :inherit fixed-pitch :family ,geo-font :weight semibold :height 1.05 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-5 ((t :inherit fixed-pitch :family ,geo-font :weight normal :height 1.0 :foreground ,fg-main :background unspecified :slant normal :overline nil :underline nil :box nil)))
           `(org-level-6 ((t :inherit org-level-5)))
           `(org-level-7 ((t :inherit org-level-5)))
           `(org-level-8 ((t :inherit org-level-5)))
           `(org-ellipsis ((t :inherit nil :foreground ,faded :underline nil)))
           `(org-block ((t :inherit fixed-pitch :family ,geo-font :background ,block-bg :extend t :box nil :overline nil :underline nil)))
           `(org-block-begin-line ((t :inherit nil :family ,geo-font :slant normal :weight semibold :background unspecified :foreground ,faded :height 0.85 :extend nil :box nil :overline nil :underline nil)))
           `(org-block-end-line ((t :inherit nil :family ,geo-font :background unspecified :foreground ,faded :height 0.85 :extend nil :box nil :overline nil :underline nil)))
           `(org-code ((t :inherit fixed-pitch :family ,geo-font :weight regular :foreground ,fg-alt)))
           `(org-verbatim ((t :inherit geo-popout :family ,geo-font)))
           `(org-table ((t :inherit fixed-pitch :family ,geo-font :weight regular :foreground ,fg-main)))
           `(org-formula ((t :inherit geo-faded :family ,geo-font)))
           `(org-checkbox ((t :inherit geo-faded :family ,geo-font :foreground unspecified :weight regular)))
           `(org-checkbox-statistics-todo ((t :inherit geo-faded :family ,geo-font)))
           `(org-checkbox-statistics-done ((t :inherit geo-faded :family ,geo-font)))
           `(org-meta-line ((t :inherit geo-faded :family ,geo-font)))
           `(org-document-info ((t :inherit geo-faded :family ,geo-font)))
           `(org-document-info-keyword ((t :inherit geo-faded :family ,geo-font)))
           `(org-special-keyword ((t :inherit geo-faded :family ,geo-font)))
           `(org-property-value ((t :inherit geo-faded :family ,geo-font)))
           `(org-drawer ((t :inherit geo-faded :family ,geo-font)))
           `(org-date ((t :inherit geo-faded :family ,geo-font)))
           `(org-tag ((t :inherit geo-popout :family ,geo-font)))
           `(org-link ((t :inherit geo-salient :underline t)))
           `(org-todo ((t :inherit geo-salient)))
           `(org-done ((t :inherit default)))
           `(org-warning ((t :inherit geo-popout)))
           `(org-headline-done ((t :inherit geo-faded)))
           `(org-archived ((t :inherit geo-faded)))
           `(org-footnote ((t :inherit geo-faded)))
           `(org-quote ((t :inherit geo-faded)))
           `(org-verse ((t :inherit geo-faded)))
           `(org-latex-and-related ((t :inherit geo-faded)))
           `(org-priority ((t :inherit geo-faded)))
           `(org-indent ((t :family ,geo-font)))
           `(org-hide ((t :family ,geo-font)))
           `(org-modern-symbol ((t :family ,geo-font)))
           `(org-modern-label ((t :family ,geo-font)))
           `(org-modern-horizontal-rule ((t :underline ,border :strike-through nil :extend t)))
           `(org-agenda-structure ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold :height 1.15)))
           `(org-super-agenda-header ((t :inherit nil :family ,geo-font :foreground ,fg-dim :background unspecified :weight semibold :height 0.86 :overline nil :underline nil)))
           `(org-agenda-date ((t :inherit nil :family ,geo-font :foreground ,fg-dim :weight semibold :underline nil)))
           `(org-agenda-date-today ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight bold :height 1.15 :underline nil :overline nil :box nil)))
           `(org-agenda-date-weekend ((t :inherit nil :family ,geo-font :foreground ,faded :weight semibold :underline nil)))
           `(org-agenda-current-time ((t :inherit nil :family ,geo-font :foreground ,yellow-warmer :weight semibold)))
           `(org-agenda-done ((t :inherit geo-faded :family ,geo-font :foreground unspecified :strike-through nil)))
           `(org-agenda-dimmed-todo-face ((t :inherit geo-faded :family ,geo-font :foreground unspecified)))
           `(org-scheduled ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight regular)))
           `(org-scheduled-today ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight regular)))
           `(org-scheduled-previously ((t :inherit nil :family ,geo-font :foreground ,yellow-faint)))
           `(org-upcoming-deadline ((t :inherit nil :family ,geo-font :foreground ,yellow-warmer)))
           `(org-imminent-deadline ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold)))
           `(outline-1 ((t :family ,geo-font)))
           `(outline-2 ((t :family ,geo-font)))
           `(outline-3 ((t :family ,geo-font)))
           `(outline-4 ((t :family ,geo-font)))
           `(outline-5 ((t :family ,geo-font)))
           `(outline-6 ((t :family ,geo-font)))
           `(outline-7 ((t :family ,geo-font)))
           `(outline-8 ((t :family ,geo-font)))
           `(markdown-header-face-1 ((t :family ,geo-font)))
           `(markdown-header-face-2 ((t :family ,geo-font)))
           `(markdown-header-face-3 ((t :family ,geo-font)))
           `(markdown-header-face-4 ((t :family ,geo-font)))
           `(markdown-header-face-5 ((t :family ,geo-font)))
           `(markdown-header-face-6 ((t :family ,geo-font)))
           ;; Elfeed, shr, shared card faces
           `(elfeed-search-date-face ((t :inherit geo-faded :family ,geo-font :foreground unspecified)))
           `(elfeed-search-title-face ((t :inherit geo-faded :family ,geo-font :foreground unspecified :weight regular)))
           `(elfeed-search-unread-title-face ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight semibold)))
           `(elfeed-search-feed-face ((t :inherit nil :family ,geo-font :foreground ,fg-alt :weight regular)))
           `(elfeed-search-tag-face ((t :inherit geo-faded :family ,geo-font :foreground unspecified :weight regular)))
           `(elfeed-search-filter-face ((t :inherit nil :family ,geo-font :foreground ,salient :weight semibold)))
           `(elfeed-show-title-face ((t :inherit nil :family ,geo-font :foreground ,fg-main :weight bold :height 1.38)))
           `(elfeed-show-author-face ((t :inherit nil :family ,geo-font :foreground ,fg-dim :weight regular)))
           `(elfeed-show-feed-face ((t :inherit nil :family ,geo-font :foreground ,cyan-faint :weight semibold)))
           `(elfeed-show-tag-face ((t :inherit nil :family ,geo-font :foreground ,green :weight regular)))
           `(elfeed-show-misc-face ((t :inherit geo-faded :family ,geo-font :foreground unspecified)))
           `(geo-card-row ((t :inherit nil :family ,geo-font :background unspecified :extend nil)))
           `(geo-card-header ((t :inherit nil :family ,geo-font :height 0.84 :weight semibold :foreground ,fg-dim :background unspecified :extend nil)))
           `(geo-card-sub-header ((t :inherit nil :family ,geo-font :height 0.80 :weight semibold :foreground ,faded :background unspecified :extend nil)))
           `(geo-card-key ((t :inherit nil :family ,geo-font :height 0.92 :foreground ,faded :background unspecified)))
           `(geo-card-val ((t :inherit nil :family ,geo-font :height 0.94 :foreground ,fg-main :background unspecified)))
           `(shr-h1 ((t :inherit nil :family ,geo-font :height 1.25 :weight bold :foreground ,fg-main)))
           `(shr-h2 ((t :inherit nil :family ,geo-font :height 1.14 :weight semibold :foreground ,fg-main)))
           `(shr-h3 ((t :inherit nil :family ,geo-font :height 1.05 :weight semibold :foreground ,fg-alt)))
           `(shr-link ((t :foreground ,salient :underline t)))))))))

(add-hook 'modus-themes-post-load-hook #'geo-apply-theme-faces)
(add-hook 'enable-theme-functions #'geo-apply-theme-faces 80)

(with-eval-after-load 'bookmark
  (when (display-graphic-p)
    (define-fringe-bitmap 'geo-bookmark-bar (make-vector 10 7) nil 3 'center)
    (setq bookmark-fringe-mark 'geo-bookmark-bar)))

(setq modus-themes-headings '((0 . (semibold 1.4)) (1 . (semibold 1.3)) (2 . (semibold 1.15)) (t . (semibold 1.0))))
(load-theme 'modus-vivendi-tinted t)
(geo-apply-theme-faces)

(defun geo-transparent-background (&rest _)
  "Let a terminal's own translucency show through in text frames."
  (dolist (frame (frame-list))
    (unless (or (display-graphic-p frame)
                (equal (terminal-name (frame-terminal frame)) "initial_terminal"))
      (dolist (face '(default line-number line-number-current-line
                      margin vertical-border))
        (when (facep face)
          (set-face-background face "unspecified-bg" frame))))))

(add-hook 'enable-theme-functions #'geo-transparent-background 90)
(add-hook 'after-make-frame-functions #'geo-transparent-background 90)
(add-hook 'server-after-make-frame-hook #'geo-transparent-background 90)

;;; Terminal & Child Frames

(xterm-mouse-mode 1)
(setq xterm-extra-capabilities '(modifyOtherKeys getSelection setSelection)
      mouse-wheel-scroll-amount '(3 ((shift) . 1))
      mouse-wheel-progressive-speed nil)

(require 'disp-table)
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(standard-display-unicode-special-glyphs)

(dolist (slot '(vertical-border box-vertical box-horizontal box-down-right
                box-down-left box-up-right box-up-left))
  (set-display-table-slot standard-display-table slot
                          (make-glyph-code (glyph-char (display-table-slot standard-display-table slot))
                                           'geo-tty-border)))
(set-display-table-slot standard-display-table 'truncation (make-glyph-code ?…))
(set-display-table-slot standard-display-table 'wrap (make-glyph-code ?↩))

(use-package kkp
  :demand t
  :config
  (global-kkp-mode 1))

(setq x-gtk-resize-child-frames 'resize-mode)

(defun geo-delete-focused-child-frame (hide &optional frame &rest args)
  "Call HIDE on FRAME with ARGS, keeping Wayland focus on the parent frame."
  (let* ((frame (or frame (selected-frame)))
         (parent (and (frame-live-p frame) (frame-parent frame)))
         (focused (and parent (or (eq frame (selected-frame))
                                  (eq (frame-focus-state frame) t)))))
    (if (and focused
             (not (memq frame (list (bound-and-true-p corfu--frame)
                                    (bound-and-true-p corfu-popupinfo--frame)))))
        (let ((selected (eq frame (selected-frame)))
              (global-hooks (default-value 'delete-frame-functions)))
          (save-current-buffer
            (unwind-protect
                (progn
                  (set-default 'delete-frame-functions nil)
                  (delete-frame frame))
              (set-default 'delete-frame-functions global-hooks))
            (when (and selected (frame-live-p parent))
              (select-frame parent))))
      (apply hide frame args)
      (when (and focused (frame-live-p parent))
        (select-frame-set-input-focus parent)))))
(advice-add 'make-frame-invisible :around #'geo-delete-focused-child-frame)

;;; Keyword Labels & Code Chrome

(defface geo-label
  '((t :height 0.85 :width condensed :weight semibold :slant normal))
  "Base face for keyword labels in non-graphical frames.")

(defface geo-label-todo
  '((t :inherit (geo-strong geo-label)))
  "Label for work still to do.")

(defface geo-label-next
  '((t :inherit (geo-strong geo-label)))
  "Label for work in progress.")

(defface geo-label-wait
  '((t :inherit (geo-faded geo-label)))
  "Label for work on hold.")

(defface geo-label-fix
  '((t :inherit (geo-strong geo-label)))
  "Label for something broken.")

(defface geo-label-hack
  '((t :inherit (geo-strong geo-label)))
  "Label for a workaround.")

(defface geo-label-note
  '((t :inherit (geo-faded geo-label)))
  "Label for a remark or finished work.")

(use-package hl-todo
  :hook (prog-mode . hl-todo-mode)
  :custom
  (hl-todo-keyword-faces
   '(("TODO" . geo-label-todo)
     ("NEXT" . geo-label-next)
     ("PROG" . geo-label-next)
     ("WIP" . geo-label-next)
     ("HOLD" . geo-label-wait)
     ("WAIT" . geo-label-wait)
     ("MAYBE" . geo-label-wait)
     ("TEMP" . geo-label-wait)
     ("FIXME" . geo-label-fix)
     ("BUG" . geo-label-fix)
     ("FAIL" . geo-label-fix)
     ("DEBUG" . geo-label-fix)
     ("DONT" . geo-label-fix)
     ("XXXX*" . geo-label-fix)
     ("HACK" . geo-label-hack)
     ("KLUDGE" . geo-label-hack)
     ("NOTE" . geo-label-note)
     ("OKAY" . geo-label-note)
     ("DONE" . geo-label-note))))

;; Subtle neutral AstroNvim-style current-line highlight (active window only),
;; suppressed in terminal, document, and visual tree buffers where it distracts.
(setq hl-line-sticky-flag nil)
(global-hl-line-mode 1)

(defun geo-disable-hl-line ()
  "Disable `hl-line-mode' in terminal, reader, and visual tree buffers."
  (setq-local global-hl-line-mode nil)
  (hl-line-mode -1))

(dolist (hook '(ghostel-mode-hook pdf-view-mode-hook nov-mode-hook
                vundo-mode-hook elfeed-search-mode-hook))
  (add-hook hook #'geo-disable-hl-line))

(defun geo-keyword-tag (keyword)
  "Return a filled monochrome pill for KEYWORD with hollowed-out text.
Active/urgent keywords use body text color; deferred/done keywords use faded."
  (let* ((entry (seq-find (lambda (entry)
                            (string-match-p (concat "\\`" (car entry) "\\'") keyword))
                          hl-todo-keyword-faces))
         (face (or (cdr entry) 'geo-label-note))
         (color (if (memq face '(geo-label-todo geo-label-next geo-label-fix geo-label-hack))
                    (geo-hex-color (face-foreground 'default nil t) 'fg-main)
                  (geo-faded-color))))
    (geo-svg-tag keyword color t)))

(defun geo-comment-keyword-tag (keyword)
  "Return the tag for comment KEYWORD, or nil outside a comment."
  (when (and (display-graphic-p)
             (save-match-data (save-excursion (nth 4 (syntax-ppss (match-beginning 1))))))
    (geo-keyword-tag keyword)))

(defun geo-svg-tags (tags)
  "Draw TAGS in this buffer with `svg-tag-mode'."
  (setq-local svg-tag-tags tags)
  (svg-tag-mode 1))

(use-package svg-tag-mode
  :commands svg-tag-mode
  :custom
  (svg-tag-action-at-point nil)
  :config
  (make-variable-buffer-local 'svg-tag--active-tags))

(add-hook 'prog-mode-hook
          (lambda ()
            (require 'hl-todo)
            (geo-svg-tags
             `((,(concat "\\_<\\(" (mapconcat #'car hl-todo-keyword-faces "\\|") "\\)\\_>")
                geo-comment-keyword-tag)))))

(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(set-display-table-slot standard-display-table 'selective-display
                        (vconcat (mapcar (lambda (char) (make-glyph-code char 'shadow))
                                         " …")))

(use-package rainbow-delimiters
  :hook (prog-mode . rainbow-delimiters-mode))

(use-package indent-bars
  :hook (prog-mode . indent-bars-mode)
  :custom
  (indent-bars-treesit-support t)
  (indent-bars-no-descend-string t)
  (indent-bars-display-on-blank-lines t)
  (indent-bars-no-stipple-char ?│)
  (indent-bars-width-frac 0.15)
  (indent-bars-color '(shadow :face-bg nil :blend 0.4))
  (indent-bars-highlight-current-depth '(:face font-lock-function-name-face :blend 0.45))
  :config
  (require 'indent-bars-ts))

;;; Popups, Pulsar, Ligatures & Scrolling

(defvar geo-popup-buffers
  '("\\`\\*compilation" "\\`\\*Help\\*" "\\`\\*helpful" "\\`\\*grep\\*" "\\`\\*xref\\*"
    "\\`\\*Occur\\*" "\\`\\*Flymake diagnostics" "\\`\\*eldoc" "\\`\\*Messages\\*"
    "\\`\\*Warnings\\*" "\\`\\*Backtrace\\*" "\\`\\*Compile-Log\\*" "\\`\\*Apropos\\*"
    "\\`\\*Async Shell Command\\*" "\\`\\*Shell Command Output\\*"
    "\\`\\*Embark \\(?:Export\\|Collect\\)" "\\`\\*vc-diff\\*" "\\`\\*Man "
    "\\`\\*Dictionary\\*")
  "Buffers shown in the bottom popup instead of a normal window.")

(defun geo-popup-buffer-p (buffer &optional _action)
  "Return non-nil when BUFFER belongs in the bottom popup."
  (let ((name (if (bufferp buffer) (buffer-name buffer) buffer)))
    (seq-some (lambda (regexp) (string-match-p regexp name)) geo-popup-buffers)))

(add-to-list 'display-buffer-alist
             '(geo-popup-buffer-p
               (display-buffer-reuse-window display-buffer-in-side-window)
               (side . bottom) (slot . 0) (window-height . 0.3)))

(setq display-buffer-base-action '((display-buffer-reuse-window display-buffer-same-window))
      switch-to-buffer-obey-display-actions t
      help-window-select t)

(defun geo-close-popups ()
  "Close the bottom popup; return non-nil when one was open."
  (interactive)
  (let ((popups (seq-filter (lambda (window) (eq (window-parameter window 'window-side) 'bottom))
                            (window-list nil 'never))))
    (mapc #'delete-window popups)
    popups))

(use-package pulsar
  :demand t
  :custom
  (pulsar-pulse t)
  (pulsar-delay 0.04)
  (pulsar-iterations 8)
  (pulsar-face 'geo-pulse)
  :config
  (dolist (command '(ace-window avy-goto-char-timer avy-goto-line avy-resume
                     windmove-left windmove-right windmove-up windmove-down
                     other-window geo-window-previous
                     better-jumper-jump-backward better-jumper-jump-forward
                     goto-last-change
                     xref-find-definitions xref-go-back consult-line
                     consult-imenu consult-ripgrep
                     geo-agenda-dashboard geo-project-goto-todos))
    (add-to-list 'pulsar-pulse-functions command))
  (pulsar-global-mode 1))

(use-package ligature
  :demand t
  :config
  (let ((lilex-stylistics
         `(("$" ,(rx (? ">")))
           ("¢" "")
           ("(" ,(rx (? "*")))
           (")" "")
           ("#" ,(rx (? (or "###" "##" "{" "[" "(" "?" "!" ":" "=" "_(" "_"))))))
        (code-ligatures
         `("<--" "<---" "<<-" "<-" "->" "-->" "--->" "->>" "-<" ">-" "-<<" ">>-"
           "<==" "<===" "<<=" "<=" "=>" "==>" "===>" "=>>" "=<" ">=" "=<<" ">>="
           "<=>" "<==>" "<->" "<-->" "==" "===" "!=" "!==" "=/=" "=!=" "::" ":::"
           ":=" "=:" ":>" "<:" "..." ".." "..<" ".=" "&&" "||" "|>" "<|" "<|>"
           "||>" "<||" "//" "///" "/*" "*/" "/**" "++" "+++" "--" "---" "<>" "</"
           "/>" "</>" "<<" ">>" "<<<" ">>>" "{{" "}}" "[|" "|]" ";;" "~~" "~>" "<~"
           "~-" "-~" "??" "?." "?:" "!!" "%%" "|-" "-|" "\\\\" "<!--"
           "www" "***" "**" "*)" "=~" "!~" "<$>"
           ("0" "x[0-9A-Fa-f]")
           ("_" ,(rx (or "_(" "_" "|_")))
           ("$" ,(rx (? ">")))
           ("¢" "")
           ("(" ,(rx (? "*")))
           (")" "")
           ("#" ,(rx (? (or "###" "##" "{" "[" "(" "?" "!" ":" "=" "_(" "_")))))))
    (ligature-set-ligatures 'prog-mode code-ligatures)
    (ligature-set-ligatures 'text-mode lilex-stylistics))
  (global-ligature-mode 1))

(setq scroll-margin 8
      scroll-conservatively 101
      scroll-preserve-screen-position t
      auto-window-vscroll nil
      fast-but-imprecise-scrolling t
      redisplay-skip-fontification-on-input t)

(defun geo-free-scroll ()
  "Let point reach every line of this buffer's window."
  (setq-local scroll-margin 0))

(dolist (hook '(ghostel-mode-hook minibuffer-setup-hook
                pdf-view-mode-hook nov-mode-hook sqlite-mode-hook))
  (add-hook hook #'geo-free-scroll))

(add-hook 'pdf-view-mode-hook (lambda () (setq-local line-spacing 0)))

(use-package ultra-scroll
  :demand t
  :config
  (ultra-scroll-mode 1))

(use-package pixel-scroll
  :demand t
  :custom
  (pixel-scroll-precision-interpolate-page t)
  (pixel-scroll-precision-interpolation-total-time 0.18)
  :bind (([remap scroll-up-command] . pixel-scroll-interpolate-down)
         ([remap scroll-down-command] . pixel-scroll-interpolate-up)))
