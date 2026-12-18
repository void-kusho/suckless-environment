/* See LICENSE file for copyright and license details. */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "../common/util.h"
#include "../menu-locale/localeconf.h"

static int failures = 0;
static int passes = 0;

static void
check(const char *name, int ok, const char *reason)
{
	if (ok) {
		printf("PASS: %s\n", name);
		passes++;
	} else {
		printf("FAIL: %s (%s)\n", name, reason);
		failures++;
	}
}

/* Test 1: a locale name is accepted, and the things the menu can hand back
 * instead of one are not. The shell metacharacters matter: this is the
 * gate in front of a file write. */
static void
test_valid(void)
{
	char over[LOCALE_MAX + 8];

	check("valid_plain", locale_valid("pt_BR.utf8"), "should accept");
	check("valid_modifier", locale_valid("ca_ES.UTF-8@valencia"),
	      "should accept @modifier");
	check("valid_rejects_null", !locale_valid(NULL), "should reject NULL");
	check("valid_rejects_empty", !locale_valid(""), "should reject empty");
	check("valid_rejects_space", !locale_valid("pt_BR.utf8 Portugues"),
	      "should reject a space");
	check("valid_rejects_slash", !locale_valid("../../etc/passwd"),
	      "should reject a path");
	check("valid_rejects_newline", !locale_valid("pt_BR.utf8\nLANG=x"),
	      "should reject a newline");
	check("valid_rejects_semicolon", !locale_valid("pt_BR.utf8;id"),
	      "should reject a semicolon");
	check("valid_rejects_dollar", !locale_valid("$(id)"),
	      "should reject a substitution");

	memset(over, 'a', sizeof(over) - 1);
	over[sizeof(over) - 1] = '\0';
	check("valid_rejects_overlong", !locale_valid(over),
	      "should reject a name past LOCALE_MAX");
}

/* Test 2: the LANGUAGE priority list. */
static void
test_language(void)
{
	char buf[LOCALE_MAX * 3];

	check("language_regional",
	      locale_language("pt_BR.utf8", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "pt_BR:pt:en") == 0,
	      "pt_BR.utf8 should give pt_BR:pt:en");

	check("language_mandarin",
	      locale_language("zh_CN.utf8", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "zh_CN:zh:en") == 0,
	      "zh_CN.utf8 should give zh_CN:zh:en");

	check("language_canadian_french",
	      locale_language("fr_CA.utf8", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "fr_CA:fr:en") == 0,
	      "fr_CA.utf8 should give fr_CA:fr:en");

	check("language_italian",
	      locale_language("it_IT.utf8", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "it_IT:it:en") == 0,
	      "it_IT.utf8 should give it_IT:it:en");

	/* English is already the last resort: appending it twice would be
	 * noise in the file. */
	check("language_english_no_duplicate",
	      locale_language("en_US.utf8", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "en_US:en") == 0,
	      "en_US.utf8 should give en_US:en");

	check("language_strips_modifier",
	      locale_language("ca_ES.UTF-8@valencia", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "ca_ES:ca:en") == 0,
	      "the @modifier is not part of a LANGUAGE entry");

	check("language_rejects_invalid",
	      locale_language("pt_BR.utf8;id", buf, sizeof(buf)) < 0,
	      "should refuse a name locale_valid rejects");

	check("language_rejects_short_buffer",
	      locale_language("pt_BR.utf8", buf, 4) < 0,
	      "should refuse a buffer it does not fit");
}

/* Test 3: the path the dwl-session launcher sources. */
static void
test_path(void)
{
	char buf[4096];
	char small[8];

	check("path_builds",
	      locale_path("/home/void", buf, sizeof(buf)) == 0 &&
	              strcmp(buf, "/home/void/.config/suckless/locale") == 0,
	      "wrong path");
	check("path_rejects_unset_home", locale_path(NULL, buf, sizeof(buf)) < 0,
	      "should refuse an unset HOME");
	check("path_rejects_short_buffer",
	      locale_path("/home/void", small, sizeof(small)) < 0,
	      "should refuse a buffer it does not fit");
}

/* Test 4: the write, round-tripped through a real temporary directory --
 * the parent directory created, the three lines present, the file
 * removable again. */
static void
test_write(void)
{
	char dir[] = "/tmp/test-locale-XXXXXX";
	char path[4096];
	char buf[1024];
	FILE *fp;
	size_t n;
	int ok;

	if (!mkdtemp(dir)) {
		check("write_tmpdir", 0, "mkdtemp failed");
		return;
	}

	/* Deliberately two levels down: locale_write creates the parent
	 * directories, which on a fresh install do not exist. */
	snprintf(path, sizeof(path), "%s/.config/suckless/locale", dir);

	check("write_succeeds", locale_write(path, "zh_CN.utf8") == 0,
	      "should write the file");

	fp = fopen(path, "r");
	if (!fp) {
		check("write_readable", 0, "file not created");
	} else {
		n = fread(buf, 1, sizeof(buf) - 1, fp);
		buf[n] = '\0';
		fclose(fp);

		check("write_has_lang", strstr(buf, "\nLANG=zh_CN.utf8\n") != NULL,
		      "LANG line missing");
		check("write_has_language",
		      strstr(buf, "\nLANGUAGE=zh_CN:zh:en\n") != NULL,
		      "LANGUAGE line missing");
		check("write_has_lc_time",
		      strstr(buf, "\nLC_TIME=zh_CN.utf8\n") != NULL,
		      "LC_TIME line missing");
		/* The launcher sources this file. A comment is the only
		 * thing in it that is not a KEY=value assignment. */
		check("write_is_shell_safe", strchr(buf, ';') == NULL &&
		                                     strchr(buf, '`') == NULL,
		      "file should hold nothing a shell would run");
	}

	/* Overwriting must replace, not append. */
	check("write_overwrites", locale_write(path, "it_IT.utf8") == 0,
	      "should rewrite the file");
	fp = fopen(path, "r");
	ok = 0;
	if (fp) {
		n = fread(buf, 1, sizeof(buf) - 1, fp);
		buf[n] = '\0';
		fclose(fp);
		ok = strstr(buf, "LANG=it_IT.utf8") != NULL &&
		     strstr(buf, "zh_CN") == NULL;
	}
	check("write_leaves_no_stale_lines", ok,
	      "the previous locale should be gone");

	/* No .tmp left behind. */
	snprintf(buf, sizeof(buf), "%s.tmp", path);
	check("write_cleans_up_tmp", access(buf, F_OK) < 0,
	      "the temporary file should be renamed away");

	check("write_rejects_invalid",
	      locale_write(path, "pt_BR.utf8;id") < 0,
	      "should refuse a name locale_valid rejects");

	/* NULL is the way back to the declared system locale, and removing
	 * a file that is already gone is not an error. */
	check("write_null_removes", locale_write(path, NULL) == 0 &&
	                                    access(path, F_OK) < 0,
	      "NULL should remove the file");
	check("write_null_idempotent", locale_write(path, NULL) == 0,
	      "removing a missing file should succeed");

	snprintf(buf, sizeof(buf), "%s/.config/suckless", dir);
	rmdir(buf);
	snprintf(buf, sizeof(buf), "%s/.config", dir);
	rmdir(buf);
	rmdir(dir);
}

int
main(void)
{
	argv0 = "test-locale";

	test_valid();
	test_language();
	test_path();
	test_write();

	printf("\nResults: %d passed, %d failed\n", passes, failures);
	return failures > 0 ? 1 : 0;
}
