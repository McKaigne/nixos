;;; gtd.el -*- lexical-binding: t -*-

;;; GTD & Dynamic Agenda Discovery

(defvar geo-gtd-file (geo-org-file "gtd.org")
  "Primary GTD inbox and task file.")

(defcustom geo-agenda-project-roots '("~/code" "~/school")
  "Root directories scanned for project `README.org' agenda files."
  :type '(repeat directory)
  :group 'org-agenda)

(defcustom geo-agenda-ignore-dirs
  '(".git" "node_modules" "target" "result" "build"
    ".direnv" ".devenv" "templates" "__pycache__")
  "Directory names skipped during `geo-agenda-project-readmes' traversal."
  :type '(repeat string)
  :group 'org-agenda)

(defun geo-agenda-project-readmes ()
  "Return existing `README.org' files under `geo-agenda-project-roots'.
Traverses at most 3 directory levels deep and skips dotfiles, symlinks,
and `geo-agenda-ignore-dirs'."
  (let (results)
    (cl-labels ((walk (dir depth)
                  (when (and (file-directory-p dir)
                             (file-readable-p dir))
                    (let ((readme (expand-file-name "README.org" dir)))
                      (when (file-regular-p readme)
                        (push readme results)))
                    (when (< depth 3)
                      (dolist (entry (directory-files dir t "\\`[^.]" t))
                        (let ((name (file-name-nondirectory entry)))
                          (when (and (file-directory-p entry)
                                     (not (file-symlink-p entry))
                                     (not (member name geo-agenda-ignore-dirs)))
                            (walk entry (1+ depth)))))))))
      (dolist (root geo-agenda-project-roots)
        (walk (expand-file-name root) 0)))
    (nreverse results)))

(defun geo-agenda-refresh-files ()
  "Refresh `org-agenda-files' from `geo-gtd-file' and project `README.org's."
  (let ((files (cl-remove-if-not
                #'file-exists-p
                (mapcar #'expand-file-name
                        (cons geo-gtd-file (geo-agenda-project-readmes))))))
    (setq org-agenda-files (seq-uniq files #'file-equal-p))))

(defun geo-agenda--refresh-before (&rest _)
  "Advice helper to refresh `org-agenda-files' before opening Org Agenda."
  (geo-agenda-refresh-files))

(defun geo-agenda--refresh-on-save ()
  "Refresh `org-agenda-files' when saving `gtd.org' or a project `README.org'."
  (when (and buffer-file-name
             (or (string= (file-name-nondirectory buffer-file-name) "README.org")
                 (and (file-exists-p geo-gtd-file)
                      (file-equal-p buffer-file-name geo-gtd-file))))
    (geo-agenda-refresh-files)))

(with-eval-after-load 'org
  (geo-agenda-refresh-files))

(with-eval-after-load 'org-agenda
  (advice-add 'org-agenda :before #'geo-agenda--refresh-before))

(add-hook 'after-save-hook #'geo-agenda--refresh-on-save)

(defun geo-agenda-entry-category (&optional _)
  "Return the agenda category, using the project directory for `README.org'."
  (save-match-data
    (let ((cat (org-get-category)))
      (if (and (stringp cat)
               (not (string-empty-p cat))
               (not (string= cat "README"))
               (not (string= cat "???")))
          cat
        (if (and buffer-file-name
                 (string= (file-name-nondirectory buffer-file-name) "README.org"))
            (file-name-nondirectory
             (directory-file-name (file-name-directory buffer-file-name)))
          (or cat ""))))))

(defun geo-agenda-group-category (item)
  "Return an indented uppercase super-agenda group header for ITEM's category."
  (let ((cat (geo-agenda-entry-category item)))
    (unless (string-empty-p cat)
      (concat "  " (upcase cat)))))

;;; Project README Tasks

(defun geo-project-readme-file ()
  "Return the current project's `README.org' path, or signal an error."
  (let ((proj-readme (when-let* ((proj (project-current)))
                       (expand-file-name "README.org" (project-root proj))))
        (dom-readme (when-let* ((dir (locate-dominating-file default-directory "README.org")))
                      (expand-file-name "README.org" dir))))
    (cond ((and proj-readme (file-exists-p proj-readme)) proj-readme)
          ((and dom-readme (file-exists-p dom-readme)) dom-readme)
          (t (user-error "No README.org found for current project")))))

(defun geo-project-goto-todos ()
  "Jump to `* Tasks' in the current project's `README.org', creating it if absent."
  (interactive)
  (find-file (geo-project-readme-file))
  (widen)
  (goto-char (point-min))
  (let ((case-fold-search t))
    (if (re-search-forward "^\\* \\(?:Tasks\\|TODOs?\\)\\b" nil t)
        (goto-char (match-beginning 0))
      (goto-char (point-max))
      (unless (bolp) (insert "\n"))
      (insert "\n* Tasks\n")
      (forward-line -1)))
  (org-fold-show-subtree)
  (recenter))

(defun geo-capture-project-readme-target ()
  "Point Org Capture at `* Tasks' in the current project's `README.org'.
Leaves point on the level-1 heading so `org-capture-place-entry' computes
`target-entry-p' = t and appends `** TODO' at the end of that subtree."
  (let ((file (geo-project-readme-file)))
    (set-buffer (org-capture-target-buffer file))
    (unless (derived-mode-p 'org-mode)
      (org-mode))
    (widen)
    (goto-char (point-min))
    (let ((case-fold-search t))
      (if (re-search-forward "^\\* \\(?:Tasks\\|TODOs?\\)\\b" nil t)
          (goto-char (match-beginning 0))
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (unless (or (bobp) (looking-back "\n[ \t]*\n" 4))
          (insert "\n"))
        (insert "* Tasks\n")
        (forward-line -1)))))

;;; Capture & Refile

(defun geo-org-cliplink-or-prompt ()
  "Return an Org link from the clipboard via `org-cliplink-capture', or `%?'."
  (or (ignore-errors
        (when (require 'org-cliplink nil t)
          (let ((link (org-cliplink-capture)))
            (when (and (stringp link)
                       (not (string-empty-p (string-trim link))))
              link))))
      "%?"))

(with-eval-after-load 'org
  (setq org-refile-targets '((geo-gtd-file :maxlevel . 2)
                             (org-agenda-files :maxlevel . 2))
        org-refile-use-outline-path 'file
        org-outline-path-complete-in-steps nil
        org-refile-allow-creating-parent-nodes 'confirm))

(with-eval-after-load 'org-capture
  (setq org-capture-bookmark nil
        org-capture-templates
        '(("i" "Inbox" entry
           (file+headline geo-gtd-file "Inbox")
           "* %?\n:PROPERTIES:\n:CREATED: %U\n:END:\n")
          ("t" "Next Task" entry
           (file+headline geo-gtd-file "Next")
           "* NEXT %?\nSCHEDULED: %^t\n:PROPERTIES:\n:CREATED: %U\n:END:\n")
          ("p" "Project README TODO" entry
           (function geo-capture-project-readme-target)
           "** TODO %?\n:PROPERTIES:\n:CREATED: %U\n:END:\n")
          ("w" "Web / Reading Link" entry
           (file+headline geo-gtd-file "Inbox")
           "* TODO %(geo-org-cliplink-or-prompt)\n:PROPERTIES:\n:CREATED: %U\n:END:\n"))))

;;; Zen Agenda & Super-Agenda

(use-package org-super-agenda
  :after org-agenda
  :demand t
  :config
  ;; Replace the copied `org-agenda-mode-map' on group headers so Meow Motion
  ;; navigation (`j', `k', `Esc') works uniformly across headers.
  (setq org-super-agenda-header-map (make-sparse-keymap))
  (org-super-agenda-mode 1))

(unless (facep 'geo-agenda-rule)
  (defface geo-agenda-rule
    `((t :underline (:color ,(or (and (fboundp 'modus-themes-get-color-value)
                                      (modus-themes-get-color-value 'border))
                                 "#44475a")
                            :position t)
         :extend t :height 0.4))
    "Fallback face for flush continuous horizontal dividers in Org Agenda."))

(defun geo-agenda-format-date (date)
  "Format DATE as a clean editorial banner: `\\n  Dayname, D Monthname YYYY'."
  (require 'calendar)
  (format "\n  %s, %d %s %d"
          (calendar-day-name date)
          (cadr date)
          (calendar-month-name (car date))
          (nth 2 date)))

(defun geo-agenda-setup-buffer ()
  "Center Org Agenda buffers with generous vertical breathing room."
  (setq-local line-spacing 0.28)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1)))

(add-hook 'org-agenda-mode-hook #'geo-agenda-setup-buffer)

(defun geo-agenda-status-pill (kw)
  "Return a filled knockout SVG pill for agenda keyword KW."
  (let* ((faded (or (and (fboundp 'geo-faded-color) (geo-faded-color)) "#86868e"))
         (color (pcase kw
                  ("NEXT" (or (and (fboundp 'modus-themes-get-color-value)
                                   (modus-themes-get-color-value 'blue-warmer))
                              "#79a8ff"))
                  ("WAIT" (or (and (fboundp 'modus-themes-get-color-value)
                                   (modus-themes-get-color-value 'yellow-faint))
                              "#d2b580"))
                  ("DONE" (or (and (fboundp 'modus-themes-get-color-value)
                                   (modus-themes-get-color-value 'green-cooler))
                              "#11c777"))
                  (_ faded))))
    (geo-svg-tag kw color t)))

(defun geo-agenda-apply-svg-tags ()
  "Style separator rules, hollow SVG keyword pills, and muted project suffixes."
  (let ((inhibit-read-only t)
        (case-fold-search nil)
        (svg-p (and (display-graphic-p) (fboundp 'geo-svg-tag)))
        (current-section nil))
    (save-excursion
      (remove-overlays (point-min) (point-max) 'geo-agenda-svg-tag t)
      (goto-char (point-min))
      (while (not (eobp))
        (let* ((bol (line-beginning-position))
               (eol (line-end-position))
               (face (get-text-property bol 'face))
               (marker (get-text-property bol 'org-marker)))
          (cond
           ((or (eq face 'org-super-agenda-header)
                (and (listp face) (memq 'org-super-agenda-header face)))
            (setq current-section (string-trim (buffer-substring-no-properties bol eol))))
           ((get-text-property bol 'geo-agenda-rule)
            (put-text-property bol (min (point-max) (1+ eol)) 'face 'geo-agenda-rule))
           (marker
            (when (and svg-p
                       (member (get-text-property bol 'todo-state)
                               '("TODO" "NEXT" "WAIT" "DONE" "CANCELLED"))
                       (re-search-forward
                        "\\_<\\(TODO\\|NEXT\\|WAIT\\|DONE\\|CANCELLED\\)\\_>"
                        eol t))
              (let ((ov (make-overlay (match-beginning 1) (match-end 1))))
                (overlay-put ov 'geo-agenda-svg-tag t)
                (overlay-put ov 'evaporate t)
                (overlay-put ov 'display (geo-agenda-status-pill (match-string 1)))))
            (when (marker-buffer marker)
              (let* ((buf (marker-buffer marker))
                     (file (buffer-file-name buf))
                     (cat (org-with-point-at marker (geo-agenda-entry-category)))
                     (readme-p (and file (string= (file-name-nondirectory file) "README.org"))))
                (when (and (stringp cat)
                           (not (string-empty-p cat))
                           (or readme-p
                               (not (member (downcase cat)
                                            '("inbox" "next" "waiting" "projects"
                                              "tickler" "someday" "gtd" "today" ""))))
                           (not (and current-section
                                     (string= (upcase current-section) (upcase cat)))))
                  (when (< bol eol)
                    (let ((ov (make-overlay (1- eol) eol)))
                      (overlay-put ov 'geo-agenda-svg-tag t)
                      (overlay-put ov 'evaporate t)
                      (overlay-put ov 'after-string
                                   (propertize (format "  · %s" cat) 'face 'geo-faded))))))))))
        (forward-line 1)))))

(with-eval-after-load 'org-agenda
  (add-hook 'org-agenda-finalize-hook #'geo-agenda-apply-svg-tags)
  (setq org-agenda-window-setup 'current-window
        org-agenda-restore-windows-after-quit t
        org-agenda-format-date #'geo-agenda-format-date
        org-agenda-scheduled-leaders '("" "Overdue %dd ")
        org-agenda-deadline-leaders '("Due today " "In %2dd   " "Late %2dd ")
        org-agenda-block-separator
        (propertize " " 'display '(space :align-to right)
                    'face 'geo-agenda-rule 'geo-agenda-rule t)
        org-agenda-span 'day
        org-agenda-start-day nil
        org-agenda-tags-column 0
        org-agenda-hide-tags-regexp "someday\\|project"
        org-agenda-skip-scheduled-if-done t
        org-agenda-skip-deadline-if-done t
        org-agenda-skip-deadline-prewarning-if-scheduled t
        org-agenda-prefix-format
        '((agenda . "   %?-10t% s")
          (todo   . "   ")
          (tags   . "   ")
          (search . "   "))
        org-stuck-projects '("+project/-DONE-CANCELLED" ("NEXT") nil "")
        org-agenda-custom-commands
        '(("d" "Zen GTD Dashboard"
           ((agenda ""
                    ((org-agenda-overriding-header "")
                     (org-super-agenda-groups
                      '((:name "  TODAY" :time-grid t :date today :scheduled today :deadline today :order 1)
                        (:name "  OVERDUE" :scheduled past :deadline past :order 2)
                        (:name "  UPCOMING" :anything t :order 3)))))
            (alltodo ""
                     ((org-agenda-overriding-header "")
                      (org-super-agenda-groups
                       '((:discard (:scheduled today))
                         (:discard (:deadline today))
                         (:name "  INBOX" :category "inbox" :order 1)
                         (:name "  NEXT ACTIONS" :todo "NEXT" :order 2)
                         (:name "  WAITING" :todo "WAIT" :order 3)
                         (:discard (:tag "someday"))
                         (:auto-map geo-agenda-group-category :order 4)))))))
          ("w" "Weekly Review"
           ((agenda ""
                    ((org-agenda-overriding-header "  14-Day Horizon")
                     (org-agenda-span 14)
                     (org-agenda-start-day "-7d")))
            (alltodo ""
                     ((org-agenda-overriding-header "  INBOX")
                      (org-super-agenda-groups
                       '((:name "  INBOX" :category "inbox" :order 1)
                         (:discard (:anything t))))))
            (stuck ""
                   ((org-agenda-overriding-header "  Stuck Projects")))
            (tags "someday"
                  ((org-agenda-overriding-header "  Someday / Maybe"))))))))

(defun geo-agenda-dashboard ()
  "Refresh agenda files and open the Zen GTD Dashboard."
  (interactive)
  (geo-agenda-refresh-files)
  (org-agenda nil "d"))

(defun geo-open-gtd ()
  "Open the primary GTD file."
  (interactive)
  (find-file geo-gtd-file))
