;;; tools.el -*- lexical-binding: t -*-

;;; Terminal (Ghostel)

(setq ghostel-module-directory geo-ghostel-module-directory
      ghostel-module-auto-install nil)

(defvar geo--ghostel-syncing nil
  "Non-nil while syncing Ghostel input mode and Meow state.")

(defun geo-ghostel-on-insert-enter ()
  "Switch Ghostel to live terminal input and bar cursor in Meow insert state."
  (when (and (not geo--ghostel-syncing) (derived-mode-p 'ghostel-mode))
    (let ((geo--ghostel-syncing t))
      (when (fboundp 'ghostel--terminal-input-mode-p)
        (unless (ghostel--terminal-input-mode-p)
          (ghostel-semi-char-mode)))
      (when (fboundp 'meow--update-cursor)
        (meow--update-cursor)))))

(defun geo-ghostel-on-insert-exit ()
  "Switch Ghostel to read-only Emacs mode outside Meow insert state."
  (when (and (not geo--ghostel-syncing) (derived-mode-p 'ghostel-mode))
    (let ((geo--ghostel-syncing t))
      (when (fboundp 'ghostel--terminal-input-mode-p)
        (when (ghostel--terminal-input-mode-p)
          (ghostel-emacs-mode)))
      (when (fboundp 'meow--update-cursor)
        (meow--update-cursor)))))

(defun geo-ghostel-on-readonly-enter ()
  "Exit Meow insert state if Ghostel enters read-only mode externally."
  (when (and (not geo--ghostel-syncing)
             (derived-mode-p 'ghostel-mode)
             (bound-and-true-p meow-insert-mode))
    (let ((geo--ghostel-syncing t))
      (meow--switch-state 'normal))))

(defun geo-ghostel-sync-cursor (&rest _)
  "Keep Meow's state-derived cursor shape authoritative inside Ghostel."
  (when (and (derived-mode-p 'ghostel-mode)
             (bound-and-true-p meow-mode)
             (fboundp 'meow--update-cursor))
    (meow--update-cursor)))

(use-package ghostel
  :commands (ghostel ghostel-project ghostel-create)
  :custom
  (ghostel-ignore-cursor-change t)
  (ghostel-readonly-fast-exit nil)
  (ghostel-readonly-default-mode 'emacs)
  (ghostel-keymap-exceptions
   '("C-c" "C-x" "C-u" "C-h" "M-x" "M-:" "C-\\"
     "C-." "M-SPC" "M-<up>" "M-<down>" "M-<left>" "M-<right>"))
  :config
  (keymap-set ghostel-mode-map "M-SPC" #'meow-keypad)
  (add-hook 'ghostel-mode-hook
            (lambda ()
              (setq-local line-spacing 0)
              (add-hook 'meow-insert-enter-hook #'geo-ghostel-on-insert-enter nil t)
              (add-hook 'meow-insert-exit-hook #'geo-ghostel-on-insert-exit nil t)
              (when (bound-and-true-p meow-mode)
                (if (bound-and-true-p meow-insert-mode)
                    (geo-ghostel-on-insert-enter)
                  (geo-ghostel-on-insert-exit)))))
  (add-hook 'ghostel-readonly-enter-hook #'geo-ghostel-on-readonly-enter)
  (advice-add 'ghostel--enter-readonly-state :after #'geo-ghostel-sync-cursor)
  (advice-add 'ghostel--leave-readonly-state :after #'geo-ghostel-sync-cursor)
  (add-hook 'ghostel-exit-functions #'geo-terminal-popup-exit))

(defvar-local geo-terminal-popup nil)
(defvar-local geo-terminal-popup-origin nil)

(defvar geo-terminal-popup-action
  '((display-buffer-reuse-window display-buffer-in-side-window)
    (side . bottom) (slot . 0) (window-height . 0.3)))

(defun geo-terminal-root ()
  "Return the project root, or `default-directory' outside a project."
  (if-let* ((project (project-current))) (project-root project) default-directory))

(defun geo-terminal-popup-name ()
  "Return the popup terminal's buffer name for the current project."
  (format "*ghostel-popup: %s*"
          (if-let* ((project (project-current))) (project-name project) "main")))

(defun geo-terminal-popup-windows ()
  "Return the windows of this frame showing a popup terminal."
  (seq-filter (lambda (window)
                (buffer-local-value 'geo-terminal-popup (window-buffer window)))
              (window-list nil 'nomini)))

(defun geo-terminal-enter-insert ()
  "Put the selected terminal in insert state."
  (when (and (bound-and-true-p meow-mode) (not (meow-insert-mode-p)))
    (meow--switch-state 'insert)))

(defun geo-terminal-return-to (window)
  "Select WINDOW if it still exists, else any ordinary window."
  (select-window
   (if (window-live-p window)
       window
     (or (get-mru-window nil nil t) (frame-first-window)))))

(defun geo-terminal-popup-close ()
  "Hide every popup terminal in this frame and return to where it was opened."
  (let (origin)
    (dolist (window (geo-terminal-popup-windows))
      (setq origin (or origin (buffer-local-value 'geo-terminal-popup-origin
                                                  (window-buffer window))))
      (when (window-live-p window)
        (quit-restore-window window 'bury)))
    (geo-terminal-return-to origin)))

(defun geo-terminal-popup-exit (buffer _event)
  "Return focus to the popup's origin when its shell in BUFFER exits."
  (when (buffer-local-value 'geo-terminal-popup buffer)
    (let ((origin (buffer-local-value 'geo-terminal-popup-origin buffer)))
      (run-at-time 0 nil #'geo-terminal-return-to origin))))

(defun geo-terminal-toggle (&optional recreate)
  "Toggle a terminal popup in the project root.
With RECREATE, start a fresh terminal in place of the old one."
  (interactive "P")
  (if (and (geo-terminal-popup-windows) (not recreate))
      (geo-terminal-popup-close)
    (when (geo-terminal-popup-windows)
      (geo-terminal-popup-close))
    (let* ((origin (selected-window))
           (name (geo-terminal-popup-name))
           (buffer (get-buffer name)))
      (when (and recreate (buffer-live-p buffer))
        (let ((kill-buffer-query-functions nil))
          (kill-buffer buffer))
        (setq buffer nil))
      (unless (buffer-live-p buffer)
        (let ((default-directory (geo-terminal-root)))
          (setq buffer (ghostel-create name geo-terminal-popup-action)))
        (with-current-buffer buffer
          (setq geo-terminal-popup t)))
      (with-current-buffer buffer
        (setq geo-terminal-popup-origin origin))
      (select-window (or (get-buffer-window buffer)
                         (display-buffer buffer geo-terminal-popup-action)))
      (geo-terminal-enter-insert))))

(defun geo-terminal-here (&optional here)
  "Open a terminal in this window, in the project root.
With HERE, open it in `default-directory' instead."
  (interactive "P")
  (if (or here (not (project-current)))
      (ghostel)
    (ghostel-project))
  (geo-terminal-enter-insert))

(defun geo-agent-shell-dot-subdir (subdir)
  "Keep `agent-shell' state under `geo-state-directory', not inside repos."
  (geo-state-file (file-name-concat "agent-shell" subdir)))

(use-package agent-shell
  :commands (agent-shell
             agent-shell-toggle
             agent-shell-new-shell
             agent-shell-send-dwim
             agent-shell-send-region
             agent-shell-send-file
             agent-shell-prompt-compose
             agent-shell-set-session-model
             agent-shell-set-session-mode
             agent-shell-set-session-thought-level
             agent-shell-interrupt)
  :custom
  (agent-shell-antigravity-acp-command '("agy" "acp"))
  (agent-shell-antigravity-authentication '((:none . t)))
  (agent-shell-agent-configs
   (list #'agent-shell-antigravity-make-agent-config
         #'agent-shell-anthropic-make-claude-code-config
         #'agent-shell-openai-make-codex-config))
  (agent-shell-preferred-agent-config 'antigravity)
  (agent-shell-dot-subdir-function #'geo-agent-shell-dot-subdir)
  (agent-shell-header-style 'text)
  (agent-shell-display-action '(display-buffer-reuse-window))
  :config
  (setq agent-shell-permission-icon (nerd-icons-codicon "nf-cod-warning" :v-adjust 0.0)
        agent-shell-thought-process-icon (nerd-icons-codicon "nf-cod-sparkle" :v-adjust 0.0)))

(use-package gptel
  :commands (gptel gptel-send gptel-menu gptel-rewrite)
  :custom
  (gptel-default-mode 'org-mode))

(defun geo-dirvish-side-select-last ()
  "Select the window used last before the sidebar."
  (when-let* ((window (get-mru-window nil nil t)))
    (select-window window)))

(defun geo-dirvish-reset-hscroll (&rest _)
  "Keep Dirvish windows anchored at column 0 so icons and names stay visible."
  (when (derived-mode-p 'dired-mode)
    (setq-local auto-hscroll-mode nil
                truncate-lines t)
    (dolist (win (get-buffer-window-list (current-buffer) nil t))
      (when (> (window-hscroll win) 0)
        (set-window-hscroll win 0)))))

(use-package dirvish
  :defer 0.3
  :commands (dirvish dirvish-side dirvish-dwim dirvish-quick-access
             dirvish-fd dirvish-dispatch dired dired-jump)
  :custom
  (dirvish-attributes '(vc-state subtree-state nerd-icons collapse file-time file-size))
  (dirvish-side-attributes '(vc-state subtree-state nerd-icons collapse file-size))
  (dirvish-side-width 38)
  (dirvish-window-fringe 6)
  (dirvish-subtree-state-style 'nerd)
  (dirvish-nerd-icons-height 0.95)
  (dirvish-mode-line-bar-image-width nil)
  (dirvish-use-header-line 'global)
  (dirvish-use-mode-line 'global)
  (dirvish-mode-line-height '(34 . 34))
  (dirvish-header-line-height '(34 . 34))
  (dirvish-default-layout '(1 0.14 0.55))
  (dirvish-yank-new-name-style 'append-to-filename)
  (dirvish-quick-access-entries
   '(("h" "~/" "Home")
     ("i" "~/inbox/" "Inbox")
     ("c" "~/code/" "Code")
     ("l" "~/code/learning/" "Learning")
     ("n" "~/notes/" "Notes")
     ("w" "~/writing/" "Writing")
     ("s" "~/school/" "School")
     ("L" "~/library/" "Library")
     ("m" "~/media/" "Media")
     ("a" "~/archive/" "Archive")
     ("N" "/etc/nixos/" "NixOS")
     ("t" "/tmp/" "Temp")))
  (dired-listing-switches "-l --almost-all --human-readable --group-directories-first --no-group")
  (dired-dwim-target t)
  (dired-recursive-copies 'always)
  (dired-recursive-deletes 'top)
  (dired-create-destination-dirs 'ask)
  (dired-auto-revert-buffer t)
  (dired-mouse-drag-files t)
  (mouse-drag-and-drop-region-cross-program t)
  (wdired-allow-to-change-permissions t)
  (dired-omit-files "\\`[.]?#\\|\\`[.][.]?\\'\\|\\`\\.\\(?:git\\|DS_Store\\|stversions\\)\\'\\|\\`__pycache__\\'")
  (delete-by-moving-to-trash t)
  (dired-kill-when-opening-new-dired-buffer t)
  (dirvish-side-open-file-action #'geo-dirvish-side-select-last)
  :config
  (dolist (lib '(dirvish-side dirvish-subtree dirvish-collapse dirvish-vc
                 dirvish-widgets dirvish-icons dirvish-yank dirvish-quick-access
                 dirvish-fd dirvish-narrow dirvish-history dirvish-ls
                 dirvish-peek dirvish-emerge dirvish-extras dired-x wdired))
    (require lib))
  (define-fringe-bitmap 'dirvish-vc-gutter [7] nil 3 '(center repeated))
  ;; Align Dirvish header-line & subtree icons with `geoline's Codicons
  ;; and middot metadata rather than oversized `🔍' / `⌂' / Octicon defaults.
  (with-eval-after-load 'nerd-icons
    (setq nerd-icons-color-icons nil))
  (setq dirvish-path-separators
        (list (concat "  " (nerd-icons-codicon "nf-cod-home" :v-adjust 0.0))
              (concat "  " (nerd-icons-codicon "nf-cod-root_folder" :v-adjust 0.0))
              (concat " " (nerd-icons-codicon "nf-cod-chevron_right"
                                              :face 'geoline-faint :v-adjust 0.0)
                      " "))
        dirvish-subtree--state-icons
        (cons (nerd-icons-codicon "nf-cod-chevron_down"
                                  :face 'dirvish-subtree-state :height 0.85 :v-adjust 0.05)
              (nerd-icons-codicon "nf-cod-chevron_right"
                                  :face 'dirvish-subtree-state :height 0.85 :v-adjust 0.05)))
  (defun geo-dirvish--vc-branch ()
    "Render the active VC branch with a bare Material Design git glyph, or nil."
    (when-let* (((> (window-width) 30))
                (info (dirvish-prop :vc-info))
                (branch (string-trim (replace-regexp-in-string "\\`[A-Za-z0-9]+[-:@]" "" info)))
                ((not (string-empty-p branch))))
      (let ((face (if (dirvish--selected-p) 'geoline-faint 'dirvish-inactive)))
        (concat (nerd-icons-mdicon "nf-md-source_branch" :face face :v-adjust 0.0)
                (propertize (concat " " branch) 'face face)))))
  (defun geo-dirvish--index ()
    "Render compact `cur/total' index for the current Dirvish buffer."
    (let* ((smin (line-number-at-pos (dired-subdir-min)))
           (cpos (max 0 (- (line-number-at-pos (point)) smin)))
           (fpos (max 0 (- (line-number-at-pos (dired-subdir-max)) smin 1)))
           (face (if (dirvish--selected-p) 'geoline-position 'geoline-faint)))
      (propertize (format "%d/%d" cpos fpos) 'face face)))
  (defun geo-dirvish--join-meta (items)
    "Join non-empty metadata ITEMS with ` · ' and trailing margin."
    (let ((non-empty (seq-filter (lambda (s) (and s (not (string-empty-p s)))) items)))
      (if non-empty
          (concat (string-join non-empty (propertize " · " 'face 'geoline-faint)) "  ")
        "  ")))
  (dirvish-define-mode-line geo-project
    "Render a `geoline'-styled project title for the Dirvish sidebar."
    (let* ((project (dirvish--vc-root-dir))
           (label (cond (project (file-name-base (directory-file-name project)))
                        ((string= (abbreviate-file-name default-directory) "~/") "~")
                        (t (file-name-nondirectory
                            (directory-file-name default-directory)))))
           (face (if (dirvish--selected-p) 'geoline-buffer-name 'geoline-faded)))
      (concat "  " (propertize label 'face face))))
  (dirvish-define-mode-line geo-meta
    "Render `geoline'-style right metadata for full Dirvish windows."
    (let* ((face (if (dirvish--selected-p) 'geoline-faint 'dirvish-inactive))
           (switches (split-string dired-actual-switches))
           (sort (cond (dired-sort-inhibit nil)
                       ((member "--sort=none" switches) "unsorted")
                       ((member "--sort=time" switches) "by time")
                       ((member "--sort=version" switches) "by version")
                       ((member "--sort=size" switches) "by size")
                       ((member "--sort=extension" switches) "by ext")
                       ((member "--sort=width" switches) "by width")
                       ((member "--reverse" switches) "by name")))
           (sort-str (when sort
                       (propertize (concat sort (if (member "--reverse" switches) " rev" ""))
                                   'face face)))
           (omit-str (when (bound-and-true-p dired-omit-mode)
                       (propertize "omit" 'face face)))
           (free-raw (or (dirvish-prop :free-space)
                         (get-free-disk-space default-directory)))
           (free-str (when (and (stringp free-raw) (not (string-empty-p free-raw)))
                       (dirvish-prop :free-space free-raw)
                       (propertize (concat free-raw " free") 'face face))))
      (geo-dirvish--join-meta
       (list sort-str omit-str (geo-dirvish--vc-branch) free-str (geo-dirvish--index)))))
  (dirvish-define-mode-line geo-side-meta
    "Render compact `geoline'-style right metadata for `dirvish-side'."
    (let* ((face (if (dirvish--selected-p) 'geoline-faint 'dirvish-inactive))
           (omit-str (when (bound-and-true-p dired-omit-mode)
                       (propertize "omit" 'face face))))
      (geo-dirvish--join-meta
       (list (geo-dirvish--vc-branch) omit-str (geo-dirvish--index)))))
  (dirvish-define-mode-line geo-fd-info
    "Render `dirvish-fd' search header with a Codicon search glyph."
    (pcase-let ((`(,re ,globp ,casep ,_ign ,types ,exts ,_ex ,_)
                 (car (dirvish-prop :fd-info)))
                (face (if (dirvish--selected-p) 'geoline-faint 'dirvish-inactive))
                (strong (if (dirvish--selected-p) 'geoline-buffer-name 'geoline-faded)))
      (concat
       "  "
       (nerd-icons-codicon "nf-cod-search" :face face :v-adjust 0.0)
       " "
       (propertize (abbreviate-file-name (directory-file-name default-directory)) 'face strong)
       (propertize " · " 'face 'geoline-faint)
       (string-join
        (seq-filter
         #'identity
         (list (when (and re (not (string-empty-p re)))
                 (propertize (format "\"%s\"" re) 'face strong))
               (propertize (if globp "glob" "regex") 'face face)
               (when (and types (not (string-empty-p types)))
                 (propertize (concat "type:" types) 'face face))
               (when casep
                 (propertize "case" 'face face))
               (when (and exts (not (string-empty-p exts)))
                 (propertize (concat "ext:" exts) 'face face))))
        (propertize " · " 'face 'geoline-faint)))))
  (setq dirvish-side-header-line-format '(:left (geo-project) :right (geo-side-meta))
        dirvish-header-line-format '(:left (path) :right (geo-meta))
        dirvish-fd-header-line-format '(:left (geo-fd-info) :right (fd-status)))
  (defun geo-dirvish-flush-subtree-guide (&rest _)
    "Render Dirvish subtree guides as a seamless 1px vertical bar in GUI frames.
Lilex's `│' glyph tapers at the 23px row boundary, leaving visible notches."
    (when-let* (((display-graphic-p))
                (ov (car (bound-and-true-p dirvish-subtree--overlays)))
                (depth (overlay-get ov 'dired-subtree-depth))
                ((> depth 0)))
      (let ((seg (concat (propertize " " 'display '(space :width (14)))
                         (propertize " " 'display '(space :width (1)) 'face 'geo-dirvish-guide-bar)
                         (propertize " " 'display '(space :width (5))))))
        (overlay-put ov 'line-prefix
                     (apply #'concat (make-list depth seg))))))
  (advice-add 'dirvish-subtree--insert :after #'geo-dirvish-flush-subtree-guide)
  (defun geo-dirvish-header-pad (_fullframe-p header)
    "Match Dirvish's header/mode-line height to `geoline's 34px cushion."
    (when (and header (display-graphic-p))
      (if (boundp 'geoline--pad)
          geoline--pad
        (propertize " " 'display '(space :width (0) :height (34) :ascent 68)))))
  (advice-add 'dirvish--mode-line-bar-img :override #'geo-dirvish-header-pad)
  (defun geo-dirvish-install-geoline (dv)
    "Install `geoline--dirvish-format' on Dirvish session DV."
    (when (boundp 'geoline--dirvish-format)
      (let ((idx-buf (cdr (dv-index dv)))
            (fullframe-p (dv-curr-layout dv)))
        (if fullframe-p
            (with-current-buffer (dirvish--special-buffer 'footer dv)
              (setq mode-line-format geoline--dirvish-format))
          (when (buffer-live-p idx-buf)
            (with-current-buffer idx-buf
              (setq mode-line-format geoline--dirvish-format)))))))
  (advice-add 'dirvish--setup-mode-line :after #'geo-dirvish-install-geoline)
  (defun geo-dirvish-hide-preview-modeline (dv &rest _)
    "Hide duplicate per-buffer mode-line in Dirvish's preview pane."
    (when (and (eq dirvish-use-mode-line 'global)
               (dv-curr-layout dv))
      (when-let* ((pwin (dv-preview-window dv))
                  ((window-live-p pwin))
                  (pbuf (window-buffer pwin)))
        (when (string-match-p "PREVIEW ::" (buffer-name pbuf))
          (with-current-buffer pbuf
            (setq-local mode-line-format nil))))))
  (advice-add 'dirvish--preview-update :after #'geo-dirvish-hide-preview-modeline)
  (keymap-set dirvish-mode-map "DEL" #'dired-up-directory)
  (keymap-set dirvish-mode-map "TAB" #'dirvish-subtree-toggle)
  (keymap-set dirvish-mode-map "<backtab>" #'dirvish-subtree-remove)
  (keymap-set dirvish-mode-map "h" #'dired-up-directory)
  (keymap-set dirvish-mode-map "l" #'dired-find-file)
  (dolist (key '("L" "o" "S-<return>"))
    (keymap-set dirvish-mode-map key #'dired-find-file-other-window))
  (keymap-set dirvish-mode-map "?" #'dirvish-dispatch)
  (keymap-set dirvish-mode-map "a" #'dirvish-quick-access)
  (keymap-set dirvish-mode-map "f" #'dirvish-layout-toggle)
  (keymap-set dirvish-mode-map "i" #'dirvish-file-info-menu)
  (keymap-set dirvish-mode-map "y" #'dirvish-yank-menu)
  (keymap-set dirvish-mode-map "W" #'wdired-change-to-wdired-mode)
  (keymap-set dirvish-mode-map "N" #'dirvish-narrow)
  (keymap-set dirvish-mode-map "F" #'dirvish-fd)
  (keymap-set dirvish-mode-map "s" #'dirvish-quicksort)
  (keymap-set dirvish-mode-map "S" #'dirvish-ls-switches-menu)
  (keymap-set dirvish-mode-map "H" #'dirvish-history-jump)
  (keymap-set dirvish-mode-map "M-p" #'dirvish-history-go-backward)
  (keymap-set dirvish-mode-map "M-n" #'dirvish-history-go-forward)
  (keymap-set dirvish-mode-map "M" #'dirvish-mark-menu)
  (keymap-set dirvish-mode-map "v" #'dirvish-vc-menu)
  (keymap-set dirvish-mode-map "E" #'dirvish-emerge-menu)
  (keymap-set dirvish-mode-map "." #'dired-omit-mode)
  (keymap-set dirvish-mode-map "M-t" #'dirvish-setup-menu)
  (dolist (hook '(dirvish-mode-hook
                  dirvish-setup-hook
                  dirvish-find-entry-hook
                  dired-after-readin-hook))
    (add-hook hook #'geo-dirvish-reset-hscroll))
  (dirvish-override-dired-mode 1)
  (dirvish-side-follow-mode 1)
  (dirvish-peek-mode 1))

(defvar geo-dirvish-follow-timer nil)

(defun geo-dirvish-safe-auto-jump (orig-fn &rest args)
  "Debounce `dirvish-side--auto-jump' and protect it during project switches."
  (when (and (not (minibufferp))
             (not (active-minibuffer-window))
             (not (bound-and-true-p consult--preview-function))
             buffer-file-name
             (not (file-remote-p buffer-file-name))
             (file-exists-p buffer-file-name))
    (when (timerp geo-dirvish-follow-timer)
      (cancel-timer geo-dirvish-follow-timer))
    (let ((buf (current-buffer)))
      (setq geo-dirvish-follow-timer
            (run-with-idle-timer
             0.15 nil
             (lambda ()
               (setq geo-dirvish-follow-timer nil)
               (when (and (buffer-live-p buf)
                          (eq buf (window-buffer (selected-window)))
                          (not (active-minibuffer-window)))
                 (with-current-buffer buf
                   (let ((dired-kill-when-opening-new-dired-buffer nil))
                     (ignore-errors (apply orig-fn args)))
                   (dolist (win (window-list nil 'nomini))
                     (with-current-buffer (window-buffer win)
                       (geo-dirvish-reset-hscroll)))))))))))

(advice-add 'dirvish-side--auto-jump :around #'geo-dirvish-safe-auto-jump)

(use-package helpful
  :commands (helpful-callable helpful-variable helpful-key helpful-command
             helpful-at-point))

(use-package eww
  :commands (eww eww-open-file eww-search-words eww-mode)
  :custom
  (eww-search-prefix "https://search.brave.com/search?q="))

(use-package dictionary
  :commands (dictionary-search dictionary-lookup-definition dictionary)
  :custom
  (dictionary-use-single-buffer t)
  :config
  (face-spec-set 'dictionary-word-definition-face `((t :family ,geo-font))
                 'face-override-spec)
  (face-spec-set 'dictionary-word-entry-face '((t :inherit geo-strong))
                 'face-override-spec)
  (face-spec-set 'dictionary-reference-face '((t :inherit link))
                 'face-override-spec)
  (face-spec-set 'dictionary-button-face '((t :inherit link :weight semibold))
                 'face-override-spec))

(defvar-local geo-markdown-preview-source nil)

(defun geo-markdown-render-code (dom)
  "Render DOM as inline code."
  (shr-fontize-dom dom 'org-code))

(defun geo-markdown-render-code-block (dom)
  "Render DOM as a code block, keeping its whitespace."
  (let ((start (point)))
    (shr-tag-pre dom)
    (shr-add-font start (point) 'org-block)))

(defun geo-markdown-preview ()
  "Render Markdown in a reading pane, or refresh its preview."
  (interactive)
  (require 'eww)
  (require 'markdown-mode)
  (let* ((source (or geo-markdown-preview-source (current-buffer)))
         (html (generate-new-buffer " *Markdown HTML*"))
         preview)
    (unwind-protect
        (with-current-buffer source
          (unless (derived-mode-p 'markdown-mode 'markdown-ts-mode)
            (user-error "Open a Markdown buffer first"))
          (let* ((name (buffer-name))
                 (directory default-directory)
                 (url (url-encode-url (concat "file://" (or buffer-file-name directory))))
                 (text (save-restriction (widen) (buffer-string))))
            (with-temp-buffer
              (insert text)
              (delay-mode-hooks (markdown-mode))
              (let ((mark-active nil))
                (markdown-standalone (buffer-name html) name)))
            (setq preview (get-buffer-create (format "*Markdown: %s*" name)))
            (with-current-buffer preview
              (eww-mode)
              (setq-local geo-markdown-preview-source source
                          default-directory directory
                          shr-use-fonts nil
                          shr-use-colors nil
                          shr-inhibit-images t
                          shr-table-horizontal-line ?─
                          shr-table-vertical-line ?│
                          shr-table-corner ?┼
                          shr-external-rendering-functions
                          '((code . geo-markdown-render-code)
                            (pre . geo-markdown-render-code-block))
                          eww-data (list :url url))
              (dotimes (index 6)
                (face-remap-add-relative
                 (intern (format "shr-h%d" (1+ index)))
                 :inherit (intern (format "org-level-%d" (1+ index)))
                 :height 1.0 :weight 'bold :slant 'normal))
              (let ((map (copy-keymap eww-mode-map)))
                (keymap-set map "g" #'geo-markdown-preview)
                (use-local-map map)))
            (pop-to-buffer preview t)
            (with-current-buffer html
              (goto-char (point-min))
              (eww-display-html 'utf-8 url nil nil preview))
            (with-current-buffer preview (set-buffer-modified-p nil))))
      (kill-buffer html))
    (set-buffer preview)))
