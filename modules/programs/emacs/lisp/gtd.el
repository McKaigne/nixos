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
  "Format DATE as a Novel-Organizer-style Zen GTD hero banner."
  (require 'calendar)
  (concat "\n  "
          (propertize "Zen GTD" 'face '(:weight bold :height 1.38))
          "\n  "
          (propertize (format "%s, %d %s %d"
                              (calendar-day-name date)
                              (cadr date)
                              (calendar-month-name (car date))
                              (nth 2 date))
                      'face 'geo-faded)))

(defvar-local geo-agenda--last-width nil
  "Last total window width rendered in Zen GTD `org-agenda-mode'.")

(defvar geo-agenda--reflowing nil
  "Non-nil while `geo-agenda--on-window-size-change' is re-rendering.")

(defun geo-agenda--layout (&optional win)
  "Return responsive layout plist for Zen GTD in WIN."
  (let* ((w (or (and (window-live-p win) win)
                (get-buffer-window (current-buffer) 0)
                (selected-window)))
         (win-w (if (window-live-p w) (window-total-width w) (frame-width)))
         (body-w (cond ((>= win-w 128) 108)
                       ((>= win-w 98) 96)
                       (t (max 72 (- win-w 4)))))
         (due-col (- body-w 18))
         (proj-col (- due-col 14))
         (task-max (max 24 (- proj-col 14))))
    (list :win-w win-w :body-w body-w
          :proj-col proj-col :due-col due-col :task-max task-max)))

(defun geo-agenda--on-window-size-change (frame)
  "Reflow Zen GTD column alignment when split or maximized."
  (unless geo-agenda--reflowing
    (let ((geo-agenda--reflowing t))
      (when (derived-mode-p 'org-agenda-mode)
        (let* ((win (get-buffer-window (current-buffer) frame))
               (win-w (and (window-live-p win) (window-total-width win))))
          (when (and win-w (not (eql win-w geo-agenda--last-width)))
            (geo-agenda-apply-svg-tags)))))))

(defun geo-agenda-setup-buffer ()
  "Center Org Agenda buffers with Novel-Organizer typography and highlight."
  (let ((layout (geo-agenda--layout)))
    (setq geo-agenda--last-width (plist-get layout :win-w))
    (setq-local olivetti-body-width (plist-get layout :body-w)))
  (setq-local line-spacing 0.24)
  (hl-line-mode 1)
  (setq-local cursor-type nil
              meow-cursor-type-motion '(bar . 0)
              cursor-in-non-selected-windows nil)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  (add-hook 'window-size-change-functions #'geo-agenda--on-window-size-change nil t))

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

(defun geo-agenda--codicon (name face)
  "Return Nerd Codicon NAME styled with FACE, falling back cleanly."
  (cond
   ((fboundp 'geo-codicon) (geo-codicon name face -0.05))
   ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
    (nerd-icons-codicon name :face face :v-adjust -0.05))
   (t "")))

(defun geo-agenda--section-icon (section)
  "Return the unique Nerd Icon for GTD SECTION header, or empty string in TTY."
  (let ((name (pcase (upcase section)
                ("TODAY" "nf-cod-calendar")
                ("OVERDUE" "nf-cod-flame")
                ("UPCOMING" "nf-cod-telescope")
                ("INBOX" "nf-cod-inbox")
                ("NEXT ACTIONS" "nf-cod-checklist")
                ("WAITING" "nf-cod-watch")
                (_ "nf-cod-package"))))
    (geo-agenda--codicon name 'geo-card-header)))

(defun geo-agenda--count-section-tasks (from)
  "Count `org-marker' task lines starting after FROM until the next section."
  (save-excursion
    (goto-char from)
    (forward-line 1)
    (let ((count 0)
          (done nil))
      (while (and (not done) (not (eobp)))
        (let ((face (get-text-property (line-beginning-position) 'face)))
          (cond
           ((or (eq face 'org-super-agenda-header)
                (and (listp face) (memq 'org-super-agenda-header face)))
            (setq done t))
           ((get-text-property (line-beginning-position) 'org-marker)
            (setq count (1+ count)))))
        (forward-line 1))
      count)))

(defun geo-agenda-apply-svg-tags ()
  "Style Novel-Organizer-inspired GTD dashboard cards, columns, and SVG pills."
  (let* ((inhibit-read-only t)
         (case-fold-search nil)
         (svg-p (and (display-graphic-p) (fboundp 'geo-svg-tag)))
         (layout (geo-agenda--layout))
         (body-w (plist-get layout :body-w))
         (proj-col (plist-get layout :proj-col))
         (due-col (plist-get layout :due-col))
         (task-max (plist-get layout :task-max))
         (current-section nil)
         (first-header-p t)
         (first-task-pos nil)
         (total 0)
         (sections 0)
         (today-cnt 0)
         (overdue-cnt 0)
         (next-cnt 0)
         (wait-cnt 0))
    (setq geo-agenda--last-width (plist-get layout :win-w))
    (setq-local olivetti-body-width body-w)
    (when (and (bound-and-true-p olivetti-mode)
               (fboundp 'olivetti-set-environment))
      (olivetti-set-environment))
    (save-excursion
      (remove-overlays (point-min) (point-max) 'geo-agenda-svg-tag t)
      ;; Pass 1: compute live workload counts across the buffer.
      (goto-char (point-min))
      (let ((scan-sec ""))
        (while (not (eobp))
          (let* ((bol (line-beginning-position))
                 (eol (line-end-position))
                 (face (get-text-property bol 'face))
                 (marker (get-text-property bol 'org-marker)))
            (cond
             ((or (eq face 'org-super-agenda-header)
                  (and (listp face) (memq 'org-super-agenda-header face)))
              (setq sections (1+ sections)
                    scan-sec (upcase (string-trim (buffer-substring-no-properties bol eol)))))
             (marker
              (setq total (1+ total))
              (when (string= scan-sec "TODAY") (setq today-cnt (1+ today-cnt)))
              (when (string= scan-sec "OVERDUE") (setq overdue-cnt (1+ overdue-cnt)))
              (let ((st (get-text-property bol 'todo-state)))
                (when (string= st "NEXT") (setq next-cnt (1+ next-cnt)))
                (when (string= st "WAIT") (setq wait-cnt (1+ wait-cnt)))))))
          (forward-line 1)))
      ;; Update 29px header-line summary.
      (setq-local header-line-format
                  (concat (propertize "  Zen GTD" 'face 'bold)
                          (propertize (format "  ·  %d today  ·  %d overdue  ·  %d next  ·  %d waiting"
                                              today-cnt overdue-cnt next-cnt wait-cnt)
                                      'face 'geo-faded)))
      (when (fboundp 'geo-pad-header-line)
        (geo-pad-header-line))
      ;; Pass 2: decorate sections, aligned columns, and bottom key-hint bar.
      (goto-char (point-min))
      (while (not (eobp))
        (let* ((bol (line-beginning-position))
               (eol (line-end-position))
               (line-end (min (point-max) (1+ eol)))
               (face (get-text-property bol 'face))
               (marker (get-text-property bol 'org-marker)))
          (cond
           ((or (eq face 'org-super-agenda-header)
                (and (listp face) (memq 'org-super-agenda-header face)))
            (let* ((raw (string-trim (buffer-substring-no-properties bol eol)))
                   (tracked (upcase raw))
                   (icon (or (geo-agenda--section-icon raw) ""))
                   (count (geo-agenda--count-section-tasks bol))
                   (ov (make-overlay bol eol))
                   (sub-header
                    (concat "\n"
                            (propertize "  STATUS" 'face 'geo-card-sub-header)
                            (propertize " " 'display '(space :align-to 12) 'face 'geo-card-sub-header)
                            (propertize "TASK" 'face 'geo-card-sub-header)
                            (propertize " " 'display `(space :align-to ,proj-col) 'face 'geo-card-sub-header)
                            (propertize "PROJECT" 'face 'geo-card-sub-header)
                            (propertize " " 'display `(space :align-to ,due-col) 'face 'geo-card-sub-header)
                            (propertize "DUE / PRIO" 'face 'geo-card-sub-header))))
              (setq current-section raw)
              (put-text-property bol line-end 'face 'geo-card-header)
              (overlay-put ov 'geo-agenda-svg-tag t)
              (overlay-put ov 'evaporate t)
              (when first-header-p
                (setq first-header-p nil)
                (let ((ov-ic (geo-agenda--codicon "nf-cod-graph" 'geo-card-header))
                      (wk-ic (geo-agenda--codicon "nf-cod-pulse" 'geo-card-key))
                      (sm-ic (geo-agenda--codicon "nf-cod-list_unordered" 'geo-card-key)))
                  (overlay-put
                   ov 'before-string
                   (concat
                    (propertize "  " 'face 'geo-card-header)
                    ov-ic
                    (propertize (if (string-empty-p ov-ic) "OVERVIEW\n" "  OVERVIEW\n")
                                'face 'geo-card-header)
                    (propertize "  " 'face 'geo-card-key)
                    wk-ic
                    (propertize (if (string-empty-p wk-ic) "workload" "  workload")
                                'face 'geo-card-key)
                    (propertize " " 'display '(space :align-to 18))
                    (propertize (format "%d today  ·  %d overdue  ·  %d next  ·  %d waiting\n"
                                        today-cnt overdue-cnt next-cnt wait-cnt)
                                'face 'geo-card-val)
                    (propertize "  " 'face 'geo-card-key)
                    sm-ic
                    (propertize (if (string-empty-p sm-ic) "summary" "  summary")
                                'face 'geo-card-key)
                    (propertize " " 'display '(space :align-to 18))
                    (propertize (format "%d open tasks  ·  %d sections\n\n"
                                        total sections)
                                'face 'geo-card-val)))))
              (overlay-put ov 'display
                           (concat (propertize "  " 'face 'geo-card-header)
                                   icon
                                   (propertize (concat "  " tracked) 'face 'geo-card-header)
                                   (propertize " " 'display '(space :align-to (- right 2)))
                                   (propertize (number-to-string count) 'face 'geo-faded)))
              (overlay-put ov 'after-string sub-header)))
           (marker
            (unless first-task-pos
              (setq first-task-pos bol))
            (let ((deadline-badge nil)
                  (prio-badge nil)
                  (title-start bol)
                  (cat-label "—"))
              (save-excursion
                (goto-char bol)
                (when (re-search-forward
                       "\\(Late[ \t]+[0-9]+d\\|Overdue[ \t]+[0-9]+d\\|Due today\\|In[ \t]+[0-9]+d\\)[ \t]*"
                       eol t)
                  (let* ((matched (match-string 1))
                         (norm (upcase (replace-regexp-in-string "[ \t]+" " " matched)))
                         (color (cond ((string-prefix-p "DUE" norm) "#fec43f")
                                      ((string-prefix-p "IN " norm) "#d2b580")
                                      (t "#ef8386")))
                         (ov (make-overlay (match-beginning 0) (match-end 0))))
                    (overlay-put ov 'geo-agenda-svg-tag t)
                    (overlay-put ov 'evaporate t)
                    (overlay-put ov 'display "")
                    (setq title-start (max title-start (match-end 0))
                          deadline-badge (cons norm color)))))
              (when (and svg-p
                         (member (get-text-property bol 'todo-state)
                                 '("TODO" "NEXT" "WAIT" "DONE" "CANCELLED")))
                (save-excursion
                  (goto-char bol)
                  (when (re-search-forward
                         "\\_<\\(TODO\\|NEXT\\|WAIT\\|DONE\\|CANCELLED\\)\\_>[ \t]*"
                         eol t)
                    (let ((ov (make-overlay (match-beginning 1) (match-end 1))))
                      (overlay-put ov 'geo-agenda-svg-tag t)
                      (overlay-put ov 'evaporate t)
                      (overlay-put ov 'display (geo-agenda-status-pill (match-string 1))))
                    (when (< (match-end 1) (match-end 0))
                      (let ((sp-ov (make-overlay (match-end 1) (match-end 0))))
                        (overlay-put sp-ov 'geo-agenda-svg-tag t)
                        (overlay-put sp-ov 'evaporate t)
                        (overlay-put sp-ov 'display '(space :align-to 12))))
                    (setq title-start (max title-start (match-end 0))))))
              (save-excursion
                (goto-char bol)
                (when (re-search-forward "\\(\\[#[A-Z]\\]\\)[ \t]*" eol t)
                  (let ((ov (make-overlay (match-beginning 0) (match-end 0))))
                    (overlay-put ov 'geo-agenda-svg-tag t)
                    (overlay-put ov 'evaporate t)
                    (overlay-put ov 'display "")
                    (setq title-start (max title-start (match-end 0))
                          prio-badge (substring (match-string 1) 1 3)))))
              (when (> (- eol title-start) task-max)
                (let ((trunc-ov (make-overlay (+ title-start (1- task-max)) eol)))
                  (overlay-put trunc-ov 'geo-agenda-svg-tag t)
                  (overlay-put trunc-ov 'evaporate t)
                  (overlay-put trunc-ov 'display "…")))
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
                    (setq cat-label (truncate-string-to-width cat 12 0 nil "…")))))
              (when (< bol eol)
                (let ((ov (make-overlay (1- eol) eol))
                      (badges nil))
                  (when prio-badge
                    (push (if svg-p
                              (propertize prio-badge 'display
                                          (geo-svg-tag prio-badge "#86868e" t))
                            (propertize (concat "[" prio-badge "]") 'face 'geo-faded))
                          badges))
                  (when deadline-badge
                    (push (if svg-p
                              (propertize (car deadline-badge) 'display
                                          (geo-svg-tag (car deadline-badge)
                                                       (cdr deadline-badge) t))
                            (propertize (car deadline-badge) 'face 'geo-faded))
                          badges))
                  (overlay-put ov 'geo-agenda-svg-tag t)
                  (overlay-put ov 'evaporate t)
                  (overlay-put
                   ov 'after-string
                   (concat
                    (propertize " " 'display `(space :align-to ,proj-col))
                    (propertize cat-label 'face 'geo-faded)
                    (when badges
                      (concat (propertize " " 'display `(space :align-to ,due-col))
                              (string-join (nreverse badges) " "))))))))))
          (forward-line 1)))
      (let ((hint-ov (make-overlay (point-max) (point-max))))
        (overlay-put hint-ov 'geo-agenda-svg-tag t)
        (overlay-put hint-ov 'evaporate nil)
        (overlay-put hint-ov 'after-string
                     (propertize "\n  RET open · t todo · s schedule · d deadline · r refile · g refresh · q quit"
                                 'face '(:inherit geo-faded :height 0.85)))))
    (when first-task-pos
      (goto-char first-task-pos))))

(with-eval-after-load 'org-agenda
  (add-hook 'org-agenda-finalize-hook #'geo-agenda-apply-svg-tags)
  (setq org-agenda-window-setup 'current-window
        org-agenda-restore-windows-after-quit t
        org-agenda-format-date #'geo-agenda-format-date
        org-agenda-scheduled-leaders '("" "Overdue %dd ")
        org-agenda-deadline-leaders '("Due today " "In %2dd   " "Late %2dd ")
        org-agenda-block-separator ""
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
                     (org-agenda-remove-tags t)
                     (org-super-agenda-groups
                      '((:name "  TODAY" :time-grid t :date today :scheduled today :deadline today :order 1)
                        (:name "  OVERDUE" :scheduled past :deadline past :order 2)
                        (:name "  UPCOMING" :anything t :order 3)))))
            (alltodo ""
                     ((org-agenda-overriding-header "")
                      (org-agenda-remove-tags t)
                      (org-super-agenda-groups
                       '((:discard (:scheduled today))
                         (:discard (:deadline today))
                         (:discard (:scheduled past))
                         (:discard (:deadline past))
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
