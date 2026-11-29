# 3Next — AI Quick Capture & Next Action Assistant

> **Nói một câu – biết ngay 3 việc cần làm tiếp.** 

3Next là mobile app giúp sinh viên và người trẻ bận rộn ghi lại task/deadline thật nhanh bằng giọng nói hoặc text. AI tự tách nội dung thành **task, deadline, mức ưu tiên** và luôn chỉ hiển thị **3 việc quan trọng nhất** cần làm tiếp theo.


## 1. Links

| Tài nguyên | Link |
|---|---|
| Wiki (tài liệu dự án) | https://github.com/L01-ShowMeProduct/3next/wiki |
| Project board | https://github.com/orgs/L01-ShowMeProduct/projects/1 |
| Design (Figma) | _TBD_ |

> Toàn bộ tài liệu của Assignment (Project Direction, Mobile Rationale, Evidence Plan, User Research, Existing Solutions, Business Canvas, MVP Scope, User Stories, User Flows, Project Plan...) nằm trên **Wiki**, không nằm trong repo.

## 2. Tech stack của bản Android demo

- **Mobile** dùng Flutter và Dart. Luồng chính gồm ghi việc, xem và sửa bản nháp, xác nhận lưu và xem Top 3.
- **Backend** dùng NestJS, TypeScript và Node.js, cung cấp REST API qua HTTPS trên Azure App Service Linux B1. Swagger ở đường dẫn `/api` và health check ở `/healthz`.
- **Tách việc** trên APK dùng bộ quy tắc tiếng Việt của server. Backend hỗ trợ Gemini khi có `GEMINI_API_KEY` và `GEMINI_MODEL` trong môi trường chạy.
- **Dữ liệu demo** được dùng chung và lưu trong RAM. Dữ liệu sẽ mất khi khởi động lại server. Bản này chưa tích hợp đăng nhập, widget hoặc thông báo nhắc hạn.

## 3. Cấu trúc thư mục

```text
3next/
├── README.md
├── .gitignore
├── mobile/        # source code mobile app
├── backend/       # API / AI service (nếu cần)
└── docs/          # tài liệu phụ
    └── assets/    # hình ảnh, diagram dùng cho wiki
```

## 4. Chạy dự án

Xem [hướng dẫn chạy và build Android](mobile/README.md) và [hướng dẫn chạy API](backend/README.md).

## 5. Git workflow

### Các nhánh chính

| Branch | Mục đích |
|---|---|
| `main` | Bản ổn định, luôn demo được. Chỉ merge từ `develop` khi release. |
| `develop` | Nhánh tích hợp, mọi task merge vào đây. |
| `feature/<ten-task>` | Mỗi task một nhánh riêng, tách từ `develop`. |

### Làm một task mới

```bash
git switch develop
git pull origin develop
git switch -c feature/<ten-task>

# ... code ...

git add .
git commit -m "feat: mô tả ngắn thay đổi"
git push -u origin feature/<ten-task>
```

Sau đó tạo Pull Request `feature/<ten-task> → develop`. Ghi `Closes #<số issue>` trong mô tả PR để tự đóng task trên Project board. Ít nhất 1 thành viên khác review rồi mới merge.

### Cập nhật nhánh của mình khi `develop` có code mới

```bash
git switch develop
git pull origin develop
git switch feature/<ten-task>
git merge develop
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
