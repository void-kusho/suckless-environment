/* See LICENSE file for copyright and license details. */
#include <stddef.h>

#include "../slstatus.h"
#include "../util.h"

/* Upstream read state.led_mask from XGetKeyboardControl, which reports the
 * X server's own LED state for caps and num lock. There is no X server here,
 * and the Wayland protocol exposes no LED state to an ordinary client: locked
 * modifiers reach a client only through wl_keyboard.modifiers, for a keyboard
 * the compositor has given it focus on, which a status generator never has.
 *
 * Kept as a symbol for the same reason as keymap() next door. */
const char *
keyboard_indicators(const char *fmt)
{
	warn("keyboard_indicators: needs an X server; the session is Wayland");

	return NULL;
}
