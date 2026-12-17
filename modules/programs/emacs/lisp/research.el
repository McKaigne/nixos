;;; research.el -*- lexical-binding: t -*-

;;; Bibliography & Citation Paths

(defvar geo-bib-file (geo-org-file "references.bib")
  "Primary BibTeX bibliography shared across Org-cite, Citar, and Biblio.")

(defvar geo-papers-dir (expand-file-name "~/library/papers/")
  "Directory storing downloaded research PDFs for Citar and Biblio.")

;;; Org-cite & Citeproc

(use-package oc
  :after org
  :custom
  (org-cite-global-bibliography (list geo-bib-file))
  (org-cite-insert-processor 'citar)
  (org-cite-follow-processor 'citar)
  (org-cite-activate-processor 'citar)
  (org-cite-export-processors '((latex biblatex) (t csl))))

(use-package citeproc
  :defer t)

;;; Citar & Org-roam Integration

(use-package citar
  :commands (citar-insert-citation citar-open citar-open-notes)
  :custom
  (citar-bibliography (list geo-bib-file))
  (citar-library-paths (list geo-papers-dir))
  (citar-notes-paths (list (geo-org-file "roam/")))
  (citar-at-point-function 'embark-act)
  :config
  (when (require 'nerd-icons nil t)
    ;; Single-cell `Symbols Nerd Font Mono' icons keep completion columns aligned.
    (setq citar-indicators
          (list
           (citar-indicator-create
            :symbol (nerd-icons-codicon "nf-cod-file_pdf" :face 'nerd-icons-red :v-adjust 0.0)
            :function #'citar-has-files
            :padding " "
            :emptysymbol " "
            :tag "has:files")
           (citar-indicator-create
            :symbol (nerd-icons-codicon "nf-cod-link_external" :face 'nerd-icons-lcyan :v-adjust 0.0)
            :function #'citar-has-links
            :padding " "
            :emptysymbol " "
            :tag "has:links")
           (citar-indicator-create
            :symbol (nerd-icons-codicon "nf-cod-note" :face 'nerd-icons-silver :v-adjust 0.0)
            :function #'citar-has-notes
            :padding " "
            :emptysymbol " "
            :tag "has:notes")
           (citar-indicator-create
            :symbol (nerd-icons-codicon "nf-cod-references" :face 'nerd-icons-green :v-adjust 0.0)
            :function #'citar-is-cited
            :padding " "
            :emptysymbol " "
            :tag "is:cited")))))

(use-package citar-org-roam
  :after (citar org-roam)
  :demand t
  :custom
  (citar-org-roam-note-title-template "${author} (${year}) — ${title}")
  ;; Reuse `notes.el' literature template (`"l"`) when creating reference Zettels.
  (citar-org-roam-capture-template-key "l")
  :config
  (citar-org-roam-mode 1))

(use-package citar-embark
  :after (citar embark)
  :demand t
  :config
  (citar-embark-mode 1))

(defun geo-bib-refresh ()
  "Clear Citar's bibliography cache and reload active bibliography entries."
  (interactive)
  (require 'citar)
  (when (and (boundp 'citar-cache--bibliographies)
             (hash-table-p citar-cache--bibliographies))
    (clrhash citar-cache--bibliographies))
  (let ((entries (citar-get-entries)))
    (when (called-interactively-p 'interactive)
      (message "Refreshed bibliography (%d entries)" (hash-table-count entries)))
    entries))

;;; Literature Lookup (Biblio)

(defun geo-biblio-append-to-bib ()
  "Append the selected Biblio entry's BibTeX to `geo-bib-file' and refresh Citar."
  (interactive)
  (require 'biblio)
  (biblio--selection-forward-bibtex
   (lambda (bibtex _entry)
     (let* ((cleaned (string-trim bibtex))
            (key (when (string-match "\\`@[[:alpha:]]+[[:space:]]*{\\([^,\n}]+\\)" cleaned)
                   (match-string 1 cleaned)))
            (duplicate nil))
       (make-directory (file-name-directory geo-bib-file) t)
       (with-current-buffer (find-file-noselect geo-bib-file)
         (save-excursion
           (goto-char (point-min))
           (when (and key
                      (re-search-forward
                       (concat "^@[[:alpha:]]+[[:space:]]*{" (regexp-quote key) "[ \t]*,")
                       nil t))
             (setq duplicate t)))
         (unless duplicate
           (save-excursion
             (goto-char (point-max))
             (unless (bobp)
               (unless (bolp) (insert "\n"))
               (unless (looking-back "\n\n" (max (point-min) (- (point) 2)))
                 (insert "\n")))
             (insert cleaned "\n"))
           (save-buffer)))
       (if duplicate
           (message "BibTeX entry %s already exists in %s" key (abbreviate-file-name geo-bib-file))
         (when (featurep 'citar)
           (geo-bib-refresh))
         (message "Appended %s to %s" (or key "BibTeX entry") (abbreviate-file-name geo-bib-file)))))))

(use-package biblio
  :commands (biblio-lookup biblio-doi-insert-bibtex biblio-arxiv-lookup
                           biblio-crossref-lookup geo-biblio-append-to-bib)
  :custom
  (biblio-download-directory geo-papers-dir)
  (biblio-bibtex-use-autokey t)
  :config
  (keymap-set biblio-selection-mode-map "a" #'geo-biblio-append-to-bib))

;;; PDF Annotation (Org-noter)

(use-package org-noter
  :commands org-noter
  :custom
  (org-noter-notes-search-path (list (geo-org-file "roam/")))
  (org-noter-always-create-frame nil)
  (org-noter-kill-frame-at-session-end nil)
  (org-noter-doc-split-fraction '(0.55 . 0.45))
  (org-noter-auto-save-last-location t))

;;; LaTeX & AUCTeX

(use-package tex
  :defer t
  :custom
  (TeX-auto-save t)
  (TeX-parse-self t)
  (TeX-engine 'luatex)
  (TeX-PDF-mode t)
  (TeX-view-program-selection '((output-pdf "PDF Tools")))
  :config
  (TeX-source-correlate-mode 1)
  (add-hook 'TeX-after-compilation-finished-functions #'TeX-revert-document-buffer))

(use-package ox-latex
  :after ox
  :custom
  (org-latex-compiler "lualatex")
  (org-latex-pdf-process
   '("latexmk -f -pdf -%latex -interaction=nonstopmode -output-directory=%o %f"))
  (org-latex-src-block-backend 'listings)
  (org-latex-packages-alist
   '(("" "booktabs")
     ("" "microtype")
     ("" "amsmath")
     ("" "amssymb")
     ("" "hyperref"))))

;;; Typst

(use-package typst-ts-mode
  :mode "\\.typ\\'"
  :custom
  (typst-ts-watch-options '("--open")))

(use-package ox-typst
  :after ox)
