;; -*- lexical-binding: t; -*-
;;; Startup

(setq inhibit-startup-message t
      initial-scratch-message nil)

(when (eq system-type 'darwin)
  (setq ns-option-modifier 'meta
        ns-right-option-modifier 'none)
  (when (display-graphic-p)
    (set-fontset-font "fontset-default" 'unicode "Apple Color Emoji" nil 'prepend)))
;;; Packages

(defun sane-package-management (packages)
  "Install each package in PACKAGES with `straight-use-package'."
  (dolist (package packages)
    (straight-use-package package)))

(setq ld-pkg-list
      '((eat :type git
             :host codeberg
             :repo "akib/emacs-eat"
             :files ("*.el"
                     ("term" "term/*.el")
                     "*.texi"
                     "*.ti"
                     ("terminfo/e" "terminfo/e/*")
                     ("terminfo/65" "terminfo/65/*")
                     ("integration" "integration/*")
                     (:exclude ".dir-locals.el" "*-tests.el")))
        magit
        which-key
        pulsar
        ivy
        highlight-indent-guides
        company
        catppuccin-theme
        supersonic
        bible-gateway
        emms
        hackernews
        gptel
        gptel-agent))

(defvar bootstrap-version)
(let ((bootstrap-file
       (expand-file-name
        "straight/repos/straight.el/bootstrap.el"
        (or (bound-and-true-p straight-base-dir)
            user-emacs-directory)))
      (bootstrap-version 7))
  (unless (file-exists-p bootstrap-file)
    (with-current-buffer
        (url-retrieve-synchronously
         "https://raw.githubusercontent.com/radian-software/straight.el/develop/install.el"
         'silent 'inhibit-cookies)
      (goto-char (point-max))
      (eval-print-last-sexp)))
  (load bootstrap-file nil t))

(sane-package-management ld-pkg-list)

(setq use-short-answers t)

;;; Appearance and minor modes

(defun catppuccin-helper ()
  (load-theme 'catppuccin :no-confirm)
  (catppuccin-set-color 'base "#ffffff")
  (catppuccin-reload))

(setq catppuccin-flavor 'latte)
(when (not (and (eq system-type 'darwin)
		(not (featurep 'ns))))
  (catppuccin-helper))

(add-to-list 'default-frame-alist '(font . "Iosevka ld-13"))

(electric-pair-mode 1)
(electric-indent-mode 1)
(global-prettify-symbols-mode 1)
(pulsar-global-mode 1)
(ivy-mode 1)
(show-paren-mode 1)
(blink-cursor-mode 0)
(delete-trailing-whitespace-mode 1)
(global-display-line-numbers-mode 1)
(abbrev-mode 1)

;;; Hooks and Org

(add-hook 'after-init-hook #'global-company-mode)
(add-hook 'find-file-hook #'highlight-indent-guides-mode)
(add-hook 'eshell-load-hook #'eat-eshell-mode)
(add-hook 'eshell-load-hook #'eat-eshell-visual-command-mode)
(when (not (and (eq system-type 'darwin)
		(not (featurep 'ns))))
  (add-hook 'server-after-make-frame-hook #'catppuccin-reload))
(add-hook 'gptel-post-stream-hook #'gptel-auto-scroll)
(add-hook 'gptel-post-response-functions #'gptel-end-of-response)
(add-hook 'org-mode-hook #'abbrev-mode)
(add-hook 'before-save-hook
          (lambda ()
            (indent-according-to-mode (point-min) (point-max))))

(setq org-list-allow-alphabetical t
      org-attach-store-link-p 'attached
      org-capture-templates
      '(("j" "Journal" entry
         (file+olp+datetree "~/journal/j.org")
         "** %?\n  %U")))

;;; Scratch message and environment

(setq sentence-end-double-space nil
      bible-gateway-bible-version "KAR"
      initial-scratch-message
      (concat ";;; *scratch* ;;;\n\n"
              (mapconcat (lambda (line) (concat ";;; " line))
                         (split-string (bible-gateway-get-verse) "\n")
                         "\n")
              "\n;;;\n"))

(define-global-abbrev "drc" "Draca <3")

(setq eat-term-name "xterm-256color")
(setenv "EDITOR" "emacsclient")
(setenv "SSH_AGENT_PID" nil)
(unless (= (string-to-number (or (getenv "gnupg_SSH_AUTH_SOCK_by") "0"))
           (emacs-pid))
  (setenv "SSH_AUTH_SOCK"
          (car (process-lines "gpgconf" "--list-dirs" "agent-ssh-socket"))))

(let ((brew-prefix
       (cond
        ((file-directory-p "/opt/homebrew") "/opt/homebrew")
        ((file-directory-p "/usr/local/Homebrew") "/usr/local")
        ((file-directory-p "/home/linuxbrew/.linuxbrew")
         "/home/linuxbrew/.linuxbrew"))))
  (when brew-prefix
    (let ((brew-bin (expand-file-name "bin" brew-prefix))
          (brew-sbin (expand-file-name "sbin" brew-prefix)))
      (setenv "HOMEBREW_PREFIX" brew-prefix)
      (setenv "HOMEBREW_CELLAR" (expand-file-name "Cellar" brew-prefix))
      (setenv "HOMEBREW_REPOSITORY" (expand-file-name "Homebrew" brew-prefix))
      (setenv "PATH" (concat brew-bin ":" brew-sbin ":" (getenv "PATH")))
      (add-to-list 'exec-path brew-bin)
      (add-to-list 'exec-path brew-sbin))))

;;; Supersonic

;; ~/.authinfo: machine https://z.9frontin.hu login username password passwd port 25519
(setq supersonic-host "https://z.9frontin.hu"
      supersonic-enable-scrobbling t)
(global-set-key (kbd "C-c m") #'supersonic)

(with-eval-after-load 'supersonic
  (aio-defun my/supersonic-enqueue-playlist ()
    "Pick a server playlist and append it to the queue."
    (interactive)
    (let* ((data (aio-await (supersonic-get-json
                             (supersonic-build-url "/getPlaylists.view" nil))))
           (lists (supersonic-recursive-assoc
                   data '("subsonic-response" "playlists" "playlist")))
           (choices (mapcar (lambda (p)
                              (cons (assoc-default "name" p)
                                    (assoc-default "id" p)))
                            lists))
           (id (cdr (assoc (completing-read "Playlist: " choices nil t)
                           choices)))
           (full (aio-await (supersonic-get-json
                             (supersonic-build-url "/getPlaylist.view"
                                                   `(("id" . ,id))))))
           (ids (mapcar (lambda (s) (assoc-default "id" s))
                        (supersonic-recursive-assoc
                         full '("subsonic-response" "playlist" "entry")))))
      (supersonic-playback-enqueue ids)
      (message "Added %d track(s) to the queue" (length ids)))))

;;; Org attachment

(defun my/org-attach-region-lines (beg end &optional method)
  "Attach non-empty file path lines in BEG..END to the current Org heading."
  (interactive "r")
  (require 'org-attach)
  (dolist (file (split-string (buffer-substring-no-properties beg end)
                              "\n" t "[ \t\r]+"))
    (let ((expanded (expand-file-name (string-trim file))))
      (if (file-exists-p expanded)
          (org-attach-attach expanded nil method)
        (message "Skipping missing file: %s" expanded)))))

;;; GPTel, keybindings, and EMMS

;; ~/.authinfo: machine 9frontin.hu login apikey password sk-secret-api-key-goes-here port 8200
(setq gptel-model '"synthetic0x/NemoChonk-Nano-95B-A7B-Heretic-GGUF:MXFP4_MOE"
      gptel-track-media 1
      gptel-backend
      (gptel-make-openai "9"
                         :stream t
                         :protocol "https"
                         :host "evropa.9frontin.hu"
                         :models '("synthetic0x/NemoChonk-Nano-95B-A7B-Heretic-GGUF:MXFP4_MOE")))

(global-set-key (kbd "C-c b") #'bible-gateway-get-passage)
(put 'upcase-region 'disabled nil)

(emms-all)
(setq emms-player-list '(emms-player-mpv)
      emms-info-functions '(emms-info-native))

(setq epg-pinentry-mode 'loopback)
