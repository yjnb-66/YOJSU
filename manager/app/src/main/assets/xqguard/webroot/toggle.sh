#!/system/bin/sh
# XQGuard v1.26 runtime switch writer.  It prefers a manual switch in the
# app's data dir so it works even without a heartbeat, and falls back to the
# legacy no_backup switch. Owner/SELinux context are copied from the app dir.
PATH=/bin:/system/bin:/vendor/bin:/system/xbin:$PATH
set -u
pkg=$(printf '\143\157\155\056\170\157\165\157\056\143\150\145\143\153')

val="${1:-}"
case "$val" in
  0|1) ;;
  *) echo "RESULT=BADARG"; exit 0 ;;
esac

USER_ROOT="${XQ_USER_ROOT:-/data/user}"
hb=""; hb14=""; kind=""; hb_m=0
for f in "$USER_ROOT"/*/*/no_backup/.hb7c1; do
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
    hb14="$f"
  fi
done
if [ -z "$hb" ] && [ -n "$hb14" ]; then
  hb="$hb14"; kind="1.4"
fi

if [ -n "$hb" ]; then
  appdir="${hb%/no_backup/.hb7c1}"
  if [ "$appdir" = "$hb" ]; then
    appdir="${hb%/.hb7c1}"
  fi
else
  appdir=""
  for d in "$USER_ROOT"/*/"$pkg"; do
    [ -d "$d" ] || continue
    appdir="$d"
    break
  done
  if [ -z "$appdir" ]; then
    echo "RESULT=NO_CHANNEL"
    exit 0
  fi
fi

if [ -L "$appdir" ]; then
  echo "RESULT=UNSAFE"
  exit 0
fi

write_switch() {
  sw="$1"
  dir="${sw%/*}"
  if [ -L "$sw" ] || [ -L "$dir" ]; then
    return 1
  fi
  uid=$(stat -c %u "$dir" 2>/dev/null)
  gid=$(stat -c %g "$dir" 2>/dev/null)
  ctx=$(stat -c %C "$dir" 2>/dev/null)
  case "$uid" in ''|*[!0-9]*) return 1 ;; esac
  case "$gid" in ''|*[!0-9]*) gid="$uid" ;; esac
  [ -n "$ctx" ] || return 1

  tmp="$dir/.xqguard_sw.tmp.$$"
  rm -f "$tmp" 2>/dev/null
  ( umask 077; set -C; printf '%s\n' "$val" > "$tmp" ) 2>/dev/null || {
    rm -f "$tmp" 2>/dev/null
    return 1
  }
  chown "$uid:$gid" "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  chmod 0600 "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  if command -v toybox >/dev/null 2>&1; then
    toybox chcon "$ctx" "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  elif command -v chcon >/dev/null 2>&1; then
    chcon "$ctx" "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  else
    rm -f "$tmp"
    return 1
  fi
  mv -f "$tmp" "$sw" 2>/dev/null || { rm -f "$tmp"; return 1; }
  return 0
}

if write_switch "$appdir/.xqguard_sw"; then
  echo "RESULT=SET"
  echo "ENABLED=$val"
  exit 0
fi

if [ -d "$appdir/no_backup" ] && write_switch "$appdir/no_backup/.sw7c1"; then
  echo "RESULT=SET"
  echo "ENABLED=$val"
  exit 0
fi

echo "RESULT=WRITE_FAIL"
