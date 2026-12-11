/* See LICENSE file for copyright and license details. */
/*
 * dwl configuration for this desktop -- the Wayland counterpart of
 * dwm/config.h on the `nixos' branch. Keep the two readable side by side:
 * same layout order, same keys, same tags.
 *
 * Written against dwl 0.9 WITH the three patches in ./patches applied, in
 * order (bar, snail, dwindle). It will not compile against a pristine tree:
 * `colors', `showbar', `topbar', `fonts', ClkTagBar.. and the snail/dwindle
 * arrange functions all come from them.
 *
 * Two dwl facts that bite, both different from dwm:
 *   * Monitor.ltsymbol is char[16], not char[32]. A layout symbol must fit
 *     in 15 bytes plus the NUL -- and CJK is three bytes per character, so
 *     "| 螺旋 |" is 10 and fits, while "| Lado a lado |" is 15 and does not.
 *   * monrules carries no mode and no adaptive-sync field. The 180 Hz and
 *     FreeSync on DP-1 are set at runtime from the autostart hook with
 *     wlr-randr, which works because dwl implements wlr-output-management.
 */

/* Taken from https://github.com/djpohly/dwl/issues/466 */
#define COLOR(hex)    { ((hex >> 24) & 0xFF) / 255.0f, \
                        ((hex >> 16) & 0xFF) / 255.0f, \
                        ((hex >> 8) & 0xFF) / 255.0f, \
                        (hex & 0xFF) / 255.0f }

/* appearance */
static const int sloppyfocus               = 1;  /* focus follows mouse */
static const int bypass_surface_visibility = 0;  /* 1 means idle inhibitors will disable idle tracking even if it's surface isn't visible  */
static const unsigned int borderpx         = 1;  /* border pixel of windows */
static const unsigned int snap             = 32; /* snap pixel */
static const int showbar                   = 1;  /* 0 means no bar */
static const int topbar                    = 1;  /* 0 means bottom bar */
static const char *fonts[]                 = {"Iosevka Nerd Font:size=14"};

/*
 * The symbiote palette, sampled from wallpapers/spider_wallpaper_full_hd_1920x1080.jpg
 * rather than invented. Over its 2 073 600 pixels:
 *
 *   #151515   59.6 %  the black field          -> background, root
 *   #161616   25.1 %  (same field, one step)
 *   #ffffff    5.5 %  the emblem and the eyes  -> selection, focused border
 *   #949494    1.5 %  the spider's abdomen     -> normal text
 *   #3d3d3d    p90    the inked brush edges    -> backgrounds only (see SYM_EDGE)
 *
 * 88 % of the image is near-black, 5.5 % near-white, 6 % mid. That is the
 * whole theme: black and white, with exactly two greys in between and one
 * colour that is not grey at all.
 *
 * #c67777 is that one colour, and it is spent only on urgency. Nothing else
 * in this desktop is allowed to be chromatic.
 */
#define SYM_BLACK   0x151515ff /* the field */
#define SYM_DEEP    0x0d0d0dff /* below the field: bar on an unfocused monitor */
/* Lifted from the wallpaper's own #3d3d3d, which measured 1.68:1 against
 * the field -- an unfocused border you could not actually see. #6e6e6e is
 * 3.58:1, over the 3:1 WCAG floor for a UI boundary, and still obviously
 * not the white of a focused one. #3d3d3d survives in this palette only
 * as a BACKGROUND (Doom's region, tmux's message bar), where it is the
 * darker half of the pair and carries no glyphs itself. */
#define SYM_EDGE    0x6e6e6eff /* inked edge: unfocused border, 3.58:1 */
#define SYM_GREY    0x949494ff /* the abdomen: normal text */
#define SYM_WHITE   0xffffffff /* the emblem: selection, focused border */
#define SYM_URGENT  0xc67777ff /* the only non-grey */

static const float rootcolor[]             = COLOR(SYM_BLACK);
/* This conforms to the xdg-protocol. Set the alpha to zero to restore the old behavior */
static const float fullscreen_bg[]         = {0.0f, 0.0f, 0.0f, 1.0f};
static uint32_t colors[][3]                = {
	/*               fg         bg         border    */
	[SchemeNorm] = { SYM_GREY,  SYM_BLACK, SYM_EDGE  },
	[SchemeSel]  = { SYM_BLACK, SYM_WHITE, SYM_WHITE },
	[SchemeUrg]  = { 0,         0,         SYM_URGENT },
};

/* tagging */
/* These are only the compiled-in defaults. localize() in dwl.c replaces
 * them at startup from the `translations' table below, according to the
 * session's $LANGUAGE -- so what the bar actually shows is decided at
 * login, not here. They read as ja_JP because that is the desktop's
 * declared default locale (nix/module.nix), which is also the row
 * localize() would pick for a session that sets no language of its own.
 *
 * const, and the array of POINTERS is what localize() rewrites. */
static const char *tags[] = { "一", "二", "三", "四", "五", "六", "七", "八", "九" };

/* logging */
static int log_level = WLR_ERROR;

static const Rule rules[] = {
	/* app_id       title       tags mask     isfloating   monitor */
	/* Wayland has no WM_CLASS: match app_id, which `foot-client -a' or
	 * `dwl -d' will print. Under XWayland dwl maps WM_CLASS onto app_id. */
	{ "Gimp",       NULL,       0,            1,           -1 },
	{ "firefox",    NULL,       1 << 8,       0,           -1 },
	{ "brave-browser", NULL,    1 << 8,       0,           -1 },
};

/* layout(s) */
/* Same order as dwm/config.h, so Super+t/f/m/r/Shift+r mean the same thing
 * on both branches. `snail' is dwl's scalable answer to dwm's fibonacci
 * spiral and takes its place as layouts[0], the default. */
/* NOT const, and NOT by accident: localize() in dwl.c rewrites .symbol on
 * every entry at startup, from the translations table below. */
static Layout layouts[] = {
	/* symbol      arrange function */
	{ "| 螺旋 |",  snail },   /* spiral -- first entry is the default */
	{ "| 並列 |",  tile },
	{ "| 浮遊 |",  NULL },    /* no layout function means floating behavior */
	{ "| 単窓 |",  monocle },
	{ "| 漸減 |",  dwindle },
};

/* Interface language, chosen at startup by localize() in dwl.c from
 * $LANGUAGE (or $LANG). One row per language, matched by PREFIX, so "pt"
 * catches pt_BR and pt_PT alike; the empty row last matches anything and
 * is the fallback. Byte-for-byte the same table as dwm/config.h on the
 * `nixos' branch -- the two bars say the same words.
 *
 * The longest symbols here are 15 bytes ("| Lado a lado |" and
 * "| Decrescente |"), which is why the patch widens Monitor.ltsymbol to
 * 32: at 16 there is room for exactly these and for nothing anyone adds
 * later. */
static const Translation translations[] = {
	/* lang   tags                                                    layout symbols: spiral, tile, float, monocle, dwindle */
	{ "ja", { "一", "二", "三", "四", "五", "六", "七", "八", "九" },
	        { "| 螺旋 |", "| 並列 |", "| 浮遊 |", "| 単窓 |", "| 漸減 |" } },
	{ "zh", { "一", "二", "三", "四", "五", "六", "七", "八", "九" },
	        { "| 螺旋 |", "| 平铺 |", "| 浮动 |", "| 全屏 |", "| 递减 |" } },
	{ "pt", { "1", "2", "3", "4", "5", "6", "7", "8", "9" },
	        { "| Espiral |", "| Lado a lado |", "| Flutuante |", "| Monóculo |", "| Decrescente |" } },
	{ "fr", { "1", "2", "3", "4", "5", "6", "7", "8", "9" },
	        { "| Spirale |", "| Mosaïque |", "| Flottant |", "| Monocle |", "| Décroît |" } },
	{ "it", { "1", "2", "3", "4", "5", "6", "7", "8", "9" },
	        { "| Spirale |", "| Affiancato |", "| Flottante |", "| Monocolo |", "| Calante |" } },
	{ "",   { "1", "2", "3", "4", "5", "6", "7", "8", "9" },
	        { "| Spiral |", "| Tile |", "| Float |", "| Monocle |", "| Dwindle |" } },
};

/* monitors */
/* The reference desk, declared rather than left to chance:
 *   eDP-1  internal, 1920x1080@60  at 0,0
 *   DP-1   external, 1920x1080@180 at 1920,0
 * Order and position are here; the MODE and adaptive-sync are not, because
 * dwl has no field for them -- see the header of this file. */
/* The mode and refresh rate are NOT here: createmon() always takes
 * wlr_output_preferred_mode(), and upstream dwl has no field to override it
 * with. ~/.config/suckless/autostart.sh sets the modes with wlr-randr once
 * the compositor is up, which is the same split the X11 branch had between
 * config.h and xrandr. Adaptive sync is the exception -- wlr-randr 0.5.0
 * has no flag for it, so it is declared here and applied by the patch
 * recorded in patches/dwl-adaptive-sync-*.diff. */
static const MonitorRule monrules[] = {
	/* name     mfact  nmaster scale layout       rotate/reflect              x     y     vrr */
	{ "eDP-1",  0.55f, 1,      1,    &layouts[0], WL_OUTPUT_TRANSFORM_NORMAL, 0,    0,    0 },
	{ "DP-1",   0.55f, 1,      1,    &layouts[0], WL_OUTPUT_TRANSFORM_NORMAL, 1920, 0,    1 },
	/* catch-all for any other output; at least one rule must exist */
	{ NULL,     0.55f, 1,      1,    &layouts[0], WL_OUTPUT_TRANSFORM_NORMAL, -1,   -1,   0 },
};

/* keyboard */
/* Brazilian ABNT2. `abnt2' is the xkb MODEL; it is also the default
 * xkb_symbols section of layout `br', so no variant is named. Passing it as
 * a variant instead is how this silently degrades to a plain `br' map. */
static const struct xkb_rule_names xkb_rules = {
	.layout = "br",
	.model = "abnt2",
};

/* dwm's X settings were a 200 ms delay and a 35 ms interval; 1000/35 is
 * about 28 repeats a second. */
static const int repeat_rate = 28;
static const int repeat_delay = 200;

/* Trackpad */
static const int tap_to_click = 1;
static const int tap_and_drag = 1;
static const int drag_lock = 1;
static const int natural_scrolling = 0;
static const int disable_while_typing = 1;
static const int left_handed = 0;
static const int middle_button_emulation = 0;
static const enum libinput_config_scroll_method scroll_method = LIBINPUT_CONFIG_SCROLL_2FG;
static const enum libinput_config_click_method click_method = LIBINPUT_CONFIG_CLICK_METHOD_BUTTON_AREAS;
static const uint32_t send_events_mode = LIBINPUT_CONFIG_SEND_EVENTS_ENABLED;
static const enum libinput_config_accel_profile accel_profile = LIBINPUT_CONFIG_ACCEL_PROFILE_ADAPTIVE;
static const double accel_speed = 0.0;
static const enum libinput_config_tap_button_map button_map = LIBINPUT_CONFIG_TAP_MAP_LRM;

/* Super, as on dwm (Mod4Mask). */
#define MODKEY WLR_MODIFIER_LOGO

#define TAGKEYS(KEY,TAG) \
	{ MODKEY,                    KEY,            view,            {.ui = 1 << TAG} }, \
	{ MODKEY|WLR_MODIFIER_CTRL,  KEY,            toggleview,      {.ui = 1 << TAG} }, \
	{ MODKEY|WLR_MODIFIER_SHIFT, KEY,            tag,             {.ui = 1 << TAG} }, \
	{ MODKEY|WLR_MODIFIER_CTRL|WLR_MODIFIER_SHIFT,KEY,toggletag,  {.ui = 1 << TAG} }

/* helper for spawning shell commands in the pre dwm-5.0 fashion */
#define SHCMD(cmd) { .v = (const char*[]){ "/bin/sh", "-c", cmd, NULL } }

/* commands */
/* The dmenu-* utilities are unchanged from the X11 branch: they speak
 * dmenu's pipe protocol and its flags, and utils/dmenu-shim translates
 * those flags to wmenu. So the argument lists below stay byte-comparable
 * with dwm/config.h -- only the colours differ. */
static const char dmenufont[]   = "Iosevka Nerd Font:size=14";
static const char col_bg[]      = "#151515";
static const char col_fg[]      = "#949494";
static const char col_sel[]     = "#ffffff";
static const char col_selfg[]   = "#151515";

#define MENUARGS "-c", "-bw", "1", "-fn", dmenufont, \
                 "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL

static const char *menucmd[]    = { "dmenu_run_desktop", MENUARGS };
static const char *clipcmd[]    = { "dmenu-clip",        MENUARGS };
static const char *cpucmd[]     = { "dmenu-cpupower",    MENUARGS };
static const char *sessioncmd[] = { "dmenu-session",     MENUARGS };
static const char *localecmd[]  = { "dmenu-locale",      MENUARGS };
static const char *termcmd[]    = { "foot", NULL };

static const char *brightnessup[]   = { "brightness-notify", "up", NULL };
static const char *brightnessdown[] = { "brightness-notify", "down", NULL };
static const char *volumeup[]       = { "pactl", "set-sink-volume", "@DEFAULT_SINK@", "+5%", NULL };
static const char *volumedown[]     = { "pactl", "set-sink-volume", "@DEFAULT_SINK@", "-5%", NULL };
static const char *volumemute[]     = { "pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle", NULL };

static const Key keys[] = {
	/* modifier                  key                  function          argument */
	{ MODKEY,                    XKB_KEY_d,           spawn,            {.v = menucmd} },
	{ MODKEY,                    XKB_KEY_Return,      spawn,            {.v = termcmd} },
	{ MODKEY,                    XKB_KEY_b,           togglebar,        {0} },
	{ MODKEY,                    XKB_KEY_j,           focusstack,       {.i = +1} },
	{ MODKEY,                    XKB_KEY_k,           focusstack,       {.i = -1} },
	{ MODKEY,                    XKB_KEY_i,           spawn,            {.v = localecmd} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_i,           incnmaster,       {.i = +1} },
	{ MODKEY,                    XKB_KEY_p,           spawn,            {.v = cpucmd} },
	{ MODKEY,                    XKB_KEY_v,           spawn,            {.v = clipcmd} },
	{ MODKEY,                    XKB_KEY_h,           setmfact,         {.f = -0.05f} },
	{ MODKEY,                    XKB_KEY_l,           setmfact,         {.f = +0.05f} },
	{ MODKEY,                    XKB_KEY_z,           zoom,             {0} },
	{ MODKEY,                    XKB_KEY_Tab,         view,             {0} },
	{ MODKEY,                    XKB_KEY_q,           killclient,       {0} },
	{ MODKEY,                    XKB_KEY_t,           setlayout,        {.v = &layouts[0]} },
	{ MODKEY,                    XKB_KEY_f,           setlayout,        {.v = &layouts[1]} },
	{ MODKEY,                    XKB_KEY_m,           setlayout,        {.v = &layouts[2]} },
	{ MODKEY,                    XKB_KEY_r,           setlayout,        {.v = &layouts[3]} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_r,           setlayout,        {.v = &layouts[4]} },
	{ MODKEY,                    XKB_KEY_space,       setlayout,        {0} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_space,       togglefloating,   {0} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_f,           togglefullscreen, {0} },
	{ MODKEY,                    XKB_KEY_0,           view,             {.ui = ~0} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_0,  tag,              {.ui = ~0} },
	{ MODKEY,                    XKB_KEY_comma,       focusmon,         {.i = WLR_DIRECTION_LEFT} },
	{ MODKEY,                    XKB_KEY_period,      focusmon,         {.i = WLR_DIRECTION_RIGHT} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_comma,        tagmon,           {.i = WLR_DIRECTION_LEFT} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_period,     tagmon,           {.i = WLR_DIRECTION_RIGHT} },

	/* applications, as on dwm */
	{ MODKEY,                    XKB_KEY_e,           spawn,            SHCMD("thunar") },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_b,           spawn,            SHCMD("brave") },

	/* Screenshot. flameshot is X11-only; grim+slurp is the Wayland pair,
	 * and wl-copy puts the result on the clipboard the way flameshot did. */
	{ 0,                         XKB_KEY_Print,       spawn,            SHCMD("grim -g \"$(slurp)\" - | wl-copy") },

	/* media keys */
	{ 0, XKB_KEY_XF86MonBrightnessUp,   spawn, {.v = brightnessup} },
	{ 0, XKB_KEY_XF86MonBrightnessDown, spawn, {.v = brightnessdown} },
	{ 0, XKB_KEY_XF86AudioRaiseVolume,  spawn, {.v = volumeup} },
	{ 0, XKB_KEY_XF86AudioLowerVolume,  spawn, {.v = volumedown} },
	{ 0, XKB_KEY_XF86AudioMute,         spawn, {.v = volumemute} },

	TAGKEYS(                     XKB_KEY_1,           0),
	TAGKEYS(                     XKB_KEY_2,           1),
	TAGKEYS(                     XKB_KEY_3,           2),
	TAGKEYS(                     XKB_KEY_4,           3),
	TAGKEYS(                     XKB_KEY_5,           4),
	TAGKEYS(                     XKB_KEY_6,           5),
	TAGKEYS(                     XKB_KEY_7,           6),
	TAGKEYS(                     XKB_KEY_8,           7),
	TAGKEYS(                     XKB_KEY_9,           8),

	/* Ctrl+Alt+Delete opens the session menu, as on dwm. */
	{ WLR_MODIFIER_CTRL|WLR_MODIFIER_ALT, XKB_KEY_Delete, spawn,  {.v = sessioncmd} },
	{ MODKEY|WLR_MODIFIER_SHIFT, XKB_KEY_q,           quit,             {0} },

	/* Ctrl-Alt-Fx is used to switch to another VT. Do not remove them. */
#define CHVT(n) { WLR_MODIFIER_CTRL|WLR_MODIFIER_ALT,XKB_KEY_F##n, chvt, {.ui = (n)} }
	CHVT(1), CHVT(2), CHVT(3), CHVT(4), CHVT(5), CHVT(6),
	CHVT(7), CHVT(8), CHVT(9), CHVT(10), CHVT(11), CHVT(12),
};

static const Button buttons[] = {
	/* {0} and not &layouts[0]: setlayout with a NULL argument TOGGLES
	 * between the last two layouts, which is what dwm/config.h binds here
	 * and what a click on the symbol means on the X11 branch. */
	{ ClkLtSymbol, 0,      BTN_LEFT,   setlayout,      {0} },
	{ ClkLtSymbol, 0,      BTN_RIGHT,  setlayout,      {.v = &layouts[2]} },
	{ ClkTitle,    0,      BTN_MIDDLE, zoom,           {0} },
	{ ClkStatus,   0,      BTN_MIDDLE, spawn,          {.v = termcmd} },
	{ ClkClient,   MODKEY, BTN_LEFT,   moveresize,     {.ui = CurMove} },
	{ ClkClient,   MODKEY, BTN_MIDDLE, togglefloating, {0} },
	{ ClkClient,   MODKEY, BTN_RIGHT,  moveresize,     {.ui = CurResize} },
	{ ClkTagBar,   0,      BTN_LEFT,   view,           {0} },
	{ ClkTagBar,   0,      BTN_RIGHT,  toggleview,     {0} },
	{ ClkTagBar,   MODKEY, BTN_LEFT,   tag,            {0} },
	{ ClkTagBar,   MODKEY, BTN_RIGHT,  toggletag,      {0} },
};

/* Super+wheel over any surface changes the volume. dwm had no equivalent;
 * dwl 0.9 added axis bindings, and this is the one that earns its place. */
static const Axis axes[] = {
	{ MODKEY, AxisUp,   spawn, {.v = volumeup} },
	{ MODKEY, AxisDown, spawn, {.v = volumedown} },
};
