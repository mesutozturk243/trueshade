# Changelog

All notable changes to TrueShade will be documented in this file.

## [1.0.0] - 2025-01-08

### 🎉 Initial Release

#### Core Features
- ✨ LAB color analysis system
- 📸 15+ photo editing features (brightness, contrast, saturation, hue, temperature, tint, exposure, shadows, highlights, sharpness, noise reduction, vignette, curves, filters)
- 📄 Multi-language PDF reporting (Turkish, English, German)
- 📦 Inventory management (barcode scanning, supplier tracking, cost management)
- 👤 Patient and session management
- 🔬 Cross-polarize photography support (for users with polarizing filters)
- 🎯 Gray card calibration (for professional color accuracy)
- 🖼️ Batch photo processing
- 📊 RGB and LAB histograms
- 🏷️ EXIF metadata reading
- 💧 Watermark support
- 🎨 Color picker tool
- ↩️ Undo/Redo (10-step history)
- 💾 Custom preset saving

#### Technical Details
- 📱 Mobile-first architecture (Android/iOS)
- 🧹 Removed non-essential features (signature, email, cloud backup, AI recommendations, QR sharing, photo comparison)
- ⚡ Optimized for mobile performance
- 🎨 Clean, minimal UI
- 📦 233 features implemented across 10 development packages
- 🧪 Test coverage for core functionality

#### Dependencies
- Flutter 3.x
- Dart 3.x
- Core packages: image, pdf, barcode_widget, mobile_scanner, exif, printing
- Removed dependencies: signature, mailer, qr_flutter, qr_code_scanner, desktop_drop

### Architecture Decisions

- **Mobile-Only Focus**: Removed web dependencies for cleaner mobile builds
- **Feature Pruning**: Eliminated blockchain, advanced encryption, and other non-essential features
- **Simplicity**: Focused on core dental workflow (photo → analysis → PDF report)
