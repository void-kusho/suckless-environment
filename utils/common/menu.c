/* See LICENSE file for copyright and license details. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include "menu.h"
#include "util.h"

#define DMENU_BUFSIZ 1024

MenuCtx *
menu_open(const char *prompt, int lines, char *const extra_argv[])
{
	int to_menu[2];
	int from_menu[2];
	int extra_count;
	int base;
	char **argv;
	char linesbuf[12];
	int i;
	pid_t pid;
	MenuCtx *ctx;

	/* Count extra argv entries */
	extra_count = 0;
	if (extra_argv)
		while (extra_argv[extra_count])
			extra_count++;

	/* Build argv: "menu", "-p", prompt, ["-l", N], [extras...], NULL */
	base = 3 + (lines > 0 ? 2 : 0);
	argv = malloc((base + extra_count + 1) * sizeof(char *));
	if (!argv)
		die("malloc:");
	argv[0] = "menu";
	argv[1] = "-p";
	argv[2] = (char *)prompt;
	if (lines > 0) {
		snprintf(linesbuf, sizeof(linesbuf), "%d", lines);
		argv[3] = "-l";
		argv[4] = linesbuf;
	}
	for (i = 0; i < extra_count; i++)
		argv[base + i] = extra_argv[i];
	argv[base + extra_count] = NULL;

	/* Create two pipes for bidirectional communication */
	if (pipe(to_menu) < 0)
		die("pipe:");
	if (pipe(from_menu) < 0) {
		close(to_menu[0]);
		close(to_menu[1]);
		die("pipe:");
	}

	pid = fork();
	if (pid < 0)
		die("fork:");

	if (pid == 0) {
		/* Child: redirect stdin/stdout through pipes */
		close(to_menu[1]);
		close(from_menu[0]);
		dup2(to_menu[0], STDIN_FILENO);
		dup2(from_menu[1], STDOUT_FILENO);
		close(to_menu[0]);
		close(from_menu[1]);
		execvp("menu", argv);
		_exit(127);
	}

	/* Parent: close unused pipe ends */
	close(to_menu[0]);
	close(from_menu[1]);

	ctx = malloc(sizeof(MenuCtx));
	if (!ctx)
		die("malloc:");
	ctx->write = fdopen(to_menu[1], "w");
	if (!ctx->write) {
		close(to_menu[1]);
		close(from_menu[0]);
		free(ctx);
		die("fdopen:");
	}
	ctx->read = fdopen(from_menu[0], "r");
	if (!ctx->read) {
		fclose(ctx->write);
		close(from_menu[0]);
		free(ctx);
		die("fdopen:");
	}
	ctx->pid = pid;

	free(argv);
	return ctx;
}

void
menu_write(MenuCtx *ctx, const char *item)
{
	fprintf(ctx->write, "%s\n", item);
	fflush(ctx->write);
}

char *
menu_read(MenuCtx *ctx)
{
	char *buf;

	/* Close write end first to signal EOF to the menu */
	if (ctx->write) {
		fclose(ctx->write);
		ctx->write = NULL;
	}

	buf = malloc(DMENU_BUFSIZ);
	if (!buf)
		die("malloc:");

	if (!fgets(buf, DMENU_BUFSIZ, ctx->read)) {
		free(buf);
		return NULL;
	}

	/* Strip trailing newline */
	buf[strcspn(buf, "\n")] = '\0';

	/* Empty string after stripping means no selection */
	if (buf[0] == '\0') {
		free(buf);
		return NULL;
	}

	return buf;
}

void
menu_close(MenuCtx *ctx)
{
	if (ctx->write)
		fclose(ctx->write);
	if (ctx->read)
		fclose(ctx->read);
	waitpid(ctx->pid, NULL, 0);
	free(ctx);
}
