;;; keys.el -*- lexical-binding: t -*-

;;; Leader keymap — Doom-style mnemonic layout

;; - Layer 1 (`mode-specific-map' on `SPC') holds high-frequency global actions
;;   (`SPC SPC' project file, `SPC ,' switch buffer, `SPC /' search project)
;;   plus mnemonic submenus (`b' buffer, `f' file, `v' git, `w' window, etc.).
;; - `SPC TAB' manages per-project `tabspaces' workspaces with hidden tabs.
;; - Macros bind directly in Normal state (`M' record/counter, `F' stop/replay)
;;   so Meow remaps work in Normal and Beacon states without F-keys or keypad.
;; - `;;;' section headers support `consult-outline' (`SPC s h') and `outline-minor-mode'.

;;; Helpers

(defun deus-define-keys (map &rest bindings)
  "Bind BINDINGS in MAP; each is (KEY LABEL DEFINITION)."
  (dolist (binding bindings map)
    (pcase-let ((`(,key ,label ,definition) binding))
      (when (and (symbolp definition) (not (fboundp definition))
                 (boundp definition) (keymapp (symbol-value definition)))
        (setq definition (symbol-value definition)))
      (define-key map (kbd key) (cons label definition)))))

(defmacro deus-define-menu (name &rest bindings)
  "Define NAME as a keymap holding BINDINGS, each (KEY LABEL DEFINITION)."
  `(progn
     (defvar ,name (make-sparse-keymap))
     (deus-define-keys ,name ,@(mapcar (lambda (b) `'(,@b)) bindings))))

(defun deus-code-actions (beg &optional end)
  "Pick a code action from a list, even when only one applies."
  (interactive (eglot--code-action-bounds))
  (eglot-server-capable-or-lose :codeActionProvider)
  (eglot--read-execute-code-action (eglot-code-actions beg end)
                                   (eglot--current-server-or-lose)))

(defun deus-doc-at-point ()
  "Show documentation at point in a floating box (GUI) or the bottom popup (TTY)."
  (interactive)
  (if (display-graphic-p)
      (call-interactively #'eldoc-box-help-at-point)
    (call-interactively #'eldoc-doc-buffer)))

(defun deus-lsp-start ()
  "Start a language server for this buffer, or reconnect the running one."
  (interactive)
  (if (eglot-current-server)
      (call-interactively #'eglot-reconnect)
    (call-interactively #'eglot)))

(defun deus-error-at-point ()
  "Show the full text of the errors at point."
  (interactive)
  (if-let* ((diagnostics (flymake-diagnostics (point))))
      (message "%s" (mapconcat #'flymake-diagnostic-text diagnostics "\n"))
    (message "No error at point")))

(defun deus-search-project ()
  "Search the project, pre-filling any active single-line Meow selection."
  (interactive)
  (consult-ripgrep nil (deus-selected-text)))

(defun deus-search-project-symbol ()
  "Search the project for the selection, or else the symbol at point."
  (interactive)
  (consult-ripgrep nil (or (deus-selected-text) (thing-at-point 'symbol t))))

(defun deus-search-directory ()
  "Search the current directory."
  (interactive)
  (consult-ripgrep default-directory))

(defun deus-search-other-directory ()
  "Search a directory chosen from a prompt."
  (interactive)
  (consult-ripgrep (read-directory-name "Search directory: ")))

(defun deus-search-config ()
  "Search this Emacs config's source."
  (interactive)
  (consult-ripgrep deus-config-source))

(defun deus-search-other-project ()
  "Search a project chosen from a prompt."
  (interactive)
  (consult-ripgrep (project-prompt-project-dir)))

(defun deus-search-buffer ()
  "Search this buffer, pre-filling any active single-line Meow selection."
  (interactive)
  (consult-line (deus-selected-text)))

(defun deus-search-buffer-symbol ()
  "Search this buffer for the selection, or else the symbol at point."
  (interactive)
  (consult-line (or (deus-selected-text) (thing-at-point 'symbol t))))

(defun deus-align-regexp ()
  "Align the active Meow selection by regexp, or fall back to the current paragraph."
  (interactive)
  (let ((bounds (if (use-region-p)
                    (cons (region-beginning) (region-end))
                  (bounds-of-thing-at-point 'paragraph))))
    (unless bounds
      (user-error "Nothing to align"))
    (let ((regexp (read-string "Align regexp: ")))
      (align-regexp (car bounds) (cdr bounds)
                    (concat "\\(\\s-*\\)" regexp) 1 align-default-spacing nil))))

(defun deus-toggle-narrow ()
  "Widen a narrowed buffer, or narrow to the region or the defun."
  (interactive)
  (cond ((buffer-narrowed-p) (widen))
        ((region-active-p) (narrow-to-region (region-beginning) (region-end)))
        (t (narrow-to-defun))))

(defun deus-open-keybindings ()
  "Open the key reference in another window."
  (interactive)
  (unless (file-readable-p deus-keybindings-file)
    (user-error "Key reference is missing: %s" deus-keybindings-file))
  (pop-to-buffer (find-file-noselect deus-keybindings-file) t)
  (setq buffer-read-only t)
  (goto-char (point-min)))

(defun deus-kill-all-buffers ()
  "Kill every ordinary buffer and switch to `*scratch*'."
  (interactive)
  (when (yes-or-no-p "Kill all buffers? ")
    (save-some-buffers)
    (dolist (buffer (buffer-list))
      (unless (or (equal (buffer-name buffer) "*scratch*")
                  (string-prefix-p " " (buffer-name buffer)))
        (kill-buffer buffer)))
    (scratch-buffer)))

(defun deus-kill-other-buffers ()
  "Kill every buffer except this one."
  (interactive)
  (when (yes-or-no-p "Kill all other buffers? ")
    (dolist (buffer (buffer-list))
      (unless (or (eq buffer (current-buffer))
                  (string-prefix-p " " (buffer-name buffer)))
        (kill-buffer buffer)))))

(defun deus-new-buffer ()
  "Open a new empty buffer."
  (interactive)
  (switch-to-buffer (generate-new-buffer "untitled")))

(defun deus-save-all-buffers ()
  "Save every modified file buffer."
  (interactive)
  (save-some-buffers t))

(defun deus-copy-buffer ()
  "Copy the whole buffer."
  (interactive)
  (kill-new (buffer-substring-no-properties (point-min) (point-max)))
  (message "Copied the buffer"))

(defun deus-sudo-file-name (file)
  "Return FILE opened through sudo."
  (concat "/sudo::" (expand-file-name file)))

(defun deus-sudo-find-file (file)
  "Open FILE as root."
  (interactive "FSudo find file: ")
  (find-file (deus-sudo-file-name file)))

(defun deus-sudo-this-file ()
  "Open this buffer's file again as root."
  (interactive)
  (unless buffer-file-name (user-error "This buffer isn't visiting a file"))
  (find-alternate-file (deus-sudo-file-name buffer-file-name)))

(defun deus-copy-this-file (new)
  "Copy this buffer's file to NEW and open the copy."
  (interactive (list (read-file-name "Copy to: ")))
  (unless buffer-file-name (user-error "This buffer isn't visiting a file"))
  (copy-file buffer-file-name new 1)
  (find-file new))

(defun deus-delete-this-file ()
  "Delete this buffer's file and kill the buffer."
  (interactive)
  (let ((file (or buffer-file-name (user-error "This buffer isn't visiting a file"))))
    (when (yes-or-no-p (format "Delete %s? " (abbreviate-file-name file)))
      (delete-file file t)
      (kill-buffer))))

(defun deus-find-in-emacs-directory ()
  "Find a file in the deployed Emacs directory."
  (interactive)
  (consult-fd user-emacs-directory))

(defun deus-browse-emacs-directory ()
  "Browse the deployed Emacs directory."
  (interactive)
  (dired user-emacs-directory))

(defun deus-find-in-config ()
  "Find a file in this Emacs config's source."
  (interactive)
  (consult-fd deus-config-source))

(defun deus-browse-config ()
  "Browse this Emacs config's source."
  (interactive)
  (dired deus-config-source))

(defun deus-find-file-here ()
  "Find a file under the current directory."
  (interactive)
  (consult-fd default-directory))

(defun deus-copy-file-path ()
  "Copy this buffer's file path."
  (interactive)
  (let ((path (or buffer-file-name default-directory)))
    (kill-new (abbreviate-file-name path))
    (message "Copied %s" (abbreviate-file-name path))))

(defun deus-copy-project-file-path ()
  "Copy this buffer's file path relative to the project."
  (interactive)
  (let* ((path (or buffer-file-name default-directory))
         (project (project-current))
         (relative (if project (file-relative-name path (project-root project)) path)))
    (kill-new relative)
    (message "Copied %s" relative)))

(defun deus-insert-file-name ()
  "Insert this buffer's file name."
  (interactive)
  (insert (file-name-nondirectory (or buffer-file-name (buffer-name)))))

(defun deus-insert-file-path ()
  "Insert this buffer's full file path."
  (interactive)
  (insert (abbreviate-file-name (or buffer-file-name default-directory))))

(defun deus-insert-shell-output (command)
  "Insert the output of the shell COMMAND."
  (interactive (list (read-shell-command "Insert output of: ")))
  (insert (string-trim-right (shell-command-to-string command))))

(defun deus-eval-buffer-or-region ()
  "Evaluate the region, or the whole buffer, as Emacs Lisp."
  (interactive)
  (if (region-active-p)
      (eval-region (region-beginning) (region-end))
    (eval-buffer))
  (message "Evaluated"))

(defun deus-project-edit-dir-locals ()
  "Open the project's .dir-locals.el."
  (interactive)
  (find-file (expand-file-name ".dir-locals.el" (project-root (project-current t)))))

(defun deus-project-find-file-other ()
  "Find a file in a project chosen from a prompt."
  (interactive)
  (let ((default-directory (project-prompt-project-dir)))
    (call-interactively #'project-find-file)))

(defun deus-project-save-buffers ()
  "Save every modified buffer in the current project."
  (interactive)
  (let ((root (project-root (project-current t))))
    (save-some-buffers t (lambda ()
                           (and buffer-file-name
                                (file-in-directory-p buffer-file-name root))))))

(defun deus-restart-daemon ()
  "Save, then restart the Emacs daemon through systemd."
  (interactive)
  (save-some-buffers)
  (when (yes-or-no-p "Restart the Emacs daemon? Every frame closes. ")
    (call-process "systemctl" nil 0 nil "--user" "restart" "emacs.service")))

(defun deus-quit-without-saving ()
  "Stop Emacs without saving, after asking."
  (interactive)
  (when (yes-or-no-p "Quit Emacs without saving? ")
    (kill-emacs 1)))

(defun deus-window-previous ()
  "Select the previous window."
  (interactive)
  (other-window -1))

(defun deus-window-last-used ()
  "Select the window used before this one."
  (interactive)
  (if-let* ((window (get-mru-window nil t t)))
      (select-window window)
    (user-error "No other window")))

(defun deus-window-quit ()
  "Close this window, or the frame when it is the last ordinary one."
  (interactive)
  (if (or (one-window-p) (eq (selected-window) (window-main-window)))
      (delete-frame)
    (delete-window)))

(defvar-keymap deus-zoom-repeat-map
  :repeat t
  "+" #'text-scale-increase
  "=" #'text-scale-increase
  "-" #'text-scale-decrease)

;;; Leader menus (Layer 2 / 3)

(deus-define-menu deus-buffer-map
  ("-" "toggle narrowing" deus-toggle-narrow)
  ("b" "switch buffer" consult-buffer)
  ("d" "kill buffer" kill-current-buffer)
  ("i" "ibuffer" ibuffer)
  ("K" "kill all buffers" deus-kill-all-buffers)
  ("l" "last buffer" meow-last-buffer)
  ("m" "set bookmark" bookmark-set)
  ("M" "delete bookmark" bookmark-delete)
  ("n" "next buffer" next-buffer)
  ("N" "new empty buffer" deus-new-buffer)
  ("O" "kill other buffers" deus-kill-other-buffers)
  ("p" "previous buffer" previous-buffer)
  ("r" "revert buffer" revert-buffer)
  ("R" "rename buffer" rename-buffer)
  ("S" "save all buffers" deus-save-all-buffers)
  ("x" "scratch buffer" scratch-buffer)
  ("y" "copy buffer" deus-copy-buffer))

(deus-define-menu deus-errors-map
  ("e" "error at point" deus-error-at-point)
  ("l" "buffer errors" flymake-show-buffer-diagnostics)
  ("L" "project errors" flymake-show-project-diagnostics)
  ("n" "next error" flymake-goto-next-error)
  ("p" "previous error" flymake-goto-prev-error)
  ("s" "search errors" consult-flymake))

(deus-define-menu deus-file-map
  ("c" "open project editorconfig" editorconfig-find-current-editorconfig)
  ("C" "copy this file" deus-copy-this-file)
  ("d" "find directory" dired)
  ("D" "delete this file" deus-delete-this-file)
  ("e" "find file in emacs.d" deus-find-in-emacs-directory)
  ("E" "browse emacs.d" deus-browse-emacs-directory)
  ("f" "find file" find-file)
  ("F" "find file from here" deus-find-file-here)
  ("j" "jump to directory" consult-dir)
  ("l" "locate file" consult-locate)
  ("p" "find file in config" deus-find-in-config)
  ("P" "browse config" deus-browse-config)
  ("q" "quick access directory" dirvish-quick-access)
  ("r" "recent files" consult-recent-file)
  ("R" "rename/move file" rename-visited-file)
  ("s" "save file" save-buffer)
  ("S" "save file as" write-file)
  ("u" "sudo find file" deus-sudo-find-file)
  ("U" "sudo this file" deus-sudo-this-file)
  ("y" "copy file path" deus-copy-file-path)
  ("Y" "copy project file path" deus-copy-project-file-path))

(deus-define-menu deus-insert-map
  ("e" "emoji" emoji-search)
  ("f" "file name" deus-insert-file-name)
  ("F" "file path" deus-insert-file-path)
  ("p" "shell command output" deus-insert-shell-output)
  ("r" "from register" consult-register)
  ("s" "snippet" yas-insert-snippet)
  ("u" "unicode" insert-char)
  ("y" "from kill ring" consult-yank-pop))

(deus-define-menu deus-debug-map
  ("b" "toggle breakpoint" dape-breakpoint-toggle)
  ("B" "remove all breakpoints" dape-breakpoint-remove-all)
  ("c" "continue" dape-continue)
  ("i" "step in" dape-step-in)
  ("n" "next line" dape-next)
  ("o" "step out" dape-step-out)
  ("q" "quit debugger" dape-quit)
  ("r" "restart" dape-restart)
  ("w" "watch expression" dape-watch-dwim)
  ("x" "start dape" dape))

(deus-define-menu deus-code-map
  ("=" "align regexp" deus-align-regexp)
  ("a" "code actions" deus-code-actions)
  ("b" "go back" xref-go-back)
  ("c" "compile" compile)
  ("C" "recompile" recompile)
  ("d" "find definition" xref-find-definitions)
  ("D" "find references" xref-find-references)
  ("e" "evaluate buffer/region" deus-eval-buffer-or-region)
  ("f" "format buffer" apheleia-format-buffer)
  ("i" "find implementations" eglot-find-implementation)
  ("j" "find workspace symbol" xref-find-apropos)
  ("k" "documentation at point" deus-doc-at-point)
  ("l" "start or restart LSP" deus-lsp-start)
  ("o" "organize imports" eglot-code-action-organize-imports)
  ("r" "rename" eglot-rename)
  ("t" "find type definition" eglot-find-typeDefinition)
  ("u" "iedit occurrences" deus-iedit-dwim)
  ("U" "iedit in defun" deus-iedit-defun)
  ("w" "delete trailing whitespace" delete-trailing-whitespace)
  ("x" "debug" deus-debug-map))

(deus-define-menu deus-novel-map
  ("[" "previous section" logos-backward-page-dwim)
  ("]" "next section" logos-forward-page-dwim)
  ("a" "add chapter" binder-add-file)
  ("b" "chapter sidebar" binder-toggle-sidebar)
  ("c" "compile and export" deus-novel-compile)
  ("f" "focus section" logos-focus-mode)
  ("g" "session word goal" deus-writing-goal)
  ("i" "chapter notes" binder-toggle-notes)
  ("k" "prose lint (harper)" deus-prose-lint-mode)
  ("n" "next chapter" binder-next)
  ("p" "previous chapter" binder-previous)
  ("t" "typewriter centering" deus-typewriter-mode)
  ("w" "writing mode" deus-writing-mode))

(deus-define-menu deus-org-table-map
  ("-" "insert hline" org-table-insert-hline)
  ("=" "recalculate" org-table-recalculate)
  ("a" "align table" org-table-align)
  ("c" "create/convert table" org-table-create-or-convert-from-region)
  ("D" "delete column" org-table-delete-column)
  ("e" "export table" org-table-export)
  ("f" "edit formulas" org-table-edit-formulas)
  ("i" "insert column" org-table-insert-column)
  ("r" "insert row" org-table-insert-row)
  ("R" "delete row" org-table-kill-row)
  ("s" "sort lines" org-table-sort-lines)
  ("w" "wrap region" org-table-wrap-region))

(deus-define-menu deus-notes-map
  ("a" "agenda" deus-agenda)
  ("c" "calendar" nano-agenda)
  ("d" "today's daily note" org-roam-dailies-goto-today)
  ("D" "daily note for a date" org-roam-dailies-goto-date)
  ("e" "export" org-export-dispatch)
  ("f" "find or create note" org-roam-node-find)
  ("g" "note graph" org-roam-ui-open)
  ("i" "insert note link" org-roam-node-insert)
  ("I" "toggle inline images" org-toggle-inline-images)
  ("l" "backlinks" org-roam-buffer-toggle)
  ("n" "capture to inbox" deus-capture)
  ("p" "process inbox item" deus-process-item)
  ("r" "weekly review" deus-weekly-review)
  ("s" "search notes" deus-notes-search)
  ("t" "table" deus-org-table-map)
  ("T" "tangle code blocks" org-babel-tangle)
  ("w" "writing" deus-novel-map)
  ("W" "writing mode" deus-writing-mode))

(deus-define-menu deus-agent-map
  ("a" "antigravity" agent-shell)
  ("A" "new antigravity shell" agent-shell-new-shell)
  ("c" "compose prompt" agent-shell-prompt-compose)
  ("d" "send context" agent-shell-send-dwim)
  ("f" "send file" agent-shell-send-file)
  ("g" "gptel chat" gptel)
  ("G" "gptel menu" gptel-menu)
  ("k" "interrupt" agent-shell-interrupt)
  ("m" "switch model" agent-shell-set-session-model)
  ("M" "switch mode" agent-shell-set-session-mode)
  ("r" "send region" agent-shell-send-region)
  ("s" "gptel send" gptel-send)
  ("t" "toggle agent shell" agent-shell-toggle)
  ("T" "thinking level" agent-shell-set-session-thought-level)
  ("w" "gptel rewrite" gptel-rewrite))

(deus-define-menu deus-open-map
  ("-" "directory of this file" dired-jump)
  ("a" "agenda" deus-agenda)
  ("b" "default browser" browse-url-of-file)
  ("c" "calendar" nano-agenda)
  ("d" "docker" docker)
  ("e" "file explorer (3-pane)" dirvish)
  ("f" "new frame" make-frame)
  ("F" "select frame" select-frame-by-name)
  ("k" "keybindings guide" deus-open-keybindings)
  ("m" "markdown preview" deus-markdown-preview)
  ("p" "project sidebar" dirvish-side)
  ("s" "eshell" eshell)
  ("t" "toggle terminal popup" deus-terminal-toggle)
  ("T" "terminal here" deus-terminal-here)
  ("w" "web browser (eww)" eww))

(deus-define-menu deus-project-map
  ("." "browse project" project-find-dir)
  ("!" "run command in root" project-shell-command)
  ("&" "async command in root" project-async-shell-command)
  ("b" "switch project buffer" consult-project-buffer)
  ("c" "compile project" deus-project-compile)
  ("C" "recompile project" project-recompile)
  ("d" "forget project" project-forget-project)
  ("D" "discover projects" project-remember-projects-under)
  ("e" "edit .dir-locals" deus-project-edit-dir-locals)
  ("f" "find file in project" project-find-file)
  ("F" "find file in other project" deus-project-find-file-other)
  ("k" "kill project buffers" project-kill-buffers)
  ("n" "set up nix shell" deus-project-environment-setup)
  ("o" "find sibling file" find-sibling-file)
  ("p" "switch project" tabspaces-open-or-create-project-and-workspace)
  ("s" "save project buffers" deus-project-save-buffers))

(deus-define-menu deus-workspace-map
  ("TAB" "switch/create workspace" tabspaces-switch-or-create-workspace)
  ("n" "new workspace" tab-bar-new-tab)
  ("d" "kill buffers & workspace" tabspaces-kill-buffers-close-workspace)
  ("x" "close workspace" tab-bar-close-tab)
  ("r" "rename workspace" tab-bar-rename-tab)
  ("p" "project workspace" tabspaces-open-or-create-project-and-workspace)
  ("b" "switch buffer & tab" tabspaces-switch-buffer-and-tab)
  ("c" "clear workspace buffers" tabspaces-clear-buffers)
  ("s" "save session" tabspaces-save-session)
  ("S" "save project session" tabspaces-save-current-project-session)
  ("l" "restore session" tabspaces-restore-session)
  ("]" "next workspace" tab-bar-switch-to-next-tab)
  ("[" "previous workspace" tab-bar-switch-to-prev-tab)
  ("`" "recent workspace" tab-bar-switch-to-recent-tab))

(deus-define-menu deus-quit-map
  ("d" "restart daemon" deus-restart-daemon)
  ("f" "delete frame" delete-frame)
  ("K" "kill Emacs" save-buffers-kill-emacs)
  ("l" "restore session" tabspaces-restore-session)
  ("L" "restore desktop" desktop-read)
  ("q" "quit Emacs" save-buffers-kill-terminal)
  ("Q" "quit without saving" deus-quit-without-saving)
  ("r" "restart Emacs" restart-emacs)
  ("s" "save session" tabspaces-save-session)
  ("S" "save project session" tabspaces-save-current-project-session))

(deus-define-menu deus-search-map
  ("a" "resume avy jump" avy-resume)
  ("B" "search open buffers" consult-line-multi)
  ("d" "search directory" deus-search-directory)
  ("D" "search other directory" deus-search-other-directory)
  ("e" "search config" deus-search-config)
  ("f" "find files" consult-fd)
  ("h" "jump to heading/outline" consult-outline)
  ("i" "jump to symbol" consult-imenu)
  ("I" "jump to symbol in buffers" consult-imenu-multi)
  ("j" "jump list" consult-global-mark)
  ("k" "look up docs" devdocs-lookup)
  ("K" "install docs" devdocs-install)
  ("m" "jump to bookmark" consult-bookmark)
  ("o" "look up online" eww-search-words)
  ("p" "search project" deus-search-project)
  ("P" "search other project" deus-search-other-project)
  ("r" "jump to mark" consult-mark)
  ("R" "query replace" query-replace)
  ("s" "search buffer" deus-search-buffer)
  ("S" "search buffer for symbol" deus-search-buffer-symbol)
  ("t" "dictionary" dictionary-lookup-definition)
  ("v" "focus matching lines" consult-focus-lines))

(deus-define-menu deus-toggle-map
  ("+" "zoom in" text-scale-increase)
  ("-" "zoom out" text-scale-decrease)
  ("a" "table alignment (valign)" valign-mode)
  ("b" "big text" global-text-scale-adjust)
  ("c" "fill column indicator" global-display-fill-column-indicator-mode)
  ("d" "git gutter" diff-hl-mode)
  ("f" "flymake" flymake-mode)
  ("F" "fullscreen" toggle-frame-fullscreen)
  ("g" "pulse on jumps" pulsar-global-mode)
  ("h" "inlay hints" eglot-inlay-hints-mode)
  ("i" "indent guides" indent-bars-mode)
  ("I" "indent with tabs" indent-tabs-mode)
  ("l" "line numbers" display-line-numbers-mode)
  ("o" "inline diagnostics" sideline-mode)
  ("p" "org property drawers" org-tidy-mode)
  ("r" "read-only" read-only-mode)
  ("s" "spell checker" jinx-mode)
  ("T" "workspace tab bar" tab-bar-mode)
  ("v" "visible mode" visible-mode)
  ("w" "soft line wrapping" visual-line-mode)
  ("W" "whitespace" whitespace-mode)
  ("z" "focus section" logos-focus-mode))

(deus-define-menu deus-git-find-map
  ("c" "find commit" magit-show-commit)
  ("f" "find file" magit-find-file)
  ("g" "find gitconfig" magit-find-git-config-file))

(deus-define-menu deus-git-list-map
  ("r" "list repositories" magit-list-repositories)
  ("s" "list submodules" magit-list-submodules))

(deus-define-menu deus-git-create-map
  ("b" "branch" magit-branch-and-checkout)
  ("c" "commit" magit-commit-create)
  ("f" "fixup" magit-commit-fixup)
  ("r" "initialize repo" magit-init)
  ("R" "clone repo" magit-clone))

(deus-define-menu deus-git-map
  ("." "magit file dispatch" magit-file-dispatch)
  ("/" "magit dispatch" magit-dispatch)
  ("[" "previous hunk" diff-hl-previous-hunk)
  ("]" "next hunk" diff-hl-next-hunk)
  ("b" "switch branch" magit-branch-checkout)
  ("B" "blame" magit-blame-addition)
  ("c" "create" deus-git-create-map)
  ("D" "delete file" magit-file-delete)
  ("f" "find" deus-git-find-map)
  ("F" "fetch" magit-fetch)
  ("g" "status" magit-status)
  ("G" "status here" magit-status-here)
  ("h" "file history" git-timemachine)
  ("H" "show hunk" diff-hl-show-hunk)
  ("l" "list" deus-git-list-map)
  ("d" "diff this file" magit-diff-buffer-file)
  ("L" "file log" magit-log-buffer-file)
  ("p" "push" magit-push)
  ("P" "pull" magit-pull)
  ("r" "revert hunk" diff-hl-revert-hunk)
  ("R" "revert file" vc-revert)
  ("s" "stage hunk" diff-hl-stage-current-hunk)
  ("S" "stage file" magit-file-stage)
  ("t" "list todos" magit-todos-list)
  ("U" "unstage file" magit-file-unstage)
  ("z" "stash" magit-stash))

(deus-define-menu deus-window-map
  ("=" "balance windows" balance-windows)
  ("d" "close window" delete-window)
  ("h" "window left" windmove-left)
  ("H" "swap with window left" windmove-swap-states-left)
  ("j" "window below" windmove-down)
  ("J" "swap with window below" windmove-swap-states-down)
  ("k" "window above" windmove-up)
  ("K" "swap with window above" windmove-swap-states-up)
  ("l" "window right" windmove-right)
  ("L" "swap with window right" windmove-swap-states-right)
  ("o" "close other windows" delete-other-windows)
  ("p" "last window" deus-window-last-used)
  ("q" "quit window" deus-window-quit)
  ("s" "split below" split-window-below)
  ("T" "tear off window" tear-off-window)
  ("u" "undo layout" winner-undo)
  ("U" "redo layout" winner-redo)
  ("v" "split right" split-window-right)
  ("w" "ace window" ace-window)
  ("W" "previous window" deus-window-previous)
  ("x" "close popups" deus-close-popups))

(deus-define-menu deus-surround-map
  ("a" "add pair" deus-embrace-add)
  ("s" "add pair" deus-embrace-add)
  ("d" "delete pair" deus-embrace-delete)
  ("c" "change pair" deus-embrace-change)
  ("?" "embrace menu" embrace-commander))

(deus-define-menu deus-next-map
  ("d" "next error" flymake-goto-next-error)
  ("e" "next edit" goto-last-change-reverse)
  ("g" "next hunk" diff-hl-next-hunk)
  ("b" "next buffer" next-buffer)
  ("f" "next function" deus-next-defun)
  ("j" "next jump" better-jumper-jump-forward)
  ("t" "next TODO" hl-todo-next))

(deus-define-menu deus-prev-map
  ("d" "prev error" flymake-goto-prev-error)
  ("e" "prev edit" goto-last-change)
  ("g" "prev hunk" diff-hl-previous-hunk)
  ("b" "prev buffer" previous-buffer)
  ("f" "prev function" deus-prev-defun)
  ("j" "prev jump" better-jumper-jump-backward)
  ("t" "prev TODO" hl-todo-previous))

;;; Macros and Normal-state bindings
;; Meow forbids ending a kmacro from keypad state (`meow-end-or-call-kmacro`
;; aborts on `meow-keypad-mode-p`), and this keyboard has no F-key row (`F3`/`F4`
;; require the `fn` layer). Binding Normal-state `M` (record/insert counter) and
;; `F` (end/call macro) directly to Emacs's `kmacro-start-macro-or-insert-counter`
;; and `kmacro-end-or-call-macro` lets Meow automatically remap both in Normal
;; and Beacon multi-cursor states. Secondary macro tools live under `SPC r`.

(deus-define-menu deus-macro-map
  ("a" "name last macro" kmacro-name-last-macro)
  ("c" "set counter" kmacro-set-counter)
  ("e" "edit last macro" kmacro-edit-macro)
  ("f" "set counter format" kmacro-set-format)
  ("k" "view last macro" kmacro-view-macro-repeat)
  ("l" "apply macro to lines" meow-kmacro-lines)
  ("m" "apply macro to matches" meow-kmacro-matches)
  ("n" "next macro in ring" kmacro-cycle-ring-next)
  ("p" "previous macro in ring" kmacro-cycle-ring-previous))

(deus-define-keys meow-normal-state-keymap
  '("V" "expand AST region" deus-expreg-expand)
  '("C" "contract AST region" deus-expreg-contract)
  '("N" "goto last change" goto-last-change)
  '("M" "record macro / counter" kmacro-start-macro-or-insert-counter)
  '("F" "end or call macro" kmacro-end-or-call-macro)
  '("S" "surround" deus-surround-map)
  '("M-j" "move down" deus-move-down)
  '("M-k" "move up" deus-move-up)
  '("TAB" "toggle fold" deus-fold-toggle)
  '("<tab>" "toggle fold" deus-fold-toggle)
  '("<backtab>" "toggle all folds" deus-fold-toggle-all)
  '(">" "indent right" deus-indent-right)
  '("<" "indent left" deus-indent-left)
  '("}" "next" deus-next-map)
  '("{" "prev" deus-prev-map))

(deus-define-keys help-map
  '("." "documentation at point" deus-doc-at-point)
  '("?" "meow cheatsheet" meow-cheatsheet)
  '("K" "keybindings guide" deus-open-keybindings)
  '("C-f" "describe function" helpful-callable))

(deus-define-menu deus-fold-map
  ("a" "toggle fold" deus-fold-toggle)
  ("c" "close fold" deus-fold-close)
  ("M" "close all folds" deus-fold-close-all)
  ("o" "open fold" deus-fold-open)
  ("R" "open all folds" deus-fold-open-all)
  ("z" "toggle fold" deus-fold-toggle))

;;; Leader Layer 1 (mode-specific-map)

(deus-define-keys
 mode-specific-map
 '("SPC" "project file" project-find-file)
 '("/" "search project" deus-search-project)
 '("," "switch buffer" consult-buffer)
 '("." "find file" find-file)
 '("*" "project symbol" deus-search-project-symbol)
 '("`" "last buffer" meow-last-buffer)
 '("'" "resume search" vertico-repeat)
 '(";" "eval expr" pp-eval-expression)
 '(":" "M-x" execute-extended-command)
 '("~" "side windows" window-toggle-side-windows)
 '("?" "meow cheatsheet" meow-cheatsheet)
 '("a" "code actions" deus-code-actions)
 '("j" "jump chars" avy-goto-char-timer)
 '("J" "jump line" avy-goto-line)
 '("k" "embark act" embark-act)
 '("K" "embark dwim" embark-dwim)
 '("d" "duplicate" duplicate-dwim)
 '("S" "correct spelling" jinx-correct)
 '("u" "universal arg" meow-universal-argument)
 '("U" "undo tree" vundo))

(deus-define-keys
 mode-specific-map
 '("TAB" "workspace" deus-workspace-map)
 '("A" "agent" deus-agent-map)
 '("b" "buffer" deus-buffer-map)
 '("e" "errors" deus-errors-map)
 '("f" "file" deus-file-map)
 '("i" "insert" deus-insert-map)
 '("l" "code" deus-code-map)
 '("n" "notes" deus-notes-map)
 '("o" "open" deus-open-map)
 '("p" "project" deus-project-map)
 '("q" "quit" deus-quit-map)
 '("r" "macros" deus-macro-map)
 '("s" "search" deus-search-map)
 '("t" "toggle" deus-toggle-map)
 '("v" "git" deus-git-map)
 '("w" "window" deus-window-map)
 '("z" "folds" deus-fold-map))

(keymap-global-set "C-." #'embark-act)
(keymap-global-set "C-;" #'deus-iedit-dwim)
(keymap-global-set "C-o" #'better-jumper-jump-backward)
(keymap-global-set "M-o" #'better-jumper-jump-forward)
(keymap-global-set "<remap> <describe-function>" #'helpful-callable)
(keymap-global-set "<remap> <describe-variable>" #'helpful-variable)
(keymap-global-set "<remap> <describe-key>" #'helpful-key)
(keymap-global-set "<remap> <describe-command>" #'helpful-command)
(keymap-set meow-keymap "<remap> <describe-key>" #'helpful-key)

(setq windmove-allow-all-windows t)
(keymap-global-set "M-<left>" #'windmove-left)
(keymap-global-set "M-<right>" #'windmove-right)
(keymap-global-set "M-<up>" #'windmove-up)
(keymap-global-set "M-<down>" #'windmove-down)


(defvar deus-keypad-hints nil)

;; `meow-keypad' filters `meow-keypad-literal-prefix' (`SPC') from the top-level
;; leader popup even though literal prefix only applies after a first key is typed.
(defun deus-keypad-show-leader-spc (km)
  "Restore top-level `SPC' (with its label) in `meow-keypad' popup KM."
  (when (and (keymapp km)
             (null meow--keypad-keys)
             (not meow--use-literal)
             (not meow--use-meta)
             (not meow--use-both))
    (when-let* ((leader (if (stringp meow-keypad-leader-dispatch)
                            (meow--keypad-lookup-key
                             (read-kbd-macro meow-keypad-leader-dispatch))
                          (or meow-keypad-leader-dispatch
                              (alist-get 'leader meow-keymap-alist))))
                (key (vector meow-keypad-literal-prefix)))
      (unless (lookup-key km key)
        (map-keymap
         (lambda (k def)
           (when (equal k meow-keypad-literal-prefix)
             (define-key km (vector (meow--get-event-key k))
               (funcall meow-keypad-get-title-function def))))
         leader))))
  km)

(advice-add 'meow--keypad-get-keymap-for-describe :filter-return #'deus-keypad-show-leader-spc)

(defun deus-keypad-lookup ()
  "Return what Meow's keypad finds for its keys, trying the literal key last."
  (let ((def (meow--keypad-lookup-key (kbd (meow--keypad-format-keys nil)))))
    (if (and (not (keymapp def)) (not (commandp def t))
             (eq 'control (caar meow--keypad-keys)))
        (progn (setcar meow--keypad-keys (cons 'literal (cdar meow--keypad-keys)))
               (deus-keypad-lookup))
      def)))

(defun deus-keypad-run (typed)
  "Return the command Meow's keypad runs after SPC and TYPED, a list of keys."
  (let ((meow--keypad-keys nil) (meow--keypad-base-keymap nil)
        (meow--use-literal nil) (meow--use-meta nil) (meow--use-both nil))
    (catch 'done
      (while typed
        (let* ((key (pop typed))
               (event (aref (kbd key) 0)))
          (cond (meow--use-literal (push (cons 'literal key) meow--keypad-keys)
                                   (setq meow--use-literal nil))
                (meow--use-both (push (cons 'both key) meow--keypad-keys)
                                (setq meow--use-both nil))
                (meow--use-meta (push (cons 'meta key) meow--keypad-keys)
                                (setq meow--use-meta nil))
                ((and (equal event meow-keypad-meta-prefix)
                      (meow--keypad-has-sub-meta-keymap-p))
                 (setq meow--use-meta t))
                ((and (equal event meow-keypad-ctrl-meta-prefix)
                      (meow--keypad-has-sub-meta-keymap-p))
                 (setq meow--use-both t))
                ((and (equal event meow-keypad-literal-prefix) meow--keypad-keys)
                 (setq meow--use-literal t))
                (meow--keypad-keys (push (cons 'control key) meow--keypad-keys))
                ((alist-get event meow-keypad-start-keys)
                 (push (cons 'control (meow--parse-input-event
                                       (alist-get event meow-keypad-start-keys)))
                       meow--keypad-keys))
                (t (if-let* ((keymap (meow--get-leader-keymap)))
                       (setq meow--keypad-base-keymap keymap)
                     (setq meow--keypad-keys (meow--parse-string-to-keypad-keys
                                              meow-keypad-leader-dispatch)))
                   (push (cons 'literal key) meow--keypad-keys)))
          (unless (or meow--use-literal meow--use-meta meow--use-both)
            (let ((def (deus-keypad-lookup)))
              (cond ((keymapp def))
                    ((commandp def t) (throw 'done (and (null typed) def)))
                    (t (throw 'done nil))))))))))

(defun deus-keypad-key-options (event)
  "Return the ways to type EVENT after a keypad prefix, as lists of keys."
  (let ((mods (event-modifiers event))
        (base (single-key-description (event-basic-type event))))
    (cond ((null mods) (list (list (single-key-description event))
                             (list "SPC" (single-key-description event))))
          ((equal mods '(control)) (list (list base)))
          ((equal mods '(meta)) (list (list "m" base)))
          ((seq-set-equal-p mods '(control meta)) (list (list "g" base))))))

(defun deus-keypad-candidates (keys)
  "Return the keypad key lists that might type KEYS, shortest first."
  (let* ((events (append keys nil))
         (first (car events))
         (heads (pcase first
                  (?\C-c (append (and (cadr events) (null (event-modifiers (cadr events)))
                                      (list (cons (list (single-key-description (cadr events)))
                                                  (cddr events))))
                                 (list (cons (list "c") (cdr events)))))
                  (?\C-x (list (cons (list "x") (cdr events))))
                  (?\C-h (list (cons (list "h") (cdr events))))
                  (_ (let ((mods (event-modifiers first)))
                       (when (or (equal mods '(meta)) (seq-set-equal-p mods '(control meta)))
                         (list (cons (car (deus-keypad-key-options first))
                                     (cdr events)))))))))
    (sort (seq-mapcat
           (pcase-lambda (`(,head . ,rest))
             (let ((tails (list nil)))
               (dolist (event rest)
                 (let ((options (deus-keypad-key-options event)))
                   (setq tails (and options
                                    (seq-mapcat (lambda (tail)
                                                  (mapcar (lambda (o) (append tail o)) options))
                                                tails)))))
               (mapcar (lambda (tail) (append head tail)) tails)))
           heads)
          (lambda (a b) (< (length a) (length b))))))

(defun deus-keypad-description (keys)
  "Return KEYS as typed with SPC in Meow, or nil if the keypad can't type them."
  (when (and (bound-and-true-p meow-global-mode) (> (length keys) 0))
    (let ((deus-keypad-hints nil)
          (keys (vconcat keys)))
      (with-current-buffer (if-let* (((minibufferp))
                                     (window (minibuffer-selected-window)))
                               (window-buffer window)
                             (current-buffer))
        (when-let* ((target (key-binding keys))
                    ((commandp target t)))
          (seq-some (lambda (typed)
                      (and (eq (deus-keypad-run typed) target)
                           (string-join (cons "SPC" typed) " ")))
                    (deus-keypad-candidates keys)))))))

(defun deus-keypad-key-description (describe keys &optional prefix)
  "Call DESCRIBE on KEYS and PREFIX, using Meow keys inside hints."
  (or (and deus-keypad-hints (null prefix)
           (ignore-errors (deus-keypad-description keys)))
      (funcall describe keys prefix)))

(defun deus-with-keypad-hints (function &rest args)
  "Call FUNCTION with ARGS, describing keys the Meow way."
  (let ((deus-keypad-hints t))
    (apply function args)))

(defun deus-helpful-global-keypad-hints (function command keymap &rest args)
  "Call FUNCTION on COMMAND, KEYMAP and ARGS, using Meow keys for `global-map'."
  (let ((deus-keypad-hints (eq keymap global-map)))
    (apply function command keymap args)))

(advice-add 'key-description :around #'deus-keypad-key-description)
(advice-add 'execute-extended-command--describe-binding-msg :around #'deus-with-keypad-hints)
(with-eval-after-load 'marginalia
  (advice-add 'marginalia-annotate-binding :around #'deus-with-keypad-hints))
(with-eval-after-load 'helpful
  (advice-add 'helpful--key-sequences :around #'deus-helpful-global-keypad-hints)
  (advice-add 'helpful--format-commands :around #'deus-with-keypad-hints))
(with-eval-after-load 'embark
  (advice-add 'embark-bindings :around #'deus-with-keypad-hints))
