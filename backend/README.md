# 3Next API — NestJS Backend

REST API backend cho ứng dụng **3Next Task Manager**, phục vụ bài tập nhóm.

## Tech Stack

- **NestJS** (Node.js framework)
- **Lưu trữ:** task lưu ra file JSON, capture giữ trong bộ nhớ (xem mục Lưu trữ dữ liệu)
- **Swagger UI** – test API trực tiếp trên trình duyệt
- **Azure App Service** – bản đang dùng, deploy từ repo `3next-server` bằng GitHub Actions. Có thể chạy trên Render theo hướng dẫn bên dưới

---

## Chạy local

```bash
cd backend
npm ci
npm test
npm run start:dev
```

Yêu cầu Node.js 22 trở lên. Swagger UI: http://localhost:3000/api. Health check: http://localhost:3000/healthz.

`npm test` build backend rồi chạy test Node: HTTP flow dùng cùng cấu hình server thật, parser tại nhiều múi giờ, ranking và parse/confirm đồng thời. Các test Gemini dùng phản hồi giả cục bộ, không gửi request hoặc API key ra Google.

---

## Lưu trữ dữ liệu

- **Task** được ghi ra file `tasks-v2.json` mỗi lần thêm, sửa, đổi trạng thái, xóa hoặc sắp xếp lại. File được ghi vào bản tạm rồi đổi tên, nên không bị ghi dở. Máy chủ khởi động lại vẫn đọc lại được.
- **Capture** (ghi chú đang tách việc) chỉ nằm trong bộ nhớ. Đó là trạng thái tạm và ứng dụng tạo lại được.
- Thư mục lưu lấy từ biến môi trường `DATA_DIR`. Trên Azure App Service (Linux) mặc định là `/home/data`. Không đặt `DATA_DIR` và không chạy trên Azure thì không ghi file, dữ liệu chỉ ở trong bộ nhớ, như khi chạy `npm test`.
- Từ RC3, mỗi bản cài Android dùng một khóa riêng ngẫu nhiên 32 byte. Các yêu cầu việc và ghi chú phải có `Authorization: Bearer <64 ký tự hex>`. Trong Swagger, dùng Authorize với khóa thử riêng. Không dùng khóa của thiết bị thật. Máy chủ phân vùng bằng mã băm của khóa. Chỉ chạy một instance với kho JSON.
- Các API không có tiền tố v2 của RC2 đã ngừng hoạt động. Kho dùng chung cũ không được nhập vào dữ liệu cá nhân. Kiểm tra `/healthz` trả về `apiVersion: 2` trước khi dùng APK mới.

---

## Giới hạn sử dụng

- Mỗi địa chỉ IP gọi `/v2` tối đa 300 lần một phút (đổi bằng `RATE_LIMIT_PER_MINUTE`), vượt quá trả 429.
- Mỗi bản cài lưu tối đa 2000 việc và 20 ghi chú đang tách.
- Nếu `tasks-v2.json` bị hỏng, server đổi tên thành `tasks-v2.json.corrupt-<thời điểm>` rồi chạy với kho trống, để còn khôi phục được.

---

## Deploy lên Render

1. Dùng **New → Blueprint**, chọn repo và `render.yaml` ở gốc. Blueprint dùng Docker, root directory `backend`, health check `/healthz`.
2. Nếu tạo **Web Service** thủ công: root directory `backend`, Node 22, build `npm ci --include=dev && npm test && npm prune --omit=dev`, start `npm run start:prod`, health check `/healthz`. `backend/render.yaml` mô tả cấu hình native Node tương đương khi được chọn làm Blueprint path.
3. Cấu hình Gemini qua biến môi trường của Render nếu cần. Trên Render không có ổ đĩa bền theo mặc định, nên dữ liệu mất sau mỗi restart/deploy trừ khi gắn Disk và đặt `DATA_DIR` vào đó.
4. Kiểm tra `/healthz`, `/api` và luồng capture → parse → confirm trên môi trường thử trước khi cập nhật server đang dùng.

Không dùng `/health` cho deploy: endpoint đó là dấu nhận diện API cũ của widget. Backend này chỉ cung cấp `/healthz` và giữ các endpoint Tasks/Captures của Team API.

## Deadline và cập nhật widget

- Parser tính ngày theo `Asia/Ho_Chi_Minh`, không phụ thuộc TZ của máy chủ; `due` được lưu/trả về dưới dạng ISO UTC thật. Khi tạo/sửa task thủ công hoặc nhận kết quả Gemini, timestamp phải có `Z` hoặc offset (ví dụ `+07:00`); chuỗi chỉ có ngày hoặc thiếu múi giờ bị từ chối thay vì phụ thuộc TZ server.
- Ví dụ 09:00 ngày 04/11 ở Việt Nam là `2026-11-04T02:00:00.000Z`. Hạn chỉ có ngày lưu lúc 23:59 Việt Nam và `hasTime=false`.
- Danh sách task trả thêm `timeSemantics: "utc"`. Widget cập nhật đọc dấu này để đổi sang giờ địa phương; server cũ không có dấu thì widget vẫn đọc theo giờ trần như trước.
- **Cài bản widget cập nhật trước khi deploy backend này.** APK cũ luôn dùng `floatingTime=true`, sẽ hiển thị sai giờ với UTC thật. API endpoint và envelope `tasks`/`total` vẫn giữ nguyên; có thêm trường `timeSemantics`.
- Ngày `dd/mm` không ghi năm được hiểu là lần sắp tới; ngày có năm rõ ràng được giữ nguyên. Ngày không hợp lệ có warning, không tự cuộn sang tháng khác.

## Cấu hình Gemini

Request parse cần `apiKey` và model đang được Google hỗ trợ cho dự án của bạn. Có hai cách chọn model:

- Truyền `model` trong request.
- Hoặc đặt biến môi trường `GEMINI_MODEL` trên server. Không có giá trị mặc định cố định.

`GEMINI_TIMEOUT_MS` mặc định 30000, cho phép 1–120000 ms, áp dụng cả lúc đọc response. Timeout trả 504 và đưa capture về `draft` để có thể thử lại. `.env.example` chỉ liệt kê cấu hình; server đọc `process.env`, không tự nạp `.env`. Khi chạy local, đặt biến môi trường trong terminal trước khi khởi động; trên Render dùng Environment.

```powershell
$env:GEMINI_MODEL = 'model-supported-by-your-project'
$env:GEMINI_TIMEOUT_MS = '30000'
npm run start:dev
```

Giá trị model trong ví dụ là placeholder, cần thay bằng model dự án Google thực sự được phép gọi. Kiểm thử tự động không xác minh quyền truy cập, quota hoặc kết quả của Gemini thật.

Trong khi parse đang chạy, request parse hoặc huỷ cùng capture trả 409. Confirm chỉ chấp nhận IDs thuộc danh sách draft hiện tại; IDs sai trả 400 và giữ capture, còn `selectedIds: []` vẫn huỷ tất cả theo hợp đồng.

---

## API Collections

### 📦 Collection 1: Tasks

| Method | Endpoint | Mô tả |
|--------|----------|-------|
| `GET` | `/v2/tasks` | Danh sách task (filter + rank) |
| `POST` | `/v2/tasks` | Tạo task thủ công |
| `GET` | `/v2/tasks/:id` | Chi tiết task |
| `PATCH` | `/v2/tasks/:id` | Cập nhật task |
| `PATCH` | `/v2/tasks/:id/status` | Đánh dấu done/open |
| `PATCH` | `/v2/tasks/reorder` | Sắp xếp thủ công |
| `DELETE` | `/v2/tasks/:id` | Xoá task |

### 📦 Collection 2: Captures

| Method | Endpoint | Mô tả |
|--------|----------|-------|
| `GET` | `/v2/captures` | Danh sách captures |
| `POST` | `/v2/captures` | Tạo capture (văn bản đầu vào) |
| `GET` | `/v2/captures/:id` | Chi tiết + drafts |
| `POST` | `/v2/captures/:id/parse` | Tách task (local / Gemini) |
| `POST` | `/v2/captures/:id/confirm` | Xác nhận → tạo Task |
| `DELETE` | `/v2/captures/:id` | Huỷ capture |

---

## Ví dụ flow đầy đủ

```bash
# 1. Tạo capture
POST /v2/captures
{ "text": "Ngày mai 9h họp nhóm, cuối tuần nộp bài", "mode": "text" }

# 2. Tách task (engine local)
POST /v2/captures/{id}/parse
{ "engine": "local" }

# 3. Xem drafts → chọn id muốn lưu
GET /v2/captures/{id}

# 4. Xác nhận → tạo Tasks
POST /v2/captures/{id}/confirm
{ "selectedIds": ["draft-uuid-1", "draft-uuid-2"] }

# 5. Xem Tasks đã tạo
GET /v2/tasks?status=open&ranked=true
```

