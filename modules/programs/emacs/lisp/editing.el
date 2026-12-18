;;; editing.el -*- lexical-binding: t -*-

(setq display-line-numbers-type t
      comment-auto-fill-only-comments t)
(setq-default display-fill-column-indicator-character ?│)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'prog-mode-hook #'auto-fill-mode)

(setq-default fringe-indicator-alist
              (cons '(continuation nil nil)
                    (assq-delete-all 'continuation
                                     (copy-sequence (default-value 'fringe-indicator-alist)))))

(defun geo-wrap-indent-prefix (width)
  "Return a WIDTH-column prefix with `indent-bars' guides when active."
  (if (and (bound-and-true-p indent-bars-mode)
           (bound-and-true-p indent-bars-style)
           (fboundp 'indent-bars--blank-string)
           (integerp indent-bars--offset)
           (integerp indent-bars-spacing)
           (> indent-bars-spacing 0)
           (> width indent-bars--offset))
      (let ((nbars (1+ (/ (- width indent-bars--offset 1) indent-bars-spacing))))
        (indent-bars--blank-string indent-bars-style indent-bars--offset nbars 1 nil width))
    (propertize " " 'display `(space :width (,width . width)))))

(defun geo-wrap-marker (prefix)
  "Start the wrapped part of a code line at PREFIX with indent guides and a faint ↳."
  (let ((marker (propertize "↳ " 'face 'geo-faded)))
    (cond ((not (derived-mode-p 'prog-mode)) prefix)
          ((numberp prefix)
           (concat (if (> prefix 0) (geo-wrap-indent-prefix prefix) "") marker))
          ((stringp prefix)
           (let ((w (string-width prefix)))
             (if (and (> w 0) (string-blank-p prefix))
                 (concat (geo-wrap-indent-prefix w) marker)
               (concat prefix marker))))
          (t prefix))))

(advice-add 'visual-wrap--adjust-prefix :filter-return #'geo-wrap-marker)

(defun geo-code-wrap ()
  "Wrap long code lines at word boundaries, indented, with a ↳ marker."
  (setq-local word-wrap t
              wrap-prefix (propertize "↳ " 'face 'geo-faded))
  (visual-wrap-prefix-mode 1))

(add-hook 'prog-mode-hook #'geo-code-wrap)

(defun geo-detect-indent-tabs ()
  "Indent with tabs when most indented lines in the buffer already do."
  (save-excursion
    (goto-char (point-min))
    (let ((tabs 0) (spaces 0))
      (while (and (< (+ tabs spaces) 200)
                  (re-search-forward "^\\(?:\\(\t\\)\\|  \\)" nil t))
        (if (match-beginning 1) (setq tabs (1+ tabs)) (setq spaces (1+ spaces))))
      (when (> tabs spaces)
        (setq-local indent-tabs-mode t)))))

(add-hook 'prog-mode-hook #'geo-detect-indent-tabs -50)
(add-hook 'conf-mode-hook #'geo-detect-indent-tabs -50)

(defun meow-setup ()
  "Meow's QWERTY layout, from its documentation."
  (setq meow-cheatsheet-layout meow-cheatsheet-layout-qwerty)
  (meow-motion-define-key
   '("j" . meow-next)
   '("k" . meow-prev))
  (meow-leader-define-key
   '("1" . meow-digit-argument)
   '("2" . meow-digit-argument)
   '("3" . meow-digit-argument)
   '("4" . meow-digit-argument)
   '("5" . meow-digit-argument)
   '("6" . meow-digit-argument)
   '("7" . meow-digit-argument)
   '("8" . meow-digit-argument)
   '("9" . meow-digit-argument)
   '("0" . meow-digit-argument))
  (meow-normal-define-key
   '("0" . meow-expand-0)
   '("9" . meow-expand-9)
   '("8" . meow-expand-8)
   '("7" . meow-expand-7)
   '("6" . meow-expand-6)
   '("5" . meow-expand-5)
   '("4" . meow-expand-4)
   '("3" . meow-expand-3)
   '("2" . meow-expand-2)
   '("1" . meow-expand-1)
   '("-" . negative-argument)
   '(";" . meow-reverse)
   '("," . meow-inner-of-thing)
   '("." . meow-bounds-of-thing)
   '("[" . meow-beginning-of-thing)
   '("]" . meow-end-of-thing)
   '("a" . meow-append)
   '("A" . meow-open-below)
   '("b" . meow-back-word)
   '("B" . meow-back-symbol)
   '("c" . meow-change)
   '("d" . meow-delete)
   '("D" . meow-backward-delete)
   '("e" . meow-next-word)
   '("E" . meow-next-symbol)
   '("f" . meow-find)
   '("g" . meow-cancel-selection)
   '("G" . meow-grab)
   '("h" . meow-left)
   '("H" . meow-left-expand)
   '("i" . meow-insert)
   '("I" . meow-open-above)
   '("j" . meow-next)
   '("J" . meow-next-expand)
   '("k" . meow-prev)
   '("K" . meow-prev-expand)
   '("l" . meow-right)
   '("L" . meow-right-expand)
   '("m" . meow-join)
   '("n" . meow-search)
   '("o" . meow-block)
   '("O" . meow-to-block)
   '("p" . meow-yank)
   '("q" . meow-quit)
   '("r" . meow-replace)
   '("R" . meow-swap-grab)
   '("s" . meow-kill)
   '("t" . meow-till)
   '("u" . meow-undo)
   '("U" . meow-undo-in-selection)
   '("v" . meow-visit)
   '("w" . meow-mark-word)
   '("W" . meow-mark-symbol)
   '("x" . meow-line)
   '("X" . meow-goto-line)
   '("y" . meow-save)
   '("Y" . meow-sync-grab)
   '("z" . meow-pop-selection)
   '("'" . repeat)))

;; Declare special variable before lexical `let' so surround edits suppress
;; `iedit' mirror updates until all occurrences are processed.
(defvar iedit-updating)

(defun geo-embrace-everywhere (function)
  "Call FUNCTION across `iedit' occurrences, or at point/region and Beacon cursors."
  (if (and (bound-and-true-p iedit-mode)
           (bound-and-true-p iedit-occurrences-overlays))
      (let ((iedit-updating t)
            (orig-ov (iedit-find-current-occurrence-overlay))
            (was-active (region-active-p))
            (forward (>= (point) (or (mark t) (point))))
            (ovs (sort (copy-sequence iedit-occurrences-overlays)
                       (lambda (a b) (> (overlay-start a) (overlay-start b))))))
        (dolist (ov ovs)
          (when (overlay-buffer ov)
            (set-mark (overlay-start ov))
            (goto-char (overlay-end ov))
            (activate-mark)
            (funcall function)
            (when (and (region-active-p) (overlay-buffer ov))
              (move-overlay ov (region-beginning) (region-end)))))
        (if (and orig-ov (overlay-buffer orig-ov))
            (progn
              (if forward
                  (progn (set-mark (overlay-start orig-ov))
                         (goto-char (overlay-end orig-ov)))
                (set-mark (overlay-end orig-ov))
                (goto-char (overlay-start orig-ov)))
              (if was-active (activate-mark) (deactivate-mark)))
          (deactivate-mark)))
    (funcall function)
    (when (bound-and-true-p meow-beacon-mode)
      (meow--beacon-apply-command (lambda () (interactive) (funcall function))))))

(defun geo-embrace--resolve-pair (char)
  "Resolve CHAR to `(OPEN . CLOSE)' strings using `embrace--pairs-list'."
  (let ((struct (assoc-default char embrace--pairs-list)))
    (cond
     ((and struct (functionp (embrace-pair-struct-read-function struct)))
      (funcall (embrace-pair-struct-read-function struct)))
     (struct
      (cons (embrace-pair-struct-left struct)
            (embrace-pair-struct-right struct)))
     (t
      (let ((s (char-to-string char)))
        (cons s s))))))

(defun geo-embrace--multi-p ()
  "Return non-nil when `iedit-mode' or `meow-beacon-mode' is active."
  (or (and (bound-and-true-p iedit-mode)
           (bound-and-true-p iedit-occurrences-overlays))
      (bound-and-true-p meow-beacon-mode)))

(defun geo-embrace-add ()
  "Add a surrounding pair using `embrace', supporting Beacon and `iedit'."
  (interactive)
  (require 'embrace)
  (if (not (geo-embrace--multi-p))
      (call-interactively #'embrace-add)
    (let (mark-func pair)
      (unwind-protect
          (progn
            (unless (use-region-p)
              (embrace--show-unit-help-buffer)
              (setq mark-func (assoc-default (read-char "Semantic unit: ")
                                             embrace-semantic-units-alist))
              (unless (fboundp mark-func)
                (user-error "Unknown semantic unit")))
            (embrace--show-pair-help-buffer)
            (setq pair (geo-embrace--resolve-pair (read-char "Add pair: "))))
        (embrace--hide-help-buffer))
      (geo-embrace-everywhere
       (lambda ()
         (save-excursion
           (when mark-func
             (funcall mark-func))
           (let ((ov (make-overlay (region-beginning) (region-end) nil nil t)))
             (unwind-protect
                 (save-excursion
                   (goto-char (overlay-start ov))
                   (insert (car pair))
                   (goto-char (overlay-end ov))
                   (insert (cdr pair)))
               (delete-overlay ov)))))))))

(defun geo-embrace-delete ()
  "Delete a surrounding pair using `embrace', supporting Beacon and `iedit'."
  (interactive)
  (require 'embrace)
  (if (not (geo-embrace--multi-p))
      (call-interactively #'embrace-delete)
    (let (char)
      (unwind-protect
          (progn
            (embrace--show-pair-help-buffer)
            (setq char (read-char "Delete pair: ")))
        (embrace--hide-help-buffer))
      (geo-embrace-everywhere
       (lambda () (embrace--delete char nil))))))

(defun geo-embrace-change ()
  "Change a surrounding pair using `embrace', supporting Beacon and `iedit'."
  (interactive)
  (require 'embrace)
  (if (not (geo-embrace--multi-p))
      (call-interactively #'embrace-change)
    (let (del-char pair)
      (unwind-protect
          (progn
            (embrace--show-pair-help-buffer)
            (setq del-char (read-char "Delete pair: "))
            (setq pair (geo-embrace--resolve-pair (read-char "Insert pair: "))))
        (embrace--hide-help-buffer))
      (geo-embrace-everywhere
       (lambda ()
         (when-let* ((ov (embrace--delete del-char t)))
           (unwind-protect
               (save-excursion
                 (goto-char (overlay-start ov))
                 (insert (car pair))
                 (goto-char (overlay-end ov))
                 (insert (cdr pair)))
             (delete-overlay ov))))))))

(defun geo-embrace-markdown-hook ()
  "Add Markdown delimiter pairs to `embrace'."
  (dolist (pair '((?b "**" . "**")
                  (?i "*" . "*")
                  (?~ "~~" . "~~")
                  (?c "`" . "`")))
    (embrace-add-pair (car pair) (cadr pair) (cddr pair))))

(use-package embrace
  :commands (embrace-add embrace-delete embrace-change embrace-commander
             embrace-org-mode-hook embrace-ruby-mode-hook
             embrace-emacs-lisp-mode-hook)
  :hook ((org-mode . embrace-org-mode-hook)
         (markdown-mode . geo-embrace-markdown-hook)
         (gfm-mode . geo-embrace-markdown-hook)
         (ruby-ts-mode . embrace-ruby-mode-hook)
         (ruby-mode . embrace-ruby-mode-hook)
         (emacs-lisp-mode . embrace-emacs-lisp-mode-hook)))

(defconst geo-meow-superscript-digits "⁰¹²³⁴⁵⁶⁷⁸⁹"
  "Superscript digit glyphs indexed 0..9 for quiet Meow expand hints.")

(defconst geo-meow-subscript-digits "₀₁₂₃₄₅₆₇₈₉"
  "Subscript digit glyphs indexed 0..9 for quiet Meow indicators.")

(defun geo-meow-superscript-hints (&rest _)
  "Replace ASCII digit hint overlays in `meow--expand-overlays' with superscripts."
  (dolist (ov meow--expand-overlays)
    (when-let* ((disp (overlay-get ov 'display))
                ((stringp disp))
                ((> (length disp) 0))
                (ch (aref disp 0))
                ((<= ?0 ch ?9)))
      (let* ((face (get-text-property 0 'face disp))
             (rest (substring disp 1))
             (sup (propertize (string (aref geo-meow-superscript-digits (- ch ?0)))
                              'face face)))
        (overlay-put ov 'display (concat sup rest))))))

(defun geo-meow-map-digits (n table)
  "Format non-negative integer N using digit glyph TABLE."
  (apply #'string (mapcar (lambda (ch) (aref table (- ch ?0)))
                          (number-to-string n))))

(defun geo-meow-show-indicator (pos idx cnt)
  "Display Meow's search count at POS as a quiet gray superscript/subscript fraction."
  (goto-char pos)
  (goto-char (line-end-position))
  (let ((tag (format " %s╱%s"
                     (geo-meow-map-digits idx geo-meow-superscript-digits)
                     (geo-meow-map-digits cnt geo-meow-subscript-digits))))
    (if (= (point) (point-max))
        (let ((ov (make-overlay (point) (point))))
          (overlay-put ov 'after-string (propertize tag 'face 'meow-search-indicator))
          (setq meow--search-indicator-overlay ov))
      (let ((ov (make-overlay (point) (1+ (point)))))
        (overlay-put ov 'display (propertize (concat tag "\n") 'face 'meow-search-indicator))
        (setq meow--search-indicator-overlay ov)))))

(use-package meow
  :demand t
  :custom
  (meow-use-clipboard t)
  (meow-use-dynamic-face-color nil)
  (meow-cheatsheet-physical-layout meow-cheatsheet-physical-layout-ansi)
  (meow-expand-hint-remove-delay 1.5)
  (meow-expand-hint-counts
   '((word . 10) (line . 10) (block . 10) (find . 10) (till . 10) (symbol . 10)))
  (meow-keypad-describe-delay 0.4)
  :config
  (meow-setup)
  ;; Polygon progression state symbols (`○' normal, `△' insert, `◇' motion,
  ;; `⬠' keypad, `⬡' beacon) rendered from Noto Sans Math in `geoline'.
  (setq meow-replace-state-name-list
        '((normal . "○")
          (insert . "△")
          (motion . "◇")
          (keypad . "⬠")
          (beacon . "⬡"))
        meow--kbd-raise-sexp #'raise-sexp
        meow--kbd-join-sexp #'ignore
        meow-cursor-type-normal 'box
        meow-cursor-type-insert 'bar
        meow-cursor-type-motion 'hbar
        meow-cursor-type-keypad 'box
        meow-cursor-type-beacon 'box)
  (dolist (entry '((ghostel-mode . insert)
                   (agent-shell-mode . insert)
                   (eshell-mode . insert)
                   (dired-mode . motion)
                   (wdired-mode . normal)
                   (help-mode . motion)
                   (helpful-mode . motion)
                   (devdocs-mode . motion)
                   (Man-mode . motion)
                   (magit-mode . motion)
                   (org-agenda-mode . motion)
                   (eww-mode . motion)
                   (image-mode . motion)
                   (doc-view-mode . motion)
                   (pdf-view-mode . motion)
                   (nov-mode . motion)
                   (elfeed-search-mode . motion)
                   (elfeed-show-mode . motion)
                   (biblio-selection-mode . motion)
                   (geo-sheet-mode . motion)
                   (sqlite-mode . motion)
                   (geo-novel-organizer-mode . motion)
                   (geo-writing-report-mode . motion)
                   (geo-writing-history-mode . motion)
                   (wordnut-mode . motion)
                   (dictionary-mode . motion)
                   (binder-sidebar-mode . motion)))
    (add-to-list 'meow-mode-state-list entry))
  (meow-thing-register 'angle '(pair ("<") (">")) '(pair ("<") (">")))
  (add-to-list 'meow-char-thing-table '(?< . angle))
  (advice-add 'meow--highlight-num-positions-1 :after #'geo-meow-superscript-hints)
  (advice-add 'meow--show-indicator :override #'geo-meow-show-indicator)
  (meow-global-mode 1)
  (setq-default cursor-in-non-selected-windows 'hollow)
  (geo-quiet-faces))

(defun geo-tty-cursor-sequence (buffer)
  "Return the DECSCUSR escape sequence for BUFFER's current Meow state."
  (with-current-buffer buffer
    (cond ((bound-and-true-p meow-insert-mode) "\e[6 q") ; steady bar
          ((bound-and-true-p meow-motion-mode) "\e[4 q") ; steady hbar
          (t "\e[2 q"))))                                ; steady block

(defun geo-tty-update-cursor (&optional frame)
  "Sync the terminal cursor shape to Meow's state on TTY FRAME."
  (let* ((frame (if (framep frame) frame (selected-frame)))
         (tty (and (frame-live-p frame) (not (display-graphic-p frame)) (frame-terminal frame))))
    (when (and tty (terminal-live-p tty))
      (let ((seq (geo-tty-cursor-sequence (window-buffer (frame-selected-window frame)))))
        (unless (equal (terminal-parameter tty 'geo-tty-cursor) seq)
          (set-terminal-parameter tty 'geo-tty-cursor seq)
          (send-string-to-terminal seq tty))))))

(defun geo-tty-reset-cursor (&optional frame)
  "Restore the terminal's default cursor shape when closing a TTY FRAME."
  (let* ((frame (if (framep frame) frame (selected-frame)))
         (tty (and (frame-live-p frame) (not (display-graphic-p frame)) (frame-terminal frame))))
    (when (and tty (terminal-live-p tty))
      (set-terminal-parameter tty 'geo-tty-cursor nil)
      (send-string-to-terminal "\e[0 q" tty))))

(dolist (hook '(meow-insert-enter-hook meow-insert-exit-hook
                meow-normal-mode-hook meow-motion-mode-hook
                meow-keypad-mode-hook meow-beacon-mode-hook))
  (add-hook hook #'geo-tty-update-cursor))
(add-hook 'window-selection-change-functions #'geo-tty-update-cursor)
(add-hook 'window-buffer-change-functions #'geo-tty-update-cursor)
(add-hook 'after-make-frame-functions #'geo-tty-update-cursor)
(add-hook 'delete-frame-functions #'geo-tty-reset-cursor)
(add-hook 'kill-emacs-hook #'geo-tty-reset-cursor)

(electric-pair-mode 1)
(delete-selection-mode 1)
(global-so-long-mode 1)

(use-package meow-tree-sitter
  :after meow
  :demand t
  :config
  (meow-tree-sitter-register-defaults))

(use-package move-text
  :commands (move-text-up move-text-down))

(defun geo-selected-text ()
  "Return the active single-line Meow selection text, or nil."
  (when (use-region-p)
    (let ((text (buffer-substring-no-properties (region-beginning) (region-end))))
      (unless (or (string-empty-p text) (string-search "\n" text))
        text))))

;;; Avy remote actions (Karthinks-style dispatch without leaving point)
(defun geo-avy-action-embark (pt)
  "Run `embark-act' on the target at PT, preserving window unless action switched buffers."
  (let* ((orig-win (cdr (ring-ref avy-ring 0)))
         (orig-buf (and (window-live-p orig-win) (window-buffer orig-win))))
    (unwind-protect
        (save-excursion
          (goto-char pt)
          (embark-act))
      (when (and (window-live-p orig-win)
                 (eq (window-buffer (selected-window)) orig-buf))
        (select-window orig-win))))
  t)

(defun geo-avy-action-copy-sexp (pt)
  "Copy the sexp or symbol at PT to the kill ring without moving point."
  (save-excursion
    (goto-char pt)
    (let ((bounds (or (bounds-of-thing-at-point 'sexp)
                      (bounds-of-thing-at-point 'symbol))))
      (when bounds
        (kill-ring-save (car bounds) (cdr bounds))
        (message "Copied %s" (buffer-substring-no-properties (car bounds) (cdr bounds))))))
  (select-window (cdr (ring-ref avy-ring 0)))
  t)

(defun geo-avy-action-teleport-sexp (pt)
  "Move the sexp or symbol at PT directly to point, replacing any active selection."
  (let (text)
    (save-excursion
      (goto-char pt)
      (let ((bounds (or (bounds-of-thing-at-point 'sexp)
                        (bounds-of-thing-at-point 'symbol))))
        (when bounds
          (setq text (delete-and-extract-region (car bounds) (cdr bounds))))))
    (select-window (cdr (ring-ref avy-ring 0)))
    (when text
      (when (region-active-p)
        (delete-region (region-beginning) (region-end)))
      (insert text)))
  t)

(defun geo-avy-action-kill-sexp (pt)
  "Kill the sexp or symbol at PT without moving point."
  (save-excursion
    (goto-char pt)
    (let ((bounds (or (bounds-of-thing-at-point 'sexp)
                      (bounds-of-thing-at-point 'symbol))))
      (when bounds
        (kill-region (car bounds) (cdr bounds)))))
  (select-window (cdr (ring-ref avy-ring 0)))
  t)

(defun geo-avy-action-kill-line (pt)
  "Kill the whole line at PT without moving point."
  (save-excursion
    (goto-char pt)
    (kill-whole-line))
  (select-window (cdr (ring-ref avy-ring 0)))
  t)

(defun geo-avy-action-yank (pt)
  "Yank line at PT to point, replacing any active Meow selection."
  (let (text)
    (save-excursion
      (goto-char pt)
      (let* ((beg (line-beginning-position))
             (end (if (region-active-p)
                      (line-end-position)
                    (min (point-max) (1+ (line-end-position))))))
        (setq text (buffer-substring-no-properties beg end))
        (kill-new text)))
    (select-window (cdr (ring-ref avy-ring 0)))
    (when text
      (when (region-active-p)
        (delete-region (region-beginning) (region-end)))
      (insert text)))
  t)

(defun geo-avy-action-select-to (pt)
  "Create a Meow selection from the Avy origin point to PT (same buffer)."
  (let* ((entry (ring-ref avy-ring 0))
         (orig-marker (car entry))
         (orig-win (cdr entry))
         (orig-buf (and (markerp orig-marker) (marker-buffer orig-marker)))
         (orig-pt (and orig-buf (marker-position orig-marker))))
    (if (and orig-pt (eq orig-buf (current-buffer)))
        (let* ((backward (< pt orig-pt))
               (beg (min orig-pt pt))
               (end (if backward orig-pt (min (point-max) (1+ pt)))))
          (when (window-live-p orig-win)
            (select-window orig-win))
          (meow--select (meow--make-selection '(expand . char) beg end) t backward))
      (goto-char pt)))
  t)

(defun geo-avy-action-mark (pt)
  "Mark the target at PT as an active Meow selection registered in history."
  (avy-action-mark pt)
  (when (region-active-p)
    (meow--select (meow--make-selection '(expand . char)
                                        (region-beginning)
                                        (region-end))
                  t))
  t)

(use-package avy
  :commands (avy-goto-char-timer avy-goto-line avy-resume)
  :custom
  (avy-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l))
  (avy-all-windows t)
  (avy-background t)
  (avy-timeout-seconds 0.35)
  (avy-dispatch-alist
   '((?. . geo-avy-action-embark)
     (?y . geo-avy-action-yank)
     (?w . geo-avy-action-copy-sexp)
     (?t . geo-avy-action-teleport-sexp)
     (?x . geo-avy-action-kill-sexp)
     (?X . geo-avy-action-kill-line)
     (?m . geo-avy-action-mark)
     (?v . geo-avy-action-select-to))))

(defun geo-expreg-expand ()
  "Expand selection by tree-sitter AST node, registering with Meow history and Beacon."
  (interactive)
  (expreg-expand)
  (when (region-active-p)
    (meow--select (meow--make-selection '(expand . char)
                                        (region-beginning)
                                        (region-end))
                  t (< (point) (mark))))
  (when (bound-and-true-p meow-beacon-mode)
    (meow--beacon-apply-command #'expreg-expand)))

(defun geo-expreg-contract ()
  "Contract selection by tree-sitter AST node, syncing with Meow and Beacon."
  (interactive)
  (expreg-contract)
  (if (region-active-p)
      (meow--select (meow--make-selection '(expand . char)
                                          (region-beginning)
                                          (region-end))
                    t (< (point) (mark)))
    (meow--cancel-selection))
  (when (bound-and-true-p meow-beacon-mode)
    (meow--beacon-apply-command #'expreg-contract)))

(use-package expreg
  :commands (expreg-expand expreg-contract))

(defun geo-iedit-dwim (&optional arg)
  "Toggle `iedit-mode', exiting Beacon first and selecting the active occurrence.
With prefix ARG, restrict occurrences to the current defun."
  (interactive "P")
  (when (bound-and-true-p meow-beacon-mode)
    (meow-beacon-mode -1))
  (if arg
      (iedit-mode 0)
    (call-interactively #'iedit-mode))
  (when (and (bound-and-true-p iedit-mode)
             (fboundp 'iedit-find-current-occurrence-overlay))
    (when-let* ((ov (iedit-find-current-occurrence-overlay)))
      (meow--select (meow--make-selection '(expand . char)
                                          (overlay-start ov)
                                          (overlay-end ov))
                    t))))

(defun geo-iedit-defun ()
  "Start `iedit-mode' restricted to the current defun."
  (interactive)
  (geo-iedit-dwim t))

(use-package iedit
  :commands (iedit-mode geo-iedit-dwim geo-iedit-defun)
  :custom
  (iedit-toggle-key-default nil))

(use-package goto-last-change
  :commands (goto-last-change goto-last-change-reverse))

(defun geo-cancel-selection-before-jump (&rest _)
  "Clear any active Meow selection before jumping across the buffer."
  (when (region-active-p)
    (meow-cancel-selection)))

(dolist (fn '(better-jumper-jump-backward better-jumper-jump-forward
              goto-last-change goto-last-change-reverse))
  (advice-add fn :before #'geo-cancel-selection-before-jump))

(use-package better-jumper
  :demand t
  :custom
  (better-jumper-context 'window)
  (better-jumper-use-evil-jump-advice nil)
  :config
  (defun geo-better-jumper-set (&rest _)
    "Record point in `better-jumper' before a major jump."
    (unless (minibufferp)
      (better-jumper-set-jump)))
  (dolist (fn '(xref-find-definitions xref-find-references
                consult-ripgrep consult-line consult-imenu consult-outline
                avy-goto-char-timer avy-goto-line
                meow-visit meow-search meow-goto-line
                beginning-of-buffer end-of-buffer
                geo-project-goto-todos citar-open-notes))
    (advice-add fn :before #'geo-better-jumper-set))
  (better-jumper-mode 1))

(use-package which-key
  :demand t
  :custom
  (which-key-idle-delay 0.35)
  (which-key-sort-order 'which-key-key-order-alpha)
  (which-key-add-column-padding 3)
  (which-key-max-description-length 32)
  (which-key-min-display-lines 3)
  (which-key-separator "  ·  ")
  (which-key-prefix-prefix "+ ")
  (which-key-show-prefix 'top)
  (which-key-allow-imprecise-window-fit nil)
  (which-key-side-window-max-height 0.35)
  :hook (which-key-init-buffer . geo-dense-line-spacing)
  :config
  (add-to-list 'which-key-replacement-alist
               '((nil . "\\`meow-digit-argument\\'") . t))
  (which-key-mode 1))

(defun geo-escape-quits-read (char)
  "Quit when CHAR, a key just read, is Esc; otherwise return CHAR."
  (if (memq char '(?\e escape)) (signal 'quit nil) char))

(advice-add 'read-char-exclusive :filter-return #'geo-escape-quits-read)
(advice-add 'read-char :filter-return #'geo-escape-quits-read)

(defun geo-escape-quits-events (fn &rest args)
  "Call FN with ARGS, quitting when Esc is read as an event."
  (advice-add 'read-event :filter-return #'geo-escape-quits-read)
  (unwind-protect (apply fn args)
    (advice-remove 'read-event #'geo-escape-quits-read)))

(with-eval-after-load 'ox
  (advice-add 'org-export--dispatch-action :around #'geo-escape-quits-events))

(defun geo-escape-insert ()
  "Close the completion popup and return to normal state."
  (interactive)
  (when (and (boundp 'corfu-auto--timer) (timerp corfu-auto--timer))
    (cancel-timer corfu-auto--timer))
  (when (bound-and-true-p completion-in-region-mode)
    (corfu-quit))
  (when (meow-insert-mode-p)
    (meow-insert-exit)))

(defun geo-escape-normal ()
  "Cancel the selection, exit `iedit-mode', or close popups."
  (interactive)
  (cond ((bound-and-true-p completion-in-region-mode) (corfu-quit))
        ((region-active-p) (meow-cancel-selection))
        ((bound-and-true-p iedit-mode) (iedit-mode -1))
        ((and (fboundp 'eldoc-box-quit-frame)
              (bound-and-true-p eldoc-box--frame)
              (frame-visible-p eldoc-box--frame))
         (eldoc-box-quit-frame))
        ((geo-close-popups))))

(defun geo-escape-motion ()
  "Leave the tool buffer shown in this window."
  (interactive)
  (cond ((bound-and-true-p completion-in-region-mode) (corfu-quit))
        ((and (derived-mode-p 'dired-mode) (fboundp 'dirvish-curr) (dirvish-curr))
         (dirvish-quit))
        ((derived-mode-p 'org-agenda-mode) (org-agenda-quit))
        ((derived-mode-p 'elfeed-show-mode) (elfeed-kill-buffer))
        ((derived-mode-p 'elfeed-search-mode) (elfeed-search-quit-window))
        ((region-active-p) (meow-cancel-selection))
        (t (quit-window))))

(keymap-set meow-insert-state-keymap "<escape>" #'geo-escape-insert)
(keymap-set meow-normal-state-keymap "<escape>" #'geo-escape-normal)
(keymap-set meow-motion-state-keymap "<escape>" #'geo-escape-motion)

(define-key function-key-map [escape] nil)
(keymap-global-set "<escape>" #'keyboard-quit)
(dolist (map (list minibuffer-local-map read-expression-map))
  (keymap-set map "<escape>" #'abort-minibuffers))
(keymap-set isearch-mode-map "<escape>" #'isearch-cancel)

(with-eval-after-load 'embark
  (keymap-set embark-general-map "<escape>" #'abort-recursive-edit))

(with-eval-after-load 'transient
  (keymap-set transient-map "<escape>" #'transient-quit-one))

(defun geo-fold-toggle ()
  "Toggle the fold at point according to the active mode."
  (interactive)
  (cond ((derived-mode-p 'org-mode) (org-cycle))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-cycle))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (unless (treesit-fold-toggle)
           (when (bound-and-true-p outline-minor-mode)
             (ignore-errors (outline-cycle)))))
        ((bound-and-true-p outline-minor-mode) (ignore-errors (outline-cycle)))
        ((bound-and-true-p hs-minor-mode) (hs-toggle-hiding))))

(defun geo-fold-close ()
  "Close the fold at point according to the active mode."
  (interactive)
  (cond ((derived-mode-p 'org-mode) (org-fold-hide-subtree))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-hide-subtree))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (unless (treesit-fold-close)
           (when (bound-and-true-p outline-minor-mode)
             (ignore-errors (outline-hide-subtree)))))
        ((bound-and-true-p outline-minor-mode) (ignore-errors (outline-hide-subtree)))
        ((bound-and-true-p hs-minor-mode) (hs-hide-block))))

(defun geo-fold-open ()
  "Open the fold at point according to the active mode."
  (interactive)
  (cond ((derived-mode-p 'org-mode) (org-fold-show-subtree))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-show-subtree))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (unless (treesit-fold-open)
           (when (bound-and-true-p outline-minor-mode)
             (ignore-errors (outline-show-subtree)))))
        ((bound-and-true-p outline-minor-mode) (ignore-errors (outline-show-subtree)))
        ((bound-and-true-p hs-minor-mode) (hs-show-block))))

(defun geo-fold-toggle-all ()
  "Toggle all folds in the current buffer, or step back a cell in an Org table."
  (interactive)
  (cond ((derived-mode-p 'org-mode)
         (if (org-at-table-p) (org-table-previous-field) (org-shifttab)))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-shifttab))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (if (treesit-fold--overlays-in 'invisible 'treesit-fold)
             (treesit-fold-open-all)
           (treesit-fold-close-all)))
        ((bound-and-true-p outline-minor-mode) (outline-cycle-buffer))
        ((bound-and-true-p hs-minor-mode) (hs-toggle-all))))

(defun geo-fold-open-all ()
  "Open all folds in the current buffer according to the active mode."
  (interactive)
  (cond ((derived-mode-p 'org-mode) (org-fold-show-all))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-show-all))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (treesit-fold-open-all))
        ((bound-and-true-p outline-minor-mode) (outline-show-all))
        ((bound-and-true-p hs-minor-mode) (hs-show-all))))

(defun geo-fold-close-all ()
  "Close all folds in the current buffer according to the active mode."
  (interactive)
  (cond ((derived-mode-p 'org-mode) (org-overview))
        ((derived-mode-p 'markdown-mode 'gfm-mode) (markdown-hide-body))
        ((and (bound-and-true-p treesit-fold-mode) (treesit-fold-ready-p))
         (treesit-fold-close-all))
        ((bound-and-true-p outline-minor-mode) (outline-hide-body))
        ((bound-and-true-p hs-minor-mode) (hs-hide-all))))

(defun geo-org-structural-p ()
  "Return non-nil when point is on an Org heading, list item, or table."
  (and (derived-mode-p 'org-mode)
       (or (org-at-heading-p) (org-at-item-p) (org-at-table-p))))

(defun geo-move-up ()
  "Move the structural element or line(s) up."
  (interactive)
  (if (and (not (use-region-p)) (geo-org-structural-p))
      (org-metaup)
    (call-interactively #'move-text-up)))

(defun geo-move-down ()
  "Move the structural element or line(s) down."
  (interactive)
  (if (and (not (use-region-p)) (geo-org-structural-p))
      (org-metadown)
    (call-interactively #'move-text-down)))

(defun geo-indent-shift (delta)
  "Shift the selected lines (or current line) by DELTA columns, keeping mark active."
  (let* ((active (use-region-p))
         (beg (save-excursion
                (goto-char (if active (region-beginning) (point)))
                (line-beginning-position)))
         (end (save-excursion
                (goto-char (if active (region-end) (point)))
                (if (and active (bolp) (> (point) beg))
                    (point)
                  (line-beginning-position 2)))))
    (indent-rigidly beg end delta)
    (when active
      (setq deactivate-mark nil))))

(defun geo-indent-right ()
  "Move Org heading/item/table column right, or indent by `tab-width'."
  (interactive)
  (if (and (not (use-region-p)) (geo-org-structural-p))
      (org-metaright)
    (geo-indent-shift tab-width)))

(defun geo-indent-left ()
  "Move Org heading/item/table column left, or dedent by `tab-width'."
  (interactive)
  (if (and (not (use-region-p)) (geo-org-structural-p))
      (org-metaleft)
    (geo-indent-shift (- tab-width))))

(defun geo-next-defun ()
  "Jump to the start of the next function or Org heading."
  (interactive)
  (if (derived-mode-p 'org-mode)
      (org-next-visible-heading 1)
    (beginning-of-defun -1)))

(defun geo-prev-defun ()
  "Jump to the start of the previous function or Org heading."
  (interactive)
  (if (derived-mode-p 'org-mode)
      (org-previous-visible-heading 1)
    (beginning-of-defun 1)))
