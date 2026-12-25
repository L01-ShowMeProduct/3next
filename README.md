# 3Next — AI Quick Capture & Next Action Assistant

> **Nói một câu – biết ngay 3 việc cần làm tiếp.**

3Next là mobile app giúp sinh viên và người trẻ bận rộn ghi lại task/deadline thật nhanh bằng giọng nói hoặc text. Ứng dụng tách nội dung thành **task, deadline, mức ưu tiên** và gợi ý tối đa **3 việc cần làm tiếp theo**.


## 1. Links

| Tài nguyên | Link |
|---|---|
| Wiki (tài liệu dự án) | https://github.com/L01-ShowMeProduct/3next/wiki |
| Project board | https://github.com/orgs/L01-ShowMeProduct/projects/1 |
| Design (Figma) | https://www.figma.com/design/4RREZGItQj0N0mV3ZdMH3W/Untitled--Copy-?node-id=0-1 |
| Prototype tương tác | https://www.figma.com/proto/4RREZGItQj0N0mV3ZdMH3W/?page-id=0%3A1&node-id=22-681&starting-point-node-id=22%3A681&scaling=min-zoom&content-scaling=fixed&show-proto-sidebar=1 |
| Landing page | https://l01-showmeproduct.github.io/3next/ |
| Case study Behance | https://www.behance.net/gallery/258883263/3Next-AI-Quick-Capture-Next-Action-Assistant |

> Tài liệu của Assignment 1 (Project Direction, Mobile Rationale, Evidence Plan, User Research, Existing Solutions, Business Canvas, MVP Scope, User Stories, User Flows, Project Plan...) nằm trên **Wiki**. Báo cáo BTL3 nằm trong [report/](report/3Next-BTL3.pdf).

## 2. Tech stack

- **Mobile** dùng Flutter và Dart. Luồng chính gồm ghi việc, xem và sửa bản nháp, xác nhận lưu và xem Top 3.
- **Backend** dùng NestJS, TypeScript và Node.js, cung cấp REST API qua HTTPS trên Azure App Service Linux B1. Swagger ở đường dẫn `/api` và health check ở `/healthz`. Xem `backend/README.md`.
- **Tách việc** dùng bộ quy tắc tiếng Việt của server. Backend hỗ trợ Gemini khi có `GEMINI_API_KEY` và `GEMINI_MODEL` trong môi trường chạy.
- **Dữ liệu** của việc cần làm lưu ra tệp JSON trên server và còn sau khi khởi động lại. Mỗi bản cài Android có khóa riêng nên không thấy việc của nhau, nhưng chưa có tài khoản đăng nhập. Widget Android đang dùng nằm trong `mobile/android/`; `android-widget/` là bản thử nghiệm cũ.

## 3. Cấu trúc thư mục

```text
3next/
├── README.md
├── .gitignore
├── mobile/        # source code mobile app
├── backend/       # API / AI service
├── report/        # báo cáo BTL3
├── poster/        # poster A0
└── docs/          # landing page
    └── assets/    # hình ảnh, diagram dùng cho wiki
```

## 4. Chạy dự án

```bash
cd mobile
flutter pub get
flutter run
```

Cần chạy backend trước (xem `backend/README.md`). Máy ảo Android mặc định gọi `http://10.0.2.2:3000`; đổi bằng `--dart-define=API_BASE_URL=...`.

Hiện có: ghi việc bằng text hoặc giọng nói → server tách việc và hạn theo quy tắc tiếng Việt → xem, sửa và xác nhận → Top 3, kèm widget, nhắc việc và lưu tạm khi mất mạng.

## 5. Git workflow

### Các nhánh chính

| Branch | Mục đích |
|---|---|
| `main` | Nhánh chính để tích hợp các thay đổi đã review. |
| `feature/<ten-task>` | Mỗi task một nhánh riêng, tách từ `main`. |

### Làm một task mới

```bash
git switch main
git pull origin main
git switch -c feature/<ten-task>

# ... code ...

git add .
git commit -m "feat: mô tả ngắn thay đổi"
git push -u origin feature/<ten-task>
```

Sau đó tạo Pull Request `feature/<ten-task> → main`. Ghi `Closes #<số issue>` trong mô tả PR để tự đóng task trên Project board. Ít nhất 1 thành viên khác review rồi mới merge.

### Cập nhật nhánh của mình khi `main` có code mới

```bash
git switch main
git pull origin main
git switch feature/<ten-task>
git merge main
```

### Quy ước đặt tên

```text
Branch:  feature/...   chức năng mới
         fix/...       sửa lỗi
         docs/...      tài liệu
         chore/...     cấu hình, bảo trì
         test/...      kiểm thử

Commit:  feat: add quick capture screen
         fix: correct deadline parsing
         docs: update setup instructions
         chore: add gitignore
```

## 6. Nguyên tắc làm việc nhóm

- Không push trực tiếp vào `main`.
- Mỗi task = 1 issue trên Project board = 1 branch riêng.
- Pull Request nhỏ, tập trung vào một thay đổi.
- Ít nhất một thành viên khác review trước khi merge.
- Không commit `.env`, API key hoặc secret.

## Landing page BTL2

Trang đã được đăng công khai tại https://l01-showmeproduct.github.io/3next/ (GitHub Pages, nhánh `main`, thư mục `/docs`).

| File | Nội dung |
|---|---|
| `docs/index.html` | **Trang chính**, do Chính làm (dùng `landing.css`, `landing.js` và font Inter tự lưu trong repo). Đã bổ sung khối trạng thái phát triển, số liệu khảo sát, tên nhóm và thẻ chia sẻ |
| `docs/assets/landing/` | Logo, ảnh màn hình ứng dụng, font |

Chạy thử trên máy, từ thư mục gốc repo:

```bash
python -m http.server 5188 --directory docs
```

Mở `http://localhost:5188`.

Link Behance đã gắn vào thẻ BEHANCE trong `docs/index.html`. Sau khi đẩy lên `main`, Pages tự cập nhật trong khoảng một phút. Kiểm tra trên điện thoại và bằng tab ẩn danh trước khi nộp.

AI hỗ trợ soạn nội dung, viết mã và kiểm tra responsive cho landing page. Nhóm cần rà soát, xác nhận nội dung và cập nhật tình trạng sản phẩm trước khi công bố.
