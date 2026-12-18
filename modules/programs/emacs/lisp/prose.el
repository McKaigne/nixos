;;; prose.el --- Offline prose analysis, writing history, and reports -*- lexical-binding: t -*-

;;; Commentary:

;; Offline prose craft tools for GeoMacs:
;; - `geo-prose-check-mode': jit-lock overlay highlighter with 7 toggleable
;;   rules (dialogue, passive, filler, illusion, confused, cliche, repetition)
;;   that skips Org metadata, drawers, comments, and source blocks.
;; - `geo-writing-history': persistent TSV log (`writing-history.tsv') of
;;   daily added/deleted/net prose words with streak and 14-day bar chart.
;; - `geo-writing-report': buffer or whole-novel readability, pacing,
;;   vocabulary, Flesch-Kincaid grade, and content/crutch word frequencies.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defgroup geo-prose nil
  "Offline prose analysis, writing history, and reports."
  :group 'text)

;;; Faces

(defface geo-prose-dialogue
  '((t))
  "Face for quoted dialogue in `geo-prose-check-mode'.")

(defface geo-prose-passive
  '((t :underline t))
  "Face for passive voice constructions in `geo-prose-check-mode'.")

(defface geo-prose-filler
  '((t :underline t))
  "Face for filler and hedge words in `geo-prose-check-mode'.")

(defface geo-prose-illusion
  '((t :underline t))
  "Face for adjacent doubled words in `geo-prose-check-mode'.")

(defface geo-prose-confused
  '((t :underline t))
  "Face for common eggcorns and confused phrases in `geo-prose-check-mode'.")

(defface geo-prose-cliche
  '((t :underline t))
  "Face for fiction clichés in `geo-prose-check-mode'.")

(defface geo-prose-repetition
  '((t :underline t))
  "Face for nearby repeated uncommon words in `geo-prose-check-mode'.")

;;; Rule Toggles

(defcustom geo-prose-check-dialogue t
  "Highlight quoted dialogue when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-passive t
  "Highlight passive voice constructions when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-filler t
  "Highlight filler and hedge words when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-illusion t
  "Highlight adjacent doubled words when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-confused t
  "Highlight common eggcorns and confused phrases when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-cliche t
  "Highlight fiction clichés when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defcustom geo-prose-check-repetition t
  "Highlight uncommon 5+ letter words repeated within 40 words when non-nil."
  :type 'boolean
  :group 'geo-prose)

(defconst geo-prose--rules
  '(("dialogue" . geo-prose-check-dialogue)
    ("passive" . geo-prose-check-passive)
    ("filler" . geo-prose-check-filler)
    ("illusion" . geo-prose-check-illusion)
    ("confused" . geo-prose-check-confused)
    ("cliche" . geo-prose-check-cliche)
    ("repetition" . geo-prose-check-repetition))
  "Alist mapping prose check rule names to their toggle variables.")

(defun geo-prose-check-toggle-rule (rule)
  "Toggle an individual `geo-prose-check-mode' RULE."
  (interactive
   (list (completing-read "Toggle prose rule: "
                          (mapcar #'car geo-prose--rules) nil t)))
  (let ((sym (cdr (assoc rule geo-prose--rules))))
    (unless sym
      (user-error "Unknown prose rule: %s" rule))
    (set sym (not (symbol-value sym)))
    (when (bound-and-true-p geo-prose-check-mode)
      (jit-lock-refontify))
    (message "Prose rule `%s': %s" rule (if (symbol-value sym) "on" "off"))))

;;; Rule Patterns & Word Lists

(defconst geo-prose--passive-exempt-adjectives
  '("tired" "ready" "excited" "worried" "scared"
    "interested" "surprised" "bored" "pleased" "satisfied")
  "Predicate adjectives exempted from passive voice unless followed by `by'.")

(defconst geo-prose--irregular-participles
  '("written" "broken" "chosen" "driven" "eaten" "fallen" "forgotten"
    "forgiven" "frozen" "given" "gone" "grown" "hidden" "known" "ridden"
    "risen" "seen" "shaken" "spoken" "stolen" "sworn" "taken" "thrown"
    "torn" "woken" "worn" "made" "said" "told" "kept" "left" "felt"
    "found" "held" "heard" "brought" "bought" "caught" "taught" "thought"
    "fought" "built" "burnt" "sent" "spent" "lent" "bent" "meant" "met"
    "read" "led" "fed" "bled" "bred" "fled" "shed" "spread" "wed" "cut"
    "hit" "hurt" "let" "put" "set" "shut" "split" "burst" "cast" "cost"
    "lost" "sold" "stood" "understood" "won" "hung" "dug" "stuck" "struck"
    "sung" "rung" "sprung" "swum" "drunk" "sunk" "shrunk" "begun" "run"
    "come" "become" "drawn" "blown" "flown" "shown" "sown" "mown" "laid"
    "paid" "slain")
  "Common irregular English past participles for passive voice detection.")

(defconst geo-prose--passive-regexp
  (concat
   "\\b\\(?:be\\|am\\|is\\|are\\|was\\|were\\|been\\|being\\|get\\|got\\)"
   "\\(?:[ \t]+[a-z]+ly\\)?"
   "[ \t]+\\([a-z]+ed\\|"
   (regexp-opt geo-prose--irregular-participles)
   "\\)\\b\\([ \t]+by\\b\\)?")
  "Regexp matching passive voice constructions.")

(defconst geo-prose--filler-regexp
  (concat "\\b"
          (regexp-opt '("just" "really" "very" "actually" "basically"
                        "literally" "suddenly" "perhaps" "somehow" "somewhat"
                        "rather" "quite" "started to" "began to" "in order to"
                        "seemed to" "a little bit")
                      t)
          "\\b")
  "Regexp matching common filler and hedge phrases.")

(defconst geo-prose--confused-regexp
  (concat "\\b"
          (regexp-opt '("could of" "would of" "should of"
                        "for all intensive purposes" "baited breath"
                        "sneak peak" "peaked my interest" "alot"
                        "irregardless" "hone in on" "mute point"
                        "chomping at the bit")
                      t)
          "\\b")
  "Regexp matching common eggcorns and confused phrases.")

(defconst geo-prose--cliche-list
  '("dead silence" "deafening silence" "heart skipped a beat"
    "let out a breath" "cold sweat" "piercing gaze" "emerald eyes"
    "time stood still" "weight of the world" "blood ran cold"
    "eyes widened" "jaw dropped" "breath caught in" "let out a sigh"
    "shiver down my spine" "shiver down her spine" "shiver down his spine"
    "knot in my stomach" "knot in her stomach" "knot in his stomach"
    "butterflies in my stomach" "palms were sweaty" "heart pounded"
    "heart raced" "stomach dropped" "blood boiled" "eyes narrowed"
    "darkness swallowed" "deafening roar" "pin drop" "thick enough to cut"
    "cut the tension" "ice in his veins" "ice in her veins"
    "storm was brewing" "calm before the storm" "against all odds"
    "in the nick of time" "tip of the iceberg" "silver lining"
    "blessing in disguise" "blessings in disguise" "at the end of the day"
    "all hell broke loose" "black as night" "white as a sheet"
    "red as a rose" "quiet as a mouse" "fast as lightning"
    "slow as molasses" "crystal clear" "bitter end" "burning desire"
    "burning question" "chilled to the bone" "etched in stone"
    "flesh and blood" "forged in fire" "ghost of a smile" "hard as nails"
    "heart of gold" "heart of stone" "heavy heart" "high and dry"
    "in cold blood" "last straw" "leap of faith" "moment of truth"
    "needle in a haystack" "nothing short of" "open secret"
    "pale as a ghost" "ray of hope" "sea of faces" "shadow of a doubt"
    "slept like a log" "tears streamed down" "voice cracked"
    "world came crashing down" "world turned upside down")
  "Curated list of fiction clichés flagged by `geo-prose-check-mode'.")

(defconst geo-prose--cliche-regexp
  (concat "\\b" (regexp-opt geo-prose--cliche-list t) "\\b")
  "Regexp matching curated fiction clichés.")

(defconst geo-prose--stopwords
  '("the" "and" "that" "have" "for" "not" "with" "you" "this" "but"
    "his" "from" "they" "say" "her" "she" "will" "one" "all" "would"
    "there" "their" "what" "out" "about" "who" "get" "which" "when"
    "make" "can" "like" "time" "just" "him" "know" "take" "into"
    "year" "your" "good" "some" "could" "them" "see" "other" "than"
    "then" "now" "look" "only" "come" "its" "over" "think" "also"
    "back" "after" "use" "two" "how" "our" "work" "first" "well"
    "way" "even" "new" "want" "because" "any" "these" "give" "day"
    "most" "are" "was" "were" "been" "being" "has" "had" "does" "did"
    "where" "while" "during" "until" "before" "through" "under" "above"
    "between" "below" "could" "should" "might" "must" "shall" "those"
    "still" "though" "although" "since" "unless" "around" "against")
  "Common function words excluded from repetition highlighting.")

(defconst geo-prose--stopword-table
  (let ((tbl (make-hash-table :test #'equal)))
    (dolist (w geo-prose--stopwords)
      (puthash w t tbl))
    tbl)
  "Hash table of stopwords for O(1) lookup.")

;;; Prose Range Extraction & Jit-Lock Engine

(defun geo-prose--inside-org-nonprose-p ()
  "Return non-nil if point is inside an Org source block or drawer."
  (when (derived-mode-p 'org-mode)
    (save-excursion
      (let ((pos (point))
            (case-fold-search t)
            (inside nil))
        ;; Check enclosing #+begin_src / #+end_src.
        (when (re-search-backward "^[ \t]*#\\+\\(begin_src\\|end_src\\)\\b" nil t)
          (when (string-equal (downcase (match-string 1)) "begin_src")
            (setq inside t)))
        ;; Check enclosing :PROPERTIES: / :LOGBOOK: drawer.
        (unless inside
          (goto-char pos)
          (when (re-search-backward "^[ \t]*:\\(PROPERTIES\\|LOGBOOK\\|END\\):[ \t]*$" nil t)
            (unless (string-equal (upcase (match-string 1)) "END")
              (setq inside t))))
        inside))))

(defun geo-prose--prose-ranges (beg end)
  "Return list of `(START . END)' prose intervals within BEG..END."
  (if (not (derived-mode-p 'org-mode))
      (list (cons beg end))
    (save-excursion
      (goto-char beg)
      (let ((case-fold-search t)
            (in-src (geo-prose--inside-org-nonprose-p))
            (ranges nil)
            (cur-start nil))
        (while (< (point) end)
          (let ((lb (line-beginning-position))
                (le (line-end-position)))
            (cond
             (in-src
              (when (looking-at "^[ \t]*#\\+end_src\\b\\|^[ \t]*:END:[ \t]*$")
                (setq in-src nil)))
             ((looking-at "^[ \t]*#\\+begin_src\\b\\|^[ \t]*:\\(?:PROPERTIES\\|LOGBOOK\\):[ \t]*$")
              (when cur-start
                (push (cons cur-start lb) ranges)
                (setq cur-start nil))
              (setq in-src t))
             ((looking-at "^[ \t]*#\\(?:\\+\\|[ \t]\\|$\\)\\|^\\*+ ")
              (when cur-start
                (push (cons cur-start lb) ranges)
                (setq cur-start nil)))
             (t
              (unless cur-start
                (setq cur-start (max beg lb))))))
          (forward-line 1))
        (when (and cur-start (not in-src))
          (push (cons cur-start end) ranges))
        (nreverse ranges)))))

(defun geo-prose--add-overlay (beg end face rule)
  "Create a `geo-prose-check' overlay on BEG..END with FACE and RULE tooltip."
  (let ((ov (make-overlay beg end nil t nil)))
    (overlay-put ov 'geo-prose-check t)
    (overlay-put ov 'face face)
    (overlay-put ov 'help-echo (format "Prose check: %s" rule))
    (overlay-put ov 'evaporate t)))

(defun geo-prose--check-range (beg end)
  "Apply enabled `geo-prose-check-mode' rules inside prose range BEG..END."
  (let ((case-fold-search t))
    ;; 1. Dialogue: "..." and “...” (not crossing blank lines).
    (when geo-prose-check-dialogue
      (goto-char beg)
      (while (re-search-forward "\\(?:\"[^\n\"]+\"\\|“[^\n”]+”\\)" end t)
        (unless (string-match-p "\n[ \t]*\n" (match-string 0))
          (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                  'geo-prose-dialogue "dialogue"))))
    ;; 2. Passive voice.
    (when geo-prose-check-passive
      (goto-char beg)
      (while (re-search-forward geo-prose--passive-regexp end t)
        (let ((participle (downcase (match-string 1)))
              (has-by (match-string 2)))
          (unless (and (member participle geo-prose--passive-exempt-adjectives)
                       (not has-by))
            (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                    'geo-prose-passive "passive voice")))))
    ;; 3. Filler / hedge words.
    (when geo-prose-check-filler
      (goto-char beg)
      (while (re-search-forward geo-prose--filler-regexp end t)
        (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                'geo-prose-filler "filler/hedge")))
    ;; 4. Illusion (adjacent doubled words, exempting "had had" and "that that").
    (when geo-prose-check-illusion
      (goto-char beg)
      (while (re-search-forward "\\b\\([A-Za-z]+\\)[ \t]+\\1\\b" end t)
        (let ((w (downcase (match-string 1))))
          (unless (member w '("had" "that"))
            (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                    'geo-prose-illusion "doubled word")))))
    ;; 5. Confused words / eggcorns.
    (when geo-prose-check-confused
      (goto-char beg)
      (while (re-search-forward geo-prose--confused-regexp end t)
        (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                'geo-prose-confused "confused phrase")))
    ;; 6. Fiction clichés.
    (when geo-prose-check-cliche
      (goto-char beg)
      (while (re-search-forward geo-prose--cliche-regexp end t)
        (geo-prose--add-overlay (match-beginning 0) (match-end 0)
                                'geo-prose-cliche "cliché")))
    ;; 7. Repetition: uncommon 5+ letter words repeated within 40 words.
    (when geo-prose-check-repetition
      (let ((recent (make-hash-table :test #'equal))
            (queue nil)
            (qlen 0)
            (idx 0))
        ;; Seed window with up to 40 words before BEG.
        (goto-char beg)
        (let ((seed-words nil)
              (count 0))
          (while (and (< count 40) (re-search-backward "\\b[A-Za-z]+\\b" nil t))
            (push (downcase (match-string-no-properties 0)) seed-words)
            (cl-incf count))
          (dolist (sw seed-words)
            (setq queue (nconc queue (list (cons sw idx))))
            (puthash sw idx recent)
            (cl-incf qlen)
            (cl-incf idx)
            (when (> qlen 40)
              (let ((old (pop queue)))
                (cl-decf qlen)
                (when (eql (gethash (car old) recent) (cdr old))
                  (remhash (car old) recent))))))
        (goto-char beg)
        (while (re-search-forward "\\b\\([A-Za-z]+\\)\\b" end t)
          (let* ((wb (match-beginning 1))
                 (we (match-end 1))
                 (word (downcase (match-string-no-properties 1))))
            (when (and (>= (length word) 5)
                       (not (gethash word geo-prose--stopword-table))
                       (gethash word recent))
              (geo-prose--add-overlay wb we 'geo-prose-repetition
                                      "repeated word within 40 words"))
            (setq queue (nconc queue (list (cons word idx))))
            (puthash word idx recent)
            (cl-incf qlen)
            (cl-incf idx)
            (when (> qlen 40)
              (let ((old (pop queue)))
                (cl-decf qlen)
                (when (eql (gethash (car old) recent) (cdr old))
                  (remhash (car old) recent))))))))))

(defun geo-prose-check--fontify (beg end)
  "Jit-lock fontifier for `geo-prose-check-mode' across BEG..END."
  (save-excursion
    (save-match-data
      (goto-char beg)
      (let ((rbeg (line-beginning-position))
            (rend (progn (goto-char end) (line-end-position))))
        (remove-overlays rbeg rend 'geo-prose-check t)
        (dolist (range (geo-prose--prose-ranges rbeg rend))
          (geo-prose--check-range (car range) (cdr range)))))))

;;;###autoload
(define-minor-mode geo-prose-check-mode
  "Highlight dialogue, passive voice, filler, clichés, and repetition."
  :lighter " Prose"
  (if geo-prose-check-mode
      (progn
        (jit-lock-register #'geo-prose-check--fontify)
        (jit-lock-refontify))
    (jit-lock-unregister #'geo-prose-check--fontify)
    (remove-overlays (point-min) (point-max) 'geo-prose-check t)))

;;; Persistent Daily Writing History

(defvar geo-writing-directory nil
  "Base directory for writing history and manuscripts.")

(defun geo-writing-history--file ()
  "Return the path to `writing-history.tsv'."
  (expand-file-name
   "writing-history.tsv"
   (or (and (boundp 'geo-writing-directory) geo-writing-directory)
       "~/writing/")))

(defun geo-writing-history-record (novel delta)
  "Record DELTA net prose words for NOVEL in today's writing history TSV."
  (when (and (numberp delta) (/= delta 0))
    (let* ((file (geo-writing-history--file))
           (dir (file-name-directory file))
           (today (format-time-string "%Y-%m-%d"))
           (novel-name (if (and (stringp novel) (not (string-empty-p novel)))
                           (replace-regexp-in-string "[\t\n\r]" " " novel)
                         "Notes"))
           (add-d (max 0 delta))
           (del-d (max 0 (- delta)))
           (rows nil)
           (updated nil))
      (make-directory dir t)
      (when (file-exists-p file)
        (with-temp-buffer
          (insert-file-contents file)
          (dolist (line (split-string (buffer-string) "\n" t))
            (unless (string-prefix-p "DATE\t" line)
              (let ((cols (split-string line "\t")))
                (when (>= (length cols) 5)
                  (let ((d (nth 0 cols))
                        (n (nth 1 cols))
                        (a (string-to-number (nth 2 cols)))
                        (del (string-to-number (nth 3 cols)))
                        (net (string-to-number (nth 4 cols))))
                    (if (and (equal d today) (equal n novel-name))
                        (progn
                          (setq updated t)
                          (push (list d n (+ a add-d) (+ del del-d) (+ net delta)) rows))
                      (push (list d n a del net) rows)))))))))
      (unless updated
        (push (list today novel-name add-d del-d delta) rows))
      (with-temp-file file
        (insert "DATE\tNOVEL\tADDED\tDELETED\tNET\n")
        (dolist (r (nreverse rows))
          (insert (format "%s\t%s\t%d\t%d\t%d\n"
                          (nth 0 r) (nth 1 r) (nth 2 r) (nth 3 r) (nth 4 r))))))))

(defun geo-writing-history--read-daily ()
  "Return sorted alist of `(DATE ADDED DELETED NET)' from `writing-history.tsv'."
  (let ((file (geo-writing-history--file))
        (by-date (make-hash-table :test #'equal)))
    (when (file-exists-p file)
      (with-temp-buffer
        (insert-file-contents file)
        (dolist (line (split-string (buffer-string) "\n" t))
          (unless (string-prefix-p "DATE\t" line)
            (let ((cols (split-string line "\t")))
              (when (>= (length cols) 5)
                (let* ((d (nth 0 cols))
                       (a (string-to-number (nth 2 cols)))
                       (del (string-to-number (nth 3 cols)))
                       (net (string-to-number (nth 4 cols)))
                       (cur (or (gethash d by-date) (list 0 0 0))))
                  (puthash d (list (+ (nth 0 cur) a)
                                   (+ (nth 1 cur) del)
                                   (+ (nth 2 cur) net))
                           by-date))))))))
    (let ((out nil))
      (maphash (lambda (k v) (push (cons k v) out)) by-date)
      (sort out (lambda (x y) (string-lessp (car x) (car y)))))))

(defun geo-writing-history--date-to-days (date-str)
  "Convert YYYY-MM-DD DATE-STR to day number."
  (time-to-days (encode-time 0 0 0
                             (string-to-number (substring date-str 8 10))
                             (string-to-number (substring date-str 5 7))
                             (string-to-number (substring date-str 0 4)))))

(defun geo-writing-history--stats (daily)
  "Compute streak and total statistics from DAILY alist."
  (let* ((active-days
          (cl-remove-if-not (lambda (e)
                              (or (> (nth 1 e) 0) (> (nth 2 e) 0)))
                            daily))
         (active-set (let ((h (make-hash-table :test #'eql)))
                       (dolist (e active-days)
                         (puthash (geo-writing-history--date-to-days (car e)) t h))
                       h))
         (today-day (time-to-days (current-time)))
         (cur-streak 0)
         (longest-streak 0)
         (total-added (apply #'+ (mapcar (lambda (e) (nth 1 e)) daily)))
         (total-deleted (apply #'+ (mapcar (lambda (e) (nth 2 e)) daily)))
         (total-net (apply #'+ (mapcar (lambda (e) (nth 3 e)) daily))))
    ;; Current streak (cut-friendly: added > 0 OR deleted > 0).
    (let ((d (cond ((gethash today-day active-set) today-day)
                   ((gethash (1- today-day) active-set) (1- today-day))
                   (t nil))))
      (when d
        (while (gethash d active-set)
          (cl-incf cur-streak)
          (cl-decf d))))
    ;; Longest streak.
    (let ((sorted-days (sort (hash-table-keys active-set) #'<))
          (prev nil)
          (run 0))
      (dolist (day sorted-days)
        (if (and prev (= day (1+ prev)))
            (cl-incf run)
          (setq run 1))
        (setq prev day)
        (when (> run longest-streak)
          (setq longest-streak run))))
    (list :current-streak cur-streak
          :longest-streak longest-streak
          :active-days (length active-days)
          :avg-added (if (> (length active-days) 0)
                         (round (/ (float total-added) (length active-days)))
                       0)
          :total-added total-added
          :total-deleted total-deleted
          :total-net total-net)))

(defun geo-prose--face (face fallback)
  "Return FACE when defined, else FALLBACK."
  (if (facep face) face fallback))

(defun geo-prose--format-commas (n)
  "Format integer N with thousands separators."
  (let* ((digits (number-to-string (abs n)))
         (i (length digits))
         (parts nil))
    (while (> i 0)
      (let ((start (max 0 (- i 3))))
        (push (substring digits start i) parts)
        (setq i start)))
    (concat (if (< n 0) "-" "") (string-join parts ","))))

(defun geo-prose--format-signed-commas (n)
  "Format integer N with explicit sign (except 0) and thousands separators."
  (cond
   ((> n 0) (concat "+" (geo-prose--format-commas n)))
   ((< n 0) (geo-prose--format-commas n))
   (t "0")))

(defun geo-prose--svg-bar (segments total-w &optional height)
  "Return a thin rounded SVG progress bar of TOTAL-W x HEIGHT for SEGMENTS.
SEGMENTS is a list of `(RATIO . COLOR)' pairs drawn left-to-right over a
subtle `#1e2338' track.  Falls back to ASCII bars in TTY frames."
  (let ((h (or height 6))
        (row-face (geo-prose--face 'geo-card-row 'default)))
    (if (and (display-graphic-p) (require 'svg nil t))
        (let* ((rx (/ h 2.0))
               (svg (svg-create (* total-w 2) (* h 2)
                                :viewBox (format "0 0 %d %d" total-w h)))
               (x 0.0))
          (svg-rectangle svg 0 0 total-w h :fill "#1e2338" :rx rx)
          (dolist (seg segments)
            (let* ((ratio (max 0.0 (min 1.0 (float (car seg)))))
                   (w (* total-w ratio)))
              (when (> w 0.5)
                (svg-rectangle svg x 0 (min (- total-w x) (max (float h) w)) h
                               :fill (cdr seg) :rx rx)
                (setq x (+ x w)))))
          (propertize " "
                      'display (svg-image svg :ascent 'center :scale 0.5 :mask 'heuristic)
                      'face 'default))
      (let* ((cols (max 8 (round (/ total-w 8.0))))
             (used 0)
             (parts (mapcar (lambda (seg)
                              (let ((w (if (> (car seg) 0)
                                           (max 1 (round (* cols (car seg))))
                                         0)))
                                (cl-incf used w)
                                (propertize (make-string w ?#)
                                            'face `(:foreground ,(cdr seg)))))
                            segments)))
        (concat (apply #'concat parts)
                (make-string (max 0 (- cols used)) ?-))))))

(defun geo-prose--rule ()
  "Return a flush 1px hairline divider that never wraps in narrow splits."
  (if (and (display-graphic-p) (facep 'geo-agenda-rule))
      (propertize " " 'display '(space :align-to right) 'face 'geo-agenda-rule)
    (propertize (make-string (min 40 (max 24 (- (window-body-width) 4))) ?─)
                'face 'shadow)))

(defun geo-prose--icon (icon-name face)
  "Return monochrome Nerd Codicon ICON-NAME styled with FACE."
  (cond
   ((fboundp 'geo-codicon)
    (geo-codicon icon-name face))
   ((and (display-graphic-p) (fboundp 'nerd-icons-codicon))
    (nerd-icons-codicon icon-name :face face :v-adjust 0.0))
   (t "")))

(defun geo-prose--card-header (icon-name title)
  "Return tracked uppercase card header with ICON-NAME and TITLE."
  (let* ((hdr-face (geo-prose--face 'geo-card-header 'shadow))
         (icon (geo-prose--icon icon-name hdr-face))
         (tracked (mapconcat #'char-to-string (upcase title) " ")))
    (concat (propertize "  " 'face hdr-face)
            icon
            (propertize (concat (if (string-empty-p icon) "" "  ") tracked "\n")
                        'face hdr-face))))

(defun geo-prose--card-row (icon-name key val &optional col)
  "Return a clean card row with ICON-NAME, KEY, and VAL aligned at COL."
  (let* ((row-face (geo-prose--face 'geo-card-row 'default))
         (key-face (geo-prose--face 'geo-card-key 'shadow))
         (val-face (geo-prose--face 'geo-card-val 'default))
         (align-col (or col 22))
         (icon (geo-prose--icon icon-name key-face))
         (val-str (if (stringp val) val (format "%s" val)))
         (styled-val (if (get-text-property 0 'face val-str)
                         val-str
                       (propertize val-str 'face val-face))))
    (concat (propertize "  " 'face row-face)
            icon
            (propertize (concat (if (string-empty-p icon) "" "  ") key)
                        'face key-face)
            (propertize " " 'display `(space :align-to ,align-col) 'face row-face)
            styled-val
            "\n")))

(defun geo-prose--card-footer ()
  "Return a clean blank-line separator between cards."
  "\n")

(defvar-local geo-prose--last-width nil
  "Last total window width rendered in a prose dashboard buffer.")

(defvar geo-prose--reflowing nil
  "Non-nil while `geo-prose--on-window-size-change' is re-rendering.")

(defvar-local geo-writing-history--data nil
  "Cached `(DAILY . STATS)' plist for dynamic re-rendering of `*Writing History*'.")

(defvar-local geo-writing-report--data nil
  "Cached report plist for dynamic re-rendering of `*Writing Report*'.")

(defun geo-prose--layout (&optional win)
  "Return responsive layout plist for prose dashboards in WIN."
  (let* ((w (or (and (window-live-p win) win)
                (get-buffer-window (current-buffer) 0)
                (selected-window)))
         (win-w (if (window-live-p w) (window-total-width w) (frame-width)))
         (body-w (cond ((>= win-w 128) 98)
                       ((>= win-w 96) 86)
                       (t (max 38 (- win-w 4)))))
         (step (max 12 (/ (- body-w 10) 3)))
         (kpi-cols (list 2 (+ 2 step) (+ 2 (* 2 step))))
         (val-col (if (>= body-w 84) 22 18))
         (word-col (cond ((>= body-w 86) 18)
                         ((>= body-w 56) 14)
                         (t 11)))
         (bar-px (max 70 (min 440 (* 9 (- body-w word-col 11))))))
    (list :win-w win-w
          :body-w body-w
          :kpi-cols kpi-cols
          :bar-px bar-px
          :val-col val-col
          :word-col word-col)))

(defun geo-prose--hero-kpi (items &optional cols)
  "Render a 3-column Hero KPI strip for ITEMS.
Each item in ITEMS is `(VAL-STR COLOR LABEL)' aligned at COLS."
  (let* ((row-face (geo-prose--face 'geo-card-row 'default))
         (key-face (geo-prose--face 'geo-card-key 'shadow))
         (val-face (geo-prose--face 'geo-card-val 'default))
         (cols (or cols (plist-get (geo-prose--layout) :kpi-cols)))
         (row1 "")
         (row2 ""))
    (cl-loop for item in items
             for col in cols
             do (pcase-let ((`(,val ,color ,label) item))
                  (let ((vface (if color
                                   `(:inherit ,val-face :weight bold :height 1.32 :foreground ,color)
                                 `(:inherit ,val-face :weight bold :height 1.32)))
                        (lface `(:inherit ,key-face :height 0.76)))
                    (setq row1 (concat row1
                                       (propertize " " 'display `(space :align-to ,col) 'face row-face)
                                       (propertize val 'face vface))
                          row2 (concat row2
                                       (propertize " " 'display `(space :align-to ,col) 'face row-face)
                                       (propertize label 'face lface))))))
    (concat row1 "\n" row2 "\n\n")))

(defun geo-prose--hide-cursor ()
  "Keep cursor hidden in read-only prose dashboard buffers."
  (setq-local cursor-type nil))

(defvar-keymap geo-writing-history-mode-map
  :parent special-mode-map
  "g" #'geo-writing-history
  "q" #'quit-window
  "<escape>" #'quit-window)

(defun geo-prose--on-window-size-change (frame)
  "Reflow prose report or history when window dimensions change."
  (unless geo-prose--reflowing
    (let ((geo-prose--reflowing t))
      (when (derived-mode-p 'geo-writing-report-mode 'geo-writing-history-mode)
        (let* ((win (get-buffer-window (current-buffer) frame))
               (win-w (and (window-live-p win) (window-total-width win))))
          (when (and win-w (not (eql win-w geo-prose--last-width)))
            (cond
             ((and (derived-mode-p 'geo-writing-history-mode) geo-writing-history--data)
              (geo-writing-history--render win))
             ((and (derived-mode-p 'geo-writing-report-mode) geo-writing-report--data)
              (geo-writing-report--render win)))))))))

(define-derived-mode geo-writing-history-mode special-mode "Writing-History"
  "Major mode for viewing persistent daily writing history."
  (setq-local truncate-lines t
              olivetti-body-width (plist-get (geo-prose--layout) :body-w)
              line-spacing 0.26)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  (when (fboundp 'visual-line-mode)
    (visual-line-mode -1))
  (setq-local truncate-lines t)
  (when (fboundp 'meow-motion-mode)
    (meow-motion-mode 1))
  (setq-local meow-cursor-type-motion '(bar . 0)
              cursor-type nil
              cursor-in-non-selected-windows nil)
  (add-hook 'window-size-change-functions #'geo-prose--on-window-size-change nil t)
  (add-hook 'post-command-hook #'geo-prose--hide-cursor nil t))

(defun geo-writing-history--render (&optional win)
  "Render `*Writing History*' using `geo-writing-history--data' for WIN."
  (when-let* ((data geo-writing-history--data))
    (let* ((layout (geo-prose--layout win))
           (body-w (plist-get layout :body-w))
           (kpi-cols (plist-get layout :kpi-cols))
           (bar-px (plist-get layout :bar-px))
           (val-col (plist-get layout :val-col))
           (daily (plist-get data :daily))
           (stats (plist-get data :stats))
           (key-face (geo-prose--face 'geo-card-key 'shadow))
           (val-face (geo-prose--face 'geo-card-val 'default))
           (sub-face (geo-prose--face 'geo-faded 'shadow))
           (streak (plist-get stats :current-streak))
           (daily-avg (plist-get stats :avg-added))
           (net-total (plist-get stats :total-net))
           (inhibit-read-only t))
      (setq geo-prose--last-width (plist-get layout :win-w))
      (erase-buffer)
      (insert (propertize "Writing History\n" 'face '(:weight bold :height 1.28)))
      (insert (propertize "Persistent Daily Writing Log\n\n" 'face sub-face))
      ;; Hero KPI Card
      (insert (geo-prose--hero-kpi
               (list (list (format "%dd" streak)
                           (when (> streak 0) "#11c777")
                           "STREAK")
                     (list (geo-prose--format-commas daily-avg)
                           nil
                           "DAILY AVG")
                     (list (geo-prose--format-signed-commas net-total)
                           (when (>= net-total 0) "#11c777")
                           "NET WORDS"))
               kpi-cols))
      ;; Card 1: Totals
      (insert (geo-prose--card-header "nf-cod-flame" "TOTALS"))
      (insert (geo-prose--card-row "nf-cod-star_full" "longest"
                                   (format "%d days" (plist-get stats :longest-streak)) val-col))
      (insert (geo-prose--card-row "nf-cod-calendar" "active days"
                                   (format "%d" (plist-get stats :active-days)) val-col))
      (insert (geo-prose--card-row
               "nf-cod-diff" "added / cut"
               (concat
                (propertize (format "+%s" (geo-prose--format-commas (plist-get stats :total-added)))
                            'face `(:inherit ,val-face :foreground "#11c777"))
                (propertize " / " 'face key-face)
                (propertize (format "-%s" (geo-prose--format-commas (plist-get stats :total-deleted)))
                            'face `(:inherit ,val-face :foreground "#ef8386")))
               val-col))
      (insert (geo-prose--card-footer))
      ;; Card 2: Last 14 Days
      (insert (geo-prose--card-header "nf-cod-history" "LAST 14 DAYS"))
      (let* ((recent-days
              (cl-loop for offset from 13 downto 0
                       for dstr = (format-time-string "%Y-%m-%d"
                                                      (time-subtract (current-time)
                                                                     (* offset 86400)))
                       for entry = (cdr (assoc dstr daily))
                       collect (list dstr
                                     (or (nth 0 entry) 0)
                                     (or (nth 1 entry) 0)
                                     (or (nth 2 entry) 0))))
             (max-val (max 1 (apply #'max
                                    (mapcar (lambda (r) (+ (nth 1 r) (nth 2 r)))
                                            recent-days)))))
        (dolist (r recent-days)
          (let* ((dstr (nth 0 r))
                 (added (nth 1 r))
                 (deleted (nth 2 r))
                 (net (nth 3 r))
                 (bar (geo-prose--svg-bar
                       (list (cons (/ (float added) max-val) "#11c777")
                             (cons (/ (float deleted) max-val) "#ef8386"))
                       bar-px 6))
                 (net-str (format "%7s" (geo-prose--format-signed-commas net)))
                 (net-face (if (and (= added 0) (= deleted 0)) key-face val-face)))
            (insert (propertize (format "  %s   " dstr) 'face key-face)
                    bar
                    (propertize (format "   %s" net-str) 'face net-face)
                    "\n"))))
      (insert (geo-prose--card-footer))
      (goto-char (point-min))
      (setq-local olivetti-body-width body-w)
      (when (and (bound-and-true-p olivetti-mode)
                 (fboundp 'olivetti-set-environment))
        (olivetti-set-environment)))))

;;;###autoload
(defun geo-writing-history ()
  "Display persistent daily writing history, streaks, and 14-day chart."
  (interactive)
  (let* ((daily (geo-writing-history--read-daily))
         (stats (geo-writing-history--stats daily))
         (buf (get-buffer-create "*Writing History*")))
    (pop-to-buffer buf)
    (with-current-buffer buf
      (geo-writing-history-mode)
      (setq geo-writing-history--data (list :daily daily :stats stats))
      (geo-writing-history--render (get-buffer-window buf 0))
      (setq-local line-spacing 0.26
                  meow-cursor-type-motion '(bar . 0)
                  cursor-type nil
                  cursor-in-non-selected-windows nil
                  header-line-format
                  (replace-regexp-in-string
                   "%" "%%"
                   (format " Writing History  ·  %d-day streak"
                           (plist-get stats :current-streak))))
      (when (fboundp 'geo-pad-header-line)
        (geo-pad-header-line)))))

;;; Writing Report

(defconst geo-prose--report-stopwords
  '("the" "and" "to" "of" "a" "in" "that" "is" "was" "it" "for" "on"
    "with" "as" "at" "by" "from" "or" "an" "be" "this" "which" "but"
    "not" "are" "were" "been" "have" "has" "had" "do" "does" "did"
    "will" "would" "could" "should" "may" "might" "must" "can" "he"
    "she" "they" "we" "you" "i" "his" "her" "their" "our" "your" "my"
    "him" "them" "us" "me" "its" "who" "whom" "whose" "what" "when"
    "where" "why" "how" "if" "then" "else" "than" "so" "up" "out" "no"
    "yes" "all" "any" "some" "one" "two" "there" "here" "into" "over"
    "after" "before" "about" "through" "while" "during" "until"
    "because" "although" "though" "since" "unless" "into" "onto" "upon")
  "Function stopwords filtered from report frequencies while keeping crutch words.")

(defconst geo-prose--report-stopword-table
  (let ((tbl (make-hash-table :test #'equal)))
    (dolist (w geo-prose--report-stopwords)
      (puthash w t tbl))
    tbl)
  "Hash table of function stopwords for `geo-writing-report'.")

(defun geo-prose--count-syllables (word)
  "Estimate English syllable count for WORD."
  (let ((w (downcase (replace-regexp-in-string "[^a-z]" "" word))))
    (cond
     ((<= (length w) 0) 0)
     ((<= (length w) 3) 1)
     (t
      (let ((count 0)
            (pos 0))
        (while (string-match "[aeiouy]+" w pos)
          (cl-incf count)
          (setq pos (match-end 0)))
        (when (and (string-suffix-p "e" w)
                   (not (string-match-p "[^aeiouy]le\\'" w)))
          (cl-decf count))
        (max 1 count))))))

(defun geo-prose--extract-prose-text ()
  "Return prose-only text of the current buffer."
  (save-match-data
    (let ((src (current-buffer))
          (beg (point-min))
          (end (point-max)))
      (with-temp-buffer
        (insert-buffer-substring src beg end)
        (goto-char (point-min))
        (while (re-search-forward "^[ \t]*#\\+begin_src\\b" nil t)
          (let ((bs (line-beginning-position)))
            (if (re-search-forward "^[ \t]*#\\+end_src\\b.*$" nil t)
                (delete-region bs (min (point-max) (1+ (line-end-position))))
              (delete-region bs (point-max)))))
        (goto-char (point-min))
        (let ((case-fold-search t))
          (while (re-search-forward "^[ \t]*:\\(?:PROPERTIES\\|LOGBOOK\\):[ \t]*$" nil t)
            (let ((ds (line-beginning-position)))
              (if (re-search-forward "^[ \t]*:END:[ \t]*$" nil t)
                  (delete-region ds (min (point-max) (1+ (line-end-position))))
                (delete-region ds (point-max))))))
        (goto-char (point-min))
        (delete-matching-lines "^[ \t]*#\\(?:\\+\\|[ \t]\\|$\\)")
        (goto-char (point-min))
        (while (re-search-forward "\\[\\[[^][]*\\]\\[\\([^][]*\\)\\]\\]" nil t)
          (replace-match "\\1" t nil))
        (goto-char (point-min))
        (while (re-search-forward "\\[\\[[^][]*\\]\\]" nil t)
          (replace-match "" t nil))
        (buffer-string)))))

(defun geo-prose--collect-report-text (whole-novel)
  "Return `(TITLE . TEXT)' for the current buffer or WHOLE-NOVEL."
  (let ((root (and whole-novel (fboundp 'geo-novel-root) (geo-novel-root))))
    (if (not root)
        (cons (buffer-name) (geo-prose--extract-prose-text))
      (let* ((title (file-name-nondirectory (directory-file-name root)))
             (files (if (fboundp 'binder-read)
                        (progn
                          (require 'binder)
                          (let ((binder-project-directory root))
                            (delq nil
                                  (mapcar (lambda (item)
                                            (let ((p (expand-file-name (car item) root)))
                                              (and (file-regular-p p) p)))
                                          (binder-read t)))))
                      (directory-files-recursively root "\\.\\(?:org\\|md\\)\\'")))
             (chunks nil))
        (dolist (f files)
          (with-temp-buffer
            (insert-file-contents f)
            (push (geo-prose--extract-prose-text) chunks)))
        (cons (format "%s (Novel)" title)
              (string-join (nreverse chunks) "\n\n"))))))

(defun geo-prose--analyze-text (text)
  "Compute readability, structure, and frequency metrics for prose TEXT."
  (let ((words 0)
        (syllables 0)
        (sentences 0)
        (paragraphs 0)
        (vocab (make-hash-table :test #'equal))
        (freq (make-hash-table :test #'equal)))
    (with-temp-buffer
      (insert text)
      ;; Paragraphs: non-empty blocks separated by blank lines.
      (goto-char (point-min))
      (while (re-search-forward "\\(?:\\`\\|\n[ \t]*\n\\)[ \t]*[^ \t\n]" nil t)
        (cl-incf paragraphs))
      ;; Sentences.
      (goto-char (point-min))
      (while (re-search-forward "[.!?]+\\(?:[ \t\n\"'”’)]\\|\\'\\)" nil t)
        (cl-incf sentences))
      ;; Words, syllables, vocabulary, frequencies.
      (goto-char (point-min))
      (while (re-search-forward "\\b[A-Za-z]+\\(?:'[A-Za-z]+\\)?\\b" nil t)
        (let* ((raw (match-string-no-properties 0))
               (w (downcase raw)))
          (cl-incf words)
          (cl-incf syllables (geo-prose--count-syllables w))
          (puthash w t vocab)
          (unless (gethash w geo-prose--report-stopword-table)
            (puthash w (1+ (or (gethash w freq) 0)) freq)))))
    (let* ((sent-count (max 1 sentences))
           (word-count (max 1 words))
           (avg-sent (/ (float words) sent-count))
           (fk-grade (+ (* 0.39 avg-sent)
                        (* 11.8 (/ (float syllables) word-count))
                        -15.59))
           (freq-list nil))
      (maphash (lambda (k v) (push (cons k v) freq-list)) freq)
      (setq freq-list (sort freq-list (lambda (a b) (> (cdr a) (cdr b)))))
      (list :words words
            :pages (/ words 250.0)
            :read-min (max 1 (round (/ words 250.0)))
            :sentences sentences
            :paragraphs paragraphs
            :avg-sentence avg-sent
            :unique (hash-table-count vocab)
            :vocab-pct (* 100.0 (/ (float (hash-table-count vocab)) word-count))
            :fk-grade fk-grade
            :top-words (cl-subseq freq-list 0 (min 20 (length freq-list)))))))

(defvar-keymap geo-writing-report-mode-map
  :parent special-mode-map
  "g" (lambda () (interactive)
        (when-let* ((src (plist-get geo-writing-report--data :source-buf))
                    ((buffer-live-p src)))
          (let ((whole (plist-get geo-writing-report--data :whole-novel)))
            (with-current-buffer src
              (geo-writing-report whole)))))
  "q" #'quit-window
  "<escape>" #'quit-window)

(define-derived-mode geo-writing-report-mode special-mode "Writing-Report"
  "Major mode for viewing buffer or novel prose reports."
  (setq-local truncate-lines t
              olivetti-body-width (plist-get (geo-prose--layout) :body-w)
              line-spacing 0.26)
  (when (fboundp 'olivetti-mode)
    (olivetti-mode 1))
  (when (fboundp 'visual-line-mode)
    (visual-line-mode -1))
  (setq-local truncate-lines t)
  (when (fboundp 'meow-motion-mode)
    (meow-motion-mode 1))
  (setq-local meow-cursor-type-motion '(bar . 0)
              cursor-type nil
              cursor-in-non-selected-windows nil)
  (add-hook 'window-size-change-functions #'geo-prose--on-window-size-change nil t)
  (add-hook 'post-command-hook #'geo-prose--hide-cursor nil t))

(defun geo-writing-report--render (&optional win)
  "Render `*Writing Report*' using `geo-writing-report--data' for WIN."
  (when-let* ((data geo-writing-report--data))
    (let* ((layout (geo-prose--layout win))
           (body-w (plist-get layout :body-w))
           (kpi-cols (plist-get layout :kpi-cols))
           (bar-px (plist-get layout :bar-px))
           (val-col (plist-get layout :val-col))
           (word-col (plist-get layout :word-col))
           (title (plist-get data :title))
           (m (plist-get data :metrics))
           (words (plist-get m :words))
           (goal (plist-get data :goal))
           (progress (plist-get data :progress))
           (all-top (plist-get m :top-words))
           (top (cl-subseq all-top 0 (min 12 (length all-top))))
           (max-f (if top (max 1 (cdar top)) 1))
           (key-face (geo-prose--face 'geo-card-key 'shadow))
           (val-face (geo-prose--face 'geo-card-val 'default))
           (sub-face (geo-prose--face 'geo-faded 'shadow))
           (inhibit-read-only t))
      (setq geo-prose--last-width (plist-get layout :win-w))
      (erase-buffer)
      (insert (propertize "Writing Report\n" 'face '(:weight bold :height 1.28)))
      (insert (propertize (format "%s\n\n" title) 'face sub-face))
      ;; Hero KPI Card
      (insert (geo-prose--hero-kpi
               (list (list (geo-prose--format-commas words) nil "WORDS")
                     (list (format "%.1f pp" (plist-get m :pages)) nil "PAGES")
                     (list (format "%.1f" (plist-get m :fk-grade)) nil "FK GRADE"))
               kpi-cols))
      ;; Card 1: Details
      (insert (geo-prose--card-header "nf-cod-graph" "DETAILS"))
      (insert (geo-prose--card-row "nf-cod-watch" "read time"
                                   (format "~%d min (250 wpm)" (plist-get m :read-min)) val-col))
      (insert (geo-prose--card-row "nf-cod-list_unordered" "structure"
                                   (format "%s sent  ·  %s para"
                                           (geo-prose--format-commas (plist-get m :sentences))
                                           (geo-prose--format-commas (plist-get m :paragraphs)))
                                   val-col))
      (insert (geo-prose--card-row "nf-cod-dash" "avg sent"
                                   (format "%.1f words" (plist-get m :avg-sentence)) val-col))
      (insert (geo-prose--card-row "nf-cod-symbol_keyword" "vocabulary"
                                   (format "%s unique (%.1f%%)"
                                           (geo-prose--format-commas (plist-get m :unique))
                                           (plist-get m :vocab-pct))
                                   val-col))
      (when goal
        (let* ((pct (* 100.0 (/ (float progress) (max 1 goal))))
               (goal-bar (geo-prose--svg-bar
                          (list (cons (/ (float progress) (max 1 goal)) "#11c777"))
                          (max 100 (/ bar-px 2)) 6)))
          (insert (geo-prose--card-row
                   "nf-cod-milestone" "session goal"
                   (concat
                    (propertize (format "%s / %s (%.0f%%)  "
                                        (geo-prose--format-signed-commas progress)
                                        (geo-prose--format-commas goal)
                                        pct)
                                'face val-face)
                    goal-bar)
                   val-col))))
      (insert (geo-prose--card-footer))
      ;; Card 2: Top Content Words
      (insert (geo-prose--card-header "nf-cod-list_selection" "TOP CONTENT WORDS"))
      (dolist (pair top)
        (let* ((w (car pair))
               (cnt (cdr pair))
               (bar (geo-prose--svg-bar
                     (list (cons (/ (float cnt) max-f) "#79a8ff"))
                     bar-px 6)))
          (insert (propertize (format (format "  %%-%ds  " word-col)
                                      (truncate-string-to-width w word-col nil nil "…"))
                              'face key-face)
                  bar
                  (propertize (format "  %4d" cnt) 'face val-face)
                  "\n")))
      (insert (geo-prose--card-footer))
      (goto-char (point-min))
      (setq-local olivetti-body-width body-w)
      (when (and (bound-and-true-p olivetti-mode)
                 (fboundp 'olivetti-set-environment))
        (olivetti-set-environment)))))

;;;###autoload
(defun geo-writing-report (&optional whole-novel)
  "Show a prose report for the current buffer, or WHOLE-NOVEL with `C-u'."
  (interactive "P")
  (pcase-let* ((src-buf (current-buffer))
               (`(,title . ,text) (geo-prose--collect-report-text whole-novel))
               (m (geo-prose--analyze-text text))
               (words (plist-get m :words))
               (goal (bound-and-true-p geo-word-goal))
               (progress (or (bound-and-true-p geo-word-progress) 0))
               (buf (get-buffer-create "*Writing Report*")))
    (pop-to-buffer buf)
    (with-current-buffer buf
      (geo-writing-report-mode)
      (setq geo-writing-report--data
            (list :title title
                  :metrics m
                  :goal goal
                  :progress progress
                  :whole-novel whole-novel
                  :source-buf src-buf))
      (geo-writing-report--render (get-buffer-window buf 0))
      (setq-local line-spacing 0.26
                  meow-cursor-type-motion '(bar . 0)
                  cursor-type nil
                  cursor-in-non-selected-windows nil
                  header-line-format
                  (replace-regexp-in-string
                   "%" "%%"
                   (format " Writing Report: %s  ·  %s words"
                           title (geo-prose--format-commas words))))
      (when (fboundp 'geo-pad-header-line)
        (geo-pad-header-line)))))

(provide 'prose)
;;; prose.el ends here
