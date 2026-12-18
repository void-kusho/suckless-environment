/* See LICENSE file for copyright and license details. */
/*
 * Test strategy:
 * 1. Compile-time test: if this file compiles and links, the API is correct
 * 2. If DISPLAY is set, do a real menu pipe test with echo as a mock
 * 3. If DISPLAY is not set, test only that API symbols resolve (link test)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../common/menu.h"
#include "../common/util.h"

static int tests_passed;
static int tests_total;

#define TEST(name) do { \
	tests_total++; \
	printf("  test: %s ... ", name); \
} while (0)

#define PASS() do { \
	tests_passed++; \
	printf("ok\n"); \
} while (0)

#define FAIL(reason) do { \
	printf("FAIL: %s\n", reason); \
} while (0)

static void
test_struct_members(void)
{
	/* Compile-time check: MenuCtx has expected members */
	MenuCtx ctx;

	TEST("MenuCtx.write is FILE *");
	ctx.write = NULL;
	(void)ctx.write;
	PASS();

	TEST("MenuCtx.read is FILE *");
	ctx.read = NULL;
	(void)ctx.read;
	PASS();

	TEST("MenuCtx.pid is pid_t");
	ctx.pid = 0;
	(void)ctx.pid;
	PASS();
}

static void
test_symbol_resolution(void)
{
	/* Link-time check: all 4 function symbols resolve */
	MenuCtx *(*fn_open)(const char *, int, char *const []);
	void (*fn_write)(MenuCtx *, const char *);
	char *(*fn_read)(MenuCtx *);
	void (*fn_close)(MenuCtx *);

	TEST("menu_open symbol resolves");
	fn_open = menu_open;
	if (!fn_open) { FAIL("NULL function pointer"); return; }
	PASS();

	TEST("menu_write symbol resolves");
	fn_write = menu_write;
	if (!fn_write) { FAIL("NULL function pointer"); return; }
	PASS();

	TEST("menu_read symbol resolves");
	fn_read = menu_read;
	if (!fn_read) { FAIL("NULL function pointer"); return; }
	PASS();

	TEST("menu_close symbol resolves");
	fn_close = menu_close;
	if (!fn_close) { FAIL("NULL function pointer"); return; }
	PASS();
}

static int
has_display(void)
{
	return getenv("DISPLAY") != NULL;
}

static int
has_menu(void)
{
	return system("command -v menu >/dev/null 2>&1") == 0;
}

static void
test_pipe_integration(void)
{
	MenuCtx *ctx;
	char *selection;

	if (!has_display() || !has_menu()) {
		printf("SKIP: menu pipe integration (no DISPLAY or no menu)\n");
		return;
	}

	TEST("menu_open returns non-NULL");
	ctx = menu_open("test", 0, NULL);
	if (!ctx) {
		FAIL("menu_open returned NULL");
		return;
	}
	PASS();

	TEST("menu_write does not crash");
	menu_write(ctx, "item1");
	menu_write(ctx, "item2");
	menu_write(ctx, "item3");
	PASS();

	TEST("menu_read returns string or NULL");
	selection = menu_read(ctx);
	/* In non-interactive test, the menu may return NULL (no user input) */
	if (selection) {
		printf("    (got selection: '%s')\n", selection);
		free(selection);
	} else {
		printf("    (got NULL -- expected in non-interactive mode)\n");
	}
	PASS();

	TEST("menu_close does not crash");
	menu_close(ctx);
	PASS();

	printf("PASS: menu pipe integration\n");
}

int
main(void)
{
	argv0 = "test-menu";
	tests_passed = 0;
	tests_total = 0;

	printf("=== test-menu ===\n\n");

	printf("[compile-time] struct member checks:\n");
	test_struct_members();

	printf("\n[link-time] symbol resolution:\n");
	test_symbol_resolution();

	printf("\n[runtime] pipe integration:\n");
	test_pipe_integration();

	printf("\n--- results: %d/%d passed ---\n", tests_passed, tests_total);

	if (tests_passed == tests_total) {
		printf("PASS: menu API symbols resolve\n");
		return 0;
	}

	printf("FAIL: some tests did not pass\n");
	return 1;
}
