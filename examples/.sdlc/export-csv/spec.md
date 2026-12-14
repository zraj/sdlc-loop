# Spec: Export รายงานยอดขายเป็น CSV

อ้างอิง: [intent.md](./intent.md)

## ขอบเขต
- อยู่ในขอบเขต: ปุ่ม Export บนหน้ารายงานยอดขาย, เลือกช่วงวันที่, ไฟล์ CSV แบบ UTF-8 with BOM
- นอกขอบเขต: Excel (.xlsx), การตั้งเวลา export อัตโนมัติ

## พฤติกรรมที่ต้องการ (acceptance criteria)
- [ ] Given ผู้ใช้มีสิทธิ์ `report:export` When กด Export ช่วง 1–31 ธ.ค. Then ได้ไฟล์ `sales_2026-12-01_2026-12-31.csv`
- [ ] Given ไฟล์มีชื่อลูกค้าภาษาไทย When เปิดใน Excel Then อ่านภาษาไทยได้ถูกต้อง
- [ ] Given ผู้ใช้ไม่มีสิทธิ์ When เรียก API export Then ได้ HTTP 403
- [ ] Given ข้อมูล 200,000 แถว When export Then เสร็จภายใน 30 วินาที

## กฎของบริษัทที่เกี่ยวข้อง
- Security: เบอร์โทรลูกค้าต้อง mask เหลือ 4 ตัวท้าย
- Data: บันทึก audit log ทุกครั้งที่ export
- API: ใช้ streaming response ไม่โหลดทั้งไฟล์เข้าหน่วยความจำ

## คำถามที่ยังเปิดอยู่
- (ปิดแล้ว) ต้องซ่อนเบอร์โทรหรือไม่ — ตอบ: mask เหลือ 4 ตัวท้าย

---
สถานะ: Accepted
เซ็นรับโดย: คุณสมศรี (Product Owner) · Tech lead: คุณวิชัย · วันที่: 2026-12-14
