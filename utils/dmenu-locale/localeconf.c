/* See LICENSE file for copyright and license details. */
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "localeconf.h"

int
locale_valid(const char *s)
{
	size_t i;

	if (!s || !*s)
		return 0;

	for (i = 0; s[i]; i++) {
		if (i + 1 >= LOCALE_MAX)
			return 0;
		if ((s[i] >= 'a' && s[i] <= 'z') ||
		    (s[i] >= 'A' && s[i] <= 'Z') ||
		    (s[i] >= '0' && s[i] <= '9') ||
		    s[i] == '_' || s[i] == '.' || s[i] == '@' || s[i] == '-')
			continue;
		return 0;
	}

	return 1;
}

int
locale_language(const char *s, char *buf, size_t bufsz)
{
	char base[LOCALE_MAX];
	const char *underscore;
	size_t n;
	int len;

	if (!locale_valid(s) || !buf || bufsz == 0)
		return -1;

	/* The codeset and the modifier are not part of a LANGUAGE entry:
	 * cut at the first '.' or '@'. */
	n = strcspn(s, ".@");
	if (n == 0 || n >= sizeof(base))
		return -1;
	memcpy(base, s, n);
	base[n] = '\0';

	underscore = strchr(base, '_');
	if (underscore && underscore[1]) {
		size_t ll = (size_t)(underscore - base);

		/* Mandarin as spoken in China, then Mandarin in general, then
		 * English -- except for English itself, where the language
		 * entry already is the fallback. */
		if (ll == 2 && memcmp(base, "en", 2) == 0)
			len = snprintf(buf, bufsz, "%s:en", base);
		else
			len = snprintf(buf, bufsz, "%s:%.*s:en", base,
			               (int)ll, base);
	} else if (strcmp(base, "en") == 0) {
		len = snprintf(buf, bufsz, "en");
	} else {
		len = snprintf(buf, bufsz, "%s:en", base);
	}

	if (len < 0 || (size_t)len >= bufsz)
		return -1;

	return 0;
}

int
locale_path(const char *home, char *buf, size_t bufsz)
{
	int len;

	if (!home || !*home || !buf || bufsz == 0)
		return -1;

	len = snprintf(buf, bufsz, "%s/.config/suckless/locale", home);
	if (len < 0 || (size_t)len >= bufsz)
		return -1;

	return 0;
}

/* mkdir -p for the parent directory of path, which on a fresh install does
 * not exist yet: ~/.config/suckless is created by whoever writes the first
 * file into it, and that can be this program. */
static int
mkparents(const char *path)
{
	char dir[4096];
	size_t i;
	int len;

	len = snprintf(dir, sizeof(dir), "%s", path);
	if (len < 0 || (size_t)len >= sizeof(dir))
		return -1;

	for (i = 1; dir[i]; i++) {
		if (dir[i] != '/')
			continue;
		dir[i] = '\0';
		if (mkdir(dir, 0755) < 0 && errno != EEXIST)
			return -1;
		dir[i] = '/';
	}

	return 0;
}

int
locale_write(const char *path, const char *s)
{
	char tmp[4096];
	char language[LOCALE_MAX * 3];
	FILE *fp;
	int len;

	if (!path || !*path)
		return -1;

	if (!s) {
		if (unlink(path) < 0 && errno != ENOENT)
			return -1;
		return 0;
	}

	if (!locale_valid(s) ||
	    locale_language(s, language, sizeof(language)) < 0) {
		errno = EINVAL;
		return -1;
	}

	if (mkparents(path) < 0)
		return -1;

	len = snprintf(tmp, sizeof(tmp), "%s.tmp", path);
	if (len < 0 || (size_t)len >= sizeof(tmp))
		return -1;

	if (!(fp = fopen(tmp, "w")))
		return -1;

	fprintf(fp, "# Written by dmenu-locale. Sourced by the dwm launcher at\n");
	fprintf(fp, "# login, so a change takes effect at the next one.\n");
	fprintf(fp, "#\n");
	fprintf(fp, "# Delete this file to return to the locale declared in\n");
	fprintf(fp, "# nix/module.nix.\n");
	fprintf(fp, "LANG=%s\n", s);
	fprintf(fp, "LANGUAGE=%s\n", language);
	fprintf(fp, "LC_TIME=%s\n", s);

	/* fclose reports the write errors that fprintf buffered away. */
	if (fclose(fp) != 0) {
		unlink(tmp);
		return -1;
	}

	if (rename(tmp, path) < 0) {
		unlink(tmp);
		return -1;
	}

	return 0;
}
