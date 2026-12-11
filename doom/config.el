;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
;; doom-plain-dark, not doom-tokyo-night: the desktop is monochrome now, and
;; this is the only stock Doom theme that already is -- ten greys
;; (#050505 .. #e7e5e3) and a single warm accent (#ffdddd), which is the same
;; shape as the palette dwl, foot, dunst and Ly share.  Choosing it rather
;; than writing a theme file means Doom's own faces, and every module's,
;; keep working; only the handful of colours below are pinned.
(setq doom-theme 'doom-plain-dark)
(setq doom-font (font-spec :family "Iosevka Nerd Font" :size 16))

;; The symbiote palette, sampled from the wallpaper and shared with
;; dwl/config.h, foot/foot.ini, dunst/dunstrc and Ly:
;;
;;   #151515  the field          #949494  the spider's abdomen (body text)
;;   #0d0d0d  below the field    #c8c8c8  one step brighter
;;   #3d3d3d  its inked edges    #ffffff  the emblem
;;   #6e6e6e  dimmed             #c67777  the only non-grey, for errors
;;
;; Syntax is separated by LUMINANCE rather than hue -- keywords and function
;; names are white, strings and types one step down, comments dimmed -- which
;; is the same decision foot.ini records for the terminal.  `error' and
;; `warning' keep the one accent, because a monochrome desktop still has to
;; be able to say that something went wrong.
;;
;; custom-set-faces! and not custom-set-faces: Doom's macro defers until
;; after the theme loads, so these win instead of being overwritten by it.
(custom-set-faces!
  '(default                      :background "#151515" :foreground "#949494")
  '(fringe                       :background "#151515")
  '(hl-line                      :background "#1c1c1c")
  '(cursor                       :background "#ffffff")
  '(region                       :background "#3d3d3d" :foreground "#ffffff")
  '(vertical-border              :foreground "#6e6e6e" :background "#151515")
  '(line-number                  :foreground "#8a8a8a" :background "#151515")
  '(line-number-current-line     :foreground "#ffffff" :background "#151515")
  '(mode-line                    :background "#0d0d0d" :foreground "#ffffff")
  '(mode-line-inactive           :background "#0d0d0d" :foreground "#8a8a8a")
  '(font-lock-comment-face       :foreground "#8a8a8a" :slant italic)
  '(font-lock-doc-face           :foreground "#8a8a8a" :slant italic)
  '(font-lock-keyword-face       :foreground "#ffffff" :weight bold)
  '(font-lock-function-name-face :foreground "#ffffff")
  '(font-lock-variable-name-face :foreground "#949494")
  '(font-lock-string-face        :foreground "#c8c8c8")
  '(font-lock-type-face          :foreground "#c8c8c8")
  '(font-lock-constant-face      :foreground "#c8c8c8")
  '(font-lock-builtin-face       :foreground "#c8c8c8")
  '(error                        :foreground "#c67777" :weight bold)
  '(warning                      :foreground "#c67777"))

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.
