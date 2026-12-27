;;; gen-keybindings.el --- Generate `* Leader (SPC)` in keybindings.org -*- lexical-binding: t; -*-

;;; Commentary:
;; Reads `lisp/keys.el' natively with Elisp `read' and regenerates the
;; `* Leader (SPC)' section of `org/keybindings.org', keeping all hand-written
;; sections above it verbatim.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defun geo-gen--unwrap-quote (form)
  "Unwrap a single `(quote X)' wrapper from FORM."
  (if (and (consp form) (eq (car form) 'quote) (consp (cdr form)))
      (cadr form)
    form))

(defun geo-gen-parse-keys-el (path)
  "Parse `keys.el' at PATH, returning `(MENUS . KEYMAPS)' alists."
  (let (menus keymaps)
    (with-temp-buffer
      (insert-file-contents path)
      (goto-char (point-min))
      (condition-case nil
          (while t
            (let ((form (read (current-buffer))))
              (when (consp form)
                (pcase (car form)
                  ('geo-define-menu
                   (let* ((name (cadr form))
                          (items (mapcar (lambda (b)
                                           (pcase-let ((`(,k ,l ,d) b))
                                             (list k l d)))
                                         (cddr form))))
                     (setf (alist-get name menus) items)))
                  ('geo-define-keys
                   (let* ((map (cadr form))
                          (items (mapcar (lambda (b)
                                           (pcase-let ((`(,k ,l ,d) (geo-gen--unwrap-quote b)))
                                             (list k l d)))
                                         (cddr form)))
                          (existing (alist-get map keymaps)))
                     (setf (alist-get map keymaps) (append existing items))))))))
        (end-of-file nil)))
    (cons menus keymaps)))

(defun geo-gen--fmt-key (seq)
  "Format key sequence SEQ in Org verbatim syntax (using =...= if it contains ~)."
  (if (string-search "~" seq)
      (format "=%s=" seq)
    (format "~%s~" seq)))

(defun geo-gen--render-table (rows)
  "Render ROWS of `(KEY ACTION COMMAND)' as an aligned Org table."
  (let* ((w1 (max 3 (apply #'max (mapcar (lambda (r) (length (nth 0 r))) rows))))
         (w2 (max 6 (apply #'max (mapcar (lambda (r) (length (nth 1 r))) rows))))
         (w3 (max 7 (apply #'max (mapcar (lambda (r) (length (nth 2 r))) rows))))
         (fmt (format "| %%-%ds | %%-%ds | %%-%ds |" w1 w2 w3))
         (sep (format "|-%s-+-%s-+-%s-|"
                      (make-string w1 ?-)
                      (make-string w2 ?-)
                      (make-string w3 ?-))))
    (concat (format fmt "Key" "Action" "Command") "\n"
            sep "\n"
            (mapconcat (lambda (r) (format fmt (nth 0 r) (nth 1 r) (nth 2 r)))
                       rows "\n")
            "\n")))

(defun geo-gen--menu-section (prefix name label menus &optional level)
  "Render a submenu heading and table for NAME under PREFIX."
  (let* ((lvl (or level 2))
         (stars (make-string lvl ?*))
         (items (alist-get name menus))
         (submenus nil)
         (rows (mapcar
                (lambda (item)
                  (pcase-let ((`(,k ,l ,d) item))
                    (let ((full (concat prefix " " k)))
                      (if (assq d menus)
                          (progn
                            (push (list full d l) submenus)
                            (list (geo-gen--fmt-key full)
                                  (if (string-prefix-p "+" l) l (concat "+" l))
                                  "/menu below/"))
                        (list (geo-gen--fmt-key full)
                              l
                              (format "~%s~" d))))))
                items)))
    (concat stars " " (geo-gen--fmt-key prefix) " " label "\n\n"
            (geo-gen--render-table rows)
            (mapconcat (lambda (sub)
                         (pcase-let ((`(,sub-prefix ,sub-name ,sub-label) sub))
                           (concat "\n" (geo-gen--menu-section
                                         sub-prefix sub-name sub-label menus (1+ lvl)))))
                       (nreverse submenus)
                       ""))))

(defun geo-gen-render-leader (keys-el)
  "Return the full `* Leader (SPC)' Org section generated from KEYS-EL."
  (pcase-let* ((`(,menus . ,keymaps) (geo-gen-parse-keys-el keys-el))
               (leader (alist-get 'mode-specific-map keymaps))
               (submenus nil)
               (rows (mapcar
                      (lambda (item)
                        (pcase-let ((`(,k ,l ,d) item))
                          (let ((full (concat "SPC " k)))
                            (if (assq d menus)
                                (progn
                                  (push (list full d l) submenus)
                                  (list (geo-gen--fmt-key full)
                                        (if (string-prefix-p "+" l) l (concat "+" l))
                                        "/menu below/"))
                              (list (geo-gen--fmt-key full)
                                    l
                                    (format "~%s~" d))))))
                      leader)))
    (concat "* Leader (SPC)\n\n"
            (geo-gen--render-table rows)
            (mapconcat (lambda (sub)
                         (pcase-let ((`(,sub-prefix ,sub-name ,sub-label) sub))
                           (concat "\n" (geo-gen--menu-section
                                         sub-prefix sub-name sub-label menus 2))))
                       (nreverse submenus)
                       ""))))

(defun geo-gen-update-org (keys-el org-file)
  "Replace the `* Leader (SPC)' section in ORG-FILE from KEYS-EL."
  (let* ((generated (geo-gen-render-leader keys-el))
         (orig (with-temp-buffer
                 (insert-file-contents org-file)
                 (buffer-string)))
         (marker (string-search "* Leader (SPC)" orig)))
    (unless marker
      (error "Missing `* Leader (SPC)' heading in %s" org-file))
    (with-temp-file org-file
      (insert (substring orig 0 marker) generated))))

(defvar geo-gen-library-only nil
  "When non-nil, suppress CLI execution when loading `gen-keybindings.el'.")

(when (and noninteractive
           (not geo-gen-library-only)
           (string-match-p "gen-keybindings\\.el\\'" (or load-file-name "")))
  (let ((args (cdr (member "--" command-line-args))))
    (if (= (length args) 2)
        (progn
          (geo-gen-update-org (nth 0 args) (nth 1 args))
          (princ (format "Updated %s from %s\n" (nth 1 args) (nth 0 args))))
      (princ "Usage: emacs --batch -Q --script gen-keybindings.el -- <keys.el> <keybindings.org>\n")
      (kill-emacs 1))))

(provide 'gen-keybindings)
;;; gen-keybindings.el ends here
