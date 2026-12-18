# See LICENSE file for copyright and license details
# utils - suckless environment utilities

include config.mk

# Common objects (linked into utility binaries)
COMMON_OBJ = common/util.o
MENU_OBJ  = common/menu.o

# Shell utilities installed alongside the binaries. `menu' is the bemenu
# shim: common/menu.c execs that literal name, so one must exist on PATH.
# It speaks dmenu's flags because these utilities were written against
# dmenu, but the X11 dmenu package is not installed on this branch and the
# program underneath is bemenu.
SCRIPTS = menu-shim/menu menu-shim/menu-path-desktop \
          menu-shim/menu-run-desktop

# Utility binaries - populated as phases add utilities
BINS = battery-notify/battery-notify brightness-notify/brightness-notify \
       menu-session/menu-session \
       menu-cpupower/menu-cpupower menu-clip/menu-clip \
       menu-clipd/menu-clipd menu-locale/menu-locale

# menu-locale keeps its locale-file logic in a translation unit of its
# own, so tests/test-locale.c can link the same code the binary runs.
LOCALE_OBJ = menu-locale/localeconf.o

all: $(COMMON_OBJ) $(MENU_OBJ) $(BINS)

# Compilation rules for common/ subdirectory
common/util.o: common/util.c common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

common/menu.o: common/menu.c common/menu.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

# battery-notify
battery-notify/battery-notify: battery-notify/battery-notify.o $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

battery-notify/battery-notify.o: battery-notify/battery-notify.c battery-notify/config.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

# brightness-notify
brightness-notify/brightness-notify: brightness-notify/brightness-notify.o $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

brightness-notify/brightness-notify.o: brightness-notify/brightness-notify.c brightness-notify/config.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

# menu-session
menu-session/menu-session: menu-session/menu-session.o $(COMMON_OBJ) $(MENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

menu-session/menu-session.o: menu-session/menu-session.c common/util.h common/menu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# menu-cpupower
menu-cpupower/menu-cpupower: menu-cpupower/menu-cpupower.o $(COMMON_OBJ) $(MENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

menu-cpupower/menu-cpupower.o: menu-cpupower/menu-cpupower.c common/util.h common/menu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# menu-clip
menu-clip/menu-clip: menu-clip/menu-clip.o $(COMMON_OBJ) $(MENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

menu-clip/menu-clip.o: menu-clip/menu-clip.c menu-clip/config.h common/util.h common/menu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# menu-clipd -- clipboard daemon. No X11 libraries any more: it watches
# the selection by exec'ing `wl-paste --watch', which re-runs this same
# binary with the "store" argument on every clipboard change.
menu-clipd/menu-clipd: menu-clipd/menu-clipd.o $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

menu-clipd/menu-clipd.o: menu-clipd/menu-clipd.c menu-clipd/config.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

# menu-locale
menu-locale/menu-locale: menu-locale/menu-locale.o $(LOCALE_OBJ) $(COMMON_OBJ) $(MENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

menu-locale/menu-locale.o: menu-locale/menu-locale.c menu-locale/localeconf.h common/util.h common/menu.h
	$(CC) -o $@ -c $(CFLAGS) $<

menu-locale/localeconf.o: menu-locale/localeconf.c menu-locale/localeconf.h
	$(CC) -o $@ -c $(CFLAGS) $<

clean:
	rm -f $(COMMON_OBJ) $(MENU_OBJ) $(LOCALE_OBJ)
	rm -f $(BINS)
	rm -f battery-notify/*.o
	rm -f brightness-notify/*.o
	rm -f menu-session/*.o
	rm -f menu-cpupower/*.o
	rm -f menu-clip/*.o
	rm -f menu-clipd/*.o
	rm -f menu-locale/*.o
	rm -f test-util test-menu test-locale
	rm -f tests/test-util.o tests/test-menu.o tests/test-locale.o

install: all
	mkdir -p "$(DESTDIR)$(PREFIX)/bin"
	@for bin in $(BINS) $(SCRIPTS); do \
		cp -f "$$bin" "$(DESTDIR)$(PREFIX)/bin/$$(basename $$bin)"; \
		chmod 755 "$(DESTDIR)$(PREFIX)/bin/$$(basename $$bin)"; \
	done

uninstall:
	@for bin in $(BINS) $(SCRIPTS); do \
		rm -f "$(DESTDIR)$(PREFIX)/bin/$$(basename $$bin)"; \
	done

.PHONY: all clean install uninstall test

# Test targets (not installed)
test-util: tests/test-util.o $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

tests/test-util.o: tests/test-util.c common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

test-menu: tests/test-menu.o $(COMMON_OBJ) $(MENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

tests/test-menu.o: tests/test-menu.c common/menu.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

test-locale: tests/test-locale.o $(LOCALE_OBJ) $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

tests/test-locale.o: tests/test-locale.c menu-locale/localeconf.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

test: test-util test-menu test-locale
	./test-util
	./test-menu
	./test-locale
