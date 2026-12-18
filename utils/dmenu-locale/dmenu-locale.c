/* See LICENSE file for copyright and license details. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "../common/dmenu.h"
#include "../common/util.h"
#include "localeconf.h"

/* notify-send replace-id: picking twice updates one notification instead
 * of stacking two. battery-notify holds 9001 and 9002, dmenu-cpupower
 * 9003, brightness-notify 9101. */
#define REPLACE_ID "9004"

/* `locale -a' prints one name per line. Seven locales is under a hundred
 * bytes; this holds a few hundred of them, which is more than
 * i18n.supportedLocales will ever be asked to generate here. */
#define LIST_MAX 8192

/* Menu entries, and the cap on the vertical list dmenu draws. */
#define ENTRIES_MAX 64

/* The entry that deletes the file rather than writing one. Not a locale
 * name, so it can never collide with one. */
#define ENTRY_DEFAULT "(system default)"

/* Native names for the locales this desktop generates. The menu shows the
 * locale code first and the name after it, so an unlabelled locale -- one
 * added to i18n.supportedLocales without being added here -- still reads
 * fine and still works; only the human name is missing.
 *
 * These live here and not in a config.h because utils/ carries no config.h
 * on this branch: the backends are in the .c files. */
static const struct {
	const char *prefix;
	const char *label;
} labels[] = {
	{ "ja_JP", "日本語 (日本)" },
	{ "en_US", "English (United States)" },
	{ "pt_BR", "Português (Brasil)" },
	{ "zh_CN", "中文 (中国)" },
	{ "fr_CA", "Français (Canada)" },
	{ "it_IT", "Italiano (Italia)" },
};

static void
notify(const char *urgency, const char *body)
{
	const char *cmd[] = { "notify-send", "-u", urgency, "-r", REPLACE_ID,
	                      "Interface language", body, NULL };

	exec_detach(cmd);
}

/* Read the whole of a command's stdout. dmenu-cpupower reads once and is
 * right to: `powerprofilesctl get' prints one short line. `locale -a'
 * prints hundreds, and a single read() returns a pipe buffer, not an
 * output -- so this loops until EOF. */
static int
capture_stdout(const char *const argv[], char *buf, size_t bufsz)
{
	int fd[2];
	pid_t pid;
	ssize_t n;
	size_t off = 0;

	if (pipe(fd) < 0)
		return -1;

	pid = fork();
	if (pid < 0) {
		close(fd[0]);
		close(fd[1]);
		return -1;
	}

	if (pid == 0) {
		close(fd[0]);
		dup2(fd[1], STDOUT_FILENO);
		close(fd[1]);
		execvp(argv[0], (char *const *)argv);
		_exit(127);
	}

	close(fd[1]);
	while (off + 1 < bufsz) {
		n = read(fd[0], buf + off, bufsz - off - 1);
		if (n < 0) {
			close(fd[0]);
			waitpid(pid, NULL, 0);
			return -1;
		}
		if (n == 0)
			break;
		off += (size_t)n;
	}
	close(fd[0]);
	waitpid(pid, NULL, 0);

	buf[off] = '\0';
	return off > 0 ? 0 : -1;
}

/* The locales worth offering: UTF-8 ones that name a language. "C" and
 * "POSIX" are neither, and glibc prints them whatever is generated. */
static int
usable(const char *name)
{
	const char *dot;

	if (!locale_valid(name))
		return 0;
	if (strcmp(name, "C") == 0 || strcmp(name, "POSIX") == 0)
		return 0;
	if (strncmp(name, "C.", 2) == 0)
		return 0;

	/* `locale -a' spells the codeset "utf8"; i18n.supportedLocales
	 * spells it "UTF-8". Both reach the same locale, and the name
	 * printed here is the one glibc will accept back. */
	if (!(dot = strchr(name, '.')))
		return 0;

	return strcmp(dot, ".utf8") == 0 || strcmp(dot, ".UTF-8") == 0;
}

static const char *
label_for(const char *name)
{
	size_t i;

	for (i = 0; i < LEN(labels); i++) {
		size_t n = strlen(labels[i].prefix);

		if (strncmp(name, labels[i].prefix, n) == 0 &&
		    (name[n] == '.' || name[n] == '@' || name[n] == '\0'))
			return labels[i].label;
	}

	return NULL;
}

int
main(int argc, char *argv[])
{
	DmenuCtx *ctx;
	char list[LIST_MAX];
	char *names[ENTRIES_MAX];
	char path[4096];
	char entry[LOCALE_MAX + 128];
	char prompt[LOCALE_MAX + 16];
	char body[LOCALE_MAX + 64];
	char *sel, *line, *saveptr, *space;
	const char *home, *current, *label;
	const char *locale_cmd[] = { "locale", "-a", NULL };
	size_t count = 0, i;
	int lines;

	(void)argc;
	argv0 = argv[0];
	setup_sigchld();

	home = getenv("HOME");
	if (locale_path(home, path, sizeof(path)) < 0)
		die("HOME is not set");

	if (capture_stdout(locale_cmd, list, sizeof(list)) < 0)
		die("locale -a failed");

	for (line = strtok_r(list, "\n", &saveptr); line && count < ENTRIES_MAX;
	     line = strtok_r(NULL, "\n", &saveptr)) {
		if (usable(line))
			names[count++] = line;
	}

	if (count == 0)
		die("no UTF-8 locales are generated");

	/* LANG, not setlocale(): what the prompt reports is what this
	 * session was started with, which is exactly what the file written
	 * below will replace at the next login. */
	current = getenv("LANG");
	snprintf(prompt, sizeof(prompt), "language: %s",
	         (current && *current) ? current : "unset");

	lines = (int)count + 1;
	if (lines > ENTRIES_MAX)
		lines = ENTRIES_MAX;

	ctx = dmenu_open(prompt, lines, argv + 1);
	for (i = 0; i < count; i++) {
		label = label_for(names[i]);
		if (label)
			snprintf(entry, sizeof(entry), "%s %s", names[i], label);
		else
			snprintf(entry, sizeof(entry), "%s", names[i]);
		dmenu_write(ctx, entry);
	}
	dmenu_write(ctx, ENTRY_DEFAULT);
	sel = dmenu_read(ctx);
	dmenu_close(ctx);

	if (!sel)
		return 0;

	if (strcmp(sel, ENTRY_DEFAULT) == 0) {
		if (locale_write(path, NULL) < 0) {
			warn("cannot remove %s:", path);
			notify("critical", "could not restore the system default");
			free(sel);
			return 1;
		}
		notify("normal", "system default — log out to apply");
		free(sel);
		return 0;
	}

	/* The entry carries its human label; the locale is the first field.
	 * Cut there before anything else looks at the string. */
	if ((space = strchr(sel, ' ')))
		*space = '\0';

	/* Whitelist, like dmenu-cpupower: dmenu returns whatever was typed,
	 * and a locale that was never generated is a session that logs in
	 * with LANG set to nothing glibc knows. */
	for (i = 0; i < count; i++) {
		if (strcmp(sel, names[i]) == 0)
			break;
	}
	if (i == count) {
		warn("%s is not a generated locale", sel);
		notify("critical", "that locale is not generated");
		free(sel);
		return 1;
	}

	if (locale_write(path, sel) < 0) {
		warn("cannot write %s:", path);
		notify("critical", "could not write the locale file");
		free(sel);
		return 1;
	}

	snprintf(body, sizeof(body), "%s — log out to apply", sel);
	notify("normal", body);

	free(sel);
	return 0;
}
