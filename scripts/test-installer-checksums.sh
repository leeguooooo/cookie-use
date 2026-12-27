#!/bin/sh
# Exercise both macOS installers offline and stop before extraction or mounting.
set -eu
cd "$(dirname "$0")/.."
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
export HOME="$d" TMPDIR="$d" COOKIE_USE_BIN_DIR="$d" COOKIE_USE_APP_DIR="$d"
export PATH="$d:/usr/bin:/bin" SCENARIO
echo archive > "$d/payload"
shasum -a 256 "$d/payload" > "$d/checksum"
cat > "$d/curl" <<'SH'
#!/bin/sh
set -eu
if [ "$2" = -o ]; then out=$3; else out=$4; fi
case "$out" in
  *.sha256)
    case "$SCENARIO" in
      missing) exit 22 ;;
      duplicate) cat "$HOME/checksum" "$HOME/checksum" > "$out" ;;
      invalid) echo INVALID > "$out" ;;
      *) cp "$HOME/checksum" "$out" ;;
    esac ;;
  *) cp "$HOME/payload" "$out"
     if [ "$SCENARIO" = corrupt ]; then echo changed >> "$out"; fi ;;
esac
SH
cat > "$d/shasum" <<'SH'
#!/bin/sh
/usr/bin/shasum "$@" || exit 1
if [ "$SCENARIO" = failed ]; then exit 1; fi
SH
for cmd in tar hdiutil; do
  printf '%s\n' '#!/bin/sh' 'touch "$HOME/unpacked"' 'exit 1' > "$d/$cmd"
done
chmod +x "$d/tar" "$d/hdiutil" "$d/curl" "$d/shasum"
failed=0
for script in install.sh install-app.sh; do
  for SCENARIO in valid failed duplicate invalid missing corrupt; do
    rm -f "$d/unpacked"
    if sh "$script" > "$d/log" 2>&1; then echo "unexpected success: $script $SCENARIO"; exit 1; fi
    if [ "$SCENARIO" = valid ]; then
      test -f "$d/unpacked" || { cat "$d/log"; exit 1; }
    elif [ -f "$d/unpacked" ]; then
      echo "$script: accepted $SCENARIO" >&2
      failed=1
    fi
  done
done
exit "$failed"
