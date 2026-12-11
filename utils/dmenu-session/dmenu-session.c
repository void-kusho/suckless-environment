/* See LICENSE file for copyright and license details. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "../common/dmenu.h"
#include "../common/util.h"

static int
confirm(const char *prompt, char *const extra_argv[])
{
	DmenuCtx *ctx;
	char *sel;
	int yes;

	ctx = dmenu_open(prompt, 2, extra_argv);
	dmenu_write(ctx, "no");
	dmenu_write(ctx, "yes");
	sel = dmenu_read(ctx);
	dmenu_close(ctx);

	yes = (sel && strcmp(sel, "yes") == 0);
	free(sel);
	return yes;
}

static void
action_lock(void)
{
	/* swaylock, not betterlockscreen: that one is i3lock-color in a
	 * wrapper and so X11-only. swaylock locks through
	 * ext-session-lock-v1, which dwl 0.9 implements, so the screen is
	 * locked by the COMPOSITOR -- if swaylock crashes the session stays
	 * locked instead of falling open, which was never true of i3lock.
	 *
	 * It authenticates against the PAM service named "swaylock"; NixOS
	 * creates /etc/pam.d/swaylock only when security.pam.services.swaylock
	 * is set, and without it PAM falls through to `other' (pam_warn +
	 * pam_deny) and the password is never even read. nix/module.nix sets
	 * it; this is the same trap i3lock had.
	 *
	 * No DISPLAY check: there is no DISPLAY, and demanding one is what
	 * made the X11 version refuse to run here at all. */
	const char *pgrep_cmd[] = { "pgrep", "-x", "swaylock", NULL };
	const char *lock_cmd[] = { "swaylock", "-f", NULL };

	/* Prevent duplicate lock instances. -x is safe where betterlockscreen
	 * needed -f: "swaylock" is 8 characters, inside the 15-character comm
	 * field (TASK_COMM_LEN). */
	if (exec_wait(pgrep_cmd) == 0)
		return;

	exec_detach(lock_cmd);
}

static void
action_logout(char *const extra_argv[])
{
	const char *kill_slstatus[] = { "pkill", "-x", "slstatus", NULL };
	const char *kill_clipd[] = { "pkill", "-x", "dmenu-clipd", NULL };
	const char *kill_wlpaste[] = { "pkill", "-x", "wl-paste", NULL };
	const char *kill_dunst[] = { "pkill", "-x", "dunst", NULL };
	const char *kill_dwl[] = { "pkill", "-x", "dwl", NULL };

	if (!confirm("logout?", extra_argv))
		return;

	/* Kill daemons in order, dwl LAST: it is the session leader, and
	 * when the compositor exits every Wayland client loses its socket.
	 *
	 * wl-paste is named explicitly because dmenu-clipd EXECS it -- the
	 * daemon becomes wl-paste, so after startup there is no process
	 * called dmenu-clipd left to signal. Killing only the old name left
	 * a clipboard watcher behind on every logout. */
	exec_wait(kill_slstatus);
	exec_wait(kill_clipd);
	exec_wait(kill_wlpaste);
	exec_wait(kill_dunst);
	exec_wait(kill_dwl);
}

/* Power commands go through systemctl, not loginctl.
 *
 * `loginctl poweroff' and `loginctl reboot' are elogind extensions: they
 * exist on the Artix branch's init, and nowhere in systemd. systemd's
 * loginctl knows only session, user and seat verbs, so the call died with
 * "Unknown command verb" -- into a detached child whose stderr goes
 * nowhere, which is why the menu entry appeared to do absolutely nothing.
 *
 * systemctl asks logind for the same thing over D-Bus, and polkit lets an
 * active local session do it without a password (org.freedesktop.login1
 * CanPowerOff / CanReboot both answer "yes" here). */
static void
action_reboot(char *const extra_argv[])
{
	const char *reboot_cmd[] = { "systemctl", "reboot", NULL };

	if (!confirm("reboot?", extra_argv))
		return;

	/* exec_detach because systemctl reboot does not return */
	exec_detach(reboot_cmd);
}

static void
action_shutdown(char *const extra_argv[])
{
	const char *poweroff_cmd[] = { "systemctl", "poweroff", NULL };

	if (!confirm("shutdown?", extra_argv))
		return;

	/* exec_detach because systemctl poweroff does not return */
	exec_detach(poweroff_cmd);
}

int
main(int argc, char *argv[])
{
	DmenuCtx *ctx;
	char *sel;

	(void)argc;
	argv0 = argv[0];
	setup_sigchld();

	ctx = dmenu_open("session", 4, argv + 1);
	dmenu_write(ctx, "logout");
	dmenu_write(ctx, "lock");
	dmenu_write(ctx, "reboot");
	dmenu_write(ctx, "shutdown");
	sel = dmenu_read(ctx);
	dmenu_close(ctx);

	if (!sel)
		return 0;

	if (strcmp(sel, "lock") == 0)
		action_lock();
	else if (strcmp(sel, "logout") == 0)
		action_logout(argv + 1);
	else if (strcmp(sel, "reboot") == 0)
		action_reboot(argv + 1);
	else if (strcmp(sel, "shutdown") == 0)
		action_shutdown(argv + 1);

	free(sel);
	return 0;
}
