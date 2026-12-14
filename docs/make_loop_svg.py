"""Generate docs/sdlc-loop.svg: modern bilingual AI-native SDLC loop."""
import math
import sys

W, H = 1000, 860
CX, CY, R = 500, 452, 236
BW, BH = 176, 66            # stage card
CW, CH = 206, 54            # handoff chip
RC = R + 118                # chip radius

TH = "'Noto Sans Thai','Sarabun','Leelawadee UI','Thonburi',sans-serif"
EN = "'Inter','Segoe UI','Helvetica Neue',Arial,'Noto Sans Thai','Sarabun',sans-serif"
MONO = "'JetBrains Mono','SFMono-Regular',Menlo,Consolas,monospace"

stages = [  # angle, num, english, thai, main color, light color
    (-90, 1, "Plan", "วางแผน", "#2563EB", "#DBEAFE"),
    (-30, 2, "Design", "ออกแบบ", "#7C3AED", "#EDE9FE"),
    (30, 3, "Build", "เขียนโค้ด", "#059669", "#D1FAE5"),
    (90, 4, "Test", "ทดสอบ", "#EA580C", "#FFEDD5"),
    (150, 5, "Deploy", "ดีพลอย", "#DB2777", "#FCE7F3"),
    (210, 6, "Maintain", "ดูแลระบบ", "#0891B2", "#CFFAFE"),
]
handoffs = [  # file, gate (en), gate (th)
    ("intent.md", "PO accepts", "PO ยอมรับเจตนา"),
    ("spec.md", "PO signs off", "PO เซ็นรับสเปก"),
    ("plan.md", "Engineer accepts plan", "ยอมรับแผนก่อนแก้โค้ด"),
    ("tests + evals", "All checks pass", "เทสและ eval ผ่าน"),
    ("PR · REVIEW.md", "Owner + release mgr", "คนอนุมัติ PR และ release"),
    ("new intent.md", "On-call triage", "on-call คัดกรอง"),
]


def pt(deg, r=R):
    a = math.radians(deg)
    return CX + r * math.cos(a), CY + r * math.sin(a)


def exit_angle(center_deg, direction):
    nx, ny = pt(center_deg)
    d = center_deg
    while True:
        d += direction * 0.25
        x, y = pt(d)
        if abs(x - nx) > BW / 2 + 10 or abs(y - ny) > BH / 2 + 10:
            return d


def head(x, y, ang_deg, color, size=10):
    a = math.radians(ang_deg)
    tx, ty = -math.sin(a), math.cos(a)
    nx, ny = -ty, tx
    p1 = (x - size * tx + size * 0.62 * nx, y - size * ty + size * 0.62 * ny)
    p2 = (x - size * tx - size * 0.62 * nx, y - size * ty - size * 0.62 * ny)
    return (f'<path d="M{p1[0]:.1f} {p1[1]:.1f} L{x:.1f} {y:.1f} L{p2[0]:.1f} {p2[1]:.1f}" fill="none" '
            f'stroke="{color}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>')


boxes = []   # for overlap check
o = []
o.append(f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<title>AI-native SDLC loop · ลูปพัฒนาซอฟต์แวร์แบบ AI-native</title>
<desc>Six stages in a loop: Plan, Design, Build, Test, Deploy, Maintain. Each stage hands off a committed file and passes a human gate.</desc>
<defs>
  <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#F8FAFF"/><stop offset="1" stop-color="#F5F3FF"/>
  </linearGradient>
  <radialGradient id="hub" cx="0.5" cy="0.4" r="0.7">
    <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#EEF2FF"/>
  </radialGradient>
  <filter id="sh" x="-20%" y="-20%" width="140%" height="160%">
    <feDropShadow dx="0" dy="4" stdDeviation="6" flood-color="#1E1B4B" flood-opacity="0.10"/>
  </filter>
  <filter id="sh2" x="-20%" y="-20%" width="140%" height="160%">
    <feDropShadow dx="0" dy="2" stdDeviation="3" flood-color="#1E1B4B" flood-opacity="0.08"/>
  </filter>
</defs>
<rect x="0.5" y="0.5" width="{W-1}" height="{H-1}" rx="24" fill="url(#bg)" stroke="#E5E7EB"/>
<text x="40" y="58" font-family="{EN}" font-size="24" font-weight="700" fill="#111827">AI-native SDLC loop</text>
<text x="{W-40}" y="58" text-anchor="end" font-family="{EN}" font-size="13" fill="#9CA3AF">Based on Anthropic’s AI-native SDLC playbook</text>
<text x="40" y="86" font-family="{TH}" font-size="16" fill="#6B7280">ลูปพัฒนาซอฟต์แวร์แบบ AI-native · ส่งต่องานด้วยไฟล์ คนตัดสินที่ทุก gate</text>''')

# background track
o.append(f'<circle cx="{CX}" cy="{CY}" r="{R}" fill="none" stroke="#E0E7FF" stroke-width="18" opacity="0.7"/>')

# arcs colored by the source stage
for i, s in enumerate(stages):
    nxt = stages[(i + 1) % 6][0] + (360 if i == 5 else 0)
    a1, a2 = exit_angle(s[0], +1), exit_angle(nxt, -1)
    x1, y1 = pt(a1)
    x2, y2 = pt(a2)
    o.append(f'<path d="M{x1:.1f} {y1:.1f} A{R} {R} 0 0 1 {x2:.1f} {y2:.1f}" fill="none" stroke="{s[4]}" '
             f'stroke-width="3" stroke-linecap="round"/>' + head(x2, y2, a2, s[4]))

# hub
o.append(f'<circle cx="{CX}" cy="{CY}" r="112" fill="url(#hub)" stroke="#C7D2FE" stroke-width="1.5" filter="url(#sh)"/>')
r2 = 128
s_ = pt(-62, r2)
e_ = pt(-118 + 360, r2)
o.append(f'<path d="M{s_[0]:.1f} {s_[1]:.1f} A{r2} {r2} 0 1 1 {e_[0]:.1f} {e_[1]:.1f}" fill="none" '
         f'stroke="#A5B4FC" stroke-width="2" stroke-dasharray="2 7" stroke-linecap="round"/>')
o.append(head(e_[0], e_[1], -118 + 360, "#818CF8", 9))
# git glyph
gx, gy = CX, CY - 52
o.append(f'''<g stroke="#F05033" stroke-width="3" fill="none" stroke-linecap="round">
  <line x1="{gx-12}" y1="{gy-12}" x2="{gx-12}" y2="{gy+14}"/>
  <path d="M{gx+12} {gy-4} C{gx+12} {gy+6} {gx-12} {gy+2} {gx-12} {gy+10}"/>
</g>
<g fill="#FFFFFF" stroke="#F05033" stroke-width="3">
  <circle cx="{gx-12}" cy="{gy-14}" r="5"/><circle cx="{gx-12}" cy="{gy+16}" r="5"/><circle cx="{gx+12}" cy="{gy-8}" r="5"/>
</g>''')
o.append(f'<text x="{CX}" y="{CY+2}" text-anchor="middle" font-family="{EN}" font-size="21" font-weight="700" fill="#1E1B4B">commit to git</text>')
o.append(f'<text x="{CX}" y="{CY+28}" text-anchor="middle" font-family="{TH}" font-size="16" fill="#4B5563">ทุกขั้น commit ลง git</text>')
o.append(f'<text x="{CX}" y="{CY+54}" text-anchor="middle" font-family="{EN}" font-size="12.5" fill="#6B7280">files are the handoff</text>')
boxes.append(("hub", CX - 112, CY - 112, CX + 112, CY + 112))

# stage cards
for ang, num, en, th, c, lc in stages:
    x, y = pt(ang)
    l, t = x - BW / 2, y - BH / 2
    boxes.append((en, l, t, l + BW, t + BH))
    o.append(f'<g filter="url(#sh)"><rect x="{l:.1f}" y="{t:.1f}" width="{BW}" height="{BH}" rx="16" fill="#FFFFFF" stroke="{lc}" stroke-width="2"/></g>')
    o.append(f'<rect x="{l+12:.1f}" y="{t+15:.1f}" width="36" height="36" rx="11" fill="{c}"/>')
    o.append(f'<text x="{l+30:.1f}" y="{t+39:.1f}" text-anchor="middle" font-family="{EN}" font-size="17" font-weight="700" fill="#FFFFFF">{num}</text>')
    o.append(f'<text x="{l+60:.1f}" y="{t+30:.1f}" font-family="{EN}" font-size="19" font-weight="700" fill="#111827">{en}</text>')
    o.append(f'<text x="{l+60:.1f}" y="{t+52:.1f}" font-family="{TH}" font-size="15" fill="{c}">{th}</text>')

# handoff chips at arc midpoints
for i, (f, gen, gth) in enumerate(handoffs):
    mid = stages[i][0] + 30
    c = stages[i][4]
    x, y = pt(mid, RC)
    l, t = x - CW / 2, y - CH / 2
    boxes.append((f, l, t, l + CW, t + CH))
    o.append(f'<g filter="url(#sh2)"><rect x="{l:.1f}" y="{t:.1f}" width="{CW}" height="{CH}" rx="12" fill="#FFFFFF" stroke="#E5E7EB"/></g>')
    # file icon
    ix, iy = l + 14, t + 13
    o.append(f'<path d="M{ix:.1f} {iy:.1f} h14 l7 7 v21 h-21 z" fill="{stages[i][5]}" stroke="{c}" stroke-width="1.6" stroke-linejoin="round"/>'
             f'<path d="M{ix+14:.1f} {iy:.1f} v7 h7" fill="none" stroke="{c}" stroke-width="1.6" stroke-linejoin="round"/>')
    o.append(f'<text x="{l+44:.1f}" y="{t+23:.1f}" font-family="{MONO}" font-size="14" font-weight="600" fill="#111827">{f}</text>')
    o.append(f'<text x="{l+44:.1f}" y="{t+42:.1f}" font-family="{TH}" font-size="12.5" fill="#6B7280">{gth}</text>')

# legend
ly = H - 34
o.append(f'<g font-family="{TH}" font-size="13.5" fill="#4B5563">'
         f'<rect x="40" y="{ly-14}" width="18" height="18" rx="5" fill="#FFFFFF" stroke="#C7D2FE" stroke-width="2"/>'
         f'<text x="66" y="{ly}">Stage · ขั้นตอน</text>'
         f'<path d="M210 {ly-15} h11 l5 5 v15 h-16 z" fill="#EEF2FF" stroke="#6366F1" stroke-width="1.4"/>'
         f'<text x="236" y="{ly}">Handoff file + human gate · ไฟล์ส่งต่อ และจุดที่คนตัดสิน</text>'
         "</g>")
o.append("</svg>")

# overlap check
bad = []
for i in range(len(boxes)):
    for j in range(i + 1, len(boxes)):
        a, b = boxes[i], boxes[j]
        if a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]:
            bad.append((a[0], b[0]))
    n, l, t, r, btm = boxes[i]
    if l < 16 or r > W - 16 or t < 100 or btm > H - 60:
        bad.append((n, "edge"))
print("overlaps:", bad or "none")
open(sys.argv[1], "w").write("\n".join(o) + "\n")
