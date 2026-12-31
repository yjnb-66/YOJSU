#!/system/bin/sh
# XQGuard boot fallback: if the root manager's built-in Zygisk is still
# disabled and no external provider is active, enable it for the next boot.
# Enabling cannot affect the current boot, so a second reboot may be required
# when installation-time enabling did not stick.
PATH=/data/adb:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u

# Auto-detect helper: tap the target app's detection button when it enters
# the foreground. It is a background root helper and does not affect boot.
MODDIR=${0%/*}
[ -f "$MODDIR/ksud_compat.sh" ] && . "$MODDIR/ksud_compat.sh"
AUTO_SCRIPT="$MODDIR/auto_detect.sh"
AUTO_PID=/data/adb/xqguard_auto.pid
if [ -x "$AUTO_SCRIPT" ]; then
  oldpid=""
  [ -f "$AUTO_PID" ] && oldpid=$(cat "$AUTO_PID" 2>/dev/null)
  if [ -z "$oldpid" ] || ! kill -0 "$oldpid" 2>/dev/null; then
    nohup setsid "$AUTO_SCRIPT" >/dev/null 2>&1 &
    echo $! > "$AUTO_PID" 2>/dev/null
  fi
fi

LOG=/data/adb/xqguard_zygisk.log
STATE=/data/adb/xqguard_zygisk.state
ksud=$(find_ksud 2>/dev/null || true)

log() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LOG" 2>/dev/null
}

nyazygisk_present() {
  for base in /data/adb/modules /data/adb/modules_update; do
    [ -f "$base/zygisksu/module.prop" ] || continue
    grep -q '^id=zygisksu' "$base/zygisksu/module.prop" 2>/dev/null && return 0
  done
  return 1
}

# Clear XQCheck's AOT compilation once per boot. AOT callers can bypass an
# ArtMethod entry-point hook with direct calls, so starting from interpreter/JIT
# after the module has installed its hook makes interception reliable.
clear_target_aot() {
  pkg="${1:-$(printf '\143\157\155\056\170\157\165\157\056\143\150\145\143\153')}"
  command -v cmd >/dev/null 2>&1 || return 0
  i=0
  while [ "$i" -lt 10 ]; do
    if cmd package list packages "$pkg" 2>/dev/null | grep -q "^package:$pkg$"; then
      out=$(cmd package compile --reset "$pkg" 2>&1)
      rc=$?
      log "aot reset $pkg: ${out:-exit $rc}"
      am force-stop "$pkg" >/dev/null 2>&1
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  log "aot reset skipped: $pkg not found"
}
clear_target_aot
cq=$(printf '\143\157\155\056\143\150\165\156\161\151\165\156\141\164\151\166\145\143\150\145\143\153')
clear_target_aot "$cq"

if nyazygisk_present; then
  log "NyaZygisk / xdovoZygisk (zygisksu) detected; built-in zygisk left unchanged"
  exit 0
fi

json_bool() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\([a-z][a-z]*\).*/\1/p' | head -n 1
}
json_array() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\[\([^]]*\)\].*/\1/p' | head -n 1 | tr -d '"' | tr ',' ' ' | sed 's/  */ /g; s/^ //; s/ $//'
}
json_str() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

if [ -z "$ksud" ] || [ ! -x "$ksud" ]; then
  log "skip: ksud not found"
  exit 0
fi

status=$(ksud_status_json "$ksud")
if [ -z "$status" ]; then
  log "skip: zygisk status unavailable"
  exit 0
fi

ext=$(json_array "$status" external_providers)
en=$(json_bool "$status" enabled)
eng=$(json_bool "$status" engine_available)
blocked=$(json_bool "$status" startup_blocked)
# SukiSU Nova (xdovosu) has no engine_available field; its built-in engine
# is present and is enabled with `ksud zygisk on`.
case "$status" in
  *'"monitor_running"'*) [ -n "$eng" ] || eng=true ;;
esac
if [ -z "$ext" ]; then
  info=$(ksud_info_json "$ksud")
  iid=$(json_str "$info" id)
  case "$iid" in
    ''|builtin) ;;
    *) ext="$iid" ;;
  esac
fi
[ -n "$ext" ] || ext=none

if [ "$ext" != "none" ]; then
  log "external provider active ($ext); built-in zygisk left unchanged"
  exit 0
fi

if [ "$en" = "true" ] && [ "$eng" = "true" ]; then
  log "built-in zygisk already enabled"
  "$ksud" zygisk ctl rearm >/dev/null 2>&1 || true
  exit 0
fi

if [ "$eng" = "false" ]; then
  log "engine missing; trying install-engine"
  out=$("$ksud" zygisk install-engine 2>&1)
  log "install-engine: ${out:-exit $?}"
  status=$(ksud_status_json "$ksud")
  if [ -n "$status" ]; then
    en=$(json_bool "$status" enabled)
    eng=$(json_bool "$status" engine_available)
    blocked=$(json_bool "$status" startup_blocked)
    ext=$(json_array "$status" external_providers)
    case "$status" in
      *'"monitor_running"'*) [ -n "$eng" ] || eng=true ;;
    esac
    if [ -z "$ext" ]; then
      info=$(ksud_info_json "$ksud")
      iid=$(json_str "$info" id)
      case "$iid" in
        ''|builtin) ;;
        *) ext="$iid" ;;
      esac
    fi
    [ -n "$ext" ] || ext=none
  fi
fi

if [ "$ext" != "none" ]; then
  log "external provider became active ($ext); stop"
  exit 0
fi
if [ "$blocked" = "true" ]; then
  log "startup protection is active; not auto-resetting (run ksud zygisk reset-failures manually)"
  exit 0
fi
if [ "$en" = "true" ]; then
  log "built-in zygisk already enabled; engine_available=$eng"
  "$ksud" zygisk ctl rearm >/dev/null 2>&1 || true
  exit 0
fi

log "enabling built-in zygisk (on/enable)"
out=$(ksud_zygisk_on "$ksud" 2>&1)
rc=$?
log "enable: ${out:-exit $rc}"
if [ "$rc" -ne 0 ]; then
  exit 0
fi

# Record that this module changed the built-in switch, so uninstall can
# restore the pre-install value. Preserve an earlier pre-install value.
prev=""; changed="0"
if [ -f "$STATE" ]; then
  prev=$(sed -n 's/^prev_enabled=//p' "$STATE" 2>/dev/null | head -n 1)
  changed=$(sed -n 's/^changed=//p' "$STATE" 2>/dev/null | head -n 1)
fi
[ -n "$prev" ] || prev=false
{
  printf 'prev_enabled=%s\n' "$prev"
  printf 'changed=1\n'
  printf 'external=none\n'
} > "$STATE" 2>/dev/null && chmod 600 "$STATE" 2>/dev/null || true

exit 0
