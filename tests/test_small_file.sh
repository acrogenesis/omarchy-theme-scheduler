#!/usr/bin/env bash
set -euo pipefail

script="$(dirname "$0")/../ReadSmallFile.sh"
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
file="$fixture/with spaces"

check_read() {
  local limit=$1 expected=$2 result=0
  timeout 2 bash "$script" "$file" "$limit" >"$fixture/out" || result=$?
  if [[ $result != "$expected" ]]; then
    echo "Expected status $expected, got $result at $limit bytes" >&2
    exit 1
  fi
  if [[ $expected == 0 && -f $file ]]; then
    cmp "$file" "$fixture/out"
  else
    [[ ! -s $fixture/out ]]
  fi
}

check_read 1024 0
printf 'é\n' >"$file"
check_read 3 0
check_read 2 2
printf '{}\0ignored' >"$file"
check_read 16384 2
printf '%16384s' '{}' >"$file"
check_read 16384 0
printf ' ' >>"$file"
check_read 16384 2
truncate -s 1G "$file"
check_read 16384 2
rm "$file"
mkfifo "$file"
check_read 16384 1
printf 'ok - missing, multibyte, NUL, exact limit, oversized and non-regular inputs\n'
