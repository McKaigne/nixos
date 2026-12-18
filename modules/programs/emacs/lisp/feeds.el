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

(defun geo-elfeed--codicon (name face)
  "Return Nerd Codicon NAME styled with FACE, falling back cleanly."
  (cond
   ((fboundp 'geo-codicon) (geo-codicon name face -0.05))
   ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
    (nerd-icons-codicon name :face face :v-adjust -0.05))
   (t "")))

(defun geo-elfeed--search-status-icon (tags)
  "Return the leading unread dot for an entry with TAGS."
  (if (memq 'unread tags)
      (let ((blue (or (and (fboundp 'modus-themes-get-color-value)
                           (modus-themes-get-color-value 'blue-warmer))
                      "#79a8ff")))
        (propertize "●" 'face (list :foreground blue)))
    " "))

(defun geo-elfeed-search-print-entry (entry)
  "Print ENTRY to `elfeed-search' in a 2-column Reeder / Readwise layout."
  (let* ((tags (elfeed-entry-tags entry))
         (unread-p (memq 'unread tags))
         (icon (geo-elfeed--search-status-icon tags))
         (raw-title (elfeed-cleanup (or (elfeed-meta--title entry) "")))
         (title-str (if (string-empty-p raw-title)
                        (or (elfeed-entry-link entry) "(untitled)")
                      raw-title))
         (title-col (propertize title-str
                                'face (if unread-p
                                          'elfeed-search-unread-title-face
                                        'elfeed-search-title-face)
                                'mouse-face 'highlight
                                'follow-link [elfeed-entry]))
         (feed (elfeed-entry-feed entry))
         (feed-str (elfeed-cleanup (or (and feed (elfeed-meta--title feed)) "")))
         (topics (seq-take (geo-elfeed--display-topic-tags tags) 2))
         (date-str (format-time-string "%b %-d"
                                       (seconds-to-time (elfeed-entry-date entry))))
         (statuses (cl-remove-if-not (lambda (tag) (memq tag tags))
                                     geo-elfeed-status-tags)))
    ;; Keep one real buffer line per entry so `elfeed-goto-line', `j'/`k'
    ;; (`line-move-visual' nil), and `elfeed-search-selected' stay exact.
    ;; Pad both visual lines to `right' before their `display "\n"' breaks so
    ;; `geo-elfeed-hl-overlay' highlights the entire 2-line card as a solid block.
    (insert "  "
            icon
            (propertize " " 'display '(space :align-to 5))
            title-col
            (propertize " " 'display `(space :align-to (- right ,(max 7 (1+ (string-width date-str))))))
            (propertize date-str 'face 'elfeed-search-date-face)
            (propertize " " 'display '(space :align-to right))
            (propertize " " 'display "\n")
            (propertize " " 'display '(space :align-to 5))
            (propertize feed-str 'face 'elfeed-search-feed-face))
    (when topics
      (insert (propertize (concat "  ·  " (mapconcat #'symbol-name topics " · "))
                          'face 'geo-faded)))
    (when statuses
      (let ((pill-cols (+ (cl-reduce #'+ statuses
                                     :key (lambda (s) (+ (length (symbol-name s)) 2)))
                          (max 0 (1- (length statuses))))))
        (insert (propertize " " 'display `(space :align-to (- right ,pill-cols)))))
      (let ((first t))
        (dolist (tag statuses)
          (unless first
            (insert (propertize " " 'display '(space :width (4)))))
          (insert (geo-elfeed--search-status-pill tag))
          (setq first nil))))
    (insert (propertize " " 'display '(space :align-to right))
            (propertize " " 'display "\n" 'face '(:height 0.55)))))

(defun geo-elfeed-search-header ()
  "Return the editorial header-line string for `elfeed-search-mode'."
  (let* ((filter-str (string-trim (or elfeed-search-filter "")))
         (view-name (or (cdr (assoc filter-str geo-elfeed-view-names))
                        (if (string-empty-p filter-str) "All" filter-str)))
         (view-icon (let ((ic (geo-elfeed--codicon "nf-cod-rss" 'geo-faded)))
                      (unless (string-empty-p ic) (concat ic " "))))
         (view-label (concat (or view-icon "")
                             (propertize view-name 'face 'elfeed-search-filter-face)))
         (sep (propertize "  ·  " 'face 'geoline-faint))
         (jobs (elfeed--header-jobs)))
    (if jobs
        (if (or (not elfeed-db) (zerop (elfeed-db-last-update)))
            jobs
          (concat view-label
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
                    view-label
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

(defun geo-elfeed--insert-prop-row (icon key val-fn)
  "Insert one transparent Obsidian-style property row with ICON, KEY, and VAL-FN."
  (let ((ic (geo-elfeed--codicon icon 'geo-card-key)))
    (insert (propertize "  " 'face 'geo-card-row)
            (if (string-empty-p ic) "" (concat ic (propertize "  " 'face 'geo-card-row)))
            (propertize key 'face 'geo-card-key)
            (propertize " " 'display '(space :align-to 16) 'face 'geo-card-row))
    (funcall val-fn)
    (insert "\n")))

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
           (sep (propertize " · " 'face 'geo-card-key)))
      (setq list-buffers-directory title)
      (erase-buffer)
      (insert "\n")
      (insert (if (string-empty-p title)
                  (propertize "(Untitled)" 'face '(elfeed-show-title-face italic))
                (propertize title 'face 'elfeed-show-title-face))
              "\n\n")
      ;; Transparent Obsidian-style Article Properties block
      (let ((hdr-ic (geo-elfeed--codicon "nf-cod-note" 'geo-card-header)))
        (insert (propertize "  " 'face 'geo-card-header)
                (if (string-empty-p hdr-ic) "" (concat hdr-ic (propertize "  " 'face 'geo-card-header)))
                (propertize "ARTICLE\n" 'face 'geo-card-header)))
      (geo-elfeed--insert-prop-row
       "nf-cod-rss" "feed"
       (lambda () (insert (propertize feed-title 'face '(elfeed-show-feed-face geo-card-val)))))
      (when (and author-str (not (string-empty-p author-str)))
        (geo-elfeed--insert-prop-row
         "nf-cod-person" "author"
         (lambda () (insert (propertize author-str 'face 'geo-card-val)))))
      (geo-elfeed--insert-prop-row
       "nf-cod-calendar" "date"
       (lambda () (insert (propertize nicedate 'face 'geo-card-val))))
      (when (or status-tags topic-tags)
        (geo-elfeed--insert-prop-row
         "nf-cod-tag" "tags"
         (lambda ()
           (let ((first t))
             (dolist (tag status-tags)
               (unless first
                 (insert (propertize " " 'display '(space :width (5)) 'face 'geo-card-row)))
               (insert (geo-elfeed--status-pill tag))
               (setq first nil))
             (when topic-tags
               (unless first (insert (propertize "  " 'face 'geo-card-row)))
               (let ((topic-first t))
                 (dolist (tag topic-tags)
                   (unless topic-first (insert sep))
                   (insert (propertize (symbol-name tag)
                                       'face '(elfeed-show-tag-face geo-card-val)
                                       'mouse-face 'highlight
                                       'elfeed-tag tag
                                       'follow-link [elfeed-tag]))
                   (setq topic-first nil))))))))
      (when (and link (not (string-empty-p link)))
        (geo-elfeed--insert-prop-row
         "nf-cod-globe" "source"
         (lambda ()
           (let ((beg (point)))
             (elfeed-insert-link link "Open ↗")
             (add-face-text-property beg (point) 'geo-card-row 'append)))))
      (dolist (enclosure enclosures)
        (geo-elfeed--insert-prop-row
         "nf-cod-package" "enclosure"
         (lambda ()
           (let ((beg (point)))
             (elfeed-insert-link (car enclosure) nil elfeed-show-truncate-long-urls)
             (add-face-text-property beg (point) 'geo-card-row 'append)))))
      ;; Keep `elfeed-show-header-face' on the trailing newline so `elfeed-tube-show'
      ;; (`text-property-search-backward') anchors right below the card.
      (insert (propertize "\n" 'face 'elfeed-show-header-face))
      (insert (propertize "\n" 'face 'italic 'elfeed-entry-content t))
      (let ((shr-width 84))
        (if (and content (not (string-blank-p content)))
            (if (eq type 'html)
                (elfeed-insert-html content base)
              (insert content))
          (insert (propertize "(empty)\n" 'face 'italic 'elfeed-link-content t))))
      (goto-char (point-min)))))

(defvar-local geo-elfeed-hl-overlay nil
  "Single overlay highlighting the active 2-line entry in `elfeed-search'.")

(defun geo-elfeed-search--highlight-current ()
  "Highlight only the active 2-line entry without spilling onto the gap."
  (when (derived-mode-p 'elfeed-search-mode)
    (let ((beg (line-beginning-position))
          (end (max (line-beginning-position) (1- (line-end-position)))))
      (unless (overlayp geo-elfeed-hl-overlay)
        (setq geo-elfeed-hl-overlay (make-overlay beg end))
        (overlay-put geo-elfeed-hl-overlay 'face 'hl-line)
        (overlay-put geo-elfeed-hl-overlay 'priority -50))
      (if (< beg end)
          (move-overlay geo-elfeed-hl-overlay beg end)
        (delete-overlay geo-elfeed-hl-overlay)))))

(defun geo-elfeed-search--render-chrome ()
  "Render top hero banner and bottom key-hint bar via overlays (0 buffer lines)."
  (when (derived-mode-p 'elfeed-search-mode)
    (remove-overlays (point-min) (point-max) 'geo-elfeed-chrome t)
    (let* ((filter-str (string-trim (or elfeed-search-filter "")))
           (view-name (or (cdr (assoc filter-str geo-elfeed-view-names))
                          (if (string-empty-p filter-str) "All" filter-str)))
           (total (length elfeed-search-entries))
           (unread (cl-count-if (lambda (e) (elfeed-tagged-p 'unread e))
                                elfeed-search-entries))
           (db-update (if (fboundp 'elfeed-db-last-update) (elfeed-db-last-update) 0))
           (delta (- (float-time) db-update))
           (updated-str (cond
                         ((<= db-update 0) "never")
                         ((> delta elfeed-last-update-relative)
                          (format-time-string "%Y-%m-%d %H:%M"
                                              (seconds-to-time db-update)))
                         ((< delta 60) "< 1m ago")
                         (t (format "%s ago" (compat-call seconds-to-string delta t)))))
           (rss-ic (geo-elfeed--codicon "nf-cod-rss" 'geo-card-header))
           (top-ov (make-overlay (point-min) (point-min)))
           (bot-ov (make-overlay (point-max) (point-max))))
      (overlay-put top-ov 'geo-elfeed-chrome t)
      (overlay-put
       top-ov 'before-string
       (concat "\n"
               (propertize "  Feeds" 'face '(:weight bold :height 1.38))
               "\n"
               (propertize (format "  %s  ·  %d unread of %d  ·  %s"
                                   view-name unread total updated-str)
                           'face 'geo-faded)
               "\n\n"
               (propertize "  " 'face 'geo-card-header)
               rss-ic
               (propertize (if (string-empty-p rss-ic) "ENTRIES" "  ENTRIES")
                           'face 'geo-card-header)
               (propertize " " 'display '(space :align-to (- right 14))
                           'face 'geo-card-sub-header)
               (propertize "DATE / STATUS" 'face 'geo-card-sub-header)
               "\n"))
      (overlay-put bot-ov 'geo-elfeed-chrome t)
      (overlay-put
       bot-ov 'after-string
       (propertize
        "\n  RET read · d daily · w weekly · a arxiv · C critics · c note · t todo · r toggle read · G update · q quit"
        'face '(:inherit geo-faded :height 0.85)))
      (geo-elfeed-search--highlight-current))))

(defvar-local geo-elfeed--last-width nil
  "Last total window width applied by `geo-elfeed--sync-width'.")

(defvar geo-elfeed--reflowing nil
  "Non-nil while `geo-elfeed--sync-width' is updating Olivetti margins.")

(defun geo-elfeed--sync-width (&optional win)
  "Adapt `olivetti-body-width' dynamically to full-screen vs split panes."
  (unless geo-elfeed--reflowing
    (let* ((geo-elfeed--reflowing t)
           (w (or (and (window-live-p win) win)
                  (get-buffer-window (current-buffer) 0)
                  (selected-window)))
           (win-w (if (window-live-p w) (window-total-width w) (frame-width))))
      (unless (eql win-w geo-elfeed--last-width)
        (setq geo-elfeed--last-width win-w)
        (cond
         ((derived-mode-p 'elfeed-search-mode)
          (setq-local olivetti-body-width
                      (if (>= win-w 128) 106 (max 76 (- win-w 4)))))
         ((derived-mode-p 'elfeed-show-mode)
          (let ((bw (if (>= win-w 120) 92 (max 72 (- win-w 4)))))
            (setq-local olivetti-body-width bw
                        shr-width (min 88 (- bw 4))))))
        (when (and (bound-and-true-p olivetti-mode)
                   (fboundp 'olivetti-set-environment))
          (olivetti-set-environment))))))

(defun geo-elfeed--on-window-size-change (frame)
  "Reflow Elfeed buffer width when its window is split or resized."
  (unless geo-elfeed--reflowing
    (when (derived-mode-p 'elfeed-search-mode 'elfeed-show-mode)
      (geo-elfeed--sync-width (get-buffer-window (current-buffer) frame)))))

(defun geo-elfeed-search-setup ()
  "Center `elfeed-search-mode' in `olivetti-mode' for editorial feed layout."
  (when (fboundp 'hl-line-mode)
    (hl-line-mode -1))
  (setq geo-elfeed--last-width nil)
  (setq-local olivetti-body-width
              (let ((win-w (window-total-width (selected-window))))
                (if (>= win-w 128) 106 (max 76 (- win-w 4)))))
  (setq-local line-spacing 0.16)
  (setq-local cursor-type nil
              meow-cursor-type-motion '(bar . 0)
              cursor-in-non-selected-windows nil)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  ;; Set after `olivetti-mode', which enables `visual-line-mode' and resets
  ;; `line-move-visual' to t; logical line motion keeps `j'/`k' 1 entry/press.
  (setq-local line-move-visual nil)
  (add-hook 'window-size-change-functions #'geo-elfeed--on-window-size-change nil t)
  (add-hook 'elfeed-search-update-hook #'geo-elfeed-search--render-chrome nil t)
  (add-hook 'post-command-hook #'geo-elfeed-search--highlight-current nil t)
  (geo-elfeed-search--render-chrome))

(defun geo-elfeed-show-setup ()
  "Enable comfortable prose wrapping and centered margins in `elfeed-show-mode'."
  (setq geo-elfeed--last-width nil)
  (let* ((win-w (window-total-width (selected-window)))
         (bw (if (>= win-w 120) 92 (max 72 (- win-w 4)))))
    (setq-local olivetti-body-width bw
                shr-width (min 88 (- bw 4))))
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  (add-hook 'window-size-change-functions #'geo-elfeed--on-window-size-change nil t)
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
