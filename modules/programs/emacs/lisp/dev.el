;;; dev.el -*- lexical-binding: t -*-

(setq treesit-auto-install-grammar 'never
      treesit-font-lock-level 4)
(setopt treesit-enabled-modes
        '(c-ts-mode c++-ts-mode c-or-c++-ts-mode rust-ts-mode python-ts-mode
          go-ts-mode go-mod-ts-mode zig-ts-mode odin-ts-mode ruby-ts-mode
          js-ts-mode typescript-ts-mode tsx-ts-mode css-ts-mode
          bash-ts-mode yaml-ts-mode toml-ts-mode json-ts-mode
          cmake-ts-mode dockerfile-ts-mode))

(dolist (entry '(("\\.html?\\'" . html-ts-mode)
                 ("\\.css\\'" . css-ts-mode)
                 ("\\.rs\\'" . rust-ts-mode)
                 ("\\.go\\'" . go-ts-mode)
                 ("/go\\.mod\\'" . go-mod-ts-mode)
                 ("\\.zig\\'" . zig-ts-mode)
                 ("\\.zon\\'" . zig-ts-mode)
                 ("\\.odin\\'" . odin-ts-mode)
                 ("\\.\\(?:rb\\|ru\\|rake\\|gemspec\\)\\'" . ruby-ts-mode)
                 ("/\\(?:Gemfile\\|Rakefile\\|Capfile\\|Guardfile\\|Vagrantfile\\)\\'" . ruby-ts-mode)
                 ("\\.\\(?:erb\\|rhtml\\)\\'" . web-mode)
                 ("\\.\\(?:ts\\|mts\\|cts\\)\\'" . typescript-ts-mode)
                 ("\\.tsx\\'" . tsx-ts-mode)
                 ("\\.\\(?:js\\|mjs\\|cjs\\)\\'" . js-ts-mode)
                 ("\\.jsx\\'" . tsx-ts-mode)
                 ("\\.ya?ml\\'" . yaml-ts-mode)
                 ("\\.toml\\'" . toml-ts-mode)
                 ("\\.json\\'" . json-ts-mode)
                 ("\\(?:Dockerfile\\(?:\\..*\\)?\\|\\.[Dd]ockerfile\\)\\'" . dockerfile-ts-mode)
                 ("\\(?:CMakeLists\\.txt\\|\\.cmake\\)\\'" . cmake-ts-mode)))
  (add-to-list 'auto-mode-alist entry))

(setq find-sibling-rules
      '(("\\([^/]+\\)\\.\\(?:c\\|cc\\|cpp\\|cxx\\)\\'" "\\1.\\(?:h\\|hh\\|hpp\\|hxx\\)\\'")
        ("\\([^/]+\\)\\.\\(?:h\\|hh\\|hpp\\|hxx\\)\\'" "\\1.\\(?:c\\|cc\\|cpp\\|cxx\\)\\'")))

(defun geo-go-tab-indent ()
  "Indent Go and templ one tab per level, as gofmt does, whatever `tab-width' is."
  (setq-local go-ts-mode-indent-offset tab-width))

(add-hook 'go-ts-mode-hook #'geo-go-tab-indent)
(add-hook 'templ-ts-mode-hook #'geo-go-tab-indent)

(use-package nix-ts-mode
  :mode "\\.nix\\'")

(use-package templ-ts-mode
  :mode "\\.templ\\'"
  :init
  (pcase-dolist (`(,check . ,node) '((go-ts-mode--iota-query-supported-p . iota)
                                     (go-ts-mode--method-elem-supported-p . method_elem)))
    (unless (fboundp check)
      (defalias check (lambda () (treesit-query-valid-p 'templ `((,node) @x)))
        (format "Whether the templ grammar has Go's `%s' node; Emacs 31 dropped this check."
                node))))
  (with-eval-after-load 'js
    (dolist (rules '(js--treesit-indent-rules js--treesit-font-lock-settings))
      (unless (boundp rules)
        (set rules (funcall rules)))))
  :config
  (defun geo-templ-primary-parser ()
    "Make templ the primary parser; Emacs 31 can't guess it from a function range rule."
    (setq-local treesit-primary-parser (treesit-parser-create 'templ)))
  (advice-add 'templ-ts--setup :before #'geo-templ-primary-parser))

(use-package fish-mode
  :mode ("\\.fish\\'" "/fish_funced\\..*\\'"))

(use-package markdown-mode
  :mode (("\\.md\\'" . markdown-mode)
         ("\\.markdown\\'" . markdown-mode)
         ("README\\.md\\'" . gfm-mode))
  :custom
  (markdown-fontify-code-blocks-natively t)
  (markdown-italic-underscore t)
  (markdown-asymmetric-header t)
  (markdown-make-gfm-checkboxes-buttons t)
  (markdown-gfm-uppercase-checkbox t)
  (markdown-command '("cmark-gfm" "--extension" "table"
                      "--extension" "strikethrough" "--extension" "autolink"
                      "--extension" "tasklist")))

(use-package zig-ts-mode
  :mode ("\\.zig\\'" "\\.zon\\'"))

(defun geo-odin-setup ()
  "Indent Odin with tabs (matching odinfmt and -vet-tabs) and enable outlines."
  (setq-local indent-tabs-mode t
              odin-ts-mode-indent-offset tab-width
              treesit-outline-predicate
              (rx bos (or "procedure_declaration"
                          "overloaded_procedure_declaration"
                          "struct_declaration"
                          "enum_declaration"
                          "union_declaration"
                          "bit_field_declaration")
                  eos)))

(use-package odin-ts-mode
  :mode "\\.odin\\'"
  :hook (odin-ts-mode . geo-odin-setup))

(use-package web-mode
  :mode ("\\.erb\\'" "\\.rhtml\\'")
  :custom
  (web-mode-markup-indent-offset 2)
  (web-mode-code-indent-offset 2)
  (web-mode-css-indent-offset 2)
  (web-mode-enable-auto-pairing nil))

(use-package inf-ruby
  :hook ((ruby-ts-mode . inf-ruby-minor-mode)
         (compilation-filter . inf-ruby-auto-enter)))

(use-package projectile-rails
  :defer 0.5
  :config
  (projectile-rails-global-mode 1))

(use-package rspec-mode
  :hook (ruby-ts-mode . rspec-mode))

(use-package minitest
  :commands (minitest-verify minitest-verify-all minitest-verify-single))

(use-package rake
  :commands rake)

(use-package cargo-mode
  :hook (rust-ts-mode . cargo-minor-mode))

(use-package sly
  :commands (sly sly-connect)
  :custom
  (inferior-lisp-program "sbcl")
  :init
  ;; `hyperspec.el` defines `common-lisp-hyperspec-root' with `defvar' rather
  ;; than `defcustom'; set it both up front and after `hyperspec' loads so
  ;; `sly-hyperspec-lookup' (`C-c C-d h') always uses the local HyperSpec 7.0.
  (let ((root (concat "file://" (geo-state-file "hyperspec/HyperSpec/"))))
    (setq common-lisp-hyperspec-root root)
    (with-eval-after-load 'hyperspec
      (setq common-lisp-hyperspec-root root))))

(use-package sly-asdf
  :after sly)

(use-package puni
  :hook ((emacs-lisp-mode lisp-mode lisp-interaction-mode) . puni-mode))

(defun geo-eglot-ensure-margin ()
  "Keep enough left margin in Eglot buffers for the code-action indicator."
  (when eglot--managed-mode
    (let ((w (max (or left-margin-width 0) 2)))
      (setq-local left-margin-width w)
      (dolist (win (get-buffer-window-list (current-buffer) nil t))
        (set-window-margins win w (cdr (window-margins win)))))))

(use-package eglot
  :hook ((c-ts-mode c++-ts-mode c-or-c++-ts-mode rust-ts-mode python-ts-mode
          go-ts-mode go-mod-ts-mode zig-ts-mode odin-ts-mode ruby-ts-mode
          js-ts-mode typescript-ts-mode tsx-ts-mode css-ts-mode
          html-ts-mode templ-ts-mode nix-ts-mode
          cmake-ts-mode toml-ts-mode dockerfile-ts-mode)
         . eglot-ensure)
  :hook (eglot-managed-mode . geo-eglot-ensure-margin)
  :custom
  (eglot-autoshutdown t)
  (eglot-sync-connect nil)
  (eglot-events-buffer-config '(:size 0 :format short))
  (eglot-send-changes-idle-time 0.5)
  (eglot-connect-timeout 30)
  (eglot-extend-to-xref t)
  ;; Keep code actions off the left fringe so they never collide with `diff-hl'.
  (eglot-code-action-indications '(eldoc-hint margin))
  :config
  ;; Subdued dot rather than a bright lightbulb in the right margin.
  (setq eglot-code-action-indicator "·")
  (dolist (entry '(((c-ts-mode c++-ts-mode c-or-c++-ts-mode)
                    . ("clangd" "--background-index" "--clang-tidy"))
                   (zig-ts-mode . ("zls"))
                   (odin-ts-mode . ("ols"))
                   ((ruby-ts-mode ruby-mode) . ("ruby-lsp"))
                   ((js-ts-mode typescript-ts-mode tsx-ts-mode) . ("vtsls" "--stdio"))
                   (css-ts-mode . ("vscode-css-language-server" "--stdio"))
                   (nix-ts-mode . ("nixd"))
                   (python-ts-mode . ("basedpyright-langserver" "--stdio"))
                   (html-ts-mode . ("htmx-lsp"))
                   (templ-ts-mode . ("templ" "lsp"))
                   (cmake-ts-mode . ("neocmakelsp" "stdio"))
                   (toml-ts-mode . ("taplo" "lsp" "stdio"))
                   (dockerfile-ts-mode . ("docker-langserver" "--stdio"))
                   ((org-mode text-mode markdown-mode gfm-mode) . ("harper-ls" "--stdio"))))
    (add-to-list 'eglot-server-programs entry)))

(use-package docker
  :commands docker
  :custom
  (docker-command "docker"))

(use-package git-modes
  :defer t)

(use-package git-timemachine
  :commands git-timemachine)

(use-package eldoc-box
  :commands eldoc-box-help-at-point
  :hook (eldoc-box-buffer . (lambda ()
                              (setq-local left-margin-width 1
                                          right-margin-width 1
                                          left-fringe-width 0
                                          right-fringe-width 0)))
  :config
  (setf (alist-get 'alpha-background eldoc-box-frame-parameters) geo-popup-alpha
        (alist-get 'left-fringe eldoc-box-frame-parameters) 0
        (alist-get 'right-fringe eldoc-box-frame-parameters) 0
        (alist-get 'child-frame-border-width eldoc-box-frame-parameters) 1
        (alist-get 'internal-border-width eldoc-box-frame-parameters) 1))

(defun geo-elisp-flymake-setup ()
  "Enable Flymake in Elisp without live `checkdoc' freezes on keystrokes.
`elisp-flymake-byte-compile' stays live and async; run `M-x checkdoc' on demand."
  (when (and (boundp 'trusted-content) (boundp 'geo-config-source))
    (add-to-list 'trusted-content geo-config-source))
  (flymake-mode 1)
  (remove-hook 'flymake-diagnostic-functions #'elisp-flymake-checkdoc t))

(use-package flymake
  :hook (emacs-lisp-mode . geo-elisp-flymake-setup)
  :custom
  (flymake-fringe-indicator-position 'right-fringe)
  (flymake-suppress-zero-counters t)
  (flymake-mode-line-counter-format
   '("" flymake-mode-line-error-counter flymake-mode-line-warning-counter
     flymake-mode-line-note-counter ""))
  (flymake-mode-line-format '(" " flymake-mode-line-counters))
  :config
  ;; Replace the default `!` / `!!` exclamation bitmaps with clean minimal bars
  ;; matching `geo-diff-hl-bar' in height-graded urgency.
  (define-fringe-bitmap 'geo-flymake-error-bar (make-vector 14 7) nil 3 'center)
  (define-fringe-bitmap 'geo-flymake-warning-bar (make-vector 10 7) nil 3 'center)
  (define-fringe-bitmap 'geo-flymake-note-bar (make-vector 6 3) nil 2 'center)
  (setq flymake-error-bitmap '(geo-flymake-error-bar flymake-error-fringe)
        flymake-warning-bitmap '(geo-flymake-warning-bar flymake-warning-fringe)
        flymake-note-bitmap '(geo-flymake-note-bar flymake-note-fringe)
        flymake-margin-indicators-string
        '((error "▎" compilation-error)
          (warning "▎" compilation-warning)
          (note "·" compilation-info))))

(use-package sideline
  :hook (flymake-mode . sideline-mode)
  :custom
  (sideline-backends-right '(sideline-flymake))
  (sideline-delay 0.15)
  (sideline-display-backend-name nil)
  (sideline-force-display-if-exceeds nil)
  (sideline-inhibit-display-when-moving-point t))

(use-package sideline-flymake
  :after sideline
  :custom
  (sideline-flymake-display-mode 'line)
  (sideline-flymake-show-backend-name nil))

(defun geo-rust-edition ()
  "Return the Rust edition from the nearest Cargo.toml, defaulting to \"2024\"."
  (or (when-let* ((dir (locate-dominating-file default-directory "Cargo.toml"))
                  (toml (expand-file-name "Cargo.toml" dir))
                  ((file-readable-p toml)))
        (with-temp-buffer
          (insert-file-contents toml)
          (when (re-search-forward "^edition[[:space:]]*=[[:space:]]*\"\\([0-9]+\\)\"" nil t)
            (match-string 1))))
      "2024"))

(use-package apheleia
  :defer 0.3
  :custom
  (apheleia-formatters-respect-fill-column t)
  :config
  (setf (alist-get 'python-ts-mode apheleia-mode-alist) 'ruff
        (alist-get 'go-ts-mode apheleia-mode-alist) 'gofumpt
        (alist-get 'templ-ts-mode apheleia-mode-alist) 'templ
        (alist-get 'zig-ts-mode apheleia-mode-alist) 'zigfmt
        (alist-get 'odin-ts-mode apheleia-mode-alist) 'odinfmt
        (alist-get 'ruby-ts-mode apheleia-mode-alist) 'rubocop
        (alist-get 'nix-ts-mode apheleia-mode-alist) 'nixfmt
        (alist-get 'zigfmt apheleia-formatters) '("zig" "fmt" "--stdin")
        (alist-get 'odinfmt apheleia-formatters) '("odinfmt" "-stdin")
        (alist-get 'rubocop apheleia-formatters)
        '("rubocop" "--stdin" filepath "--autocorrect" "--stderr" "--format" "quiet")
        (alist-get 'templ apheleia-formatters) '("templ" "fmt")
        (alist-get 'rustfmt apheleia-formatters)
        '("rustfmt" "--quiet" "--emit" "stdout" "--edition" (geo-rust-edition)
          "--config" (format "max_width=%d" fill-column))
        (alist-get 'nixfmt apheleia-formatters)
        '("nixfmt" (apheleia-formatters-fill-column "--width") "-")
        (alist-get 'taplo apheleia-formatters)
        '("taplo" "format" "--colors" "never"
          "-o" (format "column_width=%d" fill-column) "-"))
  (apheleia-global-mode 1))

(defvar-local geo-format-deferred nil)

(defun geo-defer-idle-format (&rest _)
  "Skip formatting a save made while idle in insert state, until insert ends."
  (when (and (current-idle-time) (bound-and-true-p meow-insert-mode))
    (setq geo-format-deferred t)))

(defun geo-format-deferred ()
  "Format and save the buffer if an idle save skipped formatting it."
  (when geo-format-deferred
    (setq geo-format-deferred nil)
    (apheleia-format-after-save)))

(advice-add 'apheleia-format-after-save :before-until #'geo-defer-idle-format)
(add-hook 'meow-insert-exit-hook #'geo-format-deferred)

(setq auto-save-visited-interval 5)
(auto-save-visited-mode 1)

(use-package ws-butler
  :defer 0.3
  :config
  (ws-butler-global-mode 1))

(defconst geo-devdocs-mode-alist
  '((c-ts-mode . ("c"))
    (c-mode . ("c"))
    (c++-ts-mode . ("cpp" "c"))
    (c++-mode . ("cpp" "c"))
    (rust-ts-mode . ("rust"))
    (rust-mode . ("rust"))
    (go-ts-mode . ("go"))
    (go-mod-ts-mode . ("go"))
    (zig-ts-mode . ("zig"))
    (odin-ts-mode . ("odin"))
    (python-ts-mode . ("python~3.14"))
    (python-mode . ("python~3.14"))
    (js-ts-mode . ("javascript"))
    (js-mode . ("javascript"))
    (typescript-ts-mode . ("javascript"))
    (tsx-ts-mode . ("javascript"))
    (ruby-ts-mode . ("ruby~3.4"))
    (ruby-mode . ("ruby~3.4"))
    (kotlin-ts-mode . ("kotlin~2"))
    (kotlin-mode . ("kotlin~2")))
  "Offline DevDocs slugs pre-selected for each programming major mode.")

(defun geo-devdocs-set-docs ()
  "Select the matching offline DevDocs docset(s) for the current mode."
  (when-let* ((docs (alist-get major-mode geo-devdocs-mode-alist)))
    (setq-local devdocs-current-docs docs)))

(dolist (entry geo-devdocs-mode-alist)
  (add-hook (intern (format "%s-hook" (car entry))) #'geo-devdocs-set-docs))

(use-package devdocs
  :commands (devdocs-lookup devdocs-install devdocs-delete)
  :custom
  (devdocs-data-dir (geo-state-file "devdocs/"))
  (devdocs-window-select t))

(use-package treesit-fold
  :commands (treesit-fold-mode treesit-fold-toggle treesit-fold-open-all treesit-fold-close-all
             treesit-fold-close treesit-fold-open treesit-fold-open-recursively)
  :config
  (set-face-attribute 'treesit-fold-replacement-face nil :inherit 'shadow
                      :foreground 'unspecified :box nil)
  (add-to-list 'treesit-fold-range-alist
               '(odin-ts-mode
                 . ((block                 . treesit-fold-range-seq)
                    (struct_type           . treesit-fold-range-seq)
                    (enum_declaration      . treesit-fold-range-seq)
                    (union_declaration     . treesit-fold-range-seq)
                    (bit_field_declaration . treesit-fold-range-seq)
                    (block_comment         . treesit-fold-range-block-comment)))))

(defun geo-treesit-fold-maybe ()
  "Turn on folding when this buffer is parsed by tree-sitter."
  (when (and (treesit-available-p) (treesit-parser-list))
    (treesit-fold-mode 1)))

(add-hook 'prog-mode-hook #'geo-treesit-fold-maybe 90)
(add-hook 'conf-mode-hook #'geo-treesit-fold-maybe 90)

(use-package outline
  :defer t
  :custom
  (outline-minor-mode-use-buttons 'in-margins)
  (outline-minor-mode-cycle t)
  (outline-minor-mode-cycle-filter (lambda () (not (meow-insert-mode-p))))
  :config
  (define-icon outline-open-in-margins nil
    `((symbol ,(nerd-icons-codicon "nf-cod-chevron_down" :face 'shadow :v-adjust 0.0)
              :face shadow)
      (text "v" :face shadow))
    "Fold Codicon chevron for an open section."
    :version "31.1")
  (define-icon outline-close-in-margins nil
    `((symbol ,(nerd-icons-codicon "nf-cod-chevron_right" :face 'shadow :v-adjust 0.0)
              :face shadow)
      (text ">" :face shadow))
    "Fold Codicon chevron for a closed section."
    :version "31.1"))

(defun geo-outline-maybe ()
  "Show fold arrows beside the definitions this buffer can outline."
  (when (and buffer-file-name
             (or (bound-and-true-p treesit-outline-predicate)
                 (derived-mode-p 'emacs-lisp-mode)))
    (outline-minor-mode 1)))

(add-hook 'prog-mode-hook #'geo-outline-maybe 95)

(defun geo-jinx-face (&rest _)
  "Mark misspellings with a quiet dotted underline."
  (when-let* (((facep 'jinx-misspelled))
              (color (face-foreground 'warning nil t))
              ((string-match-p "\\`#[[:xdigit:]]\\{6\\}\\'" color)))
    (set-face-attribute 'jinx-misspelled nil
                        :underline `(:style dots :color ,color))))

(use-package jinx
  :hook ((text-mode prog-mode conf-mode) . jinx-mode)
  :custom
  (jinx-languages "en_US geo")
  (jinx-include-faces '((prog-mode font-lock-comment-face font-lock-doc-face)
                        (conf-mode font-lock-comment-face)
                        (yaml-mode . conf-mode)
                        (yaml-ts-mode . conf-mode)
                        (toml-ts-mode . conf-mode)))
  :config
  (geo-jinx-face)
  (add-hook 'enable-theme-functions #'geo-jinx-face 90))

(use-package magit
  :commands (magit-status magit-dispatch magit-file-dispatch)
  :custom
  (magit-display-buffer-function #'magit-display-buffer-same-window-except-diff-v1)
  (magit-diff-refine-hunk t))

(use-package magit-todos
  :after magit
  :demand t
  :config
  (magit-todos-mode 1))

(use-package dape
  :commands (dape dape-breakpoint-toggle dape-breakpoint-remove-all dape-watch-dwim)
  :custom
  (dape-buffer-window-arrangement 'right)
  :config
  (dape-breakpoint-global-mode 1))

(defun geo-diff-hl-bitmap (_type _pos)
  "Draw every change as the same solid bar."
  'geo-diff-hl-bar)

(defun geo-diff-hl-colors (&rest _)
  "Color the git gutter bars from the theme, on the fringe's background."
  (pcase-dolist (`(,face . ,source) '((diff-hl-insert . success)
                                      (diff-hl-change . warning)
                                      (diff-hl-delete . error)))
    (set-face-attribute face nil
                        :foreground (or (face-foreground source nil t) 'unspecified)
                        :background 'unspecified
                        :inherit nil)))

(use-package diff-hl
  :defer 0.3
  :commands (diff-hl-next-hunk diff-hl-previous-hunk)
  :hook (magit-post-refresh . diff-hl-magit-post-refresh)
  :custom
  (diff-hl-fringe-bmp-function #'geo-diff-hl-bitmap)
  (diff-hl-draw-borders nil)
  :config
  (define-fringe-bitmap 'geo-diff-hl-bar [7] nil 3 '(center repeated))
  (geo-diff-hl-colors)
  (add-hook 'enable-theme-functions #'geo-diff-hl-colors 90)
  (require 'diff-hl-flydiff)
  (require 'diff-hl-margin)
  (setq diff-hl-margin-symbols-alist
        '((insert . "│") (delete . "▁") (change . "│") (unknown . "│") (ignored . "│")))
  (defun geo-diff-hl-sync (&optional frame)
    "Use margin indicators in TTY frames (which lack fringes) and fringes in GUI."
    (let* ((frame (if (framep frame) frame (selected-frame)))
           (tty (and (frame-live-p frame) (not (display-graphic-p frame)))))
      (unless (eq (not (null (bound-and-true-p diff-hl-margin-mode)))
                  (not (null tty)))
        (diff-hl-margin-mode (if tty 1 -1)))))
  (add-hook 'after-make-frame-functions #'geo-diff-hl-sync)
  (add-hook 'server-after-make-frame-hook #'geo-diff-hl-sync)
  (add-hook 'window-selection-change-functions #'geo-diff-hl-sync)
  (geo-diff-hl-sync)
  (global-diff-hl-mode 1)
  (diff-hl-flydiff-mode 1))

(use-package vundo
  :commands vundo
  :custom
  (vundo-glyph-alist vundo-unicode-symbols))

(use-package undo-fu-session
  :defer 0.3
  :custom
  (undo-fu-session-directory (geo-state-file "undo/"))
  (undo-fu-session-incompatible-files '("/COMMIT_EDITMSG\\'" "/git-rebase-todo\\'"))
  :config
  (undo-fu-session-global-mode 1))

(use-package envrc
  :defer 0.3
  :custom
  (envrc-show-summary-in-minibuffer nil)
  :config
  (envrc-global-mode 1))

(defun geo-project-environment-setup ()
  "Create and allow a direnv file that loads the project's flake shell."
  (interactive)
  (let* ((project (or (project-current) (user-error "Not in a project")))
         (default-directory (project-root project))
         (file (expand-file-name ".envrc")))
    (unless (file-exists-p "flake.nix")
      (user-error "This project has no flake.nix"))
    (if (file-exists-p file)
        (find-file file)
      (with-temp-file file (insert "use flake\n")))
    (envrc-allow)
    (envrc-reload)))

(defvar geo-project-compile-commands (make-hash-table :test #'equal)
  "The last compile command used in each project root.")

(defun geo-project-compile-guess (root)
  "Return a build command for the project at ROOT from its build files."
  (let ((has (lambda (file) (file-exists-p (expand-file-name file root)))))
    (cond ((funcall has "CMakeLists.txt")
           (if (funcall has "build/CMakeCache.txt")
               "cmake --build build -j11"
             "cmake -S . -B build && cmake --build build -j11"))
          ((funcall has "Cargo.toml") "cargo build")
          ((funcall has "build.zig") "zig build")
          ((funcall has "config/application.rb") "bundle exec rails test")
          ((funcall has "Gemfile") "bundle exec rspec")
          ;; `go build ./...' only checks the packages compile and keeps no binary;
          ;; build the main package at the root, after templ when the module uses it.
          ((funcall has "go.mod")
           (concat (and (with-temp-buffer
                          (insert-file-contents (expand-file-name "go.mod" root))
                          (search-forward "github.com/a-h/templ" nil t))
                        "templ generate && ")
                   (if (funcall has "main.go") "go build ." "go build ./...")))
          ((or (funcall has "Makefile") (funcall has "makefile") (funcall has "GNUmakefile"))
           "make -k -j11")
          ((funcall has "ols.json") "odin build .")
          ((funcall has "meson.build") "meson compile -C build")
          ((funcall has "package.json") "npm run build")
          ((funcall has "pyproject.toml") "python -m build")
          ((funcall has "flake.nix") "nix build")
          (t compile-command))))

(defun geo-project-compile ()
  "Compile the project, offering the last command used there or one fitting its build files."
  (interactive)
  (let* ((root (project-root (project-current t)))
         (compile-command (or (gethash root geo-project-compile-commands)
                              (geo-project-compile-guess root))))
    (call-interactively #'project-compile)
    (puthash root compile-command geo-project-compile-commands)))
