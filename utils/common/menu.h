/* See LICENSE file for copyright and license details. */
#ifndef MENU_H
#define MENU_H

#include <stdio.h>
#include <unistd.h>

typedef struct {
	FILE *write;    /* Parent writes menu items here */
	FILE *read;     /* Parent reads selection from here */
	pid_t pid;      /* menu child PID */
} MenuCtx;

/* Open the menu with given prompt. lines > 0 enables a vertical list
 * (-l N). Extra args are forwarded to it.
 * Returns handle for write/read operations, or NULL on failure. */
MenuCtx *menu_open(const char *prompt, int lines, char *const extra_argv[]);

/* Write a single menu item (appends newline). */
void menu_write(MenuCtx *ctx, const char *item);

/* Close write end (signals EOF to the menu), read user selection.
 * Returns allocated string (caller frees) or NULL on cancel/Escape. */
char *menu_read(MenuCtx *ctx);

/* Wait for the menu to exit, free resources. */
void menu_close(MenuCtx *ctx);

#endif /* MENU_H */
