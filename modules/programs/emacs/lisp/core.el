;;; core.el -*- lexical-binding: t -*-

(require 'cl-lib)
(require 'subr-x)
(require 'use-package)

(defvar deus-state-directory
  (expand-file-name "emacs/" (or (getenv "XDG_STATE_HOME")
                                 (expand-file-name "~/.local/state/"))))
(make-directory deus-state-directory t)

(defun deus-state-file (name)
  "Return the path of NAME inside the state directory."
  (expand-file-name name deus-state-directory))

(add-to-list 'exec-path deus-tools-directory t)
(setenv "PATH" (concat (getenv "PATH") path-separator deus-tools-directory))
(setenv "EMACS_DAEMON_CHILD" "1")

(defvar gnutls-verify-error)
(defvar auth-sources)

(setq gnutls-verify-error t
      auth-sources '("~/.authinfo.gpg")
      custom-file (deus-state-file "custom.el")
      url-history-file (deus-state-file "url-history")
      url-configuration-directory (deus-state-file "url/")
      tramp-persistency-file-name (deus-state-file "tramp")
      recentf-save-file (deus-state-file "recentf")
      savehist-file (deus-state-file "history")
      save-place-file (deus-state-file "places")
      bookmark-default-file (deus-state-file "bookmarks")
      project-list-file (deus-state-file "projects")
      transient-history-file (deus-state-file "transient/history.el")
      transient-levels-file (deus-state-file "transient/levels.el")
      transient-values-file (deus-state-file "transient/values.el")
      desktop-dirname (deus-state-file "desktop/")
      desktop-path (list (deus-state-file "desktop/"))
      auto-save-list-file-prefix (deus-state-file "auto-save/sessions-")
      backup-directory-alist `(("." . ,(deus-state-file "backup/")))
      create-lockfiles nil
      read-process-output-max (* 1024 1024)
      use-short-answers t
      ring-bell-function #'ignore
      recentf-max-saved-items 300
      recentf-auto-cleanup 'never
      vc-handled-backends '(Git)
      history-length 1000
      kill-do-not-save-duplicates t
      project-switch-commands #'project-find-file
      tab-bar-show nil
      tab-bar-new-tab-choice "*scratch*"
      sentence-end-double-space nil)
(make-directory (deus-state-file "desktop/") t)
(make-directory (deus-state-file "tabspaces/") t)
;; Keep backup and auto-save directories owner-only regardless of umask.
(dolist (dir '("auto-save/" "backup/"))
  (let ((path (deus-state-file dir)))
    (make-directory path t)
    (set-file-modes path #o700)))
(load custom-file t t)

(setq-default indent-tabs-mode nil
              tab-width 2
              fill-column 80)

(setq select-enable-clipboard t
      select-enable-primary t)

(defvar deus-clipboard-last nil)

(defun deus-copy-to-clipboard (text)
  "Send TEXT to the Wayland clipboard without blocking Emacs."
  (setq deus-clipboard-last text)
  (let ((process-environment (append (frame-parameter nil 'environment)
                                     process-environment)))
    (if (and (getenv "WAYLAND_DISPLAY") (executable-find "wl-copy"))
        (let ((process (make-process :name "emacs-wl-copy"
                                     :command '("wl-copy" "--type" "text/plain")
                                     :connection-type 'pipe :noquery t)))
          (process-send-string process text)
          (process-send-eof process))
      (if (and (not (display-graphic-p))
               (terminal-live-p (frame-terminal))
               (<= (string-bytes text) 74994))
          (send-string-to-terminal
           (format "\e]52;c;%s\a"
                   (base64-encode-string (encode-coding-string text 'utf-8) t))
           (frame-terminal))
        (gui-select-text text)))))

(defun deus-paste-from-clipboard ()
  "Return the Wayland clipboard's text when another program set it."
  (let* ((process-environment (append (frame-parameter nil 'environment)
                                      process-environment))
         (text (if (and (getenv "WAYLAND_DISPLAY") (executable-find "wl-paste"))
                   (with-temp-buffer
                     (when (zerop (call-process "wl-paste" nil t nil "--no-newline" "--type" "text"))
                       (buffer-string)))
                 (gui-selection-value))))
    (unless (or (null text) (string-empty-p text) (equal text deus-clipboard-last))
      (setq deus-clipboard-last text))))

(setq interprogram-cut-function #'deus-copy-to-clipboard
      interprogram-paste-function #'deus-paste-from-clipboard)

(defun deus-gc-on-blur ()
  "Collect garbage once no Emacs frame has focus."
  (unless (seq-some #'frame-focus-state (frame-list))
    (garbage-collect)))

(add-function :after after-focus-change-function #'deus-gc-on-blur)

(add-hook 'emacs-startup-hook
          (lambda ()
            (savehist-mode 1)
            (recentf-mode 1)
            (save-place-mode 1)
            (winner-mode 1)
            (repeat-mode 1)
            (global-auto-revert-mode 1)))

;;; Workspaces (tabspaces)
;; Isolate buffers per `tab-bar' workspace (one per project via `SPC p p' /
;; `tabspaces-project-switch-opens-workspace'), store session files under
;; `~/.local/state/emacs/tabspaces/' rather than inside repositories, and let
;; `tabspaces' auto-restore the previous session (deferring under daemon mode
;; via `server-after-make-frame-hook').
(use-package tabspaces
  :demand t
  :custom
  (tabspaces-use-filtered-buffers-as-default t)
  (tabspaces-default-tab "Default")
  (tabspaces-remove-to-default t)
  (tabspaces-include-buffers '("*scratch*"))
  (tabspaces-initialize-project-with-todo nil)
  (tabspaces-project-switch-opens-workspace t)
  (tabspaces-session t)
  (tabspaces-session-auto-restore t)
  (tabspaces-session-file (deus-state-file "tabspaces/tabsession.el"))
  (tabspaces-session-project-session-store (deus-state-file "tabspaces/"))
  (tabspaces-session-auto-save-delay 120)
  (tabspaces-keymap-prefix nil)
  :config
  (tabspaces-mode 1))
