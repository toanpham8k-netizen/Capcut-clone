# CapCut MVP — Mobile Video & Photo Editor

Ứng dụng chỉnh sửa video và hình ảnh di động theo kiến trúc **Non-Destructive NLE** (phân tách `Material` và `Segment` trên Timeline), xây dựng bằng **Flutter + Native Hardware Media Engine (AndroidX Media3 + iOS AVFoundation)**.

## Đã hoàn thành trong Sprint 1

- **NLE Data Model & Undo/Redo (`lib/core/`)**:
  - `ProjectDraft`, `MediaMaterial`, `TimelineSegment`, `AudioTrackSegment`, `TextOverlaySegment`, `ColorAdjustment`, `CropRect`, `ExportConfig`.
  - Lưu nháp không phá hủy dạng JSON cục bộ (`DraftRepository`).
  - Lịch sử chỉnh sửa `EditHistoryManager` (Undo/Redo stack) và các thao tác NLE thuần (`splitAtPlayhead`, `trimSegment`, `setSegmentSpeed`, `setSegmentFilter`, `deleteSegment`, `addTextOverlay`).
- **Native Media Engine Bridge**:
  - **Android (`android/.../media/`)**: `PreviewPlayerEngine` (Media3 `ExoPlayer` render trực tiếp lên Flutter `SurfaceTexture`), `ExportTransformer` (Media3 `Transformer` xuất MP4 bằng phần cứng), `MediaProbeHelper`.
  - **iOS (`ios/Runner/Media/`)**: `MediaEnginePlugin.swift` (AVFoundation bridge sẵn sàng tích hợp khi build trên macOS/Xcode).
- **UI 4 vùng kiểu CapCut (`lib/features/`)**:
  - `HomeScreen`: Tạo dự án mới (chọn nhiều Video/Ảnh) hoặc mở Bản nháp mẫu Demo + danh sách dự án gần đây.
  - `EditorScreen`: Top Bar (chọn tỉ lệ + Export Modal), Preview Viewport, Playback Bar (Play/Pause/Undo/Redo), Multi-track Timeline (con trỏ cố định ở giữa + zoom), và Contextual Bottom Toolbar.
- **CI/CD Tự động build APK**: `.github/workflows/build-android.yml` tự động chạy `flutter analyze`, `flutter test`, và build `app-debug.apk` mỗi khi push lên GitHub.

## Cách lấy file APK tự động qua GitHub Actions

1. Tạo một repository mới trên GitHub và push thư mục `CapCutMVP` lên nhánh `main`.
2. Vào tab **Actions** → chạy workflow **Build Android APK (Flutter + Media3)**.
3. Tải file `capcut-mvp-debug-apk` ở mục **Artifacts** về cài trực tiếp lên điện thoại Android.
