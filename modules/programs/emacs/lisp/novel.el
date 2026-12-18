;;; novel.el -*- lexical-binding: t -*-

;;; Novel Studio: Project Wizard, Organizer, Snapshots & Manuscript Compiler
;;
;; Multi-file novel workspace built on top of `binder', `olivetti',
;; `tabspaces', `typst', and `pandoc':
;; - `geo-novel-new'             : scaffold a novel project + `.binder.el'
;; - `geo-novel-organizer'       : centered Obsidian-card manuscript board
;; - `geo-novel-snapshot*'       : timestamped chapter snapshots, diff & restore
;; - `geo-novel-compile'         : Trade/Beta/Shunn PDF (Typst), EPUB, DOCX, Clipboard
;; - `geo-novel-total-words'     : cached counted-chapter total for modeline/reports

(require 'cl-lib)
(require 'subr-x)
(require 'transient)

(declare-function binder-cd "binder")
(declare-function binder-read "binder")
(declare-function binder-write "binder")
(declare-function binder-get-item "binder")
(declare-function binder-insert-item "binder")
(declare-function binder-delete-item "binder")
(declare-function binder-mode "binder")
(declare-function olivetti-mode "olivetti")
(declare-function tabspaces-switch-or-create-workspace "tabspaces")
(declare-function modus-themes-get-color-value "modus-themes")
(declare-function geo-svg-tag "ui")
(declare-function geo-svg-progress "ui")
(declare-function geo-faded-color "ui")
(declare-function geo-codicon "ui")
(declare-function geo-pad-header-line "geoline")
(declare-function geo-prose-word-count "writing")
(declare-function geo-prose--svg-bar "prose")
(declare-function geo-writing-report "writing")
(declare-function geo-writing-history "writing")
(declare-function nerd-icons-codicon "nerd-icons")
(declare-function meow-motion-mode "meow")

(defvar binder-project-directory)
(defvar binder--cache)
(defvar olivetti-body-width)
(defvar geo-writing-directory)

;;; Configuration & Constants

(defcustom geo-novel-default-target 80000
  "Default target word count for new novel projects."
  :type 'integer
  :group 'files)

(defcustom geo-novel-default-chapter-target 2500
  "Default target word count for new chapters."
  :type 'integer
  :group 'files)

(defcustom geo-novel-pdf-viewer 'pdf-tools
  "Viewer used to preview compiled novel PDFs."
  :type '(choice (const :tag "Emacs pdf-tools" pdf-tools)
                 (const :tag "Zathura" zathura))
  :group 'files)

(defconst geo-novel-statuses '("sketch" "draft" "revise" "done" "scene" "used" "notes")
  "Ordered list of valid item status flags.
`scene' (active Scene Bank), `used' (archived after stitching), and
`notes' items are Not Counted: excluded from chapter numbering, word
totals, target totals, and default manuscript compilation.")

(defcustom geo-novel-organizer-columns
  '((:key "cast"  :label "CAST"  :width 15)
    (:key "place" :label "PLACE" :width 15))
  "Metadata columns displayed after TARGET in `geo-novel-organizer'.
Each entry is a plist (:key KEYWORD :label HEADER :width COLS) matching
Org `#+KEYWORD: value' lines in chapter files.  Customize this list to
swap in `beat', `arc', `mood', `threads', or any custom keyword."
  :type '(repeat (plist :key-type symbol :value-type sexp))
  :group 'files)

(defcustom geo-novel-scene-columns
  '((:key "cast" :label "CAST" :width 15)
    (:key "arc"  :label "ARC"  :width 15))
  "Metadata columns displayed in the SCENE BANK card of `geo-novel-organizer'."
  :type '(repeat (plist :key-type symbol :value-type sexp))
  :group 'files)

(defcustom geo-novel-chapter-metadata-keys
  '("cast" "place" "arc" "beat" "mood" "threads")
  "Ordered Org `#+key:' metadata fields scaffolded in new chapters and
edited by `geo-novel-organizer-set-metadata'."
  :type '(repeat string)
  :group 'files)

(defvar geo-novel--word-cache (make-hash-table :test #'equal)
  "Cache mapping expanded novel root directories to summary plists.")

(defvar-local geo-novel-organizer--root nil
  "Expanded novel root directory for the current organizer buffer.")

(defvar-local geo-novel-organizer--last-width nil
  "Last total window width rendered in `geo-novel-organizer-mode'.")

(defvar geo-novel-organizer--reflowing nil
  "Non-nil while `geo-novel-organizer--on-window-size-change' is re-rendering.")

(defun geo-novel-organizer--layout (&optional win)
  "Return responsive column and width layout plist for WIN."
  (let* ((w (or (and (window-live-p win) win)
                (get-buffer-window (current-buffer) 0)
                (selected-window)))
         (win-w (if (window-live-p w) (window-total-width w) (frame-width))))
    (cond
     ((>= win-w 124)
      (list :win-w win-w :body-w 108 :title-w 26 :status-col 34
            :words-col 45 :target-col 53 :meta-col 67 :bar-px 240))
     ((>= win-w 98)
      (list :win-w win-w :body-w (min 104 (- win-w 4)) :title-w 22 :status-col 30
            :words-col 41 :target-col 49 :meta-col 63 :bar-px 160))
     (t
      (list :win-w win-w :body-w (max 72 (- win-w 4)) :title-w 18 :status-col 26
            :words-col 37 :target-col 45 :meta-col 59 :bar-px 120)))))

(defun geo-novel-organizer--fit-columns (columns layout)
  "Scale COLUMNS widths so they fit within LAYOUT's `:body-w' without wrapping."
  (let* ((body-w (plist-get layout :body-w))
         (meta-col (plist-get layout :meta-col))
         (avail (max 14 (- body-w meta-col 1)))
         (n (max 1 (length columns)))
         (gap (* 2 (max 0 (1- n))))
         (raw-sum (cl-loop for s in columns sum (or (plist-get s :width) 15))))
    (if (<= (+ raw-sum gap) avail)
        columns
      (let* ((usable (max 10 (- avail gap)))
             (scale (/ (float usable) (max 1 raw-sum))))
        (mapcar (lambda (s)
                  (let* ((w (or (plist-get s :width) 15))
                         (nw (max 8 (floor (* w scale)))))
                    (plist-put (copy-sequence s) :width nw)))
                columns)))))

;;; Core Helpers & Metadata

(defun geo-novel--writing-dir ()
  "Return the expanded base directory for writing projects."
  (file-name-as-directory
   (expand-file-name
    (or (and (boundp 'geo-writing-directory) geo-writing-directory)
        "~/writing/"))))

(defun geo-novel-root (&optional dir)
  "Return the Binder novel root directory for DIR or the current buffer, or nil."
  (let ((target (or dir buffer-file-name default-directory)))
    (when target
      (when-let* ((root (locate-dominating-file target ".binder.el")))
        (file-name-as-directory (expand-file-name root))))))

(defun geo-novel--slugify (text)
  "Return a filesystem-safe lowercase slug for TEXT."
  (let* ((down (downcase (string-trim (or text ""))))
         (clean (replace-regexp-in-string "[^a-z0-9]+" "-" down))
         (trimmed (string-trim clean "-" "-")))
    (if (string-empty-p trimmed) "novel" trimmed)))

(defun geo-novel--format-num (n)
  "Format integer N with thousands separators."
  (let* ((s (number-to-string (truncate (or n 0))))
         (neg (string-prefix-p "-" s))
         (digits (if neg (substring s 1) s))
         (rev (nreverse (string-to-list digits)))
         out)
    (while rev
      (dotimes (_ 3)
        (when rev (push (pop rev) out)))
      (when rev (push ?, out)))
    (concat (if neg "-" "") (apply #'string out))))

(defun geo-novel--fallback-word-count ()
  "Count prose words in the current buffer, skipping Org metadata and comments."
  (save-excursion
    (goto-char (point-min))
    (let ((count 0)
          (in-drawer nil))
      (while (not (eobp))
        (let ((line (buffer-substring-no-properties
                     (line-beginning-position) (line-end-position))))
          (cond
           ((string-match-p "^[ \t]*:[A-Za-z0-9_@-]+:[ \t]*$" line)
            (setq in-drawer (not (string-match-p "^[ \t]*:END:[ \t]*$" line))))
           (in-drawer nil)
           ((string-match-p "^[ \t]*#\\+" line) nil)
           ((string-match-p "^[ \t]*#\\(?: \\|$\\)" line) nil)
           ((string-match-p "^[ \t]*----+[ \t]*$" line) nil)
           (t
            (let ((pos 0))
              (while (string-match "\\b[[:alnum:]'’-]+\\b" line pos)
                (cl-incf count)
                (setq pos (match-end 0)))))))
        (forward-line 1))
      count)))

(defun geo-novel--buffer-prose-words ()
  "Return the prose word count of the current buffer."
  (if (fboundp 'geo-prose-word-count)
      (geo-prose-word-count (point-min) (point-max))
    (geo-novel--fallback-word-count)))

(defun geo-novel--normalize-status (raw)
  "Normalize RAW status string into a member of `geo-novel-statuses'."
  (let ((s (downcase (string-trim (or raw "")))))
    (if (member s geo-novel-statuses) s "draft")))

(defun geo-novel--read-org-meta (path)
  "Parse Org metadata and prose word count from PATH.
Uses any live visiting buffer so unsaved edits are reflected."
  (let* ((buf (find-buffer-visiting path))
         (parse
          (lambda ()
            (save-excursion
              (save-restriction
                (widen)
                (let ((case-fold-search t)
                      (keywords (make-hash-table :test #'equal)))
                  (goto-char (point-min))
                  (while (re-search-forward
                          "^#\\+\\([A-Za-z0-9_@-]+\\):[ \t]*\\(.*\\)$" nil t)
                    (let ((k (downcase (match-string-no-properties 1)))
                          (v (string-trim (match-string-no-properties 2))))
                      (unless (gethash k keywords)
                        (puthash k v keywords))))
                  (let* ((title (let ((tval (gethash "title" keywords)))
                                  (if (and tval (not (string-empty-p tval)))
                                      tval
                                    (file-name-base path))))
                         (status (geo-novel--normalize-status
                                  (gethash "status" keywords)))
                         (target-str (gethash "target" keywords))
                         (target (when (and target-str
                                            (string-match-p "\\`[0-9]+\\'" target-str))
                                   (string-to-number target-str)))
                         (deadline (let ((d (gethash "deadline" keywords)))
                                     (when (and d (not (string-empty-p d))) d)))
                         (cast (or (gethash "cast" keywords) ""))
                         (place (or (gethash "place" keywords) ""))
                         (setting (or (gethash "setting" keywords) ""))
                         (genre (or (gethash "genre" keywords) ""))
                         (arc (or (gethash "arc" keywords) ""))
                         (beat (or (gethash "beat" keywords) ""))
                         (mood (or (gethash "mood" keywords) ""))
                         (threads (or (gethash "threads" keywords) ""))
                         (merged-into (or (gethash "merged-into" keywords) ""))
                         (timeline (or (gethash "timeline" keywords) ""))
                         (pov (or (gethash "pov" keywords) ""))
                         (author (or (gethash "author" keywords) ""))
                         (words (geo-novel--buffer-prose-words)))
                    (list :title title
                          :status status
                          :target target
                          :deadline deadline
                          :keywords keywords
                          :cast cast
                          :place place
                          :setting setting
                          :genre genre
                          :arc arc
                          :beat beat
                          :mood mood
                          :threads threads
                          :merged-into merged-into
                          :timeline timeline
                          :pov pov
                          :author author
                          :words words))))))))
    (if (and buf (buffer-live-p buf))
        (with-current-buffer buf (funcall parse))
      (with-temp-buffer
        (when (file-readable-p path)
          (insert-file-contents path))
        (funcall parse)))))

(defun geo-novel--scaffold-chapter-header (title target)
  "Return the initial Org metadata header for a chapter with TITLE and TARGET."
  (concat
   (format "#+title: %s\n#+status: draft\n#+target: %d\n" title target)
   (mapconcat (lambda (k) (format "#+%s: \n" k))
              geo-novel-chapter-metadata-keys
              "")
   "\n"))

(defun geo-novel--set-org-keyword (path key value)
  "Set Org #+KEY: to VALUE in PATH, updating live buffer or file on disk."
  (let* ((buf (or (find-buffer-visiting path)
                  (find-file-noselect path)))
         (key-re (format "^#\\+%s:[ \t]*.*$" (regexp-quote key)))
         (line (format "#+%s: %s" key (or value ""))))
    (with-current-buffer buf
      (save-excursion
        (save-restriction
          (widen)
          (goto-char (point-min))
          (let ((case-fold-search t))
            (if (re-search-forward key-re nil t)
                (replace-match line t t)
              (goto-char (point-min))
              (while (looking-at "^#\\+[A-Za-z0-9_@-]+:")
                (forward-line 1))
              (insert line "\n")))))
      (save-buffer))))

(defun geo-novel--read-binder-items (root)
  "Read `.binder.el' in ROOT and return its ordered list of item alists."
  (let ((binder-file (expand-file-name ".binder.el" root)))
    (when (file-readable-p binder-file)
      (with-temp-buffer
        (insert-file-contents binder-file)
        (goto-char (point-min))
        (let ((data (ignore-errors (read (current-buffer)))))
          (if (and (listp data) (assq 'structure data))
              (cdr (assq 'structure data))
            (when (listp data) data)))))))

(defun geo-novel--write-binder-items (root items)
  "Write ITEMS as a valid Binder v3 `.binder.el' in ROOT."
  (let ((binder-file (expand-file-name ".binder.el" root))
        (header ";; -*- mode: lisp-data; coding: utf-8 -*-\n;; Binder-Format-Version: 3\n;; This is a Binder project file. It is meant to be human-readable, but you\n;; probably shouldn't edit it.\n\n"))
    (with-temp-file binder-file
      (insert header (pp-to-string items)))
    (when (and (boundp 'binder-project-directory)
               (stringp binder-project-directory)
               (file-equal-p binder-project-directory root))
      (setq binder--cache items))))

(defun geo-novel--project-meta (root)
  "Return project-level metadata plist for novel ROOT."
  (let* ((novel-org (expand-file-name "novel.org" root))
         (meta (when (file-readable-p novel-org)
                 (geo-novel--read-org-meta novel-org)))
         (dir-name (file-name-nondirectory (directory-file-name root))))
    (list :title (or (and meta (plist-get meta :title)) dir-name)
          :author (let ((a (and meta (plist-get meta :author))))
                    (if (and a (not (string-empty-p a)))
                        a
                      (or (and (stringp user-full-name)
                               (not (string-empty-p user-full-name))
                               user-full-name)
                          "Christian Abellor")))
          :target (or (and meta (plist-get meta :target))
                      geo-novel-default-target)
          :deadline (and meta (plist-get meta :deadline)))))

(defun geo-novel--collect-summary (root)
  "Compute and cache novel summary plist for ROOT."
  (let* ((root (file-name-as-directory (expand-file-name root)))
         (proj (geo-novel--project-meta root))
         (items (geo-novel--read-binder-items root))
         (total-words 0)
         (chapter-targets 0)
         (scene-count 0)
         (scene-words 0)
         (used-count 0)
         (chapters nil)
         (chapter-num 0))
    (dolist (item items)
      (let* ((rel (car item))
             (path (expand-file-name rel root)))
        (when (and (stringp rel)
                   (string-match-p "\\.org\\'" rel)
                   (file-regular-p path))
          (let* ((meta (geo-novel--read-org-meta path))
                 (status (plist-get meta :status))
                 (kind (cond ((member status '("scene" "used")) 'scene)
                             ((equal status "notes") 'note)
                             (t 'chapter)))
                 (counted (eq kind 'chapter))
                 (words (plist-get meta :words))
                 (target (plist-get meta :target)))
            (pcase kind
              ('chapter
               (cl-incf chapter-num)
               (cl-incf total-words words)
               (when (and target (> target 0))
                 (cl-incf chapter-targets target)))
              ('scene
               (if (equal status "used")
                   (cl-incf used-count)
                 (cl-incf scene-count)
                 (cl-incf scene-words words))))
            (push (append (list :fileid rel
                                :path path
                                :kind kind
                                :num (if counted chapter-num nil)
                                :counted counted)
                          meta)
                  chapters)))))
    (let* ((proj-target (plist-get proj :target))
           (effective-target (if (and proj-target (> proj-target 0))
                                 proj-target
                               chapter-targets))
           (summary (list :root root
                          :title (plist-get proj :title)
                          :author (plist-get proj :author)
                          :target effective-target
                          :deadline (plist-get proj :deadline)
                          :total-words total-words
                          :scene-count scene-count
                          :scene-words scene-words
                          :used-count used-count
                          :chapters (nreverse chapters))))
      (puthash root summary geo-novel--word-cache)
      summary)))

(defun geo-novel-total-words (&optional root)
  "Return the cached total counted words for novel ROOT, or nil if not in a novel."
  (when-let* ((dir (or (and root (file-name-as-directory (expand-file-name root)))
                       (geo-novel-root))))
    (let ((entry (or (gethash dir geo-novel--word-cache)
                     (geo-novel--collect-summary dir))))
      (plist-get entry :total-words))))

(defun geo-novel--invalidate-cache-on-save ()
  "Invalidate cached novel word counts when saving a file inside a novel."
  (when-let* ((root (geo-novel-root)))
    (remhash root geo-novel--word-cache)))

(add-hook 'after-save-hook #'geo-novel--invalidate-cache-on-save)

;;; Novel Project Wizard

;;;###autoload
(defun geo-novel-new (title target author)
  "Create a new novel project with TITLE, TARGET word count, and AUTHOR."
  (interactive
   (let ((default-author
           (or (and (stringp user-full-name)
                    (not (string-empty-p user-full-name))
                    user-full-name)
               "Christian Abellor")))
     (list (read-string "Novel title: ")
           (read-number "Target word count: " geo-novel-default-target)
           (read-string "Author name: " default-author))))
  (let* ((title (string-trim title))
         (_ (when (string-empty-p title)
              (user-error "Novel title cannot be empty")))
         (slug (geo-novel--slugify title))
         (root (file-name-as-directory
                (expand-file-name slug (geo-novel--writing-dir)))))
    (when (file-exists-p root)
      (user-error "Novel directory already exists: %s" root))
    (make-directory root t)
    (with-temp-file (expand-file-name "novel.org" root)
      (insert (format "#+title: %s\n#+author: %s\n#+target: %d\n#+status: notes\n#+genre: \n#+setting: \n\n* Premise\n\n* Notes\n"
                      title author target)))
    (with-temp-file (expand-file-name "01-chapter-one.org" root)
      (insert (geo-novel--scaffold-chapter-header
               "Chapter One" geo-novel-default-chapter-target)))
    (with-temp-file (expand-file-name "characters.org" root)
      (insert "#+title: Characters\n#+status: notes\n\n* Main Characters\n\n* Supporting Characters\n"))
    (with-temp-file (expand-file-name "worldbuilding.org" root)
      (insert "#+title: Worldbuilding\n#+status: notes\n\n* Setting\n\n* Rules & Lore\n"))
    (geo-novel--write-binder-items
     root
     '(("01-chapter-one.org")
       ("novel.org")
       ("characters.org")
       ("worldbuilding.org")))
    (when (fboundp 'tabspaces-switch-or-create-workspace)
      (tabspaces-switch-or-create-workspace title))
    (when (require 'binder nil t)
      (binder-cd root))
    (geo-novel-organizer root)
    (message "Created novel project %s in %s" title root)))

;;; Manuscript Organizer

(defun geo-novel--status-color (status)
  "Return hex color string for chapter STATUS."
  (let ((palette (fboundp 'modus-themes-get-color-value)))
    (pcase status
      ("sketch" (or (and (fboundp 'geo-faded-color) (geo-faded-color)) "#86868e"))
      ("draft"  (or (and palette (modus-themes-get-color-value 'blue-warmer)) "#79a8ff"))
      ("revise" (or (and palette (modus-themes-get-color-value 'yellow-warmer)) "#fec43f"))
      ("done"   (or (and palette (modus-themes-get-color-value 'green-cooler)) "#11c777"))
      ("scene"  (or (and palette (modus-themes-get-color-value 'magenta-cooler)) "#b6a0ff"))
      ("used"   (or (and (fboundp 'geo-faded-color) (geo-faded-color)) "#86868e"))
      ("notes"  (or (and (fboundp 'geo-faded-color) (geo-faded-color)) "#86868e"))
      (_        (or (and palette (modus-themes-get-color-value 'blue-warmer)) "#79a8ff")))))

(defun geo-novel--status-pill (status)
  "Return a GUI SVG pill or TTY text badge for STATUS."
  (let ((label (upcase status))
        (color (geo-novel--status-color status)))
    (if (and (display-graphic-p) (fboundp 'geo-svg-tag))
        (propertize label 'display (geo-svg-tag label color t))
      (propertize label 'face (list :foreground color :weight 'bold)))))

(defun geo-novel--target-cell (words target counted status)
  "Return formatted Target column cell for WORDS and TARGET."
  (cond
   ((not counted)
    (propertize "Not Counted" 'face 'geo-faded))
   ((or (null target) (<= target 0))
    (propertize "—" 'face 'geo-faded))
   (t
    (let* ((ratio (/ (float words) target))
           (pct (min 999 (round (* 100.0 ratio))))
           (txt (format "%s / %s"
                        (geo-novel--format-num words)
                        (geo-novel--format-num target)))
           (color (if (>= words target)
                      (geo-novel--status-color "done")
                    (geo-novel--status-color status))))
      (if (and (display-graphic-p) (fboundp 'geo-svg-progress))
          (propertize txt 'display (geo-svg-progress (format "%d%%" pct) ratio color))
        txt)))))

(defun geo-novel--deadline-pace (deadline words target)
  "Return a short deadline pace string for DEADLINE given WORDS and TARGET, or nil."
  (when (and deadline (string-match "\\([0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}\\)" deadline))
    (let* ((date-str (match-string 1 deadline))
           (due (encode-time 0 0 23
                             (string-to-number (substring date-str 8 10))
                             (string-to-number (substring date-str 5 7))
                             (string-to-number (substring date-str 0 4))))
           (days (ceiling (/ (float-time (time-subtract due (current-time))) 86400.0)))
           (rem (max 0 (- (or target 0) words))))
      (cond
       ((<= rem 0) "goal met")
       ((<= days 0) (format "%s words overdue" (geo-novel--format-num rem)))
       (t (format "%s words/day (%dd)"
                  (geo-novel--format-num (ceiling (/ (float rem) days)))
                  days))))))

(defun geo-novel-organizer--header-line ()
  "Build the 29px header-line summary for the active novel organizer."
  (if (not geo-novel-organizer--root)
      "Novel Organizer"
    (let* ((summary (or (gethash geo-novel-organizer--root geo-novel--word-cache)
                        (geo-novel--collect-summary geo-novel-organizer--root)))
           (title (plist-get summary :title))
           (words (plist-get summary :total-words))
           (target (plist-get summary :target))
           (pct (if (and target (> target 0))
                    (round (* 100.0 (/ (float words) target)))
                  0))
           (pages (ceiling (/ (float (max 0 words)) 250.0)))
           (pace (geo-novel--deadline-pace (plist-get summary :deadline) words target))
           (sep (propertize "  ·  " 'face 'shadow)))
      (replace-regexp-in-string
       "%" "%%"
       (concat
        (propertize title 'face 'bold)
        sep
        (format "%s / %s words (%d%%)"
                (geo-novel--format-num words)
                (geo-novel--format-num (or target 0))
                pct)
        sep
        (format "%d pp" pages)
        (when pace (concat sep pace)))))))

(defun geo-novel--card-face (name fallback)
  "Return face NAME when defined, else FALLBACK."
  (if (facep name) name fallback))

(defun geo-novel--codicon (name &optional face)
  "Return Nerd Font codicon NAME with FACE in GUI frames, or empty string."
  (let ((f (or face (geo-novel--card-face 'geo-card-key 'geo-faded))))
    (cond
     ((fboundp 'geo-codicon) (geo-codicon name f))
     ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
      (nerd-icons-codicon name :face f))
     (t ""))))

(defun geo-novel--progress-bar (ratio width color)
  "Return a WIDTH x 6px SVG progress bar for RATIO in COLOR, or ASCII in TTY."
  (let* ((r (max 0.0 (min 1.0 (float ratio))))
         (row-face (geo-novel--card-face 'geo-card-row 'default)))
    (if (fboundp 'geo-prose--svg-bar)
        (geo-prose--svg-bar (list (cons r color)) width 6)
      (if (display-graphic-p)
          (progn
            (require 'svg)
            (let* ((h 6)
                   (rx (/ h 2.0))
                   (fill-w (* width r))
                   (svg (svg-create (* width 2) (* h 2)
                                    :viewBox (format "0 0 %d %d" width h))))
              (svg-rectangle svg 0 0 width h :fill "#1e2338" :rx rx)
              (when (>= fill-w 1.0)
                (svg-rectangle svg 0 0 (max h fill-w) h :fill color :rx rx))
              (propertize " " 'display (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)
                          'face row-face)))
        (let* ((n (max 1 (/ width 10)))
               (filled (round (* n r))))
          (propertize (concat "[" (make-string filled ?#)
                              (make-string (max 0 (- n filled)) ?-) "]")
                      'face row-face))))))

(defun geo-novel--card-header (icon title)
  "Return a fused Obsidian card header bar with ICON and TITLE."
  (let* ((hdr-face (geo-novel--card-face 'geo-card-header 'geo-faded))
         (icon-str (geo-novel--codicon icon hdr-face)))
    (concat
     (propertize "  " 'face hdr-face)
     icon-str
     (unless (string-empty-p icon-str)
       (propertize "  " 'face hdr-face))
     (propertize title 'face hdr-face)
     "\n")))

(defun geo-novel--card-row (icon key val &optional col)
  "Return a full-width Obsidian card row with ICON, KEY, and VAL aligned at COL."
  (let* ((row-face (geo-novel--card-face 'geo-card-row 'default))
         (key-face (geo-novel--card-face 'geo-card-key 'geo-faded))
         (val-face (geo-novel--card-face 'geo-card-val 'default))
         (align-col (or col 18))
         (icon-str (geo-novel--codicon icon key-face)))
    (concat
     (propertize "  " 'face row-face)
     icon-str
     (unless (string-empty-p icon-str)
       (propertize "  " 'face row-face))
     (propertize key 'face key-face)
     (propertize " " 'display `(space :align-to ,align-col) 'face row-face)
     (if (stringp val)
         (if (get-text-property 0 'face val)
             val
           (propertize val 'face val-face))
       "")
     "\n")))

(defun geo-novel-organizer--insert-col-headers (columns sub-face &optional start-col)
  "Insert dynamic column headers for COLUMNS using SUB-FACE starting at START-COL."
  (let ((col (or start-col 63)))
    (dolist (spec columns)
      (let* ((width (or (plist-get spec :width) 15))
             (label (or (plist-get spec :label)
                        (upcase (plist-get spec :key)))))
        (insert (propertize " " 'display `(space :align-to ,col) 'face sub-face)
                (propertize (truncate-string-to-width label width nil nil "…")
                            'face sub-face))
        (setq col (+ col width 2))))))

(defun geo-novel-organizer--insert-meta-cols (keywords columns row-face meta-face &optional start-col)
  "Insert dynamic metadata cells from KEYWORDS for COLUMNS starting at START-COL."
  (let ((col (or start-col 63)))
    (dolist (spec columns)
      (let* ((key (downcase (plist-get spec :key)))
             (width (or (plist-get spec :width) 15))
             (raw (or (and (hash-table-p keywords) (gethash key keywords)) ""))
             (val (if (string-empty-p raw)
                      "—"
                    (truncate-string-to-width raw width nil nil "…"))))
        (insert (propertize " " 'display `(space :align-to ,col) 'face row-face)
                (propertize val 'face meta-face))
        (setq col (+ col width 2))))))

(defun geo-novel-organizer--insert-chapter-row (ch &optional layout)
  "Insert a full-width counted chapter card row for CH using LAYOUT."
  (let* ((layout (or layout (geo-novel-organizer--layout)))
         (title-w (plist-get layout :title-w))
         (status-col (plist-get layout :status-col))
         (words-col (plist-get layout :words-col))
         (target-col (plist-get layout :target-col))
         (meta-col (plist-get layout :meta-col))
         (cols (geo-novel-organizer--fit-columns geo-novel-organizer-columns layout))
         (fileid (plist-get ch :fileid))
         (num (plist-get ch :num))
         (title (truncate-string-to-width (or (plist-get ch :title) "") title-w nil nil "…"))
         (status (plist-get ch :status))
         (words (plist-get ch :words))
         (target (plist-get ch :target))
         (keywords (plist-get ch :keywords))
         (row-face (geo-novel--card-face 'geo-card-row 'default))
         (title-face (geo-novel--card-face 'geo-card-title 'default))
         (val-face (geo-novel--card-face 'geo-card-val 'default))
         (meta-face (geo-novel--card-face 'geo-card-meta 'geo-faded))
         (beg (point)))
    (insert
     (propertize (format "  %2d" num) 'face meta-face)
     (propertize " " 'display '(space :align-to 6) 'face row-face)
     (propertize title 'face title-face)
     (propertize " " 'display `(space :align-to ,status-col) 'face row-face)
     (geo-novel--status-pill status)
     (propertize " " 'display `(space :align-to ,words-col) 'face row-face)
     (propertize (format "%6s" (geo-novel--format-num words)) 'face val-face)
     (propertize " " 'display `(space :align-to ,target-col) 'face row-face)
     (geo-novel--target-cell words target t status))
    (geo-novel-organizer--insert-meta-cols keywords cols row-face meta-face meta-col)
    (put-text-property beg (point) 'geo-novel-fileid fileid)
    (insert "\n")))

(defun geo-novel-organizer--insert-scene-row (ch &optional layout)
  "Insert a Scene Bank row for loose or stitched scene CH using LAYOUT."
  (let* ((layout (or layout (geo-novel-organizer--layout)))
         (title-w (plist-get layout :title-w))
         (status-col (plist-get layout :status-col))
         (words-col (plist-get layout :words-col))
         (target-col (plist-get layout :target-col))
         (meta-col (plist-get layout :meta-col))
         (cols (geo-novel-organizer--fit-columns geo-novel-scene-columns layout))
         (fileid (plist-get ch :fileid))
         (title (truncate-string-to-width (or (plist-get ch :title) "") title-w nil nil "…"))
         (status (plist-get ch :status))
         (used-p (equal status "used"))
         (words (plist-get ch :words))
         (merged-into (or (plist-get ch :merged-into) ""))
         (keywords (plist-get ch :keywords))
         (row-face (geo-novel--card-face 'geo-card-row 'default))
         (title-face (if used-p
                         (geo-novel--card-face 'geo-card-title-read 'geo-faded)
                       (geo-novel--card-face 'geo-card-title 'default)))
         (val-face (if used-p
                       (geo-novel--card-face 'geo-card-meta 'geo-faded)
                     (geo-novel--card-face 'geo-card-val 'default)))
         (meta-face (geo-novel--card-face 'geo-card-meta 'geo-faded))
         (state-str (if used-p
                        (if (string-empty-p merged-into)
                            "Merged"
                          (concat "→ " (truncate-string-to-width
                                        (file-name-base merged-into) 10 nil nil "…")))
                      "Banked"))
         (beg (point)))
    (insert
     (propertize "  " 'face row-face)
     (geo-novel--codicon (if used-p "nf-cod-git_merge" "nf-cod-sparkle") meta-face)
     (propertize " " 'display '(space :align-to 6) 'face row-face)
     (propertize title 'face title-face)
     (propertize " " 'display `(space :align-to ,status-col) 'face row-face)
     (geo-novel--status-pill status)
     (propertize " " 'display `(space :align-to ,words-col) 'face row-face)
     (propertize (format "%6s" (geo-novel--format-num words)) 'face val-face)
     (propertize " " 'display `(space :align-to ,target-col) 'face row-face)
     (propertize state-str 'face meta-face))
    (geo-novel-organizer--insert-meta-cols keywords cols row-face meta-face meta-col)
    (put-text-property beg (point) 'geo-novel-fileid fileid)
    (insert "\n")))

(defun geo-novel-organizer--insert-note-row (ch &optional layout)
  "Insert a full-width notes/research card row for CH using LAYOUT."
  (let* ((layout (or layout (geo-novel-organizer--layout)))
         (title-w (plist-get layout :title-w))
         (status-col (plist-get layout :status-col))
         (words-col (plist-get layout :words-col))
         (target-col (plist-get layout :target-col))
         (fileid (plist-get ch :fileid))
         (title (truncate-string-to-width (or (plist-get ch :title) "") title-w nil nil "…"))
         (words (plist-get ch :words))
         (row-face (geo-novel--card-face 'geo-card-row 'default))
         (read-face (geo-novel--card-face 'geo-card-title-read 'geo-faded))
         (meta-face (geo-novel--card-face 'geo-card-meta 'geo-faded))
         (beg (point)))
    (insert
     (propertize "  " 'face row-face)
     (geo-novel--codicon "nf-cod-file_text" meta-face)
     (propertize " " 'display '(space :align-to 6) 'face row-face)
     (propertize title 'face read-face)
     (propertize " " 'display `(space :align-to ,status-col) 'face row-face)
     (geo-novel--status-pill "notes")
     (propertize " " 'display `(space :align-to ,words-col) 'face row-face)
     (propertize (format "%6s" (geo-novel--format-num words)) 'face meta-face)
     (propertize " " 'display `(space :align-to ,target-col) 'face row-face)
     (propertize "Not Counted" 'face meta-face))
    (put-text-property beg (point) 'geo-novel-fileid fileid)
    (insert "\n")))

(defun geo-novel-organizer--goto-fileid (&optional fileid)
  "Move point to the row for FILEID, or the first interactive row."
  (goto-char (point-min))
  (let ((found nil))
    (when fileid
      (while (and (not found) (not (eobp)))
        (if (equal (get-text-property (point) 'geo-novel-fileid) fileid)
            (setq found t)
          (forward-line 1))))
    (unless found
      (goto-char (point-min))
      (while (and (not (eobp))
                  (not (get-text-property (point) 'geo-novel-fileid)))
        (forward-line 1)))))

(defun geo-novel-organizer--render ()
  "Render the Obsidian-style manuscript organizer in the current buffer."
  (let* ((inhibit-read-only t)
         (layout (geo-novel-organizer--layout))
         (body-w (plist-get layout :body-w))
         (status-col (plist-get layout :status-col))
         (words-col (plist-get layout :words-col))
         (target-col (plist-get layout :target-col))
         (meta-col (plist-get layout :meta-col))
         (bar-px (plist-get layout :bar-px))
         (ch-cols (geo-novel-organizer--fit-columns geo-novel-organizer-columns layout))
         (sc-cols (geo-novel-organizer--fit-columns geo-novel-scene-columns layout))
         (summary (geo-novel--collect-summary geo-novel-organizer--root))
         (title (plist-get summary :title))
         (author (plist-get summary :author))
         (words (plist-get summary :total-words))
         (target (or (plist-get summary :target) 0))
         (deadline (plist-get summary :deadline))
         (chapters (plist-get summary :chapters))
         (scene-count (or (plist-get summary :scene-count) 0))
         (scene-words (or (plist-get summary :scene-words) 0))
         (counted (cl-remove-if-not (lambda (c) (eq (plist-get c :kind) 'chapter)) chapters))
         (scenes (cl-remove-if-not (lambda (c) (eq (plist-get c :kind) 'scene)) chapters))
         (active-scenes (cl-remove-if (lambda (c) (equal (plist-get c :status) "used")) scenes))
         (used-scenes (cl-remove-if-not (lambda (c) (equal (plist-get c :status) "used")) scenes))
         (notes (cl-remove-if-not (lambda (c) (eq (plist-get c :kind) 'note)) chapters))
         (pct (if (> target 0) (round (* 100.0 (/ (float words) target))) 0))
         (ratio (if (> target 0) (/ (float words) target) 0.0))
         (pages (ceiling (/ (float (max 0 words)) 250.0)))
         (pace (geo-novel--deadline-pace deadline words target))
         (hdr-face (geo-novel--card-face 'geo-card-header 'geo-faded))
         (sub-face (if (facep 'geo-card-sub-header) 'geo-card-sub-header hdr-face))
         (val-face (geo-novel--card-face 'geo-card-val 'default))
         (bar-color (if (and (> target 0) (>= words target))
                        (geo-novel--status-color "done")
                      (geo-novel--status-color "draft"))))
    (setq geo-novel-organizer--last-width (plist-get layout :win-w))
    (erase-buffer)
    ;; 1. Title block
    (insert "\n")
    (insert (propertize title 'face '(:weight bold :height 1.38)) "\n")
    (insert (propertize (format "by %s" author) 'face 'geo-faded) "\n\n")
    ;; 2. Manuscript Summary Card
    (insert (geo-novel--card-header "nf-cod-book" "MANUSCRIPT"))
    (insert (geo-novel--card-row
             "nf-cod-milestone" "progress"
             (concat
              (geo-novel--progress-bar ratio bar-px bar-color)
              (propertize (format "  %s / %s words (%d%%)"
                                  (geo-novel--format-num words)
                                  (geo-novel--format-num target)
                                  pct)
                          'face val-face))
             18))
    (insert (geo-novel--card-row
             "nf-cod-list_unordered" "structure"
             (if (> scene-count 0)
                 (format "%d chapters  ·  %d scenes banked (%s words)  ·  %s est. pages"
                         (length counted)
                         scene-count
                         (geo-novel--format-num scene-words)
                         (geo-novel--format-num pages))
               (format "%d chapters  ·  %s est. pages"
                       (length counted)
                       (geo-novel--format-num pages)))
             18))
    (when deadline
      (insert (geo-novel--card-row
               "nf-cod-calendar" "deadline"
               (if pace (format "%s  ·  %s" deadline pace) deadline)
               18)))
    (insert "\n")
    ;; 3. Chapters Card
    (insert (geo-novel--card-header "nf-cod-list_selection" "CHAPTERS"))
    (insert
     (propertize "   #" 'face sub-face)
     (propertize " " 'display '(space :align-to 6) 'face sub-face)
     (propertize "CHAPTER" 'face sub-face)
     (propertize " " 'display `(space :align-to ,status-col) 'face sub-face)
     (propertize "STATUS" 'face sub-face)
     (propertize " " 'display `(space :align-to ,words-col) 'face sub-face)
     (propertize " WORDS" 'face sub-face)
     (propertize " " 'display `(space :align-to ,target-col) 'face sub-face)
     (propertize "TARGET" 'face sub-face))
    (geo-novel-organizer--insert-col-headers ch-cols sub-face meta-col)
    (insert "\n")
    (if counted
        (dolist (ch counted)
          (geo-novel-organizer--insert-chapter-row ch layout))
      (insert (geo-novel--card-row "nf-cod-file_text" "empty" "No counted chapters yet (press n to add)" 18)))
    ;; 4. Scene Bank Card
    (when scenes
      (insert "\n")
      (insert (geo-novel--card-header "nf-cod-sparkle" "SCENE BANK"))
      (insert
       (propertize "  " 'face sub-face)
       (propertize " " 'display '(space :align-to 6) 'face sub-face)
       (propertize "SCENE" 'face sub-face)
       (propertize " " 'display `(space :align-to ,status-col) 'face sub-face)
       (propertize "STATUS" 'face sub-face)
       (propertize " " 'display `(space :align-to ,words-col) 'face sub-face)
       (propertize " WORDS" 'face sub-face)
       (propertize " " 'display `(space :align-to ,target-col) 'face sub-face)
       (propertize "STATE" 'face sub-face))
      (geo-novel-organizer--insert-col-headers sc-cols sub-face meta-col)
      (insert "\n")
      (dolist (sc active-scenes)
        (geo-novel-organizer--insert-scene-row sc layout))
      (dolist (sc used-scenes)
        (geo-novel-organizer--insert-scene-row sc layout)))
    ;; 5. Notes & Research Card
    (when notes
      (insert "\n")
      (insert (geo-novel--card-header "nf-cod-bookmark" "NOTES & RESEARCH"))
      (dolist (ch notes)
        (geo-novel-organizer--insert-note-row ch layout)))
    ;; 6. Quiet bottom hint bar
    (insert "\n"
            (propertize "  RET open · s status · t target · m studio · S new scene · F frankenstein · n new ch · M-j/k move · e compile · r report"
                        'face '(:inherit geo-faded :height 0.85))
            "\n")
    (setq-local olivetti-body-width body-w)
    (when (and (bound-and-true-p olivetti-mode)
               (fboundp 'olivetti-set-environment))
      (olivetti-set-environment))))

(defun geo-novel-organizer-refresh ()
  "Refresh the manuscript organizer buffer and cached totals."
  (interactive)
  (when geo-novel-organizer--root
    (remhash geo-novel-organizer--root geo-novel--word-cache)
    (let ((id (get-text-property (point) 'geo-novel-fileid)))
      (geo-novel-organizer--render)
      (geo-novel-organizer--goto-fileid id))
    (when (fboundp 'geo-pad-header-line)
      (geo-pad-header-line))
    (force-mode-line-update)))

(defun geo-novel-organizer--current-fileid ()
  "Return the relative fileid of the chapter at point, or signal an error."
  (or (get-text-property (point) 'geo-novel-fileid)
      (user-error "No chapter on this line")))

(defun geo-novel-organizer--current-path ()
  "Return the absolute path of the chapter at point."
  (expand-file-name (geo-novel-organizer--current-fileid)
                    geo-novel-organizer--root))

(defun geo-novel-organizer-open ()
  "Open the chapter at point."
  (interactive)
  (let ((path (geo-novel-organizer--current-path)))
    (find-file path)))

(defun geo-novel-organizer-cycle-status ()
  "Cycle #+status: for the chapter at point (`sketch'->`draft'->`revise'->`done'->`notes')."
  (interactive)
  (let* ((path (geo-novel-organizer--current-path))
         (cur (plist-get (geo-novel--read-org-meta path) :status))
         (pos (or (cl-position cur geo-novel-statuses :test #'equal) 0))
         (next (nth (mod (1+ pos) (length geo-novel-statuses)) geo-novel-statuses)))
    (geo-novel--set-org-keyword path "status" next)
    (geo-novel-organizer-refresh)
    (message "%s -> %s" (file-name-nondirectory path) next)))

(defun geo-novel-organizer-set-target ()
  "Set #+target: word count for the chapter at point."
  (interactive)
  (let* ((path (geo-novel-organizer--current-path))
         (cur (or (plist-get (geo-novel--read-org-meta path) :target)
                  geo-novel-default-chapter-target))
         (new (read-number "Chapter target words: " cur)))
    (geo-novel--set-org-keyword path "target" (number-to-string new))
    (geo-novel-organizer-refresh)))

(defun geo-novel-organizer-set-metadata ()
  "Edit chapter or scene metadata fields for the item at point.
Prompts for every key in `geo-novel-chapter-metadata-keys' plus any
additional columns configured in `geo-novel-organizer-columns' or
`geo-novel-scene-columns'."
  (interactive)
  (let* ((path (geo-novel-organizer--current-path))
         (meta (geo-novel--read-org-meta path))
         (keywords (plist-get meta :keywords))
         (keys (delete-dups
                (append (mapcar #'downcase geo-novel-chapter-metadata-keys)
                        (mapcar (lambda (c) (downcase (plist-get c :key)))
                                geo-novel-organizer-columns)
                        (mapcar (lambda (c) (downcase (plist-get c :key)))
                                geo-novel-scene-columns)))))
    (dolist (key keys)
      (let* ((cur (or (and (hash-table-p keywords) (gethash key keywords)) ""))
             (val (read-string (format "%s: " (capitalize key)) cur)))
        (geo-novel--set-org-keyword path key val)))
    (geo-novel-organizer-refresh)))

(defalias 'geo-novel-organizer-set-pov-setting #'geo-novel-organizer-set-metadata)

(defun geo-novel--refresh-open-organizers (root)
  "Refresh any live `geo-novel-organizer-mode' buffer belonging to ROOT."
  (let ((norm (file-name-as-directory (expand-file-name root))))
    (dolist (buf (buffer-list))
      (with-current-buffer buf
        (when (and (derived-mode-p 'geo-novel-organizer-mode)
                   geo-novel-organizer--root
                   (file-equal-p geo-novel-organizer--root norm))
          (geo-novel-organizer-refresh))))))

(defun geo-novel--unique-scene-fileid (root title)
  "Return a unique relative `scenes/<slug>.org' fileid inside ROOT for TITLE."
  (let* ((slug (geo-novel--slugify title))
         (n 1)
         (candidate (format "scenes/%s.org" slug)))
    (while (file-exists-p (expand-file-name candidate root))
      (cl-incf n)
      (setq candidate (format "scenes/%s-%d.org" slug n)))
    candidate))

;;;###autoload
(defun geo-novel-new-scene (title arc cast)
  "Capture a loose or future scene in `scenes/' inside the active novel.
Scenes start with `#+status: scene', appear in the Scene Bank, and are
excluded from chapter numbering and compilation until Frankensteined."
  (interactive
   (list (read-string "Scene title: ")
         (read-string "Arc / placement (e.g. Act III · Ch ~100): ")
         (read-string "Cast (seen/mentioned): ")))
  (let* ((title (string-trim title))
         (_ (when (string-empty-p title) (user-error "Scene title cannot be empty")))
         (root (geo-novel--pick-root))
         (scenes-dir (expand-file-name "scenes" root))
         (fileid (geo-novel--unique-scene-fileid root title))
         (path (expand-file-name fileid root))
         (items (geo-novel--read-binder-items root)))
    (make-directory scenes-dir t)
    (with-temp-file path
      (insert (format "#+title: %s\n#+status: scene\n#+cast: %s\n#+place: \n#+arc: %s\n#+beat: \n#+mood: \n#+threads: \n\n"
                      title (string-trim cast) (string-trim arc))))
    (geo-novel--write-binder-items root (append items (list (list fileid))))
    (remhash root geo-novel--word-cache)
    (geo-novel--refresh-open-organizers root)
    (find-file path)
    (goto-char (point-max))
    (message "Captured scene %s in Scene Bank" fileid)))

(defun geo-novel--extract-prose-body (path)
  "Return trimmed prose body of Org file PATH, stripping leading headers."
  (with-temp-buffer
    (insert-file-contents path)
    (goto-char (point-min))
    (let ((case-fold-search t))
      (while (cond
              ((looking-at "^[ \t]*#\\+[A-Za-z0-9_@-]+:.*\n?")
               (delete-region (match-beginning 0) (match-end 0)) t)
              ((looking-at "^[ \t]*:PROPERTIES:[ \t]*\n")
               (let ((beg (match-beginning 0)))
                 (if (re-search-forward "^[ \t]*:END:[ \t]*\n?" nil t)
                     (delete-region beg (match-end 0))
                   (delete-region beg (line-end-position 1))))
               t)
              ((looking-at "^[ \t]*\n")
               (delete-region (match-beginning 0) (match-end 0)) t)
              (t nil))))
    (string-trim (buffer-string))))

(defun geo-novel--merge-csv (existing addition)
  "Merge comma-separated metadata strings EXISTING and ADDITION cleanly."
  (let* ((split (lambda (s)
                  (seq-filter (lambda (x) (not (string-empty-p x)))
                              (mapcar #'string-trim
                                      (split-string (or s "") "," t)))))
         (seen (make-hash-table :test #'equal))
         (out nil))
    (dolist (item (append (funcall split existing) (funcall split addition)))
      (let ((key (downcase item)))
        (unless (gethash key seen)
          (puthash key t seen)
          (push item out))))
    (string-join (nreverse out) ", ")))

(defun geo-novel--insert-chapter-into-binder (root fileid)
  "Insert counted chapter FILEID into `.binder.el' in ROOT before non-chapters."
  (let* ((items (geo-novel--read-binder-items root))
         (pos (or (cl-position-if
                   (lambda (it)
                     (let* ((p (expand-file-name (car it) root))
                            (st (and (file-regular-p p)
                                     (plist-get (geo-novel--read-org-meta p) :status))))
                       (member st '("scene" "used" "notes"))))
                   items)
                  (length items)))
         (updated (append (seq-take items pos)
                          (list (list fileid))
                          (seq-drop items pos))))
    (geo-novel--write-binder-items root updated)))

;;;###autoload
(defun geo-novel-stitch-chapter ()
  "Frankenstein one or more Scene Bank scenes into a new or existing chapter.
Joins selected scene bodies with `-----' scene breaks, merges `#+cast:',
`#+setting:', `#+arc:', and `#+beat:', saves an automatic pre-splice
snapshot when appending to an existing chapter, and marks source scenes
`#+status: used' (preserving them in the Scene Bank)."
  (interactive)
  (let* ((root (geo-novel--pick-root))
         (summary (geo-novel--collect-summary root))
         (items (plist-get summary :chapters))
         (active-scenes (cl-remove-if-not
                         (lambda (c) (equal (plist-get c :status) "scene"))
                         items))
         (_ (unless active-scenes
              (user-error "No active scenes in Scene Bank (press S or SPC W S to capture one)")))
         (scene-alist
          (mapcar (lambda (sc)
                    (let ((arc (plist-get sc :arc)))
                      (cons (format "%s  [%s | %sw] (%s)"
                                    (plist-get sc :title)
                                    (if (string-empty-p arc) "unplaced" arc)
                                    (geo-novel--format-num (plist-get sc :words))
                                    (plist-get sc :fileid))
                            sc)))
                  active-scenes))
         (cur-id (and (derived-mode-p 'geo-novel-organizer-mode)
                      (get-text-property (point) 'geo-novel-fileid)))
         (default-label (car (cl-find-if (lambda (pair)
                                           (equal (plist-get (cdr pair) :fileid) cur-id))
                                         scene-alist)))
         (picked-labels (completing-read-multiple
                         "Frankenstein scenes (comma-separated, in order): "
                         scene-alist nil t nil nil default-label))
         (picked (delete-dups
                  (delq nil (mapcar (lambda (lbl) (cdr (assoc lbl scene-alist)))
                                    picked-labels))))
         (_ (unless picked (user-error "No scenes selected")))
         (chapters (cl-remove-if-not
                    (lambda (c) (eq (plist-get c :kind) 'chapter))
                    items))
         (new-choice "+ Create new chapter")
         (chap-alist (mapcar (lambda (ch)
                               (cons (format "%02d · %s (%s)"
                                             (or (plist-get ch :num) 0)
                                             (plist-get ch :title)
                                             (plist-get ch :fileid))
                                     ch))
                             chapters))
         (target-choice (completing-read
                         "Target chapter: "
                         (cons new-choice (mapcar #'car chap-alist))
                         nil t))
         (target-fileid nil)
         (target-path nil))
    (if (equal target-choice new-choice)
        (let* ((ch-title (string-trim (read-string "New chapter title: ")))
               (_ (when (string-empty-p ch-title) (user-error "Chapter title cannot be empty")))
               (next-num (1+ (length chapters)))
               (default-name (format "%02d-%s.org" next-num (geo-novel--slugify ch-title)))
               (fid (read-string "File name: " default-name))
               (fid (if (string-match-p "\\.org\\'" fid) fid (concat fid ".org")))
               (p (expand-file-name fid root)))
          (when (file-exists-p p)
            (user-error "File already exists: %s" p))
          (with-temp-file p
            (insert (geo-novel--scaffold-chapter-header
                     ch-title geo-novel-default-chapter-target)))
          (geo-novel--insert-chapter-into-binder root fid)
          (setq target-fileid fid
                target-path p))
      (let ((ch (cdr (assoc target-choice chap-alist))))
        (setq target-fileid (plist-get ch :fileid)
              target-path (plist-get ch :path))
        (with-current-buffer (or (find-buffer-visiting target-path)
                                 (find-file-noselect target-path))
          (save-buffer)
          (geo-novel--save-snapshot (geo-novel--snapshot-context) "pre-splice"))))
    (let* ((bodies (seq-filter (lambda (b) (not (string-empty-p b)))
                               (mapcar (lambda (sc)
                                         (geo-novel--extract-prose-body
                                          (plist-get sc :path)))
                                       picked)))
           (stitched (string-join bodies "\n\n-----\n\n"))
           (existing-body (geo-novel--extract-prose-body target-path)))
      (with-current-buffer (or (find-buffer-visiting target-path)
                               (find-file-noselect target-path))
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (unless (string-empty-p stitched)
          (if (string-empty-p existing-body)
              (insert stitched "\n")
            (unless (looking-back "\n\n" (max (point-min) (- (point) 2)))
              (insert "\n"))
            (insert "-----\n\n" stitched "\n")))
        (save-buffer))
      (dolist (key '("cast" "place" "arc" "beat" "mood" "threads"))
        (let ((merged (or (plist-get (geo-novel--read-org-meta target-path)
                                     (intern (concat ":" key)))
                          "")))
          (dolist (sc picked)
            (setq merged (geo-novel--merge-csv
                          merged
                          (plist-get sc (intern (concat ":" key))))))
          (unless (string-empty-p merged)
            (geo-novel--set-org-keyword target-path key merged))))
      (dolist (sc picked)
        (let ((sc-path (plist-get sc :path)))
          (geo-novel--set-org-keyword sc-path "status" "used")
          (geo-novel--set-org-keyword sc-path "merged-into" target-fileid)))
      (remhash root geo-novel--word-cache)
      (geo-novel--refresh-open-organizers root)
      (find-file target-path)
      (message "Frankensteined %d scene(s) into %s" (length picked) target-fileid))))

(defun geo-novel-organizer-new-chapter ()
  "Create a new chapter file and insert it into `.binder.el'."
  (interactive)
  (let* ((root geo-novel-organizer--root)
         (title (string-trim (read-string "Chapter title: ")))
         (_ (when (string-empty-p title) (user-error "Title cannot be empty")))
         (items (geo-novel--read-binder-items root))
         (cur-id (get-text-property (point) 'geo-novel-fileid))
         (next-num (1+ (cl-count-if
                        (lambda (it)
                          (let ((p (expand-file-name (car it) root)))
                            (and (file-regular-p p)
                                 (not (equal (plist-get (geo-novel--read-org-meta p) :status)
                                             "notes")))))
                        items)))
         (default-name (format "%02d-%s.org" next-num (geo-novel--slugify title)))
         (fileid (read-string "File name: " default-name))
         (fileid (if (string-match-p "\\.org\\'" fileid) fileid (concat fileid ".org")))
         (path (expand-file-name fileid root)))
    (when (file-exists-p path)
      (user-error "File already exists: %s" path))
    (with-temp-file path
      (insert (geo-novel--scaffold-chapter-header
               title geo-novel-default-chapter-target)))
    (let* ((idx (if cur-id
                    (1+ (or (cl-position cur-id items :key #'car :test #'equal)
                            (1- (length items))))
                  (length items)))
           (updated (append (seq-take items idx)
                            (list (list fileid))
                            (seq-drop items idx))))
      (geo-novel--write-binder-items root updated))
    (geo-novel-organizer-refresh)
    (geo-novel-organizer--goto-fileid fileid)))

(defun geo-novel-organizer-add-file ()
  "Add an existing file in the novel directory to `.binder.el'."
  (interactive)
  (let* ((root geo-novel-organizer--root)
         (items (geo-novel--read-binder-items root))
         (existing (mapcar #'car items))
         (chosen (read-file-name "Add file to binder: " root nil t))
         (rel (file-relative-name (expand-file-name chosen) root)))
    (when (member rel existing)
      (user-error "%s is already in .binder.el" rel))
    (geo-novel--write-binder-items root (append items (list (list rel))))
    (geo-novel-organizer-refresh)))

(defun geo-novel-organizer--shift (delta)
  "Move the chapter at point by DELTA positions in `.binder.el'."
  (let* ((root geo-novel-organizer--root)
         (fileid (geo-novel-organizer--current-fileid))
         (items (geo-novel--read-binder-items root))
         (pos (cl-position fileid items :key #'car :test #'equal))
         (target (and pos (+ pos delta))))
    (when (and target (<= 0 target) (< target (length items)))
      (let* ((item (nth pos items))
             (without (append (seq-take items pos) (seq-drop items (1+ pos))))
             (reordered (append (seq-take without target)
                                (list item)
                                (seq-drop without target))))
        (geo-novel--write-binder-items root reordered)
        (geo-novel-organizer-refresh)))))

(defun geo-novel-organizer-move-down ()
  "Move the chapter at point down one slot in `.binder.el'."
  (interactive)
  (geo-novel-organizer--shift 1))

(defun geo-novel-organizer-move-up ()
  "Move the chapter at point up one slot in `.binder.el'."
  (interactive)
  (geo-novel-organizer--shift -1))

(defun geo-novel--collect-field-values (root key)
  "Return sorted distinct values for `#+KEY:' across novel ROOT.
For `cast', also includes `* ' / `** ' headings from `characters.org'."
  (let ((root (file-name-as-directory (expand-file-name root)))
        (seen (make-hash-table :test #'equal))
        (out nil))
    (cl-flet ((add-val (raw)
                (dolist (part (if (member (downcase key) '("cast" "threads"))
                                  (split-string (or raw "") "," t "[ \t]+")
                                (list (string-trim (or raw "")))))
                  (let ((clean (string-trim part)))
                    (when (and (not (string-empty-p clean))
                               (not (gethash (downcase clean) seen)))
                      (puthash (downcase clean) t seen)
                      (push clean out))))))
      (dolist (item (geo-novel--read-binder-items root))
        (let* ((rel (car item))
               (path (and (stringp rel) (expand-file-name rel root))))
          (when (and path (string-match-p "\\.org\\'" rel) (file-regular-p path))
            (let* ((meta (geo-novel--read-org-meta path))
                   (kw (plist-get meta :keywords))
                   (v (and (hash-table-p kw) (gethash (downcase key) kw))))
              (when v (add-val v))))))
      (when (equal (downcase key) "cast")
        (let ((char-file (expand-file-name "characters.org" root)))
          (when (file-readable-p char-file)
            (with-temp-buffer
              (insert-file-contents char-file)
              (goto-char (point-min))
              (while (re-search-forward "^\\*\\{1,2\\}[ \t]+\\(.*\\)$" nil t)
                (let ((h (string-trim (match-string-no-properties 1))))
                  (unless (member (downcase h)
                                  '("main characters" "supporting characters" "characters"))
                    (add-val h))))))))
      (sort out #'string-lessp))))

(defun geo-novel--meta-target-path ()
  "Return the chapter/scene path targeted by `geo-novel-meta-dispatch'."
  (cond
   ((derived-mode-p 'geo-novel-organizer-mode)
    (geo-novel-organizer--current-path))
   ((and buffer-file-name (geo-novel-root))
    buffer-file-name)
   (t (user-error "Not inside a novel chapter, scene, or Organizer"))))

(defun geo-novel--meta-preview (path key &optional empty)
  "Return formatted preview of `#+KEY:' in PATH for Transient."
  (let* ((meta (and path (geo-novel--read-org-meta path)))
         (kw (and meta (plist-get meta :keywords)))
         (v (or (and (hash-table-p kw) (gethash (downcase key) kw)) "")))
    (if (string-empty-p v)
        (propertize (or empty "—") 'face 'shadow)
      (propertize (truncate-string-to-width v 24 nil nil "…")
                  'face 'font-lock-keyword-face))))

(defun geo-novel--meta-edit (key)
  "Edit metadata KEY for the active novel chapter/scene from buffer or Organizer."
  (let* ((path (geo-novel--meta-target-path))
         (buf (or (find-buffer-visiting path) (find-file-noselect path))))
    (if (fboundp 'geo-org-edit-property)
        (geo-org-edit-property key buf)
      (let* ((meta (geo-novel--read-org-meta path))
             (kw (plist-get meta :keywords))
             (cur (or (and (hash-table-p kw) (gethash (downcase key) kw)) ""))
             (val (read-string (format "%s: " (capitalize key)) cur)))
        (geo-novel--set-org-keyword path key val)))
    (when-let* ((root (geo-novel-root path)))
      (remhash root geo-novel--word-cache)
      (geo-novel--refresh-open-organizers root))))

;;;###autoload
(defun geo-novel-meta-dispatch ()
  "Open the Writing Studio transient hub for metadata, revision, and scenes."
  (interactive)
  (require 'transient)
  (let ((path (geo-novel--meta-target-path)))
    (setq geo-novel--transient-path path)
    (geo-novel--meta-transient)))

(defvar geo-novel--transient-path nil
  "Active file path for `geo-novel--meta-transient'.")

(transient-define-prefix geo-novel--meta-transient ()
  "Writing Studio: streamlined metadata, revision, and scene stitching."
  [:description
   (lambda ()
     (let* ((p geo-novel--transient-path)
            (title (or (and p (plist-get (geo-novel--read-org-meta p) :title)) "Novel")))
       (concat (propertize "Writing Studio" 'face 'transient-heading)
               "  ·  "
               (propertize title 'face 'bold))))
   ["Metadata"
    ("s" (lambda () (format "status     %s" (geo-novel--meta-preview geo-novel--transient-path "status")))
     (lambda () (interactive) (geo-novel--meta-edit "status")) :transient t)
    ("c" (lambda () (format "cast       %s" (geo-novel--meta-preview geo-novel--transient-path "cast")))
     (lambda () (interactive) (geo-novel--meta-edit "cast")) :transient t)
    ("p" (lambda () (format "place      %s" (geo-novel--meta-preview geo-novel--transient-path "place")))
     (lambda () (interactive) (geo-novel--meta-edit "place")) :transient t)
    ("a" (lambda () (format "arc        %s" (geo-novel--meta-preview geo-novel--transient-path "arc")))
     (lambda () (interactive) (geo-novel--meta-edit "arc")) :transient t)
    ("b" (lambda () (format "beat       %s" (geo-novel--meta-preview geo-novel--transient-path "beat")))
     (lambda () (interactive) (geo-novel--meta-edit "beat")) :transient t)
    ("m" (lambda () (format "mood       %s" (geo-novel--meta-preview geo-novel--transient-path "mood")))
     (lambda () (interactive) (geo-novel--meta-edit "mood")) :transient t)
    ("l" (lambda () (format "threads    %s" (geo-novel--meta-preview geo-novel--transient-path "threads")))
     (lambda () (interactive) (geo-novel--meta-edit "threads")) :transient t)
    ("t" (lambda () (format "target     %s" (geo-novel--meta-preview geo-novel--transient-path "target")))
     (lambda () (interactive) (geo-novel--meta-edit "target")) :transient t)
    ("T" (lambda () (format "tags       %s" (geo-novel--meta-preview geo-novel--transient-path "filetags")))
     (lambda () (interactive) (geo-novel--meta-edit "filetags")) :transient t)
    ("d" (lambda () (format "deadline   %s" (geo-novel--meta-preview geo-novel--transient-path "deadline")))
     (lambda () (interactive) (geo-novel--meta-edit "deadline")) :transient t)]
   ["Edit & Revision"
    ("x" "prose checks (offline)" geo-prose-check-mode)
    ("k" "harper lint" geo-prose-lint-mode)
    ("F" "serif book font" geo-serif-prose-mode)
    ("w" "zen writing mode" geo-writing-mode)
    ("h" "hemingway lock" geo-hemingway-mode)
    ("S" "save snapshot" geo-novel-snapshot)
    ("D" "diff snapshot" geo-novel-snapshot-diff)]
   ["Scenes & Manuscript"
    ("N" "new loose scene" geo-novel-new-scene)
    ("f" "frankenstein scenes" geo-novel-stitch-chapter)
    ("o" "organizer" geo-novel-organizer)
    ("r" "writing report" (lambda () (interactive) (geo-writing-report t)))
    ("H" "writing history" geo-writing-history)
    ("e" "compile / export" geo-novel-compile)]])

(defvar geo-novel-organizer-mode-map
  (let ((map (make-sparse-keymap)))
    ;; Leave `j' and `k' unbound for Meow Motion navigation.
    (keymap-set map "RET" #'geo-novel-organizer-open)
    (keymap-set map "s"   #'geo-novel-organizer-cycle-status)
    (keymap-set map "t"   #'geo-novel-organizer-set-target)
    (keymap-set map "m"   #'geo-novel-meta-dispatch)
    (keymap-set map "S"   #'geo-novel-new-scene)
    (keymap-set map "F"   #'geo-novel-stitch-chapter)
    (keymap-set map "n"   #'geo-novel-organizer-new-chapter)
    (keymap-set map "a"   #'geo-novel-organizer-add-file)
    (keymap-set map "M-j" #'geo-novel-organizer-move-down)
    (keymap-set map "M-k" #'geo-novel-organizer-move-up)
    (keymap-set map "e"   #'geo-novel-compile)
    (keymap-set map "r"   (lambda () (interactive)
                            (if (fboundp 'geo-writing-report)
                                (geo-writing-report t)
                              (user-error "geo-writing-report is not available"))))
    (keymap-set map "h"   (lambda () (interactive)
                            (if (fboundp 'geo-writing-history)
                                (geo-writing-history)
                              (user-error "geo-writing-history is not available"))))
    (keymap-set map "g"   #'geo-novel-organizer-refresh)
    (keymap-set map "q"   #'quit-window)
    map)
  "Keymap for `geo-novel-organizer-mode'.")

(defun geo-novel-organizer--on-window-size-change (frame)
  "Reflow `geo-novel-organizer' columns when split or maximized."
  (unless geo-novel-organizer--reflowing
    (let ((geo-novel-organizer--reflowing t))
      (when (and (derived-mode-p 'geo-novel-organizer-mode)
                 geo-novel-organizer--root)
        (let* ((win (get-buffer-window (current-buffer) frame))
               (win-w (and (window-live-p win) (window-total-width win))))
          (when (and win-w (not (eql win-w geo-novel-organizer--last-width)))
            (geo-novel-organizer-refresh)))))))

(define-derived-mode geo-novel-organizer-mode special-mode "Novel"
  "Major mode for organizing chapters in a Binder novel project."
  (setq-local line-spacing 0.24)
  (hl-line-mode 1)
  (when (fboundp 'meow-motion-mode)
    (meow-motion-mode 1))
  (when (fboundp 'olivetti-mode)
    (setq-local olivetti-body-width (plist-get (geo-novel-organizer--layout) :body-w))
    (olivetti-mode 1))
  (add-hook 'window-size-change-functions #'geo-novel-organizer--on-window-size-change nil t)
  (setq-local header-line-format '(:eval (geo-novel-organizer--header-line)))
  (when (fboundp 'geo-pad-header-line)
    (geo-pad-header-line)))

(defun geo-novel--pick-root ()
  "Return the active novel root, or prompt from projects under `geo-writing-directory'."
  (or (geo-novel-root)
      (and (boundp 'binder-project-directory)
           (stringp binder-project-directory)
           (file-exists-p (expand-file-name ".binder.el" binder-project-directory))
           (file-name-as-directory (expand-file-name binder-project-directory)))
      (let* ((base (geo-novel--writing-dir))
             (novels (when (file-directory-p base)
                       (cl-remove-if-not
                        (lambda (d)
                          (and (file-directory-p d)
                               (file-exists-p (expand-file-name ".binder.el" d))))
                        (directory-files base t "^[^.]")))))
        (unless novels
          (user-error "No novel projects found in %s (run M-x geo-novel-new)" base))
        (let* ((alist (mapcar (lambda (d)
                                (cons (file-name-nondirectory (directory-file-name d))
                                      (file-name-as-directory d)))
                              novels))
               (choice (completing-read "Select novel: " alist nil t)))
          (cdr (assoc choice alist))))))

;;;###autoload
(defun geo-novel-organizer (&optional root)
  "Open the manuscript organizer for novel ROOT (or active/selected novel)."
  (interactive)
  (let* ((root (file-name-as-directory
                (expand-file-name (or root (geo-novel--pick-root)))))
         (proj (geo-novel--project-meta root))
         (buf (get-buffer-create (format "*Novel: %s*" (plist-get proj :title)))))
    (when (require 'binder nil t)
      (binder-cd root))
    (with-current-buffer buf
      (geo-novel-organizer-mode)
      (setq geo-novel-organizer--root root
            default-directory root)
      (geo-novel-organizer-refresh))
    (pop-to-buffer-same-window buf)))

;;; Chapter Snapshots

(defun geo-novel--snapshot-context ()
  "Return plist (:root ROOT :path PATH :base BASE) for the active chapter."
  (let* ((root (or geo-novel-organizer--root (geo-novel-root)))
         (path (cond
                ((derived-mode-p 'geo-novel-organizer-mode)
                 (geo-novel-organizer--current-path))
                (buffer-file-name buffer-file-name)
                (t (user-error "Not in a chapter buffer or novel organizer")))))
    (unless root
      (user-error "Not inside a novel project"))
    (list :root root :path path :base (file-name-base path))))

(defun geo-novel--snapshot-dir (ctx)
  "Return the snapshot directory for context CTX."
  (expand-file-name (concat ".snapshots/" (plist-get ctx :base) "/")
                    (plist-get ctx :root)))

(defun geo-novel--save-snapshot (ctx label)
  "Write a snapshot of CTX's chapter with LABEL and return its path."
  (let* ((path (plist-get ctx :path))
         (dir (geo-novel--snapshot-dir ctx))
         (stamp (format-time-string "%Y%m%d-%H%M%S"))
         (slug (geo-novel--slugify (if (string-empty-p (string-trim (or label "")))
                                       "snapshot"
                                     label)))
         (dest (expand-file-name (format "%s-%s.org" stamp slug) dir))
         (buf (find-buffer-visiting path)))
    (make-directory dir t)
    (if (and buf (buffer-live-p buf))
        (with-current-buffer buf
          (let ((content (save-restriction (widen) (buffer-string))))
            (with-temp-file dest (insert content))))
      (copy-file path dest t))
    dest))

(defun geo-novel--choose-snapshot (ctx prompt)
  "Prompt for an existing snapshot in CTX using PROMPT and return its path."
  (let* ((dir (geo-novel--snapshot-dir ctx))
         (files (when (file-directory-p dir)
                  (sort (directory-files dir t "\\.org\\'")
                        (lambda (a b) (string> (file-name-nondirectory a)
                                               (file-name-nondirectory b)))))))
    (unless files
      (user-error "No snapshots found for %s" (plist-get ctx :base)))
    (let* ((alist (mapcar (lambda (f) (cons (file-name-nondirectory f) f)) files))
           (choice (completing-read prompt alist nil t)))
      (cdr (assoc choice alist)))))

;;;###autoload
(defun geo-novel-snapshot (label)
  "Save a timestamped snapshot of the current chapter with LABEL."
  (interactive (list (read-string "Snapshot label: " "snapshot")))
  (let* ((ctx (geo-novel--snapshot-context))
         (dest (geo-novel--save-snapshot ctx label)))
    (message "Saved snapshot: %s" (file-relative-name dest (plist-get ctx :root)))))

;;;###autoload
(defun geo-novel-snapshot-diff ()
  "Diff a chosen snapshot against the live chapter using `ediff-files'."
  (interactive)
  (let* ((ctx (geo-novel--snapshot-context))
         (snap (geo-novel--choose-snapshot ctx "Diff snapshot: ")))
    (ediff-files snap (plist-get ctx :path))))

;;;###autoload
(defun geo-novel-snapshot-restore ()
  "Auto-snapshot the live chapter as `pre-restore', then restore a snapshot."
  (interactive)
  (let* ((ctx (geo-novel--snapshot-context))
         (snap (geo-novel--choose-snapshot ctx "Restore snapshot: "))
         (live (plist-get ctx :path)))
    (geo-novel--save-snapshot ctx "pre-restore")
    (copy-file snap live t)
    (when-let* ((buf (find-buffer-visiting live)))
      (with-current-buffer buf
        (revert-buffer t t t)))
    (message "Restored %s (pre-restore snapshot saved)"
             (file-name-nondirectory snap))))

;;; Submission-Standard Manuscript Compiler

(defun geo-novel--typst-escape (text)
  "Escape Typst markup metacharacters in plain prose TEXT."
  (let ((out text))
    (setq out (replace-regexp-in-string "\\\\" "\\\\\\\\" out))
    (setq out (replace-regexp-in-string "\\([#$@<>\\[\\]*_`~]\\)" "\\\\\\1" out))
    out))

(defun geo-novel--org-inline-to-typst (line)
  "Convert inline Org *bold*, /italic/, and =code= in LINE to Typst markup."
  (let ((pos 0)
        (parts nil)
        (re "\\(?:^\\|[ \t(\"'“]\\)\\([*/=~]\\)\\([^ \t\n][^`\n]*?[^ \t\n]\\|[^ \t\n]\\)\\1\\(?:$\\|[ \t.,;:!?)\"'”]\\)"))
    (while (string-match re line pos)
      (let* ((m-beg (match-beginning 1))
             (m-end (1+ (match-end 2)))
             (delim (match-string 1 line))
             (inner (match-string 2 line)))
        (push (geo-novel--typst-escape (substring line pos m-beg)) parts)
        (push (pcase delim
                ("*" (format "#strong[%s]" (geo-novel--typst-escape inner)))
                ("/" (format "#emph[%s]" (geo-novel--typst-escape inner)))
                ((or "=" "~") (format "`%s`" (replace-regexp-in-string "`" "\\\\`" inner))))
              parts)
        (setq pos m-end)))
    (push (geo-novel--typst-escape (substring line pos)) parts)
    (apply #'concat (nreverse parts))))

(defun geo-novel--org-to-typst (org-text)
  "Convert Org chapter prose ORG-TEXT to Typst body markup.
Strips Org keywords, drawers, and comments; converts headings, *bold*,
/italic/, #+begin_quote (with optional `-- Author`), and `-----` breaks."
  (let ((lines (split-string org-text "\n"))
        (out nil)
        (in-drawer nil)
        (in-quote nil)
        (quote-lines nil))
    (dolist (line lines)
      (cond
       ;; Drawers (:PROPERTIES: ... :END:)
       ((and (not in-quote) (string-match-p "^[ \t]*:[A-Za-z0-9_@-]+:[ \t]*$" line))
        (setq in-drawer (not (string-match-p "^[ \t]*:END:[ \t]*$" line))))
       (in-drawer nil)
       ;; Quote blocks
       ((string-match-p "^[ \t]*#\\+begin_quote\\b" (downcase line))
        (setq in-quote t quote-lines nil))
       ((and in-quote (string-match-p "^[ \t]*#\\+end_quote\\b" (downcase line)))
        (setq in-quote nil)
        (let* ((qlines (nreverse quote-lines))
               (last-line (car (last qlines)))
               (attrib (when (and last-line
                                  (string-match "^[ \t]*--[ \t]+\\(.+\\)$" last-line))
                         (match-string 1 last-line)))
               (body-lines (if attrib (butlast qlines) qlines))
               (body (mapconcat #'geo-novel--org-inline-to-typst body-lines "\n")))
          (push (if attrib
                    (format "#quote(block: true, attribution: [%s])[%s]"
                            (geo-novel--typst-escape attrib) body)
                  (format "#quote(block: true)[%s]" body))
                out)
          (setq quote-lines nil)))
       (in-quote
        (push line quote-lines))
       ;; Org keywords & comments
       ((string-match-p "^[ \t]*#\\+" line) nil)
       ((string-match-p "^[ \t]*#\\(?: \\|$\\)" line) nil)
       ;; Scene breaks
       ((string-match-p "^[ \t]*-----+?[ \t]*$" line)
        (push "#scene-break()" out))
       ;; Subheadings
       ((string-match "^\\(\\*+\\)[ \t]+\\(.*\\)$" line)
        (let ((level (min 4 (1+ (length (match-string 1 line)))))
              (heading (geo-novel--org-inline-to-typst
                        (string-trim (match-string 2 line)))))
          (push (format "%s %s" (make-string level ?=) heading) out)))
       (t
        (push (geo-novel--org-inline-to-typst line) out))))
    (mapconcat #'identity (nreverse out) "\n")))

(defun geo-novel--typst-string (s)
  "Return S formatted as a Typst string literal."
  (format "\"%s\""
          (replace-regexp-in-string
           "\"" "\\\\\""
           (replace-regexp-in-string "\\\\" "\\\\\\\\" (or s "")))))

(defun geo-novel--counted-chapters (root)
  "Return list of counted chapter plists for ROOT, excluding `notes'."
  (let ((summary (geo-novel--collect-summary root)))
    (cl-remove-if-not (lambda (ch) (plist-get ch :counted))
                      (plist-get summary :chapters))))

(defun geo-novel--write-shunn-typst (typ-file proj chapters total-words)
  "Write Shunn Standard Manuscript Typst source to TYP-FILE."
  (let* ((title (plist-get proj :title))
         (author (plist-get proj :author))
         (short-title (upcase (car (split-string (or title "NOVEL")))))
         (rounded (* 1000 (max 1 (round (/ (float total-words) 1000.0)))))
         (approx (format "About %s words" (geo-novel--format-num rounded))))
    (with-temp-file typ-file
      (insert
       (format "#let author = %s\n" (geo-novel--typst-string author))
       (format "#let title = %s\n" (geo-novel--typst-string title))
       (format "#let short_title = %s\n" (geo-novel--typst-string short-title))
       (format "#let word_count = %s\n\n" (geo-novel--typst-string approx))
       "#set page(\n"
       "  paper: \"us-letter\",\n"
       "  margin: 1in,\n"
       "  header: context {\n"
       "    if counter(page).get().first() > 1 {\n"
       "      set text(font: \"IBM Plex Serif\", size: 12pt)\n"
       "      align(right)[#author / #short_title / #counter(page).display()]\n"
       "    }\n"
       "  },\n"
       ")\n"
       "#set text(font: \"IBM Plex Serif\", size: 12pt)\n"
       "#set par(leading: 1.4em, spacing: 1.4em, first-line-indent: 0.5in)\n"
       "#let scene-break() = align(center)[#par(first-line-indent: 0pt)[\\#]]\n\n"
       "// Shunn Title Page\n"
       "#grid(\n"
       "  columns: (1fr, 1fr),\n"
       "  align(left)[#author],\n"
       "  align(right)[#word_count],\n"
       ")\n"
       "#v(3.2in)\n"
       "#align(center)[\n"
       "  #par(first-line-indent: 0pt)[#upper(title) #linebreak() by #linebreak() #author]\n"
       "]\n")
      (dolist (ch chapters)
        (let ((ch-title (plist-get ch :title))
              (raw (with-temp-buffer
                     (insert-file-contents (plist-get ch :path))
                     (buffer-string))))
          (insert "\n#pagebreak(weak: true)\n")
          (insert "#v(1.2in)\n")
          (insert (format "#align(center)[#par(first-line-indent: 0pt)[#strong[%s]]]\n"
                          (geo-novel--typst-escape ch-title)))
          (insert "#v(0.8em)\n")
          (insert (geo-novel--org-to-typst raw) "\n"))))))

(defun geo-novel--write-trade-typst (typ-file proj chapters)
  "Write Modern 6x9\" Trade Book Typst source to TYP-FILE."
  (let ((title (plist-get proj :title))
        (author (plist-get proj :author))
        (idx 0))
    (with-temp-file typ-file
      (insert
       (format "#let author = %s\n" (geo-novel--typst-string author))
       (format "#let title = %s\n\n" (geo-novel--typst-string title))
       "#set page(\n"
       "  width: 6in,\n"
       "  height: 9in,\n"
       "  margin: (inside: 0.85in, outside: 0.65in, top: 0.8in, bottom: 0.8in),\n"
       "  header: context {\n"
       "    let p = counter(page).get().first()\n"
       "    let openers = query(<chapter-opener>).map(el => el.location().page())\n"
       "    if p > 1 and not openers.contains(p) {\n"
       "      set text(font: \"IBM Plex Serif\", size: 8.5pt, fill: luma(90))\n"
       "      if calc.odd(p) {\n"
       "        let prev = query(selector(<chapter-opener>).before(here()))\n"
       "        if prev.len() > 0 { align(right)[#emph(prev.last().value)] }\n"
       "      } else {\n"
       "        align(left)[#emph(title)]\n"
       "      }\n"
       "    }\n"
       "  },\n"
       "  footer: context {\n"
       "    let p = counter(page).get().first()\n"
       "    if p > 1 {\n"
       "      set text(font: \"IBM Plex Serif\", size: 8.5pt, fill: luma(90))\n"
       "      align(center)[#p]\n"
       "    }\n"
       "  },\n"
       ")\n"
       "#set text(font: \"IBM Plex Serif\", size: 10.5pt)\n"
       "#set par(justify: true, leading: 0.72em, spacing: 0.72em, first-line-indent: 0.25in)\n"
       "#let scene-break() = align(center)[#v(0.5em)#par(first-line-indent: 0pt)[\\* \\* \\*]#v(0.5em)]\n\n"
       "// Half-title & Title Page\n"
       "#v(2.2in)\n"
       "#align(center)[#par(first-line-indent: 0pt)[#text(size: 20pt, weight: \"bold\")[#title]]]\n"
       "#v(0.5em)\n"
       "#align(center)[#line(length: 1.6in, stroke: 0.5pt + luma(150))]\n"
       "#v(0.5em)\n"
       "#align(center)[#par(first-line-indent: 0pt)[#text(size: 11.5pt)[by #author]]]\n")
      (dolist (ch chapters)
        (cl-incf idx)
        (let ((ch-title (plist-get ch :title))
              (raw (with-temp-buffer
                     (insert-file-contents (plist-get ch :path))
                     (buffer-string))))
          (insert "\n#pagebreak(weak: true)\n")
          (insert (format "#metadata(%s) <chapter-opener>\n"
                          (geo-novel--typst-string ch-title)))
          (insert "#v(1.0in)\n")
          (insert (format "#align(center)[#par(first-line-indent: 0pt)[#text(size: 9pt, tracking: 0.14em, fill: luma(100))[CHAPTER %d]]]\n" idx))
          (insert "#v(0.35em)\n")
          (insert (format "#align(center)[#par(first-line-indent: 0pt)[#text(size: 16pt, weight: \"bold\")[%s]]]\n"
                          (geo-novel--typst-escape ch-title)))
          (insert "#v(0.5em)\n")
          (insert "#align(center)[#line(length: 2.0in, stroke: 0.5pt + luma(150))]\n")
          (insert "#v(1.1em)\n")
          (insert (geo-novel--org-to-typst raw) "\n"))))))

(defun geo-novel--write-beta-typst (typ-file proj chapters)
  "Write Modern Beta-Reader Manuscript PDF Typst source to TYP-FILE."
  (let ((title (plist-get proj :title))
        (author (plist-get proj :author))
        (idx 0))
    (with-temp-file typ-file
      (insert
       (format "#let author = %s\n" (geo-novel--typst-string author))
       (format "#let title = %s\n\n" (geo-novel--typst-string title))
       "#set page(\n"
       "  paper: \"us-letter\",\n"
       "  margin: (x: 1.25in, y: 1.0in),\n"
       "  footer: context {\n"
       "    let p = counter(page).get().first()\n"
       "    if p > 1 {\n"
       "      set text(font: \"IBM Plex Serif\", size: 9pt, fill: luma(110))\n"
       "      align(center)[#p]\n"
       "    }\n"
       "  },\n"
       ")\n"
       "#set text(font: \"IBM Plex Serif\", size: 11.5pt)\n"
       "#set par(leading: 1.45em, spacing: 1.15em, first-line-indent: 0.35in)\n"
       "#let scene-break() = align(center)[#v(0.6em)#par(first-line-indent: 0pt)[\\* \\* \\*]#v(0.6em)]\n\n"
       "// Title Page\n"
       "#v(2.8in)\n"
       "#align(center)[#par(first-line-indent: 0pt)[#text(size: 22pt, weight: \"bold\")[#title]]]\n"
       "#v(0.6em)\n"
       "#align(center)[#line(length: 1.8in, stroke: 0.5pt + luma(150))]\n"
       "#v(0.6em)\n"
       "#align(center)[#par(first-line-indent: 0pt)[#text(size: 12.5pt)[by #author]]]\n")
      (dolist (ch chapters)
        (cl-incf idx)
        (let ((ch-title (plist-get ch :title))
              (raw (with-temp-buffer
                     (insert-file-contents (plist-get ch :path))
                     (buffer-string))))
          (insert "\n#pagebreak(weak: true)\n")
          (insert "#v(0.8in)\n")
          (insert (format "#align(center)[#par(first-line-indent: 0pt)[#text(size: 9.5pt, tracking: 0.12em, fill: luma(110))[CHAPTER %d]]]\n" idx))
          (insert "#v(0.3em)\n")
          (insert (format "#align(center)[#par(first-line-indent: 0pt)[#text(size: 16pt, weight: \"bold\")[%s]]]\n"
                          (geo-novel--typst-escape ch-title)))
          (insert "#v(1.0em)\n")
          (insert (geo-novel--org-to-typst raw) "\n"))))))

(defun geo-novel-open-pdf (pdf)
  "Open compiled PDF using `geo-novel-pdf-viewer'."
  (if (and (eq geo-novel-pdf-viewer 'zathura)
           (executable-find "zathura"))
      (start-process "geo-novel-zathura" nil "zathura" pdf)
    (find-file pdf)))

(defun geo-novel--write-pandoc-org-chapters (org-file proj chapters &optional single-chapter-p)
  "Write counted CHAPTERS into ORG-FILE inside `.build/' for Pandoc.
Strips Org frontmatter keywords and `:PROPERTIES:' drawers.
When SINGLE-CHAPTER-P is non-nil, omit the novel-level title/author header."
  (with-temp-file org-file
    (unless single-chapter-p
      (insert (format "#+title: %s\n#+author: %s\n\n"
                      (plist-get proj :title)
                      (plist-get proj :author))))
    (dolist (ch chapters)
      (insert (format "* %s\n\n" (plist-get ch :title)))
      (let ((start (point)))
        (insert-file-contents (plist-get ch :path))
        (goto-char start)
        (let ((case-fold-search t))
          (flush-lines "^[ \t]*#\\+\\(title\\|status\\|target\\|cast\\|place\\|setting\\|genre\\|arc\\|beat\\|mood\\|merged-into\\|timeline\\|threads\\|pov\\|deadline\\|author\\|subtitle\\|filetags\\|bibliography\\|[A-Za-z0-9_@-]+\\):"
                       start (point-max))
          (goto-char start)
          (while (re-search-forward "^[ \t]*:PROPERTIES:[ \t]*\n" nil t)
            (let ((d-beg (match-beginning 0)))
              (if (re-search-forward "^[ \t]*:END:[ \t]*\n?" nil t)
                  (delete-region d-beg (match-end 0))
                (delete-region d-beg (line-end-position 1))))))
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (insert "\n")))))

(defun geo-novel--write-pandoc-org (org-file proj chapters)
  "Write combined counted CHAPTERS into ORG-FILE inside `.build/' for Pandoc."
  (geo-novel--write-pandoc-org-chapters org-file proj chapters nil))

(defun geo-novel--copy-to-clipboard (file mime-type)
  "Copy FILE to the system clipboard with MIME-TYPE."
  (cond
   ((executable-find "wl-copy")
    (call-process "sh" nil 0 nil "-c"
                  "wl-copy --type \"$1\" < \"$2\" >/dev/null 2>&1"
                  "_" mime-type file))
   ((executable-find "xclip")
    (call-process "sh" nil 0 nil "-c"
                  "xclip -selection clipboard -t \"$1\" < \"$2\" >/dev/null 2>&1"
                  "_" mime-type file))
   (t
    (with-temp-buffer
      (insert-file-contents file)
      (kill-new (buffer-string)))))
  (when (string-prefix-p "text/plain" mime-type)
    (with-temp-buffer
      (insert-file-contents file)
      (kill-new (buffer-string)))))

(defun geo-novel--active-chapter (root chapters)
  "Resolve the active counted chapter plist from CHAPTERS in ROOT."
  (let* ((buf-path (and buffer-file-name (expand-file-name buffer-file-name)))
         (org-fileid (and (derived-mode-p 'geo-novel-organizer-mode)
                          (get-text-property (point) 'geo-novel-fileid))))
    (or (and org-fileid
             (cl-find org-fileid chapters
                      :key (lambda (c) (plist-get c :fileid))
                      :test #'equal))
        (and buf-path
             (cl-find-if (lambda (c)
                           (file-equal-p buf-path (plist-get c :path)))
                         chapters))
        (let* ((alist (mapcar (lambda (c)
                                (cons (format "%d. %s (%s)"
                                              (plist-get c :num)
                                              (plist-get c :title)
                                              (plist-get c :fileid))
                                      c))
                              chapters))
               (choice (completing-read "Select chapter: " alist nil t)))
          (cdr (assoc choice alist))))))

(defun geo-novel--run-compiler (cmd args)
  "Run CMD with ARGS synchronously, signaling an error with output on failure."
  (unless (executable-find cmd)
    (user-error "Required compiler `%s' not found in PATH" cmd))
  (with-temp-buffer
    (let ((exit (apply #'call-process cmd nil t nil args)))
      (unless (zerop exit)
        (user-error "%s failed (exit %d):\n%s" cmd exit (buffer-string))))))

;;;###autoload
(defun geo-novel-compile (&optional preset)
  "Compile the active novel (excluding `notes') into `.build/' using PRESET.
PRESET is one of `trade-pdf', `beta-pdf', `epub', `shunn-pdf', `docx',
`clipboard-chapter', `clipboard-novel', or `clipboard-markdown'."
  (interactive)
  (let* ((root (or geo-novel-organizer--root (geo-novel--pick-root)))
         (presets '(("trade-pdf"          . "Modern 6x9\" Trade Book PDF")
                    ("beta-pdf"           . "Modern Beta-Reader Manuscript PDF")
                    ("epub"               . "EPUB E-book")
                    ("shunn-pdf"          . "Shunn Standard Manuscript PDF")
                    ("docx"               . "DOCX Submission")
                    ("clipboard-chapter"  . "Copy Chapter to Clipboard (Rich Text / HTML)")
                    ("clipboard-novel"    . "Copy Whole Novel to Clipboard (Rich Text / HTML)")
                    ("clipboard-markdown" . "Copy Chapter to Clipboard (Markdown)")))
         (table (lambda (str pred action)
                  (if (eq action 'metadata)
                      '(metadata (display-sort-function . identity))
                    (complete-with-action action presets str pred))))
         (preset (or preset
                     (completing-read "Compile preset: " table nil t nil nil "trade-pdf")))
         (proj (geo-novel--project-meta root))
         (slug (geo-novel--slugify (plist-get proj :title)))
         (build-dir (file-name-as-directory (expand-file-name ".build" root)))
         (chapters (geo-novel--counted-chapters root))
         (total-words (or (geo-novel-total-words root) 0)))
    (unless chapters
      (user-error "No counted chapters found in %s" root))
    (save-some-buffers t (lambda ()
                           (and buffer-file-name
                                (file-in-directory-p buffer-file-name root))))
    (make-directory build-dir t)
    (pcase preset
      ("trade-pdf"
       (let ((typ (expand-file-name (format "%s-book.typ" slug) build-dir))
             (pdf (expand-file-name (format "%s-book.pdf" slug) build-dir)))
         (geo-novel--write-trade-typst typ proj chapters)
         (geo-novel--run-compiler "typst" (list "compile" typ pdf))
         (geo-novel-open-pdf pdf)
         (message "Compiled %s" pdf)))
      ("beta-pdf"
       (let ((typ (expand-file-name (format "%s-beta.typ" slug) build-dir))
             (pdf (expand-file-name (format "%s-beta.pdf" slug) build-dir)))
         (geo-novel--write-beta-typst typ proj chapters)
         (geo-novel--run-compiler "typst" (list "compile" typ pdf))
         (geo-novel-open-pdf pdf)
         (message "Compiled %s" pdf)))
      ("shunn-pdf"
       (let ((typ (expand-file-name (format "%s-shunn.typ" slug) build-dir))
             (pdf (expand-file-name (format "%s-shunn.pdf" slug) build-dir)))
         (geo-novel--write-shunn-typst typ proj chapters total-words)
         (geo-novel--run-compiler "typst" (list "compile" typ pdf))
         (geo-novel-open-pdf pdf)
         (message "Compiled %s" pdf)))
      ("epub"
       (let ((org (expand-file-name (format "%s-manuscript.org" slug) build-dir))
             (epub (expand-file-name (format "%s.epub" slug) build-dir)))
         (geo-novel--write-pandoc-org org proj chapters)
         (geo-novel--run-compiler
          "pandoc"
          (list org "-o" epub
                "--metadata" (format "title=%s" (plist-get proj :title))
                "--metadata" (format "author=%s" (plist-get proj :author))
                "--toc"))
         (find-file epub)
         (message "Compiled %s" epub)))
      ("docx"
       (let ((org (expand-file-name (format "%s-manuscript.org" slug) build-dir))
             (docx (expand-file-name (format "%s.docx" slug) build-dir)))
         (geo-novel--write-pandoc-org org proj chapters)
         (geo-novel--run-compiler
          "pandoc"
          (list org "-o" docx
                "--metadata" (format "title=%s" (plist-get proj :title))
                "--metadata" (format "author=%s" (plist-get proj :author))))
         (message "Compiled %s" docx)))
      ("clipboard-chapter"
       (let* ((ch (geo-novel--active-chapter root chapters))
              (org (expand-file-name (format "%s-clip.org" slug) build-dir))
              (html (expand-file-name (format "%s-clip.html" slug) build-dir)))
         (geo-novel--write-pandoc-org-chapters org proj (list ch) t)
         (geo-novel--run-compiler
          "pandoc" (list org "-f" "org" "-t" "html" "--wrap=none" "-o" html))
         (geo-novel--copy-to-clipboard html "text/html")
         (message "Copied '%s' to clipboard as rich text (HTML)" (plist-get ch :title))))
      ("clipboard-novel"
       (let ((org (expand-file-name (format "%s-manuscript.org" slug) build-dir))
             (html (expand-file-name (format "%s.html" slug) build-dir)))
         (geo-novel--write-pandoc-org org proj chapters)
         (geo-novel--run-compiler
          "pandoc" (list org "-f" "org" "-t" "html" "--wrap=none" "-o" html))
         (geo-novel--copy-to-clipboard html "text/html")
         (message "Copied '%s' (%d chapters) to clipboard as rich text (HTML)"
                  (plist-get proj :title) (length chapters))))
      ("clipboard-markdown"
       (let* ((ch (geo-novel--active-chapter root chapters))
              (org (expand-file-name (format "%s-clip.org" slug) build-dir))
              (md (expand-file-name (format "%s-clip.md" slug) build-dir)))
         (geo-novel--write-pandoc-org-chapters org proj (list ch) t)
         (geo-novel--run-compiler
          "pandoc" (list org "-f" "org" "-t" "gfm" "--wrap=none" "-o" md))
         (geo-novel--copy-to-clipboard md "text/plain;charset=utf-8")
         (message "Copied '%s' to clipboard as Markdown" (plist-get ch :title))))
      (_
       (user-error "Unknown compile preset: %s" preset)))))

;;;###autoload
(defun geo-novel-copy-rich (&optional whole-novel)
  "Copy the active chapter (or WHOLE-NOVEL with prefix arg) as rich text (HTML)."
  (interactive "P")
  (geo-novel-compile (if whole-novel "clipboard-novel" "clipboard-chapter")))

(provide 'novel)
;;; novel.el ends here
