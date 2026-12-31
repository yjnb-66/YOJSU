#!/system/bin/sh
# Maple Detect (com.maple.detect) status for the XQGuard WebUI.
PATH=/bin:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u
pkg=$(printf '\143\157\155\056\155\141\160\154\145\056\144\145\164\145\143\164')
USER_ROOT="${XQ_USER_ROOT:-/data/user}"

emit_common() {
  echo "MAPLE_PKG=$pkg"
  echo "MAPLE_ENABLED=$en"
  echo "MAPLE_RUN=$run"
  echo "MAPLE_S=$HB_S"
  echo "MAPLE_H=$HB_H"
  echo "MAPLE_R=$HB_R"
  echo "MAPLE_V=$HB_V"
  echo "MAPLE_PID=$mpid"
  echo "MAPLE_ABI=$mabi"
  echo "MAPLE_MAPPED=$mmap"
  echo "MAPLE_G_CALLED=$mg"
  echo "MAPLE_LOADED=$mload"
}

mpid=""
mabi=""
mmap="0"
mg=0
HB_V=""; HB_S=""; HB_H=""; HB_P=""; HB_ST=""; HB_B=""; HB_T=""; HB_R=""; HB_U=""
hb=""
kind=""
hb_m=0
for f in "$USER_ROOT"/*/"$pkg"/no_backup/.hb7c2; do
  [ -f "$f" ] || continue
  v=$(sed -n 's/^v=//p' "$f" 2>/dev/null | head -n 1)
  { [ "$v" = "1.18" ] || [ "$v" = "1.19" ] || [ "$v" = "1.20" ] || [ "$v" = "1.21" ] || [ "$v" = "1.22" ] || [ "$v" = "1.23" ] || [ "$v" = "1.24" ] || [ "$v" = "1.25" ] || [ "$v" = "1.26" ] || [ "$v" = "1.27" ] || [ "$v" = "1.28" ] || [ "$v" = "1.29" ] || [ "$v" = "1.30" ] || [ "$v" = "1.31" ] || [ "$v" = "1.32" ] || [ "$v" = "1.33" ] || [ "$v" = "1.34" ] || [ "$v" = "1.35" ] || [ "$v" = "1.36" ] || [ "$v" = "1.37" ] || [ "$v" = "1.38" ] || [ "$v" = "1.47" ] || [ "$v" = "1.46" ] || [ "$v" = "1.45" ] || [ "$v" = "1.44" ] || [ "$v" = "1.43" ] || [ "$v" = "1.42" ] || [ "$v" = "1.41" ] || [ "$v" = "1.40" ] || [ "$v" = "1.39" ]; } || continue
  dir="${f%/.hb7c2}"
  u=$(sed -n 's/^u=//p' "$f" 2>/dev/null | head -n 1)
  owner=$(stat -c %u "$dir" 2>/dev/null)
  case "$u" in ''|*[!0-9]*) continue ;; esac
  [ -n "$owner" ] && [ "$u" = "$owner" ] || continue
  m=$(stat -c %Y "$f" 2>/dev/null)
  case "$m" in ''|*[!0-9]*) m=0 ;; esac
  if [ -z "$hb" ] || [ "$m" -gt "$hb_m" ]; then
    hb="$f"; kind="$v"; hb_m="$m"
  fi
done

if [ -z "$hb" ]; then
  echo "RESULT=NO_CHANNEL"
  en=1
  run="no_heartbeat"
  emit_common
  exit 0
fi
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

hbdir="${hb%/.hb7c2}"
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
    if [ "$kind" = "1.18" ] || [ "$kind" = "1.19" ] || [ "$kind" = "1.20" ] || [ "$kind" = "1.21" ] || [ "$kind" = "1.22" ] || [ "$kind" = "1.23" ] || [ "$kind" = "1.24" ] || [ "$kind" = "1.25" ] || [ "$kind" = "1.26" ] || [ "$kind" = "1.27" ] || [ "$kind" = "1.28" ] || [ "$kind" = "1.29" ] || [ "$kind" = "1.30" ] || [ "$kind" = "1.31" ] || [ "$kind" = "1.32" ] || [ "$kind" = "1.33" ] || [ "$kind" = "1.34" ] || [ "$kind" = "1.35" ] || [ "$kind" = "1.36" ] || [ "$kind" = "1.37" ] || [ "$kind" = "1.38" ] || [ "$kind" = "1.47" ] || [ "$kind" = "1.46" ] || [ "$kind" = "1.45" ] || [ "$kind" = "1.44" ] || [ "$kind" = "1.43" ] || [ "$kind" = "1.42" ] || [ "$kind" = "1.41" ] || [ "$kind" = "1.40" ] || [ "$kind" = "1.39" ]; then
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

cf=$(grep -l -a "^$pkg" /proc/[0-9]*/cmdline 2>/dev/null | head -n 1)
if [ -n "$cf" ]; then
  mpid=${cf#/proc/}
  mpid=${mpid%/cmdline}
  if [ -r "/proc/$mpid/maps" ]; then
    if grep -q '/lib64/libart.so' "/proc/$mpid/maps" 2>/dev/null; then
      mabi="64"
    elif grep -q '/lib/libart.so' "/proc/$mpid/maps" 2>/dev/null; then
      mabi="32"
    fi
    if grep -q -E 'xqguard|arm64-v8a\.so' "/proc/$mpid/maps" 2>/dev/null; then
      mmap="1"
    fi
  fi
fi

mload=0
if command -v logcat >/dev/null 2>&1; then
  out=$(timeout 3 logcat -d -t 1200 -s XQGuard:V 2>/dev/null)
  case "$out" in
    *'zygisk entry'*) mload=1 ;;
  esac
  case "$out" in
    *'Maple G hook: summary normalized'*) mg=1 ;;
  esac
fi

echo "RESULT=HEARTBEAT"
echo "MAPLE_KIND=$kind"
emit_common
