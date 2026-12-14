# Plan: Export รายงานยอดขายเป็น CSV

อ้างอิง: [spec.md](./spec.md)

## ไฟล์ที่จะแก้ และแก้อะไร
| ไฟล์ | การเปลี่ยนแปลง |
|---|---|
| `api/routes/reports.ts` | เพิ่ม `GET /reports/sales/export` แบบ streaming ตรวจสิทธิ์ `report:export` |
| `api/services/salesExport.ts` | ไฟล์ใหม่: query แบบ cursor ทีละ 5,000 แถว แปลงเป็น CSV, mask เบอร์โทร |
| `api/services/audit.ts` | เพิ่ม event `report.exported` |
| `web/pages/reports/sales.tsx` | เพิ่มปุ่ม Export และตัวเลือกช่วงวันที่ |

## เทสที่จะเพิ่มหรือแก้
- `salesExport.test.ts`: BOM, การ escape เครื่องหมายจุลภาค, การ mask เบอร์ (AC 1, 2)
- `reports.export.test.ts`: 403 เมื่อไม่มีสิทธิ์ (AC 3)
- `export.perf.test.ts`: 200,000 แถวภายใน 30 วินาที (AC 4)

## ความเสี่ยงและวิธี rollback
- ความเสี่ยง: query หนักกระทบฐานข้อมูลหลักช่วงสิ้นเดือน
- Rollback: ปิด feature flag `sales_export` ได้ทันทีโดยไม่ต้อง deploy

## ลำดับการทำ
1. เขียนเทสที่เฟลสำหรับ `salesExport`
2. ทำ service จนเทสผ่าน
3. เพิ่ม route และ audit log
4. เพิ่ม UI หลัง feature flag

---
สถานะ: Accepted
ยอมรับโดย: คุณวิชัย (Tech Lead) · วันที่: 2026-12-14
