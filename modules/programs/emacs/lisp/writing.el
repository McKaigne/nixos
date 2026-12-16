;;; writing.el -*- lexical-binding: t -*-

(add-hook 'org-mode-hook #'visual-line-mode)

(defvar-local deus-word-count nil)
(defvar-local deus-word-key nil)
(defvar-local deus-word-start nil)
(defvar-local deus-word-added 0)
(defvar deus-word-goal nil)
(defvar deus-word-session 0)
(defvar deus-words-banked 0)
(defvar deus-word-progress 0)

(defun deus-session-words ()
  "Return the words added to Org buffers since the writing goal was set."
  (+ deus-words-banked
     (seq-reduce (lambda (sum buffer)
                   (with-current-buffer buffer
                     (if (eql (car deus-word-start) deus-word-session)
                         (+ sum deus-word-added)
                       sum)))
                 (buffer-list) 0)))

(defun deus-count-words (&optional force)
  "Recount the current Org buffer's words when its text or narrowing changed.
With FORCE, recount anyway."
  (when (derived-mode-p 'org-mode)
    (let ((key (list (buffer-modified-tick) (point-min) (point-max))))
      (when (or force (not (equal key deus-word-key)))
        (let ((total (save-restriction (widen) (count-words (point-min) (point-max)))))
          (unless (eql (car deus-word-start) deus-word-session)
            (setq deus-word-start (cons deus-word-session total)))
          (setq deus-word-key key
                deus-word-count (count-words (point-min) (point-max))
                deus-word-added (- total (cdr deus-word-start))
                deus-word-progress (deus-session-words)))
        (force-mode-line-update)))))

(defun deus-bank-words ()
  "Keep a killed Org buffer's words in the session total."
  (when (and (derived-mode-p 'org-mode)
             (eql (car deus-word-start) deus-word-session))
    (cl-incf deus-words-banked deus-word-added)))

(run-with-idle-timer 0.3 t #'deus-count-words)
(add-hook 'kill-buffer-hook #'deus-bank-words)

(defun deus-writing-goal (words)
  "Start a writing session that aims to add WORDS words; 0 ends it."
  (interactive (list (read-number "Words to write this session (0 to stop): "
                                  (or deus-word-goal 1000))))
  (setq deus-word-goal (and (> words 0) words)
        deus-word-session (1+ deus-word-session)
        deus-words-banked 0
        deus-word-progress 0)
  (deus-count-words t))

(defun deus-modeline-words ()
  "Return the word count of visible text and the session goal's progress."
  (if (not deus-word-count)
      ""
    (concat
     (propertize (format "%d words" deus-word-count) 'face 'deus-faded)
     (when deus-word-goal
       (propertize (format " %+d/%d" deus-word-progress deus-word-goal)
                   'face (if (>= deus-word-progress deus-word-goal)
                             'deus-salient
                           'deus-faded))))))

(use-package focus
  :commands focus-mode)

(use-package typo
  :commands typo-mode)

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
  (logos-olivetti nil))

(define-minor-mode deus-prose-lint-mode
  "Check prose with Harper (via Eglot + Flymake)."
  :lighter nil
  (if deus-prose-lint-mode
      (progn
        (flymake-mode 1)
        (when buffer-file-name
          (eglot-ensure)))
    (when-let* ((server (and (fboundp 'eglot-current-server) (eglot-current-server))))
      (when (string-match-p "harper-ls" (mapconcat #'identity (process-command (jsonrpc--process server)) " "))
        (ignore-errors (eglot-shutdown server))))
    (flymake-mode -1)))

(define-minor-mode deus-typewriter-mode
  "Keep the cursor line centered vertically while writing."
  :lighter nil
  (if deus-typewriter-mode
      (setq-local scroll-margin 9999
                  maximum-scroll-margin 0.5)
    (kill-local-variable 'scroll-margin)
    (kill-local-variable 'maximum-scroll-margin)))

(define-minor-mode deus-writing-mode
  "Write prose: dim all but the current paragraph, narrow cleanly with
Logos, type curly quotes and dashes, and check style with Harper."
  :lighter nil
  (let ((arg (if deus-writing-mode 1 -1)))
    (focus-mode arg)
    (typo-mode arg)
    (logos-focus-mode arg)
    (deus-prose-lint-mode arg)))

(use-package binder
  :commands (binder-mode binder-cd binder-add-file binder-next binder-previous
             binder-toggle-sidebar binder-toggle-notes binder-read
             binder-ensure-in-project)
  :custom
  (binder-default-file-extension "org")
  (binder-sidebar-hide-file-extensions t))

(defun deus-novel-root ()
  "Return the Binder project directory holding this buffer's file, or nil."
  (and buffer-file-name
       (locate-dominating-file buffer-file-name ".binder.el")))

(defun deus-novel-setup ()
  "Turn on Binder and writing mode in a novel's files."
  (when-let* ((root (deus-novel-root)))
    (binder-mode 1)
    (unless binder-project-directory
      (binder-cd root))
    (deus-writing-mode 1)))

(add-hook 'org-mode-hook #'deus-novel-setup)

(defun deus-novel-compile ()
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
