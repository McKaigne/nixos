;;; init.el -*- lexical-binding: t -*-

(defvar geo-config-directory
  (file-name-directory (or load-file-name user-init-file)))
(unless (boundp 'geo-font)
  (load (expand-file-name "paths.el" geo-config-directory) nil t))

(dolist (file '(core ui geoline editing completion dev notes gtd tools readers feeds keys))
  (load (expand-file-name (format "lisp/%s.el" file) geo-config-directory) nil t))
