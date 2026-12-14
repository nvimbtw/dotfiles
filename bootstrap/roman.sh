#!/bin/sh
# Roman numerals for the status-line folio (see ~/.tmux.conf) —
# uppercase, matching the eww bar's workspace folio.
n=${1:-0}
out=""
for p in 10:X 9:IX 5:V 4:IV 1:I; do
    v=${p%%:*}; s=${p#*:}
    while [ "$n" -ge "$v" ]; do out="$out$s"; n=$((n - v)); done
done
printf '%s' "${out:-0}"
