# Postgram Design System

## Version 1.0.0
**Last Updated:** 2026-11-24
**Status:** Production-Ready

---

## 🎯 Design Philosophy

### Core Principles
1. **Premium** — Feels high-quality and professional
2. **Minimal** — Clean, uncluttered, purposeful
3. **Elegant** — Refined visual language
4. **Modern** — Current design trends (2026)
5. **Intuitive** — Easy to understand and use
6. **Consistent** — Unified across all platforms
7. **Accessible** — Inclusive for all users
8. **Responsive** — Works on all screen sizes

### Design Inspirations
- **Twitter/X** — Clean timelines, real-time updates
- **Instagram** — Visual storytelling, media-first
- **Telegram** — Fast messaging, power-user features
- **Discord** — Community organization, roles
- **Material You** — Dynamic theming, modern aesthetics

---

## 🎨 Color System

### Primary Palette
| Name | Hex | Usage |
|------|-----|-------|
| Primary 500 | `#6366F1` | Primary actions, accents |
| Primary 600 | `#4F46E5` | Hover states |
| Primary 700 | `#4338CA` | Active states |
| Primary 400 | `#818CF8` | Subtle accents |
| Primary 300 | `#A5B4FC` | Background highlights |

### Semantic Colors
| Name | Light Mode | Dark Mode | Usage |
|------|-------------|-----------|-------|
| Success | `#10B981` | `#34D399` | Confirmations, positive states |
| Warning | `#F59E0B` | `#FBBF24` | Alerts, attention |
| Error | `#EF4444` | `#F87171` | Errors, destructive actions |
| Info | `#6366F1` | `#818CF8` | Information, neutral |

### Neutral Palette
| Name | Light Mode | Dark Mode | Usage |
|------|-------------|-----------|-------|
| Background Primary | `#FFFFFF` | `#0F172A` | Page backgrounds |
| Background Secondary | `#F8FAFC` | `#1E293B` | Card backgrounds |
| Background Tertiary | `#F1F5F9` | `#334155` | Elevated surfaces |
| Surface | `#FFFFFF` | `#1E293B` | Cards, dialogs |
| Surface Variant | `#F8FAFC` | `#334155` | Secondary surfaces |
| Border | `#E2E8F0` | `#475569` | Dividers, outlines |
| Border Strong | `#CBD5E1` | `#64748B` | Strong dividers |

### Text Colors
| Name | Light Mode | Dark Mode | Usage |
|------|-------------|-----------|-------|
| Text Primary | `#1E293B` | `#F8FAFC` | Main text |
| Text Secondary | `#64748B` | `#94A3B8` | Secondary text |
| Text Tertiary | `#94A3B8` | `#64748B` | Placeholders, subtle |
| Text On Primary | `#FFFFFF` | `#FFFFFF` | Text on primary buttons |

---

## 🔤 Typography System

### Font Families
- **Primary:** `Inter` (Google Fonts)
- **Fallback:** `SF Pro` (iOS), `Roboto` (Android), system defaults
- **Monospace:** `JetBrains Mono` (for code snippets)

### Font Weights
| Weight | Value | Usage |
|--------|-------|-------|
| Thin | 100 | Decorative only |
| Extra Light | 200 | Rare accents |
| Light | 300 | Body text (secondary) |
| Regular | 400 | Body text, default |
| Medium | 500 | Subtitles, emphasis |
| Semi Bold | 600 | Headings, buttons |
| Bold | 700 | Important text, labels |
| Extra Bold | 800 | Headlines, titles |
| Black | 900 | Display text |

### Text Styles

#### Display
| Style | Size | Weight | Line Height | Letter Spacing |
|-------|------|--------|-------------|----------------|
| Display XL | 96px | 800 | 1.1 | -0.02em |
| Display LG | 60px | 800 | 1.1 | -0.02em |
| Display MD | 48px | 700 | 1.1 | -0.01em |
| Display SM | 36px | 700 | 1.2 | 0 |

#### Headings
| Style | Size | Weight | Line Height | Letter Spacing |
|-------|------|--------|-------------|----------------|
| Heading XL | 32px | 700 | 1.25 | 0 |
| Heading LG | 28px | 700 | 1.3 | 0 |
| Heading MD | 24px | 600 | 1.3 | 0 |
| Heading SM | 20px | 600 | 1.3 | 0 |
| Heading XS | 18px | 600 | 1.3 | 0 |

#### Body
| Style | Size | Weight | Line Height | Letter Spacing |
|-------|------|--------|-------------|----------------|
| Body XL | 18px | 400 | 1.5 | 0 |
| Body LG | 16px | 400 | 1.5 | 0 |
| Body MD | 14px | 400 | 1.5 | 0 |
| Body SM | 13px | 400 | 1.4 | 0 |
| Body XS | 12px | 400 | 1.4 | 0 |

#### Labels
| Style | Size | Weight | Line Height | Letter Spacing |
|-------|------|--------|-------------|----------------|
| Label LG | 16px | 500 | 1.4 | 0.005em |
| Label MD | 14px | 500 | 1.4 | 0.005em |
| Label SM | 12px | 500 | 1.4 | 0.01em |

---

## 📏 Spacing System

### Spacing Scale (8px base grid)
| Name | Value | Usage |
|------|-------|-------|
| space_0 | 0px | No spacing |
| space_0.5 | 2px | Micro spacing |
| space_1 | 4px | Tight spacing |
| space_1.5 | 6px | Small spacing |
| space_2 | 8px | Compact spacing |
| space_2.5 | 10px | Small-medium spacing |
| space_3 | 12px | Default spacing |
| space_3.5 | 14px | Medium-small spacing |
| space_4 | 16px | Standard spacing |
| space_5 | 20px | Medium spacing |
| space_6 | 24px | Comfortable spacing |
| space_7 | 28px | Large spacing |
| space_8 | 32px | Extra large spacing |
| space_9 | 36px | XL spacing |
| space_10 | 40px | XXL spacing |
| space_11 | 44px | Section spacing |
| space_12 | 48px | Large section spacing |
| space_14 | 56px | Extra large section |
| space_16 | 64px | Page margins |
| space_20 | 80px | Large margins |
| space_24 | 96px | Extra large margins |
| space_28 | 112px | Hero spacing |
| space_32 | 128px | Maximum spacing |

### Responsive Breakpoints
| Name | Min Width | Usage |
|------|-----------|-------|
| xs | 0px | Mobile (small) |
| sm | 640px | Mobile (large) / Tablet (portrait) |
| md | 768px | Tablet (landscape) |
| lg | 1024px | Desktop (small) / Tablet (large) |
| xl | 1280px | Desktop (medium) |
| 2xl | 1536px | Desktop (large) |

### Content Widths
| Name | Max Width | Usage |
|------|-----------|-------|
| content_xs | 420px | Mobile forms, narrow panels |
| content_sm | 640px | Small modals, narrow content |
| content_md | 800px | Standard content, cards |
| content_lg | 1024px | Wide content, feeds |
| content_xl | 1280px | Desktop feeds, main content |
| content_2xl | 1440px | Maximum content width |

---

## 🧩 Component System

### Button Styles
| Style | Primary | Secondary | Tertiary | Ghost |
|-------|---------|-----------|----------|-------|
| Size SM | 36px height | 32px height | 32px height | 32px height |
| Size MD | 44px height | 40px height | 40px height | 40px height |
| Size LG | 52px height | 48px height | 48px height | 48px height |
| Padding | 16-24px | 12-20px | 12-20px | 12-16px |
| Border Radius | 12px | 10px | 10px | 8px |

### Button Variants
- **Primary**: Filled with primary color, white text
- **Primary Outline**: Border with primary color, primary text
- **Primary Ghost**: Transparent, primary text
- **Secondary**: Filled with surface variant, primary text
- **Tonal**: Filled with secondary container, on-surface text
- **Elevated**: Surface color with shadow, on-surface text
- **Text**: Transparent, primary text
- **Icon**: Icon-only buttons

### Card Styles
| Type | Elevation | Border Radius | Padding |
|------|-----------|---------------|---------|
| Card SM | Level 1 | 12px | 12px |
| Card MD | Level 2 | 16px | 16px |
| Card LG | Level 3 | 20px | 24px |
| Card Elevated | Level 4 | 16px | 16px |
| Card Flat | Level 0 | 12px | 12px |

### Input Styles
| State | Border Color | Background | Text |
|-------|--------------|-------------|------|
| Default | Border | Surface | Primary |
| Focused | Primary | Surface | Primary |
| Error | Error | Error Container | Error |
| Disabled | Border Variant | Surface Variant | Secondary |

---

## 🌓 Theme System

### Theme Variants
1. **Light Theme** — Bright, clean, professional
2. **Dark Theme** — Deep, comfortable, low-light
3. **OLED Theme** — True black, high contrast
4. **System Theme** — Follows device preference

### Theme Structure
```dart
PostgramTheme(
  colors: PostgramColors(
    primary: Color(0xFF6366F1),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFE0E7FF),
    onPrimaryContainer: Color(0xFF27277A),
    // ... all color tokens
  ),
  typography: PostgramTypography(
    displayLarge: TextStyle(...),
    bodyLarge: TextStyle(...),
    // ... all text styles
  ),
  spacing: PostgramSpacing(),
  components: PostgramComponents(
    button: ButtonTheme(...),
    card: CardTheme(...),
    input: InputTheme(...),
  ),
)
```

---

## 📱 Platform-Specific Guidelines

### Android (Material 3)
- Use Material 3 components
- Bottom navigation for primary navigation
- Back button in app bar
- Ripple effects for touch feedback

### iOS (Cupertino)
- Use Cupertino components where appropriate
- Tab bar for primary navigation
- Back button on left (no label)
- Smooth transitions

### Web
- Responsive sidebar navigation
- Main content area with contextual panels
- Keyboard navigation support
- Hover states for interactive elements
- Mouse-friendly interactions

### Tablet
- Navigation rail for side navigation
- Multi-column layouts
- Optimized content widths
- Split-screen views where appropriate

---

## ♿ Accessibility

### Color Contrast
- Minimum 4.5:1 for normal text
- Minimum 3:1 for large text
- Minimum 3:1 for UI components
- Test with WCAG 2.1 AA standards

### Typography Accessibility
- Minimum font size: 12px (16px recommended)
- Sufficient line height (1.4+)
- Clear font weights for hierarchy
- Avoid all-caps for body text

### Interaction Accessibility
- Touch targets: Minimum 44x44px
- Focus indicators for keyboard navigation
- Reduced motion support
- Screen reader support
- ARIA labels for complex widgets

---

## 🎯 Implementation Checklist

- [ ] Create `lib/core/design_system/` directory
- [ ] Implement color system in Dart constants
- [ ] Implement typography system in Dart
- [ ] Implement spacing system in Dart
- [ ] Create theme data classes
- [ ] Create light theme implementation
- [ ] Create dark theme implementation
- [ ] Create OLED theme implementation
- [ ] Create responsive breakpoint utilities
- [ ] Create reusable component themes
- [ ] Document design tokens
- [ ] Create Figma/design file (if available)

---

## 📚 References

1. **Material Design 3** - https://m3.material.io/
2. **Apple Human Interface Guidelines** - https://developer.apple.com/design/human-interface-guidelines/
3. **UI/UX Pro Max Skill** - Local: `/github/ui_flutter/ui-ux-pro-max-skill/`
4. **Fwitter** - Twitter Clone Reference
5. **Fedi** - Fediverse App Reference
6. **Fluttergram** - Instagram Clone Reference
7. **SocialMediaApp/SocialMedia-App** - Social Media References
8. **Flutter Shadcn UI** - Component Library Reference

---

**Next Steps:**
1. Implement design tokens in Dart
2. Create theme system
3. Update all components to use design system
4. Apply to all screens
