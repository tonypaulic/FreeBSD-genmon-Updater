#!/bin/sh
# install-fgu.sh: set up background update prefetching for the genmon
# update notifier on FreeBSD.
#
# Run from the directory containing:
#   fgu-prefetch  fgu-posix.sh  fgu.cron
#
# Usage:
#   sudo ./install-fgu.sh        install
#   sudo ./install-fgu.sh -u     uninstall (leaves pkg.conf and the pkg cache alone)

set -u

PREFETCH_DST=/usr/local/sbin/fgu-prefetch
CRON_DIR=/usr/local/etc/cron.d
CRON_DST="$CRON_DIR/fgu"
STATE_DIR=/var/db/fgu
LOCK=/var/run/fgu-prefetch.lock
PKG_CONF=/usr/local/etc/pkg.conf

SRC_DIR=$(cd "$(dirname "$0")" && pwd)

msg()  { printf '==> %s\n' "$*"; }
warn() { printf '!!  %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# ---- preflight -------------------------------------------------------------
[ "$(uname -s)" = "FreeBSD" ] || die "this installer is for FreeBSD"
[ "$(id -u)" -eq 0 ] || die "run with sudo: sudo $0"

# the desktop user who invoked sudo (owns the genmon script)
TARGET_USER=${SUDO_USER:-}
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ]; then
	die "run via sudo from your normal desktop account, not as root directly"
fi
TARGET_HOME=$(pw usershow "$TARGET_USER" | cut -d: -f9)
[ -d "$TARGET_HOME" ] || die "cannot find home directory for $TARGET_USER"
TARGET_GROUP=$(id -gn "$TARGET_USER")
GENMON_DIR="$TARGET_HOME/.local/bin"
GENMON_DST="$GENMON_DIR/fgu-posix.sh"

# ---- uninstall -------------------------------------------------------------
if [ "${1:-}" = "-u" ]; then
	msg "Uninstalling"
	rm -f "$CRON_DST" "$PREFETCH_DST" "$LOCK"
	rm -rf "$STATE_DIR"
	rm -f /tmp/fgu2.sh /tmp/fgu3.sh
	service cron restart >/dev/null 2>&1
	msg "Removed cron job, prefetch script and status files."
	msg "Left in place: $GENMON_DST (remove the genmon plugin first, then delete it)."
	exit 0
fi

for f in fgu-prefetch fgu-posix.sh fgu.cron; do
	[ -f "$SRC_DIR/$f" ] || die "missing $SRC_DIR/$f"
done

# runtime dependencies for the panel side (warn only)
MISSING=""
for c in xfce4-terminal xfconf-query xdotool xseticon notify-send timeout; do
	command -v "$c" >/dev/null 2>&1 || MISSING="$MISSING $c"
done
[ -n "$MISSING" ] && warn "not found in PATH:$MISSING (the panel script needs these)"
pkg info -e xfce4-genmon-plugin || warn "xfce4-genmon-plugin is not installed (pkg install xfce4-genmon-plugin)"

# ---- 1. prefetch script ----------------------------------------------------
msg "Installing $PREFETCH_DST"
install -o root -g wheel -m 755 "$SRC_DIR/fgu-prefetch" "$PREFETCH_DST" || die "install failed"
mkdir -p "$STATE_DIR"

# ---- 2. cron job -----------------------------------------------------------
msg "Installing cron job $CRON_DST"
mkdir -p "$CRON_DIR"
install -o root -g wheel -m 644 "$SRC_DIR/fgu.cron" "$CRON_DST" || die "install failed"
service cron restart >/dev/null || warn "could not restart cron; run: service cron restart"

# ---- 3. AUTOCLEAN must be off, or pkg empties the cache after each fetch ---
# (the cache is cleaned by the click-to-install step instead)
if [ -f "$PKG_CONF" ] && grep -q '^# added by install-fgu.sh$' "$PKG_CONF"; then
	msg "Removing AUTOCLEAN line added by an earlier version of this installer"
	sed -i '' -e '/^# added by install-fgu.sh$/d' -e '/^AUTOCLEAN = true;$/d' "$PKG_CONF"
fi
if [ "$(pkg config AUTOCLEAN 2>/dev/null)" = "yes" ]; then
	warn "AUTOCLEAN is enabled in $PKG_CONF; prefetched packages will be deleted."
	warn "Set 'AUTOCLEAN = false;' there for prefetching to work."
fi

# ---- 4. genmon script into the user's home ---------------------------------
msg "Installing panel script to $GENMON_DST"
install -d -o "$TARGET_USER" -g "$TARGET_GROUP" -m 755 "$GENMON_DIR"
install -o "$TARGET_USER" -g "$TARGET_GROUP" -m 755 "$SRC_DIR/fgu-posix.sh" "$GENMON_DST" \
	|| die "install failed"

# ---- 5. first prefetch, in the background (slow link) ----------------------
msg "Starting first prefetch in the background (log: $STATE_DIR/first-run.log)"
daemon -f -o "$STATE_DIR/first-run.log" \
	lockf -t 0 "$LOCK" "$PREFETCH_DST"

# ---- done: genmon instructions ---------------------------------------------
cat << EOF

======================================================================
 Installed.  Updates will be downloaded every 4 hours (and 5 minutes
 after boot) by root's cron.  Nothing is installed until you click.

 Remaining step: add the script to an Xfce Generic Monitor
----------------------------------------------------------------------
 1. Right-click the panel > Panel > Add New Items...
    Add "Generic Monitor" (skip this if you're reusing an existing one).

 2. Right-click the new Generic Monitor > Properties and set:
      Command:  $GENMON_DST
      Label:    (untick)
      Period:   600 s  (reading the status file is quick, but a
                notification fires on each refresh while updates
                are waiting, so don't set it too short)
    Click Save / Close.

    Keep the file name fgu-posix.sh: the script finds its own plugin
    ID by looking for that name in the panel config, so a renamed
    copy won't refresh after an install.

 3. The icon will show "checked: never" until the first prefetch
    finishes.  To follow it:
      tail -f $STATE_DIR/first-run.log
      cat $STATE_DIR/status

 Click the panel icon to install the downloaded updates.
 To uninstall:  sudo $0 -u
======================================================================
EOF

exit 0
