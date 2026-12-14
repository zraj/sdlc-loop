<div align="center">

# SDLC Loop

**ปลั๊กอินสำหรับ Claude Code ที่พางานทุกชิ้นวิ่งผ่านลูป SDLC แบบ AI-native**
**วางแผน → ออกแบบ → เขียนโค้ด → ทดสอบ → ดีพลอย → ดูแลระบบ โดยส่งต่องานด้วยไฟล์ที่คอมมิตลง git**

[![Validate plugin](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml/badge.svg)](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-1.1.0-534AB7)
![Claude Code](https://img.shields.io/badge/Claude%20Code-plugin-0F6E56)
[![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

[English](README.en.md) · ภาษาไทย

</div>

---

## ทำไมต้องใช้

ทุกวันนี้ AI เขียนโค้ดเสร็จในไม่กี่ชั่วโมง แต่ของยังถึงมือลูกค้าช้าเท่าเดิม เพราะ **คอขวดย้ายที่** ไปอยู่ที่การวางแผน การรีวิว และการดีพลอย ซึ่งยังเดินด้วยความเร็วคน

SDLC Loop แก้ปัญหานี้ด้วยการเปลี่ยน SDLC จากเส้นตรงที่ส่งต่อกันด้วยเอกสาร ทิกเก็ต และลายเซ็น ให้เป็น **วงลูป** ที่แต่ละขั้นส่งต่อกันด้วยไฟล์ที่คอมมิตไว้ชัดเจน Claude หยิบงานไปทำต่อได้ทันที ส่วนคนอยู่เหนือลูปเพื่อตัดสินเรื่องเจตนาและความเสี่ยงที่ gate ต่าง ๆ

<p align="center">
  <img src="docs/sdlc-loop.svg" alt="ลูป SDLC 6 ขั้นและไฟล์ที่ใช้ส่งต่องาน" width="680">
</p>

## ความสามารถ

- **Router อัตโนมัติ** ดูจากไฟล์ใน `.sdlc/<feature>/` ว่างานอยู่ขั้นไหน แล้วเลือก playbook ให้เอง
- **6 playbooks** แต่ละขั้นมีขั้นตอนชัดเจน และจบด้วย gate ที่ต้องผ่านก่อนไปขั้นถัดไป
- **แม่แบบไฟล์ครบชุด** สำหรับ `intent.md`, `spec.md`, `plan.md`, `REVIEW.md`, `bands.yaml` และกฎใน `CLAUDE.md`
- **กันพลาดในตัว** ห้ามแก้โค้ดก่อนแผนได้รับการยอมรับ ห้ามเอเจนต์อนุมัติ PR ของตัวเองหรือ push เข้า main และหยุดถามก่อนทำสิ่งที่ย้อนกลับไม่ได้
- **เรียนรู้สะสม** ถ้า Claude ทำผิดเรื่องเดิมสองครั้ง จะจดเป็นกฎใน `CLAUDE.md` และเสนอ hook ถ้าควรบังคับ

## ติดตั้ง

ต้องใช้ [Claude Code](https://code.claude.com) รุ่นที่รองรับปลั๊กอิน

### วิธีที่ 1: ผ่าน marketplace (แนะนำ)

พิมพ์ในเซสชันของ Claude Code:

```text
/plugin marketplace add zraj/sdlc-loop
/plugin install sdlc-loop@sdlc-loop-marketplace
```

หรือรันจาก terminal:

```bash
claude plugin marketplace add zraj/sdlc-loop
claude plugin install sdlc-loop@sdlc-loop-marketplace
```

ต้องการให้ทั้งทีมใช้เฉพาะในโปรเจกต์นี้ ให้เพิ่ม `--scope project` ตอนติดตั้ง ค่าจะถูกบันทึกใน `.claude/settings.json` ของโปรเจกต์ เพื่อคอมมิตให้ทีมใช้ร่วมกันได้

ตรวจว่าติดตั้งสำเร็จ:

```bash
claude plugin list
```

### วิธีที่ 2: คัดลอกเป็น skill ตรง ๆ

เหมาะกับคนที่ไม่อยากใช้ระบบปลั๊กอิน:

```bash
git clone https://github.com/zraj/sdlc-loop.git
cp -r sdlc-loop/plugins/sdlc-loop/skills/sdlc-mode ~/.claude/skills/
```

คัดลอกไปที่ `.claude/skills/` ของโปรเจกต์แทน ถ้าต้องการใช้เฉพาะโปรเจกต์นั้น

## เริ่มใช้งาน

เรียกโหมดแล้วตามด้วยงานที่ต้องการ:

| วิธีติดตั้ง | คำสั่ง |
|---|---|
| ผ่าน marketplace | `/sdlc-loop:sdlc-mode <งานที่ต้องการ>` |
| คัดลอกเป็น skill | `/sdlc-mode <งานที่ต้องการ>` |

ตัวอย่าง:

```text
/sdlc-loop:sdlc-mode เพิ่มปุ่ม export รายงานยอดขายเป็น CSV
/sdlc-loop:sdlc-mode แก้บั๊กหน้า login ค้างเมื่อรหัสผ่านผิด 3 ครั้ง
/sdlc-loop:sdlc-mode ยอด error บน production พุ่งขึ้นหลัง deploy เมื่อเช้า
```

Claude จะทวนเป้าหมาย บอกว่างานอยู่ขั้นไหน แล้วทำตาม playbook ของขั้นนั้น เมื่อถึง gate จะหยุดรอให้คุณอนุมัติ

> skill นี้ตั้ง `disable-model-invocation: true` ไว้ จึงทำงานเฉพาะตอนที่คุณพิมพ์คำสั่งเรียกเองเท่านั้น Claude จะไม่เปิดโหมดนี้ขึ้นมาเอง

## ลูปทำงานอย่างไร

| ขั้น | สิ่งที่ Claude ทำ | ไฟล์ส่งต่อ | Gate (คนตัดสิน) |
|---|---|---|---|
| 1 Plan (วางแผน) | คุยกับผู้ริเริ่มงานจนชัด แล้วร่างเจตนา | `intent.md` | Product Owner ยอมรับหรือปฏิเสธ |
| 2 Design (ออกแบบ) | เขียน spec จาก intent ตามมาตรฐานองค์กร | `spec.md` | PO เซ็นรับ งานเสี่ยงสูงผ่าน tech lead |
| 3 Build (เขียนโค้ด) | เขียนแผนใน plan mode แล้วเขียนโค้ดตามแผน | `plan.md` + `CLAUDE.md` | วิศวกรยอมรับแผนก่อนแก้โค้ด |
| 4 Test (ทดสอบ) | รันเทส บิลด์ และ eval แก้บั๊กด้วยเทสที่เฟลก่อน | ผลเทส ภาพหน้าจอ ผล eval | เทสและ eval ผ่านเกณฑ์ |
| 5 Deploy (ดีพลอย) | เปิด PR และรีวิวตามนโยบาย | Pull request + `REVIEW.md` | code owner อนุมัติ PR, release manager อนุมัติขึ้นโปรดักชัน |
| 6 Maintain (ดูแลระบบ) | เทียบตัวเลขกับ `bands.yaml` 1σ จด 2σ วิเคราะห์ 3σ เสนอ PR | `intent.md` ใหม่ | on-call คัดกรอง การแก้ผ่าน PR review |

### โครงสร้างไฟล์ในโปรเจกต์ของคุณ

```text
your-repo/
├── CLAUDE.md                 # ความรู้และกฎของทีม ไม่เกินหนึ่งหน้า
├── REVIEW.md                 # นโยบายการรีวิว PR (tech lead เป็นเจ้าของ)
├── bands.yaml                # ช่วงปกติของตัวเลขโปรดักชัน
└── .sdlc/
    └── export-csv/           # หนึ่งโฟลเดอร์ต่อหนึ่งงาน
        ├── intent.md         # อยากได้อะไร ทำไม ติดอะไร
        ├── spec.md           # ขอบเขตและ acceptance criteria
        └── plan.md           # แก้ไฟล์ไหน เทสอะไร rollback อย่างไร
```

ดูตัวอย่างไฟล์ที่กรอกครบแล้วได้ใน [`examples/.sdlc/export-csv/`](examples/.sdlc/export-csv/)

## เริ่มต้นสำหรับทีมใหม่

บทความต้นฉบับแนะนำให้เริ่มจากขั้นที่ไม่ต้องมีอะไรรองรับก่อน แต่ละขั้นนำมาใช้แยกกันได้ ไม่ต้องรับทั้งลูปในวันแรก

1. ตกลงแม่แบบ `intent.md` ร่วมกัน แล้วให้ Product Owner ใช้จริง
2. รัน `/init` ใน repo ตัด `CLAUDE.md` ที่ได้ให้เหลือแค่สิ่งจำเป็นวันแรก แล้วคอมมิต
3. เลือกนโยบายหนึ่งข้อที่ทีมทำไม่สม่ำเสมอ แล้วเขียนเป็น skill
4. ลิสต์ gate การอนุมัติที่ต้องคงไว้ แล้วทำแต่ละข้อเป็น hook
5. เริ่มเซสชันขนาน 2–3 เซสชันด้วย `claude --worktree <name>` และเพิ่มเฉพาะเมื่อการรีวิวยังตามทัน

## หลักการ (Principles)

| กลุ่ม | หลักการ | ใจความ |
|---|---|---|
| Core | Bottleneck moved | ลงแรงที่ขั้นที่ช้าที่สุด ไม่ใช่ที่การเขียนโค้ด |
| | Files are the handoff | ผลลัพธ์ทุกขั้นต้องเป็นไฟล์ที่คอมมิต ไม่ใช่ข้อความในแชต |
| | Human above the loop | คนตัดสินเจตนาและความเสี่ยง AI ทำงานที่เหลือ |
| Planning | Intent before spec | รู้ว่าอยากได้อะไรและทำไม ก่อนลงรายละเอียด |
| | Plan in docs, not code | แก้แผนในเอกสารถูกกว่ารื้อโค้ด |
| Knowledge | Twice wrong, write it down | ผิดเรื่องเดิมสองครั้ง ให้จดลง `CLAUDE.md` |
| | Hooks over skills | skill ทำให้ผิดน้อยลง hook ทำให้แทบผิดไม่ได้ gate ที่ต้องอยู่รอดควรเป็น hook |
| Verification | Self-check first | ผ่านเทส บิลด์ และ eval ก่อนส่งให้คนดู |
| | Failing test first | แก้บั๊กด้วยเทสที่เฟลก่อน แล้วเก็บเทสไว้ ห้ามแก้เทสเดิมเพื่อให้ผ่าน |
| | No self-approval | ผู้เขียนกับผู้อนุมัติต้องแยกกันเสมอ |
| Adoption | Manual first, loop later | เริ่มจาก `intent.md` กับ `CLAUDE.md` ก่อน แล้วค่อยต่อเป็นลูป |

## อัปเดตและถอนการติดตั้ง

```bash
claude plugin marketplace update sdlc-loop-marketplace
claude plugin update sdlc-loop@sdlc-loop-marketplace
claude plugin uninstall sdlc-loop@sdlc-loop-marketplace
```

## โครงสร้าง repository

```text
sdlc-loop/
├── .claude-plugin/
│   └── marketplace.json          # รายการปลั๊กอินใน marketplace นี้
├── plugins/sdlc-loop/
│   ├── .claude-plugin/plugin.json
│   └── skills/sdlc-mode/
│       ├── SKILL.md              # router, principles, playbooks
│       └── templates/            # แม่แบบ intent, spec, plan, review, bands, claude-rule
├── examples/.sdlc/export-csv/    # ตัวอย่างไฟล์ที่กรอกครบแล้ว
├── docs/sdlc-loop.svg
└── .github/workflows/validate.yml
```

## ร่วมพัฒนา

ยินดีรับ issue และ pull request ดูขั้นตอนได้ที่ [CONTRIBUTING.md](CONTRIBUTING.md) ก่อนส่ง PR ให้รัน:

```bash
claude plugin validate . --strict
claude plugin validate ./plugins/sdlc-loop --strict
```

## เครดิต

- แนวคิดลูป ไฟล์ส่งต่อ และ gate ทั้งหมดอิงจาก [*The AI-native SDLC playbook*](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) โดย Louis Claxton, Anthropic (21 ส.ค. 2026)
- รูปแบบ router skill ได้แรงบันดาลใจจาก `poteto-mode` ใน pstack ของ Lauren Tan
- โปรเจกต์นี้เป็นงานของชุมชน ไม่ใช่ผลิตภัณฑ์ทางการของ Anthropic หรือ Cursor

## License

[MIT](LICENSE)
