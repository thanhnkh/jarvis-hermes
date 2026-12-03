# PROJECT_CONTEXT — Jarvis × Hermes

- Phiên bản: 1.2 · Ngày: 2026-12-02 (thêm tiến độ Pha 0)
- Vai trò của file: **bản tóm tắt dẫn xuất**, không phải nơi ra quyết định. Khi mâu thuẫn, Master Architecture v3 và Google Sheets Jarvis Governance có hiệu lực.
- Bản gốc hiện nằm trong Claude Project "Jarvis Development". Khi repo Git `jarvis-hermes` có, bản gốc chuyển về repo; CLAUDE.md và AGENTS.md chỉ **tham chiếu** file này, không chép lại. Cơ chế đọc file ngữ cảnh thật của từng công cụ (Claude Code, Codex, Hermes) phải kiểm chứng bằng test T31.

## Tài sản và nguồn sự thật

| Tài sản | Vai trò | Liên kết |
| --- | --- | --- |
| Master Architecture & Implementation Plan v3 | Kiến trúc, quyết định (ADL), lộ trình, runbook Pha 0 | https://claude.ai/artifact/DdNikTRrg6EU9TG6BaJ9DY |
| Google Sheets "Jarvis Governance" | Risk Register, Pha 0 Test Log, Baseline & Value Tracking (bản gốc; .xlsx chỉ là bản xuất) | https://docs.google.com/spreadsheets/d/1jQLWHg1U9M48EH3JKqGsdiEYFa0UfHxe24yxaFE5k6o/edit |
| PROJECT_CONTEXT.md | Tóm tắt ngữ cảnh cho người và công cụ | File này |
| Repo GitHub private `jarvis-hermes` | Cấu hình đã loại secret, script, báo cáo cổng | Chưa tạo (TOM-06) |

## Mục tiêu

Personal AI Operating System đa mục tiêu cho anh Tom, dựng trên Hermes Agent, dùng TomBrain làm tri thức lõi. Thành công đo bằng bốn nhóm giá trị: Operational, Intellectual (quan trọng nhất), Compounding, Creation; không đo bằng số model, agent hay skill. Nguyên tắc gốc: Jarvis phục vụ anh, anh không phải phục vụ Jarvis.

## Nguyên tắc thiết kế

Knowledge Ownership · Technology Independence · Intelligence Compounding · Human Accountability · Operational Simplicity (chi tiết ở Master v3 mục 2). Ba quy tắc vận hành: Native First, Custom Second · an toàn bằng kiến trúc và quyền hạn, không bằng prompt · chỉ đầu tư thêm khi có nhu cầu thực tế.

## Đã chốt (Decided)

- Hermes làm lớp điều phối; Codex và Claude Code làm công cụ lập trình, giao việc qua GitHub Issue.
- Hai container riêng: Cá nhân và Công việc. Không chia sẻ secret, thư mục làm việc hay database trạng thái. Profile của Hermes không được coi là ranh giới bảo mật.
- Trang tổng hợp Kanban chỉ đọc, chỉ anh xem qua Tailscale; không thành đường vòng giữa hai container.
- Định tuyến model bằng `model_map` (plugin advanced-delegation). Không dùng `profile_routes` nối chéo hai profile.
- LiteLLM riêng `litellm-hermes`, ghim phiên bản, `api_mode: anthropic_messages`. Model gọi theo vai: router = Claude Haiku 5.5, planner = GPT-6.1 Sol, researcher = Gemini 3.8 Flash, reviewer = Claude Sonnet 5.5.
- Duyệt lệnh: `approvals.mode: manual`, `cron_mode: deny`. Memory và skill ghi qua hàng chờ duyệt; Curator `consolidate: false`.
- Hermes chỉ đọc TomBrain qua MCP (search_books, search_notes, list_books). Ghi vào TomBrain do anh kiểm soát.
- Gmail Cấp 1 chỉ `gmail.readonly`. Hermes không tự gửi email trong giai đoạn đầu.
- Kênh: Telegram (mỗi container một bot) và Hermes Desktop qua Tailscale; Open WebUI dự phòng.
- Backup mã hóa bằng rclone lên OneDrive; mục tiêu RPO 24h, RTO 4h.
- Control Plane tách khỏi Product Runtime; sản phẩm không truy cập trực tiếp TomBrain.

## Không được tự thay đổi

- Không đụng Jarvis hiện hữu (brain_api, brain_mcp, Qdrant, Neo4j, LiteLLM của Jarvis, Open WebUI, n8n, NPM, whoop-mcp). Ngoại lệ duy nhất: năm việc vệ sinh bảo mật ở Bước 1b (ADR-20), duyệt từng việc.
- Mạng Hermes nằm ngoài 172.16.0.0/12 (10.88.0.0/16), mặc định cấm, chỉ mở brain_mcp 6000 (ADR-21). Container Hermes có mem_limit cứng và bị tắt trước Jarvis khi thiếu RAM (ADR-23). Stack Hermes dùng docker compose v2; Jarvis giữ v1 (ADR-22).
- Không chia sẻ secret, thư mục làm việc hay database giữa hai container.
- Không có đường gọi API trực tiếp hay fallback nào vô hiệu hóa kiểm soát ngân sách.
- Agent không tự mở rộng ngân sách hay đăng ký dịch vụ trả phí.
- Không đưa dữ liệu tổ chức vào hệ thống trước khi có chính sách AI và IT phê duyệt.
- Không cấp cho sản phẩm bên ngoài quyền truy cập trực tiếp toàn bộ TomBrain.
- Secret không đi qua chat, không nằm trong STATE.md hay Git; chỉ nhập bằng script vào `.env` quyền 600.
- Đồng ý chuẩn bị Pha 0 không có nghĩa là cấp quyền mọi thay đổi trên VPS: thay đổi hệ thống, cấp thêm quyền hoặc phát sinh chi phí đều phải được anh duyệt từng bước.

## Tiến độ Pha 0 (cập nhật 2026-12-02)

- Đã xong: Bước 1 (kiểm kê), Bước 2 (sao lưu cấu hình), 1b-1 đến 1b-4 (quyền file secret, chặn Neo4j và NPM :81 từ Internet), 1b-6 Phần A (chỉ đọc). 1b-5 (sửa STATE.md, CLAUDE.md) đã duyệt, cần xác nhận đã ghi.
- Đang dừng, chưa làm: đổi mật khẩu Neo4j (1b-6 Phần B), khóa `linuxuser`, kiểm tra console Vultr và mật khẩu root, 1b-7 SSH (tắt đăng nhập root bằng mật khẩu — rủi ro lớn nhất, R38).
- Laptop đã xác nhận đăng nhập root bằng key được.
- Nhật ký chi tiết: `/opt/jarvis-hermes/CHANGELOG.md` trên VPS.

## Phạm vi hiện tại

Chỉ **Pha 0 — Technical Feasibility**: dựng môi trường thử, chạy T01–T31, dừng ở cổng Go / No-Go. Runbook ở Phụ lục A của Master v3. Pha 1 (UC1 Overnight Research, UC2 Independent Strategic Review, UC3 Knowledge Connection, brief buổi sáng) đã chốt phạm vi nhưng chờ cổng 0.

## Đang chờ kiểm chứng (To Validate, Pha 0)

Cách ly container và mạng · prompt cache qua LiteLLM · Haiku 5.5 qua LiteLLM với Hermes · trần ngân sách ba lớp · `model_map` · Independent Reasoning bằng subagent · Hermes Desktop remote trên Windows · TomBrain MCP trả đoạn gốc hay đã tổng hợp · giao việc qua GitHub Issue · cách từng công cụ đọc file ngữ cảnh. Chi tiết: tab Pha 0 Test Log.

## Hoãn lại (Deferred)

Pha 2 Executive Assistant (broker tạo nháp Gmail) · Pha 3 ba nhánh: Project Execution, AI Software Factory, Business & Marketing Intelligence · Pha 4 tích hợp dữ liệu tổ chức · Codex App-Server runtime trong Hermes.

## Ngân sách

- Mục tiêu 40 USD/tháng cho API cốt lõi; virtual key Cá nhân 15 USD, Công việc 25 USD.
- Ngưỡng: 50% thông báo · 80% cảnh báo · 35 USD tạm dừng tác vụ không thiết yếu · 40 USD tối đa.
- Ba lớp kiểm soát: LiteLLM, trần nhà cung cấp (trả trước, tắt auto-reload; Google Project Spend Cap), giới hạn theo tác vụ. Chỉ gọi là "hard cap" sau khi đã test.
- Pha 0: key Test đề xuất 10 USD, anh chốt ở Bước 7 runbook.

## Môi trường

VPS Vultr Ubuntu 24 (45.76.181.56), 6 vCPU, 15 GB RAM. Kiểm kê Bước 1 (30/11/2026): RAM khả dụng 9,4 GB, swap đã dùng 2,8 GB, disk 110/300 GB; brain_api dùng 3,9 GB và không bị giới hạn. TomBrain MCP Streamable HTTP cổng 6000, 7 tool. Stack Jarvis dùng docker-compose v1.29.2 (chạy `docker rm -f` trước `up`). Tác vụ dài dùng systemd-run. STATE.md lệch thực tế từ 28/9; bản sửa nằm ở Bước 1b-5.
