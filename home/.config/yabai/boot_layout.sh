#!/bin/bash
# Arrange the desktop once per boot. yabairc starts this in the background.
#
#   main space   Arc, Superhuman, Obsidian, tiled
#   own space    kitty, native fullscreen
#   scratchpad   chat and utility apps: tagged with the label alt - d would
#                give them, then hidden. alt - f summons them.
#   never        Safari, Docker Desktop and ExpressVPN are quit if they show up
#                during boot. Docker's and ExpressVPN's own autostart is off;
#                this is the backstop. Safari has no login item or reopen entry
#                to turn off -- it just appears ~30s into login. TeamViewer's
#                GUI is booted out of launchd instead (see BOOTOUT_AT_BOOT).
#
# Apps finish launching at their own pace -- Electron apps take seconds, and a
# splash window can come and go before the real one -- so a single pass would
# act on windows that do not exist yet or are about to be replaced. This
# reconciles in passes until the layout holds, then stops.
#
# Runs once per boot. yabairc runs again whenever yabai restarts, and hiding
# windows again mid-session would be wrong. --force runs it regardless, e.g.
# after a yabai restart dropped every scratchpad label.
#
# /bin/bash is 3.2 here: no associative arrays.
#
# launchd gives yabai a minimal PATH, so resolve tools here.
export PATH="/opt/homebrew/bin:$PATH"

MAIN_SPACE=1
# Names as yabai reports them in .app; `open -a` and lsappinfo take them too.
# NEVER_AT_BOOT is bundle ids, since `quit app id` takes those.
#
# Keep these out of Login Items: this script launches them once yabai is up.
# An app still mid-launch when yabai starts is dropped by yabai's startup scan
# and never retried, so its windows stay untracked (Superhuman and Granola,
# both Login Items, hit this).
MAIN_APPS=("Arc" "Superhuman" "Obsidian")
TERMINAL_APP="kitty"
PAD_APPS=("Discord" "Music" "WhatsApp Web" "Blume" "Slack" "Claude" "Messages" "Grok Bot" "Granola")
NEVER_AT_BOOT=("com.apple.Safari" "com.docker.docker" "com.express.vpn")
# launchd labels (gui domain) of apps whose GUI is a RunAtLoad + KeepAlive
# LaunchAgent. Quitting one only gets it relaunched, and `launchctl disable`
# breaks opening the app at all: TeamViewer.app is just a launcher that has
# its helper bootstrap com.teamviewer.teamviewer, then quits, so with the label
# disabled the app closes a second after opening. Bootout unloads it for this
# login only; the label stays enabled, so the app still opens on demand.
BOOTOUT_AT_BOOT=("com.teamviewer.teamviewer")

# Stray apps showed up ~30s after login. Anything opened after this much
# uptime is taken to be opened on purpose and left alone.
BOOT_WINDOW=180
# The layout has to hold this long before the script stops watching it, so a
# window an app shows a few seconds late still gets hidden.
SETTLE=10
# A running app with no window this long into the run gets a reopen event.
NUDGE_AFTER=20
# Give up on apps that never produce a window.
TIMEOUT=240

LOG=/tmp/yabai_boot_layout.log
STAMP="$HOME/.cache/yabai_boot_layout"

boot=$(sysctl -n kern.boottime | sed -E 's/^\{ sec = ([0-9]+),.*/\1/')
if [ "$1" != "--force" ]; then
  [ "$(cat "$STAMP" 2>/dev/null)" = "$boot" ] && exit 0
  mkdir -p "${STAMP%/*}" && echo "$boot" >"$STAMP"
fi

exec >"$LOG" 2>&1
log() { echo "$(date +%T) $*"; }
uptime_secs() { echo $(( $(date +%s) - boot )); }
# Takes name=<app> or bundleid=<id>. `lsappinfo find`, not `info`: Arc runs
# several processes named "Arc", and `info` answers nothing when a name is
# ambiguous.
running() { [ -n "$(lsappinfo find "$1")" ]; }

# The app's first real window: standard, not minimized.
app_window() {
  jq -c --arg app "$1" \
    'first(.[] | select(.app == $app and .subrole == "AXStandardWindow" and (."is-minimized" | not)))' <<<"$wins"
}

# An app can be running with no window -- launched hidden as a login item, or
# closed to the menu bar. A reopen event, which is what clicking its Dock icon
# sends, makes it show one. Sent once per app.
nudged="|"
nudge() {
  [ $(( $(date +%s) - start )) -ge "$NUDGE_AFTER" ] || return
  case "$nudged" in *"|$1|"*) return ;; esac
  nudged="$nudged$1|"
  # A window yabai lists but cannot control (has-ax-reference false) is not a
  # missing window, and a reopen does nothing for it. Only relaunching the app
  # makes yabai track it.
  if jq -e --arg app "$1" 'any(.[]; .app == $app and (."has-ax-reference" | not))' <<<"$wins" >/dev/null; then
    log "$1: has a window yabai is not tracking; relaunch the app to fix it"
    return
  fi
  log "$1: no window, sending reopen"
  open -g -a "$1"
}

focus_main() {
  [ "$(yabai -m query --spaces --space | jq .index)" = "$MAIN_SPACE" ] && return
  yabai -m space --focus "$MAIN_SPACE"
  # Let the switch land before anything reads is-visible.
  sleep 0.5
}

# Native fullscreen animates for about a second, and toggling again before it
# lands undoes it. So toggle, then wait for the new state to read back.
set_native_fullscreen() {
  yabai -m window "$1" --toggle native-fullscreen || return
  for _ in 1 2 3 4 5 6; do
    sleep 0.5
    [ "$(yabai -m query --windows --window "$1" | jq '."is-native-fullscreen"')" = "$2" ] && return
  done
}

# Every standard window of a main app, on the main space.
place_main() {
  local app=$1 placed=1 ws id space fs
  ws=$(jq -r --arg app "$app" \
    '.[] | select(.app == $app and .subrole == "AXStandardWindow" and (."is-minimized" | not))
         | "\(.id) \(.space) \(."is-native-fullscreen")"' <<<"$wins")
  [ -n "$ws" ] || { nudge "$app"; return 1; }
  while read -r id space fs; do
    if [ "$fs" = true ]; then
      log "$app: leaving native fullscreen"
      set_native_fullscreen "$id" false
      placed=0
    elif [ "$space" != "$MAIN_SPACE" ]; then
      log "$app: moving to space $MAIN_SPACE"
      yabai -m window "$id" --space "$MAIN_SPACE"
      placed=0
    fi
  done <<<"$ws"
  [ "$placed" = 1 ]
}

# Window ids this script tagged and hid, per PAD_APPS index.
pad_tagged=()
pad_hidden=()

# Hide a scratchpad window this script tagged. yabai's toggle only hides a
# window on the active space; anywhere else it pulls the window over instead,
# so bring it to the main space and look at that first. Succeeds when the
# window ends up off screen, whether or not it had to be hidden.
hide_pad() {
  local i=$1 w=$2 id space label
  [ "$can_hide" = 1 ] || return 0
  id=$(jq -r .id <<<"$w")
  space=$(jq -r .space <<<"$w")
  label=$(jq -r .scratchpad <<<"$w")
  [ "$space" = "$MAIN_SPACE" ] || yabai -m window "$id" --space "$MAIN_SPACE"
  focus_main
  [ "$(yabai -m query --windows --window "$id" | jq '."is-visible"')" = true ] || return 0
  yabai -m window --toggle "$label" || return 1
  # The toggle reports success even when nothing happened; check it took.
  if [ "$(yabai -m query --windows --window "$id" | jq '."is-visible"')" = true ]; then
    log "${PAD_APPS[$i]}: hide did not take"
    return 1
  fi
  pad_hidden[$i]=$id
  log "${PAD_APPS[$i]}: hidden"
}

# Same label alt - d gives (scratchpad_assign.sh): the app name lowercased,
# alphanumerics only, numbered if another window already holds it.
free_label() {
  local base taken label n=1
  base=$(tr '[:upper:]' '[:lower:]' <<<"$1" | tr -cd '[:alnum:]')
  taken=$(jq -r '.[] | select(.scratchpad != "") | .scratchpad' <<<"$wins")
  label=$base
  while printf '%s\n' "$taken" | grep -qx -- "$label"; do
    n=$((n + 1))
    label=$base$n
  done
  echo "$label"
}

place_pad() {
  local i=$1 app=${PAD_APPS[$1]} w id label
  w=$(jq -c --arg app "$app" 'first(.[] | select(.app == $app and .scratchpad != ""))' <<<"$wins")
  if [ -n "$w" ]; then
    id=$(jq -r .id <<<"$w")
    # Hidden by this script once already, or tagged before it ran (alt - d):
    # if it is on screen now, someone summoned it.
    [ "$id" = "${pad_hidden[$i]}" ] && return 0
    [ "$id" = "${pad_tagged[$i]}" ] || return 0
    # Tagged on an earlier pass while it was not on screen yet.
    hide_pad "$i" "$w"
    return
  fi

  # Nothing tagged: either the first pass, or the tagged window was a splash
  # that closed and took its label with it.
  w=$(app_window "$app")
  [ -n "$w" ] || { nudge "$app"; return 1; }
  id=$(jq -r .id <<<"$w")
  if [ "$(jq '."is-native-fullscreen"' <<<"$w")" = true ]; then
    log "$app: leaving native fullscreen"
    set_native_fullscreen "$id" false
    return 1
  fi
  label=$(free_label "$app")
  yabai -m window "$id" --scratchpad "$label" || return 1
  pad_tagged[$i]=$id
  log "$app: scratchpad $label"
  hide_pad "$i" "$(yabai -m query --windows --window "$id")"
  # Not done until a later pass sees it stay put.
  return 1
}

place_terminal() {
  local w id
  w=$(app_window "$TERMINAL_APP")
  [ -n "$w" ] || { nudge "$TERMINAL_APP"; return 1; }
  [ "$(jq '."is-native-fullscreen"' <<<"$w")" = true ] && return 0
  id=$(jq -r .id <<<"$w")
  log "$TERMINAL_APP: entering native fullscreen"
  set_native_fullscreen "$id" true
  return 1
}

# Quit apps that are not meant to start at boot, and boot out their launchd
# agents. Only while the boot window is open: past it, they were opened on
# purpose.
quit_sent=()
bootout_sent=()
quit_strays() {
  local i id label now
  [ "$(uptime_secs)" -lt "$BOOT_WINDOW" ] || return
  now=$(date +%s)
  for i in "${!NEVER_AT_BOOT[@]}"; do
    id=${NEVER_AT_BOOT[$i]}
    running "bundleid=$id" || continue
    # Give the app time to quit before asking again.
    [ $((now - ${quit_sent[$i]:-0})) -ge 15 ] || continue
    quit_sent[$i]=$now
    log "quitting $id"
    # Backgrounded: a "really quit?" prompt would otherwise stall every pass.
    osascript -e "quit app id \"$id\"" >/dev/null 2>&1 &
  done
  for i in "${!BOOTOUT_AT_BOOT[@]}"; do
    label=${BOOTOUT_AT_BOOT[$i]}
    # Exits non-zero (113) when the service is not loaded.
    launchctl print "gui/$UID/$label" >/dev/null 2>&1 || continue
    # bootout returns at once, but the service stays listed until the process
    # exits, which takes TeamViewer ~8s after SIGTERM. Do not send it again
    # meanwhile.
    [ $((now - ${bootout_sent[$i]:-0})) -ge 15 ] || continue
    bootout_sent[$i]=$now
    log "booting out $label"
    launchctl bootout "gui/$UID/$label" >/dev/null 2>&1
  done
}

for _ in $(seq 30); do
  yabai -m query --spaces >/dev/null 2>&1 && break
  sleep 1
done

# Hiding a scratchpad, focusing a space and moving a window to another space
# all go through yabai's scripting addition, and yabai reports success for them
# whether or not it is loaded. yabairc loads it with `sudo yabai --load-sa`,
# which only skips the password while the sudoers rule's sha256 matches the
# yabai binary -- so a yabai upgrade breaks it silently. Check for the socket
# its payload opens, and say so instead of "hiding" windows that stay put.
can_hide=0
for _ in 1 2 3 4 5; do
  [ -S "/tmp/yabai-sa_$(id -un).socket" ] && { can_hide=1; break; }
  sleep 1
done

log "start, uptime $(uptime_secs)s"
if [ "$can_hide" = 0 ]; then
  log "scripting addition not loaded (see /tmp/yabai_$(id -un).err.log): scratchpads get tagged but stay on screen"
  osascript -e 'display notification "Scratchpads were tagged but not hidden. The sudoers hash for yabai is probably stale." with title "yabai scripting addition not loaded"'
fi
for app in "${MAIN_APPS[@]}" "$TERMINAL_APP" "${PAD_APPS[@]}"; do
  running "name=$app" || { log "launching $app"; open -g -a "$app"; }
done

start=$(date +%s)
settled_at=
while :; do
  now=$(date +%s)
  quit_strays
  ok=0
  if wins=$(yabai -m query --windows 2>/dev/null); then
    ok=1
    for app in "${MAIN_APPS[@]}"; do place_main "$app" || ok=0; done
    for i in "${!PAD_APPS[@]}"; do place_pad "$i" || ok=0; done
    place_terminal || ok=0
  fi

  if [ "$ok" = 1 ]; then
    settled_at=${settled_at:-$now}
    [ $((now - settled_at)) -ge "$SETTLE" ] && break
  else
    settled_at=
  fi
  if [ $((now - start)) -ge "$TIMEOUT" ]; then
    # Leave focus alone: four minutes in, you are likely already working.
    log "timed out with the layout incomplete"
    break
  fi
  sleep 1
done

if [ "$ok" = 1 ]; then
  wins=$(yabai -m query --windows)
  id=$(app_window "${MAIN_APPS[0]}" | jq -r '.id // empty')
  if [ -n "$id" ]; then yabai -m window --focus "$id"; else focus_main; fi
  yabai -m space "$MAIN_SPACE" --balance
  log "layout settled"
fi

while [ "$(uptime_secs)" -lt "$BOOT_WINDOW" ]; do
  quit_strays
  sleep 2
done
log "done"
