#!/bin/sh
# hook ของ sdlc-loop: บังคับ gate ตาม skills/sdlc-mode/SKILL.md
# pre-tool-use.awk เป็นตัวตัดสิน การอนุญาตคือไม่พิมพ์อะไรเลย
# ถ้า awk ล้มเอง ให้ทิ้งผลลัพธ์แล้วปล่อยผ่าน จึงจบด้วย 0 เสมอ
dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 0
out=$(LC_ALL=C awk -f "$dir/json.awk" -f "$dir/sdlc.awk" -f "$dir/pre-tool-use.awk") || out=
[ -z "$out" ] || printf '%s\n' "$out"
exit 0
