#!/system/bin/sh
# XQGuard uninstall: restore the built-in Zygisk switch only when this module
# changed it during installation. External providers are never touched.
PATH=/data/adb:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u

_moddir=${0%/*}
[ -f "$_moddir/ksud_compat.sh" ] && . "$_moddir/ksud_compat.sh"

LOG=/data/adb/xqguard_zygisk.log
STATE=/data/adb/xqguard_zygisk.state
ksud=$(find_ksud 2>/dev/null || true)

say() {
  if command -v ui_print >/dev/null 2>&1; then ui_print "$1"; else echo "$1"; fi
}

nyazygisk_present() {
  for base in /data/adb/modules /data/adb/modules_update; do
    [ -f "$base/zygisksu/module.prop" ] || continue
    grep -q '^id=zygisksu' "$base/zygisksu/module.prop" 2>/dev/null && return 0
  done
  return 1
}

if nyazygisk_present; then
  say "检测到 NyaZygisk / xdovoZygisk（zygisksu），不恢复内置 Zygisk 开关。"
elif [ -f "$STATE" ]; then
  prev=$(sed -n 's/^prev_enabled=//p' "$STATE" 2>/dev/null | head -n 1)
  changed=$(sed -n 's/^changed=//p' "$STATE" 2>/dev/null | head -n 1)
  if [ "$changed" = "1" ] && [ "$prev" = "false" ] && [ -n "$ksud" ] && [ -x "$ksud" ]; then
    say "恢复内置 Zygisk 开关为安装前状态：关闭"
    ksud_zygisk_off "$ksud" >/dev/null 2>&1 || true
  elif [ "$changed" = "1" ] && [ "$prev" = "true" ] && [ -n "$ksud" ] && [ -x "$ksud" ]; then
    say "恢复内置 Zygisk 开关为安装前状态：启用"
    ksud_zygisk_on "$ksud" >/dev/null 2>&1 || true
  elif [ "$changed" = "1" ]; then
    say "未能自动恢复内置 Zygisk 开关（ksud 不可用或安装前状态未知）"
  else
    say "模块未改动内置 Zygisk 开关，保持当前设置"
  fi
fi
# Stop the auto-detection helper if the module is removed.
if [ -f /data/adb/xqguard_auto.pid ]; then
  apid=$(cat /data/adb/xqguard_auto.pid 2>/dev/null)
  [ -n "$apid" ] && kill "$apid" 2>/dev/null || true
  rm -f /data/adb/xqguard_auto.pid 2>/dev/null
fi
rm -f /data/adb/xqguard_auto.log 2>/dev/null
rm -f "$LOG" 2>/dev/null
say "XQGuard 已移除；如恢复了 Zygisk 开关，重启后生效。"
exit 0
