# ตัดสิน PreToolUse หนึ่งครั้ง รันหลัง json.awk และ sdlc.awk โดยรับ payload ทาง stdin
# พิมพ์ deny หรือ ask หนึ่งก้อน หรือไม่พิมพ์เลย (ปล่อยให้ permission ปกติทำงาน)

BEGIN {
  PUNCTUATION = "();<>|&\n"
  if (!load_payload() || jget("/hook_event_name") != "PreToolUse") exit 0
  tool = jget("/tool_name")
  if (tool == "Bash") check_bash(arg("command"))
  else if (tool == "Write" || tool == "Edit" || tool == "MultiEdit" || tool == "NotebookEdit")
    check_edit(tool)
  if (DECISION != "")
    print "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"" DECISION \
      "\",\"permissionDecisionReason\":\"" esc(REASON) "\"}}"
  exit 0
}

# input ที่ tool ต้องมีแต่ไม่มี แปลว่า tool จะล้มเอง จึงจบเงียบๆ
function need(path) {
  if (JT[path] != "string") exit 0
  return jget(path)
}

function arg(key) { return need("/tool_input/" key) }

# deny ชนะ ask และข้อแรกของระดับเดียวกันชนะ
function verdict(decision, reason) {
  if (DECISION == "deny" || (DECISION == "ask" && decision == "ask")) return
  DECISION = decision
  REASON = reason
}

function base_name(path) {
  sub(/^.*\//, "", path)
  return path
}

# ---------- Write / Edit ----------

function replace_text(text, old, new, all,    i, n, P) {
  n = 0
  while ((i = index(text, old)) > 0) {
    P[++n] = substr(text, 1, i - 1)
    P[++n] = new
    text = substr(text, i + length(old))
    if (!all) break
  }
  P[++n] = text
  return join(P, n)
}

# เนื้อหาหลังแก้ ตั้ง FAILS = 1 ถ้า tool จะล้มเหลวเอง
function content_after(tool, before, exists,    i, p, old, new, text) {
  FAILS = 0
  if (tool == "Write") return arg("content")
  if (tool == "MultiEdit" && JT["/tool_input/edits"] != "array") exit 0
  text = before
  for (i = 0; ; i++) {
    if (tool == "MultiEdit") {
      if (!(("/tool_input/edits/" i) in JT)) break
      p = "/tool_input/edits/" i
    } else {
      if (i) break
      p = "/tool_input"
    }
    old = need(p "/old_string")
    new = need(p "/new_string")
    if (old == "") {
      if (text != "") { FAILS = 1; return "" }
      text = new
    } else if (!exists || !index(text, old)) {
      FAILS = 1
      return ""
    } else text = replace_text(text, old, new, M[p "/replace_all"] == "true")
    exists = 1
  }
  if (!exists) FAILS = 1
  return text
}

function check_active_write(before, exists, after,    slug, type) {
  parse_active(after)
  slug = SLUG
  type = TYPE
  if (exists) {
    parse_active(before)
    if (slug != SLUG || type != TYPE)
      verdict("deny", "ห้ามเปลี่ยน slug หรือ type ใน .sdlc/ACTIVE ที่มีอยู่แล้ว ให้ถามคน แล้วให้คนแก้หรือลบไฟล์นี้เอง")
    return
  }
  if (!valid_slug(slug) || !valid_type(type))
    verdict("deny", "รูปแบบ .sdlc/ACTIVE ต้องมีสองบรรทัด `slug: <ชื่อโฟลเดอร์งาน>` และ `type: feature` หรือ `type: bugfix`")
  else if (type == "bugfix")
    verdict("ask", "type: bugfix จะข้าม gate ของ plan.md โปรดยืนยันว่างานนี้เป็นการแก้บั๊กจริง")
}

# ค่าสถานะที่เป็นผลตัดสินของคน (ไม่ใช่ Draft และไม่ใช่ข้อความในแม่แบบ)
function decided_statuses(text, SET,    V, n, i) {
  n = status_values(text, V)
  for (i = 1; i <= n; i++)
    if (V[i] != "" && V[i] != "Draft" && !index(V[i], "|")) SET[V[i]] = 1
}

function approver_names(text, SET,    n, L, i, line, rest, m, S, j, seg, name) {
  n = split(text, L, /\r\n|\r|\n/)
  for (i = 1; i <= n; i++) {
    line = L[i]
    sub(/^[ \t\f\v]+/, "", line)
    if (index(line, "ยอมรับโดย:") == 1) rest = substr(line, length("ยอมรับโดย:") + 1)
    else if (index(line, "เซ็นรับโดย:") == 1) rest = substr(line, length("เซ็นรับโดย:") + 1)
    else continue
    m = split(rest, S, "·")
    for (j = 1; j <= m; j++) {
      seg = trim(S[j])
      if (index(seg, "วันที่") == 1) continue
      name = seg
      sub(/^.*:/, "", name)
      name = trim(name)
      if (name != "" && name != "-" && name != "—" && name !~ /^<.*>$/) SET[name] = 1
    }
  }
}

function has_new(AFTER, BEFORE,    k) {
  for (k in AFTER) if (!(k in BEFORE)) return 1
  return 0
}

function check_approval(rel, before, after,    SB, SA, NB, NA) {
  decided_statuses(before, SB)
  decided_statuses(after, SA)
  approver_names(before, NB)
  approver_names(after, NA)
  if (!has_new(SA, SB) && !has_new(NA, NB)) return 0
  verdict("deny", "การยอมรับหรือปฏิเสธเป็นของคน ให้ขอให้ผู้อนุมัติเปิด " rel \
    " แล้วแก้บรรทัดสถานะและชื่อผู้อนุมัติเอง (ฉบับร่างให้คง `สถานะ: Draft` และชื่อเป็น `<...>`)")
  return 1
}

# ใช้ฟังก์ชัน stage เดียวกับ gate โค้ด: spec ต้องพ้นขั้น Plan, plan ต้องพ้นขั้น Design
function check_order(rel,    name, folder, current) {
  name = base_name(rel)
  if (name != "spec.md" && name != "plan.md") return
  folder = ROOT "/" rel
  sub(/\/[^\/]*$/, "", folder)
  current = folder_stage("feature", folder)
  if (current == "Plan" || (name == "plan.md" && current == "Design"))
    verdict("deny", "ยังเขียน " name " ไม่ได้ ให้ขอให้ " GATE " เอง แล้วค่อยเขียนต่อ")
}

function check_code(    name) {
  if (TYPE == "bugfix") return
  if (!valid_slug(SLUG)) {
    verdict("deny", ".sdlc/ACTIVE ไม่มี slug ที่ใช้ได้ ให้ขอให้คนแก้ไฟล์นี้")
    return
  }
  name = folder_stage(TYPE, ROOT "/.sdlc/" SLUG)
  if (!CODE_OK)
    verdict("deny", "ยังแก้โค้ดไม่ได้ งาน " SLUG " อยู่ขั้น " name " ขั้นต่อไป: " GATE " (ไฟล์อยู่ใน .sdlc/" SLUG "/)")
}

function expand_user(path) {
  if (path == "~" || index(path, "~/") == 1) return ENVIRON["HOME"] substr(path, 2)
  return path
}

function check_edit(tool,    path, rel, active, has_active, before, exists, after) {
  path = resolve(CWD, expand_user(arg(tool == "NotebookEdit" ? "notebook_path" : "file_path")))
  if (path == ROOT) rel = "."
  else if (index(path, ROOT "/") == 1) rel = substr(path, length(ROOT) + 2)
  else return
  active = read_file(ACTIVE_PATH)
  has_active = FOUND
  if (tolower(rel) == ".sdlc/active") {
    if (tool == "NotebookEdit") return
    after = content_after(tool, active, has_active)
    if (!FAILS) check_active_write(active, has_active, after)
    return
  }
  if (!has_active) return
  if (index(rel, ".sdlc/") != 1) {
    name = base_name(rel)
    if (name == "CLAUDE.md" || name == "REVIEW.md" || name == "bands.yaml") return
    parse_active(active)
    check_code()
    return
  }
  if (rel !~ /\.md$/) return
  if (tool != "NotebookEdit") {
    before = read_file(path)
    exists = FOUND
    after = content_after(tool, before, exists)
    if (FAILS) return
    if (check_approval(rel, before, after)) return
  }
  check_order(rel)
}

# ---------- Bash: แยกคำ ----------

function only_punct(word,    i) {
  for (i = 1; i <= length(word); i++)
    if (!index(PUNCTUATION, substr(word, i, 1))) return 0
  return 1
}

function is_redirect(word) { return (index(word, "<") || index(word, ">")) && only_punct(word) }

# บรรทัดนี้ต่อกับบรรทัดถัดไปไหม: จบด้วย \ ที่ไม่ได้ถูก escape และไม่อยู่ใน '' หรือ comment
# QUOTE เป็นเครื่องหมายคำพูดที่ค้างมาจากบรรทัดก่อน ฟังก์ชันจะอัปเดตเมื่อบรรทัดจบจริง และตั้ง COMMENTED
function continues(line,    i, len, c, quote) {
  quote = QUOTE
  COMMENTED = 0
  len = length(line)
  for (i = 1; i <= len; i++) {
    if (match(substr(line, i, 512), "^[^\\\\\"\x27#]+")) { i += RLENGTH - 1; continue }
    c = substr(line, i, 1)
    if (quote == "\x27") { if (c == quote) quote = "" }
    else if (c == "\\") { if (i == len) return 1; i++ }
    else if (c == "#") { if (quote == "" && (i == 1 || index(" \t;|&()<>", substr(line, i - 1, 1)))) { COMMENTED = 1; break } }
    else if (quote == "") quote = c
    else if (c == quote) quote = ""
  }
  QUOTE = quote
  return 0
}

# ต่อบรรทัดแบบเดียวกับ shell และตัดเนื้อ heredoc ออก เพราะเป็นข้อมูล ไม่ใช่คำสั่ง (ส่วนที่เหลือของบรรทัดเปิดยังอยู่)
function logical_lines(cmd,    n, L, i, j, k, line, from, at, tail, word, rest, quote, head, closed, out) {
  n = split(cmd, L, "\n")
  out = ""
  QUOTE = ""
  for (i = 1; i <= n; i++) {
    line = L[i]
    while (continues(line) && i < n) line = substr(line, 1, length(line) - 1) L[++i]
    # \ ท้าย comment ไม่ต่อบรรทัด ถ้าปล่อยไว้ ตัวแยกคำจะกิน newline ไปด้วย
    if (COMMENTED) sub(/\\+$/, "", line)
    from = 1
    while ((at = index(substr(line, from), "<<")) > 0) {
      at += from - 1
      from = at + 1
      if (at > 1 && substr(line, at - 1, 1) == "<") continue
      tail = substr(line, at + 2)
      sub(/^-/, "", tail)
      sub(/^[ \t]*/, "", tail)
      quote = substr(tail, 1, 1)
      if (quote == "'" || quote == "\"") tail = substr(tail, 2)
      else quote = ""
      if (!match(tail, /^[A-Za-z0-9_]+/)) continue
      word = substr(tail, 1, RLENGTH)
      rest = substr(tail, RLENGTH + 1)
      if (quote != "") {
        if (substr(rest, 1, 1) != quote) continue
        rest = substr(rest, 2)
      }
      closed = 0
      for (j = i + 1; j <= n; j++) {
        head = L[j]
        sub(/^[ \t]*/, "", head)
        if (index(head, word) == 1 && substr(head, length(word) + 1) ~ /^[ \t]*$/) { closed = j; break }
      }
      if (!closed) continue
      # บรรทัดเปิดเหลือแค่ส่วนหน้า << กับส่วนหลังชื่อ แล้วข้ามไปหลังบรรทัดปิด
      out = out substr(line, 1, at - 1) rest
      i = closed
      line = ""
      break
    }
    out = out line
    if (i < n) out = out "\n"
  }
  return out
}

# แยกคำแบบ shell: ข้อความในเครื่องหมายคำพูดยังเป็นคำเดียว และอักขระตัวดำเนินการที่ติดกันเป็นคำเดียว
# ใส่คำลง T[1..n] คืน -1 ถ้าเครื่องหมายคำพูดไม่ครบ
function tokenize(s, T,    n, i, len, c, d, P, m, punct, run, plain, dq, sq) {
  n = 0
  m = 0
  punct = 0
  len = length(s)
  # อักขระธรรมดาที่ติดกันกินทีละช่วง ไม่เช่นนั้นข้อความยาวจะช้าแบบกำลังสอง
  plain = "^[^ \t\r();<>|&\n\"\x27\\\\]+"
  dq = "^[^\"\\\\]+"
  sq = "^[^\x27]+"
  for (i = 1; i <= len; i++) {
    c = substr(s, i, 1)
    if (index(" \t\r", c)) {
      if (m) T[++n] = join(P, m)
      m = 0; punct = 0
    } else if (index(PUNCTUATION, c)) {
      if (m && !punct) { T[++n] = join(P, m); m = 0 }
      P[++m] = c; punct = 1
    } else {
      if (punct) { T[++n] = join(P, m); m = 0; punct = 0 }
      if (c == "\\") {
        if (i == len) return -1
        P[++m] = substr(s, ++i, 1)
      } else if (c == "\"" || c == "\x27") {
        P[++m] = ""
        for (i++; i <= len; i++) {
          if (match(substr(s, i, 512), c == "\"" ? dq : sq)) {
            P[++m] = substr(s, i, RLENGTH)
            i += RLENGTH - 1
            continue
          }
          d = substr(s, i, 1)
          if (d == c) break
          if (c == "\"" && d == "\\" && i < len && index("\"\\", substr(s, i + 1, 1))) d = substr(s, ++i, 1)
          P[++m] = d
        }
        if (i > len) return -1
      } else {
        match(substr(s, i, 512), plain)
        P[++m] = substr(s, i, RLENGTH)
        i += RLENGTH - 1
      }
    }
  }
  if (m) T[++n] = join(P, m)
  return n
}

# ---------- Bash: คำสั่งแต่ละท่อน ----------
# คำของคำสั่งที่กำลังตรวจอยู่ใน W[1..WN]

function drop_first(k,    i) {
  for (i = 1; i + k <= WN; i++) W[i] = W[i + k]
  WN -= k
}

# คำที่ไม่ใช่ option จาก A[1..n] ใส่ลง OUT[1..m] โดย opts คือ option ที่กินคำถัดไป (คั่นด้วยช่องว่าง)
function positionals(A, n, opts, OUT,    i, m, skip) {
  m = 0
  skip = 0
  for (i = 1; i <= n; i++) {
    if (skip) skip = 0
    else if (A[i] != "" && index(" " opts " ", " " A[i] " ")) skip = 1
    else if (substr(A[i], 1, 1) != "-") OUT[++m] = A[i]
  }
  return m
}

function expand_vars(word,    out, name, len) {
  out = ""
  while (match(word, /\$([A-Za-z0-9_]+|\{[^}]*\})/)) {
    name = substr(word, RSTART + 1, RLENGTH - 1)
    len = RLENGTH
    gsub(/^\{|\}$/, "", name)
    out = out substr(word, 1, RSTART - 1) ((name in ENVIRON) ? ENVIRON[name] : substr(word, RSTART, len))
    word = substr(word, RSTART + len)
  }
  return out word
}

function deny_active() {
  verdict("deny", "ห้ามเขียน ย้าย หรือลบ .sdlc/ACTIVE ด้วย Bash ให้สร้างด้วย Write และให้คนเป็นผู้ลบเมื่องานจบ")
}

function writes_active(directory, word) {
  return resolve(directory, expand_vars(word)) == ACTIVE_PATH
}

function glob_regex(glob,    i, j, c, out, set) {
  out = "^"
  for (i = 1; i <= length(glob); i++) {
    c = substr(glob, i, 1)
    if (c == "*") out = out ".*"
    else if (c == "?") out = out "."
    else if (c == "[" && (j = index(substr(glob, i + 2), "]")) > 0) {
      set = substr(glob, i + 1, j)
      if (substr(set, 1, 1) == "!") set = "^" substr(set, 2)
      out = out "[" set "]"
      i += j + 1
    } else if (index("\\^$.|+(){}[]", c)) out = out "[" (c == "\\" || c == "^" ? "\\" : "") c "]"
    else out = out c
  }
  return out "$"
}

# word ชี้ไปที่ ACTIVE หรือโฟลเดอร์ที่ครอบมันอยู่ไหม
function touches_active(directory, word,    path, P, T, n, m, i) {
  path = resolve(directory, expand_user(expand_vars(word)))
  n = split(path, P, "[/]")
  m = split(ACTIVE_PATH, T, "[/]")
  if (n > m) return 0
  for (i = 1; i <= n; i++) {
    # * ของ shell ไม่จับชื่อที่ขึ้นต้นด้วยจุด เช่น .sdlc
    if (substr(T[i], 1, 1) == "." && substr(P[i], 1, 1) != ".") return 0
    if (T[i] != P[i] && (P[i] !~ /[*?[]/ || T[i] !~ glob_regex(P[i]))) return 0
  }
  return 1
}

function check_push(R, n, branch,    i, a, force, everything, tags, S, m, spec, c, source, dest, protected) {
  for (i = 1; i <= n; i++) {
    a = R[i]
    if (index(a, "--force") == 1 || a ~ /^-[a-zA-Z]*f[a-zA-Z]*$/) force = 1
    if (a == "--all" || a == "--mirror") everything = 1
    if (a == "--tags") tags = 1
  }
  m = positionals(R, n, "-o --push-option --repo --receive-pack --exec", S)
  if (m <= 1 && !tags) { S[2] = "HEAD"; m = 2 }
  for (i = 2; i <= m; i++) {
    spec = S[i]
    if (substr(spec, 1, 1) == "+") { force = 1; spec = substr(spec, 2) }
    c = index(spec, ":")
    dest = c ? substr(spec, c + 1) : spec
    if (dest == "" || dest == "HEAD" || dest == "@") dest = branch
    sub(/^refs\/heads\//, "", dest)
    if (dest == "main" || dest == "master") protected = 1
  }
  if (everything || protected)
    verdict("deny", "ห้าม push" (force ? " แบบ force" : "") " เข้า main/master โดยตรง ให้ push ไป branch งาน เปิด PR แล้วให้ code owner อนุมัติ")
  else if (force)
    verdict("ask", "force push เขียนประวัติ branch ทับ โปรดยืนยันว่าไม่มีคนอื่นใช้ branch นี้")
}

function is_deploy(name, A, n,    P, m, i, script) {
  m = positionals(A, n, "-n --namespace --context --kubeconfig", P)
  if (name == "npm" || name == "pnpm" || name == "yarn") {
    script = (m && P[1] == "run") ? (m > 1 ? P[2] : "") : (m ? P[1] : "")
    sub(/:.*/, "", script)
    return script == "deploy"
  }
  if (name == "kubectl" || name == "terraform") return m && P[1] == "apply"
  if (name == "fly" || name == "flyctl") return m && P[1] == "deploy"
  if (name == "vercel")
    for (i = 1; i <= n; i++) if (A[i] == "--prod") return 1
  return 0
}

function check_git(A, n,    dir, i, a, sub_name, R, m, N, k, created) {
  dir = DIRECTORY
  i = 1
  while (i <= n && substr(A[i], 1, 1) == "-") {
    a = A[i]
    if (a == "-C" && i < n) dir = resolve(dir, A[i + 1])
    i += (a == "-C" || a == "-c" || a == "--git-dir" || a == "--work-tree") ? 2 : 1
  }
  if (i > n) return
  sub_name = A[i]
  m = 0
  for (i++; i <= n; i++) R[++m] = A[i]
  if (sub_name == "switch" || sub_name == "checkout") {
    k = positionals(R, m, "", N)
    for (i = 1; i <= m; i++)
      if (R[i] == "-b" || R[i] == "-B" || R[i] == "-c" || R[i] == "-C") created = 1
    if (k && (created || (m == 1 && !test_path("-e", R[1] ~ /^\// ? R[1] : dir "/" R[1])))) BRANCH = N[1]
  } else if (sub_name == "push") {
    check_push(R, m, BRANCH != "" ? BRANCH : first_line("git -C " q(dir) " symbolic-ref --short HEAD 2>/dev/null"))
  }
}

# ตรวจคำสั่งท่อนเดียวใน W[1..WN]
function check_segment(has_active,    i, m, kept, operator, word, name, A, n, P, wrappers, a, approve) {
  # redirect ไปที่ ACTIVE ห้ามเสมอ ไม่เช่นนั้นจะสร้าง type: bugfix โดยไม่ถูกถาม
  kept = 0
  operator = ""
  for (i = 1; i <= WN; i++) {
    word = W[i]
    if (operator != "") {
      if (index(operator, ">") && writes_active(DIRECTORY, word)) deny_active()
      operator = ""
    } else if (is_redirect(word)) {
      operator = word
      if (kept && W[kept] ~ /^[0-9]+$/) kept--
    } else W[++kept] = word
  }
  WN = kept
  wrappers = " sudo env command nohup time npx then do else { ! "
  while (WN && ((W[1] != "" && index(wrappers, " " W[1] " ")) || W[1] ~ /^[A-Za-z0-9_]+=/)) drop_first(1)
  if (!WN) return
  name = base_name(W[1])
  n = 0
  for (i = 2; i <= WN; i++) A[++n] = W[i]
  if (name == "cd" && n) DIRECTORY = resolve(DIRECTORY, expand_user(expand_vars(A[n])))
  else if (name == "tee" || name == "cp" || name == "mv") {
    m = positionals(A, n, "", P)
    for (i = name == "tee" || !m ? 1 : m; i <= m; i++)
      if (writes_active(DIRECTORY, P[i])) deny_active()
  }
  if (!has_active) return
  if (name == "rm" || name == "mv" || name == "unlink") {
    m = positionals(A, n, "", P)
    if (name == "mv") m--
    for (i = 1; i <= m; i++)
      if (touches_active(DIRECTORY, P[i])) deny_active()
  } else if (name == "git") check_git(A, n)
  else if (name == "gh") {
    m = positionals(A, n, "-R --repo -b --body -F --body-file", P)
    if (m > 1 && P[1] == "pr" && P[2] == "review") {
      for (i = 1; i <= n; i++) if (A[i] == "--approve" || A[i] ~ /^-[a-z]*a[a-z]*$/) approve = 1
      if (approve) verdict("deny", "เอเจนต์ห้ามอนุมัติ PR ให้ขอให้ code owner เป็นผู้รีวิวและกดอนุมัติ")
    } else if (m > 1 && P[1] == "pr" && P[2] == "merge")
      verdict("ask", "การ merge ต้องให้คนตัดสิน โปรดยืนยันว่า code owner อนุมัติแล้ว")
  } else if (is_deploy(name, A, n))
    verdict("ask", "การ deploy ต้องมีชื่อผู้อนุมัติ release โปรดยืนยัน")
}

function check_bash(command,    has_active, n, T, i, token, operator, in_comment) {
  has_active = test_path("-e", ACTIVE_PATH)
  DIRECTORY = CWD
  BRANCH = ""
  n = tokenize(logical_lines(command), T)
  if (n < 0) return
  WN = 0
  in_comment = 0
  for (i = 1; i <= n; i++) {
    token = T[i]
    operator = token != "" && only_punct(token)
    if (operator && index(token, "\n")) in_comment = 0
    if (in_comment) continue
    if (operator && !index(token, "<") && !index(token, ">")) {
      if (WN) check_segment(has_active)
      WN = 0
    } else if (substr(token, 1, 1) == "#") in_comment = 1
    else W[++WN] = token
  }
  if (WN) check_segment(has_active)
}
