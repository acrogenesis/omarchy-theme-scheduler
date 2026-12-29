#!/usr/bin/env bash

# Only a complete, NUL-free file may reach Quickshell. A missing file is
# normal on first use. Never open a FIFO or wait for its writer.
export LC_ALL=C
file=${1:?}
limit=${2:?}
[[ $limit =~ ^[1-9][0-9]{0,5}$ ]] || exit 1
[[ -e $file || -L $file ]] || exit 0
[[ -f $file && -r $file ]] || exit 1
exec <"$file" || exit 1

# With an empty delimiter, read succeeds at a NUL or the first excess
# byte. Only EOF before either gives us a valid record. C locale counts
# bytes, including multibyte characters and trailing newlines.
if IFS= read -r -d '' -n "$((limit + 1))" content; then
  exit 2
fi
printf '%s' "$content"
