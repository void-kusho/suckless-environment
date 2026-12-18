/* See LICENSE file for copyright and license details. */
#include <errno.h>
#include <locale.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "arg.h"
#include "slstatus.h"
#include "util.h"

struct arg {
	const char *(*func)(const char *);
	const char *fmt;
	const char *args;
};

char buf[1024];
static volatile sig_atomic_t done;

#include "config.h"

static void
terminate(const int signo)
{
	if (signo != SIGUSR1)
		done = 1;
}

static void
difftimespec(struct timespec *res, struct timespec *a, struct timespec *b)
{
	res->tv_sec = a->tv_sec - b->tv_sec - (a->tv_nsec < b->tv_nsec);
	res->tv_nsec = a->tv_nsec - b->tv_nsec +
	               (a->tv_nsec < b->tv_nsec) * 1E9;
}

static void
usage(void)
{
	/* -s is accepted and ignored: stdout is the only output this build
	 * has. See the comment above the write below. */
	die("usage: %s [-v] [-s] [-1]", argv0);
}

int
main(int argc, char *argv[])
{
	struct sigaction act;
	struct timespec start, current, diff, intspec, wait;
	size_t i, len;
	int ret;
	char status[MAXLEN];
	const char *res;

	ARGBEGIN {
	case 'v':
		die("slstatus-"VERSION);
		break;
	case '1':
		done = 1;
		/* FALLTHROUGH */
	case 's':
		break;
	default:
		usage();
	} ARGEND

	if (argc)
		usage();

	/* Follow the session's locale instead of C. Without this the clock in
	 * config.h cannot be locale-driven at all: strftime formats the
	 * LOCALE'S date with %x, and in the C locale %x is always 12/09/26.
	 * The session exports LANG and LC_TIME before starting this (see the
	 * dwl-session launcher in nix/module.nix), which is what "" reads.
	 *
	 * LC_ALL and not LC_TIME alone, deliberately: it also moves LC_NUMERIC,
	 * so the memory figure prints 8,7 Gi in pt_BR and 8.7 Gi in en_US --
	 * the decimal mark is as much part of the language as the date order.
	 * LC_TIME alone is the one-word change that keeps the dot everywhere. */
	setlocale(LC_ALL, "");

	memset(&act, 0, sizeof(act));
	act.sa_handler = terminate;
	sigaction(SIGINT,  &act, NULL);
	sigaction(SIGTERM, &act, NULL);
	act.sa_flags |= SA_RESTART;
	sigaction(SIGUSR1, &act, NULL);

	do {
		if (clock_gettime(CLOCK_MONOTONIC, &start) < 0)
			die("clock_gettime:");

		status[0] = '\0';
		for (i = len = 0; i < LEN(args); i++) {
			if (!(res = args[i].func(args[i].args)))
				res = unknown_str;

			if ((ret = esnprintf(status + len, sizeof(status) - len,
			                     args[i].fmt, res)) < 0)
				break;

			len += ret;
		}

		/* stdout, always. Upstream's other branch called XStoreName on
		 * the root window of an X display, which is what dwm read its
		 * status from -- and there is no X server here to hold a root
		 * window: the compositor IS the display server. dwl's bar patch
		 * reads this text from dwl's own stdin instead, so `-s' was the
		 * only mode this desktop could ever run. The X path is removed
		 * rather than left unreachable, which is what drops -lX11 and
		 * the libX11 runtime reference with it.
		 *
		 * `-s' is still ACCEPTED, so the launcher's command line in
		 * nix/module.nix and anyone's muscle memory keep working; it
		 * simply selects the behaviour that is now unconditional. */
		puts(status);
		fflush(stdout);
		if (ferror(stdout))
			die("puts:");

		if (!done) {
			if (clock_gettime(CLOCK_MONOTONIC, &current) < 0)
				die("clock_gettime:");
			difftimespec(&diff, &current, &start);

			intspec.tv_sec = interval / 1000;
			intspec.tv_nsec = (interval % 1000) * 1E6;
			difftimespec(&wait, &intspec, &diff);

			if (wait.tv_sec >= 0 &&
			    nanosleep(&wait, NULL) < 0 &&
			    errno != EINTR)
					die("nanosleep:");
		}
	} while (!done);

	return 0;
}
