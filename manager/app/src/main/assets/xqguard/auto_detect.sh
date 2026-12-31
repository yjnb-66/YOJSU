#!/system/bin/sh
# XQGuard auto-detect helper: when the target app is in the foreground and
# its start/retry detection button is visible, tap it once per app entry.
PATH=/data/adb:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u

pkg=$(printf '\143\157\155\056\170\157\165\157\056\143\150\145\143\153')
UI=/data/local/tmp/xqguard_ui.xml
LOG=/data/adb/xqguard_auto.log
armed=1
last_pid=""

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LOG" 2>/dev/null
}

is_foreground() {
  dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | grep -q "$pkg" && return 0
  dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus|mFocusedApp' | grep -q "$pkg" && return 0
  return 1
}

find_button() {
  [ -s "$UI" ] || return 1
  line=$(grep -o '<node[^>]*>' "$UI" 2>/dev/null | grep -E 'text="(开始初筛|开始深度核验|开始专项核验|重新核验)"|content-desc="(开始初筛|开始深度核验|开始专项核验|重新核验)"' | head -n 1)
  [ -n "$line" ] || return 1
  bounds=$(printf '%s\n' "$line" | sed -n 's/.*bounds="\[\([0-9][0-9]*\),\([0-9][0-9]*\)\]\[\([0-9][0-9]*\),\([0-9][0-9]*\)\]".*/\1 \2 \3 \4/p')
  set -- $bounds
  [ $# -eq 4 ] || return 1
  x=$(( ($1 + $3) / 2 ))
  y=$(( ($2 + $4) / 2 ))
  input tap "$x" "$y" >/dev/null 2>&1
  armed=0
  log "auto tap $pkg x=$x y=$y"
  return 0
}

while true; do
  if [ -f /data/adb/xqguard_auto_disable ]; then
    sleep 5
    continue
  fi
  pid=$(pidof "$pkg" 2>/dev/null | tr ' ' '\n' | head -n 1)
  if [ -z "$pid" ]; then
    armed=1
    last_pid=""
    sleep 3
    continue
  fi
  if [ "$pid" != "$last_pid" ]; then
    armed=1
    last_pid="$pid"
  fi
  if ! is_foreground; then
    armed=1
    sleep 2
    continue
  fi
  if [ "$armed" = "1" ]; then
    rm -f "$UI"
    timeout 5 uiautomator dump "$UI" >/dev/null 2>&1
    find_button || true
  fi
  sleep 2
done
