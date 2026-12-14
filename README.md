<div align="center">

# SDLC Loop

**ปลั๊กอินสำหรับ Claude Code ที่พางานทุกชิ้นวิ่งผ่านลูป SDLC แบบ AI-native**
**วางแผน → ออกแบบ → เขียนโค้ด → ทดสอบ → ดีพลอย → ดูแลระบบ โดยส่งต่องานด้วยไฟล์ Markdown ที่คอมมิตไว้**

[![Validate plugin](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml/badge.svg)](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-1.0.0-534AB7)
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
- **แม่แบบไฟล์ครบชุด** สำหรับ `intent.md`, `spec.md`, `plan.md` และกฎใน `CLAUDE.md`
- **กันพลาดในตัว** ห้ามเขียนโค้ดก่อนมีแผน ห้ามเอเจนต์อนุมัติ PR ของตัวเอง และหยุดถามก่อนทำสิ่งที่ย้อนกลับไม่ได้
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
| 1 Plan | คุยจนเป้าหมายชัด แล้วเขียน spec ตามกฎบริษัท | `intent.md` → `spec.md` | PO อนุมัติ `intent.md` |
| 2 Design | วางแผนว่าจะแก้ไฟล์ไหนและเทสอะไร | `plan.md` | คนรีวิวแผนก่อนเขียนโค้ด |
| 3 Code | เขียนโค้ดตามแผน จดบทเรียนเมื่อผิดซ้ำ | `CLAUDE.md` | — |
| 4 Test | รันเทสและบิลด์ แก้บั๊กด้วยเทสที่เฟลก่อน | เทสในรีโป | เทสและบิลด์ต้องผ่าน |
| 5 Deploy | เปิด PR และให้ AI อีกตัวรีวิว | Pull request | คนตัดสินเจตนาและความเสี่ยง |
| 6 Monitor | เฝ้าตัวเลข วิเคราะห์เมื่อเพี้ยนมาก | `intent.md` ใหม่ | คนอนุมัติ fix หรือ rollback |

### โครงสร้างไฟล์ในโปรเจกต์ของคุณ

```text
your-repo/
├── CLAUDE.md                 # ความรู้และกฎของทีม สะสมไปเรื่อย ๆ
└── .sdlc/
    └── export-csv/           # หนึ่งโฟลเดอร์ต่อหนึ่งงาน
        ├── intent.md         # อยากได้อะไร ทำไม ติดอะไร
        ├── spec.md           # ขอบเขตและ acceptance criteria
        └── plan.md           # แก้ไฟล์ไหน เทสอะไร rollback อย่างไร
```

ดูตัวอย่างไฟล์ที่กรอกครบแล้วได้ใน [`examples/.sdlc/export-csv/`](examples/.sdlc/export-csv/)

## หลักการ (Principles)

| กลุ่ม | หลักการ | ใจความ |
|---|---|---|
| Core | Bottleneck moved | ลงแรงที่ขั้นที่ช้าที่สุด ไม่ใช่ที่การเขียนโค้ด |
| | Files are the handoff | ผลลัพธ์ทุกขั้นต้องเป็นไฟล์ที่คอมมิต ไม่ใช่ข้อความในแชต |
| | Human above the loop | คนตัดสินเจตนาและความเสี่ยง AI ทำงานที่เหลือ |
| Planning | Intent before spec | รู้ว่าอยากได้อะไรและทำไม ก่อนลงรายละเอียด |
| | Plan in docs, not code | แก้แผนในเอกสารถูกกว่ารื้อโค้ด |
| Knowledge | Twice wrong, write it down | ผิดเรื่องเดิมสองครั้ง ให้จดลง `CLAUDE.md` |
| | Hooks over skills | skill ทำให้ผิดน้อยลง hook ทำให้แทบผิดไม่ได้ |
| Verification | Self-check first | ผ่านเทสและบิลด์ก่อนส่งให้คนดู |
| | Failing test first | แก้บั๊กด้วยเทสที่เฟลก่อน แล้วเก็บเทสไว้ |
| | No self-approval | ผู้เขียนกับผู้อนุมัติต้องแยกกันเสมอ |
| Adoption | Manual first, loop later | ทำทีละขั้นด้วยมือก่อน แล้วค่อยต่อเป็นลูป |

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
│       └── templates/            # แม่แบบ intent, spec, plan, claude-rule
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

- แนวคิดลูปมาจาก Anthropic, *"The AI-native SDLC playbook"* (claude.com)
- รูปแบบ router skill ได้แรงบันดาลใจจาก `poteto-mode` ใน [pstack](https://github.com/cursor/plugins/tree/main/pstack) ของ Lauren Tan
- โปรเจกต์นี้เป็นงานของชุมชน ไม่ใช่ผลิตภัณฑ์ทางการของ Anthropic หรือ Cursor

## License

[MIT](LICENSE)
