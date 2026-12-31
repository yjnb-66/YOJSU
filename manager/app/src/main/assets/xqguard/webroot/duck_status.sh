#!/system/bin/sh
# Duck Detector (com.eltavine.duckdetector) status for the WebUI.
PATH=/bin:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u
pkg=$(printf '\143\157\155\056\145\154\164\141\166\151\156\145\056\144\165\143\153\144\145\164\145\143\164\157\162')
USER_ROOT="${XQ_USER_ROOT:-/data/user}"
HB_V=""; HB_S=""; HB_H=""; HB_P=""; HB_ST=""; HB_B=""; HB_R=""; HB_U=""
hb=""; kind=""; hb_m=0; dpid=""; dabi=""; dmap="0"; de=0; df=0; di=0; dload=0
for f in "$USER_ROOT"/*/"$pkg"/no_backup/.hb7c4; do
  [ -f "$f" ] || continue
  v=$(sed -n 's/^v=//p' "$f" 2>/dev/null | head -n 1)
  [ "$v" = "1.22" ] || [ "$v" = "1.23" ] || [ "$v" = "1.24" ] || [ "$v" = "1.25" ] || [ "$v" = "1.26" ] || [ "$v" = "1.27" ] || [ "$v" = "1.28" ] || [ "$v" = "1.29" ] || [ "$v" = "1.30" ] || [ "$v" = "1.31" ] || [ "$v" = "1.32" ] || [ "$v" = "1.33" ] || [ "$v" = "1.34" ] || [ "$v" = "1.35" ] || [ "$v" = "1.36" ] || [ "$v" = "1.37" ] || [ "$v" = "1.38" ] || [ "$v" = "1.47" ] || [ "$v" = "1.46" ] || [ "$v" = "1.45" ] || [ "$v" = "1.44" ] || [ "$v" = "1.43" ] || [ "$v" = "1.42" ] || [ "$v" = "1.41" ] || [ "$v" = "1.40" ] || [ "$v" = "1.39" ] || continue
  dir="${f%/.hb7c4}"
  u=$(sed -n 's/^u=//p' "$f" 2>/dev/null | head -n 1)
  owner=$(stat -c %u "$dir" 2>/dev/null)
  case "$u" in ''|*[!0-9]*) continue ;; esac
  [ -n "$owner" ] && [ "$u" = "$owner" ] || continue
  m=$(stat -c %Y "$f" 2>/dev/null); case "$m" in ''|*[!0-9]*) m=0 ;; esac
  if [ -z "$hb" ] || [ "$m" -gt "$hb_m" ]; then hb="$f"; kind="$v"; hb_m="$m"; fi
done
en=1; run="no_heartbeat"
if [ -n "$hb" ]; then
  while IFS='=' read -r k val; do
    case "$k" in
      v) HB_V="$val" ;; s) HB_S="$val" ;; h) HB_H="$val" ;;
      p) HB_P="$val" ;; st) HB_ST="$val" ;; b) HB_B="$val" ;;
      t) HB_T="$val" ;; r) HB_R="$val" ;; u) HB_U="$val" ;;
    esac
  done < "$hb"
  hbdir="${hb%/.hb7c4}"; appdir="${hbdir%/no_backup}"; en=1
  for swf in "$appdir/.xqguard_sw" "$hbdir/.sw7c1"; do
    [ -f "$swf" ] && [ ! -L "$swf" ] || continue
    tmp=$(head -c 1 "$swf" 2>/dev/null); case "$tmp" in 0|1) en="$tmp"; break ;; esac
  done
  run="unknown"
  if [ -n "$HB_P" ] && [ -d "/proc/$HB_P" ]; then
    if [ -n "$HB_ST" ] && [ -n "$HB_B" ]; then
      rest=$(sed 's/^.*) //' "/proc/$HB_P/stat" 2>/dev/null)
      cur=$(printf '%s\n' "$rest" | awk '{print $20}' 2>/dev/null)
      boot=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)
      ruid=$(awk '/^Uid:/{print $2}' "/proc/$HB_P/status" 2>/dev/null)
      if [ "$cur" = "$HB_ST" ] && [ "$boot" = "$HB_B" ] && [ "$ruid" = "$HB_U" ]; then run="yes"; else run="stale"; fi
    else run="stale"; fi
  else run="no_process"; fi
fi
cf=$(grep -l -a "^$pkg" /proc/[0-9]*/cmdline 2>/dev/null | head -n 1)
if [ -n "$cf" ]; then
  dpid=${cf#/proc/}; dpid=${dpid%/cmdline}
  if [ -r "/proc/$dpid/maps" ]; then
    grep -q '/lib64/libart.so' "/proc/$dpid/maps" 2>/dev/null && dabi="64"
    grep -q '/lib/libart.so' "/proc/$dpid/maps" 2>/dev/null && dabi="32"
    grep -q -E 'xqguard|arm64-v8a\.so' "/proc/$dpid/maps" 2>/dev/null && dmap="1"
  fi
fi
if command -v logcat >/dev/null 2>&1; then
  out=$(timeout 3 logcat -d -t 1200 -s XQGuard:V 2>/dev/null)
  case "$out" in *'zygisk entry'*) dload=1 ;; esac
  case "$out" in *'Duck F hook: detector summary normalized'*) df=1 ;; esac
  case "$out" in *'Duck E hook: detector status normalized'*) de=1 ;; esac
  case "$out" in *'Duck I hook: integrity audit bypassed'*) di=1 ;; esac
fi
if [ -z "$hb" ]; then echo "RESULT=NO_CHANNEL"; else echo "RESULT=HEARTBEAT"; fi
echo "DUCK_KIND=$kind"
echo "DUCK_PKG=$pkg"
echo "DUCK_ENABLED=$en"
echo "DUCK_RUN=$run"
echo "DUCK_S=$HB_S"
echo "DUCK_H=$HB_H"
echo "DUCK_R=$HB_R"
echo "DUCK_V=$HB_V"
echo "DUCK_PID=$dpid"
echo "DUCK_ABI=$dabi"
echo "DUCK_MAPPED=$dmap"
echo "DUCK_F_CALLED=$df"
echo "DUCK_E_CALLED=$de"
echo "DUCK_I_CALLED=$di"
echo "DUCK_LOADED=$dload"
