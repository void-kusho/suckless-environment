# See LICENSE file for copyright and license details
# utils - suckless environment utilities

include config.mk

# Common objects (linked into utility binaries)
COMMON_OBJ = common/util.o
DMENU_OBJ  = common/dmenu.o

# Shell utilities installed alongside the binaries. dmenu is the bemenu
# shim: common/dmenu.c execs the literal name "dmenu", so one must exist on
# PATH, and on this branch the X11 dmenu package is not installed.
SCRIPTS = dmenu-shim/dmenu dmenu-shim/dmenu_path_desktop \
          dmenu-shim/dmenu_run_desktop

# Utility binaries - populated as phases add utilities
BINS = battery-notify/battery-notify brightness-notify/brightness-notify \
       dmenu-session/dmenu-session \
       dmenu-cpupower/dmenu-cpupower dmenu-clip/dmenu-clip \
       dmenu-clipd/dmenu-clipd dmenu-locale/dmenu-locale

# dmenu-locale keeps its locale-file logic in a translation unit of its
# own, so tests/test-locale.c can link the same code the binary runs.
LOCALE_OBJ = dmenu-locale/localeconf.o

all: $(COMMON_OBJ) $(DMENU_OBJ) $(BINS)

# Compilation rules for common/ subdirectory
common/util.o: common/util.c common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

common/dmenu.o: common/dmenu.c common/dmenu.h common/util.h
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

# dmenu-session
dmenu-session/dmenu-session: dmenu-session/dmenu-session.o $(COMMON_OBJ) $(DMENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

dmenu-session/dmenu-session.o: dmenu-session/dmenu-session.c common/util.h common/dmenu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# dmenu-cpupower
dmenu-cpupower/dmenu-cpupower: dmenu-cpupower/dmenu-cpupower.o $(COMMON_OBJ) $(DMENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

dmenu-cpupower/dmenu-cpupower.o: dmenu-cpupower/dmenu-cpupower.c common/util.h common/dmenu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# dmenu-clip
dmenu-clip/dmenu-clip: dmenu-clip/dmenu-clip.o $(COMMON_OBJ) $(DMENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

dmenu-clip/dmenu-clip.o: dmenu-clip/dmenu-clip.c dmenu-clip/config.h common/util.h common/dmenu.h
	$(CC) -o $@ -c $(CFLAGS) $<

# dmenu-clipd -- clipboard daemon. No X11 libraries any more: it watches
# the selection by exec'ing `wl-paste --watch', which re-runs this same
# binary with the "store" argument on every clipboard change.
dmenu-clipd/dmenu-clipd: dmenu-clipd/dmenu-clipd.o $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

dmenu-clipd/dmenu-clipd.o: dmenu-clipd/dmenu-clipd.c dmenu-clipd/config.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

# dmenu-locale
dmenu-locale/dmenu-locale: dmenu-locale/dmenu-locale.o $(LOCALE_OBJ) $(COMMON_OBJ) $(DMENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

dmenu-locale/dmenu-locale.o: dmenu-locale/dmenu-locale.c dmenu-locale/localeconf.h common/util.h common/dmenu.h
	$(CC) -o $@ -c $(CFLAGS) $<

dmenu-locale/localeconf.o: dmenu-locale/localeconf.c dmenu-locale/localeconf.h
	$(CC) -o $@ -c $(CFLAGS) $<

clean:
	rm -f $(COMMON_OBJ) $(DMENU_OBJ) $(LOCALE_OBJ)
	rm -f $(BINS)
	rm -f battery-notify/*.o
	rm -f brightness-notify/*.o
	rm -f dmenu-session/*.o
	rm -f dmenu-cpupower/*.o
	rm -f dmenu-clip/*.o
	rm -f dmenu-clipd/*.o
	rm -f dmenu-locale/*.o
	rm -f test-util test-dmenu test-locale
	rm -f tests/test-util.o tests/test-dmenu.o tests/test-locale.o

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

test-dmenu: tests/test-dmenu.o $(COMMON_OBJ) $(DMENU_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

tests/test-dmenu.o: tests/test-dmenu.c common/dmenu.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

test-locale: tests/test-locale.o $(LOCALE_OBJ) $(COMMON_OBJ)
	$(CC) -o $@ $(LDFLAGS) $^

tests/test-locale.o: tests/test-locale.c dmenu-locale/localeconf.h common/util.h
	$(CC) -o $@ -c $(CFLAGS) $<

test: test-util test-dmenu test-locale
	./test-util
	./test-dmenu
	./test-locale
