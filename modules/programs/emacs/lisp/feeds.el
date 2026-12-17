;;; feeds.el -*- lexical-binding: t -*-

;;; Elfeed Core & Reading Layout

(defconst geo-elfeed-internal-tags
  '(unread daily weekly arxiv noted todo fav star elfeed)
  "Operational and cadence tags excluded when deriving Zettel topic tags.")

(defconst geo-elfeed-status-tags
  '(noted todo fav)
  "Workflow status tags rendered as SVG pills in Elfeed views.")

(defconst geo-elfeed-cadence-tags
  '(daily weekly)
  "Cadence tags ordered after domain topic tags in search rows.")

(defconst geo-elfeed-view-names
  '(("@1-week-ago +unread +daily"  . "Daily")
    ("@2-weeks-ago +unread +weekly" . "Weekly")
    ("@1-week-ago +unread +arxiv"   . "arXiv")
    ("@2-weeks-ago +unread +critic" . "Critics")
    ("@2-weeks-ago +unread +wild"   . "Wildcards")
    ("@2-weeks-ago +unread +jobs"   . "Jobs")
    ("@2-weeks-ago +unread +mscs"   . "MSCS")
    ("+fav"                         . "Favorites")
    ("@2-weeks-ago +unread"         . "All Unread")
    ("+daily"                       . "Daily")
    ("+weekly"                      . "Weekly")
    ("+arxiv"                       . "arXiv")
    ("+critic"                      . "Critics")
    ("+wild"                        . "Wildcards")
    ("+jobs"                        . "Jobs")
    ("+mscs"                        . "MSCS"))
  "Human-readable titles for standard Elfeed filter views.")

(defun geo-elfeed--tag-color (tag)
  "Return hex color for status TAG (`noted', `todo', `fav')."
  (let ((palette (fboundp 'modus-themes-get-color-value)))
    (pcase tag
      ('noted (or (and palette (modus-themes-get-color-value 'green-cooler)) "#11c777"))
      ('todo  (or (and (fboundp 'geo-hex-color)
                       (geo-hex-color (face-foreground 'default nil t) 'fg-main))
                  (and palette (modus-themes-get-color-value 'fg-main))
                  "#ffffff"))
      ('fav   (or (and palette (modus-themes-get-color-value 'yellow-warmer)) "#fec43f")))))

(defun geo-elfeed--status-pill (tag)
  "Return a propertized SVG pill (GUI) or text pill (TTY) for status TAG."
  (let ((label (upcase (symbol-name tag)))
        (color (geo-elfeed--tag-color tag)))
    (if (and (display-graphic-p) (fboundp 'geo-svg-tag))
        (propertize (concat "[" label "]")
                    'display (geo-svg-tag label color t)
                    'elfeed-tag tag
                    'mouse-face 'highlight
                    'follow-link [elfeed-tag])
      (propertize (concat "[" label "]")
                  'face (list :foreground color :weight 'bold)
                  'elfeed-tag tag
                  'mouse-face 'highlight
                  'follow-link [elfeed-tag]))))

(defun geo-elfeed--display-topic-tags (tags)
  "Return topic tags from TAGS ordered with domain tags before cadence tags."
  (let (domain cadence)
    (dolist (tag tags)
      (unless (or (eq tag 'unread) (eq tag 'elfeed) (eq tag 'star)
                  (memq tag geo-elfeed-status-tags))
        (if (memq tag geo-elfeed-cadence-tags)
            (push tag cadence)
          (push tag domain))))
    (nconc (nreverse domain) (nreverse cadence))))

(defun geo-elfeed--search-tag-color (tag)
  "Return hex color for search status pill TAG (`noted', `todo', `fav')."
  (let ((palette (fboundp 'modus-themes-get-color-value)))
    (pcase tag
      ('noted (or (and palette (modus-themes-get-color-value 'green-cooler)) "#11c777"))
      ('todo  (or (and palette (modus-themes-get-color-value 'blue-warmer)) "#79a8ff"))
      ('fav   (or (and palette (modus-themes-get-color-value 'yellow-warmer)) "#fec43f")))))

(defun geo-elfeed--search-status-pill (tag)
  "Return a filled knockout SVG pill (GUI) or text pill (TTY) for status TAG."
  (let ((label (upcase (symbol-name tag)))
        (color (geo-elfeed--search-tag-color tag)))
    (if (and (display-graphic-p) (fboundp 'geo-svg-tag))
        (propertize " "
                    'display (geo-svg-tag label color t)
                    'elfeed-tag tag
                    'mouse-face 'highlight
                    'follow-link [elfeed-tag])
      (propertize (concat "[" label "]")
                  'face (list :foreground color)
                  'elfeed-tag tag
                  'mouse-face 'highlight
                  'follow-link [elfeed-tag]))))

(defun geo-elfeed--search-status-icon (tags)
  "Return the leading status icon string for an entry with TAGS."
  (let ((fav-p (memq 'fav tags))
        (unread-p (memq 'unread tags))
        (nerd-p (and (display-graphic-p) (fboundp 'nerd-icons-codicon))))
    (cond
     (fav-p
      (if nerd-p
          (nerd-icons-codicon "nf-cod-star_full"
                              :face (list :foreground (geo-elfeed--search-tag-color 'fav))
                              :v-adjust -0.05)
        (propertize "★" 'face (list :foreground (geo-elfeed--search-tag-color 'fav)))))
     (unread-p
      (if nerd-p
          (nerd-icons-codicon "nf-cod-circle_small_filled"
                              :face 'geo-salient
                              :v-adjust -0.05)
        (propertize "•" 'face 'geo-salient)))
     (t ""))))

(defun geo-elfeed-search-print-entry (entry)
  "Print ENTRY to `elfeed-search' as a two-line editorial card on one buffer line."
  (let* ((win (get-buffer-window (current-buffer)))
         (win-w (if (window-live-p win) (window-width win) (frame-width)))
         (title-w (max 20 (min 82 (- win-w 4))))
         (tags (elfeed-entry-tags entry))
         (unread-p (memq 'unread tags))
         (icon (geo-elfeed--search-status-icon tags))
         (gutter (propertize " " 'display '(space :align-to 3)))
         (raw-title (elfeed-cleanup (or (elfeed-meta--title entry) "")))
         (title-str (if (string-empty-p raw-title)
                        (or (elfeed-entry-link entry) "(untitled)")
                      raw-title))
         (title-col (propertize (truncate-string-to-width title-str title-w 0 nil "…")
                                'face (if unread-p
                                          'elfeed-search-unread-title-face
                                        'elfeed-search-title-face)
                                'mouse-face 'highlight
                                'follow-link [elfeed-entry]))
         (feed (elfeed-entry-feed entry))
         (raw-feed (elfeed-cleanup (or (and feed (elfeed-meta--title feed)) "")))
         (feed-str (truncate-string-to-width raw-feed 36 0 nil "…"))
         (date-str (format-time-string "%b %-d"
                                       (seconds-to-time (elfeed-entry-date entry))))
         (topics (seq-take (geo-elfeed--display-topic-tags tags) 3))
         (statuses (cl-remove-if-not (lambda (tag) (memq tag tags))
                                     geo-elfeed-status-tags))
         (sep (propertize "  ·  " 'face 'geo-faded))
         (tag-sep (propertize " · " 'face 'geo-faded))
         (meta-line
          (concat
           "\n   "
           (propertize feed-str 'face 'elfeed-search-feed-face)
           sep
           (propertize date-str 'face 'elfeed-search-date-face)
           (if topics
               (concat sep
                       (mapconcat (lambda (tag)
                                    (propertize (symbol-name tag)
                                                'face 'elfeed-search-tag-face))
                                  topics tag-sep))
             ""))))
    ;; Keep one real buffer line per entry (no literal `\n') so `elfeed-goto-line',
    ;; `j'/`k' (`line-move-visual' nil), and line updates stay exact.  Emit the
    ;; SVG status pills directly as buffer text properties (Emacs does not
    ;; evaluate nested `'display' images inside a `'display' string).
    (insert icon gutter title-col (propertize " " 'display meta-line))
    (when statuses
      (insert (propertize " " 'display "  "))
      (let ((first t))
        (dolist (tag statuses)
          (unless first
            (insert (propertize " " 'display '(space :width (4)))))
          (insert (geo-elfeed--search-status-pill tag))
          (setq first nil))))
    (insert (propertize " " 'display "\n" 'face '(:height 0.45)))))

(defun geo-elfeed-search-header ()
  "Return the editorial header-line string for `elfeed-search-mode'."
  (let* ((filter-str (string-trim (or elfeed-search-filter "")))
         (view-name (or (cdr (assoc filter-str geo-elfeed-view-names))
                        (if (string-empty-p filter-str) "All" filter-str)))
         (sep (propertize "  ·  " 'face 'geoline-faint))
         (jobs (elfeed--header-jobs)))
    (if jobs
        (if (or (not elfeed-db) (zerop (elfeed-db-last-update)))
            jobs
          (concat (propertize view-name 'face 'elfeed-search-filter-face)
                  sep
                  (propertize jobs 'face 'geoline-faint)))
      (let* ((total (length elfeed-search-entries))
             (unread (cl-count-if (lambda (e) (elfeed-tagged-p 'unread e))
                                  elfeed-search-entries))
             (count-str (propertize (format "%d/%d" unread total)
                                    'face 'elfeed-search-unread-count-face))
             (db-update (elfeed-db-last-update))
             (delta (- (float-time) db-update))
             (updated-str (cond
                           ((<= db-update 0) "never")
                           ((> delta elfeed-last-update-relative)
                            (format-time-string "%Y-%m-%d %H:%M"
                                                (seconds-to-time db-update)))
                           ((< delta 60) "< 1m ago")
                           (t (format "%s ago" (compat-call seconds-to-string delta t)))))
             (left (concat
                    (propertize view-name 'face 'elfeed-search-filter-face)
                    sep
                    count-str
                    sep
                    (elfeed--header-error-count)
                    (elfeed--header-button
                     #'elfeed-update
                     (propertize updated-str 'face 'geoline-faint)
                     "Update all feeds (G)")))
             (win (or (get-buffer-window (current-buffer)) (selected-window)))
             (win-w (if (window-live-p win) (window-width win) (frame-width)))
             (hint "d daily · w weekly · a arxiv · C critics · c note · t todo"))
        (if (and (>= win-w 95)
                 (<= (string-width left) (- win-w 62)))
            (concat left
                    (propertize " " 'display '(space :align-to (- right 58))
                                'face 'geoline-faint)
                    (propertize hint 'face 'geoline-faint))
          left)))))

(defun geo-elfeed-show-refresh ()
  "Render the active Elfeed entry in a centered editorial magazine layout."
  (when-let* ((entry elfeed-show-entry))
    (let* ((inhibit-read-only t)
           (title (elfeed-cleanup (or (elfeed-entry-title entry) "")))
           (date (seconds-to-time (elfeed-entry-date entry)))
           (nicedate (format-time-string "%Y-%m-%d" date))
           (authors (elfeed-meta entry :authors))
           (author-str (when (and elfeed-show-author authors)
                         (string-trim
                          (mapconcat #'elfeed-show--format-author authors ", "))))
           (link (elfeed-entry-link entry))
           (tags (elfeed-entry-tags entry))
           (status-tags (cl-remove-if-not
                         (lambda (tag) (memq tag geo-elfeed-status-tags))
                         tags))
           (topic-tags (geo-elfeed--display-topic-tags tags))
           (feed (elfeed-entry-feed entry))
           (feed-title (or (and feed (elfeed-meta--title feed)) "Unknown feed"))
           (base (and feed (elfeed-compute-base
                             (or (elfeed-meta entry :base-url)
                                 (elfeed-feed-url feed)))))
           (enclosures (elfeed-entry-enclosures entry))
           (content (elfeed-deref (elfeed-entry-content entry)))
           (type (elfeed-entry-content-type entry))
           (sep (propertize " · " 'face 'geo-faded)))
      (setq list-buffers-directory title)
      (erase-buffer)
      (insert "\n")
      (insert (if (string-empty-p title)
                  (propertize "(Untitled)" 'face '(elfeed-show-title-face italic))
                (propertize title 'face 'elfeed-show-title-face))
              "\n")
      ;; Editorial byline: Feed · Author · Date · Open ↗
      (insert (propertize feed-title 'face 'elfeed-show-feed-face))
      (when (and author-str (not (string-empty-p author-str)))
        (insert sep (propertize author-str 'face 'elfeed-show-author-face)))
      (insert sep (propertize nicedate 'face 'geo-faded))
      (when (and link (not (string-empty-p link)))
        (insert sep)
        (elfeed-insert-link link "Open ↗"))
      (insert "\n")
      ;; Tags row (status pills + topic tags)
      (when (or status-tags topic-tags)
        (let ((first t))
          (dolist (tag status-tags)
            (unless first (insert " "))
            (insert (geo-elfeed--status-pill tag))
            (setq first nil))
          (when topic-tags
            (unless first (insert "  "))
            (let ((topic-first t))
              (dolist (tag topic-tags)
                (unless topic-first (insert sep))
                (insert (propertize (symbol-name tag)
                                    'face 'elfeed-show-tag-face
                                    'mouse-face 'highlight
                                    'elfeed-tag tag
                                    'follow-link [elfeed-tag]))
                (setq topic-first nil)))))
        (insert "\n"))
      ;; Enclosures (if any)
      (dolist (enclosure enclosures)
        (insert (propertize "Enclosure  " 'face 'geo-faded))
        (elfeed-insert-link (car enclosure) nil elfeed-show-truncate-long-urls)
        (insert "\n"))
      ;; Flush 1px hairline divider.  Keep `elfeed-show-header-face' on the
      ;; trailing newline so `elfeed-tube-show' (`text-property-search-backward')
      ;; anchors video duration, thumbnails, and transcripts right below the rule.
      (insert (propertize " " 'display '(space :align-to right) 'face 'geo-agenda-rule)
              (propertize "\n" 'face 'elfeed-show-header-face))
      (insert (propertize "\n" 'face 'italic 'elfeed-entry-content t))
      (let ((shr-width 84))
        (if (and content (not (string-blank-p content)))
            (if (eq type 'html)
                (elfeed-insert-html content base)
              (insert content))
          (insert (propertize "(empty)\n" 'face 'italic 'elfeed-link-content t))))
      (goto-char (point-min)))))

(defun geo-elfeed-search-setup ()
  "Center `elfeed-search-mode' in `olivetti-mode' for editorial feed cards."
  (setq-local line-spacing 0.12)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  ;; Set after `olivetti-mode', which enables `visual-line-mode' and resets
  ;; `line-move-visual' to t; logical line motion keeps `j'/`k' 1 card/press.
  (setq-local line-move-visual nil))

(defun geo-elfeed-show-setup ()
  "Enable comfortable prose wrapping and centered margins in `elfeed-show-mode'."
  (setq-local shr-width 84)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  (visual-line-mode 1)
  (visual-wrap-prefix-mode 1))

(use-package elfeed
  :commands (elfeed elfeed-update)
  :init
  ;; Set before `elfeed-search', `elfeed-show', and `elfeed-tube-setup' load so
  ;; `elfeed-tube-setup' attaches its `:after' advice to `geo-elfeed-show-refresh'.
  (setq elfeed-search-print-entry-function #'geo-elfeed-search-print-entry
        elfeed-search-header-function #'geo-elfeed-search-header
        elfeed-show-refresh-function #'geo-elfeed-show-refresh)
  :custom
  (elfeed-db-directory (geo-state-file "elfeed"))
  (elfeed-user-agent "Emacs elfeed (personal reader)")
  ;; Keep concurrent connections moderate so slow/strict hosts don't fail DNS.
  (elfeed-curl-max-connections 8)
  (elfeed-search-filter "@1-week-ago +unread +daily")
  (elfeed-search-title-max-width 92)
  (elfeed-search-trailing-width 32)
  (elfeed-show-entry-switch #'pop-to-buffer-same-window)
  (elfeed-show-entry-delete #'elfeed-kill-buffer)
  :hook ((elfeed-search-mode . geo-elfeed-search-setup)
         (elfeed-show-mode . geo-elfeed-show-setup)))

(use-package elfeed-org
  :after elfeed
  :demand t
  :custom
  (rmh-elfeed-org-files (list (geo-org-file "elfeed.org")))
  :config
  (elfeed-org))

;;; YouTube Feeds (elfeed-tube)

(use-package elfeed-tube
  :after elfeed
  :demand t
  :custom
  (elfeed-tube-auto-save-p nil)
  (elfeed-tube-auto-fetch-p t)
  :config
  ;; Ensure `elfeed-tube-setup' advises `geo-elfeed-show-refresh'.
  (setq elfeed-show-refresh-function #'geo-elfeed-show-refresh)
  (elfeed-tube-setup))

(use-package elfeed-tube-mpv
  :after elfeed-tube
  :demand t)

;;; Helpers & Note / GTD Capture

(defun geo-elfeed-view (filter)
  "Set the active `elfeed-search' filter to FILTER."
  (interactive (list (read-string "Elfeed filter: " elfeed-search-filter)))
  (elfeed-search-set-filter filter))

(defun geo-elfeed-current-entry ()
  "Return the active Elfeed entry in `elfeed-show-mode' or `elfeed-search-mode'."
  (cond
   ((derived-mode-p 'elfeed-show-mode) elfeed-show-entry)
   ((derived-mode-p 'elfeed-search-mode) (elfeed-search-selected :single))))

(defun geo-elfeed-entry-topic-tags (entry)
  "Return clean Org topic tag strings for ENTRY."
  (cl-loop for tag in (elfeed-entry-tags entry)
           unless (memq tag geo-elfeed-internal-tags)
           ;; Org filetags only accept `[[:alnum:]_@#%]'; normalize hyphens/punctuation.
           collect (replace-regexp-in-string "[^[:alnum:]_@#%]+" "_" (symbol-name tag))))

(defun geo-elfeed--refresh-entry (entry)
  "Refresh ENTRY in the search buffer (if open) and current show buffer."
  (when-let* ((search-buf (get-buffer "*elfeed-search*"))
              ((buffer-live-p search-buf)))
    (with-current-buffer search-buf
      (elfeed-search-update-entry entry)))
  (when (and (derived-mode-p 'elfeed-show-mode)
             (eq elfeed-show-entry entry))
    (elfeed-show-refresh)))

(defun geo-elfeed--entry-excerpt (entry &optional max-chars)
  "Return a plain-text excerpt from ENTRY if content is already fetched."
  (when-let* ((raw (elfeed-deref (elfeed-entry-content entry)))
              ((not (string-blank-p raw))))
    (let* ((limit (or max-chars 600))
           (text (if (eq (elfeed-entry-content-type entry) 'html)
                     (with-temp-buffer
                       (insert raw)
                       (if (fboundp 'libxml-parse-html-region)
                           (let ((dom (libxml-parse-html-region (point-min) (point-max))))
                             (require 'shr)
                             (erase-buffer)
                             (shr-insert-document dom))
                         (goto-char (point-min))
                         (while (re-search-forward "<[^>]+>" nil t)
                           (replace-match " ")))
                       (buffer-substring-no-properties (point-min) (point-max)))
                   raw))
           (cleaned (string-trim (replace-regexp-in-string "[ \t\n\r]+" " " text))))
      (unless (string-empty-p cleaned)
        (if (> (length cleaned) limit)
            (concat (string-trim-right (substring cleaned 0 limit)) "...")
          cleaned)))))

(defun geo-elfeed-capture-note ()
  "Visit an existing Org-roam note for this entry's URL, or capture a Zettel."
  (interactive)
  (require 'org-roam)
  (let* ((entry (or (geo-elfeed-current-entry)
                    (user-error "No Elfeed entry selected")))
         (url (elfeed-entry-link entry))
         (title (or (elfeed-entry-title entry) "Untitled"))
         (feed-title (or (when-let* ((feed (elfeed-entry-feed entry)))
                           (elfeed-meta--title feed))
                         "Unknown feed"))
         (date (format-time-string "%Y-%m-%d" (seconds-to-time (elfeed-entry-date entry))))
         (topics (geo-elfeed-entry-topic-tags entry))
         (filetags (concat ":" (mapconcat #'identity
                                          (delete-dups (append topics '("literature")))
                                          ":")
                           ":"))
         (excerpt (geo-elfeed--entry-excerpt entry))
         (source-link (if url (org-link-make-string url title) title))
         (body (concat
                "- Source :: " source-link "\n"
                "- Feed :: " feed-title "\n"
                "- Date :: " date "\n\n"
                (if excerpt
                    (concat "* Excerpt\n#+begin_quote\n" excerpt "\n#+end_quote\n\n* Notes\n")
                  "* Notes\n")))
         (existing (and url (org-roam-node-from-ref url))))
    (elfeed-tag entry 'noted)
    (geo-elfeed--refresh-entry entry)
    (if existing
        (org-roam-node-visit existing)
      ;; Pass pre-rendered body via `:info' so `%` or `${...}` in feed content
      ;; are never expanded by `org-roam-format-template' / `org-capture-fill-template'.
      (org-roam-capture-
       :node (org-roam-node-create :title title)
       :info (append (when url (list :ref url))
                     (list :feed-filetags filetags
                           :feed-body body))
       :props '(:finalize find-file)
       :templates
       '(("l" "literature" plain "%(plist-get org-roam-capture--info :feed-body)%?"
          :target (file+head "${slug}.org"
                             "#+title: ${title}\n#+filetags: ${feed-filetags}\n#+startup: content\n\n")
          :unnarrowed t))))))

(defun geo-elfeed-capture-todo ()
  "Append a reading TODO for the current Elfeed entry to `gtd.org' Inbox."
  (interactive)
  (require 'org)
  (let* ((entry (or (geo-elfeed-current-entry)
                    (user-error "No Elfeed entry selected")))
         (title (or (elfeed-entry-title entry) "Untitled"))
         (url (elfeed-entry-link entry))
         (id (elfeed-entry-id entry))
         (elfeed-uri (format "elfeed:%s#%s" (car id) (cdr id)))
         (link (org-link-make-string elfeed-uri title))
         (created (format-time-string (org-time-stamp-format t t)))
         (gtd-file (geo-org-file "gtd.org"))
         (heading (concat
                   "* TODO Read: " link "\n"
                   ":PROPERTIES:\n"
                   (when url (format ":URL: %s\n" url))
                   (format ":CREATED: %s\n" created)
                   ":END:\n")))
    (make-directory (file-name-directory gtd-file) t)
    (with-current-buffer (find-file-noselect gtd-file)
      (save-excursion
        (goto-char (point-min))
        (unless (re-search-forward "^\\* Inbox\\b" nil t)
          (goto-char (point-max))
          (unless (bolp) (insert "\n"))
          (insert "* Inbox\n:PROPERTIES:\n:CATEGORY: inbox\n:END:\n"))
        (org-end-of-subtree t t)
        (unless (bolp) (insert "\n"))
        (insert heading))
      (save-buffer))
    (elfeed-tag entry 'todo)
    (geo-elfeed--refresh-entry entry)
    (message "Queued reading TODO in %s: %s" (abbreviate-file-name gtd-file) title)))

(defun geo-elfeed-toggle-fav ()
  "Toggle the `fav' tag on the current or selected Elfeed entry(ies)."
  (interactive)
  (let ((entries (cond
                  ((derived-mode-p 'elfeed-show-mode)
                   (and elfeed-show-entry (list elfeed-show-entry)))
                  ((derived-mode-p 'elfeed-search-mode)
                   (elfeed-search-selected)))))
    (unless entries
      (user-error "No Elfeed entry selected"))
    (dolist (entry entries)
      (if (elfeed-tagged-p 'fav entry)
          (elfeed-untag entry 'fav)
        (elfeed-tag entry 'fav))
      (geo-elfeed--refresh-entry entry))))

(defalias 'geo-elfeed-toggle-star #'geo-elfeed-toggle-fav)

;;; Keybindings

;; Leave `j'/`k' unbound in `elfeed-search-mode-map' for Meow Motion navigation.
(with-eval-after-load 'elfeed-search
  (pcase-dolist (`(,key . ,filter)
                 '(("d" . "@1-week-ago +unread +daily")
                   ("w" . "@2-weeks-ago +unread +weekly")
                   ("a" . "@1-week-ago +unread +arxiv")
                   ("C" . "@2-weeks-ago +unread +critic")
                   ("W" . "@2-weeks-ago +unread +wild")
                   ("J" . "@2-weeks-ago +unread +jobs")
                   ("M" . "@2-weeks-ago +unread +mscs")
                   ("*" . "+fav")
                   ("A" . "@2-weeks-ago +unread")))
    (keymap-set elfeed-search-mode-map key
                (lambda ()
                  (interactive)
                  (geo-elfeed-view filter))))
  (keymap-set elfeed-search-mode-map "c" #'geo-elfeed-capture-note)
  (keymap-set elfeed-search-mode-map "t" #'geo-elfeed-capture-todo)
  (keymap-set elfeed-search-mode-map "e" #'geo-elfeed-toggle-fav)
  (keymap-set elfeed-search-mode-map "o" #'elfeed-search-browse-url)
  (keymap-set elfeed-search-mode-map "v" #'elfeed-tube-mpv)
  (keymap-set elfeed-search-mode-map "F" #'elfeed-tube-fetch)
  (keymap-set elfeed-search-mode-map "G" #'elfeed-update)
  (keymap-set elfeed-search-mode-map "r" #'elfeed-search-untag-all-unread)
  (keymap-set elfeed-search-mode-map "u" #'elfeed-search-tag-all-unread))

(with-eval-after-load 'elfeed-show
  (keymap-set elfeed-show-mode-map "c" #'geo-elfeed-capture-note)
  (keymap-set elfeed-show-mode-map "t" #'geo-elfeed-capture-todo)
  (keymap-set elfeed-show-mode-map "e" #'geo-elfeed-toggle-fav)
  (keymap-set elfeed-show-mode-map "o" #'elfeed-show-visit)
  (keymap-set elfeed-show-mode-map "v" #'elfeed-tube-mpv)
  (keymap-set elfeed-show-mode-map "F" #'elfeed-tube-fetch))
