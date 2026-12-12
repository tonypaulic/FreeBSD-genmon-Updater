#!/bin/sh
# genmon update notifier and processor (POSIX sh)
# requires: xfce4-genmon-plugin xfce4-terminal xdotool xseticon
#
# dependencies:
#   fgu-prefetch	/usr/local/sbin
#   fgu-cron		/usr/local/etc/cron.d
#
# modes:
#   fgu-posix.sh             genmon output (icon, tooltip, click action)
#   fgu-posix.sh --click     open the update terminal (genmon iconclick)
#   fgu-posix.sh --install   install updates (runs inside the terminal)

# --- Settings --------------------------------------------------------

# panel icon to use to indicate update status
ICON_UPDATES_AVAILABLE="freebsd-ua"
ICON_UPTODATE="freebsd-nu"

# icon to use in notification bubble when notifying of updates
ICON_NOTIFY="freebsd-ua"

# custom icon for terminal window (full path to png file)
WIN_ICON="$HOME/.icons/freebsd-daemon.png"

# terminal color options (foreground and background)
FG="#FF7F7F"
BG="#000000"

# status file written by the background prefetch job
STATUS="/var/db/fgu/status"
PREFETCH="/usr/local/sbin/fgu-prefetch"

# --- Support Functions -----------------------------------------------

# absolute path to this script, so it can call itself
SELF=$(realpath "$0")
SCRIPT_NAME=$(basename "$SELF")
 
# find the genmon plugin id for the refresh event
plugin_id() {
	xfconf-query -c xfce4-panel -lv |
	    awk -F'[-/]' -v s="$SCRIPT_NAME" '$5 ~ /^command/ && index($0, s) { print $4; exit }'
}
 
# --install: run the updates, then refresh the panel plugin
do_install() {
	sudo freebsd-update install
	sudo pkg upgrade -U && sudo pkg clean -a -y
	sudo "$PREFETCH" -s
	echo
	echo "===== Done - Press enter to exit ====="
	read _dummy
	xfce4-panel --plugin-event="genmon-$(plugin_id):refresh:bool:true"
}
 
# --click: open a terminal running --install, and set its window icon
do_click() {
	xfce4-terminal --disable-server -T 'System Update' \
	    --color-bg "$BG" --color-text "$FG" -x "$SELF" --install &
	PID=$!
	WID=$(timeout 5 xdotool search --sync --onlyvisible --pid "$PID" | head -n 1)
	if [ -n "$WID" ]; then
		xseticon -id "$WID" "$WIN_ICON"
	fi
}

# figure out which path to take
case "${1:-}" in
	--install)	do_install; exit 0 ;;
	--click)	do_click; exit 0 ;;
	"")		;;	# no argument: fall through to genmon output
	*)		echo "usage: $SCRIPT_NAME [--click | --install]" >&2; exit 1 ;;
esac


# --- Get the data ---------------------------------------------------

# read status written by the cron job
FREEBSD_UPDATES=No
PKG_UPDATES_PKGS=""
PKG_HELD_PKGS=""
CHECKED="never"
if [ -r "$STATUS" ]; then
	FREEBSD_UPDATES=$(sed -n '1s/^BASE=//p' "$STATUS")
	CHECKED=$(sed -n '2s/^CHECKED=//p' "$STATUS")
	PKG_UPDATES_PKGS=$(sed -n 's/^U //p' "$STATUS")
	PKG_HELD_PKGS=$(sed -n 's/^H //p' "$STATUS")
fi
PKG_UPDATES_READY=$(printf '%s\n' "$PKG_UPDATES_PKGS" | grep -c .)

# held-back packages are reported in the tooltip but don't trigger the icon
HELD=""
if [ -n "${PKG_HELD_PKGS:-}" ]; then
	HELD="\n\n<b>Held back (dependency conflict):</b>\n$PKG_HELD_PKGS"
fi

# set genmon icons and tooltip, and notify if updates exist
if [ "$FREEBSD_UPDATES" = "Yes" ] || [ "$PKG_UPDATES_READY" -gt 0 ]; then
	ICON=$ICON_UPDATES_AVAILABLE
	TOOL="<b>Updates are downloaded and ready</b>\n\n"
	TOOL="${TOOL}<small>base = $FREEBSD_UPDATES\n\n"
	TOOL="${TOOL}$PKG_UPDATES_PKGS$HELD\n\nchecked: $CHECKED</small>"
	notify-send -i "$ICON_NOTIFY" "System Status" "Updates are available"
else
	ICON=$ICON_UPTODATE
	TOOL="<b>System is up to date</b>\n\n"
	TOOL="${TOOL}<small>$(uname -sr)\n\n$(pkg stats | head -3)$HELD\n\nchecked: $CHECKED</small>"
fi

# --- Show it --------------------------------------------------------

printf '<icon>%s</icon>\n' "$ICON"
printf '<iconclick>%s --click</iconclick>\n' "$SELF"
printf '<tool>%b</tool>\n' "$TOOL"

exit 0
