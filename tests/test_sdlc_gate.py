"""ป้อน JSON ของ hook ให้สคริปต์จริง แล้วตรวจสิ่งที่ Claude Code มองเห็น"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(REPO, "plugins", "sdlc-loop", "scripts", "sdlc_gate.py")
TEMPLATES = os.path.join(REPO, "plugins", "sdlc-loop", "skills", "sdlc-mode", "templates")


def template(name):
    with open(os.path.join(TEMPLATES, name), encoding="utf-8") as handle:
        return handle.read()


class GateCase(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = os.path.join(temp.name, "project")
        os.makedirs(self.root)

    def put(self, rel, text):
        path = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)
        return path

    def activate(self, feature_type="feature", slug="demo"):
        self.put(".sdlc/ACTIVE", "slug: %s\ntype: %s\n" % (slug, feature_type))

    def doc(self, name, status):
        self.put(".sdlc/demo/" + name, "# %s\n\n---\nสถานะ: %s\n" % (name, status))

    def run_raw(self, stdin, extra_env=None):
        env = dict(os.environ, CLAUDE_PROJECT_DIR=self.root, **(extra_env or {}))
        return subprocess.run([sys.executable, SCRIPT], input=stdin, env=env,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=30)

    def hook(self, payload, extra_env=None):
        result = self.run_raw(json.dumps(payload, ensure_ascii=False).encode("utf-8"), extra_env)
        self.assertEqual(result.returncode, 0, result.stderr.decode("utf-8", "replace"))
        if not result.stdout.strip():
            return {}
        return json.loads(result.stdout.decode("utf-8"))["hookSpecificOutput"]

    def decide(self, tool, extra_env=None, **tool_input):
        out = self.hook({"hook_event_name": "PreToolUse", "cwd": self.root,
                         "tool_name": tool, "tool_input": tool_input}, extra_env)
        if out:
            self.assertEqual(out["hookEventName"], "PreToolUse")
            self.assertTrue(out["permissionDecisionReason"])
            # การอนุญาตต้องเป็นความเงียบ เพราะ "allow" จะข้าม permission prompt ของผู้ใช้
            self.assertNotEqual(out["permissionDecision"], "allow")
        return out.get("permissionDecision", "allow")

    def write(self, rel, content="x"):
        return self.decide("Write", file_path=os.path.join(self.root, rel), content=content)

    def edit(self, rel, old, new, **extra):
        return self.decide("Edit", file_path=os.path.join(self.root, rel),
                           old_string=old, new_string=new, **extra)

    def bash(self, command):
        return self.decide("Bash", command=command)


class NoActive(GateCase):
    def test_everything_is_allowed(self):
        self.assertEqual(self.write("src/app.py"), "allow")
        self.assertEqual(self.write(".sdlc/demo/spec.md", "สถานะ: Accepted\n"), "allow")
        self.assertEqual(self.bash("git push origin main"), "allow")
        self.assertEqual(self.bash("rm -rf .sdlc"), "allow")
        self.assertEqual(self.hook({"hook_event_name": "SessionStart", "cwd": self.root}), {})


class OrderAndCode(GateCase):
    def setUp(self):
        super().setUp()
        self.activate()

    def test_intent_is_free_and_spec_waits_for_it(self):
        self.assertEqual(self.write(".sdlc/demo/intent.md", template("intent.md")), "allow")
        self.doc("intent.md", "Draft")
        self.assertEqual(self.write(".sdlc/demo/spec.md", template("spec.md")), "deny")
        self.doc("intent.md", "Accepted")
        self.assertEqual(self.write(".sdlc/demo/spec.md", template("spec.md")), "allow")

    def test_plan_waits_for_spec(self):
        self.doc("intent.md", "Accepted")
        self.doc("spec.md", "Draft | Accepted")
        self.assertEqual(self.write(".sdlc/demo/plan.md", template("plan.md")), "deny")
        self.doc("spec.md", "Accepted")
        self.assertEqual(self.write(".sdlc/demo/plan.md", template("plan.md")), "allow")

    def test_code_needs_accepted_plan(self):
        self.doc("intent.md", "Accepted")
        self.doc("spec.md", "Accepted")
        self.doc("plan.md", "Draft")
        self.assertEqual(self.write("src/app.py"), "deny")
        self.assertEqual(self.edit("src/app.py", "a", "b"), "deny")
        self.assertEqual(self.decide("MultiEdit", file_path=os.path.join(self.root, "a.py"),
                                     edits=[{"old_string": "a", "new_string": "b"}]), "deny")
        self.assertEqual(self.decide("NotebookEdit",
                                     notebook_path=os.path.join(self.root, "n.ipynb"),
                                     new_source="x"), "deny")
        self.doc("plan.md", "Accepted")
        self.assertEqual(self.write("src/app.py"), "allow")

    def test_bugfix_needs_no_plan(self):
        self.activate("bugfix")
        self.assertEqual(self.write("src/app.py"), "allow")

    def test_handoff_files_and_outside_paths_are_free(self):
        for name in ("CLAUDE.md", "REVIEW.md", "bands.yaml"):
            self.assertEqual(self.write(name), "allow", name)
        outside = os.path.join(os.path.dirname(self.root), "plans", "p.md")
        self.assertEqual(self.decide("Write", file_path=outside, content="x"), "allow")


class Approval(GateCase):
    def setUp(self):
        super().setUp()
        self.activate()

    def test_template_write_is_allowed_and_accepted_write_is_not(self):
        rel = ".sdlc/demo/intent.md"
        self.assertIn("Draft | Accepted | Rejected", template("intent.md"))
        self.assertEqual(self.write(rel, template("intent.md")), "allow")
        self.assertEqual(self.write(rel, "สถานะ: Accepted\n"), "deny")
        self.assertEqual(self.write(rel, "สถานะ: Rejected\n"), "deny")

    def test_edit_cannot_flip_status_or_sign(self):
        rel = ".sdlc/demo/intent.md"
        self.put(rel, template("intent.md"))
        self.assertEqual(self.edit(rel, "Draft | Accepted | Rejected", "Accepted"), "deny")
        self.assertEqual(self.edit(rel, "<Product Owner>", "คุณสมศรี"), "deny")
        self.assertEqual(self.edit(rel, "<YYYY-MM-DD>", "2026-12-14"), "allow")
        self.assertEqual(self.edit(rel, "Draft | Accepted | Rejected", "Draft"), "allow")

    def test_spec_signature_label(self):
        self.doc("intent.md", "Accepted")
        rel = ".sdlc/demo/spec.md"
        self.put(rel, template("spec.md"))
        self.assertEqual(self.edit(rel, "เซ็นรับโดย: <Product Owner>", "เซ็นรับโดย: คุณสมศรี"), "deny")

    def test_multiedit_applies_in_sequence(self):
        rel = ".sdlc/demo/intent.md"
        self.put(rel, "สถานะ: Draft\n")
        edits = [{"old_string": "Draft", "new_string": "Pending"},
                 {"old_string": "Pending", "new_string": "Accepted"}]
        self.assertEqual(self.decide("MultiEdit", file_path=os.path.join(self.root, rel),
                                     edits=edits), "deny")

    def test_replace_all_reaches_the_status_line(self):
        rel = ".sdlc/demo/intent.md"
        self.put(rel, "word Draft\nสถานะ: Draft\n")
        self.assertEqual(self.edit(rel, "Draft", "Accepted"), "allow")
        self.assertEqual(self.edit(rel, "Draft", "Accepted", replace_all=True), "deny")

    def test_missing_old_string_is_left_to_the_tool(self):
        self.doc("intent.md", "Draft")
        self.assertEqual(self.edit(".sdlc/demo/intent.md", "nope", "สถานะ: Accepted"), "allow")


class ExampleFeature(GateCase):
    """สำเนาของ examples/.sdlc/export-csv"""

    def setUp(self):
        super().setUp()
        shutil.copytree(os.path.join(REPO, "examples", ".sdlc", "export-csv"),
                        os.path.join(self.root, ".sdlc", "export-csv"))
        self.activate(slug="export-csv")

    def test_accepted_example_unlocks_code_and_allows_unrelated_edits(self):
        self.assertEqual(self.write("api/routes/reports.ts"), "allow")
        rel = ".sdlc/export-csv/plan.md"
        self.assertEqual(self.edit(rel, "5,000 แถว", "2,000 แถว"), "allow")
        self.assertEqual(self.edit(rel, "คุณวิชัย", "คนอื่น"), "deny")


class Active(GateCase):
    REL = ".sdlc/ACTIVE"

    def test_create_and_change(self):
        self.assertEqual(self.write(self.REL, "slug: demo\ntype: feature\n"), "allow")
        self.assertEqual(self.write(self.REL, "slug: demo\ntype: bugfix\n"), "ask")
        self.assertEqual(self.write(self.REL, "slug: ../../x\ntype: feature\n"), "deny")
        self.activate()
        self.assertEqual(self.write(self.REL, "slug: demo\ntype: feature\n"), "allow")
        self.assertEqual(self.write(self.REL, "slug: demo\ntype: bugfix\n"), "deny")
        self.assertEqual(self.edit(self.REL, "demo", "other"), "deny")

    def test_bash_cannot_remove_or_overwrite(self):
        self.activate()
        for command in ("rm .sdlc/ACTIVE", "rm -rf .sdlc", "cd .sdlc && rm -f ACTIVE",
                        "mv .sdlc/ACTIVE /tmp/a", "echo 'type: bugfix' > .sdlc/ACTIVE",
                        "printf x | tee .sdlc/ACTIVE", "rm $CLAUDE_PROJECT_DIR/.sdlc/*"):
            self.assertEqual(self.bash(command), "deny", command)
        for command in ("cat .sdlc/ACTIVE", "rm -rf build", "rm .sdlc/demo/notes.md",
                        "rm *", "rm -rf ./*"):
            self.assertEqual(self.bash(command), "allow", command)

    def test_bash_cannot_create_it_around_the_question(self):
        self.assertEqual(self.bash("printf 'slug: a\\ntype: bugfix\\n' > .sdlc/ACTIVE"), "deny")


class Commands(GateCase):
    def setUp(self):
        super().setUp()
        self.activate()
        subprocess.run(["git", "init", "-q", self.root], check=True)
        self.on_branch("main")

    def on_branch(self, name):
        subprocess.run(["git", "-C", self.root, "symbolic-ref", "HEAD", "refs/heads/" + name],
                       check=True)

    def check(self, expected, *commands):
        for command in commands:
            with self.subTest(command=command):
                self.assertEqual(self.bash(command), expected)

    def test_push_to_main_is_denied(self):
        self.check("deny", "git push origin main", "git push origin HEAD:refs/heads/master",
                   "git push", "git push origin", "git push -u origin HEAD",
                   "npm test && git push origin main", "git status\ngit push origin main",
                   "git fetch; git -C . push origin feat:main", "git push origin :main",
                   "git push --all")

    def test_redirections_do_not_hide_a_bare_push(self):
        self.check("deny", "git push 2>&1", "git push origin 2>&1 | tail -5",
                   "git push > out.log", "(git push)", "echo $(git push origin main)",
                   "git push;\ngit status")

    def test_push_on_feature_branch_is_allowed(self):
        self.on_branch("feat/x")
        self.check("allow", "git push", "git push -u origin feat/x", "git push origin main-fix")
        self.check("deny", "git push origin main", "git switch main && git push")

    def test_new_branch_in_the_same_command(self):
        self.check("allow", "git checkout -b feat/y && git push -u origin HEAD")

    def test_force_push(self):
        self.check("deny", "git push -f origin main", "git push --force-with-lease origin master",
                   "git push origin +main", "git push --force")
        self.check("ask", "git push -f origin feat/x", "git push origin +feat/x",
                   "git push --force origin feat/x")

    def test_quoted_and_commented_text_is_not_a_command(self):
        self.on_branch("main")
        self.check("allow",
                   'git commit -m "docs: never git push origin main; gh pr merge"',
                   "echo 'a && git push origin main'",
                   "ls # git push origin main",
                   "git commit -F - <<'EOF'\nrule: don't\ngit push origin main\nEOF",
                   'git commit -m "$(cat <<\'EOF\'\nsay "no"\ngit push origin main\nEOF\n)"')

    def test_pr_and_deploy(self):
        self.check("deny", "gh pr review 3 --approve", "gh pr review -a")
        self.check("allow", "gh pr review 3 --comment -b lgtm", "gh pr view 3",
                   "npm run build", "kubectl get pods", "terraform plan", "vercel")
        self.check("ask", "gh pr merge 3 --squash", "npm run deploy", "pnpm deploy",
                   "yarn deploy", "kubectl -n prod apply -f x.yaml", "terraform apply",
                   "fly deploy", "vercel --prod", "npm test && fly deploy")


class SessionStart(GateCase):
    def test_context_names_feature_type_stage_and_gate(self):
        self.activate()
        self.doc("intent.md", "Accepted")
        out = self.hook({"hook_event_name": "SessionStart", "source": "resume", "cwd": self.root})
        self.assertEqual(out["hookEventName"], "SessionStart")
        for part in ("demo", "feature", "Design", "spec.md"):
            self.assertIn(part, out["additionalContext"])


class FailOpen(GateCase):
    def test_malformed_stdin_never_denies(self):
        self.activate()
        cases = [b"", b"not json", b"[]", b"\xff\xfe", b"{}",
                 b'{"hook_event_name":"PreToolUse"}',
                 b'{"hook_event_name":"PreToolUse","tool_name":"Write","tool_input":{}}',
                 b'{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":'
                 b'{"command":"echo \\"unclosed"}}']
        for stdin in cases:
            with self.subTest(stdin=stdin):
                result = self.run_raw(stdin)
                self.assertNotEqual(result.returncode, 2)
                self.assertEqual(result.stdout, b"")

    def test_thai_reason_survives_a_c_locale(self):
        self.activate()
        self.assertEqual(self.decide("Write", {"LANG": "C", "LC_ALL": "C"},
                                     file_path=os.path.join(self.root, "a.py"), content="ก"),
                         "deny")


if __name__ == "__main__":
    unittest.main()
