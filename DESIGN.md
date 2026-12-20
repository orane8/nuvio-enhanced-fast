---
version: alpha
name: Onyx
description: Authoritative design system for Onyx (Netflix iOS-style streaming app on Compose Multiplatform / iOS).
colors:
  accent: "#E50914"
  accentDark: "#B20710"
  accentHighlight: "#FF3B45"
  obsidian: "#000000"
  obsidianDock: "#121212"
  charcoal: "#141414"
  surface: "#1F1F1F"
  buttonDark: "#262626"
  silver: "#C8C8CE"
  textPrimary: "#FFFFFF"
  textSecondary: "#C9C9CF"
  textSecondaryBright: "#D6D6DB"
  textCredits: "#B4B4BB"
  hairline: "rgba(255,255,255,0.12)"
  ambientFallback: "#3A1418"
typography:
  display:
    fontSize: 24px
    fontWeight: 700
    letterSpacing: -0.4px
  sectionHeader:
    fontSize: 18px
    fontWeight: 700
    letterSpacing: -0.3px
  detailSectionHeader:
    fontSize: 20px
    fontWeight: 600
    letterSpacing: -0.3px
  body:
    fontSize: 14px
    fontWeight: 400
  metadata:
    fontSize: 13.5px
    fontWeight: 500
  credits:
    fontSize: 12px
    fontWeight: 400
rounded:
  poster: 6px
  actionButton: 6px
  heroCard: 12px
  pill: 999px
motion:
  pressScale: 0.965
  pressSpring: "spring(dampingRatio = 0.72, stiffness = StiffnessMediumLow)"
  panelSpring: "spring(dampingRatio = NoBouncy, stiffness = 420)"
---

# Onyx Design System

Onyx is a dark, cinematic streaming app that follows the **Netflix iOS layout exactly**. This document is the source of truth for Onyx's visual identity, type, depth, and motion. Polish may change contrast, edges, fades, and feel; it must never change layout, ordering, or the preserved features listed under [Layout invariants](#7-layout-invariants-non-negotiable).

Code tokens live in `composeApp/src/commonMain/kotlin/com/nuvio/app/core/ui/NetflixTokens.kt`; motion helpers live in `core/ui/OnyxMotion.kt`.

## 1. Visual Identity & Brand Palette

Onyx sits on **obsidian black**, lets artwork carry the color, and uses **Netflix Red** as the single functional accent, with **brushed silver** for neutral highlights (Top 10 outlines, glass edges).

| Token | Value | Role |
|---|---|---|
| `accent` | `#E50914` | Netflix Red: progress bars, TOP 10 badge, active accents, monogram |
| `accentDark` | `#B20710` | Red ribbon fold / pressed depth |
| `accentHighlight` | `#FF3B45` | Small highlight on the monogram ring |
| `obsidian` | `#000000` | App background, hero/details scrim end color |
| `obsidianDock` | `#121212` @ 95% | Docked bottom tab bar |
| `charcoal` / `surface` | `#141414` / `#1F1F1F` | Cards and raised surfaces |
| `buttonDark` | `#262626` | Download button, My List button (`#262626` @ 85%) |
| `silver` | `#C8C8CE` | Brushed-silver neutral accent |
| `ambientFallback` | `#3A1418` | Crimson-obsidian ambient tint when no artwork palette is available |

**App icon:** the **Netflix-red Coiled Dragon** (metallic Netflix-red `#E50914` dragon coiled into a circular crest, brushed silver detailing, on matte black). Do not replace it.

## 2. Typography

Font family: JetBrains Sans (the app font), falling back to the platform font.

| Style | Size | Weight | Tracking | Usage |
|---|---|---|---|---|
| Display | 24sp | Bold | `-0.4sp` (`NetflixTokens.DisplayTracking`) | "Onyx" header title |
| Section header | 18sp | Bold | `-0.3sp` (`NetflixTokens.HeaderTracking`) | Home row titles (Top 10, Continue Watching, catalogs) |
| Detail section header | 20sp (22sp ≥720dp) | SemiBold | `-0.3sp` | "More Like This", "Trailers & More", etc. |
| Metadata | 13–13.5sp | Medium | default | Details metadata line, hero genre line |
| Credits | 12sp | Regular | default | "Cast:" / "Director:" lines |
| Action label | 11–12sp | Medium | default | Details icon-row labels, player control labels |

**Optical tracking:** large, bold headers get slightly negative tracking so they read tighter and sharper. Never apply negative tracking to small labels or to the Top 10 rank numerals (their spacing is tuned separately).

**Secondary text tokens (high contrast on obsidian):**

| Token | Value | Usage |
|---|---|---|
| `textPrimary` | `#FFFFFF` | Titles, primary labels |
| `textSecondary` | `#C9C9CF` (was `#B3B3B3`) | Icon-row labels, unselected category list, secondary labels |
| `textSecondaryBright` | `#D6D6DB` | Details metadata line (year · rating · runtime), hero genre line |
| `textCredits` | `#B4B4BB` (was `#8C8C8C`) | Cast / Director lines |

Rule: secondary text must read effortlessly on black without becoming harsh. Do not go dimmer than `#B4B4BB` for informational text.

## 3. Scrims & Ambient Bleed

**Eased multi-stop scrims.** Replace harsh 2-stop linear fades with smoothstep-shaped multi-stop `Brush.verticalGradient(colorStops = …)` ramps so no visible band appears where artwork meets black.

- **Home hero card:** eased ramp from transparent (≈48–62% down the card) to solid black at the bottom, behind the title logo, genre line and Play / My List.
- **Details hero:** eased 10-stop ramp from transparent to black over the bottom 320dp (phone) / 360dp (tablet).
- **Player:** top scrim fades from dark to transparent downward; bottom scrim fades from transparent to dark downward (`onyxEasedScrimStops(edge, fromTop)` in `PlayerControls.kt`). Existing alpha strengths per layout/glass mode are preserved.
- **Pinned Home top bar:** the 18dp fade under the black pinned bar is eased (black → 72% → 32% → 8% → transparent).

**Ambient hero-tint bleed (Home).** The active hero artwork's dominant color (`rememberArtworkDominantColor`) tints the background behind the header, hero card and top rows, easing into obsidian over ~980dp with an 8-stop smoothstep fade (55% → 48% → 37% → 26% → 16% → 9% → 3.5% → 0%). If no palette color is available, use the crimson-obsidian fallback `#3A1418`. Keep it subtle: it should read as atmosphere, never as a colored panel.

## 4. Glass Surfaces & Hairlines

Dark artwork and translucent glass need a defined edge against obsidian black.

| Surface | Hairline |
|---|---|
| Posters (Home rows, Top 10, grids, More Like This) | `fallbackBorderAlpha = 0.12f` on `nuvioCardDepth` (used when the optional card-depth effect is off) |
| Continue Watching cards | `fallbackBorderAlpha = 0.12f` |
| Episode cards | `fallbackBorderAlpha = 0.12f` (existing) |
| Home hero card | 1dp `SubtleBorder` (white @ 14%, existing) |
| Filter pills (Shows / Movies / Categories) | unselected: `HairlineWidth` 0.75dp with existing pill border color; selected: unchanged white |
| Home My List button, Details Download button | 0.75dp (`HairlineWidth`) white @ 12% (`Hairline`) |
| Docked bottom tab bar (iOS) | 0.5pt top hairline, white @ 12% |

Hairline range: **0.5–1dp**, white at **8–14%** alpha. Hairlines are drawn inside the shape (`border`), so they never change layout size.

## 5. Motion

**Tactile press.** `Modifier.onyxPressScale(targetScale = 0.965f)` scales an element to **0.965** the moment a finger lands and springs back on release: `spring(dampingRatio = 0.72f, stiffness = Spring.StiffnessMediumLow)`. It observes presses in the Initial pointer pass without consuming them, so click, long-press, poster lift/zoom and scrolling behave exactly as before. No ripple flash.

Applied to: poster cards, Continue Watching cards, poster grids, Home hero Play / My List, Details Play / Download, and the Shows / Movies / Categories filter pills (clear button at 0.94).

**Interruptible sheets & panels (player).**
- **Speed:** popup scales/fades in from its button with `spring(dampingRatio = 0.78, stiffness = MediumLow)` and exits with a no-bounce spring; it stays composed through the exit and reverses smoothly if reopened mid-animation.
- **Episodes** and **Sources:** side panels slide in/out with `spring<IntOffset>(dampingRatio = NoBouncy, stiffness = 420)`, scrim fades with the matching float spring.
- **Audio & Subtitles:** overlay fades with the panel spring and rises gently (1/14 of its height) on the same spring.

Springs are interruptible: a new target mid-flight continues from the current value and velocity. No bounce unless a gesture flicks.

## 6. Components (quick reference)

- **Home top bar:** red "O" monogram + "Onyx", Downloads and Search icons; pills **Shows**, **Movies**, **Categories**.
- **Home hero card:** framed card with hairline, eased bottom scrim, centered logo, genre line, 50/50 **Play** (white) + **My List** (dark glass with hairline).
- **Top 10:** condensed outlined rank numbers behind overlapping posters (mobile Netflix iOS style).
- **Details:** taller hero, single metadata row, **Play** then dark-gray **Download** stacked full width, synopsis, Cast/Director lines, icon row (My List, Trailer, Sources, Share), More Like This / Trailers & More.
- **Player:** center transport controls, timeline, and the 4 bottom control groups **Speed**, **Episodes**, **Audio & Subtitles**, **Sources**.

## 7. Layout Invariants (non-negotiable)

- The **Netflix iOS layout** stays exactly as is: positions, sizes, order and spacing of Home, Details and Player.
- **Live TV** stays available.
- The top filters **Shows / Movies / Categories** keep working.
- The **condensed mobile numbered Top 10** row stays.
- The dark-gray **Download** button stays directly under **Play** on Details.
- The player keeps its **4 control groups**: Speed, Episodes, Audio & Subtitles, Sources.
- Bundle ID stays `com.nuvio.media`; display name stays **Onyx**.
- The Netflix-red Coiled Dragon app icon stays.

## 8. Do's and Don'ts

**Do**
- Use `NetflixTokens` for colors, hairlines and tracking.
- Use eased multi-stop scrims for any fade from artwork into black.
- Use `onyxPressScale` for new tappable cards and primary buttons.

**Don't**
- Don't move, resize, add or remove layout elements while polishing.
- Don't use plain 2-stop linear scrims on Hero, Details or Player.
- Don't dim informational text below `#B4B4BB`.
- Don't add bouncy springs to sheets or panels.
