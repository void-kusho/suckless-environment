/* See LICENSE file for copyright and license details. */

#include <X11/XF86keysym.h>
#include <X11/keysym.h>

// Define commands bright and volume
static const char *brightnessup[]   = { "brightness-notify", "up", NULL };
static const char *brightnessdown[] = { "brightness-notify", "down", NULL };
static const char *volumeup[]       = { "pactl", "set-sink-volume", "@DEFAULT_SINK@", "+5%", NULL };
static const char *volumedown[]     = { "pactl", "set-sink-volume", "@DEFAULT_SINK@", "-5%", NULL };
static const char *volumemute[]     = { "pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle", NULL };


/* appearance */
static const unsigned int borderpx  = 1;        /* border pixel of windows */
static const unsigned int snap      = 32;       /* snap pixel */
static const unsigned int systraypinning = 0;   /* 0: sloppy systray follows selected monitor, >0: pin systray to monitor X */
static const unsigned int systrayonleft  = 0;   /* 0: systray in the right corner, >0: systray on left of status text */
static const unsigned int systrayspacing = 2;   /* systray spacing */
static const int systraypinningfailfirst = 1;   /* 1: if pinning fails, display systray on the first monitor, False: display systray on the last monitor*/
static const int showsystray        = 1;        /* 0 means no systray */
static const int showbar            = 1;        /* 0 means no bar */
static const int topbar             = 1;        /* 0 means bottom bar */
static const char *fonts[]          = { "Iosevka Nerd Font:size=14" };
static const char dmenufont[]       = "Iosevka Nerd Font:size=14";
static const char col_bg[]          = "#1a1b26";
static const char col_fg[]          = "#a9b1d6";
static const char col_border[]      = "#414868";
static const char col_sel[]         = "#7aa2f7";
static const char col_selfg[]       = "#1a1b26";
static const char *colors[][3]      = {
	/*               fg         bg         border   */
	[SchemeNorm] = { col_fg,    col_bg,    col_border },
	[SchemeSel]  = { col_selfg, col_sel,   col_sel    },
};

/* tagging */
/* Tag names, and the ones the bar starts with: the desktop's declared
 * default locale is ja_JP (nix/module.nix), so these are what a session
 * with no language of its own shows. localize() in dwm.c replaces them at
 * startup from the table at the bottom of this file. */
static const char *tags[] = { "一", "二", "三", "四", "五", "六", "七", "八", "九" };

static const Rule rules[] = {
	/* xprop(1):
	 *	WM_CLASS(STRING) = instance, class
	 *	WM_NAME(STRING) = title
	 */
	/* class      instance    title       tags mask     isfloating   monitor */
	{ "Gimp",     NULL,       NULL,       0,            1,           -1 },
	{ "Firefox",  NULL,       NULL,       1 << 8,       0,           -1 },
};

/* layout(s) */
static const float mfact     = 0.55; /* factor of master area size [0.05..0.95] */
static const int nmaster     = 1;    /* number of clients in master area */
static const int resizehints = 1;    /* 1 means respect size hints in tiled resizals */
static const int lockfullscreen = 1; /* 1 will force focus on the fullscreen window */
static const int refreshrate = 120;  /* refresh rate (per second) for client move/resize */

#include "fibonacci.c"
/* NOT const: localize() in dwm.c rewrites `symbol' for the session's
 * language. The arrange functions never move. */
static Layout layouts[] = {
	/* symbol     arrange function */
	{ "| Spiral |",      spiral },
	{ "| Title |",      tile },    /* first entry is default */
	{ "| Float |",      NULL },    /* no layout function means floating behavior */
	{ "| Monocle |",      monocle },
	{ "| Dwindle |",      dwindle },
};

/* The bar in the language the session was started in.
 *
 * One row per language, `lang' matched as a prefix of LANGUAGE's first
 * entry (or of LANG): "pt" catches pt_BR and pt_PT alike. The LAST row
 * has an empty prefix, which matches anything -- it is the fallback, and
 * any row after it would be unreachable.
 *
 * The tags are numerals either way; which numerals is the whole point.
 * CJK digits read as digits in ja and zh and as decoration anywhere else,
 * and 1-9 reads as digits everywhere -- so the split is by script, not by
 * language. The layout names are words, and they are what the bar shows
 * beside them.
 *
 * Keep a symbol under 31 bytes: it is copied into Monitor.ltsymbol, which
 * dwm.c sizes at 32 for exactly this. Accented and CJK characters are two
 * and three bytes each, not one.
 *
 * A language added here needs nothing else in this file -- but it does
 * need its locale generated, in i18n.supportedLocales (nix/module.nix),
 * or dmenu-locale will never offer it. */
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

/* key definitions */
#define MODKEY Mod4Mask
#define TAGKEYS(KEY,TAG) \
	{ MODKEY,                       KEY,      view,           {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask,           KEY,      toggleview,     {.ui = 1 << TAG} }, \
	{ MODKEY|ShiftMask,             KEY,      tag,            {.ui = 1 << TAG} }, \
	{ MODKEY|ControlMask|ShiftMask, KEY,      toggletag,      {.ui = 1 << TAG} },

/* helper for spawning shell commands in the pre dwm-5.0 fashion */
#define SHCMD(cmd) { .v = (const char*[]){ "/bin/sh", "-c", cmd, NULL } }

/* commands */
static char dmenumon[2] = "0"; /* component of dmenucmd, manipulated in spawn() */
static char dmenuborders[2] = "1";

static const char *dmenucmd[] = { "dmenu_run_desktop", "-c", "-bw", dmenuborders , "-m", dmenumon, "-fn", dmenufont, "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL };
static const char *clipcmd[]    = { "dmenu-clip", "-c", "-bw", dmenuborders, "-m", dmenumon, "-fn", dmenufont, "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL };
static const char *cpucmd[]     = { "dmenu-cpupower", "-c", "-bw", dmenuborders, "-m", dmenumon, "-fn", dmenufont, "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL };
static const char *sessioncmd[] = { "dmenu-session", "-c", "-bw", dmenuborders, "-m", dmenumon, "-fn", dmenufont, "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL };
static const char *localecmd[]  = { "dmenu-locale", "-c", "-bw", dmenuborders, "-m", dmenumon, "-fn", dmenufont, "-nb", col_bg, "-nf", col_fg, "-sb", col_sel, "-sf", col_selfg, NULL };
static const char *termcmd[]    = { "st", NULL };

static const Key keys[] = {
	/* modifier                     key        function        argument */
	{ MODKEY,                       XK_d,      spawn,          {.v = dmenucmd } },
	{ MODKEY,                       XK_Return, spawn,          {.v = termcmd } },
	{ MODKEY,                       XK_b,      togglebar,      {0} },
	{ MODKEY,                       XK_j,      focusstack,     {.i = +1 } },
	{ MODKEY,                       XK_k,      focusstack,     {.i = -1 } },
	{ MODKEY,                       XK_i,      spawn,          {.v = localecmd } },
	{ MODKEY|ShiftMask,             XK_i,      incnmaster,     {.i = +1 } },
	{ MODKEY,                       XK_p,      spawn,          {.v = cpucmd } },
	{ MODKEY,                       XK_h,      setmfact,       {.f = -0.05} },
	{ MODKEY,                       XK_l,      setmfact,       {.f = +0.05} },
    { 0, XF86XK_MonBrightnessUp,    spawn,     {.v = brightnessup } },
    { 0, XF86XK_MonBrightnessDown,  spawn,     {.v = brightnessdown } },
    { 0, XF86XK_AudioRaiseVolume,   spawn,     {.v = volumeup } },
    { 0, XF86XK_AudioLowerVolume,   spawn,     {.v = volumedown } },
    { 0, XF86XK_AudioMute,          spawn,     {.v = volumemute } },
    { 0, XK_Print,                  spawn,     SHCMD("flameshot gui") },
    { MODKEY,                       XK_e,      spawn,          SHCMD("thunar") },
    { MODKEY| ShiftMask,            XK_b,      spawn,          SHCMD("brave") },
	{ MODKEY,                       XK_z,      zoom,           {0} },
	{ MODKEY,                       XK_Tab,    view,           {0} },
	{ MODKEY,                       XK_q,      killclient,     {0} },
	{ MODKEY,                       XK_t,      setlayout,      {.v = &layouts[0]} },
	{ MODKEY,                       XK_f,      setlayout,      {.v = &layouts[1]} },
	{ MODKEY,                       XK_m,      setlayout,      {.v = &layouts[2]} },
	{ MODKEY,                       XK_r,      setlayout,      {.v = &layouts[3]} },
	{ MODKEY|ShiftMask,             XK_r,      setlayout,      {.v = &layouts[4]} },
	{ MODKEY,                       XK_space,  setlayout,      {0} },
	{ MODKEY|ShiftMask,             XK_space,  togglefloating, {0} },
	{ MODKEY,                       XK_0,      view,           {.ui = ~0 } },
	{ MODKEY|ShiftMask,             XK_0,      tag,            {.ui = ~0 } },
	{ MODKEY,                       XK_comma,  focusmon,       {.i = -1 } },
	{ MODKEY,                       XK_period, focusmon,       {.i = +1 } },
	{ MODKEY|ShiftMask,             XK_comma,  tagmon,         {.i = -1 } },
	{ MODKEY|ShiftMask,             XK_period, tagmon,         {.i = +1 } },
    { MODKEY,                       XK_v,      spawn,          {.v = clipcmd } },
    { ControlMask|Mod1Mask,         XK_Delete, spawn,          {.v = sessioncmd } },
	TAGKEYS(                        XK_1,                      0)
	TAGKEYS(                        XK_2,                      1)
	TAGKEYS(                        XK_3,                      2)
	TAGKEYS(                        XK_4,                      3)
	TAGKEYS(                        XK_5,                      4)
	TAGKEYS(                        XK_6,                      5)
	TAGKEYS(                        XK_7,                      6)
	TAGKEYS(                        XK_8,                      7)
	TAGKEYS(                        XK_9,                      8)
	{ MODKEY|ShiftMask,             XK_q,      quit,           {0} },
    { MODKEY|ControlMask|ShiftMask, XK_q,      quit,           {1} },
};

/* button definitions */
/* click can be ClkTagBar, ClkLtSymbol, ClkStatusText, ClkWinTitle, ClkClientWin, or ClkRootWin */
static const Button buttons[] = {
	/* click                event mask      button          function        argument */
	{ ClkLtSymbol,          0,              Button1,        setlayout,      {0} },
	{ ClkLtSymbol,          0,              Button3,        setlayout,      {.v = &layouts[2]} },
	{ ClkWinTitle,          0,              Button2,        zoom,           {0} },
	{ ClkStatusText,        0,              Button2,        spawn,          {.v = termcmd } },
	{ ClkClientWin,         MODKEY,         Button1,        movemouse,      {0} },
	{ ClkClientWin,         MODKEY,         Button2,        togglefloating, {0} },
	{ ClkClientWin,         MODKEY,         Button3,        resizemouse,    {0} },
	{ ClkTagBar,            0,              Button1,        view,           {0} },
	{ ClkTagBar,            0,              Button3,        toggleview,     {0} },
	{ ClkTagBar,            MODKEY,         Button1,        tag,            {0} },
	{ ClkTagBar,            MODKEY,         Button3,        toggletag,      {0} },
};
