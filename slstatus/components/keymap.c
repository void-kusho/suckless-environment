/* See LICENSE file for copyright and license details. */
#include <stddef.h>

#include "../slstatus.h"
#include "../util.h"

/* Upstream asked the X server: XkbGetNames for the symbols atom, XkbGetState
 * for the active group, and the layout was parsed out of a string like
 * "pc+br+inet(evdev)". There is no X server here -- the compositor is the
 * display server -- and a Wayland client cannot ask for this at all: the
 * keymap a client receives on wl_keyboard.keymap is the one the COMPOSITOR
 * chose for it, and the active group arrives only as a modifiers event, with
 * no name attached. dwl knows the layout (xkb_rules in dwl/config.h); slstatus
 * cannot.
 *
 * The symbol is kept so slstatus.h, the Makefile and config.h's reference
 * comment need no change, and so that putting `keymap' in args[] degrades to
 * unknown_str with a warning instead of failing to link. */
const char *
keymap(const char *unused)
{
	warn("keymap: needs an X server; the session is Wayland");

	return NULL;
}
