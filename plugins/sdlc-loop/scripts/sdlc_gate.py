"""Hook ของ sdlc-loop: บังคับ gate ตาม skills/sdlc-mode/SKILL.md

ทำงานเฉพาะโปรเจกต์ที่มี .sdlc/ACTIVE  การอนุญาตคือไม่พิมพ์อะไรเลย
ถ้าสคริปต์ล้มเอง Claude Code จะปล่อยผ่าน (exit code ไม่ใช่ 2)
"""
import fnmatch
import json
import os
import re
import shlex
import subprocess
import sys

PROTECTED_BRANCHES = ("main", "master")
UNGATED_NAMES = ("CLAUDE.md", "REVIEW.md", "bands.yaml")
FEATURE_TYPES = ("feature", "bugfix")
EDIT_TOOLS = ("Write", "Edit", "MultiEdit", "NotebookEdit")

STATUS_LINE = re.compile(r"^สถานะ:\s*(.*?)\s*$")
APPROVER_LINE = re.compile(r"^\s*(?:ยอมรับโดย|เซ็นรับโดย):(.*)$")


# ---------- เอกสารและขั้นของลูป ----------

def status_values(text):
    return [m.group(1) for m in map(STATUS_LINE.match, text.splitlines()) if m]


def is_accepted(text):
    return status_values(text)[-1:] == ["Accepted"]


def decided_statuses(text):
    """ค่าสถานะที่เป็นผลตัดสินของคน (ไม่ใช่ Draft และไม่ใช่ข้อความในแม่แบบ)"""
    return {v for v in status_values(text) if v and v != "Draft" and "|" not in v}


def approver_names(text):
    names = set()
    for line in text.splitlines():
        match = APPROVER_LINE.match(line)
        if not match:
            continue
        for segment in match.group(1).split("·"):
            if segment.strip().startswith("วันที่"):
                continue
            name = segment.rsplit(":", 1)[-1].strip()
            if name not in ("", "-", "—") and not re.match(r"^<.*>$", name):
                names.add(name)
    return names


def stage(feature_type, intent_ok, spec_ok, plan_ok):
    """คืน (ชื่อขั้น, gate ถัดไป, แก้โค้ดได้ไหม)"""
    if feature_type == "bugfix":
        return ("Test (bugfix)", "เขียนเทสที่เฟลก่อน แล้วให้คนรีวิว PR", True)
    if not intent_ok:
        return ("Plan", "Product Owner แก้บรรทัดสถานะใน intent.md เป็น Accepted", False)
    if not spec_ok:
        return ("Design", "Product Owner แก้บรรทัดสถานะใน spec.md เป็น Accepted", False)
    if not plan_ok:
        return ("Build (รอแผน)", "วิศวกรแก้บรรทัดสถานะใน plan.md เป็น Accepted", False)
    return ("Build", "เทสและบิลด์ผ่าน แล้วให้ code owner อนุมัติ PR", True)


def read_text(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except (FileNotFoundError, NotADirectoryError):
        return None


def folder_stage(feature_type, folder):
    flags = [is_accepted(read_text(os.path.join(folder, name)) or "")
             for name in ("intent.md", "spec.md", "plan.md")]
    return stage(feature_type, *flags)


# ---------- .sdlc/ACTIVE ----------

def parse_active(text):
    fields = {}
    for line in text.splitlines():
        key, sep, value = line.partition(":")
        if sep:
            fields[key.strip()] = value.strip()
    return fields.get("slug", ""), fields.get("type", "")


def valid_slug(slug):
    return bool(slug) and slug not in (".", "..") and "/" not in slug and "\\" not in slug


def active_path(root):
    return os.path.join(root, ".sdlc", "ACTIVE")


# ---------- Write / Edit ----------

def resolve(base, path):
    return os.path.realpath(os.path.join(base, path))


def relative_to_root(root, path):
    """path ภายในโปรเจกต์แบบใช้ / หรือ None ถ้าอยู่นอกโปรเจกต์"""
    rel = os.path.relpath(path, root)
    if rel == ".." or rel.startswith(".." + os.sep):
        return None
    return rel.replace(os.sep, "/")


def content_after(tool, tool_input, before):
    """เนื้อหาหลังแก้ หรือ None ถ้า tool จะล้มเหลวเอง"""
    if tool == "Write":
        return tool_input["content"]
    edits = tool_input["edits"] if tool == "MultiEdit" else [tool_input]
    text = before
    for edit in edits:
        old, new = edit["old_string"], edit["new_string"]
        if old == "":
            if text:
                return None
            text = new
        elif text is None or old not in text:
            return None
        else:
            text = text.replace(old, new) if edit.get("replace_all") else text.replace(old, new, 1)
    return text


def check_active_write(before, after):
    if after is None:
        return None
    slug, feature_type = parse_active(after)
    if before is not None:
        if (slug, feature_type) == parse_active(before):
            return None
        return ("deny", "ห้ามเปลี่ยน slug หรือ type ใน .sdlc/ACTIVE ที่มีอยู่แล้ว "
                        "ให้ถามคน แล้วให้คนแก้หรือลบไฟล์นี้เอง")
    if not valid_slug(slug) or feature_type not in FEATURE_TYPES:
        return ("deny", "รูปแบบ .sdlc/ACTIVE ต้องมีสองบรรทัด `slug: <ชื่อโฟลเดอร์งาน>` "
                        "และ `type: feature` หรือ `type: bugfix`")
    if feature_type == "bugfix":
        return ("ask", "type: bugfix จะข้าม gate ของ plan.md โปรดยืนยันว่างานนี้เป็นการแก้บั๊กจริง")
    return None


def check_approval(rel, before, after):
    before = before or ""
    if not (decided_statuses(after) - decided_statuses(before)
            or approver_names(after) - approver_names(before)):
        return None
    return ("deny", "การยอมรับหรือปฏิเสธเป็นของคน ให้ขอให้ผู้อนุมัติเปิด %s "
                    "แล้วแก้บรรทัดสถานะและชื่อผู้อนุมัติเอง "
                    "(ฉบับร่างให้คง `สถานะ: Draft` และชื่อเป็น `<...>`)" % rel)


def check_order(root, rel):
    name = rel.rsplit("/", 1)[-1]
    blocked = {"spec.md": ("Plan",), "plan.md": ("Plan", "Design")}.get(name)
    if not blocked:
        return None
    # ใช้ฟังก์ชัน stage เดียวกับ gate โค้ด: spec ต้องพ้นขั้น Plan, plan ต้องพ้นขั้น Design
    current, next_gate, _ = folder_stage("feature", os.path.dirname(os.path.join(root, rel)))
    if current not in blocked:
        return None
    return ("deny", "ยังเขียน %s ไม่ได้ ให้ขอให้ %s เอง แล้วค่อยเขียนต่อ" % (name, next_gate))


def check_code(root, slug, feature_type):
    if feature_type == "bugfix":
        return None
    if not valid_slug(slug):
        return ("deny", ".sdlc/ACTIVE ไม่มี slug ที่ใช้ได้ ให้ขอให้คนแก้ไฟล์นี้")
    name, next_gate, allowed = folder_stage(feature_type, os.path.join(root, ".sdlc", slug))
    if allowed:
        return None
    return ("deny", "ยังแก้โค้ดไม่ได้ งาน %s อยู่ขั้น %s ขั้นต่อไป: %s "
                    "(ไฟล์อยู่ใน .sdlc/%s/)" % (slug, name, next_gate, slug))


def check_edit(root, cwd, tool, tool_input):
    raw = tool_input["notebook_path" if tool == "NotebookEdit" else "file_path"]
    path = resolve(cwd, os.path.expanduser(raw))
    rel = relative_to_root(root, path)
    if rel is None:
        return None
    active = read_text(active_path(root))
    if rel.lower() == ".sdlc/active":
        if tool == "NotebookEdit":
            return None
        return check_active_write(active, content_after(tool, tool_input, active))
    if active is None:
        return None
    if not rel.startswith(".sdlc/"):
        if rel.rsplit("/", 1)[-1] in UNGATED_NAMES:
            return None
        return check_code(root, *parse_active(active))
    if not rel.endswith(".md"):
        return None
    if tool != "NotebookEdit":
        before = read_text(path)
        after = content_after(tool, tool_input, before)
        if after is None:
            return None
        verdict = check_approval(rel, before, after)
        if verdict:
            return verdict
    return check_order(root, rel)


# ---------- Bash ----------

PUNCTUATION = "();<>|&\n"
HEREDOC = re.compile(r"(?<!<)<<-?[ \t]*(['\"]?)(\w+)\1([^\n]*)\n.*?^[ \t]*\2[ \t]*$",
                     re.DOTALL | re.MULTILINE)
WRAPPERS = ("sudo", "env", "command", "nohup", "time", "npx", "then", "do", "else", "{", "!")


def split_commands(command):
    """แยกคำสั่งต่อกันเป็นรายคำสั่ง โดยข้อความในเครื่องหมายคำพูดยังเป็นคำเดียว"""
    # ตัดเนื้อ heredoc ออก เพราะเป็นข้อมูล ไม่ใช่คำสั่ง
    command = HEREDOC.sub(r"\3", command.replace("\\\n", " "))
    lexer = shlex.shlex(command, posix=True, punctuation_chars=PUNCTUATION)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    try:
        tokens = list(lexer)
    except ValueError:  # เครื่องหมายคำพูดไม่ครบ
        return []
    segments, current, in_comment = [], [], False
    for token in tokens:
        operator = bool(token) and set(token) <= set(PUNCTUATION)
        if operator and "\n" in token:
            in_comment = False
        if in_comment:
            continue
        if operator and not set(token) & set("<>"):
            segments.append(current)
            current = []
        elif token.startswith("#"):
            in_comment = True
        else:
            current.append(token)
    segments.append(current)
    return [s for s in segments if s]


def split_redirects(words):
    """แยก redirect ออกจากคำสั่ง คืน (คำที่เหลือ, ไฟล์ปลายทางที่ถูกเขียน)"""
    kept, written, operator = [], [], None
    for word in words:
        if operator:
            if ">" in operator:
                written.append(word)
            operator = None
        elif set(word) <= set(PUNCTUATION) and set(word) & set("<>"):
            operator = word
            if kept and kept[-1].isdigit():
                kept.pop()
        else:
            kept.append(word)
    return kept, written


def current_branch(directory):
    try:
        result = subprocess.run(["git", "-C", directory, "symbolic-ref", "--short", "HEAD"],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=5)
    except (OSError, subprocess.SubprocessError):
        return None
    return result.stdout.decode("utf-8", "replace").strip() or None


def positionals(args, value_options=()):
    found, skip = [], False
    for arg in args:
        if skip:
            skip = False
        elif arg in value_options:
            skip = True
        elif not arg.startswith("-"):
            found.append(arg)
    return found


def check_push(args, branch):
    force = any(a.startswith("--force") or re.match(r"^-[a-zA-Z]*f[a-zA-Z]*$", a) for a in args)
    everything = "--all" in args or "--mirror" in args
    refspecs = positionals(args, ("-o", "--push-option", "--repo", "--receive-pack", "--exec"))[1:]
    if not refspecs and "--tags" not in args:
        refspecs = ["HEAD"]
    targets = []
    for spec in refspecs:
        if spec.startswith("+"):
            force = True
            spec = spec[1:]
        source, sep, destination = spec.partition(":")
        destination = destination if sep else source
        if destination in ("", "HEAD", "@"):
            destination = branch or ""
        if destination.startswith("refs/heads/"):
            destination = destination[len("refs/heads/"):]
        targets.append(destination)
    if everything or any(t in PROTECTED_BRANCHES for t in targets):
        return ("deny", "ห้าม push%s เข้า main/master โดยตรง ให้ push ไป branch งาน เปิด PR "
                        "แล้วให้ code owner อนุมัติ" % (" แบบ force" if force else ""))
    if force:
        return ("ask", "force push เขียนประวัติ branch ทับ โปรดยืนยันว่าไม่มีคนอื่นใช้ branch นี้")
    return None


def is_deploy(name, args):
    words = positionals(args, ("-n", "--namespace", "--context", "--kubeconfig"))
    if name in ("npm", "pnpm", "yarn"):
        script = words[1:2] if words[:1] == ["run"] else words[:1]
        return bool(script) and script[0].split(":")[0] == "deploy"
    if name in ("kubectl", "terraform"):
        return words[:1] == ["apply"]
    if name in ("fly", "flyctl"):
        return words[:1] == ["deploy"]
    return name == "vercel" and "--prod" in args


def touches_active(root, directory, word):
    """word ชี้ไปที่ ACTIVE หรือโฟลเดอร์ที่ครอบมันอยู่ไหม"""
    path = resolve(directory, os.path.expanduser(os.path.expandvars(word)))
    parts, target = path.split(os.sep), active_path(root).split(os.sep)
    # * ของ shell ไม่จับชื่อที่ขึ้นต้นด้วยจุด เช่น .sdlc
    return len(parts) <= len(target) and all(
        fnmatch.fnmatchcase(name, part) and (part.startswith(".") or not name.startswith("."))
        for part, name in zip(parts, target))


def check_bash(root, cwd, command):
    active_exists = os.path.exists(active_path(root))
    directory, branch_override, verdicts = cwd, None, []
    for words in split_commands(command):
        # redirect ไปที่ ACTIVE ห้ามเสมอ ไม่เช่นนั้นจะสร้าง type: bugfix โดยไม่ถูกถาม
        words, written = split_redirects(words)
        if any(resolve(directory, os.path.expandvars(w)) == active_path(root) for w in written):
            verdicts.append(deny_active())
        while words and (words[0] in WRAPPERS or re.match(r"^\w+=", words[0])):
            words = words[1:]
        if not words:
            continue
        name, args = os.path.basename(words[0]), words[1:]
        if name == "cd" and args:
            directory = resolve(directory, os.path.expanduser(os.path.expandvars(args[-1])))
        elif name in ("tee", "cp", "mv"):
            targets = positionals(args)
            destinations = targets if name == "tee" else targets[-1:]
            if any(resolve(directory, os.path.expandvars(t)) == active_path(root)
                   for t in destinations):
                verdicts.append(deny_active())
        if not active_exists:
            continue
        if name in ("rm", "mv", "unlink"):
            targets = positionals(args)
            if name == "mv":
                targets = targets[:-1]
            if any(touches_active(root, directory, t) for t in targets):
                verdicts.append(deny_active())
        elif name == "git":
            git_dir = directory
            while args and args[0].startswith("-"):
                if args[0] == "-C" and len(args) > 1:
                    git_dir = resolve(git_dir, args[1])
                args = args[2:] if args[0] in ("-C", "-c", "--git-dir", "--work-tree") else args[1:]
            subcommand, rest = args[:1], args[1:]
            if subcommand in (["switch"], ["checkout"]):
                named = positionals(rest)
                created = any(a in ("-b", "-B", "-c", "-C") for a in rest)
                if named and (created or (len(rest) == 1
                                          and not os.path.exists(os.path.join(git_dir, rest[0])))):
                    branch_override = named[0]
            elif subcommand == ["push"]:
                verdicts.append(check_push(rest, branch_override or current_branch(git_dir)))
        elif name == "gh":
            words_after = positionals(args, ("-R", "--repo", "-b", "--body", "-F", "--body-file"))
            if words_after[:2] == ["pr", "review"] and any(
                    a == "--approve" or re.match(r"^-[a-z]*a[a-z]*$", a) for a in args):
                verdicts.append(("deny", "เอเจนต์ห้ามอนุมัติ PR ให้ขอให้ code owner "
                                         "เป็นผู้รีวิวและกดอนุมัติ"))
            elif words_after[:2] == ["pr", "merge"]:
                verdicts.append(("ask", "การ merge ต้องให้คนตัดสิน โปรดยืนยันว่า code owner อนุมัติแล้ว"))
        elif is_deploy(name, args):
            verdicts.append(("ask", "การ deploy ต้องมีชื่อผู้อนุมัติ release โปรดยืนยัน"))
    found = [v for v in verdicts if v]
    return next((v for v in found if v[0] == "deny"), found[0] if found else None)


def deny_active():
    return ("deny", "ห้ามเขียน ย้าย หรือลบ .sdlc/ACTIVE ด้วย Bash ให้สร้างด้วย Write "
                    "และให้คนเป็นผู้ลบเมื่องานจบ")


# ---------- SessionStart ----------

def session_context(root):
    active = read_text(active_path(root))
    if active is None:
        return None
    slug, feature_type = parse_active(active)
    if not valid_slug(slug) or feature_type not in FEATURE_TYPES:
        return ".sdlc/ACTIVE รูปแบบไม่ถูกต้อง ให้ขอให้คนแก้ (ต้องมี `slug:` และ `type: feature|bugfix`)"
    name, next_gate, allowed = folder_stage(feature_type, os.path.join(root, ".sdlc", slug))
    return ("SDLC loop เปิดอยู่: งาน %s (type: %s) ขั้นปัจจุบัน %s. Gate ถัดไป: %s. แก้โค้ด%s. "
            "อ่าน skill sdlc-mode และไฟล์ใน .sdlc/%s/ ก่อนทำต่อ ห้ามเขียนสถานะ Accepted หรือชื่อผู้อนุมัติเอง"
            % (slug, feature_type, name, next_gate, "ได้" if allowed else "ยังไม่ได้", slug))


# ---------- ขอบเขตของระบบ ----------

def main():
    try:
        data = json.loads(sys.stdin.buffer.read().decode("utf-8"))
        event = data["hook_event_name"]
        cwd = data.get("cwd") or os.getcwd()
        root = os.path.realpath(os.environ.get("CLAUDE_PROJECT_DIR") or cwd)
    except (ValueError, KeyError, TypeError, AttributeError):
        return
    output = None
    if event == "SessionStart":
        context = session_context(root)
        if context:
            output = {"additionalContext": context}
    elif event == "PreToolUse":
        tool, tool_input = data.get("tool_name"), data.get("tool_input") or {}
        verdict = None
        if tool == "Bash":
            verdict = check_bash(root, cwd, tool_input["command"])
        elif tool in EDIT_TOOLS:
            verdict = check_edit(root, cwd, tool, tool_input)
        if verdict:
            output = {"permissionDecision": verdict[0], "permissionDecisionReason": verdict[1]}
    if output:
        output["hookEventName"] = event
        print(json.dumps({"hookSpecificOutput": output}))


if __name__ == "__main__":
    # exception ที่ไม่ได้ดัก จบด้วย exit 1 ซึ่ง Claude Code ปล่อยผ่าน
    main()
