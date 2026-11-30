#!/usr/bin/env bash
# qmllint over the shell:  qmllint.sh <shell dir> <QML import dir>...
# (Quickshell's and Qt's; nixpkgs splits Qt modules into separate outputs,
# so qmllint can't find even QtQuick on its own.)
#
# The QML imports its own directories as `qs`, `qs.components`, ... — a
# module Quickshell synthesises at runtime from the config directory. Lint
# can't see that, so build the same thing: a copy of the tree under qs/
# with a qmldir per directory (singletons from `pragma Singleton`).
#
# Everything is printed, but only a few categories fail the check: ones
# that mean the shell won't load (syntax errors, a misspelled type or
# module). The rest has too many false positives to gate on: Config's
# nested groups (`Config.gap.small`) are typed QObject, so every member
# access warns, and some Quickshell types aren't exposed declaratively.
set -euo pipefail

src=$(realpath "$1")
shift
imports=()
for d in "$@"; do imports+=(-I "$d"); done
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cp -r "$src" "$work/qs"
chmod -R u+w "$work/qs"

find "$work/qs" -type d | while read -r dir; do
  rel=${dir#"$work"/}
  {
    echo "module ${rel//\//.}"
    for f in "$dir"/*.qml; do
      [ -e "$f" ] || continue
      name=$(basename "$f" .qml)
      [ "$name" = shell ] && continue
      if grep -q '^pragma Singleton' "$f"; then
        echo "singleton $name 1.0 $name.qml"
      else
        echo "$name 1.0 $name.qml"
      fi
    done
  } >"$dir/qmldir"
done

mapfile -t files < <(find "$work/qs" -name '*.qml' | sort)
status=0
qmllint -I "$work" "${imports[@]}" --max-warnings -1 "${files[@]}" 2>&1 |
  sed "s|$work/||g" | tee "$work/log" || status=$?
fatal='\[(syntax|import|missing-type|duplicated-name|read-only-property)\]$'
if grep -qE "$fatal" "$work/log" || grep -q '^Error:' "$work/log"; then
  echo >&2
  echo "qmllint: errors that stop the shell loading:" >&2
  grep -E "$fatal" "$work/log" >&2 || true
  status=1
fi

# Using one of the shell's singletons (Config, Net, ...) without importing
# its module. qmllint reports that only as unqualified access, too noisy to
# gate on, and at runtime it's a ReferenceError the moment that code runs
# (e.g. a click handler), not when the shell loads. Files see their own
# directory's types without an import.
missing=$(
  grep -l '^pragma Singleton' -r "$work/qs" --include='*.qml' | while read -r single; do
    dir=$(dirname "$single")
    name=$(basename "$single" .qml)
    module=${dir#"$work"/}
    module=${module//\//.}
    for f in "${files[@]}"; do
      [ "$(dirname "$f")" = "$dir" ] && continue
      # Comments stripped; not preceded by a path or member separator.
      if sed 's|//.*||' "$f" | grep -qE "(^|[^A-Za-z0-9_./])$name\." && ! grep -qE "^import $module\$" "$f"; then
        echo "${f#"$work"/}: uses $name but doesn't import $module"
      fi
    done
  done
)
if [ -n "$missing" ]; then
  echo >&2
  echo "qmllint: singletons used without their import (ReferenceError at runtime):" >&2
  echo "$missing" >&2
  status=1
fi
exit "$status"
