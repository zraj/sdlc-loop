# บอกขั้นปัจจุบันของลูป รันหลัง json.awk และ sdlc.awk โดยรับ payload ทาง stdin
BEGIN {
  if (!load_payload() || jget("/hook_event_name") != "SessionStart") exit 0
  active = read_file(ACTIVE_PATH)
  if (!FOUND) exit 0
  parse_active(active)
  if (!valid_slug(SLUG) || !valid_type(TYPE))
    context = ".sdlc/ACTIVE รูปแบบไม่ถูกต้อง ให้ขอให้คนแก้ (ต้องมี `slug:` และ `type: feature|bugfix`)"
  else {
    name = folder_stage(TYPE, ROOT "/.sdlc/" SLUG)
    context = "SDLC loop เปิดอยู่: งาน " SLUG " (type: " TYPE ") ขั้นปัจจุบัน " name \
      ". Gate ถัดไป: " GATE ". แก้โค้ด" (CODE_OK ? "ได้" : "ยังไม่ได้") \
      ". อ่าน skill sdlc-mode และไฟล์ใน .sdlc/" SLUG "/ ก่อนทำต่อ ห้ามเขียนสถานะ Accepted หรือชื่อผู้อนุมัติเอง"
  }
  print "{\"hookSpecificOutput\":{\"hookEventName\":\"SessionStart\",\"additionalContext\":\"" esc(context) "\"}}"
  exit 0
}
