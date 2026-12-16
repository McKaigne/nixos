;;; ui.el -*- lexical-binding: t -*-

(add-to-list 'default-frame-alist `(alpha-background . ,deus-glass))
(add-to-list 'default-frame-alist '(borders-respect-alpha-background . t))
(defconst deus-popup-alpha 92
  "Background opacity percentage for floating popups and child frames.")
(set-fringe-mode '(6 . 6))
(setq-default line-spacing 0.05)
(setq x-underline-at-descent-line t
      underline-minimum-offset 2)

(defun deus-prose-line-spacing ()
  "Use editorial leading in long-form prose and documentation."
  (setq-local line-spacing 0.1))

(dolist (hook '(org-mode-hook markdown-mode-hook nov-mode-hook
                help-mode-hook helpful-mode-hook devdocs-mode-hook
                Info-mode-hook Man-mode-hook))
  (add-hook hook #'deus-prose-line-spacing))

(defun deus-dense-line-spacing ()
  "Use Lilex's natural leading (~1.36x em) in scannable lists, tables, and prompts."
  (setq-local line-spacing 0))

(dolist (hook '(dired-mode-hook csv-mode-hook deus-sheet-mode-hook
                sqlite-mode-hook minibuffer-setup-hook))
  (add-hook hook #'deus-dense-line-spacing))

(set-face-attribute 'default nil :family deus-font :weight 'regular)
(set-face-attribute 'fixed-pitch nil :family deus-font)
(set-face-attribute 'fixed-pitch-serif nil :family deus-font)
(set-face-attribute 'variable-pitch nil :family deus-font)

(defun deus-fontsets (&optional frame)
  "Ensure Nerd icons, braille and emoji glyphs resolve cleanly on FRAME."
  (when (display-graphic-p frame)
    (set-fontset-font t '(#xe000 . #xffdd) (font-spec :family "Symbols Nerd Font Mono") frame 'prepend)
    (set-fontset-font t '(#xf0000 . #xfffff) (font-spec :family "Symbols Nerd Font Mono") frame 'prepend)
    (set-fontset-font t '(#xe000 . #xffdd) (font-spec :family deus-icon-font) frame 'prepend)
    (set-fontset-font t '(#xf0000 . #xfffff) (font-spec :family deus-icon-font) frame 'prepend)
    ;; Lilex has no Braille glyphs; DejaVu Sans renders clean empty U+2800 with no guide dots.
    (set-fontset-font t '(#x2800 . #x28ff) (font-spec :family "DejaVu Sans") frame 'prepend)
    (set-fontset-font t 'emoji (font-spec :family "Noto Color Emoji") frame 'prepend)))

(add-hook 'after-make-frame-functions #'deus-fontsets)
(add-to-list 'face-font-rescale-alist '("DejaVu Sans" . 0.82))
(deus-fontsets)

(use-package nerd-icons
  :demand t
  :custom
  (nerd-icons-font-family deus-icon-font))

(defvar deus-nerd-icons-colors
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

(defun deus-nerd-icons-faces (&rest _)
  "Paint nerd-icons' colour faces with the matching Modus colours."
  (when (fboundp 'modus-themes-get-color-value)
    (pcase-dolist (`(,name . ,color) deus-nerd-icons-colors)
      (when-let* ((face (intern-soft (format "nerd-icons-%s" name)))
                  ((facep face)))
        (set-face-attribute face nil :foreground (modus-themes-get-color-value color))))))

(add-hook 'enable-theme-functions #'deus-nerd-icons-faces 90)

(defvar deus-flat-faces
  '(tab-bar tab-bar-tab tab-bar-tab-inactive tab-line tab-line-tab
    tab-line-tab-active tab-line-tab-inactive tab-line-tab-current))

(defun deus-set-face-override (face spec)
  "Apply face override SPEC on FACE only when it differs from the active override."
  (unless (equal (get face 'face-override-spec) spec)
    (face-spec-set face spec 'face-override-spec)))

;; Use `face-override-spec' and hook `after-make-frame-functions' as well as
;; `server-after-make-frame-hook' and `enable-theme-functions' (depth 85, after
;; `spacious-padding' at 0 and before `deus-transparent-background' at 90).
;; Skipping child frames preserves popup overrides like `deus-corfu-match-fringe'.
(defun deus-flatten-frame (&optional frame-or-theme &rest _)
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
        (dolist (face deus-flat-faces)
          (when (facep face)
            (set-face-attribute face nil :background background :box nil
                                :overline nil :underline nil)))
        (dolist (face '(mode-line-highlight header-line-highlight))
          (when (facep face)
            (set-face-attribute face nil :box nil)))
        (dolist (face '(fringe internal-border))
          (deus-set-face-override face `((t :background ,background))))
        (deus-set-face-override 'vertical-border
                                `((t :foreground ,(or border background)
                                     :background ,background)))
        (dolist (face '(window-divider window-divider-first-pixel window-divider-last-pixel))
          (deus-set-face-override face `((t :foreground ,background
                                            :background ,background))))))))

(add-hook 'enable-theme-functions #'deus-flatten-frame 85)
(add-hook 'after-make-frame-functions #'deus-flatten-frame 85)
(add-hook 'server-after-make-frame-hook #'deus-flatten-frame 85)

;; `spacious-padding-set-faces' queries `default' on `selected-frame', which
;; falls back to `"black"' on `initial_terminal' or TTY frames (including
;; `after-make-frame-functions' before the new GUI frame is selected).
;; Evaluate inside a graphical frame or temporarily resolve `bg-main'/`fg-main'.
(defun deus-spacious-padding-set-faces (orig &rest args)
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
          (when (fboundp 'deus-transparent-background)
            (deus-transparent-background)))))))

(use-package spacious-padding
  :demand t
  :custom
  (spacious-padding-widths '(:internal-border-width 24 :header-line-width 0
                             :mode-line-width 0 :tab-width 0
                             :right-divider-width 1 :scroll-bar-width 0
                             :fringe-width 6))
  :config
  (advice-add 'spacious-padding-set-faces :around #'deus-spacious-padding-set-faces)
  (spacious-padding-mode 1))

(defface deus-faded
  '((t :inherit shadow))
  "Face for secondary text: paths, annotations and hints.")

(defface deus-salient
  '((t :inherit font-lock-function-name-face))
  "Face for text that should stand out with the theme's accent.")

(defface deus-popout
  '((t :inherit error))
  "Face for text that must catch the eye.")

(defface deus-strong
  '((t :weight semibold))
  "Face for structural text such as headings.")

(defface deus-subtle
  '((t :inherit highlight))
  "Face for a background that sets an area apart.")

(defface deus-pulse
  '((t :inherit deus-subtle))
  "Face for the pulse that marks the line after a jump.")

(defface deus-dirvish-guide-bar
  '((t :inherit deus-faded))
  "Face for flush 1px vertical subtree guide bars in Dirvish.")

(defface deus-agenda-rule
  '((t :inherit deus-faded))
  "Face for continuous 1px horizontal rules and time-grid lines in Org Agenda.")

(defface deus-agenda-now-rule
  '((t :inherit default))
  "Face for the continuous 1px `now' horizontal rule in Org Agenda.")

(defvar deus-label-cache (make-hash-table :test #'equal))

(defun deus-mix-colors (color base amount)
  "Mix hex COLOR into hex BASE by AMOUNT, from 0 to 1."
  (let ((rgb (and (stringp color) (color-values-from-color-spec color)))
        (under (and (stringp base) (color-values-from-color-spec base))))
    (if (and rgb under)
        (apply #'format "#%02x%02x%02x"
               (cl-mapcar (lambda (a b) (round (/ (+ (* amount a) (* (- 1 amount) b)) 257.0)))
                          rgb under))
      color)))

(defun deus-hex-color (color fallback)
  "Return COLOR when it is a #RRGGBB hex string, else modus palette FALLBACK."
  (if (and (stringp color) (string-match-p "\\`#[[:xdigit:]]\\{6\\}\\'" color))
      color
    (and (fboundp 'modus-themes-get-color-value)
         (modus-themes-get-color-value fallback))))

(defun deus-shade (amount)
  "Return the theme's text color mixed into its background by AMOUNT."
  (deus-mix-colors
   (deus-hex-color (face-foreground 'default nil t) 'fg-main)
   (deus-hex-color (face-background 'default nil t) 'bg-main)
   amount))

(defun deus-faded-color ()
  "Return the theme's text color faded halfway into the background."
  (deus-shade 0.5))

(defun deus-svg-cached (key draw)
  "Return the image for KEY in the window's font, calling DRAW to make it."
  (let ((key (list key (window-font-width) (window-font-height) line-spacing)))
    (or (gethash key deus-label-cache)
        (puthash key (funcall draw) deus-label-cache))))

(use-package svg-lib
  :commands svg-lib-tag)

(defun deus-svg-style (color filled)
  "Return `svg-lib' style elements for a tag in COLOR, FILLED or outlined."
  (let ((page (or (deus-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c")))
    (list :foreground (if filled page color) :background (if filled color page)
          :stroke (if filled 0 1) :radius 4 :padding 1 :margin 0 :height 0.9
          :font-family deus-font :font-weight 500
          :font-size (round (* (/ (face-attribute 'default :height nil t) 10.0)
                               (/ (float (window-font-height)) (frame-char-height)))))))

(defun deus-svg-metrics ()
  "Return font metrics plist for status pills in the current window."
  (let* ((ch (+ (window-font-height) (or line-spacing 0)))
         (pt (* (/ (face-attribute 'default :height nil t) 10.0)
                (/ (float (window-font-height)) (frame-char-height))))
         (info (font-info (format "%s-%.1f" deus-font pt)))
         (fsize (* (aref info 2) 0.80))
         (tcw (* (aref info 11) 0.88))
         (h (max 20 (round (* ch 1.0)))))
    (list :h h :fsize fsize :tcw tcw)))

(defun deus-svg-tag (label color &optional filled font-family &rest args)
  "Return an svg tag showing LABEL in COLOR, FILLED or hollow (transparent).
Optional FONT-FAMILY overrides `deus-font'.  ARGS are forwarded to `svg-lib-tag'."
  (let ((family (or font-family deus-font)))
    (deus-svg-cached
     (list 'tag label color filled family args)
     (lambda ()
       (if args
           (apply #'svg-lib-tag label nil (append args (deus-svg-style color filled)))
         (require 'svg)
         (require 'dom)
         (let* ((m (deus-svg-metrics))
                (h (plist-get m :h))
                (fsize (plist-get m :fsize))
                (tcw (plist-get m :tcw))
                (w (max 28 (round (+ (* (length label) tcw) 14))))
                (r 5.5)
                (page (or (deus-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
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

(defun deus-svg-split-tag (left right color &optional font-family)
  "Return a filled monochrome split pill with LEFT and RIGHT hollowed in bg."
  (let ((family (or font-family deus-font)))
    (deus-svg-cached
     (list 'split-tag left right color family)
     (lambda ()
       (require 'svg)
       (let* ((m (deus-svg-metrics))
              (h (plist-get m :h))
              (fsize (plist-get m :fsize))
              (tcw (plist-get m :tcw))
              (lw (max 22 (round (+ (* (length left) tcw) 12))))
              (rw (max 24 (round (+ (* (length right) tcw) 14))))
              (w (+ lw rw))
              (r 5.5)
              (page (or (deus-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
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

(defun deus-svg-dom (image)
  "Return the svg document of IMAGE."
  (with-temp-buffer
    (insert (plist-get (cdr image) :data))
    (car (xml-parse-region (point-min) (point-max)))))

(defun deus-svg-progress (text value color)
  "Return a filled monochrome pill with hollowed progress bar and TEXT."
  (deus-svg-cached
   (list 'progress text value color)
   (lambda ()
     (require 'svg)
     (let* ((m (deus-svg-metrics))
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
            (page (or (deus-hex-color (face-background 'default nil t) 'bg-main) "#0d0e1c"))
            (svg (svg-create (* w 2) (* h 2) :viewBox (format "0 0 %d %d" w h))))
       (svg-rectangle svg 0 0 w h :fill color :rx r)
       (svg-rectangle svg 6 by track-w bh :fill page :fill-opacity "0.35" :rx 2)
       (svg-rectangle svg 6 by fill-w bh :fill page :fill-opacity "0.95" :rx 2)
       (svg-text svg text
                 :font-family deus-font :font-weight 700
                 :font-size (format "%.2f" fsize)
                 :text-anchor "middle" :dominant-baseline "central"
                 :fill page :x (+ bw (/ tw 2.0)) :y (+ (/ h 2.0) 0.5))
       (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)))))

(defun deus-set-face (face &rest attributes)
  "Set ATTRIBUTES on FACE when it exists."
  (when (facep face)
    (apply #'set-face-attribute face nil attributes)))

(defun deus-reset-face (face role)
  "Clear FACE's own look and make it inherit ROLE, as NANO's `set-face' does."
  (deus-set-face face :foreground 'unspecified :background 'unspecified
                    :family 'unspecified :slant 'unspecified :weight 'unspecified
                    :height 'unspecified :underline 'unspecified :overline 'unspecified
                    :box 'unspecified :inherit role))

(defun deus-quiet-faces (&rest _)
  "Fade secondary text and keep highlights subtle."
  (let ((text (deus-hex-color (face-foreground 'default nil t) 'fg-main))
        (faded (deus-faded-color))
        (subtle (deus-shade 0.07))
        (strong (deus-shade 0.16))
        (salient (deus-hex-color (face-foreground 'link nil t) 'fg-link))
        (popout (deus-hex-color (face-foreground 'error nil t) 'err))
        (background (deus-hex-color (face-background 'default nil t) 'bg-main))
        (hl-bg (deus-shade 0.04))
        (hl-bg-inactive (deus-shade 0.02))
        (selection (and (fboundp 'modus-themes-get-color-value)
                        (modus-themes-get-color-value 'bg-completion)))
        (border (and (fboundp 'modus-themes-get-color-value)
                     (modus-themes-get-color-value 'border))))
    (when (and (stringp text) (stringp faded) (stringp subtle) (stringp salient))
      (clrhash deus-label-cache)
      (set-face-attribute 'deus-faded nil :inherit nil :foreground faded)
      (deus-set-face 'hl-line :inherit nil :background hl-bg :extend t)
      (deus-set-face 'highlight :inherit nil :background hl-bg :extend t)
      (deus-set-face 'vertico-current :inherit nil :background hl-bg :extend t)
      (deus-set-face 'consult-preview-line :inherit nil :background hl-bg :extend t)
      (deus-set-face 'vertico-group-title :inherit 'deus-faded :weight 'semibold :slant 'normal)
      (deus-set-face 'vertico-group-separator :inherit 'deus-faded :strike-through nil)
      (dolist (face '(orderless-match-face-0 orderless-match-face-1 orderless-match-face-2
                      orderless-match-face-3 completions-common-part))
        (deus-set-face face :inherit nil :background 'unspecified
                           :foreground salient :weight 'bold))
      (dolist (face (face-list))
        (when (and (string-prefix-p "marginalia-" (symbol-name face))
                   (not (eq face 'marginalia-key)))
          (set-face-attribute face nil :inherit 'deus-faded
                              :family deus-font :foreground 'unspecified
                              :background 'unspecified :weight 'normal :slant 'normal)))
      (deus-set-face 'marginalia-key :family deus-font :inherit nil :foreground text :weight 'semibold)
      (let ((bg-main (or (modus-themes-get-color-value 'bg-main) background))
            (bg-dim (or (modus-themes-get-color-value 'bg-dim) subtle))
            (bg-bar-active (deus-mix-colors
                            (or (modus-themes-get-color-value 'bg-dim) subtle)
                            (or (modus-themes-get-color-value 'bg-main) background)
                            0.60))
            (bg-bar-inactive (deus-mix-colors
                              (or (modus-themes-get-color-value 'bg-dim) subtle)
                              (or (modus-themes-get-color-value 'bg-main) background)
                              0.25))
            (bg-inactive (or (modus-themes-get-color-value 'bg-inactive) subtle))
            (fg-dim (or (modus-themes-get-color-value 'fg-dim) faded))
            (fg-alt (or (modus-themes-get-color-value 'fg-alt) text))
            (annot (or (modus-themes-get-color-value 'blue-warmer) salient))
            (blue-cooler (or (modus-themes-get-color-value 'blue-cooler) salient))
            (blue-warmer (or (modus-themes-get-color-value 'blue-warmer) salient))
            (green-cooler (or (modus-themes-get-color-value 'green-cooler) salient))
            (green-warmer (or (modus-themes-get-color-value 'green-warmer) salient))
            (red (or (modus-themes-get-color-value 'red) popout))
            (red-cooler (or (modus-themes-get-color-value 'red-cooler) popout))
            (red-faint (or (modus-themes-get-color-value 'red-faint) popout))
            (yellow-faint (or (modus-themes-get-color-value 'yellow-faint) popout))
            (yellow-warmer (or (modus-themes-get-color-value 'yellow-warmer) popout))
            (popup-hl (deus-mix-colors text
                                       (or (modus-themes-get-color-value 'bg-dim) subtle)
                                       0.06))
            (cyan-cooler (or (modus-themes-get-color-value 'cyan-cooler) salient))
            (cyan-warmer (or (modus-themes-get-color-value 'cyan-warmer) salient))
            (cyan-faint (or (modus-themes-get-color-value 'cyan-faint) salient))
            (magenta-cooler (or (modus-themes-get-color-value 'magenta-cooler) salient))
            (magenta-warmer (or (modus-themes-get-color-value 'magenta-warmer) popout))
            (bg-lavender (or (modus-themes-get-color-value 'bg-lavender) selection))
            (bg-blue-intense (or (modus-themes-get-color-value 'bg-blue-intense) selection))
            (bg-blue-subtle (or (modus-themes-get-color-value 'bg-blue-subtle) selection))
            (bg-hover (or (modus-themes-get-color-value 'bg-hover) selection)))
        (deus-set-face 'fill-column-indicator :foreground bg-inactive :background 'unspecified)
        (deus-set-face 'corfu-default :family deus-font :slant 'normal
                       :background bg-dim :foreground text)
        (deus-set-face 'corfu-popupinfo :inherit 'corfu-default :family deus-font
                       :weight 'regular :slant 'normal :background bg-dim
                       :foreground text :height 1.0)
        (deus-set-face 'corfu-bar :background fg-dim)
        (deus-set-face 'corfu-annotations :inherit nil :family deus-font
                       :foreground fg-dim :slant 'normal)
        (deus-set-face 'eldoc-box-body :inherit nil :family deus-font
                       :weight 'regular :slant 'normal
                       :background bg-dim :foreground text)
        (deus-set-face 'eldoc-box-border :background border)
        (deus-set-face 'child-frame-border :background border)
        (deus-set-face 'deus-tty-border :foreground border)
        (deus-set-face 'which-key-key-face :family deus-font :inherit nil :foreground salient :weight 'bold)
        (deus-set-face 'which-key-separator-face :inherit 'deus-faded)
        (deus-set-face 'which-key-group-description-face :family deus-font :inherit 'deus-strong)
        (deus-set-face 'which-key-command-description-face :family deus-font :inherit nil :foreground text)
        (deus-set-face 'which-key-note-face :inherit 'deus-faded)
        (deus-set-face 'which-key-special-key-face :inherit 'deus-faded)
        (setq pdf-view-midnight-colors (cons text bg-main))
        (deus-set-face 'csv-separator-face :foreground fg-dim)
        (deus-set-face 'cursor :background text)
        (dolist (cursor-face '(meow-normal-cursor
                               meow-unknown-cursor
                               meow-insert-cursor
                               meow-beacon-cursor
                               meow-motion-cursor
                               meow-keypad-cursor))
          (deus-set-face cursor-face :background text))
        (deus-set-face 'secondary-selection :inherit nil :background bg-dim
                          :foreground 'unspecified :extend nil)
        (deus-set-face 'meow-beacon-fake-cursor :inherit nil :background magenta-cooler
                          :foreground bg-main :weight 'bold :extend nil)
        (deus-set-face 'meow-beacon-fake-selection :inherit nil :background bg-lavender
                          :foreground text :box (list :line-width '(-1 . -1) :color magenta-cooler))
        (dolist (face '(meow-position-highlight-number
                        meow-position-highlight-number-1
                        meow-position-highlight-reverse-number-1))
          (deus-set-face face :inherit nil :family deus-font
                            :background 'unspecified :box nil :height 'unspecified
                            :foreground fg-dim :weight 'regular))
        (dolist (face '(meow-position-highlight-number-2
                        meow-position-highlight-reverse-number-2
                        meow-position-highlight-number-3
                        meow-position-highlight-reverse-number-3))
          (deus-set-face face :inherit nil :family deus-font
                            :background 'unspecified :box nil :height 'unspecified
                            :foreground faded :weight 'regular))
        (deus-set-face 'meow-region-cursor-1 :inherit nil :background bg-blue-intense
                          :foreground text)
        (deus-set-face 'meow-region-cursor-2 :inherit nil :background selection
                          :foreground text)
        (deus-set-face 'meow-region-cursor-3 :inherit nil :background bg-blue-subtle
                          :foreground text)
        (deus-set-face 'meow-search-highlight :inherit nil :background bg-hover
                          :foreground 'unspecified :weight 'unspecified)
        (deus-set-face 'meow-search-indicator :inherit nil :family deus-font
                          :foreground fg-dim :weight 'regular)
        (deus-set-face 'meow-cheatsheet-highlight :inherit 'meow-cheatsheet-command
                          :foreground blue-cooler :weight 'bold)
        (deus-set-face 'meow-keypad-cannot-display :inherit 'deus-faded
                          :foreground 'unspecified)
        (deus-set-face 'avy-background-face :inherit nil :foreground faded :background 'unspecified)
        (deus-set-face 'avy-lead-face :inherit nil :family deus-font
                          :background 'unspecified :box nil :foreground salient :weight 'bold)
        (deus-set-face 'avy-lead-face-0 :inherit nil :family deus-font
                          :background 'unspecified :box nil :foreground magenta-cooler :weight 'bold)
        (deus-set-face 'avy-lead-face-1 :inherit nil :family deus-font
                          :background 'unspecified :box nil :foreground fg-dim :weight 'regular)
        (deus-set-face 'avy-lead-face-2 :inherit nil :family deus-font
                          :background 'unspecified :box nil :foreground salient :weight 'bold)
        (deus-set-face 'avy-goto-char-timer-face :inherit nil :background bg-hover
                          :foreground 'unspecified :weight 'unspecified)
        (deus-set-face 'aw-background-face :inherit nil :foreground faded :background 'unspecified)
        (deus-set-face 'aw-leading-char-face :inherit nil :family deus-font
                          :background 'unspecified :box nil :foreground salient
                          :weight 'bold :height 1.8)
        (deus-set-face 'iedit-occurrence :inherit nil :background bg-lavender
                          :foreground text :box (list :line-width '(-1 . -1) :color magenta-cooler))
        (deus-set-face 'iedit-read-only-occurrence :inherit nil :background bg-dim
                          :foreground fg-dim :box (list :line-width '(-1 . -1) :color border))
        (deus-set-face 'wgrep-face :inherit nil :background bg-blue-subtle :foreground text)
        (deus-set-face 'wgrep-file-face :inherit nil :background bg-dim :foreground blue-cooler)
        (deus-set-face 'wgrep-done-face :inherit nil
                          :foreground (or (face-foreground 'success nil t) cyan-cooler)
                          :background 'unspecified)
        (deus-set-face 'wgrep-delete-face :inherit nil
                          :foreground (or (face-foreground 'error nil t) magenta-warmer)
                          :strike-through t :background 'unspecified)
        (deus-set-face 'wgrep-reject-face :inherit nil
                          :foreground (or (face-foreground 'error nil t) magenta-warmer)
                          :weight 'bold :background 'unspecified)
        (deus-set-face 'dired-header :inherit nil :family deus-font
                       :foreground text :weight 'semibold)
        (deus-set-face 'dirvish-hl-line :inherit nil :background hl-bg :extend t)
        (deus-set-face 'dirvish-hl-line-inactive :inherit nil :background hl-bg-inactive :extend t)
        (deus-set-face 'deus-dirvish-guide-bar :inherit nil :background (deus-shade 0.30))
        (deus-set-face 'deus-agenda-rule :inherit nil :foreground 'unspecified
                       :background 'unspecified :strike-through (deus-shade 0.35))
        (deus-set-face 'deus-agenda-now-rule :inherit nil :foreground 'unspecified
                       :background 'unspecified :strike-through text)
        (dolist (face '(dirvish-file-size dirvish-file-time))
          (deus-set-face face :inherit 'deus-faded :foreground 'unspecified
                         :family deus-font))
        (dolist (face '(dirvish-subtree-state
                        dirvish-subtree-guide dirvish-collapse-dir-face
                        dirvish-collapse-empty-dir-face dirvish-inactive))
          (deus-set-face face :inherit 'deus-faded :foreground 'unspecified))
        (deus-set-face 'dirvish-free-space :inherit 'deus-salient :foreground 'unspecified)
        (deus-set-face 'dirvish-media-info-heading :inherit 'deus-strong :foreground 'unspecified)
        (deus-set-face 'dirvish-vc-edited-state :inherit nil :background 'unspecified
                       :foreground (or (face-foreground 'warning nil t) yellow-warmer))
        (deus-set-face 'dirvish-vc-added-state :inherit nil :background 'unspecified
                       :foreground (or (face-foreground 'success nil t) fg-dim))
        (dolist (face '(dirvish-vc-removed-state dirvish-vc-missing-state
                        dirvish-vc-conflict-state dirvish-vc-needs-merge-face))
          (deus-set-face face :inherit nil :background 'unspecified
                         :foreground (or (face-foreground 'error nil t) popout)))
        (dolist (face '(dirvish-vc-locked-state dirvish-vc-needs-update-state))
          (deus-set-face face :inherit nil :background 'unspecified :foreground blue-cooler))
        (deus-set-face 'dirvish-vc-unregistered-face :inherit nil :background 'unspecified
                       :foreground fg-dim)
        (deus-set-face 'dirvish-media-info-property-key
                          :inherit 'deus-faded :foreground 'unspecified
                          :family deus-font :weight 'medium :slant 'normal)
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
                         `((t :inherit nil :family ,deus-font :height 0.96
                              :background ,bg-bar-active :foreground ,text
                              :box nil :overline nil :underline nil))
                         'face-override-spec))
        (dolist (face '(mode-line-inactive header-line-inactive))
          (face-spec-set face
                         `((t :inherit nil :family ,deus-font :height 0.96
                              :background ,bg-bar-inactive :foreground ,faded
                              :box nil :overline nil :underline nil))
                         'face-override-spec))
        ;; Inline `sideline-flymake' diagnostics: quiet italic end-of-line text.
        (deus-set-face 'sideline-default :inherit nil :family deus-italic-font
                       :slant 'italic :foreground fg-dim :background 'unspecified)
        (deus-set-face 'sideline-backend :inherit nil :family deus-italic-font
                       :slant 'italic :foreground faded :background 'unspecified)
        (deus-set-face 'sideline-flymake-error :inherit nil :family deus-italic-font
                       :slant 'italic :foreground red-faint :background 'unspecified
                       :weight 'regular)
        (deus-set-face 'sideline-flymake-warning :inherit nil :family deus-italic-font
                       :slant 'italic :foreground yellow-faint :background 'unspecified
                       :weight 'regular)
        (deus-set-face 'sideline-flymake-note :inherit nil :family deus-italic-font
                       :slant 'italic :foreground cyan-faint :background 'unspecified
                       :weight 'regular)
        (deus-set-face 'deus-line-buffer-name :inherit nil :family deus-font
                       :foreground text :weight 'semibold)
        (deus-set-face 'deus-line-position :inherit nil :family deus-font
                       :foreground text :weight 'regular)
        (deus-set-face 'deus-line-faded :inherit nil :family deus-font
                       :foreground fg-dim :weight 'regular)
        (deus-set-face 'deus-line-faint :inherit nil :family deus-font
                       :foreground faded :weight 'regular)
        (deus-set-face 'deus-line-italic-faded :inherit nil :family deus-italic-font
                       :foreground faded :weight 'regular :slant 'italic)
        ;; Pin Polygon Progression Meow mode shapes (`○' normal, `◇' motion,
        ;; `⬠' keypad, `⬡' beacon) to Regular Noto Sans Math at 1.05x, and
        ;; `△' insert to Regular FreeSans at 1.05x (`Noto Sans Math' `△' has a
        ;; heavier 72 UPM stroke whereas `FreeSans' matches the ~51 UPM stroke
        ;; weight and cap-height of the rest).  Render all other `deus-line'
        ;; text, status, VC, and check elements in Lilex.
        (deus-set-face 'deus-line-symbol-faded :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground faded :weight 'regular :slant 'normal)
        (let ((strip-rw (deus-mix-colors border bg-bar-active 0.45))
              (strip-mod (deus-mix-colors red bg-bar-active 0.80))
              (strip-ro (deus-mix-colors cyan-warmer bg-bar-active 0.78))
              (strip-inact (deus-mix-colors border bg-bar-inactive 0.22)))
          (deus-set-face 'deus-line-status-rw :inherit nil :family deus-font
                         :foreground strip-rw :background strip-rw)
          (deus-set-face 'deus-line-status-mod :inherit nil :family deus-font
                         :foreground strip-mod :background strip-mod)
          (deus-set-face 'deus-line-status-ro :inherit nil :family deus-font
                         :foreground strip-ro :background strip-ro)
          (deus-set-face 'deus-line-status-inactive :inherit nil :family deus-font
                         :foreground strip-inact :background strip-inact))
        (deus-set-face 'deus-line-status-narrow :inherit nil :family deus-font
                       :foreground cyan-cooler :weight 'semibold)
        (deus-set-face 'deus-line-macro :inherit nil :family deus-font
                       :foreground red-cooler :weight 'bold)
        (deus-set-face 'deus-line-iedit :inherit nil :family deus-font
                       :foreground magenta-cooler :weight 'semibold)
        (deus-set-face 'deus-line-meow-normal :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground blue-warmer :weight 'regular :slant 'normal)
        (deus-set-face 'deus-line-meow-insert :inherit nil :family "FreeSans" :height 1.05
                       :foreground green-cooler :weight 'regular :slant 'normal)
        (deus-set-face 'deus-line-meow-motion :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground cyan-cooler :weight 'regular :slant 'normal)
        (deus-set-face 'deus-line-meow-keypad :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground yellow-warmer :weight 'regular :slant 'normal)
        (deus-set-face 'deus-line-meow-beacon :inherit nil :family "Noto Sans Math" :height 1.05
                       :foreground magenta-cooler :weight 'regular :slant 'normal)
        (deus-set-face 'deus-line-vc-branch :inherit nil :family deus-italic-font
                       :foreground blue-warmer :slant 'italic)
        (deus-set-face 'deus-line-vc-edited :inherit nil :family deus-font
                       :foreground yellow-warmer :weight 'bold)
        (deus-set-face 'deus-line-vc-conflict :inherit nil :family deus-font
                       :foreground magenta-warmer :weight 'bold)
        (deus-set-face 'deus-line-check-ok :inherit nil :family deus-font
                       :foreground green-cooler :weight 'regular)
        (deus-set-face 'deus-line-check-error :inherit nil :family deus-font
                       :foreground red-cooler :weight 'bold)
        (deus-set-face 'deus-line-check-warning :inherit nil :family deus-font
                       :foreground yellow-warmer :weight 'bold)
        (deus-set-face 'deus-line-check-note :inherit nil :family deus-font :foreground cyan-cooler)
        (deus-set-face 'compilation-error :family deus-font :foreground red-cooler :weight 'bold)
        (deus-set-face 'compilation-warning :family deus-font :foreground yellow-warmer :weight 'bold)
        (deus-set-face 'compilation-info :family deus-font :foreground green-cooler :weight 'semibold)
        (deus-set-face 'embrace-help-key-face :inherit nil :family deus-font
                       :foreground salient :weight 'bold)
        (deus-set-face 'embrace-help-separator-face :inherit nil :family deus-font
                       :foreground faded)
        (deus-set-face 'embrace-help-pair-face :inherit nil :family deus-font
                       :foreground text :background hl-bg :weight 'semibold)
        (deus-set-face 'embrace-help-mark-func-face :inherit nil :family deus-font
                       :foreground fg-dim)
        (deus-set-face 'corfu-current :inherit nil :family deus-font :slant 'normal
                       :background popup-hl :foreground text :weight 'bold))
      (deus-set-face 'corfu-border :background border)
      (deus-set-face 'completion-preview :inherit 'deus-faded :foreground 'unspecified)
      (deus-set-face 'completion-preview-common :inherit 'deus-faded
                         :foreground 'unspecified :underline nil)
      (deus-set-face 'completion-preview-exact :inherit 'deus-faded
                         :foreground 'unspecified :underline t)
      (deus-set-face 'corfu-deprecated :inherit 'deus-faded :foreground 'unspecified
                         :strike-through t)
      (set-face-attribute 'deus-salient nil :inherit nil :foreground salient)
      (set-face-attribute 'deus-popout nil :inherit nil :foreground popout)
      (set-face-attribute 'deus-strong nil :inherit nil :family deus-bold-font
                          :foreground text :weight 'semibold)
      (set-face-attribute 'deus-subtle nil :inherit nil :background subtle)
      (deus-reset-face 'bold 'deus-strong)
      (deus-set-face 'bold :family deus-bold-font :weight 'bold)
      (deus-reset-face 'bold-italic 'deus-strong)
      (deus-set-face 'bold-italic :family deus-bold-italic-font :weight 'bold :slant 'italic)
      (deus-reset-face 'italic 'deus-faded)
      (deus-set-face 'italic :family deus-italic-font :weight 'regular :slant 'italic)
      (dolist (face '(font-lock-comment-face font-lock-comment-delimiter-face))
        (deus-set-face face :family deus-italic-font :weight 'regular :slant 'italic))
      (dolist (face '(font-lock-doc-face font-lock-doc-markup-face))
        (deus-set-face face :family deus-italic-font :weight 'regular :slant 'italic))
      (dolist (face '(org-document-title
                      org-level-1 org-level-2 org-level-3 org-level-4
                      org-level-5 org-level-6 org-level-7 org-level-8
                      org-modern-symbol org-modern-label))
        (deus-set-face face :family deus-font))
      (deus-set-face 'org-modern-horizontal-rule :underline border :strike-through nil :extend t)
      (deus-set-face 'devdocs-code-block :inherit nil :family deus-font
                     :background subtle :extend t)
      (dolist (face '(outline-1 outline-2 outline-3 outline-4
                      outline-5 outline-6 outline-7 outline-8
                      markdown-header-face-1 markdown-header-face-2
                      markdown-header-face-3 markdown-header-face-4
                      markdown-header-face-5 markdown-header-face-6))
        (deus-set-face face :family deus-font))
      (dolist (face (face-list))
        (when (eq (face-attribute face :family nil) 'unspecified)
          (let* ((slant (face-attribute face :slant nil))
                 (weight (face-attribute face :weight nil))
                 (italic-p (memq slant '(italic oblique)))
                 (bold-p (memq weight '(bold semibold extrabold))))
            (cond
             ((and italic-p bold-p)
              (set-face-attribute face nil :family deus-bold-italic-font))
             (italic-p
              (set-face-attribute face nil :family deus-italic-font))
             (bold-p
              (set-face-attribute face nil :family deus-bold-font))))))
      (set-face-attribute 'deus-pulse nil :background strong :extend t)
      ;; Override `spacious-padding's `:background "black"' on `line-number'
      ;; and `margin' so TTY frames never paint a solid black left gutter
      ;; over Foot's translucent frosted glass.
      (face-spec-set 'line-number
                     `((t :inherit default :family ,deus-font
                          :foreground ,(or (modus-themes-get-color-value 'fg-dim) faded)
                          :background unspecified))
                     'face-override-spec)
      (face-spec-set 'line-number-current-line
                     `((t :inherit line-number :family ,deus-font
                          :foreground ,text :background unspecified
                          :weight bold))
                     'face-override-spec)
      (face-spec-set 'margin
                     '((t :inherit default :background unspecified))
                     'face-override-spec)
      (deus-set-face 'minibuffer-prompt :inherit 'deus-faded :foreground 'unspecified
                         :weight 'normal))))

(add-hook 'after-init-hook
          (lambda ()
            (dolist (feature '(org org-agenda org-modern markdown-mode nov
                               dirvish dirvish-widgets dirvish-vc dirvish-fd dirvish-subtree
                               corfu corfu-popupinfo marginalia consult which-key eldoc-box
                               hl-line csv-mode avy ace-window iedit iedit-lib wgrep
                               flymake sideline sideline-flymake eglot deus-line embrace
                               sly web-mode agent-shell devdocs))
              (with-eval-after-load feature
                (deus-quiet-faces)))))

(add-hook 'enable-theme-functions #'deus-quiet-faces 90)
(defun deus-theme-faces ()
  "Derive faces again in a frame that can resolve the theme's colors.
That is a graphical frame when there is one.  A terminal frame shows the
terminal's own background, so it gets the theme's for the derivation."
  (if-let* ((frame (seq-find #'display-graphic-p (frame-list))))
      (with-selected-frame frame
        (run-hook-with-args 'enable-theme-functions (car custom-enabled-themes)))
    (set-face-background 'default (modus-themes-get-color-value 'bg-main) (selected-frame))
    (run-hook-with-args 'enable-theme-functions (car custom-enabled-themes))
    (deus-transparent-background)))

(add-hook 'server-after-make-frame-hook #'deus-theme-faces)
(add-hook 'after-init-hook #'deus-quiet-faces 90)
(add-hook 'tty-setup-hook #'deus-theme-faces)
(add-hook 'after-make-frame-functions
          (lambda (frame)
            (unless (display-graphic-p frame)
              (with-selected-frame frame
                (deus-theme-faces)))))

(setq modus-themes-headings '((0 . (semibold 1.4)) (1 . (semibold 1.3)) (2 . (semibold 1.15)) (t . (semibold 1.0))))
(load-theme 'modus-vivendi-tinted t)


(defun deus-transparent-background (&rest _)
  "Let a terminal's own translucency show through in text frames."
  (dolist (frame (frame-list))
    (unless (or (display-graphic-p frame)
                (equal (terminal-name (frame-terminal frame)) "initial_terminal"))
      (dolist (face '(default line-number line-number-current-line
                      margin vertical-border))
        (when (facep face)
          (set-face-background face "unspecified-bg" frame))))))

(add-hook 'enable-theme-functions #'deus-transparent-background 90)
(add-hook 'after-make-frame-functions #'deus-transparent-background 90)
(add-hook 'server-after-make-frame-hook #'deus-transparent-background 90)

(xterm-mouse-mode 1)
(setq xterm-extra-capabilities '(modifyOtherKeys getSelection setSelection)
      mouse-wheel-scroll-amount '(3 ((shift) . 1))
      mouse-wheel-progressive-speed nil)

(require 'disp-table)
(unless standard-display-table
  (setq standard-display-table (make-display-table)))
(standard-display-unicode-special-glyphs)

(defface deus-tty-border
  `((t :foreground ,(modus-themes-get-color-value 'border)))
  "Face of window dividers and child frame borders in a terminal.")

(dolist (slot '(vertical-border box-vertical box-horizontal box-down-right
                box-down-left box-up-right box-up-left))
  (set-display-table-slot standard-display-table slot
                          (make-glyph-code (glyph-char (display-table-slot standard-display-table slot))
                                           'deus-tty-border)))
(set-display-table-slot standard-display-table 'truncation (make-glyph-code ?…))
(set-display-table-slot standard-display-table 'wrap (make-glyph-code ?↩))

(use-package kkp
  :demand t
  :config
  (global-kkp-mode 1))

(setq x-gtk-resize-child-frames 'resize-mode)

(defun deus-delete-focused-child-frame (hide &optional frame &rest args)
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
(advice-add 'make-frame-invisible :around #'deus-delete-focused-child-frame)

(defface deus-label
  '((t :height 0.85 :width condensed :weight semibold :slant normal))
  "Base face for keyword labels in non-graphical frames.")

(defface deus-label-todo
  '((t :inherit (deus-strong deus-label)))
  "Label for work still to do.")

(defface deus-label-next
  '((t :inherit (deus-strong deus-label)))
  "Label for work in progress.")

(defface deus-label-wait
  '((t :inherit (deus-faded deus-label)))
  "Label for work on hold.")

(defface deus-label-fix
  '((t :inherit (deus-strong deus-label)))
  "Label for something broken.")

(defface deus-label-hack
  '((t :inherit (deus-strong deus-label)))
  "Label for a workaround.")

(defface deus-label-note
  '((t :inherit (deus-faded deus-label)))
  "Label for a remark or finished work.")

(use-package hl-todo
  :hook (prog-mode . hl-todo-mode)
  :custom
  (hl-todo-keyword-faces
   '(("TODO" . deus-label-todo)
     ("NEXT" . deus-label-next)
     ("PROG" . deus-label-next)
     ("WIP" . deus-label-next)
     ("HOLD" . deus-label-wait)
     ("WAIT" . deus-label-wait)
     ("MAYBE" . deus-label-wait)
     ("TEMP" . deus-label-wait)
     ("FIXME" . deus-label-fix)
     ("BUG" . deus-label-fix)
     ("FAIL" . deus-label-fix)
     ("DEBUG" . deus-label-fix)
     ("DONT" . deus-label-fix)
     ("XXXX*" . deus-label-fix)
     ("HACK" . deus-label-hack)
     ("KLUDGE" . deus-label-hack)
     ("NOTE" . deus-label-note)
     ("OKAY" . deus-label-note)
     ("DONE" . deus-label-note))))

;; Subtle neutral AstroNvim-style current-line highlight (active window only),
;; suppressed in terminal, document, and visual tree buffers where it distracts.
(setq hl-line-sticky-flag nil)
(global-hl-line-mode 1)

(defun deus-disable-hl-line ()
  "Disable `hl-line-mode' in terminal, reader, and visual tree buffers."
  (setq-local global-hl-line-mode nil)
  (hl-line-mode -1))

(dolist (hook '(ghostel-mode-hook pdf-view-mode-hook nov-mode-hook
                vundo-mode-hook nano-agenda-mode-hook))
  (add-hook hook #'deus-disable-hl-line))

(defun deus-keyword-tag (keyword)
  "Return a filled monochrome pill for KEYWORD with hollowed-out text.
Active/urgent keywords use body text color; deferred/done keywords use faded."
  (let* ((entry (seq-find (lambda (entry)
                            (string-match-p (concat "\\`" (car entry) "\\'") keyword))
                          hl-todo-keyword-faces))
         (face (or (cdr entry) 'deus-label-note))
         (color (if (memq face '(deus-label-todo deus-label-next deus-label-fix deus-label-hack))
                    (deus-hex-color (face-foreground 'default nil t) 'fg-main)
                  (deus-faded-color))))
    (deus-svg-tag keyword color t)))

(defun deus-comment-keyword-tag (keyword)
  "Return the tag for comment KEYWORD, or nil outside a comment."
  (when (and (display-graphic-p)
             (save-match-data (save-excursion (nth 4 (syntax-ppss (match-beginning 1))))))
    (deus-keyword-tag keyword)))

(defun deus-svg-tags (tags)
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
            (deus-svg-tags
             `((,(concat "\\_<\\(" (mapconcat #'car hl-todo-keyword-faces "\\|") "\\)\\_>")
                deus-comment-keyword-tag)))))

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

(defvar deus-popup-buffers
  '("\\`\\*compilation" "\\`\\*Help\\*" "\\`\\*helpful" "\\`\\*grep\\*" "\\`\\*xref\\*"
    "\\`\\*Occur\\*" "\\`\\*Flymake diagnostics" "\\`\\*eldoc" "\\`\\*Messages\\*"
    "\\`\\*Warnings\\*" "\\`\\*Backtrace\\*" "\\`\\*Compile-Log\\*" "\\`\\*Apropos\\*"
    "\\`\\*Async Shell Command\\*" "\\`\\*Shell Command Output\\*"
    "\\`\\*Embark \\(?:Export\\|Collect\\)" "\\`\\*vc-diff\\*" "\\`\\*Man ")
  "Buffers shown in the bottom popup instead of a normal window.")

(defun deus-popup-buffer-p (buffer &optional _action)
  "Return non-nil when BUFFER belongs in the bottom popup."
  (let ((name (if (bufferp buffer) (buffer-name buffer) buffer)))
    (seq-some (lambda (regexp) (string-match-p regexp name)) deus-popup-buffers)))

(add-to-list 'display-buffer-alist
             '(deus-popup-buffer-p
               (display-buffer-reuse-window display-buffer-in-side-window)
               (side . bottom) (slot . 0) (window-height . 0.3)))

(setq display-buffer-base-action '((display-buffer-reuse-window display-buffer-same-window))
      switch-to-buffer-obey-display-actions t
      help-window-select t)

(defun deus-close-popups ()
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
  (pulsar-face 'deus-pulse)
  :config
  (dolist (command '(ace-window avy-goto-char-timer avy-goto-line avy-resume
                     windmove-left windmove-right windmove-up windmove-down
                     other-window deus-window-previous
                     better-jumper-jump-backward better-jumper-jump-forward
                     goto-last-change
                     xref-find-definitions xref-go-back consult-line
                     consult-imenu consult-ripgrep))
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

(defun deus-free-scroll ()
  "Let point reach every line of this buffer's window."
  (setq-local scroll-margin 0))

(dolist (hook '(ghostel-mode-hook minibuffer-setup-hook
                pdf-view-mode-hook nov-mode-hook sqlite-mode-hook))
  (add-hook hook #'deus-free-scroll))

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
