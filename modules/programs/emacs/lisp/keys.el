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

(defun geo-define-keys (map &rest bindings)
  "Bind BINDINGS in MAP; each is (KEY LABEL DEFINITION)."
  (dolist (binding bindings map)
    (pcase-let ((`(,key ,label ,definition) binding))
      (when (and (symbolp definition) (not (fboundp definition))
                 (boundp definition) (keymapp (symbol-value definition)))
        (setq definition (symbol-value definition)))
      (define-key map (kbd key) (cons label definition)))))

(defmacro geo-define-menu (name &rest bindings)
  "Define NAME as a keymap holding BINDINGS, each (KEY LABEL DEFINITION)."
  `(progn
     (defvar ,name (make-sparse-keymap))
     (geo-define-keys ,name ,@(mapcar (lambda (b) `'(,@b)) bindings))))

(defun geo-code-actions (beg &optional end)
  "Pick a code action from a list, even when only one applies."
  (interactive (eglot--code-action-bounds))
  (eglot-server-capable-or-lose :codeActionProvider)
  (eglot--read-execute-code-action (eglot-code-actions beg end)
                                   (eglot--current-server-or-lose)))

(defun geo-doc-at-point ()
  "Show documentation at point in a floating box (GUI) or the bottom popup (TTY)."
  (interactive)
  (if (display-graphic-p)
      (call-interactively #'eldoc-box-help-at-point)
    (call-interactively #'eldoc-doc-buffer)))

(defun geo-lsp-start ()
  "Start a language server for this buffer, or reconnect the running one."
  (interactive)
  (if (eglot-current-server)
      (call-interactively #'eglot-reconnect)
    (call-interactively #'eglot)))

(defun geo-error-at-point ()
  "Show the full text of the errors at point."
  (interactive)
  (if-let* ((diagnostics (flymake-diagnostics (point))))
      (message "%s" (mapconcat #'flymake-diagnostic-text diagnostics "\n"))
    (message "No error at point")))

(defun geo-search-project ()
  "Search the project, pre-filling any active single-line Meow selection."
  (interactive)
  (consult-ripgrep nil (geo-selected-text)))

(defun geo-search-project-symbol ()
  "Search the project for the selection, or else the symbol at point."
  (interactive)
  (consult-ripgrep nil (or (geo-selected-text) (thing-at-point 'symbol t))))

(defun geo-search-directory ()
  "Search the current directory."
  (interactive)
  (consult-ripgrep default-directory))

(defun geo-search-other-directory ()
  "Search a directory chosen from a prompt."
  (interactive)
  (consult-ripgrep (read-directory-name "Search directory: ")))

(defun geo-search-config ()
  "Search this Emacs config's source."
  (interactive)
  (consult-ripgrep geo-config-source))

(defun geo-search-other-project ()
  "Search a project chosen from a prompt."
  (interactive)
  (consult-ripgrep (project-prompt-project-dir)))

(defun geo-search-buffer ()
  "Search this buffer, pre-filling any active single-line Meow selection."
  (interactive)
  (consult-line (geo-selected-text)))

(defun geo-search-buffer-symbol ()
  "Search this buffer for the selection, or else the symbol at point."
  (interactive)
  (consult-line (or (geo-selected-text) (thing-at-point 'symbol t))))

(defun geo-align-regexp ()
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

(defun geo-toggle-narrow ()
  "Widen a narrowed buffer, or narrow to the region or the defun."
  (interactive)
  (cond ((buffer-narrowed-p) (widen))
        ((region-active-p) (narrow-to-region (region-beginning) (region-end)))
        (t (narrow-to-defun))))

(defun geo-open-keybindings ()
  "Open the key reference in another window."
  (interactive)
  (unless (file-readable-p geo-keybindings-file)
    (user-error "Key reference is missing: %s" geo-keybindings-file))
  (pop-to-buffer (find-file-noselect geo-keybindings-file) t)
  (setq buffer-read-only t)
  (goto-char (point-min)))

(defun geo-kill-all-buffers ()
  "Kill every ordinary buffer and switch to `*scratch*'."
  (interactive)
  (when (yes-or-no-p "Kill all buffers? ")
    (save-some-buffers)
    (dolist (buffer (buffer-list))
      (unless (or (equal (buffer-name buffer) "*scratch*")
                  (string-prefix-p " " (buffer-name buffer)))
        (kill-buffer buffer)))
    (scratch-buffer)))

(defun geo-kill-other-buffers ()
  "Kill every buffer except this one."
  (interactive)
  (when (yes-or-no-p "Kill all other buffers? ")
    (dolist (buffer (buffer-list))
      (unless (or (eq buffer (current-buffer))
                  (string-prefix-p " " (buffer-name buffer)))
        (kill-buffer buffer)))))

(defun geo-new-buffer ()
  "Open a new empty buffer."
  (interactive)
  (switch-to-buffer (generate-new-buffer "untitled")))

(defun geo-save-all-buffers ()
  "Save every modified file buffer."
  (interactive)
  (save-some-buffers t))

(defun geo-copy-buffer ()
  "Copy the whole buffer."
  (interactive)
  (kill-new (buffer-substring-no-properties (point-min) (point-max)))
  (message "Copied the buffer"))

(defun geo-sudo-file-name (file)
  "Return FILE opened through sudo."
  (concat "/sudo::" (expand-file-name file)))

(defun geo-sudo-find-file (file)
  "Open FILE as root."
  (interactive "FSudo find file: ")
  (find-file (geo-sudo-file-name file)))

(defun geo-sudo-this-file ()
  "Open this buffer's file again as root."
  (interactive)
  (unless buffer-file-name (user-error "This buffer isn't visiting a file"))
  (find-alternate-file (geo-sudo-file-name buffer-file-name)))

(defun geo-copy-this-file (new)
  "Copy this buffer's file to NEW and open the copy."
  (interactive (list (read-file-name "Copy to: ")))
  (unless buffer-file-name (user-error "This buffer isn't visiting a file"))
  (copy-file buffer-file-name new 1)
  (find-file new))

(defun geo-delete-this-file ()
  "Delete this buffer's file and kill the buffer."
  (interactive)
  (let ((file (or buffer-file-name (user-error "This buffer isn't visiting a file"))))
    (when (yes-or-no-p (format "Delete %s? " (abbreviate-file-name file)))
      (delete-file file t)
      (kill-buffer))))

(defun geo-find-in-emacs-directory ()
  "Find a file in the deployed Emacs directory."
  (interactive)
  (consult-fd user-emacs-directory))

(defun geo-browse-emacs-directory ()
  "Browse the deployed Emacs directory."
  (interactive)
  (dired user-emacs-directory))

(defun geo-find-in-config ()
  "Find a file in this Emacs config's source."
  (interactive)
  (consult-fd geo-config-source))

(defun geo-browse-config ()
  "Browse this Emacs config's source."
  (interactive)
  (dired geo-config-source))

(defun geo-find-file-here ()
  "Find a file under the current directory."
  (interactive)
  (consult-fd default-directory))

(defun geo-copy-file-path ()
  "Copy this buffer's file path."
  (interactive)
  (let ((path (or buffer-file-name default-directory)))
    (kill-new (abbreviate-file-name path))
    (message "Copied %s" (abbreviate-file-name path))))

(defun geo-copy-project-file-path ()
  "Copy this buffer's file path relative to the project."
  (interactive)
  (let* ((path (or buffer-file-name default-directory))
         (project (project-current))
         (relative (if project (file-relative-name path (project-root project)) path)))
    (kill-new relative)
    (message "Copied %s" relative)))

(defun geo-insert-file-name ()
  "Insert this buffer's file name."
  (interactive)
  (insert (file-name-nondirectory (or buffer-file-name (buffer-name)))))

(defun geo-insert-file-path ()
  "Insert this buffer's full file path."
  (interactive)
  (insert (abbreviate-file-name (or buffer-file-name default-directory))))

(defun geo-insert-shell-output (command)
  "Insert the output of the shell COMMAND."
  (interactive (list (read-shell-command "Insert output of: ")))
  (insert (string-trim-right (shell-command-to-string command))))

(defun geo-eval-buffer-or-region ()
  "Evaluate the region, or the whole buffer, as Emacs Lisp."
  (interactive)
  (if (region-active-p)
      (eval-region (region-beginning) (region-end))
    (eval-buffer))
  (message "Evaluated"))

(defun geo-project-edit-dir-locals ()
  "Open the project's .dir-locals.el."
  (interactive)
  (find-file (expand-file-name ".dir-locals.el" (project-root (project-current t)))))

(defun geo-project-find-file-other ()
  "Find a file in a project chosen from a prompt."
  (interactive)
  (let ((default-directory (project-prompt-project-dir)))
    (call-interactively #'project-find-file)))

(defun geo-project-save-buffers ()
  "Save every modified buffer in the current project."
  (interactive)
  (let ((root (project-root (project-current t))))
    (save-some-buffers t (lambda ()
                           (and buffer-file-name
                                (file-in-directory-p buffer-file-name root))))))

(defun geo-restart-daemon ()
  "Save, then restart the Emacs daemon through systemd."
  (interactive)
  (save-some-buffers)
  (when (yes-or-no-p "Restart the Emacs daemon? Every frame closes. ")
    (call-process "systemctl" nil 0 nil "--user" "restart" "emacs.service")))

(defun geo-quit-without-saving ()
  "Stop Emacs without saving, after asking."
  (interactive)
  (when (yes-or-no-p "Quit Emacs without saving? ")
    (kill-emacs 1)))

(defun geo-window-previous ()
  "Select the previous window."
  (interactive)
  (other-window -1))

(defun geo-window-last-used ()
  "Select the window used before this one."
  (interactive)
  (if-let* ((window (get-mru-window nil t t)))
      (select-window window)
    (user-error "No other window")))

(defun geo-window-quit ()
  "Close this window, or the frame when it is the last ordinary one."
  (interactive)
  (if (or (one-window-p) (eq (selected-window) (window-main-window)))
      (delete-frame)
    (delete-window)))

(defvar-keymap geo-zoom-repeat-map
  :repeat t
  "+" #'text-scale-increase
  "=" #'text-scale-increase
  "-" #'text-scale-decrease)

;;; Leader menus (Layer 2 / 3)

(geo-define-menu geo-buffer-map
  ("-" "toggle narrowing" geo-toggle-narrow)
  ("b" "switch buffer" consult-buffer)
  ("d" "kill buffer" kill-current-buffer)
  ("i" "ibuffer" ibuffer)
  ("K" "kill all buffers" geo-kill-all-buffers)
  ("l" "last buffer" meow-last-buffer)
  ("m" "set bookmark" bookmark-set)
  ("M" "delete bookmark" bookmark-delete)
  ("n" "next buffer" next-buffer)
  ("N" "new empty buffer" geo-new-buffer)
  ("O" "kill other buffers" geo-kill-other-buffers)
  ("p" "previous buffer" previous-buffer)
  ("r" "revert buffer" revert-buffer)
  ("R" "rename buffer" rename-buffer)
  ("S" "save all buffers" geo-save-all-buffers)
  ("x" "scratch buffer" scratch-buffer)
  ("y" "copy buffer" geo-copy-buffer))

(geo-define-menu geo-errors-map
  ("e" "error at point" geo-error-at-point)
  ("l" "buffer errors" flymake-show-buffer-diagnostics)
  ("L" "project errors" flymake-show-project-diagnostics)
  ("n" "next error" flymake-goto-next-error)
  ("p" "previous error" flymake-goto-prev-error)
  ("s" "search errors" consult-flymake))

(geo-define-menu geo-file-map
  ("c" "open project editorconfig" editorconfig-find-current-editorconfig)
  ("C" "copy this file" geo-copy-this-file)
  ("d" "find directory" dired)
  ("D" "delete this file" geo-delete-this-file)
  ("e" "find file in emacs.d" geo-find-in-emacs-directory)
  ("E" "browse emacs.d" geo-browse-emacs-directory)
  ("f" "find file" find-file)
  ("F" "find file from here" geo-find-file-here)
  ("j" "jump to directory" consult-dir)
  ("l" "locate file" consult-locate)
  ("p" "find file in config" geo-find-in-config)
  ("P" "browse config" geo-browse-config)
  ("q" "quick access directory" dirvish-quick-access)
  ("r" "recent files" consult-recent-file)
  ("R" "rename/move file" rename-visited-file)
  ("s" "save file" save-buffer)
  ("S" "save file as" write-file)
  ("u" "sudo find file" geo-sudo-find-file)
  ("U" "sudo this file" geo-sudo-this-file)
  ("y" "copy file path" geo-copy-file-path)
  ("Y" "copy project file path" geo-copy-project-file-path))

(geo-define-menu geo-insert-map
  ("e" "emoji" emoji-search)
  ("f" "file name" geo-insert-file-name)
  ("F" "file path" geo-insert-file-path)
  ("p" "shell command output" geo-insert-shell-output)
  ("r" "from register" consult-register)
  ("s" "snippet" yas-insert-snippet)
  ("u" "unicode" insert-char)
  ("y" "from kill ring" consult-yank-pop))

(geo-define-menu geo-debug-map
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

(geo-define-menu geo-code-map
  ("=" "align regexp" geo-align-regexp)
  ("a" "code actions" geo-code-actions)
  ("b" "go back" xref-go-back)
  ("c" "compile" compile)
  ("C" "recompile" recompile)
  ("d" "find definition" xref-find-definitions)
  ("D" "find references" xref-find-references)
  ("e" "evaluate buffer/region" geo-eval-buffer-or-region)
  ("f" "format buffer" apheleia-format-buffer)
  ("i" "find implementations" eglot-find-implementation)
  ("j" "find workspace symbol" xref-find-apropos)
  ("k" "documentation at point" geo-doc-at-point)
  ("l" "start or restart LSP" geo-lsp-start)
  ("o" "organize imports" eglot-code-action-organize-imports)
  ("r" "rename" eglot-rename)
  ("t" "find type definition" eglot-find-typeDefinition)
  ("u" "iedit occurrences" geo-iedit-dwim)
  ("U" "iedit in defun" geo-iedit-defun)
  ("w" "delete trailing whitespace" delete-trailing-whitespace)
  ("x" "debug" geo-debug-map))

(geo-define-menu geo-write-snapshot-map
  ("s" "save snapshot" geo-novel-snapshot)
  ("d" "diff snapshot" geo-novel-snapshot-diff)
  ("r" "restore snapshot" geo-novel-snapshot-restore))

(geo-define-menu geo-write-remark-map
  ("m" "highlight / mark" org-remark-mark)
  ("o" "open margin note" org-remark-open)
  ("n" "next margin note" org-remark-view-next)
  ("p" "prev margin note" org-remark-view-prev)
  ("d" "remove margin note" org-remark-remove)
  ("t" "toggle margin notes" org-remark-toggle))

(geo-define-menu geo-write-map
  ("[" "previous section" logos-backward-page-dwim)
  ("]" "next section" logos-forward-page-dwim)
  ("a" "add chapter" binder-add-file)
  ("A" "assemble scenes (frankenstein)" geo-novel-stitch-chapter)
  ("b" "chapter sidebar" binder-toggle-sidebar)
  ("c" "centered prose (olivetti)" olivetti-mode)
  ("d" "cuttings trash (palimpsest)" palimpsest-mode)
  ("e" "compile / export novel" geo-novel-compile)
  ("f" "focus section (logos)" logos-focus-mode)
  ("F" "serif book font" geo-serif-prose-mode)
  ("g" "session word goal" geo-writing-goal)
  ("h" "hemingway lock" geo-hemingway-mode)
  ("H" "writing history & streaks" geo-writing-history)
  ("i" "chapter notes" binder-toggle-notes)
  ("k" "prose lint (harper)" geo-prose-lint-mode)
  ("l" "thesaurus (synonyms)" synosaurus-choose-and-replace)
  ("L" "wordnet browser" wordnut-search)
  ("m" "margin notes" geo-write-remark-map)
  ("M" "metadata & revision studio" geo-novel-meta-dispatch)
  ("n" "next chapter" binder-next)
  ("N" "new novel project" geo-novel-new)
  ("o" "manuscript organizer" geo-novel-organizer)
  ("p" "previous chapter" binder-previous)
  ("r" "writing report" geo-writing-report)
  ("s" "snapshots" geo-write-snapshot-map)
  ("S" "new loose scene" geo-novel-new-scene)
  ("t" "typewriter centering" geo-typewriter-mode)
  ("w" "writing mode (zen)" geo-writing-mode)
  ("x" "prose checks (offline)" geo-prose-check-mode))

(geo-define-menu geo-org-table-map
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

(geo-define-menu geo-bib-map
  ("c" "insert citation" citar-insert-citation)
  ("o" "open PDF or URL" citar-open)
  ("n" "open/create lit note" citar-open-notes)
  ("l" "lookup paper (DOI/arXiv)" biblio-lookup)
  ("p" "annotate PDF (org-noter)" org-noter)
  ("r" "refresh bibliography" geo-bib-refresh))

(geo-define-menu geo-transclusion-map
  ("a" "add transclusion" org-transclusion-add)
  ("A" "add all transclusions" org-transclusion-add-all)
  ("r" "remove transclusion" org-transclusion-remove)
  ("R" "remove all transclusions" org-transclusion-remove-all)
  ("m" "toggle transclusion mode" org-transclusion-mode)
  ("o" "open source note" org-transclusion-open-source)
  ("l" "live-sync transclusion" org-transclusion-live-sync-start))

(geo-define-menu geo-notes-map
  ("a" "add alias" org-roam-alias-add)
  ("b" "bib & research" geo-bib-map)
  ("c" "capture (GTD/project/link)" org-capture)
  ("d" "today's daily note" org-roam-dailies-goto-today)
  ("D" "daily note for a date" org-roam-dailies-goto-date)
  ("e" "export" org-export-dispatch)
  ("f" "find or create note" org-roam-node-find)
  ("g" "note graph" org-roam-ui-open)
  ("i" "insert note link" org-roam-node-insert)
  ("I" "insert stub link" geo-roam-insert-immediate)
  ("k" "insert link from clipboard" org-cliplink)
  ("l" "backlinks" org-roam-buffer-toggle)
  ("L" "toggle LaTeX math preview" geo-org-latex-preview-dwim)
  ("m" "index notes (MOC)" geo-roam-find-index)
  ("M" "note metadata & studio" geo-org-meta-dispatch)
  ("n" "capture fleeting thought" org-roam-dailies-capture-today)
  ("o" "GTD dashboard" geo-agenda-dashboard)
  ("O" "agenda dispatcher" org-agenda)
  ("p" "toggle inline images" org-toggle-inline-images)
  ("P" "project README TODOs" geo-project-goto-todos)
  ("r" "random note" org-roam-node-random)
  ("R" "add reference (URL/DOI)" org-roam-ref-add)
  ("s" "search notes" geo-notes-search)
  ("t" "table" geo-org-table-map)
  ("T" "tangle code blocks" org-babel-tangle)
  ("v" "paste clipboard image" geo-org-paste-image)
  ("x" "extract subtree to note" org-roam-extract-subtree)
  ("z" "transclusion" geo-transclusion-map))

(geo-define-menu geo-agent-map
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

(geo-define-menu geo-open-map
  ("-" "directory of this file" dired-jump)
  ("a" "GTD dashboard" geo-agenda-dashboard)
  ("b" "default browser" browse-url-of-file)
  ("d" "docker" docker)
  ("e" "file explorer (3-pane)" dirvish)
  ("f" "new frame" make-frame)
  ("F" "select frame" select-frame-by-name)
  ("g" "GTD file" geo-open-gtd)
  ("k" "keybindings guide" geo-open-keybindings)
  ("m" "markdown preview" geo-markdown-preview)
  ("p" "project sidebar" dirvish-side)
  ("r" "RSS feeds (elfeed)" elfeed)
  ("s" "eshell" eshell)
  ("t" "toggle terminal popup" geo-terminal-toggle)
  ("T" "terminal here" geo-terminal-here)
  ("w" "web browser (eww)" eww))

(geo-define-menu geo-project-map
  ("." "browse project" project-find-dir)
  ("!" "run command in root" project-shell-command)
  ("&" "async command in root" project-async-shell-command)
  ("b" "switch project buffer" consult-project-buffer)
  ("c" "compile project" geo-project-compile)
  ("C" "recompile project" project-recompile)
  ("d" "forget project" project-forget-project)
  ("D" "discover projects" project-remember-projects-under)
  ("e" "edit .dir-locals" geo-project-edit-dir-locals)
  ("f" "find file in project" project-find-file)
  ("F" "find file in other project" geo-project-find-file-other)
  ("k" "kill project buffers" project-kill-buffers)
  ("n" "set up nix shell" geo-project-environment-setup)
  ("o" "find sibling file" find-sibling-file)
  ("p" "switch project" tabspaces-open-or-create-project-and-workspace)
  ("s" "save project buffers" geo-project-save-buffers)
  ("t" "project README TODOs" geo-project-goto-todos))

(geo-define-menu geo-workspace-map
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

(geo-define-menu geo-quit-map
  ("d" "restart daemon" geo-restart-daemon)
  ("f" "delete frame" delete-frame)
  ("K" "kill Emacs" save-buffers-kill-emacs)
  ("l" "restore session" tabspaces-restore-session)
  ("L" "restore desktop" desktop-read)
  ("q" "quit Emacs" save-buffers-kill-terminal)
  ("Q" "quit without saving" geo-quit-without-saving)
  ("r" "restart Emacs" restart-emacs)
  ("s" "save session" tabspaces-save-session)
  ("S" "save project session" tabspaces-save-current-project-session))

(geo-define-menu geo-search-map
  ("a" "resume avy jump" avy-resume)
  ("B" "search open buffers" consult-line-multi)
  ("d" "search directory" geo-search-directory)
  ("D" "search other directory" geo-search-other-directory)
  ("e" "search config" geo-search-config)
  ("f" "find files" consult-fd)
  ("h" "jump to heading/outline" consult-outline)
  ("i" "jump to symbol" consult-imenu)
  ("I" "jump to symbol in buffers" consult-imenu-multi)
  ("j" "jump list" consult-global-mark)
  ("k" "look up docs" devdocs-lookup)
  ("K" "install docs" devdocs-install)
  ("m" "jump to bookmark" consult-bookmark)
  ("o" "look up online" eww-search-words)
  ("p" "search project" geo-search-project)
  ("P" "search other project" geo-search-other-project)
  ("r" "jump to mark" consult-mark)
  ("R" "query replace" query-replace)
  ("s" "search buffer" geo-search-buffer)
  ("S" "search buffer for symbol" geo-search-buffer-symbol)
  ("t" "dictionary" dictionary-lookup-definition)
  ("v" "focus matching lines" consult-focus-lines))

(geo-define-menu geo-toggle-map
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
  ("L" "auto LaTeX previews" org-fragtog-mode)
  ("o" "inline diagnostics" sideline-mode)
  ("O" "centered prose (olivetti)" olivetti-mode)
  ("p" "org property drawers" org-tidy-mode)
  ("r" "read-only" read-only-mode)
  ("s" "spell checker" jinx-mode)
  ("T" "workspace tab bar" tab-bar-mode)
  ("v" "visible mode" visible-mode)
  ("w" "soft line wrapping" visual-line-mode)
  ("W" "whitespace" whitespace-mode)
  ("z" "focus section" logos-focus-mode))

(geo-define-menu geo-git-find-map
  ("c" "find commit" magit-show-commit)
  ("f" "find file" magit-find-file)
  ("g" "find gitconfig" magit-find-git-config-file))

(geo-define-menu geo-git-list-map
  ("r" "list repositories" magit-list-repositories)
  ("s" "list submodules" magit-list-submodules))

(geo-define-menu geo-git-create-map
  ("b" "branch" magit-branch-and-checkout)
  ("c" "commit" magit-commit-create)
  ("f" "fixup" magit-commit-fixup)
  ("r" "initialize repo" magit-init)
  ("R" "clone repo" magit-clone))

(geo-define-menu geo-git-map
  ("." "magit file dispatch" magit-file-dispatch)
  ("/" "magit dispatch" magit-dispatch)
  ("[" "previous hunk" diff-hl-previous-hunk)
  ("]" "next hunk" diff-hl-next-hunk)
  ("b" "switch branch" magit-branch-checkout)
  ("B" "blame" magit-blame-addition)
  ("c" "create" geo-git-create-map)
  ("D" "delete file" magit-file-delete)
  ("f" "find" geo-git-find-map)
  ("F" "fetch" magit-fetch)
  ("g" "status" magit-status)
  ("G" "status here" magit-status-here)
  ("h" "file history" git-timemachine)
  ("H" "show hunk" diff-hl-show-hunk)
  ("l" "list" geo-git-list-map)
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

(geo-define-menu geo-window-map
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
  ("p" "last window" geo-window-last-used)
  ("q" "quit window" geo-window-quit)
  ("s" "split below" split-window-below)
  ("T" "tear off window" tear-off-window)
  ("u" "undo layout" winner-undo)
  ("U" "redo layout" winner-redo)
  ("v" "split right" split-window-right)
  ("w" "ace window" ace-window)
  ("W" "previous window" geo-window-previous)
  ("x" "close popups" geo-close-popups))

(geo-define-menu geo-surround-map
  ("a" "add pair" geo-embrace-add)
  ("s" "add pair" geo-embrace-add)
  ("d" "delete pair" geo-embrace-delete)
  ("c" "change pair" geo-embrace-change)
  ("?" "embrace menu" embrace-commander))

(geo-define-menu geo-next-map
  ("d" "next error" flymake-goto-next-error)
  ("e" "next edit" goto-last-change-reverse)
  ("g" "next hunk" diff-hl-next-hunk)
  ("b" "next buffer" next-buffer)
  ("f" "next function" geo-next-defun)
  ("j" "next jump" better-jumper-jump-forward)
  ("t" "next TODO" hl-todo-next))

(geo-define-menu geo-prev-map
  ("d" "prev error" flymake-goto-prev-error)
  ("e" "prev edit" goto-last-change)
  ("g" "prev hunk" diff-hl-previous-hunk)
  ("b" "prev buffer" previous-buffer)
  ("f" "prev function" geo-prev-defun)
  ("j" "prev jump" better-jumper-jump-backward)
  ("t" "prev TODO" hl-todo-previous))

;;; Macros and Normal-state bindings
;; Meow forbids ending a kmacro from keypad state (`meow-end-or-call-kmacro`
;; aborts on `meow-keypad-mode-p`), and this keyboard has no F-key row (`F3`/`F4`
;; require the `fn` layer). Binding Normal-state `M` (record/insert counter) and
;; `F` (end/call macro) directly to Emacs's `kmacro-start-macro-or-insert-counter`
;; and `kmacro-end-or-call-macro` lets Meow automatically remap both in Normal
;; and Beacon multi-cursor states. Secondary macro tools live under `SPC r`.

(geo-define-menu geo-macro-map
  ("a" "name last macro" kmacro-name-last-macro)
  ("c" "set counter" kmacro-set-counter)
  ("e" "edit last macro" kmacro-edit-macro)
  ("f" "set counter format" kmacro-set-format)
  ("k" "view last macro" kmacro-view-macro-repeat)
  ("l" "apply macro to lines" meow-kmacro-lines)
  ("m" "apply macro to matches" meow-kmacro-matches)
  ("n" "next macro in ring" kmacro-cycle-ring-next)
  ("p" "previous macro in ring" kmacro-cycle-ring-previous))

(geo-define-keys meow-normal-state-keymap
  '("V" "expand AST region" geo-expreg-expand)
  '("C" "contract AST region" geo-expreg-contract)
  '("N" "goto last change" goto-last-change)
  '("M" "record macro / counter" kmacro-start-macro-or-insert-counter)
  '("F" "end or call macro" kmacro-end-or-call-macro)
  '("S" "surround" geo-surround-map)
  '("M-j" "move down" geo-move-down)
  '("M-k" "move up" geo-move-up)
  '("TAB" "toggle fold" geo-fold-toggle)
  '("<tab>" "toggle fold" geo-fold-toggle)
  '("<backtab>" "toggle all folds" geo-fold-toggle-all)
  '(">" "indent right" geo-indent-right)
  '("<" "indent left" geo-indent-left)
  '("}" "next" geo-next-map)
  '("{" "prev" geo-prev-map))

(geo-define-keys help-map
  '("." "documentation at point" geo-doc-at-point)
  '("?" "meow cheatsheet" meow-cheatsheet)
  '("K" "keybindings guide" geo-open-keybindings)
  '("C-f" "describe function" helpful-callable))

(geo-define-menu geo-fold-map
  ("a" "toggle fold" geo-fold-toggle)
  ("c" "close fold" geo-fold-close)
  ("M" "close all folds" geo-fold-close-all)
  ("o" "open fold" geo-fold-open)
  ("R" "open all folds" geo-fold-open-all)
  ("z" "toggle fold" geo-fold-toggle))

;;; Leader Layer 1 (mode-specific-map)

(geo-define-keys
 mode-specific-map
 '("SPC" "project file" project-find-file)
 '("/" "search project" geo-search-project)
 '("," "switch buffer" consult-buffer)
 '("." "find file" find-file)
 '("*" "project symbol" geo-search-project-symbol)
 '("`" "last buffer" meow-last-buffer)
 '("'" "resume search" vertico-repeat)
 '(";" "eval expr" pp-eval-expression)
 '(":" "M-x" execute-extended-command)
 '("~" "side windows" window-toggle-side-windows)
 '("?" "meow cheatsheet" meow-cheatsheet)
 '("a" "code actions" geo-code-actions)
 '("j" "jump chars" avy-goto-char-timer)
 '("J" "jump line" avy-goto-line)
 '("k" "embark act" embark-act)
 '("K" "embark dwim" embark-dwim)
 '("d" "duplicate" duplicate-dwim)
 '("S" "correct spelling" jinx-correct)
 '("u" "universal arg" meow-universal-argument)
 '("U" "undo tree" vundo))

(geo-define-keys
 mode-specific-map
 '("TAB" "workspace" geo-workspace-map)
 '("A" "agent" geo-agent-map)
 '("b" "buffer" geo-buffer-map)
 '("e" "errors" geo-errors-map)
 '("f" "file" geo-file-map)
 '("i" "insert" geo-insert-map)
 '("l" "code" geo-code-map)
 '("n" "notes" geo-notes-map)
 '("o" "open" geo-open-map)
 '("p" "project" geo-project-map)
 '("q" "quit" geo-quit-map)
 '("r" "macros" geo-macro-map)
 '("s" "search" geo-search-map)
 '("t" "toggle" geo-toggle-map)
 '("v" "git" geo-git-map)
 '("w" "window" geo-window-map)
 '("W" "write" geo-write-map)
 '("z" "folds" geo-fold-map))

(keymap-global-set "C-." #'embark-act)
(keymap-global-set "C-;" #'geo-iedit-dwim)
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


(defvar geo-keypad-hints nil)

;; `meow-keypad' filters `meow-keypad-literal-prefix' (`SPC') from the top-level
;; leader popup even though literal prefix only applies after a first key is typed.
(defun geo-keypad-show-leader-spc (km)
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

(advice-add 'meow--keypad-get-keymap-for-describe :filter-return #'geo-keypad-show-leader-spc)

(defun geo-keypad-lookup ()
  "Return what Meow's keypad finds for its keys, trying the literal key last."
  (let ((def (meow--keypad-lookup-key (kbd (meow--keypad-format-keys nil)))))
    (if (and (not (keymapp def)) (not (commandp def t))
             (eq 'control (caar meow--keypad-keys)))
        (progn (setcar meow--keypad-keys (cons 'literal (cdar meow--keypad-keys)))
               (geo-keypad-lookup))
      def)))

(defun geo-keypad-run (typed)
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
            (let ((def (geo-keypad-lookup)))
              (cond ((keymapp def))
                    ((commandp def t) (throw 'done (and (null typed) def)))
                    (t (throw 'done nil))))))))))

(defun geo-keypad-key-options (event)
  "Return the ways to type EVENT after a keypad prefix, as lists of keys."
  (let ((mods (event-modifiers event))
        (base (single-key-description (event-basic-type event))))
    (cond ((null mods) (list (list (single-key-description event))
                             (list "SPC" (single-key-description event))))
          ((equal mods '(control)) (list (list base)))
          ((equal mods '(meta)) (list (list "m" base)))
          ((seq-set-equal-p mods '(control meta)) (list (list "g" base))))))

(defun geo-keypad-candidates (keys)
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
                         (list (cons (car (geo-keypad-key-options first))
                                     (cdr events)))))))))
    (sort (seq-mapcat
           (pcase-lambda (`(,head . ,rest))
             (let ((tails (list nil)))
               (dolist (event rest)
                 (let ((options (geo-keypad-key-options event)))
                   (setq tails (and options
                                    (seq-mapcat (lambda (tail)
                                                  (mapcar (lambda (o) (append tail o)) options))
                                                tails)))))
               (mapcar (lambda (tail) (append head tail)) tails)))
           heads)
          (lambda (a b) (< (length a) (length b))))))

(defun geo-keypad-description (keys)
  "Return KEYS as typed with SPC in Meow, or nil if the keypad can't type them."
  (when (and (bound-and-true-p meow-global-mode) (> (length keys) 0))
    (let ((geo-keypad-hints nil)
          (keys (vconcat keys)))
      (with-current-buffer (if-let* (((minibufferp))
                                     (window (minibuffer-selected-window)))
                               (window-buffer window)
                             (current-buffer))
        (when-let* ((target (key-binding keys))
                    ((commandp target t)))
          (seq-some (lambda (typed)
                      (and (eq (geo-keypad-run typed) target)
                           (string-join (cons "SPC" typed) " ")))
                    (geo-keypad-candidates keys)))))))

(defun geo-keypad-key-description (describe keys &optional prefix)
  "Call DESCRIBE on KEYS and PREFIX, using Meow keys inside hints."
  (or (and geo-keypad-hints (null prefix)
           (ignore-errors (geo-keypad-description keys)))
      (funcall describe keys prefix)))

(defun geo-with-keypad-hints (function &rest args)
  "Call FUNCTION with ARGS, describing keys the Meow way."
  (let ((geo-keypad-hints t))
    (apply function args)))

(defun geo-helpful-global-keypad-hints (function command keymap &rest args)
  "Call FUNCTION on COMMAND, KEYMAP and ARGS, using Meow keys for `global-map'."
  (let ((geo-keypad-hints (eq keymap global-map)))
    (apply function command keymap args)))

(advice-add 'key-description :around #'geo-keypad-key-description)
(advice-add 'execute-extended-command--describe-binding-msg :around #'geo-with-keypad-hints)
(with-eval-after-load 'marginalia
  (advice-add 'marginalia-annotate-binding :around #'geo-with-keypad-hints))
(with-eval-after-load 'helpful
  (advice-add 'helpful--key-sequences :around #'geo-helpful-global-keypad-hints)
  (advice-add 'helpful--format-commands :around #'geo-with-keypad-hints))
(with-eval-after-load 'embark
  (advice-add 'embark-bindings :around #'geo-with-keypad-hints))
