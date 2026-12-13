# FiberPatrol — Supabase Staging & Cleanup Pipeline

Thư mục này chứa toàn bộ tài nguyên hạ tầng đệm (Staging) trên Supabase khớp 1-to-1 với đặc tả trong `03_hop_dong_json_va_luong_webhook.md`.

## 1. Cấu trúc thư mục
- `migrations/0001_initial_staging.sql`: Tạo 4 bảng đệm (`patrol_sessions`, `gps_points`, `patrol_photos`, `patrol_reports`), bucket private `patrol-photos` (`10 MB`, `image/jpeg`), 14 chính sách RLS (tuyệt đối **không có `DELETE`** cho role `authenticated`), trigger `updated_at` và trigger `pg_net` bắn Webhook khi `status` chuyển sang `'completed'`.
- `functions/cleanup-patrol/index.ts`: Edge Function (`POST /functions/v1/cleanup-patrol`) dọn sạch dữ liệu tạm sau khi Server nội bộ xác nhận ingest thành công.
- `.env.example`: Mẫu biến môi trường cho Server nội bộ và Edge Function (tuyệt đối **không** đưa `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_WEBHOOK_SECRET`, hay `CLEANUP_WEBHOOK_SHARED_SECRET` vào mã nguồn Flutter hoặc `--dart-define`).

## 2. Triển khai Schema & Vault Secrets
1. Áp dụng migration `migrations/0001_initial_staging.sql` lên project Supabase Staging (`supabase db push` hoặc SQL Editor).
2. Khai báo 2 secret trong **Supabase Vault** để trigger `notify_internal_server_patrol_completed()` đọc an toàn (không rollback commit nếu thiếu secret):
   ```sql
   SELECT vault.create_secret('https://patrol-api.internal.vn/api/v1/webhooks/supabase/patrol-completed', 'internal_webhook_url');
   SELECT vault.create_secret('whsec_sample_7f9a2b4c8d1e6f3a0b5c9d2e4f8a1b3c', 'webhook_hmac_secret');
   ```
   *(Hoặc cấu hình qua **Supabase Dashboard → Database → Webhooks** lắng nghe `UPDATE` trên `public.patrol_sessions`.)*

## 3. Triển khai Edge Function `cleanup-patrol`
```bash
supabase secrets set CLEANUP_WEBHOOK_SHARED_SECRET=<CLEANUP_WEBHOOK_SHARED_SECRET>
supabase functions deploy cleanup-patrol --no-verify-jwt
```
*(Edge Function tự xác thực đồng thời `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>` và `X-Cleanup-Secret` bằng so sánh constant-time.)*

## 4. Quy trình 12 bước Webhook → Pull → Verify SHA-256 → Storage-First Cleanup
1. App di động hoàn tất đẩy `patrol_sessions` (`in_progress`/`paused`), `gps_points`, ảnh JPEG lên `patrol-photos/<technician_id>/<patrol_id>/<photo_id>.jpg`, `patrol_photos`, `patrol_reports`, rồi mới `PATCH status = 'completed'`.
2. Trigger `trg_patrol_completed_webhook` gửi JSON `event_type = "patrol.completed"` kèm `X-Webhook-Signature` (`sha256=<hex_hmac>`), `X-Webhook-Timestamp`, `X-Idempotency-Key`.
3. Server nội bộ xác thực chữ ký HMAC-SHA256, trả `202 Accepted`, kéo đủ `patrol_sessions`, `patrol_reports`, phân trang `gps_points` (`Range`), `patrol_photos`, tải từng JPEG và đối soát **`SHA256(bytes) == file_sha256`** + **`bytes.length == file_size_bytes`**.
4. Sau khi commit giao dịch nguyên tử vào DB/NAS nội bộ, Server gọi `POST /functions/v1/cleanup-patrol`:
   - Kiểm tra `status == 'completed'` và khớp `verified_gps_count` / `verified_photo_count` (lệch trả `409 COUNT_MISMATCH`).
   - **Xóa Storage objects (`patrol-photos`) TRƯỚC** (lỗi trả `502`, tuyệt đối không xóa DB).
   - **Xóa `public.patrol_sessions` SAU** (`ON DELETE CASCADE` xóa `gps_points`, `patrol_photos`, `patrol_reports`).

## 5. Cron Sweep Fallback (15 phút) & Chính sách giữ ảnh gốc trên máy (R3.D)
- **Cron Sweep:** Mỗi 15 phút, Server nội bộ quét `patrol_sessions?status=eq.completed&submitted_at=lt.<NOW-5m>` để thu hồi mọi phiên bị rớt webhook hoặc chưa cleanup.
- **Ảnh gốc trên điện thoại:** Quy trình cleanup **CHỈ** xóa dữ liệu đệm trên Supabase Cloud; ứng dụng Flutter giữ nguyên ảnh gốc tại `Documents/patrol_photos/` (`local_file_deleted = 0`) cho đến khi kỹ thuật viên tự xóa thủ công.
