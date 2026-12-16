;;; init.el -*- lexical-binding: t -*-

(defvar deus-config-directory
  (file-name-directory (or load-file-name user-init-file)))
(load (expand-file-name "paths.el" deus-config-directory) nil t)

(dolist (file '(core ui deus-line editing completion dev notes writing tools readers keys))
  (load (expand-file-name (format "lisp/%s.el" file) deus-config-directory) nil t))
