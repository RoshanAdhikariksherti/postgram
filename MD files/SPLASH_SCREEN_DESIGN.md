# Postgram Splash Screen Design Specification

## Overview
This document specifies the production-grade splash screen design for Postgram social networking application, following the official brand identity and design language.

---

## Design Requirements

### Official Brand Identity (NEVER CHANGE)
- **Brand Name**: Postgram
- **Tagline**: Connect • Share • Belong
- **Color Palette**:
  - Primary Violet: `#6425ED`
  - Secondary Violet: `#713BEE`
  - Accent Purple: `#8E54FF`
  - Deep Dark: `#151426`
  - Light Background: `#F5F3FC`
  - White Surface: `#FFFFFF`

---

## Splash Screen Design

### Light Theme Specifications

| Element | Property | Value |
|---------|----------|-------|
| Background | Color | `#F5F3FC` (Light Background) |
| Main Circle | Color | `#6425ED` at 5% opacity |
| Logo | Gradient | `#6425ED` → `#8E54FF` |
| App Name | Color | `#6425ED` (Primary Violet) |
| Tagline | Color | `#17161D` at 50% opacity |
| Loading Spinner | Color | `#6425ED` (Primary Violet) |

### Dark Theme Specifications

| Element | Property | Value |
|---------|----------|-------|
| Background | Color | `#151426` (Deep Dark) |
| Main Circle | Color | `#6425ED` at 8% opacity |
| Logo | Gradient | `#6425ED` → `#8E54FF` |
| App Name | Color | `#FFFFFF` (White) |
| Tagline | Color | `#FFFFFF` at 60% opacity |
| Loading Spinner | Color | `#8E54FF` (Accent Purple) |

---

## Layout Specifications

### Screen Dimensions
- **Aspect Ratio**: 9:19.5 (Standard modern smartphone)
- **Target Resolution**: 1440 × 3120 pixels
- **Safe Areas**: Respect iOS and Android safe areas

### Element Spacing

```
┌─────────────────────────────────┐
│                                 │ ← Top Safe Area
│         ╭─────────────╮         │
│         │             │         │
│         │   LOGO      │         │ ← Spacer (flex: 2)
│         │  CIRCLE     │         │
│         │             │         │
│         ╰─────────────╯         │
│                                 │
│        "Postgram"               │ ← 24px gap
│                                 │
│   "Connect • Share • Belong"    │ ← 8px gap
│                                 │
│        ╭───────╮                │
│        │ O O O │                │ ← Spacer (flex: 3)
│        ╰───────╯                │ ← Loading Spinner
│                                 │
│                                 │ ← 40px bottom gap
└─────────────────────────────────┘
```

### Sizing (Relative to Screen Width)
- **Logo Circle**: 45% of screen width
- **Logo Icon**: 35% of screen width
- **App Name Font Size**: 11% of screen width
- **Tagline Font Size**: 4.5% of screen width

---

## Visual Elements

### 1. Logo Icon (Bird Silhouette)
- **Design**: Modern, elegant bird in flight
- **Style**: Single-path silhouette with gradient fill
- **Gradient**: Linear from top-left to bottom-right
- **Colors**: `#6425ED` → `#8E54FF`
- **Effects**: Subtle white highlights at 25-30% opacity

### 2. Background Circle
- **Shape**: Perfect circle
- **Size**: Contains the logo with padding
- **Color**: Brand violet at 5-8% opacity
- **Purpose**: Provides visual focus and branding context

### 3. App Name
- **Text**: "Postgram"
- **Font**: DMSans (or Inter/SF Pro equivalent)
- **Weight**: 700 (Bold)
- **Color**: Primary Violet (#6425ED) in light theme, White in dark theme
- **Letter Spacing**: -0.2 (slightly condensed for premium look)
- **Height**: 1.3 line height

### 4. Tagline
- **Text**: "Connect • Share • Belong"
- **Font**: DMSans
- **Weight**: 400 (Regular)
- **Color**: Muted text (50-60% opacity)
- **Letter Spacing**: 0.5 (slightly expanded for readability)
- **Height**: 1.4 line height
- **Separators**: Middle dot (•) with spaces

### 5. Loading Indicator
- **Type**: Circular progress indicator
- **Size**: 32 × 32 pixels
- **Stroke Width**: 3 pixels
- **Color**: Primary Violet (#6425ED) in light theme, Accent Purple (#8E54FF) in dark theme
- **Background**: Semi-transparent (10% opacity) of primary color
- **Animation**: Standard circular rotation

---

## Implementation Files

### Flutter Files Created

1. **`lib/ui/splash/splash_screen.dart`**
   - Main splash screen widget
   - Custom painter for logo
   - Responsive layout
   - Theme-aware colors

2. **`lib/core/theme/app_colors.dart`**
   - Official brand colors
   - Semantic colors
   - Gradient definitions

3. **`lib/core/theme/app_text_styles.dart`**
   - Typography system
   - All text styles used in the app

4. **`assets/images/postgram_logo.svg`**
   - SVG version of the logo
   - Can be used as asset or for web

5. **`assets/images/postgram_logo_v2.svg`**
   - Enhanced SVG with better gradients
   - Production-ready

### Pubspec Updates
- Added assets declaration for logo SVGs
- Added fonts declaration for DMSans and BricolageGrotesque

---

## Usage

### Basic Implementation

```dart
import 'package:postgram/ui/splash/splash_screen.dart';

// In your app's main.dart or router
SplashScreen(),
```

### With Navigation

```dart
// After splash screen loads, navigate to home
Future.delayed(const Duration(seconds: 3), () {
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (context) => const HomeScreen()),
  );
});
```

---

## Visual Quality Checklist

- [ ] Logo uses exact brand gradient (#6425ED → #8E54FF)
- [ ] Background uses light lavender (#F5F3FC) in light theme
- [ ] Background uses deep dark (#151426) in dark theme
- [ ] App name uses Primary Violet (#6425ED) in light theme
- [ ] App name uses White (#FFFFFF) in dark theme
- [ ] Tagline uses proper opacity (50-60%)
- [ ] Loading spinner uses brand colors
- [ ] All text uses DMSans or equivalent modern sans-serif
- [ ] Proper spacing between elements
- [ ] Respects safe areas on all devices
- [ ] Responsive to different screen sizes
- [ ] No pixelation or blurriness
- [ ] Smooth animations

---

## Test Images

For testing purposes, you can use the SVG files directly or convert them to PNG at various resolutions:
- `1440x3120` - High resolution (recommended)
- `1080x2340` - Standard resolution
- `720x1560` - Lower resolution for testing

---

## Notes

1. **Logo Design**: The bird silhouette should be elegant and modern, with clean curves and no excessive details.

2. **Color Consistency**: Always use the exact hex codes. Do not approximate or use similar colors.

3. **Dark Theme**: Ensure sufficient contrast between text and background. White text on #151426 has excellent contrast.

4. **Performance**: The splash screen should load quickly. Avoid heavy animations or complex computations.

5. **Accessibility**: Ensure the loading indicator is visible to all users. The spinner should have sufficient contrast.

---

## Version History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | Initial | Created splash screen design specification |

---

**Document Status**: Production-Ready ✅
