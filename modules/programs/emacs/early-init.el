;;; early-init.el -*- lexical-binding: t -*-

(defvar geo--file-name-handler-alist file-name-handler-alist)
(setq gc-cons-threshold most-positive-fixnum
      file-name-handler-alist nil
      package-archives nil
      package-quickstart nil
      inhibit-startup-message t
      inhibit-startup-echo-area-message user-login-name
      frame-inhibit-implied-resize t
      frame-resize-pixelwise t
      frame-title-format '("%b — GeoMacs")
      icon-title-format frame-title-format)
(add-hook 'emacs-startup-hook
          (lambda ()
            (setq gc-cons-threshold (* 64 1024 1024)
                  file-name-handler-alist (append geo--file-name-handler-alist
                                                  file-name-handler-alist))))
(unless (boundp 'geo-font)
  (load (expand-file-name "paths.el" user-emacs-directory) nil t))
(when (and (boundp 'geo-package-quickstart-file)
           (file-readable-p geo-package-quickstart-file))
  (setq package-quickstart t
        package-quickstart-file geo-package-quickstart-file))
(menu-bar-mode -1)
(tool-bar-mode -1)
(scroll-bar-mode -1)
(add-to-list 'default-frame-alist `(font . ,(format "%s-%s" geo-font geo-font-size)))
(setq-default mode-line-format nil)
