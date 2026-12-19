---
id: touch-target-size
answers:
  - minimum tap target size
  - minimum touch target size
  - minimum hit area for a button
  - how big should a tappable control be
contexts: [ios-app, android-app, cross-platform-mobile-app, mobile-web]
sources: [apple-hig-a11y, android-a11y, android-compose-a11y, material-3, wcag-2.2, wcag-3.0]
verified: 2026-12-07
---

# Touch target size

The touch target is the area that responds to a tap. It isn't the size of the visible control. A 24 pt icon can sit inside a 44 pt target.

## Recommendation by context

| Context | Recommend | Source | Kind of rule |
|---|---|---|---|
| iOS or iPadOS app | **44 × 44 pt** | `apple-hig-a11y` | Platform guidance ("Strive to meet") |
| Android app | **48 × 48 dp** | `android-a11y`, `android-compose-a11y` | Platform guidance ("we recommend"). Both defer to `material-3`, which is not verified |
| Cross-platform mobile app, or a mobile app where the platform isn't named | **48 × 48** (dp on Android, pt on iOS) | `android-a11y`, `android-compose-a11y` | Default rule D1 |
| Mobile web | **44 × 44 CSS px** to meet AAA, and **24 × 24 CSS px** at the very least to meet AA | `wcag-2.2` | Conformance criterion |

## Default rule

**D1. The platform isn't named.** Use the largest of the platform floors, so the one value passes on every platform. That's 48 from Android, and 48 pt also clears Apple's 44 pt. State that D1 fired, and give the platform values in case the person knows their platform.

## Claims

Each claim quotes the source word for word. Date is the claim's own date when the source dates that part, else `undated` with what the page itself carries.

| # | Source | Where | Value | Date | Quote |
|---|---|---|---|---|---|
| 1 | `apple-hig-a11y` | Mobility: "Offer sufficiently sized controls", table | iOS, iPadOS: default 44x44 pt, minimum 28x28 pt | undated (the page's latest change log entry, 2025-06-09, is about other topics) | Table columns "Platform \| Default control size \| Minimum control size": "iOS, iPadOS \| 44x44 pt \| 28x28 pt" |
| 2 | `apple-hig-a11y` | same section | strength of the rule | undated | "Strive to meet the recommended minimum control size for each platform to ensure controls and menus are comfortable for all when tapping and clicking." |
| 3 | `apple-hig-a11y` | same section | spacing | undated | "In general, it works well to add about 12 points of padding around elements that include a bezel. For elements without a bezel, about 24 points of padding works well around the element's visible edges." |
| 4 | `android-a11y` | "Use large, simple controls" | 48 × 48 dp | undated | "each interactive UI element have a focusable area, or touch target size, of at least 48dpx48dp. Larger is even better." |
| 5 | `android-compose-a11y` | "Minimum touch target sizes" | 48 dp | undated | "make sure to set the minimum size to 48dp to correctly follow the Material Design accessibility guidelines" |
| 6 | `wcag-2.2` | SC 2.5.8 Target Size (Minimum), Level AA | 24 × 24 CSS px | edition 2024-12-12 | "at least 24 by 24 CSS pixels", with exceptions for spacing, equivalent, inline, user agent control and essential |
| 7 | `wcag-2.2` | SC 2.5.5 Target Size (Enhanced), Level AAA | 44 × 44 CSS px | edition 2024-12-12 | "at least 44 by 44 CSS pixels", with exceptions for equivalent, inline, user agent control and essential |

## Disagreements

| Source | Says | Why it differs from the recommendation |
|---|---|---|
| `apple-hig-a11y` | 44 × 44 pt default, **28 × 28 pt minimum** on iOS | Apple's "minimum" is a hard floor for tight layouts. Its "default" is the size it actually recommends. Under D1, 44 pt is 4 short of 48. |
| `android-a11y` | 48 × 48 dp | This is the recommendation. It is the largest platform floor. |
| `wcag-2.2` SC 2.5.8 (AA) | 24 × 24 CSS px | This is a conformance floor for web content, not a comfort target. The spacing exception lets a smaller target pass when nothing else is close by. It's the number most often quoted as "the WCAG minimum". |
| `wcag-2.2` SC 2.5.5 (AAA) | 44 × 44 CSS px | This is the enhanced level. It matches Apple's default. |
| `wcag-3.0` | Not read | It's a Working Draft and not normative. Don't cite it for a value. |

## Terms that trip people up

- **Minimum.** Each source means something different by it. Apple's minimum (28 pt) is lower than its default (44 pt). WCAG's AA minimum (24 px) is a pass/fail line. Android's figure (48 dp) is the recommended floor. Before answering "the minimum", say which one you mean.
- **Units.** pt (iOS), dp (Android) and CSS px are all density-independent units of about the same size, but they aren't the same unit. Don't convert between them. Quote each source in its own unit.
- **Target vs visible size.** All of the values above are hit areas. The visible control can be smaller as long as the padding brings the target up to size.

## Gaps

- `material-3` is not verified. The 48 dp figure is cited from Android Developers, which itself defers to "the Material Design accessibility guidelines".
- `wcag-3.0` content on target size has not been read.
