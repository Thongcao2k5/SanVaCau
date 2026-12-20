# SAC (Sân & Cầu) — Ghi chú triển khai & kiểm thử

## 1. Hạ tầng Cloud hiện tại

- **Ứng dụng**: `SAC` (`com.sanvacau.san_va_cau_app`)
- **Backend API (Fly.io)**: `https://sanvacau.fly.dev/api`
- **Health Check**: `https://sanvacau.fly.dev/api/health`
- **Database (TiDB Cloud)**: `sanvacau` — đã cấu hình mặc định trong `backend/src/config/env.ts`, `backend/prisma.config.ts`, `backend/src/lib/prisma.ts`, `backend/src/lib/auth.ts`.
- **Lưu trữ hình ảnh (TiDB Media)**: ảnh tải lên/chi nhánh/tin tức được nén WebP bằng `sharp` (`backend/src/services/image-optimizer.service.ts`), lưu nhị phân trong bảng `media_file` và phục vụ qua `/uploads/images/...`.
- **Địa chính Việt Nam 2 cấp**: tích hợp `https://production.cas.so/address-kit/latest` (`Tỉnh / Thành phố` → `Phường / Xã`) cho màn hình **Thêm/Sửa địa chỉ** và **Thanh toán**, có cache cục bộ (`LocalStageCache`).

## 2. Tài khoản demo

| Vai trò | Email | Mật khẩu |
| --- | --- | --- |
| Khách hàng (`CUSTOMER`) | `customer-3@example.com` | `Customer123456` |
| Quản trị (`ADMIN`) | `admin-1@example.com` | `Admin123456` |

## 3. Lệnh build & chạy thường dùng

### Xuất APK cài đặt cho Android (trỏ thẳng Backend Cloud)

```powershell
cd frontend/san_va_cau_app
flutter build apk --release
```

- File đầu ra: `frontend/san_va_cau_app/build/app/outputs/flutter-apk/app-release.apk`
- Nếu cần tách nhẹ theo từng kiến trúc CPU (ví dụ `arm64-v8a`):

```powershell
flutter build apk --release --split-per-abi
```

### Chạy Frontend (Flutter)

```powershell
cd frontend/san_va_cau_app
flutter run
```

- Mặc định app gọi `https://sanvacau.fly.dev/api` (`ApiConfig.cloudBaseUrl` trong `lib/core/constants/api_config.dart`).
- Khi cần trỏ về Backend local:

```powershell
flutter run --dart-define=USE_LOCAL_BACKEND=true
# Hoặc chỉ định URL tùy chọn:
flutter run --dart-define=API_BASE_URL=http://<IP_MAY_TINH>:3000/api
```

### Chạy & kiểm tra Backend (local / Fly.io)

```powershell
cd backend
npm run dev        # Chạy local cổng 3000
npm run typecheck  # Kiểm tra TypeScript
npm run build      # prisma generate && tsc
```

- Deploy trên **Fly.io** dùng `backend/fly.toml` (`app = "sanvacau"`, `primary_region = "sin"`, `internal_port = 3000`) và `backend/Dockerfile` (`Working directory`: `backend`).

### Kiểm tra chất lượng Frontend

```powershell
cd frontend/san_va_cau_app
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub
```
