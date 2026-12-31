#!/system/bin/sh
# 永久独家hook环境 runtime status. The channel is located by its private control
# filenames; the target package is decoded at runtime.
PATH=/bin:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u
[ -f /data/adb/modules/xqguard/ksud_compat.sh ] && . /data/adb/modules/xqguard/ksud_compat.sh
pkg=$(printf '\143\157\155\056\170\157\165\157\056\143\150\145\143\153')

USER_ROOT="${XQ_USER_ROOT:-/data/user}"
ksud=$(find_ksud 2>/dev/null || true)

json_bool() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\([a-z][a-z]*\).*/\1/p' | head -n 1
}
json_str() {
  if printf '%s' "$1" | tr '\n' ' ' | grep -q '"'"$2"'"[[:space:]]*:[[:space:]]*null'; then
    echo null
    return
  fi
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}
json_array() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\[\([^]]*\)\].*/\1/p' | head -n 1 | tr -d '"' | tr ',' ' ' | sed 's/  */ /g; s/^ //; s/ $//'
}
json_num() {
  printf '%s' "$1" | tr '\n' ' ' | sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -n 1
}

ZYG_AVAIL=""; ZYG_ENABLED=""; ZYG_ENGINE=""; ZYG_EXT=""; ZYG_INJ=""
ZYG_BLOCKED=""; ZYG_REBOOT=""; ZYG_BLOCKERS=""; ZYG_FAIL=""; ZYG_DETAIL=""
ZYG_STATE="unknown"; ZYG_ACTIVE="none"; ZYG_ACTIVE_NAME="未知"; ZYG_ERR=""

if [ -n "$ksud" ] && [ -x "$ksud" ]; then
  st=$(ksud_status_json "$ksud")
  if [ -n "$st" ]; then
    ZYG_AVAIL=$(json_bool "$st" engine_available)
    ZYG_ENABLED=$(json_bool "$st" enabled)
    ZYG_BLOCKED=$(json_bool "$st" startup_blocked)
    ZYG_REBOOT=$(json_bool "$st" reboot_required)
    ZYG_ENGINE=$(json_str "$st" installed_version)
    ZYG_INJ=$(json_str "$st" injection_state)
    ZYG_FAIL=$(json_num "$st" startup_failures)
    ZYG_DETAIL=$(json_str "$st" startup_failure_detail)
    ZYG_EXT=$(json_array "$st" external_providers)
    ZYG_BLOCKERS=$(json_array "$st" enable_blockers)
    # SukiSU Nova (xdovosu): no engine_available field, but built-in
    # Zygisk is present. Use monitor_running/version from its status JSON.
    case "$st" in
      *'"monitor_running"'*) [ -n "$ZYG_AVAIL" ] || ZYG_AVAIL=true ;;
    esac
    [ -n "$ZYG_ENGINE" ] || ZYG_ENGINE=$(json_str "$st" version)
    [ -n "$ZYG_INJ" ] || ZYG_INJ=$(json_bool "$st" zygote_injected)
    fa=$(json_bool "$st" fully_active)
    if [ -n "$fa" ] && [ "$fa" != "true" ] && [ "$ZYG_ENABLED" = "true" ]; then
      [ -n "$ZYG_REBOOT" ] || ZYG_REBOOT=true
    fi
    if [ -z "$ZYG_EXT" ]; then
      info=$(ksud_info_json "$ksud")
      iid=$(json_str "$info" id)
      case "$iid" in
        ''|builtin) ;;
        *) ZYG_EXT="$iid" ;;
      esac
      ist=$(json_str "$info" state)
      [ "$ist" = "reboot" ] && ZYG_REBOOT=true
    fi
    [ -n "$ZYG_EXT" ] || ZYG_EXT=none
    [ -n "$ZYG_BLOCKERS" ] || ZYG_BLOCKERS=none
    if [ "$ZYG_EXT" != "none" ]; then
      ZYG_STATE="external"
      ZYG_ACTIVE="external"
      case "$ZYG_EXT" in
        zygisksu) ZYG_ACTIVE_NAME="Zygisk Next" ;;
        rezygisk) ZYG_ACTIVE_NAME="ReZygisk" ;;
        neozygisk) ZYG_ACTIVE_NAME="NeoZygisk" ;;
        shirokozygisk) ZYG_ACTIVE_NAME="Shiroko Zygisk" ;;
        onyxzygisk) ZYG_ACTIVE_NAME="Onyx Zygisk" ;;
        yukizygisk) ZYG_ACTIVE_NAME="Yuki Zygisk" ;;
        brezygisk) ZYG_ACTIVE_NAME="Brez Zygisk" ;;
        zloader_core) ZYG_ACTIVE_NAME="ZLoader" ;;
        *) ZYG_ACTIVE_NAME="$ZYG_EXT" ;;
      esac
    elif [ "$ZYG_BLOCKED" = "true" ]; then
      ZYG_STATE="blocked"
      ZYG_ACTIVE="none"
      ZYG_ACTIVE_NAME="启动保护锁定"
    elif [ "$ZYG_ENABLED" = "true" ] && [ "$ZYG_AVAIL" = "true" ]; then
      ZYG_STATE="builtin"
      ZYG_ACTIVE="builtin"
      ZYG_ACTIVE_NAME="内置 Zygisk"
    elif [ "$ZYG_AVAIL" = "false" ]; then
      ZYG_STATE="missing"
      ZYG_ACTIVE="none"
      ZYG_ACTIVE_NAME="引擎缺失"
    elif [ "$ZYG_ENABLED" = "false" ]; then
      ZYG_STATE="disabled"
      ZYG_ACTIVE="none"
      ZYG_ACTIVE_NAME="未启用"
    else
      ZYG_ERR="Zygisk 状态不完整"
    fi
  else
    ZYG_ERR="无法读取 Zygisk 状态"
  fi
else
  ZYG_ERR="未找到 ksud"
fi

scan_target_process() {
  XQ_TARGET_PID=""
  XQ_ABI=""
  XQ_MAPPED="0"
  _pid=$(pidof "$pkg" 2>/dev/null | awk '{print $1}')
  if [ -z "$_pid" ]; then
    _cf=$(grep -l -a "^$pkg" /proc/[0-9]*/cmdline 2>/dev/null | head -n 1)
    [ -n "$_cf" ] || return 0
    _pid=${_cf#/proc/}
    _pid=${_pid%/cmdline}
  fi
  XQ_TARGET_PID="$_pid"
  _maps="/proc/$_pid/maps"
  [ -r "$_maps" ] || return 0
  if grep -q '/lib64/libart.so' "$_maps" 2>/dev/null; then
    XQ_ABI="64"
  elif grep -q '/lib/libart.so' "$_maps" 2>/dev/null; then
    XQ_ABI="32"
  fi
  if grep -q -E 'xqguard|arm64-v8a\.so' "$_maps" 2>/dev/null; then
    XQ_MAPPED="1"
  else
    XQ_MAPPED="0"
  fi
}

emit_zygisk() {
  _xqlog=0
  _xqlogok=0
  _xqa=0
  _xqf=0
  _xqreg=0
  if command -v logcat >/dev/null 2>&1; then
    _xqout=$(timeout 3 logcat -d -t 800 -s XQGuard:V 2>/dev/null) && _xqlogok=1
    case "$_xqout" in
      *'zygisk entry'*) _xqlog=1 ;;
    esac
    case "$_xqout" in
      *'A hook: report normalized'*) _xqa=1 ;;
    esac
    case "$_xqout" in
      *'F hook: history normalized'*) _xqf=1 ;;
    esac
    case "$_xqout" in
      *'zygisk entry: registerModule=1'*) _xqreg=1 ;;
    esac
  fi
  printf 'ZYG_AVAIL=%s\n' "$ZYG_AVAIL"
  printf 'ZYG_ENABLED=%s\n' "$ZYG_ENABLED"
  printf 'ZYG_ENGINE=%s\n' "$ZYG_ENGINE"
  printf 'ZYG_EXT=%s\n' "$ZYG_EXT"
  printf 'ZYG_INJ=%s\n' "$ZYG_INJ"
  printf 'ZYG_BLOCKED=%s\n' "$ZYG_BLOCKED"
  printf 'ZYG_REBOOT=%s\n' "$ZYG_REBOOT"
  printf 'ZYG_BLOCKERS=%s\n' "$ZYG_BLOCKERS"
  printf 'ZYG_FAIL=%s\n' "$ZYG_FAIL"
  printf 'ZYG_DETAIL=%s\n' "$ZYG_DETAIL"
  printf 'ZYG_STATE=%s\n' "$ZYG_STATE"
  printf 'ZYG_ACTIVE=%s\n' "$ZYG_ACTIVE"
  printf 'ZYG_ACTIVE_NAME=%s\n' "$ZYG_ACTIVE_NAME"
  printf 'ZYG_ERR=%s\n' "$ZYG_ERR"
  printf 'XQ_LOADED=%s\n' "$_xqlog"
  printf 'XQ_LOG_OK=%s\n' "$_xqlogok"
  printf 'XQ_A_CALLED=%s\n' "$_xqa"
  printf 'XQ_F_CALLED=%s\n' "$_xqf"
  printf 'XQ_REG=%s\n' "$_xqreg"
  _mod_disabled=0
  [ -f /data/adb/modules/xqguard/disable ] && _mod_disabled=1
  printf 'MOD_DISABLED=%s\n' "$_mod_disabled"
  scan_target_process
  printf 'XQ_TARGET_PID=%s\n' "$XQ_TARGET_PID"
  printf 'XQ_ABI=%s\n' "$XQ_ABI"
  printf 'XQ_MAPPED=%s\n' "$XQ_MAPPED"
}

hb=""; hb14=""; kind=""; hb_m=0; hb14_m=0
for f in "$USER_ROOT"/*/"$pkg"/no_backup/.hb7c1; do
  [ -f "$f" ] || continue
  v=$(sed -n 's/^v=//p' "$f" 2>/dev/null | head -n 1)
  dir="${f%/.hb7c1}"
  m=$(stat -c %Y "$f" 2>/dev/null)
  case "$m" in ''|*[!0-9]*) m=0 ;; esac
  if [ "$v" = "1.5" ] || [ "$v" = "1.6" ] || [ "$v" = "1.7" ] || [ "$v" = "1.8" ] || [ "$v" = "1.9" ] || [ "$v" = "1.10" ] || [ "$v" = "1.11" ] || [ "$v" = "1.12" ] || [ "$v" = "1.13" ] || [ "$v" = "1.14" ] || [ "$v" = "1.16" ] || [ "$v" = "1.17" ] || [ "$v" = "1.18" ] || [ "$v" = "1.19" ] || [ "$v" = "1.20" ] || [ "$v" = "1.21" ] || [ "$v" = "1.22" ] || [ "$v" = "1.23" ] || [ "$v" = "1.24" ] || [ "$v" = "1.25" ] || [ "$v" = "1.26" ] || [ "$v" = "1.27" ] || [ "$v" = "1.28" ] || [ "$v" = "1.29" ] || [ "$v" = "1.30" ] || [ "$v" = "1.31" ] || [ "$v" = "1.32" ] || [ "$v" = "1.33" ] || [ "$v" = "1.34" ] || [ "$v" = "1.35" ] || [ "$v" = "1.36" ] || [ "$v" = "1.37" ] || [ "$v" = "1.38" ] || [ "$v" = "1.47" ] || [ "$v" = "1.46" ] || [ "$v" = "1.45" ] || [ "$v" = "1.44" ] || [ "$v" = "1.43" ] || [ "$v" = "1.42" ] || [ "$v" = "1.41" ] || [ "$v" = "1.40" ] || [ "$v" = "1.39" ]; then
    u=$(sed -n 's/^u=//p' "$f" 2>/dev/null | head -n 1)
    owner=$(stat -c %u "$dir" 2>/dev/null)
    case "$u" in ''|*[!0-9]*) continue ;; esac
    [ -n "$owner" ] && [ "$u" = "$owner" ] || continue
    if [ -z "$hb" ] || [ "$m" -gt "$hb_m" ]; then
      hb="$f"; kind="$v"; hb_m="$m"
    fi
  elif [ "$v" = "1.4" ] && [ -z "$hb14" ]; then
    hb14="$f"; hb14_m="$m"
  fi
done
if [ -z "$hb" ] && [ -n "$hb14" ]; then
  hb="$hb14"; kind="1.4"
fi

if [ -z "$hb" ]; then
  # Manual mode: even without a heartbeat, allow the switch to be read/written
  # through the app's data directory, so it works before the target is running.
  target=""
  for d in "$USER_ROOT"/*/"$pkg"; do
    [ -d "$d" ] || continue
    target="$d"
    break
  done
  if [ -n "$target" ]; then
    en=1
    for swf in "$target/.xqguard_sw" "$target/no_backup/.sw7c1"; do
      [ -f "$swf" ] && [ ! -L "$swf" ] || continue
      tmp=$(head -c 1 "$swf" 2>/dev/null)
      case "$tmp" in 0|1) en="$tmp"; break ;; esac
    done
    emit_zygisk
    echo "RESULT=STATE_ONLY"
    echo "ENABLED=$en"
    exit 0
  fi
  emit_zygisk
  echo "RESULT=NO_CHANNEL"
  exit 0
fi

HB_V=""; HB_S=""; HB_H=""; HB_P=""; HB_ST=""; HB_B=""; HB_T=""; HB_R=""; HB_U=""
while IFS='=' read -r k val; do
  case "$k" in
    v) HB_V="$val" ;;
    s) HB_S="$val" ;;
    h) HB_H="$val" ;;
    p) HB_P="$val" ;;
    st) HB_ST="$val" ;;
    b) HB_B="$val" ;;
    t) HB_T="$val" ;;
    r) HB_R="$val" ;;
    u) HB_U="$val" ;;
  esac
done < "$hb"

hbdir="${hb%/.hb7c1}"
appdir="${hbdir%/no_backup}"
sw_manual="$appdir/.xqguard_sw"
sw_legacy="$hbdir/.sw7c1"
en=1
for swf in "$sw_manual" "$sw_legacy"; do
  [ -f "$swf" ] && [ ! -L "$swf" ] || continue
  tmp=$(head -c 1 "$swf" 2>/dev/null)
  case "$tmp" in 0|1) en="$tmp"; break ;; esac
done

run="unknown"
if [ -n "$HB_P" ] && [ -d "/proc/$HB_P" ]; then
  if [ -n "$HB_ST" ] && [ -n "$HB_B" ]; then
    rest=$(sed 's/^.*) //' "/proc/$HB_P/stat" 2>/dev/null)
    cur=$(printf '%s\n' "$rest" | awk '{print $20}' 2>/dev/null)
    boot=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
    uid_ok=1
    if [ "$kind" = "1.5" ] || [ "$kind" = "1.6" ] || [ "$kind" = "1.7" ] || [ "$kind" = "1.8" ] || [ "$kind" = "1.9" ] || [ "$kind" = "1.10" ] || [ "$kind" = "1.11" ] || [ "$kind" = "1.12" ] || [ "$kind" = "1.13" ] || [ "$kind" = "1.14" ] || [ "$kind" = "1.16" ] || [ "$kind" = "1.17" ] || [ "$kind" = "1.18" ] || [ "$kind" = "1.19" ] || [ "$kind" = "1.20" ] || [ "$kind" = "1.21" ] || [ "$kind" = "1.22" ] || [ "$kind" = "1.23" ] || [ "$kind" = "1.24" ] || [ "$kind" = "1.25" ] || [ "$kind" = "1.26" ] || [ "$kind" = "1.27" ] || [ "$kind" = "1.28" ] || [ "$kind" = "1.29" ] || [ "$kind" = "1.30" ] || [ "$kind" = "1.31" ] || [ "$kind" = "1.32" ] || [ "$kind" = "1.33" ] || [ "$kind" = "1.34" ] || [ "$kind" = "1.35" ] || [ "$kind" = "1.36" ] || [ "$kind" = "1.37" ] || [ "$kind" = "1.38" ] || [ "$kind" = "1.47" ] || [ "$kind" = "1.46" ] || [ "$kind" = "1.45" ] || [ "$kind" = "1.44" ] || [ "$kind" = "1.43" ] || [ "$kind" = "1.42" ] || [ "$kind" = "1.41" ] || [ "$kind" = "1.40" ] || [ "$kind" = "1.39" ]; then
      ruid=$(awk '/^Uid:/{print $2}' "/proc/$HB_P/status" 2>/dev/null)
      [ "$ruid" = "$HB_U" ] || uid_ok=0
    fi
    if [ "$cur" = "$HB_ST" ] && [ "$boot" = "$HB_B" ] && [ "$uid_ok" = "1" ]; then
      run="yes"
    else
      run="stale"
    fi
  else
    run="stale"
  fi
else
  run="no_process"
fi

echo "RESULT=HEARTBEAT"
echo "HB_KIND=$kind"
echo "ENABLED=$en"
echo "RUN=$run"
echo "HB_V=$HB_V"
echo "HB_S=$HB_S"
echo "HB_H=$HB_H"
echo "HB_P=$HB_P"
echo "HB_T=$HB_T"
echo "HB_R=$HB_R"
echo "HB_U=$HB_U"
emit_zygisk
