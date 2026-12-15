#!/bin/sh
# ป้อน JSON ของ hook ให้สคริปต์จริง แล้วตรวจสิ่งที่ Claude Code มองเห็น
# รัน: sh tests/test-gate.sh  (เทสใช้ jq กับ git ส่วน hook ใช้แค่ sh กับ awk)
set -u

REPO=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd) || exit 1
HOOKS=$REPO/plugins/sdlc-loop/hooks
TEMPLATES=$REPO/plugins/sdlc-loop/skills/sdlc-mode/templates
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
FAILURES=0
CASE=

# ผลตรวจเขียนลงไฟล์ เพราะบางเคสตรวจใน subshell
: > "$TMP/results"
fail() { echo fail >> "$TMP/results"; printf 'FAIL [%s] %s\n' "$CASE" "$1"; }
is() {
  if [ "$2" = "$1" ]; then echo ok >> "$TMP/results"; else fail "$3: expected $1, got $2"; fi
}

# เริ่มเคสใหม่ด้วยโปรเจกต์ว่าง
new() {
  CASE=$1
  ROOT=$TMP/$1/project
  mkdir -p "$ROOT"
}
put() { mkdir -p "$(dirname -- "$ROOT/$1")" && printf '%s' "$2" > "$ROOT/$1"; }
activate() { put .sdlc/ACTIVE "slug: ${2:-demo}
type: ${1:-feature}
"; }
doc() { put ".sdlc/demo/$1" "# $1

---
สถานะ: $2
"; }

# run <script> โดยรับ payload ทาง stdin ตั้ง OUT และ STATUS
run() {
  OUT=$(CLAUDE_PROJECT_DIR=$ROOT "$HOOKS/$1")
  STATUS=$?
}

# decide <tool> <tool_input JSON> พิมพ์ allow, ask หรือ deny
decide() {
  OUT=$(jq -nc --arg cwd "$ROOT" --arg tool "$1" --argjson input "$2" \
    '{hook_event_name: "PreToolUse", cwd: $cwd, tool_name: $tool, tool_input: $input}' |
    CLAUDE_PROJECT_DIR=$ROOT "$HOOKS/pre-tool-use.sh") || { echo "exit-$?"; return; }
  [ -n "$OUT" ] || { echo allow; return; }
  # การอนุญาตต้องเป็นความเงียบ เพราะ "allow" จะข้าม permission prompt ของผู้ใช้
  printf '%s' "$OUT" | jq -r '.hookSpecificOutput |
    if .hookEventName == "PreToolUse" and (.permissionDecisionReason | length) > 0
      and (.permissionDecision == "deny" or .permissionDecision == "ask")
    then .permissionDecision else "bad-output" end'
}

write() { decide Write "$(jq -nc --arg p "$ROOT/$1" --arg c "${2-x}" '{file_path: $p, content: $c}')"; }
edit() {
  decide Edit "$(jq -nc --arg p "$ROOT/$1" --arg o "$2" --arg n "$3" --argjson all "${4:-false}" \
    '{file_path: $p, old_string: $o, new_string: $n, replace_all: $all}')"
}
run_bash() { decide Bash "$(jq -nc --arg c "$1" '{command: $c}')"; }

check() {
  expected=$1
  shift
  for command; do is "$expected" "$(run_bash "$command")" "$command"; done
}

template() { cat "$TEMPLATES/$1"; }

# ---------- ไม่มี ACTIVE ----------

new no-active
is allow "$(write src/app.py)" "write code"
is allow "$(write .sdlc/demo/spec.md 'สถานะ: Accepted')" "write accepted spec"
check allow "git push origin main" "rm -rf .sdlc"
printf '{"hook_event_name":"SessionStart","cwd":"%s"}' "$ROOT" > "$TMP/in"
run session-start.sh < "$TMP/in"
is "0:" "$STATUS:$OUT" "session start is silent"

# ---------- ลำดับเอกสารและโค้ด ----------

new order; activate
is allow "$(write .sdlc/demo/intent.md "$(template intent.md)")" "intent is free"
doc intent.md Draft
is deny "$(write .sdlc/demo/spec.md "$(template spec.md)")" "spec waits for intent"
doc intent.md Accepted
is allow "$(write .sdlc/demo/spec.md "$(template spec.md)")" "spec after intent"
doc spec.md 'Draft | Accepted'
is deny "$(write .sdlc/demo/plan.md "$(template plan.md)")" "plan waits for spec"
doc spec.md Accepted
is allow "$(write .sdlc/demo/plan.md "$(template plan.md)")" "plan after spec"
input=$(jq -nc --arg p "$ROOT/.sdlc/demo/plan.md" '{file_path: $p, edits: []}')
is allow "$(decide MultiEdit "$input")" "empty edits on a missing file"
doc plan.md Draft
is deny "$(write src/app.py)" "write before plan"
run pre-tool-use.sh <<JSON
{"hook_event_name":"PreToolUse","cwd":"$ROOT","tool_name":"Write","tool_input":{"file_path":"$ROOT/a.py","content":"x"}}
JSON
printf '%s' "$OUT" | grep -q 'ยังแก้โค้ดไม่ได้' || fail "Thai deny reason is garbled"
is deny "$(edit src/app.py a b)" "edit before plan"
input=$(jq -nc --arg p "$ROOT/a.py" '{file_path: $p, edits: [{old_string: "a", new_string: "b"}]}')
is deny "$(decide MultiEdit "$input")" "multiedit before plan"
input=$(jq -nc --arg p "$ROOT/n.ipynb" '{notebook_path: $p, new_source: "x"}')
is deny "$(decide NotebookEdit "$input")" "notebook before plan"
for name in CLAUDE.md REVIEW.md bands.yaml; do is allow "$(write "$name")" "$name is free"; done
input=$(jq -nc --arg p "$TMP/order/plans/p.md" '{file_path: $p, content: "x"}')
is allow "$(decide Write "$input")" "outside the project"
doc plan.md Accepted
is allow "$(write src/app.py)" "write after plan"
rm "$ROOT/.sdlc/demo/plan.md"
activate bugfix
is allow "$(write src/app.py)" "bugfix needs no plan"

# ---------- การอนุมัติเป็นของคน ----------

new approval; activate
rel=.sdlc/demo/intent.md
grep -q 'Draft | Accepted | Rejected' "$TEMPLATES/intent.md" || fail "intent template changed"
is allow "$(write $rel "$(template intent.md)")" "template write"
is deny "$(write $rel 'สถานะ: Accepted')" "write Accepted"
is deny "$(write $rel 'สถานะ: Rejected')" "write Rejected"
put $rel "$(template intent.md)"
is deny "$(edit $rel 'Draft | Accepted | Rejected' Accepted)" "flip status"
is deny "$(edit $rel '<Product Owner>' คุณสมศรี)" "sign"
is allow "$(edit $rel '<YYYY-MM-DD>' 2026-12-14)" "fill date"
is allow "$(edit $rel 'Draft | Accepted | Rejected' Draft)" "set Draft"
doc intent.md Accepted
put .sdlc/demo/spec.md "$(template spec.md)"
is deny "$(edit .sdlc/demo/spec.md 'เซ็นรับโดย: <Product Owner>' 'เซ็นรับโดย: คุณสมศรี')" "spec signature"
put $rel 'สถานะ: Draft
'
input=$(jq -nc --arg p "$ROOT/$rel" '{file_path: $p, edits: [
  {old_string: "Draft", new_string: "Pending"}, {old_string: "Pending", new_string: "Accepted"}]}')
is deny "$(decide MultiEdit "$input")" "multiedit in sequence"
put $rel 'word Draft
สถานะ: Draft
'
is allow "$(edit $rel Draft Accepted)" "first match only"
is deny "$(edit $rel Draft Accepted true)" "replace_all reaches status"
is allow "$(edit $rel nope 'สถานะ: Accepted')" "missing old_string is left to the tool"
# payload ที่ escape ภาษาไทยเป็น \uXXXX ต้องไม่หลุด gate
printf '{"hook_event_name":"PreToolUse","cwd":"%s","tool_name":"Write","tool_input":{"file_path":"%s","content":"%s"}}' \
  "$ROOT" "$ROOT/$rel" 'สถานะ: Accepted 😀' > "$TMP/in"
run pre-tool-use.sh < "$TMP/in"
is deny "$(printf '%s' "$OUT" | jq -r .hookSpecificOutput.permissionDecision)" "escaped Thai status"

# ---------- ตัวอย่างใน examples/ ----------

new example
mkdir -p "$ROOT/.sdlc"
cp -R "$REPO/examples/.sdlc/export-csv" "$ROOT/.sdlc/export-csv"
activate feature export-csv
is allow "$(write api/routes/reports.ts)" "accepted example unlocks code"
is allow "$(edit .sdlc/export-csv/plan.md '5,000 แถว' '2,000 แถว')" "unrelated edit"
is deny "$(edit .sdlc/export-csv/plan.md คุณวิชัย คนอื่น)" "change approver"

# ---------- .sdlc/ACTIVE ----------

new active
is allow "$(write .sdlc/ACTIVE 'slug: demo
type: feature')" "create feature"
is ask "$(write .sdlc/ACTIVE 'slug: demo
type: bugfix')" "create bugfix"
is deny "$(write .sdlc/ACTIVE 'slug: ../../x
type: feature')" "bad slug"
activate
is allow "$(write .sdlc/ACTIVE 'slug: demo
type: feature')" "rewrite same"
is deny "$(write .sdlc/ACTIVE 'slug: demo
type: bugfix')" "change type"
is deny "$(edit .sdlc/ACTIVE demo other)" "change slug"
check deny "rm .sdlc/ACTIVE" "rm -rf .sdlc" "cd .sdlc && rm -f ACTIVE" "mv .sdlc/ACTIVE /tmp/a" \
  "echo 'type: bugfix' > .sdlc/ACTIVE" "printf x | tee .sdlc/ACTIVE" 'rm $CLAUDE_PROJECT_DIR/.sdlc/*' \
  "printf 'slug: a\\ntype: bugfix\\n' > .sdlc/ACTIVE"
check allow "cat .sdlc/ACTIVE" "rm -rf build" "rm .sdlc/demo/notes.md" "rm *" "rm -rf ./*"
ln -s "$ROOT/.sdlc" "$ROOT/link"
check deny "rm link/ACTIVE" "cd link; rm ACTIVE" "echo > link/ACTIVE"
# path จากโมเดลต้องไม่ถูก shell รัน
is deny "$(write "a'; touch $TMP/PWNED; '.py")" "quoted path"
is deny "$(write "\$(touch $TMP/PWNED).py")" "substitution path"
[ ! -e "$TMP/PWNED" ] || fail "path was executed"

# ---------- คำสั่ง ----------

new commands; activate
git init -q "$ROOT"
on_branch() { git -C "$ROOT" symbolic-ref HEAD "refs/heads/$1"; }
on_branch main
check deny "git push origin main" "git push origin HEAD:refs/heads/master" "git push" "git push origin" \
  "git push -u origin HEAD" "npm test && git push origin main" "git status
git push origin main" "git fetch; git -C . push origin feat:main" "git push origin :main" "git push --all" \
  "git push 2>&1" "git push origin 2>&1 | tail -5" "git push > out.log" "(git push)" \
  'echo $(git push origin main)' "git push;
git status" "git push \\
origin main"
on_branch feat/x
check allow "git push" "git push -u origin feat/x" "git push origin main-fix"
check deny "git push origin main" "git switch main && git push"
check allow "git checkout -b feat/y && git push -u origin HEAD"
check deny "git push -f origin main" "git push --force-with-lease origin master" "git push origin +main"
on_branch main
check deny "git push --force"
on_branch feat/x
check ask "git push -f origin feat/x" "git push origin +feat/x" "git push --force origin feat/x"
on_branch main
check allow 'git commit -m "docs: never git push origin main; gh pr merge"' "echo 'a && git push origin main'" \
  "ls # git push origin main" "git commit -F - <<'EOF'
rule: don't
git push origin main
EOF" 'git commit -m "$(cat <<'\''EOF'\''
say "no"
git push origin main
EOF
)"' 'echo "unclosed'
check deny "gh pr review 3 --approve" "gh pr review -a"
check allow "gh pr review 3 --comment -b lgtm" "gh pr view 3" "npm run build" "kubectl get pods" "terraform plan" "vercel"
check ask "gh pr merge 3 --squash" "npm run deploy" "pnpm deploy" "yarn deploy" "kubectl -n prod apply -f x.yaml" \
  "terraform apply" "fly deploy" "vercel --prod" "npm test && fly deploy"

# บรรทัดที่ต่อด้วย \ ต้องถูกอ่านแบบเดียวกับ shell
on_branch main
check deny 'git pu\
sh origin main' 'git pu\
sh' 'git push origin ma\
in' 'echo a\\
git push origin main' 'ls # note \
git push origin main' 'cat <<EOF \
&& git push origin main
body
EOF' "cat <<'EOF'
don't
EOF
git pu\\
sh origin main"
check allow 'echo foo \
git push origin main' 'git push \
  origin feat/x' "echo 'a \\
git push origin main'"

# comment ไม่ใช่คำสั่ง และเครื่องหมายคำพูดใน comment ต้องไม่ปิดการตรวจ
on_branch main
check deny "git push origin main # don't" "ls # it's fine
git push origin main" 'echo "#x"; git push origin main' 'echo a\ #b; git push origin main' 'ls # see <<EOF
git push origin main
EOF'
check allow "ls # don't; git push origin main" 'echo "a # b" # git push origin main' 'echo ${#x} $# a#b'

# ---------- SessionStart ----------

new session; activate; doc intent.md Accepted
printf '{"hook_event_name":"SessionStart","source":"resume","cwd":"%s"}' "$ROOT" > "$TMP/in"
run session-start.sh < "$TMP/in"
is SessionStart "$(printf '%s' "$OUT" | jq -r .hookSpecificOutput.hookEventName)" "event name"
for part in demo feature Design spec.md ขั้นปัจจุบัน; do
  printf '%s' "$OUT" | jq -r .hookSpecificOutput.additionalContext | grep -q "$part" || fail "context lacks $part"
done

# ---------- ล้มแล้วปล่อยผ่าน ----------

new fail-open; activate
for stdin in '' 'not json' '[]' '{}' '{"hook_event_name":"PreToolUse"}' \
  '{"hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{}}' \
  '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo \"unclosed"}}'; do
  printf '%s' "$stdin" > "$TMP/in"
  run pre-tool-use.sh < "$TMP/in"
  is "0:" "$STATUS:$OUT" "stdin $stdin"
done
is deny "$(LANG=C LC_ALL=C write a.py ก)" "Thai under a C locale"

passed=$(grep -c '^ok$' "$TMP/results")
failed=$(grep -c '^fail$' "$TMP/results")
printf '%s passed, %s failed\n' "$passed" "$failed"
[ "$failed" -eq 0 ]
