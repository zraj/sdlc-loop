#!/bin/sh
# บอกขั้นปัจจุบันของลูปตอนเปิดเซสชัน เงียบถ้าโปรเจกต์ไม่มี .sdlc/ACTIVE
dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 0
out=$(LC_ALL=C awk -f "$dir/json.awk" -f "$dir/sdlc.awk" -f "$dir/session-start.awk") || out=
[ -z "$out" ] || printf '%s\n' "$out"
exit 0
