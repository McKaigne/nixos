;;; writing.el -*- lexical-binding: t -*-

(add-hook 'org-mode-hook #'visual-line-mode)

(defvar-local geo-word-count nil)
(defvar-local geo-word-key nil)
(defvar-local geo-word-start nil)
(defvar-local geo-word-added 0)
(defvar geo-word-goal nil)
(defvar geo-word-session 0)
(defvar geo-words-banked 0)
(defvar geo-word-progress 0)

(defun geo-session-words ()
  "Return the words added to Org buffers since the writing goal was set."
  (+ geo-words-banked
     (seq-reduce (lambda (sum buffer)
                   (with-current-buffer buffer
                     (if (eql (car geo-word-start) geo-word-session)
                         (+ sum geo-word-added)
                       sum)))
                 (buffer-list) 0)))

(defun geo-count-words (&optional force)
  "Recount the current Org buffer's words when its text or narrowing changed.
With FORCE, recount anyway."
  (when (derived-mode-p 'org-mode)
    (let ((key (list (buffer-modified-tick) (point-min) (point-max))))
      (when (or force (not (equal key geo-word-key)))
        (let ((total (save-restriction (widen) (count-words (point-min) (point-max)))))
          (unless (eql (car geo-word-start) geo-word-session)
            (setq geo-word-start (cons geo-word-session total)))
          (setq geo-word-key key
                geo-word-count (count-words (point-min) (point-max))
                geo-word-added (- total (cdr geo-word-start))
                geo-word-progress (geo-session-words)))
        (force-mode-line-update)))))

(defun geo-bank-words ()
  "Keep a killed Org buffer's words in the session total."
  (when (and (derived-mode-p 'org-mode)
             (eql (car geo-word-start) geo-word-session))
    (cl-incf geo-words-banked geo-word-added)))

(run-with-idle-timer 0.3 t #'geo-count-words)
(add-hook 'kill-buffer-hook #'geo-bank-words)

(defun geo-writing-goal (words)
  "Start a writing session that aims to add WORDS words; 0 ends it."
  (interactive (list (read-number "Words to write this session (0 to stop): "
                                  (or geo-word-goal 1000))))
  (setq geo-word-goal (and (> words 0) words)
        geo-word-session (1+ geo-word-session)
        geo-words-banked 0
        geo-word-progress 0)
  (geo-count-words t))

(defun geo-modeline-words ()
  "Return the word count of visible text and the session goal's progress."
  (if (not geo-word-count)
      ""
    (concat
     (propertize (format "%d words" geo-word-count) 'face 'geo-faded)
     (when geo-word-goal
       (propertize (format " %+d/%d" geo-word-progress geo-word-goal)
                   'face (if (>= geo-word-progress geo-word-goal)
                             'geo-salient
                           'geo-faded))))))

(use-package focus
  :commands focus-mode)

(use-package typo
  :commands typo-mode)

(use-package olivetti
  :commands olivetti-mode
  :custom
  (olivetti-body-width 88)
  (olivetti-minimum-body-width 72)
  (olivetti-style nil))

(use-package logos
  :bind (("C-x ]" . logos-forward-page-dwim)
         ("C-x [" . logos-backward-page-dwim))
  :custom
  (logos-outlines-are-pages t)
  (logos-outline-regexp-alist
   '((org-mode . "^\\*+ +")
     (markdown-mode . "^#+ +")
     (t . "^L")))
  (logos-hide-buffer-boundaries t)
  (logos-hide-fringe t)
  (logos-olivetti t))

(add-hook 'nov-mode-hook #'olivetti-mode)

(define-minor-mode geo-prose-lint-mode
  "Check prose with Harper (via Eglot + Flymake)."
  :lighter nil
  (if geo-prose-lint-mode
      (progn
        (flymake-mode 1)
        (when buffer-file-name
          (eglot-ensure)))
    (when-let* ((server (and (fboundp 'eglot-current-server) (eglot-current-server))))
      (when (string-match-p "harper-ls" (mapconcat #'identity (process-command (jsonrpc--process server)) " "))
        (ignore-errors (eglot-shutdown server))))
    (flymake-mode -1)))

(define-minor-mode geo-typewriter-mode
  "Keep the cursor line centered vertically while writing."
  :lighter nil
  (if geo-typewriter-mode
      (setq-local scroll-margin 9999
                  maximum-scroll-margin 0.5)
    (kill-local-variable 'scroll-margin)
    (kill-local-variable 'maximum-scroll-margin)))

(define-minor-mode geo-writing-mode
  "Write prose: dim all but the current paragraph, narrow cleanly with
Logos, type curly quotes and dashes, and check style with Harper."
  :lighter nil
  (let ((arg (if geo-writing-mode 1 -1)))
    (focus-mode arg)
    (typo-mode arg)
    (logos-focus-mode arg)
    (geo-prose-lint-mode arg)))

(use-package binder
  :commands (binder-mode binder-cd binder-add-file binder-next binder-previous
             binder-toggle-sidebar binder-toggle-notes binder-read
             binder-ensure-in-project)
  :custom
  (binder-default-file-extension "org")
  (binder-sidebar-hide-file-extensions t))

(defun geo-novel-root ()
  "Return the Binder project directory holding this buffer's file, or nil."
  (and buffer-file-name
       (locate-dominating-file buffer-file-name ".binder.el")))

(defun geo-novel-setup ()
  "Turn on Binder and writing mode in a novel's files."
  (when-let* ((root (geo-novel-root)))
    (binder-mode 1)
    (unless binder-project-directory
      (binder-cd root))
    (geo-writing-mode 1)))

(add-hook 'org-mode-hook #'geo-novel-setup)

(defun geo-novel-compile ()
  "Join the Binder's files, in order, into manuscript.org at the project root.
The file is rewritten each time; then the Org export menu opens on it."
  (interactive)
  (require 'binder)
  (binder-ensure-in-project)
  (let* ((root (file-name-as-directory binder-project-directory))
         (file (expand-file-name "manuscript.org" root)))
    (save-some-buffers t (lambda ()
                           (and buffer-file-name
                                (file-in-directory-p buffer-file-name root))))
    (with-temp-file file
      (insert "#+title: " (file-name-nondirectory (directory-file-name root)) "\n\n")
      (dolist (item (binder-read t))
        (let ((path (expand-file-name (car item) root)))
          (when (and (file-regular-p path) (not (file-equal-p path file)))
            (let ((start (point)))
              (insert-file-contents path)
              (goto-char start)
              (flush-lines "^#\\+title:" start (point-max))
              (goto-char (point-max))
              (unless (bolp) (insert "\n"))
              (insert "\n"))))))
    (when-let* ((buffer (find-buffer-visiting file)))
      (with-current-buffer buffer (revert-buffer t t)))
    (find-file file)
    (org-export-dispatch)))
