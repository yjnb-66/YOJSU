#!/system/bin/sh
# ksud compatibility helpers: KernelSU / SukiSU Nova (xdovosu) / FinaSU.
# SukiSU Nova installs ksud at /data/adb/ksu/bin/ksud and uses
# `ksud zygisk on|off`, while classic KernelSU uses /data/adb/ksud and
# `ksud zygisk enable|disable`.

PATH=/data/adb:/data/adb/ksu/bin:/system/bin:/vendor/bin:/system/xbin:$PATH

find_ksud() {
  if [ -n "${KSUD:-}" ] && [ -x "$KSUD" ]; then
    printf '%s\n' "$KSUD"
    return 0
  fi
  for _p in /data/adb/ksu/bin/ksud /data/adb/ksud; do
    if [ -x "$_p" ]; then
      printf '%s\n' "$_p"
      return 0
    fi
  done
  command -v ksud 2>/dev/null || true
}

ksud_status_json() {
  _ksud="$1"
  [ -n "$_ksud" ] && [ -x "$_ksud" ] || return 0
  _st=$("$_ksud" zygisk status --json 2>/dev/null) || _st=""
  if [ -z "$_st" ]; then
    _st=$("$_ksud" zygisk status 2>/dev/null) || _st=""
  fi
  printf '%s' "$_st"
}

ksud_info_json() {
  _ksud="$1"
  [ -n "$_ksud" ] && [ -x "$_ksud" ] || return 0
  "$_ksud" zygisk info 2>/dev/null || true
}

# Enable built-in Zygisk. SukiSU Nova: on; classic KernelSU: enable.
ksud_zygisk_on() {
  _ksud="$1"
  [ -n "$_ksud" ] && [ -x "$_ksud" ] || return 1
  _out=$("$_ksud" zygisk on 2>&1)
  _rc=$?
  if [ "$_rc" -eq 0 ]; then
    [ -n "$_out" ] && printf '%s\n' "$_out"
    return 0
  fi
  _out2=$("$_ksud" zygisk enable 2>&1)
  _rc2=$?
  if [ "$_rc2" -eq 0 ]; then
    [ -n "$_out2" ] && printf '%s\n' "$_out2"
    return 0
  fi
  [ -n "$_out" ] && printf '%s\n' "$_out" >&2
  [ -n "$_out2" ] && printf '%s\n' "$_out2" >&2
  return 1
}

# Disable built-in Zygisk. SukiSU Nova: off; classic KernelSU: disable.
ksud_zygisk_off() {
  _ksud="$1"
  [ -n "$_ksud" ] && [ -x "$_ksud" ] || return 1
  _out=$("$_ksud" zygisk off 2>&1)
  _rc=$?
  if [ "$_rc" -eq 0 ]; then
    [ -n "$_out" ] && printf '%s\n' "$_out"
    return 0
  fi
  _out2=$("$_ksud" zygisk disable 2>&1)
  _rc2=$?
  if [ "$_rc2" -eq 0 ]; then
    [ -n "$_out2" ] && printf '%s\n' "$_out2"
    return 0
  fi
  [ -n "$_out" ] && printf '%s\n' "$_out" >&2
  [ -n "$_out2" ] && printf '%s\n' "$_out2" >&2
  return 1
}
