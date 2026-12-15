# ส่วนที่ hook ทั้งสองใช้ร่วมกัน: ไฟล์ระบบ, เอกสารส่งต่อ, ขั้นของลูป และ .sdlc/ACTIVE

# ---------- ถาม shell ----------

# ครอบข้อความด้วย '' ให้ปลอดภัย ทุก path ที่มาจากโมเดลต้องผ่านฟังก์ชันนี้ก่อนเข้า shell
function q(s,    n, P, i, out) {
  n = split(s, P, "[']")
  out = P[1]
  for (i = 2; i <= n; i++) out = out "'\\''" P[i]
  return "'" out "'"
}

function test_path(flag, path) { return system("test " flag " " q(path)) == 0 }

function first_line(cmd,    line) {
  if ((cmd | getline line) <= 0) line = ""
  close(cmd)
  return line
}

# อ่านไฟล์เป็นข้อความ ตั้ง FOUND = 0 ถ้าไม่มีไฟล์
function read_file(path,    line, n, L) {
  FOUND = test_path("-f", path)
  if (!FOUND) return ""
  n = 0
  while ((getline line < path) > 0) {
    sub(/\r$/, "", line)
    L[++n] = line "\n"
  }
  close(path)
  return join(L, n)
}

# เหมือน realpath: ตาม symlink ของส่วนที่มีอยู่จริง แล้วต่อส่วนที่ยังไม่มีแบบตัด . และ ..
function resolve(base, path,    script, cmd, line, n, L, i, m, S, out) {
  if (substr(path, 1, 1) != "/") path = base "/" path
  script = "p=$1; r=; i=0\n" \
    "while :; do\n" \
    "  if [ -L \"$p\" ] && [ $i -lt 40 ]; then\n" \
    "    t=$(readlink \"$p\"); i=$((i+1))\n" \
    "    case $t in /*) p=$t ;; *) p=${p%/*}/$t ;; esac\n" \
    "  elif [ -d \"$p\" ]; then break\n" \
    "  else\n" \
    "    case $p in */*) ;; *) break ;; esac\n" \
    "    r=/${p##*/}$r; p=${p%/*}; [ -n \"$p\" ] || p=/\n" \
    "  fi\n" \
    "done\n" \
    "printf '%s%s\\n' \"$(CDPATH= cd -P -- \"$p\" 2>/dev/null && pwd -P)\" \"$r\""
  cmd = "sh -c " q(script) " sh " q(path)
  line = first_line(cmd)
  n = split(line, L, "[/]")
  m = 0
  for (i = 1; i <= n; i++) {
    if (L[i] == "" || L[i] == ".") continue
    if (L[i] == "..") { if (m) m--; continue }
    S[++m] = L[i]
  }
  out = ""
  for (i = 1; i <= m; i++) out = out "/" S[i]
  return out == "" ? "/" : out
}

# ---------- เอกสารและขั้นของลูป ----------

function trim(s) {
  sub(/^[ \t\r\n\f\v]+/, "", s)
  sub(/[ \t\r\n\f\v]+$/, "", s)
  return s
}

# ใส่ค่าสถานะทุกบรรทัดลง OUT[1..n]
function status_values(text, OUT,    n, L, i, m, label) {
  label = "สถานะ:"
  n = split(text, L, /\r\n|\r|\n/)
  m = 0
  for (i = 1; i <= n; i++)
    if (index(L[i], label) == 1) OUT[++m] = trim(substr(L[i], length(label) + 1))
  return m
}

function is_accepted(text,    V, n) {
  n = status_values(text, V)
  return n > 0 && V[n] == "Accepted"
}

function folder_stage(type, folder) {
  if (type == "bugfix") return stage(type, 0, 0, 0)
  return stage(type, is_accepted(read_file(folder "/intent.md")), \
    is_accepted(read_file(folder "/spec.md")), is_accepted(read_file(folder "/plan.md")))
}

# คืนชื่อขั้น และตั้ง GATE (gate ถัดไป) กับ CODE_OK (แก้โค้ดได้ไหม)
function stage(type, intent_ok, spec_ok, plan_ok) {
  CODE_OK = 0
  if (type == "bugfix") {
    GATE = "เขียนเทสที่เฟลก่อน แล้วให้คนรีวิว PR"
    CODE_OK = 1
    return "Test (bugfix)"
  }
  if (!intent_ok) { GATE = "Product Owner แก้บรรทัดสถานะใน intent.md เป็น Accepted"; return "Plan" }
  if (!spec_ok) { GATE = "Product Owner แก้บรรทัดสถานะใน spec.md เป็น Accepted"; return "Design" }
  if (!plan_ok) { GATE = "วิศวกรแก้บรรทัดสถานะใน plan.md เป็น Accepted"; return "Build (รอแผน)" }
  GATE = "เทสและบิลด์ผ่าน แล้วให้ code owner อนุมัติ PR"
  CODE_OK = 1
  return "Build"
}

# ---------- .sdlc/ACTIVE ----------

# ตั้ง SLUG และ TYPE
function parse_active(text,    n, L, i, c, key) {
  SLUG = ""
  TYPE = ""
  n = split(text, L, /\r\n|\r|\n/)
  for (i = 1; i <= n; i++) {
    c = index(L[i], ":")
    if (!c) continue
    key = trim(substr(L[i], 1, c - 1))
    if (key == "slug") SLUG = trim(substr(L[i], c + 1))
    if (key == "type") TYPE = trim(substr(L[i], c + 1))
  }
}

function valid_slug(s) {
  return s != "" && s != "." && s != ".." && !index(s, "/") && !index(s, "\\")
}

function valid_type(t) { return t == "feature" || t == "bugfix" }

# ---------- ขอบเขตของระบบ ----------

# อ่าน payload และตั้ง CWD, ROOT, ACTIVE_PATH คืน 0 ถ้าอ่านไม่ได้
function load_payload(    project) {
  if (!jparse() || JT["/hook_event_name"] != "string") return 0
  CWD = jget("/cwd")
  if (CWD == "") CWD = first_line("pwd -P")
  project = ENVIRON["CLAUDE_PROJECT_DIR"]
  ROOT = resolve(CWD, project != "" ? project : CWD)
  ACTIVE_PATH = ROOT "/.sdlc/ACTIVE"
  return 1
}
