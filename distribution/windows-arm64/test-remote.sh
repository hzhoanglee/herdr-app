#!/bin/bash
# Exercise launch, discovery, and stdio locally without network access or a real core.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rustc --edition=2024 --test remote.rs -o "$work/tests"
"$work/tests"
rustc --edition=2024 -Dwarnings remote.rs -o "$work/hc.exe"
export PATH="$work:$PATH" LOCALAPPDATA="$work/profile" TEST_ROOT="$work"
unset HERDR_REMOTE_HOST HERDR_REMOTE_VERSION
cat > "$work/ssh" <<'SSH'
#!/bin/bash
set -eu
[[ "$1" == -T && "$2" == -oBatchMode=yes && "$3" == -oStrictHostKeyChecking=yes ]]
[[ "${7}" == me@dev ]]
exec /bin/sh -c "${8}"
SSH
cat > "$work/hc" <<'CORE'
#!/bin/bash
set -eu
case "$1" in
  --version) echo "hc 1.2.3" ;;
  connect) cat ;;
  fail) exit 43 ;;
  echo) shift; printf '%s\n' "$@" ;;
  *) exit 44 ;;
esac
CORE
cat > "$work/herdr-app.exe" <<'APP'
#!/bin/bash
set -eu
[[ "$HERDR_APP_HOME" == "$LOCALAPPDATA/Herdr Remote" ]]
[[ "$HERDR_CORE_DIRS" == "$TEST_ROOT" && "$HERDR_REMOTE_HOST" == me@dev ]]
[[ "$HERDR_REMOTE_VERSION" == 'hc 1.2.3' ]]
[[ "$("$HERDR_CORE_DIRS/hc.exe" --version)" == 'hc 1.2.3' ]]
"$HERDR_CORE_DIRS/hc.exe" connect < "$TEST_ROOT/input" > "$TEST_ROOT/output"
touch "$TEST_ROOT/done"
APP
chmod +x "$work/ssh" "$work/hc" "$work/herdr-app.exe"
dd if=/dev/urandom of="$work/input" bs=65536 count=4 2>/dev/null
"$work/hc.exe" --herdr-launch me@dev
for ((i=0; i<100; i++)); do
  if [[ -e "$work/done" ]]; then break; fi
  sleep 0.05
done
test -f "$work/done"
cmp "$work/input" "$work/output"
export HERDR_REMOTE_HOST=me@dev
status=0
"$work/hc.exe" fail || status=$?
test "$status" = 43
literal="a'b "'$(echo injected)'
test "$("$work/hc.exe" echo "$literal")" = "$literal"
echo 'SSH transport checks passed'
