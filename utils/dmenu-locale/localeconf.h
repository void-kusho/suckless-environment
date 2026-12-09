/* See LICENSE file for copyright and license details. */
#ifndef LOCALECONF_H
#define LOCALECONF_H

#include <stddef.h>

/* Longest locale name accepted, terminator included. glibc's own are far
 * shorter ("ca_ES.UTF-8@valencia" is 21 characters); this is the buffer
 * size everything below agrees on. */
#define LOCALE_MAX 64

/* Non-zero if s is shaped like a locale name: non-empty, shorter than
 * LOCALE_MAX, and built only from the characters glibc allows in one.
 * This is the gate in front of the file write -- the selection comes back
 * from dmenu, which is to say from whatever the user typed. */
int locale_valid(const char *s);

/* gettext's LANGUAGE priority list for a locale:
 *
 *   pt_BR.utf8 -> pt_BR:pt:en      (regional translation, then the
 *   zh_CN.utf8 -> zh_CN:zh:en       language, then English)
 *   en_US.utf8 -> en_US:en         (no point appending en twice)
 *
 * LANG alone would leave a program with no translation in the C locale
 * rather than in English. Returns 0 on success, -1 if s is not a locale
 * name or the list does not fit in bufsz. */
int locale_language(const char *s, char *buf, size_t bufsz);

/* "<home>/.config/suckless/locale" -- the file the dwm launcher sources.
 * Returns 0 on success, -1 if home is unset or the path does not fit. */
int locale_path(const char *home, char *buf, size_t bufsz);

/* Write LANG, LANGUAGE and LC_TIME for s to path, creating the parent
 * directory if it is missing. s == NULL removes path instead, which
 * returns the session to the locale declared in nix/module.nix.
 *
 * Writes to "<path>.tmp" and renames, so a session that logs in halfway
 * through sources either the old file or the new one, never half of one.
 * Returns 0 on success, -1 on failure with errno set. */
int locale_write(const char *path, const char *s);

#endif /* LOCALECONF_H */
