#!/system/bin/sh
# XQGuard: enable the root manager's built-in Zygisk during installation.
# No third-party Zygisk binary is bundled. If an external provider (for example
# Zygisk Next) is already active, the built-in engine steps aside and the
# external provider keeps loading this module.
PATH=/data/adb:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u

_moddir="${MODPATH:-${0%/*}}"
if [ -f "$_moddir/ksud_compat.sh" ]; then
  . "$_moddir/ksud_compat.sh"
fi

if [ -n "${MODPATH:-}" ]; then
  chmod 755 "$MODPATH/service.sh" "$MODPATH/uninstall.sh" "$MODPATH/auto_detect.sh" "$MODPATH/ksud_compat.sh" \
    "$MODPATH/webroot/status.sh" "$MODPATH/webroot/toggle.sh" \
    "$MODPATH/webroot/maple_status.sh" \
    "$MODPATH/webroot/chunqiu_status.sh" \
    "$MODPATH/webroot/duck_status.sh" 2>/dev/null || true
fi

# Clear target AOT at install too; service.sh repeats this after every boot.
pkg=$(printf '\143\157\155\056\170\157\165\157\056\143\150\145\143\153')
if command -v cmd >/dev/null 2>&1; then
  cmd package compile --reset "$pkg" >/dev/null 2>&1 || true
  am force-stop "$pkg" >/dev/null 2>&1 || true
fi

KSUD=$(find_ksud 2>/dev/null || true)
STATE="${XQ_STATE:-/data/adb/xqguard_zygisk.state}"

say() {
  if command -v ui_print >/dev/null 2>&1; then
    ui_print "$1"
  else
    echo "$1"
  fi
}

nyazygisk_present() {
  for base in /data/adb/modules /data/adb/modules_update; do
    [ -f "$base/zygisksu/module.prop" ] || continue
    grep -q '^id=zygisksu' "$base/zygisksu/module.prop" 2>/dev/null && return 0
  done
  return 1
}

json_bool() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\([a-z][a-z]*\).*/\1/p' | head -n 1
}

json_str() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

json_array() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\[\([^]]*\)\].*/\1/p' | head -n 1 | tr -d '"' | tr ',' ' ' | sed 's/  */ /g; s/^ //; s/ $//'
}

say "—— 永久独家hook环境 内置 Zygisk 自动启动 ——"
if nyazygisk_present; then
  say "检测到 NyaZygisk / xdovoZygisk（zygisksu），跳过内置 Zygisk 自动启用。"
  say "请确保内置 Zygisk 已关闭，由 NyaZygisk 加载本模块。"
  exit 0
fi
if [ -z "$KSUD" ] || [ ! -x "$KSUD" ]; then
  say "未找到 ksud，跳过内置 Zygisk 自动启用。"
  say "请在 root 管理器中手动开启 Zygisk，然后重启设备。"
  exit 0
fi

status=$(ksud_status_json "$KSUD")
if [ -z "$status" ]; then
  say "当前 root 管理器不支持 ksud zygisk 状态查询，跳过自动启用。"
  say "请在 root 管理器中手动开启 Zygisk，然后重启设备。"
  exit 0
fi

en=$(json_bool "$status" enabled)
eng=$(json_bool "$status" engine_available)
blocked=$(json_bool "$status" startup_blocked)
ext=$(json_array "$status" external_providers)
blockers=$(json_array "$status" enable_blockers)
case "$status" in
  *'"monitor_running"'*) [ -n "$eng" ] || eng=true ;;
esac
if [ -z "$ext" ]; then
  info=$(ksud_info_json "$KSUD")
  iid=$(json_str "$info" id)
  case "$iid" in
    ''|builtin) ;;
    *) ext="$iid" ;;
  esac
fi
[ -n "$ext" ] || ext=none
[ -n "$blockers" ] || blockers=none
say "内置 Zygisk: enabled=${en:-未知} engine=${eng:-未知} external=$ext"

prev=""
changed="0"
if [ -f "$STATE" ]; then
  prev=$(sed -n 's/^prev_enabled=//p' "$STATE" 2>/dev/null | head -n 1)
  changed=$(sed -n 's/^changed=//p' "$STATE" 2>/dev/null | head -n 1)
fi
[ -n "$prev" ] || prev="${en:-unknown}"
case "$changed" in 0|1) ;; *) changed=0 ;; esac
if [ -d "${STATE%/*}" ]; then
  {
    printf 'prev_enabled=%s\n' "$prev"
    printf 'changed=%s\n' "$changed"
    printf 'external=%s\n' "$ext"
  } > "$STATE" 2>/dev/null && chmod 600 "$STATE" 2>/dev/null || true
fi

mark_changed() {
  if [ "$changed" != "1" ]; then
    changed=1
    if [ -f "$STATE" ]; then
      {
        printf 'prev_enabled=%s\n' "$prev"
        printf 'changed=1\n'
        printf 'external=%s\n' "$ext"
      } > "$STATE" 2>/dev/null && chmod 600 "$STATE" 2>/dev/null || true
    fi
  fi
}

run_ksud() {
  out=$("$KSUD" "$@" 2>&1)
  rc=$?
  if [ "$rc" -eq 0 ]; then
    [ -n "$out" ] && say "  $out"
    return 0
  fi
  say "  失败: ${out:-exit $rc}"
  return 1
}

refresh_status() {
  status=$(ksud_status_json "$KSUD")
  en=$(json_bool "$status" enabled)
  eng=$(json_bool "$status" engine_available)
  blocked=$(json_bool "$status" startup_blocked)
  ext=$(json_array "$status" external_providers)
  blockers=$(json_array "$status" enable_blockers)
  case "$status" in
    *'"monitor_running"'*) [ -n "$eng" ] || eng=true ;;
  esac
  if [ -z "$ext" ]; then
    info=$(ksud_info_json "$KSUD")
    iid=$(json_str "$info" id)
    case "$iid" in
      ''|builtin) ;;
      *) ext="$iid" ;;
    esac
  fi
  [ -n "$ext" ] || ext=none
  [ -n "$blockers" ] || blockers=none
}

if [ -n "$ext" ] && [ "$ext" != "none" ]; then
  say "检测到外部 Zygisk 提供者: $ext。它会优先加载本模块，内置引擎保持不动。"
  exit 0
fi

if [ "$eng" = "false" ]; then
  say "内置 Zygisk 引擎缺失，尝试安装引擎..."
  if ! run_ksud zygisk install-engine; then
    say "尝试 recover 恢复引擎..."
    run_ksud zygisk recover || true
  fi
  refresh_status
fi

if [ "$blocked" = "true" ]; then
  say "检测到 Zygisk 启动保护锁存，尝试清除..."
  run_ksud zygisk reset-failures || true
  refresh_status
fi

if [ "$en" != "true" ]; then
  say "启用内置 Zygisk..."
  out=$(ksud_zygisk_on "$KSUD" 2>&1)
  rc=$?
  if [ "$rc" -eq 0 ]; then
    [ -n "$out" ] && say "  $out"
    mark_changed
  else
    say "  失败: ${out:-exit $rc}"
  fi
  refresh_status
fi

if [ -x "$KSUD" ]; then
  "$KSUD" zygisk ctl rearm >/dev/null 2>&1 || true
fi
if [ "$en" = "true" ] && [ "$eng" = "true" ]; then
  say "内置 Zygisk 已启用。刷入完成后重启设备，再启动 XQCheck。"
else
  say "自动启用尚未完成：enabled=${en:-未知} engine=${eng:-未知} blockers=$blockers"
  say "请重启设备后再次刷入本模块，或在 root 管理器中手动开启 Zygisk"
fi
exit 0
