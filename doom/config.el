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
;; dwl/config.h, foot/foot.ini, dunst/dunstrc and Ly. The anchors are the
;; image's own values; every grey between them is the sample lifted one
;; step, because a wallpaper is looked at and a buffer is read -- see the
;; palette comment in dwl/config.h for the measurements:
;;
;;   #151515  the field          #b4b4b4  the spider's abdomen (body text)
;;   #0d0d0d  below the field    #d8d8d8  one step brighter
;;   #3d3d3d  its inked edges    #ffffff  the emblem
;;   #8a8a8a  dimmed             #c67777  the only non-grey, for errors
;;
;; Syntax is separated by LUMINANCE rather than hue -- and, past the point
;; where luminance runs out, by WEIGHT, SLANT and LINE.  Seven greys cannot
;; tell nine kinds of token apart without some of them landing on the same
;; value, and two tokens on the same grey are two tokens you have to read to
;; distinguish.  The attributes are the second vocabulary, spent on one
;; meaning each, the same meanings the shell and the terminal use (the table
;; is in README.md under Theme, and bash/bashrc names the SGR codes):
;;
;;   bold      a name that BINDS -- a keyword, a definition, a type
;;   italic    commentary, not substance -- comments, docstrings, notes
;;   oblique   a name you did not write -- builtins and preprocessor
;;   underline something you can FOLLOW -- a link, a match, a paren pair
;;   strike    gone -- a removed diff line
;;
;; Italic and oblique are two different faces here, not one face and a
;; synonym: Iosevka ships a true cursive italic (single-storey a, cursive f
;; and g) and a separate oblique that is the roman leaning over.  Emacs can
;; ask for either by `:slant', so a comment and a builtin are told apart by
;; letterform and not by a shade of grey.  Nine weights exist too, which is
;; why `semi-bold' below is a real face and not a synthetic smear.
;;
;; `error' and `warning' keep the one accent, because a monochrome desktop
;; still has to be able to say that something went wrong.
;;
;; custom-set-faces! and not custom-set-faces: Doom's macro defers until
;; after the theme loads, so these win instead of being overwritten by it.
;; It also applies to faces whose package has not loaded yet, which is what
;; makes the magit and diff entries below work without a hook.
(custom-set-faces!
  ;; --- the frame itself ---
  '(default                      :background "#151515" :foreground "#b4b4b4")
  '(fringe                       :background "#151515")
  '(hl-line                      :background "#1c1c1c")
  '(cursor                       :background "#ffffff")
  '(region                       :background "#3d3d3d" :foreground "#ffffff")
  '(vertical-border              :foreground "#8a8a8a" :background "#151515")
  '(line-number                  :foreground "#a0a0a0" :background "#151515")
  ;; bold as well as white: the current line's number is the one number on
  ;; screen you look FOR, and in a column of digits a shade is not enough.
  '(line-number-current-line     :foreground "#ffffff" :background "#151515"
                                 :weight bold)
  '(mode-line                    :background "#0d0d0d" :foreground "#ffffff")
  '(mode-line-inactive           :background "#0d0d0d" :foreground "#a0a0a0"
                                 :slant italic)
  '(minibuffer-prompt            :foreground "#ffffff" :weight bold)

  ;; --- syntax ---
  ;; Each line differs from its neighbours in at least TWO of {grey, weight,
  ;; slant, underline}, so none of them depends on the greys alone.
  '(font-lock-comment-face       :foreground "#a0a0a0" :slant italic)
  '(font-lock-doc-face           :foreground "#a0a0a0" :slant italic)
  '(font-lock-comment-delimiter-face :foreground "#8a8a8a" :slant italic)
  '(font-lock-keyword-face       :foreground "#ffffff" :weight bold)
  ;; A definition is the one place in a file that a name is CREATED, and it
  ;; is what you jump to; underlining it makes the definition visible from
  ;; the other end of a long buffer.
  '(font-lock-function-name-face :foreground "#ffffff" :weight bold
                                 :underline t)
  '(font-lock-variable-name-face :foreground "#b4b4b4" :weight normal)
  '(font-lock-type-face          :foreground "#d8d8d8" :weight semi-bold)
  '(font-lock-constant-face      :foreground "#d8d8d8" :weight semi-bold
                                 :slant oblique)
  ;; Oblique and not italic: a builtin is not commentary, and the two slants
  ;; are different letterforms rather than different angles.
  '(font-lock-builtin-face       :foreground "#d8d8d8" :slant oblique)
  '(font-lock-preprocessor-face  :foreground "#a0a0a0" :weight bold
                                 :slant oblique)
  ;; Strings keep plain weight and plain slant on purpose: they are the one
  ;; token type already delimited by quotes, so they are the baseline the
  ;; others are read against.
  '(font-lock-string-face        :foreground "#d8d8d8")
  '(font-lock-negation-char-face :foreground "#ffffff" :weight bold)
  '(font-lock-warning-face       :foreground "#c67777" :weight bold)

  ;; --- the pair under the cursor ---
  ;; The single most useful thing in a monochrome editor, and the easiest to
  ;; lose: a matched paren that differs only in grey disappears inside a
  ;; nest. Bold, white and underlined, it does not.
  '(show-paren-match             :foreground "#ffffff" :background "#3d3d3d"
                                 :weight bold :underline t)
  '(show-paren-mismatch          :foreground "#c67777" :weight bold
                                 :underline t)

  ;; --- search and selection ---
  ;; Reverse, as in `ls' and `grep': the match is the thing to stop at.
  '(isearch                      :foreground "#151515" :background "#ffffff"
                                 :weight bold)
  '(lazy-highlight               :foreground "#151515" :background "#b4b4b4")
  '(match                        :foreground "#151515" :background "#b4b4b4")
  '(highlight                    :foreground "#151515" :background "#d8d8d8")
  '(link                         :foreground "#ffffff" :underline t)

  ;; --- diffs ---
  ;; Red and green do all the work in a normal theme and there is neither
  ;; here. An addition is BOLD and bright, a removal is STRUCK THROUGH and
  ;; dimmed -- the same pair `diff --palette' draws in the terminal, so a
  ;; hunk reads the same in magit and in a shell.
  '(diff-added                   :foreground "#ffffff" :weight bold)
  '(diff-removed                 :foreground "#8a8a8a" :strike-through t)
  '(diff-changed                 :foreground "#d8d8d8" :slant oblique)
  '(diff-header                  :foreground "#d8d8d8" :weight bold)
  '(diff-file-header             :foreground "#ffffff" :weight bold
                                 :underline t)
  '(diff-hunk-header             :foreground "#a0a0a0" :slant italic)
  '(magit-diff-added             :foreground "#ffffff" :background "#1c1c1c"
                                 :weight bold)
  '(magit-diff-added-highlight   :foreground "#ffffff" :background "#252525"
                                 :weight bold)
  '(magit-diff-removed           :foreground "#8a8a8a" :background "#1c1c1c"
                                 :strike-through t)
  '(magit-diff-removed-highlight :foreground "#8a8a8a" :background "#252525"
                                 :strike-through t)
  '(magit-section-heading        :foreground "#ffffff" :weight bold)
  '(magit-branch-local           :foreground "#ffffff" :weight bold)
  '(magit-branch-remote          :foreground "#d8d8d8" :slant oblique)

  ;; --- completion ---
  ;; What you have typed so far, underlined inside each candidate: the one
  ;; piece of a completion list that is not guesswork.
  '(completions-common-part      :foreground "#ffffff" :weight bold
                                 :underline t)
  '(completions-first-difference :foreground "#d8d8d8" :weight bold)

  ;; --- things that are wrong ---
  '(trailing-whitespace          :background "#3d3d3d")
  '(error                        :foreground "#c67777" :weight bold)
  '(warning                      :foreground "#c67777" :slant oblique)
  '(success                      :foreground "#ffffff" :weight bold))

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
