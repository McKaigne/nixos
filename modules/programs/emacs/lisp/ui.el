;;; ui.el -*- lexical-binding: t -*-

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

(defun geo-elfeed-search-line-spacing ()
  "Use calm card leading in Elfeed search buffers."
  (setq-local line-spacing 0.12))

(add-hook 'elfeed-search-mode-hook #'geo-elfeed-search-line-spacing)

(defun geo-dense-line-spacing ()
  "Use Lilex's natural leading (~1.36x em) in scannable lists, tables, and prompts."
  (setq-local line-spacing 0))

(dolist (hook '(dired-mode-hook csv-mode-hook geo-sheet-mode-hook
                sqlite-mode-hook minibuffer-setup-hook
                biblio-selection-mode-hook binder-sidebar-mode-hook))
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

(defun geo-codicon (name face &optional v-adjust)
  "Return Nerd Codicon NAME styled explicitly with FACE.
Works reliably even when `nerd-icons-color-icons' is nil (which otherwise
strips `:face' and lets underlying buffer faces bleed onto icons)."
  (if (and (display-graphic-p) (fboundp 'nerd-icons-codicon))
      (let* ((raw (nerd-icons-codicon name :v-adjust (or v-adjust 0.0)))
             (fam (or (plist-get (get-text-property 0 'face raw) :family)
                      "Symbols Nerd Font Mono")))
        (propertize (substring-no-properties raw)
                    'face (list :family fam :inherit face)
                    'display (get-text-property 0 'display raw)
                    'rear-nonsticky t))
    ""))

(defvar geo-nerd-icons-colors
  '((red . red) (lred . red-faint) (dred . red-warmer) (red-alt . red-cooler)
    (green . green) (lgreen . green-faint) (dgreen . green-cooler)
    (yellow . yellow) (lyellow . yellow-faint) (dyellow . yellow-warmer)
    (blue . blue) (lblue . blue-faint) (dblue . blue-cooler) (blue-alt . blue-warmer)
    (maroon . magenta-warmer) (lmaroon . magenta-faint) (dmaroon . red-cooler)
    (purple . magenta-cooler) (lpurple . magenta-faint) (dpurple . magenta-intense)
    (purple-alt . magenta-warmer)
    (orange . yellow-warmer) (lorange . yellow-faint) (dorange . red-warmer)
    (cyan . cyan) (lcyan . cyan-faint) (dcyan . cyan-cooler) (cyan-alt . cyan-warmer)
    (pink . magenta) (lpink . magenta-faint) (dpink . magenta-warmer)
    (silver . fg-dim) (lsilver . fg-main) (dsilver . border))
  "Each nerd-icons colour face, without its prefix, and its Modus colour.")

(defun geo-nerd-icons-faces (&rest _)
  "Paint nerd-icons' colour faces with the matching Modus colours."
  (when (fboundp 'modus-themes-get-color-value)
    (pcase-dolist (`(,name . ,color) geo-nerd-icons-colors)
      (when-let* ((face (intern-soft (format "nerd-icons-%s" name)))
                  ((facep face)))
        (set-face-attribute face nil :foreground (modus-themes-get-color-value color))))))

(add-hook 'enable-theme-functions #'geo-nerd-icons-faces 90)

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

(defface geo-agenda-rule
  '((t :inherit geo-faded))
  "Face for flush continuous horizontal dividers in GTD agenda buffers.")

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

(defface geo-card-meta
  '((t :inherit geo-faded))
  "Face for secondary card metadata.")

(defface geo-card-title
  '((t :inherit default :weight semibold))
  "Face for unread or primary card titles.")

(defface geo-card-title-read
  '((t :inherit geo-faded :weight regular))
  "Face for read or muted card titles.")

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

(defun geo-svg-cached (key draw)
  "Return the image for KEY in the window's font, calling DRAW to make it."
  (let ((key (list key (window-font-width) (window-font-height) line-spacing)))
    (or (gethash key geo-label-cache)
        (puthash key (funcall draw) geo-label-cache))))

(use-package svg-lib
  :commands svg-lib-tag)

(defun geo-svg-style (color filled)
  "Return `svg-lib' style elements for a tag in COLOR, FILLED or outlined."
  (let ((page (or (geo-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c")))
    (list :foreground (if filled page color) :background (if filled color page)
          :stroke (if filled 0 1) :radius 4 :padding 1 :margin 0 :height 0.9
          :font-family geo-font :font-weight 500
          :font-size (round (* (/ (face-attribute 'default :height nil t) 10.0)
                               (/ (float (window-font-height)) (frame-char-height)))))))

(defun geo-svg-metrics ()
  "Return font metrics plist for status pills in the current window."
  (let* ((ch (+ (window-font-height) (or line-spacing 0)))
         (pt (* (/ (face-attribute 'default :height nil t) 10.0)
                (/ (float (window-font-height)) (frame-char-height))))
         (info (font-info (format "%s-%.1f" geo-font pt)))
         (fsize (* (aref info 2) 0.80))
         (tcw (* (aref info 11) 0.88))
         (h (max 20 (round (* ch 1.0)))))
    (list :h h :fsize fsize :tcw tcw)))

(defun geo-svg-tag (label color &optional filled font-family &rest args)
  "Return an svg tag showing LABEL in COLOR, FILLED or hollow (transparent).
Optional FONT-FAMILY overrides `geo-font'.  ARGS are forwarded to `svg-lib-tag'."
  (let ((family (or font-family geo-font)))
    (geo-svg-cached
     (list 'tag label color filled family args)
     (lambda ()
       (if args
           (apply #'svg-lib-tag label nil (append args (geo-svg-style color filled)))
         (require 'svg)
         (require 'dom)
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
           (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)))))))

(defun geo-svg-split-tag (left right color &optional font-family)
  "Return a filled monochrome split pill with LEFT and RIGHT hollowed in bg."
  (let ((family (or font-family geo-font)))
    (geo-svg-cached
     (list 'split-tag left right color family)
     (lambda ()
       (require 'svg)
       (let* ((m (geo-svg-metrics))
              (h (plist-get m :h))
              (fsize (plist-get m :fsize))
              (tcw (plist-get m :tcw))
              (lw (max 22 (round (+ (* (length left) tcw) 12))))
              (rw (max 24 (round (+ (* (length right) tcw) 14))))
              (w (+ lw rw))
              (r 5.5)
              (page (or (geo-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
              (svg (svg-create (* w 2) (* h 2)
                               :viewBox (format "0 0 %d %d" w h))))
         (svg-rectangle svg 0 0 w h :fill color :rx r)
         (svg-line svg lw 2 lw (- h 2)
                   :stroke page :stroke-width 1.2 :stroke-opacity "0.55")
         (svg-text svg left
                   :font-family family :font-weight 700
                   :font-size (format "%.2f" fsize) :letter-spacing "0.04em"
                   :text-anchor "middle" :dominant-baseline "central"
                   :fill page :x (/ lw 2.0) :y (+ (/ h 2.0) 0.5))
         (svg-text svg right
                   :font-family family :font-weight 600
                   :font-size (format "%.2f" fsize) :letter-spacing "0.02em"
                   :text-anchor "middle" :dominant-baseline "central"
                   :fill page :x (+ lw (/ rw 2.0)) :y (+ (/ h 2.0) 0.5))
         (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic))))))

(defun geo-svg-dom (image)
  "Return the svg document of IMAGE."
  (with-temp-buffer
    (insert (plist-get (cdr image) :data))
    (car (xml-parse-region (point-min) (point-max)))))

(defun geo-svg-progress (text value color)
  "Return a filled monochrome pill with hollowed progress bar and TEXT."
  (geo-svg-cached
   (list 'progress text value color)
   (lambda ()
     (require 'svg)
     (let* ((m (geo-svg-metrics))
            (h (plist-get m :h))
            (fsize (plist-get m :fsize))
            (tcw (plist-get m :tcw))
            (bw 34)
            (tw (max 30 (round (+ (* (length text) tcw) 10))))
            (w (+ bw tw 4))
            (r 5.5)
            (bh 4.0)
            (by (/ (- h bh) 2.0))
            (track-w (- bw 8))
            (fill-w (max 2.5 (min track-w (* track-w (max 0.0 (min 1.0 value))))))
            (page (or (geo-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
            (svg (svg-create (* w 2) (* h 2) :viewBox (format "0 0 %d %d" w h))))
       (svg-rectangle svg 0 0 w h :fill color :rx r)
       (svg-rectangle svg 6 by track-w bh :fill page :fill-opacity "0.35" :rx 2)
       (svg-rectangle svg 6 by fill-w bh :fill page :fill-opacity "0.95" :rx 2)
       (svg-text svg text
                 :font-family geo-font :font-weight 700
                 :font-size (format "%.2f" fsize)
                 :text-anchor "middle" :dominant-baseline "central"
                 :fill page :x (+ bw (/ tw 2.0)) :y (+ (/ h 2.0) 0.5))
       (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)))))

(defun geo-svg-checkbox (state)
  "Return a minimal monochrome SVG checkbox image for STATE (`empty', `partial', `done')."
  (geo-svg-cached
   (list 'checkbox state)
   (lambda ()
     (require 'svg)
     (let* ((m (geo-svg-metrics))
            (h (plist-get m :h))
            (size 13.0)
            (w (max 18 (round (+ size 4))))
            (x (/ (- w size) 2.0))
            (y (/ (- h size) 2.0))
            (faded (or (geo-faded-color) "#86868e"))
            (page (or (geo-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
            (svg (svg-create (* w 2) (* h 2)
                             :viewBox (format "0 0 %d %d" w h))))
       (pcase state
         ('empty
          (svg-rectangle svg x y size size
                         :fill "none" :stroke faded :stroke-width 1.35 :rx 3))
         ('partial
          (svg-rectangle svg x y size size
                         :fill "none" :stroke faded :stroke-width 1.35 :rx 3)
          (svg-line svg (+ x 3.2) (/ h 2.0) (- (+ x size) 3.2) (/ h 2.0)
                    :stroke faded :stroke-width 1.5 :stroke-linecap "round"))
         ('done
          (svg-rectangle svg x y size size
                         :fill faded :rx 3)
          (svg-node svg 'path
                    :d (format "M %.2f %.2f L %.2f %.2f L %.2f %.2f"
                               (+ x 3.0) (+ y (* size 0.52))
                               (+ x (* size 0.43)) (+ y (* size 0.72))
                               (+ x (- size 2.8)) (+ y (* size 0.28)))
                    :fill "none" :stroke page :stroke-width 1.65
                    :stroke-linecap "round" :stroke-linejoin "round")))
       (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)))))

(defun geo-set-face (face &rest attributes)
  "Set ATTRIBUTES on FACE when it exists."
  (when (facep face)
    (apply #'set-face-attribute face nil attributes)))

(defun geo-reset-face (face role)
  "Clear FACE's own look and make it inherit ROLE, as NANO's `set-face' does."
  (geo-set-face face :foreground 'unspecified :background 'unspecified
                    :family 'unspecified :slant 'unspecified :weight 'unspecified
                    :height 'unspecified :underline 'unspecified :overline 'unspecified
                    :box 'unspecified :inherit role))

(defun geo-quiet-faces (&rest _)
  "Fade secondary text and keep highlights subtle."
  (let ((text (geo-hex-color (face-foreground 'default nil t) 'fg-main))
        (faded (geo-faded-color))
        (subtle (geo-shade 0.07))
        (strong (geo-shade 0.16))
        (salient (geo-hex-color (face-foreground 'link nil t) 'fg-link))
        (popout (geo-hex-color (face-foreground 'error nil t) 'err))
        (background (geo-hex-color (face-background 'default nil t) 'bg-main))
        (hl-bg (geo-shade 0.04))
        (hl-bg-inactive (geo-shade 0.02))
        (selection (and (fboundp 'modus-themes-get-color-value)
                        (modus-themes-get-color-value 'bg-completion)))
        (border (and (fboundp 'modus-themes-get-color-value)
                     (modus-themes-get-color-value 'border))))
    (when (and (stringp text) (stringp faded) (stringp subtle) (stringp salient))
      (clrhash geo-label-cache)
      (set-face-attribute 'geo-faded nil :inherit nil :foreground faded)
      (geo-set-face 'hl-line :inherit nil :background hl-bg :extend t)
      (geo-set-face 'highlight :inherit nil :background hl-bg :extend t)
      (geo-set-face 'vertico-current :inherit nil :background hl-bg :extend t)
      (geo-set-face 'consult-preview-line :inherit nil :background hl-bg :extend t)
      (geo-set-face 'vertico-group-title :inherit 'geo-faded :weight 'semibold :slant 'normal)
      (geo-set-face 'vertico-group-separator :inherit 'geo-faded :strike-through nil)
      (dolist (face '(orderless-match-face-0 orderless-match-face-1 orderless-match-face-2
                      orderless-match-face-3 completions-common-part))
        (geo-set-face face :inherit nil :background 'unspecified
                           :foreground salient :weight 'bold))
      (dolist (face (face-list))
        (when (and (string-prefix-p "marginalia-" (symbol-name face))
                   (not (eq face 'marginalia-key)))
          (set-face-attribute face nil :inherit 'geo-faded
                              :family geo-font :foreground 'unspecified
                              :background 'unspecified :weight 'normal :slant 'normal)))
      (geo-set-face 'marginalia-key :family geo-font :inherit nil :foreground text :weight 'semibold)
      (let ((bg-main (or (modus-themes-get-color-value 'bg-main) background))
            (bg-dim (or (modus-themes-get-color-value 'bg-dim) subtle))
            (bg-bar-active (geo-mix-colors
                            (or (modus-themes-get-color-value 'bg-dim) subtle)
                            (or (modus-themes-get-color-value 'bg-main) background)
                            0.60))
            (bg-bar-inactive (geo-mix-colors
                              (or (modus-themes-get-color-value 'bg-dim) subtle)
                              (or (modus-themes-get-color-value 'bg-main) background)
                              0.25))
            (bg-inactive (or (modus-themes-get-color-value 'bg-inactive) subtle))
            (fg-dim (or (modus-themes-get-color-value 'fg-dim) faded))
            (fg-alt (or (modus-themes-get-color-value 'fg-alt) text))
            (annot (or (modus-themes-get-color-value 'blue-warmer) salient))
            (blue-cooler (or (modus-themes-get-color-value 'blue-cooler) salient))
            (blue-warmer (or (modus-themes-get-color-value 'blue-warmer) salient))
            (green (or (modus-themes-get-color-value 'green) salient))
            (green-cooler (or (modus-themes-get-color-value 'green-cooler) salient))
            (green-warmer (or (modus-themes-get-color-value 'green-warmer) salient))
            (red (or (modus-themes-get-color-value 'red) popout))
            (red-cooler (or (modus-themes-get-color-value 'red-cooler) popout))
            (red-faint (or (modus-themes-get-color-value 'red-faint) popout))
            (yellow-faint (or (modus-themes-get-color-value 'yellow-faint) popout))
            (yellow-cooler (or (modus-themes-get-color-value 'yellow-cooler) popout))
            (yellow-warmer (or (modus-themes-get-color-value 'yellow-warmer) popout))
            (popup-hl (geo-mix-colors text
                                       (or (modus-themes-get-color-value 'bg-dim) subtle)
                                       0.06))
            (cyan-cooler (or (modus-themes-get-color-value 'cyan-cooler) salient))
            (cyan-faint (or (modus-themes-get-color-value 'cyan-faint) salient))
            (magenta-cooler (or (modus-themes-get-color-value 'magenta-cooler) salient))
            (magenta-warmer (or (modus-themes-get-color-value 'magenta-warmer) popout))
            (bg-lavender (or (modus-themes-get-color-value 'bg-lavender) selection))
            (bg-blue-intense (or (modus-themes-get-color-value 'bg-blue-intense) selection))
            (bg-blue-subtle (or (modus-themes-get-color-value 'bg-blue-subtle) selection))
            (bg-hover (or (modus-themes-get-color-value 'bg-hover) selection)))
        (geo-set-face 'fill-column-indicator :foreground bg-inactive :background 'unspecified)
        (geo-set-face 'corfu-default :family geo-font :slant 'normal
                       :background bg-dim :foreground text)
        (geo-set-face 'corfu-popupinfo :inherit 'corfu-default :family geo-font
                       :weight 'regular :slant 'normal :background bg-dim
                       :foreground text :height 1.0)
        (geo-set-face 'corfu-bar :background fg-dim)
        (geo-set-face 'corfu-annotations :inherit nil :family geo-font
                       :foreground fg-dim :slant 'normal)
        (geo-set-face 'eldoc-box-body :inherit nil :family geo-font
                       :weight 'regular :slant 'normal
                       :background bg-dim :foreground text)
        (geo-set-face 'eldoc-box-border :background border)
        (geo-set-face 'child-frame-border :background border)
        (geo-set-face 'geo-tty-border :foreground border)
        (geo-set-face 'which-key-key-face :family geo-font :inherit nil :foreground salient :weight 'bold)
        (geo-set-face 'which-key-separator-face :inherit 'geo-faded)
        (geo-set-face 'which-key-group-description-face :family geo-font :inherit 'geo-strong)
        (geo-set-face 'which-key-command-description-face :family geo-font :inherit nil :foreground text)
        (geo-set-face 'which-key-note-face :inherit 'geo-faded)
        (geo-set-face 'which-key-special-key-face :inherit 'geo-faded)
        (setq pdf-view-midnight-colors (cons text bg-main))
        (geo-set-face 'csv-separator-face :foreground fg-dim)
        (geo-set-face 'cursor :background text)
        (dolist (cursor-face '(meow-normal-cursor
                               meow-unknown-cursor
                               meow-insert-cursor
                               meow-beacon-cursor
                               meow-motion-cursor
                               meow-keypad-cursor))
          (geo-set-face cursor-face :background text))
        (geo-set-face 'secondary-selection :inherit nil :background bg-dim
                          :foreground 'unspecified :extend nil)
        (geo-set-face 'meow-beacon-fake-cursor :inherit nil :background magenta-cooler
                          :foreground bg-main :weight 'bold :extend nil)
        (geo-set-face 'meow-beacon-fake-selection :inherit nil :background bg-lavender
                          :foreground text :box (list :line-width '(-1 . -1) :color magenta-cooler))
        (dolist (face '(meow-position-highlight-number
                        meow-position-highlight-number-1
                        meow-position-highlight-reverse-number-1))
          (geo-set-face face :inherit nil :family geo-font
                            :background 'unspecified :box nil :height 'unspecified
                            :foreground fg-dim :weight 'regular))
        (dolist (face '(meow-position-highlight-number-2
                        meow-position-highlight-reverse-number-2
                        meow-position-highlight-number-3
                        meow-position-highlight-reverse-number-3))
          (geo-set-face face :inherit nil :family geo-font
                            :background 'unspecified :box nil :height 'unspecified
                            :foreground faded :weight 'regular))
        (geo-set-face 'meow-region-cursor-1 :inherit nil :background bg-blue-intense
                          :foreground text)
        (geo-set-face 'meow-region-cursor-2 :inherit nil :background selection
                          :foreground text)
        (geo-set-face 'meow-region-cursor-3 :inherit nil :background bg-blue-subtle
                          :foreground text)
        (geo-set-face 'meow-search-highlight :inherit nil :background bg-hover
                          :foreground 'unspecified :weight 'unspecified)
        (geo-set-face 'meow-search-indicator :inherit nil :family geo-font
                          :foreground fg-dim :weight 'regular)
        (geo-set-face 'meow-cheatsheet-highlight :inherit 'meow-cheatsheet-command
                          :foreground blue-cooler :weight 'bold)
        (geo-set-face 'meow-keypad-cannot-display :inherit 'geo-faded
                          :foreground 'unspecified)
        (geo-set-face 'avy-background-face :inherit nil :foreground faded :background 'unspecified)
        (geo-set-face 'avy-lead-face :inherit nil :family geo-font
                          :background 'unspecified :box nil :foreground salient :weight 'bold)
        (geo-set-face 'avy-lead-face-0 :inherit nil :family geo-font
                          :background 'unspecified :box nil :foreground magenta-cooler :weight 'bold)
        (geo-set-face 'avy-lead-face-1 :inherit nil :family geo-font
                          :background 'unspecified :box nil :foreground fg-dim :weight 'regular)
        (geo-set-face 'avy-lead-face-2 :inherit nil :family geo-font
                          :background 'unspecified :box nil :foreground salient :weight 'bold)
        (geo-set-face 'avy-goto-char-timer-face :inherit nil :background bg-hover
                          :foreground 'unspecified :weight 'unspecified)
        (geo-set-face 'aw-background-face :inherit nil :foreground faded :background 'unspecified)
        (geo-set-face 'aw-leading-char-face :inherit nil :family geo-font
                          :background 'unspecified :box nil :foreground salient
                          :weight 'bold :height 1.8)
        (geo-set-face 'iedit-occurrence :inherit nil :background bg-lavender
                          :foreground text :box (list :line-width '(-1 . -1) :color magenta-cooler))
        (geo-set-face 'iedit-read-only-occurrence :inherit nil :background bg-dim
                          :foreground fg-dim :box (list :line-width '(-1 . -1) :color border))
        (geo-set-face 'wgrep-face :inherit nil :background bg-blue-subtle :foreground text)
        (geo-set-face 'wgrep-file-face :inherit nil :background bg-dim :foreground blue-cooler)
        (geo-set-face 'wgrep-done-face :inherit nil
                          :foreground (or (face-foreground 'success nil t) cyan-cooler)
                          :background 'unspecified)
        (geo-set-face 'wgrep-delete-face :inherit nil
                          :foreground (or (face-foreground 'error nil t) magenta-warmer)
                          :strike-through t :background 'unspecified)
        (geo-set-face 'wgrep-reject-face :inherit nil
                          :foreground (or (face-foreground 'error nil t) magenta-warmer)
                          :weight 'bold :background 'unspecified)
        (geo-set-face 'dired-header :inherit nil :family geo-font
                       :foreground text :weight 'semibold)
        (geo-set-face 'dirvish-hl-line :inherit nil :background hl-bg :extend t)
        (geo-set-face 'dirvish-hl-line-inactive :inherit nil :background hl-bg-inactive :extend t)
        (geo-set-face 'geo-dirvish-guide-bar :inherit nil :background (geo-shade 0.30))
        (dolist (face '(dirvish-file-size dirvish-file-time))
          (geo-set-face face :inherit 'geo-faded :foreground 'unspecified
                         :family geo-font))
        (dolist (face '(dirvish-subtree-state
                        dirvish-subtree-guide dirvish-collapse-dir-face
                        dirvish-collapse-empty-dir-face dirvish-inactive))
          (geo-set-face face :inherit 'geo-faded :foreground 'unspecified))
        (geo-set-face 'dirvish-free-space :inherit 'geo-salient :foreground 'unspecified)
        (geo-set-face 'dirvish-media-info-heading :inherit 'geo-strong :foreground 'unspecified)
        (geo-set-face 'dirvish-vc-edited-state :inherit nil :background 'unspecified
                       :foreground (or (face-foreground 'warning nil t) yellow-warmer))
        (geo-set-face 'dirvish-vc-added-state :inherit nil :background 'unspecified
                       :foreground (or (face-foreground 'success nil t) fg-dim))
        (dolist (face '(dirvish-vc-removed-state dirvish-vc-missing-state
                        dirvish-vc-conflict-state dirvish-vc-needs-merge-face))
          (geo-set-face face :inherit nil :background 'unspecified
                         :foreground (or (face-foreground 'error nil t) popout)))
        (dolist (face '(dirvish-vc-locked-state dirvish-vc-needs-update-state))
          (geo-set-face face :inherit nil :background 'unspecified :foreground blue-cooler))
        (geo-set-face 'dirvish-vc-unregistered-face :inherit nil :background 'unspecified
                       :foreground fg-dim)
        (geo-set-face 'dirvish-media-info-property-key
                          :inherit 'geo-faded :foreground 'unspecified
                          :family geo-font :weight 'medium :slant 'normal)
        (face-spec-set 'flymake-error-fringe `((t :foreground ,popout :background unspecified))
                       'face-override-spec)
        (face-spec-set 'flymake-warning-fringe `((t :foreground ,yellow-warmer :background unspecified))
                       'face-override-spec)
        (face-spec-set 'flymake-note-fringe `((t :foreground ,cyan-cooler :background unspecified))
                       'face-override-spec)
        (face-spec-set 'eglot-code-action-indicator-face
                       `((t :foreground ,fg-dim :background unspecified :weight regular))
                       'face-override-spec)
        (dolist (face '(mode-line mode-line-active header-line))
          (face-spec-set face
                         `((t :inherit nil :family ,geo-font :height 0.96
                              :background ,bg-bar-active :foreground ,text
                              :box nil :overline nil :underline nil))
                         'face-override-spec))
        (dolist (face '(mode-line-inactive header-line-inactive))
          (face-spec-set face
                         `((t :inherit nil :family ,geo-font :height 0.96
                              :background ,bg-bar-inactive :foreground ,faded
                              :box nil :overline nil :underline nil))
                         'face-override-spec))
        ;; Inline `sideline-flymake' diagnostics: quiet italic end-of-line text.
        (geo-set-face 'sideline-default :inherit nil :family geo-italic-font
                       :slant 'italic :foreground fg-dim :background 'unspecified)
        (geo-set-face 'sideline-backend :inherit nil :family geo-italic-font
                       :slant 'italic :foreground faded :background 'unspecified)
        (geo-set-face 'sideline-flymake-error :inherit nil :family geo-italic-font
                       :slant 'italic :foreground red-faint :background 'unspecified
                       :weight 'regular)
        (geo-set-face 'sideline-flymake-warning :inherit nil :family geo-italic-font
                       :slant 'italic :foreground yellow-faint :background 'unspecified
                       :weight 'regular)
        (geo-set-face 'sideline-flymake-note :inherit nil :family geo-italic-font
                       :slant 'italic :foreground cyan-faint :background 'unspecified
                       :weight 'regular)
        (geo-set-face 'geoline-buffer-name :inherit nil :family geo-font
                       :foreground text :weight 'semibold)
        (geo-set-face 'geoline-position :inherit nil :family geo-font
                       :foreground text :weight 'regular)
        (geo-set-face 'geoline-faded :inherit nil :family geo-font
                       :foreground fg-dim :weight 'regular)
        (geo-set-face 'geoline-faint :inherit nil :family geo-font
                       :foreground faded :weight 'regular)
        (geo-set-face 'geoline-italic-faded :inherit nil :family geo-italic-font
                       :foreground faded :weight 'regular :slant 'italic)
        ;; Pin Polygon Progression Meow mode shapes (`○' normal, `◇' motion,
        ;; `⬠' keypad, `⬡' beacon) to Regular Noto Sans Math at 1.05x, and
        ;; `△' insert to Regular FreeSans at 1.05x (`Noto Sans Math' `△' has a
        ;; heavier 72 UPM stroke whereas `FreeSans' matches the ~51 UPM stroke
        ;; weight and cap-height of the rest).  Render all other `geoline'
        ;; text, status, VC, and check elements in Lilex.
        (geo-set-face 'geoline-symbol-faded :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground faded :weight 'regular :slant 'normal)
        ;; Keep `mod' warm amber (never error-red) and `ro' soft amethyst so the
        ;; 2px hairline matches the calm `rw' register instead of reading like an
        ;; error or neon alert.
        (let ((strip-rw (geo-mix-colors border bg-bar-active 0.45))
              (strip-inact (geo-mix-colors border bg-bar-inactive 0.22)))
          (geo-set-face 'geoline-status-rw :inherit nil :family geo-font
                         :foreground strip-rw :background strip-rw)
          (geo-set-face 'geoline-status-inactive :inherit nil :family geo-font
                         :foreground strip-inact :background strip-inact))
        (geo-set-face 'geoline-status-mod :inherit nil :family geo-font
                       :foreground yellow-warmer :background 'unspecified)
        (geo-set-face 'geoline-status-ro :inherit nil :family geo-font
                       :foreground magenta-cooler :background 'unspecified)
        (geo-set-face 'geoline-status-narrow :inherit nil :family geo-font
                       :foreground cyan-cooler :weight 'semibold)
        (geo-set-face 'geoline-macro :inherit nil :family geo-font
                       :foreground red-cooler :weight 'bold)
        (geo-set-face 'geoline-iedit :inherit nil :family geo-font
                       :foreground magenta-cooler :weight 'semibold)
        ;; Semantic Meow state colors: `normal' blue (calm resting), `insert'
        ;; green (active writing), `motion' silver (read-only browse), `keypad'
        ;; amber (leader chord), `beacon' coral (high-alert multi-cursor/macro).
        (geo-set-face 'geoline-meow-normal :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground blue-warmer :weight 'regular :slant 'normal)
        (geo-set-face 'geoline-meow-insert :inherit nil :family "FreeSans" :height 1.05
                       :foreground green-cooler :weight 'regular :slant 'normal)
        (geo-set-face 'geoline-meow-motion :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground fg-dim :weight 'regular :slant 'normal)
        (geo-set-face 'geoline-meow-keypad :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground yellow-warmer :weight 'regular :slant 'normal)
        (geo-set-face 'geoline-meow-beacon :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground red-cooler :weight 'regular :slant 'normal)
        (geo-set-face 'geoline-vc-branch :inherit nil :family geo-italic-font
                       :foreground blue-warmer :slant 'italic)
        (geo-set-face 'geoline-vc-edited :inherit nil :family geo-font
                       :foreground yellow-warmer :weight 'bold)
        (geo-set-face 'geoline-vc-conflict :inherit nil :family geo-font
                       :foreground magenta-warmer :weight 'bold)
        (geo-set-face 'geoline-diff-added :inherit nil :family geo-font
                       :foreground green-cooler :weight 'regular)
        (geo-set-face 'geoline-diff-deleted :inherit nil :family geo-font
                       :foreground red-faint :weight 'regular)
        (geo-set-face 'geoline-check-ok :inherit nil :family geo-font
                       :foreground green-cooler :weight 'regular)
        (geo-set-face 'geoline-check-error :inherit nil :family geo-font
                       :foreground red-faint :weight 'bold)
        (geo-set-face 'geoline-check-warning :inherit nil :family geo-font
                       :foreground yellow-warmer :weight 'bold)
        (geo-set-face 'geoline-check-note :inherit nil :family geo-font
                       :foreground green-cooler :weight 'bold)
        (geo-set-face 'compilation-error :family geo-font :foreground red-cooler :weight 'bold)
        (geo-set-face 'compilation-warning :family geo-font :foreground yellow-warmer :weight 'bold)
        (geo-set-face 'compilation-info :family geo-font :foreground green-cooler :weight 'semibold)
        (geo-set-face 'embrace-help-key-face :inherit nil :family geo-font
                       :foreground salient :weight 'bold)
        (geo-set-face 'embrace-help-separator-face :inherit nil :family geo-font
                       :foreground faded)
        (geo-set-face 'embrace-help-pair-face :inherit nil :family geo-font
                       :foreground text :background hl-bg :weight 'semibold)
        (geo-set-face 'embrace-help-mark-func-face :inherit nil :family geo-font
                       :foreground fg-dim)
        (geo-set-face 'corfu-current :inherit nil :family geo-font :slant 'normal
                       :background popup-hl :foreground text :weight 'bold)
        ;; Org Agenda & Super Agenda
        (geo-set-face 'org-agenda-structure :inherit nil :family geo-font
                       :foreground text :weight 'semibold :height 1.15)
        (geo-set-face 'org-super-agenda-header :inherit nil :family geo-font
                       :foreground fg-dim :background 'unspecified
                       :weight 'semibold :height 0.86
                       :overline nil :underline nil)
        (geo-set-face 'org-agenda-date :inherit nil :family geo-font
                       :foreground fg-dim :weight 'semibold :underline nil)
        (geo-set-face 'org-agenda-date-today :inherit nil :family geo-font
                       :foreground text :weight 'bold :height 1.15
                       :underline nil :overline nil :box nil)
        (geo-set-face 'org-agenda-date-weekend :inherit nil :family geo-font
                       :foreground faded :weight 'semibold :underline nil)
        (geo-set-face 'org-agenda-current-time :inherit nil :family geo-font
                       :foreground yellow-warmer :weight 'semibold)
        (geo-set-face 'org-agenda-done :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified :strike-through nil)
        (geo-set-face 'org-agenda-dimmed-todo-face :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified)
        (geo-set-face 'org-scheduled :inherit nil :family geo-font
                       :foreground text :weight 'regular)
        (geo-set-face 'org-scheduled-today :inherit nil :family geo-font
                       :foreground text :weight 'regular)
        (geo-set-face 'org-scheduled-previously :inherit nil :family geo-font
                       :foreground yellow-faint)
        (geo-set-face 'org-upcoming-deadline :inherit nil :family geo-font
                       :foreground yellow-warmer)
        (geo-set-face 'org-imminent-deadline :inherit nil :family geo-font
                       :foreground text :weight 'semibold)
        ;; Elfeed & shr
        (geo-set-face 'elfeed-search-date-face :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified)
        (geo-set-face 'elfeed-search-title-face :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified :weight 'regular)
        (geo-set-face 'elfeed-search-unread-title-face :inherit nil :family geo-font
                       :foreground text :weight 'semibold)
        (geo-set-face 'elfeed-search-feed-face :inherit nil :family geo-font
                       :foreground fg-alt :weight 'regular)
        (geo-set-face 'elfeed-search-tag-face :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified :weight 'regular)
        (geo-set-face 'elfeed-search-filter-face :inherit nil :family geo-font
                       :foreground salient :weight 'semibold)
        (geo-set-face 'elfeed-show-title-face :inherit nil :family geo-font
                       :foreground text :weight 'bold :height 1.38)
        (geo-set-face 'elfeed-show-author-face :inherit nil :family geo-font
                       :foreground fg-dim :weight 'regular)
        (geo-set-face 'elfeed-show-feed-face :inherit nil :family geo-font
                       :foreground cyan-faint :weight 'semibold)
        (geo-set-face 'elfeed-show-tag-face :inherit nil :family geo-font
                       :foreground green :weight 'regular)
        (geo-set-face 'elfeed-show-misc-face :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified)
        ;; Shared Obsidian-style card faces (`geo-card-*') — transparent on `bg-main'
        (geo-set-face 'geo-card-row :inherit nil :family geo-font
                       :background 'unspecified :extend nil)
        (geo-set-face 'geo-card-header :inherit nil :family geo-font
                       :height 0.84 :weight 'semibold
                       :foreground fg-dim
                       :background 'unspecified :extend nil)
        (geo-set-face 'geo-card-sub-header :inherit nil :family geo-font
                       :height 0.80 :weight 'semibold
                       :foreground faded
                       :background 'unspecified :extend nil)
        (geo-set-face 'dired-directory :inherit nil :foreground text :weight 'semibold)
        (geo-set-face 'nerd-icons-dired-dir-face :inherit nil :foreground text :weight 'semibold)
        (geo-set-face 'geo-card-key :inherit nil :family geo-font
                       :height 0.92 :foreground faded :background 'unspecified)
        (geo-set-face 'geo-card-val :inherit nil :family geo-font
                       :height 0.94 :foreground text :background 'unspecified)
        (geo-set-face 'geo-card-meta :inherit nil :family geo-font
                       :height 0.90 :foreground fg-dim :background 'unspecified)
        (geo-set-face 'geo-card-title :inherit nil :family geo-font
                       :weight 'semibold :foreground text :background 'unspecified)
        (geo-set-face 'geo-card-title-read :inherit nil :family geo-font
                       :weight 'regular :foreground faded :background 'unspecified)
        (geo-set-face 'shr-h1 :inherit nil :family geo-font
                       :height 1.25 :weight 'bold :foreground text)
        (geo-set-face 'shr-h2 :inherit nil :family geo-font
                       :height 1.14 :weight 'semibold :foreground text)
        (geo-set-face 'shr-h3 :inherit nil :family geo-font
                       :height 1.05 :weight 'semibold :foreground fg-alt)
        (geo-set-face 'shr-link :foreground salient :underline t)
        ;; Research, transclusion, and Olivetti
        (geo-set-face 'citar :inherit 'geo-faded :family geo-font
                       :foreground 'unspecified)
        (geo-set-face 'citar-highlight :inherit nil :family geo-font
                       :foreground salient :weight 'semibold)
        (geo-set-face 'org-cite :inherit nil :family geo-font :foreground cyan-faint)
        (geo-set-face 'org-cite-key :inherit nil :family geo-font
                       :foreground salient :underline nil)
        (geo-set-face 'org-transclusion-fringe :inherit nil
                       :foreground salient :background bg-main)
        (geo-set-face 'org-transclusion-source-fringe :inherit nil
                       :foreground green :background bg-main)
        (geo-set-face 'bookmark-face :inherit nil
                       :foreground (geo-mix-colors salient bg-main 0.75)
                       :background bg-main)
        (geo-set-face 'org-transclusion :inherit nil :background 'unspecified :extend t)
        (geo-set-face 'org-transclusion-source :inherit nil :background 'unspecified :extend t)
        (geo-set-face 'org-checkbox :inherit 'geo-faded :foreground 'unspecified
                       :weight 'regular)
        (geo-set-face 'geo-agenda-rule :inherit nil
                       :underline (list :color (geo-mix-colors border bg-main 0.45) :position t)
                       :extend t :height 0.4)
        (geo-set-face 'olivetti-fringe :inherit nil :background 'unspecified)
        ;; Writing suite: Binder, Focus, Org-remark, WordNet, Dictionary, Prose
        (geo-set-face 'binder-sidebar-missing :foreground red-faint :background 'unspecified)
        (geo-set-face 'binder-sidebar-highlight :inherit nil :background hl-bg :extend t)
        (geo-set-face 'binder-sidebar-tags :inherit 'geo-faded :foreground 'unspecified)
        (geo-set-face 'binder-sidebar-marked :foreground yellow-warmer)
        (geo-set-face 'focus-unfocused :foreground (geo-mix-colors faded bg-main 0.55))
        (geo-set-face 'org-remark-highlighter
                      :inherit nil :foreground 'unspecified
                      :background (geo-mix-colors yellow-warmer bg-main 0.16)
                      :underline (list :color (geo-mix-colors yellow-cooler bg-main 0.65)
                                       :position t))
        (geo-set-face 'geo-prose-dialogue
                      :inherit nil :foreground fg-alt :background 'unspecified :underline nil)
        (geo-set-face 'geo-prose-passive
                      :inherit nil :foreground 'unspecified :background 'unspecified
                      :underline (list :color yellow-cooler :position t))
        (geo-set-face 'geo-prose-filler
                      :inherit nil :foreground 'unspecified :background 'unspecified
                      :underline (list :color (geo-mix-colors fg-dim bg-main 0.70)
                                       :position t))
        (geo-set-face 'geo-prose-illusion
                      :inherit nil :foreground 'unspecified
                      :background (geo-mix-colors red bg-main 0.16)
                      :underline (list :color red-faint :position t))
        (geo-set-face 'geo-prose-confused
                      :inherit nil :foreground 'unspecified
                      :background (geo-mix-colors red bg-main 0.16)
                      :underline (list :color red-faint :position t))
        (geo-set-face 'geo-prose-cliche
                      :inherit nil :foreground 'unspecified :background 'unspecified
                      :underline (list :color (geo-mix-colors magenta-cooler bg-main 0.72)
                                       :position t))
        (geo-set-face 'geo-prose-repetition
                      :inherit nil :foreground 'unspecified
                      :background (geo-mix-colors bg-lavender bg-main 0.55)
                      :underline nil)
        (geo-set-face 'wordnut-title-face :inherit nil :family geo-font
                      :foreground text :weight 'bold)
        (geo-set-face 'dictionary-word-definition-face :inherit nil :family geo-font
                      :foreground text)
        (geo-set-face 'dictionary-button-face :inherit nil :family geo-font
                      :foreground salient))
      (geo-set-face 'corfu-border :background border)
      (geo-set-face 'completion-preview :inherit 'geo-faded :foreground 'unspecified)
      (geo-set-face 'completion-preview-common :inherit 'geo-faded
                         :foreground 'unspecified :underline nil)
      (geo-set-face 'completion-preview-exact :inherit 'geo-faded
                         :foreground 'unspecified :underline t)
      (geo-set-face 'corfu-deprecated :inherit 'geo-faded :foreground 'unspecified
                         :strike-through t)
      (set-face-attribute 'geo-salient nil :inherit nil :foreground salient)
      (set-face-attribute 'geo-popout nil :inherit nil :foreground popout)
      (set-face-attribute 'geo-strong nil :inherit nil :family geo-bold-font
                          :foreground text :weight 'semibold)
      (set-face-attribute 'geo-subtle nil :inherit nil :background subtle)
      (geo-reset-face 'bold 'geo-strong)
      (geo-set-face 'bold :family geo-bold-font :weight 'bold)
      (geo-reset-face 'bold-italic 'geo-strong)
      (geo-set-face 'bold-italic :family geo-bold-italic-font :weight 'bold :slant 'italic)
      (geo-reset-face 'italic 'geo-faded)
      (geo-set-face 'italic :family geo-italic-font :weight 'regular :slant 'italic)
      (dolist (face '(font-lock-comment-face font-lock-comment-delimiter-face))
        (geo-set-face face :family geo-italic-font :weight 'regular :slant 'italic))
      (dolist (face '(font-lock-doc-face font-lock-doc-markup-face))
        (geo-set-face face :family geo-italic-font :weight 'regular :slant 'italic))
      (dolist (face '(org-document-title
                      org-level-1 org-level-2 org-level-3 org-level-4
                      org-level-5 org-level-6 org-level-7 org-level-8
                      org-modern-symbol org-modern-label))
        (geo-set-face face :family geo-font))
      (geo-set-face 'org-modern-horizontal-rule :underline border :strike-through nil :extend t)
      (geo-set-face 'devdocs-code-block :inherit nil :family geo-font
                     :background subtle :extend t)
      (dolist (face '(outline-1 outline-2 outline-3 outline-4
                      outline-5 outline-6 outline-7 outline-8
                      markdown-header-face-1 markdown-header-face-2
                      markdown-header-face-3 markdown-header-face-4
                      markdown-header-face-5 markdown-header-face-6))
        (geo-set-face face :family geo-font))
      (dolist (face (face-list))
        (when (eq (face-attribute face :family nil) 'unspecified)
          (let* ((slant (face-attribute face :slant nil))
                 (weight (face-attribute face :weight nil))
                 (italic-p (memq slant '(italic oblique)))
                 (bold-p (memq weight '(bold semibold extrabold))))
            (cond
             ((and italic-p bold-p)
              (set-face-attribute face nil :family geo-bold-italic-font))
             (italic-p
              (set-face-attribute face nil :family geo-italic-font))
             (bold-p
              (set-face-attribute face nil :family geo-bold-font))))))
      (set-face-attribute 'geo-pulse nil :background strong :extend t)
      ;; Override `spacious-padding's `:background "black"' on `line-number'
      ;; and `margin' so TTY frames never paint a solid black left gutter
      ;; over Foot's translucent frosted glass.
      (face-spec-set 'line-number
                     `((t :inherit default :family ,geo-font
                          :foreground ,(or (modus-themes-get-color-value 'fg-dim) faded)
                          :background unspecified))
                     'face-override-spec)
      (face-spec-set 'line-number-current-line
                     `((t :inherit line-number :family ,geo-font
                          :foreground ,text :background unspecified
                          :weight bold))
                     'face-override-spec)
      (face-spec-set 'margin
                     '((t :inherit default :background unspecified))
                     'face-override-spec)
      (geo-set-face 'minibuffer-prompt :inherit 'geo-faded :foreground 'unspecified
                         :weight 'normal))))

(add-hook 'after-init-hook
          (lambda ()
            (dolist (feature '(org org-modern org-agenda org-super-agenda oc bookmark
                               markdown-mode nov elfeed shr olivetti
                               citar org-transclusion org-noter biblio
                               dirvish dirvish-widgets dirvish-vc dirvish-fd dirvish-subtree
                               corfu corfu-popupinfo marginalia consult which-key eldoc-box
                               hl-line csv-mode avy ace-window iedit iedit-lib wgrep
                               flymake sideline sideline-flymake eglot geoline embrace
                               sly web-mode agent-shell devdocs
                               binder focus org-remark wordnut dictionary prose novel))
              (with-eval-after-load feature
                (geo-quiet-faces)))))

(with-eval-after-load 'bookmark
  (when (display-graphic-p)
    (define-fringe-bitmap 'geo-bookmark-bar (make-vector 10 7) nil 3 'center)
    (setq bookmark-fringe-mark 'geo-bookmark-bar)))

(add-hook 'enable-theme-functions #'geo-quiet-faces 90)
(defun geo-theme-faces ()
  "Derive faces again in a frame that can resolve the theme's colors.
That is a graphical frame when there is one.  A terminal frame shows the
terminal's own background, so it gets the theme's for the derivation."
  (if-let* ((frame (seq-find #'display-graphic-p (frame-list))))
      (with-selected-frame frame
        (run-hook-with-args 'enable-theme-functions (car custom-enabled-themes)))
    (set-face-background 'default (modus-themes-get-color-value 'bg-main) (selected-frame))
    (run-hook-with-args 'enable-theme-functions (car custom-enabled-themes))
    (geo-transparent-background)))

(add-hook 'server-after-make-frame-hook #'geo-theme-faces)
(add-hook 'after-init-hook #'geo-quiet-faces 90)
(add-hook 'tty-setup-hook #'geo-theme-faces)
(add-hook 'after-make-frame-functions
          (lambda (frame)
            (unless (display-graphic-p frame)
              (with-selected-frame frame
                (geo-theme-faces)))))

(setq modus-themes-headings '((0 . (semibold 1.4)) (1 . (semibold 1.3)) (2 . (semibold 1.15)) (t . (semibold 1.0))))
(load-theme 'modus-vivendi-tinted t)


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

(xterm-mouse-mode 1)
(setq xterm-extra-capabilities '(modifyOtherKeys getSelection setSelection)
      mouse-wheel-scroll-amount '(3 ((shift) . 1))
      mouse-wheel-progressive-speed nil)

(require 'disp-table)
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(standard-display-unicode-special-glyphs)

(defface geo-tty-border
  `((t :foreground ,(modus-themes-get-color-value 'border)))
  "Face of window dividers and child frame borders in a terminal.")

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
                vundo-mode-hook binder-sidebar-mode-hook
                geo-writing-report-mode-hook geo-writing-history-mode-hook
                elfeed-search-mode-hook))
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

(defvar geo-popup-buffers
  '("\\`\\*compilation" "\\`\\*Help\\*" "\\`\\*helpful" "\\`\\*grep\\*" "\\`\\*xref\\*"
    "\\`\\*Occur\\*" "\\`\\*Flymake diagnostics" "\\`\\*eldoc" "\\`\\*Messages\\*"
    "\\`\\*Warnings\\*" "\\`\\*Backtrace\\*" "\\`\\*Compile-Log\\*" "\\`\\*Apropos\\*"
    "\\`\\*Async Shell Command\\*" "\\`\\*Shell Command Output\\*"
    "\\`\\*Embark \\(?:Export\\|Collect\\)" "\\`\\*vc-diff\\*" "\\`\\*Man "
    "\\`\\*Dictionary\\*" "\\`\\*WordNut\\*")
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
                     geo-agenda-dashboard geo-project-goto-todos citar-open-notes))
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
