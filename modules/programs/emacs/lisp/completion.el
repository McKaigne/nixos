;;; completion.el -*- lexical-binding: t -*-

;;; Minibuffer & Vertico

(setq enable-recursive-minibuffers t
      read-extended-command-predicate #'command-completion-default-include-p
      completion-ignore-case t
      read-buffer-completion-ignore-case t
      read-file-name-completion-ignore-case t
      tab-always-indent 'complete
      text-mode-ispell-word-completion nil)

(use-package vertico
  :demand t
  :custom
  (vertico-cycle t)
  (vertico-count 14)
  :config
  (keymap-set vertico-map "<escape>" #'abort-minibuffers)
  (vertico-mode 1))

(defun geo-prompt-marker ()
  "Put an accent Codicon chevron before the minibuffer prompt."
  (overlay-put (make-overlay (point-min) (point-min)) 'before-string
               (if (fboundp 'nerd-icons-codicon)
                   (concat (nerd-icons-codicon "nf-cod-chevron_right"
                                               :face 'geo-salient :v-adjust 0.0)
                           " ")
                 (propertize "› " 'face 'geo-salient))))

(add-hook 'minibuffer-setup-hook #'geo-prompt-marker)

(use-package vertico-directory
  :after vertico
  :bind (:map vertico-map
         ("RET" . vertico-directory-enter)
         ("DEL" . vertico-directory-delete-char)
         ("M-DEL" . vertico-directory-delete-word))
  :hook (rfn-eshadow-update-overlay . vertico-directory-tidy))

(use-package vertico-repeat
  :after vertico
  :hook (minibuffer-setup . vertico-repeat-save))

(use-package orderless
  :demand t
  :custom
  (completion-styles '(orderless basic))
  (completion-category-defaults nil)
  (completion-category-overrides '((file (styles orderless partial-completion))
                                   (project-file (styles orderless partial-completion))
                                   (eglot (styles orderless))
                                   (eglot-capf (styles orderless)))))

(use-package marginalia
  :demand t
  :config
  (marginalia-mode 1))

(use-package nerd-icons-completion
  :after marginalia
  :demand t
  :hook (marginalia-mode . nerd-icons-completion-marginalia-setup)
  :config
  (nerd-icons-completion-mode 1))

(use-package consult
  :defer 0.3
  :custom
  (consult-narrow-key "<")
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
  (register-preview-function #'consult-register-format)
  :config
  (advice-add #'register-preview :override #'consult-register-window)
  (setq consult-buffer-list-function
        (lambda ()
          (if (bound-and-true-p tabspaces-mode)
              (tabspaces-local-buffer-list)
            (buffer-list))))
  (consult-customize consult-ripgrep consult-git-grep consult-grep
                     consult-bookmark consult-recent-file
                     :preview-key '(:debounce 0.3 any)))

(use-package embark
  :commands (embark-act embark-dwim embark-bindings))

(use-package consult-dir
  :bind (:map minibuffer-local-map
         ("C-x C-d" . consult-dir)
         ("C-x C-j" . consult-dir-jump-file)))

(use-package embark-consult
  :after (embark consult)
  :hook (embark-collect-mode . consult-preview-at-point-mode))

(use-package wgrep
  :commands (wgrep-change-to-wgrep-mode)
  :custom
  (wgrep-auto-save-buffer t)
  (wgrep-enable-key "e")
  :config
  (with-eval-after-load 'grep
    (keymap-set grep-mode-map "e" #'wgrep-change-to-wgrep-mode))
  (advice-add 'wgrep-change-to-wgrep-mode :after
              (lambda (&rest _)
                (when (bound-and-true-p meow-motion-mode)
                  (meow-normal-mode 1))))
  (dolist (fn '(wgrep-finish-edit wgrep-abort-changes))
    (advice-add fn :after
                (lambda (&rest _)
                  (when (bound-and-true-p meow-normal-mode)
                    (meow-motion-mode 1))))))

(use-package corfu
  :demand t
  :bind ("M-/" . completion-at-point)
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-auto-prefix 2)
  (corfu-count 12)
  (corfu-scroll-margin 4)
  (corfu-cycle t)
  (corfu-preselect 'valid)
  (corfu-preview-current nil)
  (corfu-on-exact-match nil)
  (corfu-left-margin-width 0.5)
  (corfu-right-margin-width 1.0)
  (corfu-border-width 1)
  (global-corfu-modes '((not erc-mode circe-mode help-mode gud-mode) t))
  :config
  (keymap-set corfu-map "<escape>" #'geo-escape-insert)
  (keymap-set corfu-map "TAB" #'corfu-next)
  (keymap-set corfu-map "<tab>" #'corfu-next)
  (keymap-set corfu-map "S-TAB" #'corfu-previous)
  (keymap-set corfu-map "<backtab>" #'corfu-previous)
  (defun geo-corfu-move-to-minibuffer ()
    "Move the active Corfu completion list into the minibuffer."
    (interactive)
    (pcase completion-in-region--data
      (`(,beg ,end ,table ,pred ,extras)
       (let ((completion-extra-properties extras)
             completion-cycle-threshold completion-cycling)
         (consult-completion-in-region beg end table pred)))))
  (keymap-set corfu-map "M-m" #'geo-corfu-move-to-minibuffer)
  (add-to-list 'corfu-continue-commands #'geo-corfu-move-to-minibuffer)
  (add-hook 'before-save-hook #'corfu-quit)
  (setq corfu--gtk-resize-child-frames 'resize-mode)
  (setf (alist-get 'inhibit-double-buffering corfu--frame-parameters) nil
        (alist-get 'alpha-background corfu--frame-parameters) geo-popup-alpha
        (alist-get 'internal-border-width corfu--frame-parameters) 1
        (alist-get 'child-frame-border-width corfu--frame-parameters) 1)
  (defun geo-corfu-pad-width (res)
    "Add 2 columns of width headroom for wide Nerd Font icons without growing `corfu--width'."
    (pcase-let ((`(,pw ,width ,lines) res))
      (let ((padded (min (+ width 2) corfu-max-width (- (frame-width) 4))))
        (list pw padded lines))))
  (defun geo-corfu-on-insert-exit ()
    "Cancel pending auto-completion and close Corfu when leaving Insert state."
    (when (and (boundp 'corfu-auto--timer) (timerp corfu-auto--timer))
      (cancel-timer corfu-auto--timer))
    (when (bound-and-true-p completion-in-region-mode)
      (corfu-quit)))
  (add-hook 'meow-insert-exit-hook #'geo-corfu-on-insert-exit)
  (with-eval-after-load 'corfu-auto
    (advice-add 'corfu-auto--post-command :before-while
                (lambda ()
                  (or (not (bound-and-true-p meow-mode))
                      (meow-insert-mode-p)))))
  (defun geo-corfu-match-fringe (frame)
    "Keep Corfu child frame fringes blended into `corfu-default'."
    (when (frame-live-p frame)
      (let ((bg (face-attribute 'corfu-default :background nil 'default)))
        (unless (equal (face-attribute 'fringe :background frame 'default) bg)
          (set-face-background 'fringe bg frame))))
    frame)
  (advice-add 'corfu--format-candidates :filter-return #'geo-corfu-pad-width)
  (advice-add 'corfu--make-frame :filter-return #'geo-corfu-match-fringe)
  (global-corfu-mode 1))

(use-package corfu-history
  :after corfu
  :demand t
  :config
  (corfu-history-mode 1)
  (with-eval-after-load 'savehist
    (add-to-list 'savehist-additional-variables 'corfu-history)))

(defun geo-corfu-popupinfo-area (ps)
  "Place the info popup flush beside `corfu--frame' with identical outer height.
PS is the requested (WIDTH . HEIGHT) pixel size."
  (pcase-let* ((border (if (display-graphic-p corfu--frame) corfu-border-width 0))
               (parent (frame-parent corfu--frame))
               (pfw (frame-pixel-width parent))
               (`(,cfx ,cfy ,cfw ,cfh) (frame-parameter corfu--frame 'corfu--geometry))
               (total-cfw (+ cfw (* 2 border)
                             (or (frame-parameter corfu--frame 'left-fringe) 0)
                             (or (frame-parameter corfu--frame 'right-fringe) 0)))
               (cw (default-font-width))
               (min-w (* cw corfu-popupinfo-min-width))
               (max-w (* cw corfu-popupinfo-max-width))
               (want-w (min (max (car ps) min-w) max-w))
               (right-x (+ cfx total-cfw (- border)))
               (avail-r (- pfw right-x (* 2 border)))
               (avail-l (- cfx (* 2 border))))
    (if (or (>= avail-r min-w) (>= avail-r avail-l))
        (let ((w (max (* cw 12) (min want-w avail-r))))
          (list right-x cfy w cfh 'right))
      (let* ((w (max (* cw 12) (min want-w avail-l)))
             (left-x (max 0 (- cfx w border))))
        (list left-x cfy w cfh 'left)))))

(use-package corfu-popupinfo
  :after corfu
  :demand t
  :custom
  (corfu-popupinfo-delay '(0.4 . 0.2))
  (corfu-popupinfo-direction '(right left))
  (corfu-popupinfo-max-width 80)
  (corfu-popupinfo-max-height 12)
  (corfu-popupinfo-hide nil)
  :bind (:map corfu-popupinfo-map
         ("M-n" . corfu-popupinfo-scroll-up)
         ("M-p" . corfu-popupinfo-scroll-down)
         ("M-d" . corfu-popupinfo-documentation)
         ("M-t" . corfu-popupinfo-toggle))
  :config
  (setf (alist-get 'left-fringe-width corfu-popupinfo--buffer-parameters) 0
        (alist-get 'right-fringe-width corfu-popupinfo--buffer-parameters) 0)
  (advice-add 'corfu-popupinfo--area :override #'geo-corfu-popupinfo-area)
  (corfu-popupinfo-mode 1))

(use-package nerd-icons-corfu
  :after corfu
  :demand t
  :config
  (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

(use-package cape
  :demand t
  :config
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-elisp-block)
  (add-hook 'completion-at-point-functions #'cape-keyword)
  (add-hook 'completion-at-point-functions #'cape-dabbrev 90)
  (advice-add 'eglot-completion-at-point :around #'cape-wrap-buster)
  (advice-add 'eglot-completion-at-point :around #'cape-wrap-nonexclusive)
  (advice-add 'comint-completion-at-point :around #'cape-wrap-nonexclusive)
  (advice-add 'pcomplete-completions-at-point :around #'cape-wrap-nonexclusive))

(use-package yasnippet
  :defer 0.3
  :commands (yas-global-mode yas-minor-mode yas-expand)
  :config
  (yas-global-mode 1))
