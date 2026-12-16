;;; readers.el -*- lexical-binding: t -*-

(defun deus-pdf-setup ()
  "Configure clean dark rendering inside `pdf-view-mode'."
  (setq-local cursor-type nil)
  (pdf-view-midnight-minor-mode 1))

(use-package pdf-tools
  :mode ("\\.[pP][dD][fF]\\'" . pdf-view-mode)
  :magic ("%PDF" . pdf-view-mode)
  :custom
  (pdf-view-display-size 'fit-width)
  (pdf-view-use-scaling t)
  (pdf-view-use-imagemagick nil)
  (pdf-annot-activate-created-annotations t)
  :hook (pdf-view-mode . deus-pdf-setup)
  :config
  (pdf-tools-install-noverify)
  (keymap-set pdf-view-mode-map "C-s" #'isearch-forward))

(use-package saveplace-pdf-view
  :after pdf-tools
  :demand t)

(defun deus-nov-setup ()
  "Render EPUB prose in `deus-font' (Lilex) at slightly larger reading scale."
  (face-remap-add-relative 'variable-pitch :family deus-font :height 1.08))

(use-package nov
  :mode ("\\.epub\\'" . nov-mode)
  :custom
  (nov-text-width 80)
  (nov-save-place-file (deus-state-file "nov-places"))
  :hook (nov-mode . deus-nov-setup))

(defun deus-csv-setup ()
  "Align columns cleanly in CSV/TSV buffers under 2 MiB."
  (when (and (derived-mode-p 'csv-mode)
             (not (derived-mode-p 'deus-sheet-mode)))
    (setq-local truncate-lines t)
    (csv-guess-set-separator)
    (when (< (buffer-size) (* 2 1024 1024))
      (csv-align-mode 1))))

(use-package csv-mode
  :mode ("\\.[CcTt][Ss][Vv]\\'" . csv-mode)
  :custom
  (csv-align-padding 2)
  :hook (csv-mode . deus-csv-setup))

(defvar-local deus-sheet-file nil
  "Path to the spreadsheet file backing this `deus-sheet-mode' buffer.")
(defvar-local deus-sheet-names nil
  "List of sheet names in `deus-sheet-file'.")
(defvar-local deus-sheet-current nil
  "Currently displayed sheet name in this `deus-sheet-mode' buffer.")
(defvar-local deus-sheet-header-overlay nil
  "Header row highlight overlay in this `deus-sheet-mode' buffer.")

(defun deus-sheet--list-sheets (file)
  "Return the list of sheet names in FILE via `deus-sheet'."
  (with-temp-buffer
    (let ((status (call-process "deus-sheet" nil (list (current-buffer) nil) nil
                                "--list" (expand-file-name file))))
      (when (zerop status)
        (split-string (buffer-string) "\n" t)))))

(defun deus-sheet--render (&optional sheet)
  "Render SHEET (or the current/first sheet) from `deus-sheet-file'."
  (unless (and deus-sheet-file (file-readable-p deus-sheet-file))
    (user-error "Spreadsheet file is missing or unreadable"))
  (unless deus-sheet-names
    (setq deus-sheet-names (deus-sheet--list-sheets deus-sheet-file)))
  (let* ((target (or sheet deus-sheet-current (car deus-sheet-names)))
         (inhibit-read-only t)
         (errfile (make-temp-file "deus-sheet-err"))
         status)
    (unless target
      (delete-file errfile)
      (user-error "No sheets found in %s" (file-name-nondirectory deus-sheet-file)))
    (unwind-protect
        (progn
          (when (bound-and-true-p csv-align-mode)
            (csv-align-mode -1))
          (erase-buffer)
          (set-buffer-multibyte t)
          (setq status (call-process "deus-sheet" nil (list t errfile) nil
                                     "--sheet" target (expand-file-name deus-sheet-file)))
          (unless (zerop status)
            (let ((err (with-temp-buffer
                         (insert-file-contents errfile)
                         (string-trim (buffer-string)))))
              (error "%s" (if (string-empty-p err) "deus-sheet failed" err)))))
      (ignore-errors (delete-file errfile)))
    (setq deus-sheet-current target)
    (setq-local csv-separators '(",")
                truncate-lines t)
    (when (< (buffer-size) (* 2 1024 1024))
      (csv-align-mode 1))
    (when (overlayp deus-sheet-header-overlay)
      (delete-overlay deus-sheet-header-overlay))
    (unless (= (point-min) (point-max))
      (let ((ov (make-overlay (point-min) (save-excursion (goto-char (point-min)) (line-end-position)))))
        (overlay-put ov 'face 'deus-strong)
        (setq deus-sheet-header-overlay ov)))
    (goto-char (point-min))
    (set-buffer-modified-p nil)
    (force-mode-line-update)))

(defun deus-sheet-select-sheet (sheet)
  "Switch the displayed spreadsheet to SHEET."
  (interactive
   (let ((sheets (or deus-sheet-names
                     (and deus-sheet-file (deus-sheet--list-sheets deus-sheet-file)))))
     (unless sheets
       (user-error "No sheets available"))
     (list (completing-read "Sheet: " sheets nil t))))
  (deus-sheet--render sheet))

(defun deus-sheet-next-sheet (&optional step)
  "Switch to the next sheet (or STEP sheets forward) in this workbook."
  (interactive "p")
  (when (> (length deus-sheet-names) 1)
    (let* ((idx (or (cl-position deus-sheet-current deus-sheet-names :test #'equal) 0))
           (next (mod (+ idx (or step 1)) (length deus-sheet-names))))
      (deus-sheet--render (nth next deus-sheet-names)))))

(defun deus-sheet-prev-sheet (&optional step)
  "Switch to the previous sheet (or STEP sheets backward) in this workbook."
  (interactive "p")
  (deus-sheet-next-sheet (- (or step 1))))

(defun deus-sheet-refresh (&rest _)
  "Reload sheet names and re-render the current sheet from disk."
  (interactive)
  (when deus-sheet-file
    (setq deus-sheet-names (deus-sheet--list-sheets deus-sheet-file))
    (deus-sheet--render deus-sheet-current)))

(defvar deus-sheet-mode-map
  (let ((map (make-sparse-keymap)))
    (keymap-set map "s" #'deus-sheet-select-sheet)
    (keymap-set map "]" #'deus-sheet-next-sheet)
    (keymap-set map "[" #'deus-sheet-prev-sheet)
    (keymap-set map "g" #'deus-sheet-refresh)
    (keymap-set map "q" #'quit-window)
    map)
  "Keymap for `deus-sheet-mode'.")

(define-derived-mode deus-sheet-mode csv-mode "Sheet"
  "Read-only aligned table viewer for `.xlsx', `.xlsm', `.xls', and `.ods' files."
  :interactive nil
  (let ((file (or deus-sheet-file buffer-file-name)))
    (when file
      (setq deus-sheet-file file
            buffer-file-name nil))
    (auto-save-mode -1)
    (setq-local revert-buffer-function #'deus-sheet-refresh)
    (when deus-sheet-file
      (deus-sheet--render))
    (read-only-mode 1)
    (set-buffer-modified-p nil)))

(add-to-list 'auto-mode-alist '("\\.\\(?:xlsx\\|xlsm\\|xls\\|ods\\)\\'" . deus-sheet-mode))

(defun deus-sqlite-view-file ()
  "Open a SQLite 3 database file directly in `sqlite-mode'."
  (require 'sqlite-mode)
  (if (and buffer-file-name (sqlite-available-p) (not (file-remote-p buffer-file-name)))
      (let ((file buffer-file-name))
        (setq buffer-file-name nil)
        (rename-buffer (generate-new-buffer-name
                        (format "*SQLite %s*" (file-name-nondirectory file))))
        (let ((inhibit-read-only t))
          (erase-buffer)
          (set-buffer-multibyte t))
        (sqlite-mode)
        (setq-local sqlite--db (sqlite-open file))
        (unless (sqlitep sqlite--db)
          (error "`sqlite-open' failed on %s" file))
        (add-hook 'kill-buffer-hook
                  (lambda ()
                    (when (sqlitep sqlite--db)
                      (sqlite-close sqlite--db)))
                  nil t)
        (sqlite-mode-list-tables)
        (set-buffer-modified-p nil)
        (goto-char (point-min)))
    (normal-mode)))

(add-to-list 'magic-mode-alist '("\\`SQLite format 3\000" . deus-sqlite-view-file))

(use-package sqlite-mode-extras
  :after sqlite-mode
  :bind (:map sqlite-mode-map
         ("n" . next-line)
         ("p" . previous-line)
         ("b" . sqlite-mode-extras-backtab-dwim)
         ("f" . sqlite-mode-extras-tab-dwim)
         ("<tab>" . sqlite-mode-extras-tab-dwim)
         ("<backtab>" . sqlite-mode-extras-backtab-dwim)
         ("RET" . sqlite-mode-extras-ret-dwim)
         ("+" . sqlite-mode-extras-add-row)
         ("D" . sqlite-mode-extras-delete-row-dwim)
         ("DEL" . sqlite-mode-extras-delete-row-dwim)
         ("C" . sqlite-mode-extras-compose-and-execute)
         ("E" . sqlite-mode-extras-execute)
         ("S" . sqlite-mode-extras-execute-and-display-select-query)
         ("g" . sqlite-mode-extras-refresh)))
