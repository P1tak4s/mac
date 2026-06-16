# DiskAura — Final Locked Visual Language Specification

**Version 1.0 (LOCKED) · macOS 13+ · SwiftUI · Dark-first · ~1280×820 · hidden title bar**

A premium macOS storage utility. One calm graphite-navy "aura" runs edge to edge across every screen — screens differ by *content density*, never background color. Glass cards lit from above, hairline borders, **SF Mono for every fact** and **SF Rounded for hero numerals**, teal as the single confident accent, purple reserved for intelligence/insight. Real donut + treemap + line chart + tables carry the screen. Quiet, native-feeling springs.

This is the implementation contract. Build the tokens, gradients, the `GlassCard` modifier, the `Text` data-helper, and the `Canvas` charts exactly as written, then assemble screens from the component inventory.

---

## 0. Design Principles (read first)

1. **One theme, one window.** A single graphite-navy aura fills the whole window behind everything. No per-screen hues. Accent color appears only on the active element, the primary action, and semantic states.
2. **Surface over material.** Default cards are an opaque deep-navy floor + a faint white glass film + a top-bright/bottom-dim hairline. This keeps text crisp. `.ultraThinMaterial` is used ONLY for popovers/tooltips/command palette that float over busy content (donut/treemap).
3. **Mono for facts, SF Pro for prose, SF Rounded for hero numbers.** Any value a user scans or trusts (sizes, counts, %, paths) is SF Mono. Big stat-card / donut-center numerals are SF Rounded `.semibold`. Everything else is SF Pro.
4. **Teal = action & "safe here." Purple = intelligence/insight.** Teal drives primary buttons, active nav, safe-to-clean. Purple marks AI suggestions, smart selections, the "Aura suggests" strip. Never mix them in one component.
5. **Color encodes meaning, not decoration.** Chart categories use ONE controlled teal→periwinkle→purple→slate ramp — never the rainbow. `warning`/`danger` are strictly safety state, never category fill.
6. **Hairlines do the work.** Borders are 1px at low opacity. No zebra striping in tables — rely on hairlines (Linear-like).

---

## 1. Color Tokens

All as `Color(red:green:blue:opacity:)` (sRGB, 0–1) + hex. Define once in a `Palette` enum.

### Base & surfaces
| Token | SwiftUI | Hex | Use |
|---|---|---|---|
| `bgBase` | `Color(red: 0.039, green: 0.047, blue: 0.071)` | `#0A0C12` | App window floor (graphite-navy). Bottom of the aura. |
| `bgSunken` | `Color(red: 0.027, green: 0.031, blue: 0.051) ` | `#07080D` | Recessed wells (table body, code areas). |
| `surface` | `Color(red: 0.071, green: 0.082, blue: 0.122)` | `#12151F` | Default card / panel floor (opaque deep navy). |
| `surfaceHi` | `Color(red: 0.102, green: 0.118, blue: 0.165)` | `#1A1E2A` | Hover / selected / raised card. |
| `glassFill` | `Color(red: 1, green: 1, blue: 1, opacity: 0.045)` | `white @ 0.045` | Glass film layered over `surface`. |
| `glassFillHi` | `Color(red: 1, green: 1, blue: 1, opacity: 0.075)` | `white @ 0.075` | Glass film on hover / focused card. |
| `hairline` | `Color(red: 1, green: 1, blue: 1, opacity: 0.10)` | `white @ 0.10` | Default 1px borders & dividers (top edge of glass). |
| `hairlineDim` | `Color(red: 1, green: 1, blue: 1, opacity: 0.03)` | `white @ 0.03` | Bottom edge of glass hairline. |
| `borderStrong` | `Color(red: 0.180, green: 0.204, blue: 0.278)` | `#2E3447` | Focus / active outline, sortable carets. |

### Text
| Token | SwiftUI | Hex | Use |
|---|---|---|---|
| `textPrimary` | `Color(red: 0.957, green: 0.965, blue: 0.984)` | `#F4F6FB` | Headings, key values. |
| `textSecondary` | `Color(red: 0.643, green: 0.678, blue: 0.761)` | `#A4ADC2` | Labels, descriptions, body. |
| `textTertiary` | `Color(red: 0.369, green: 0.400, blue: 0.475)` | `#5E6679` | Captions, units, eyebrows, disabled, placeholder. |

### Accents
| Token | SwiftUI | Hex | Use |
|---|---|---|---|
| `teal` | `Color(red: 0.176, green: 0.831, blue: 0.749)` | `#2DD4BF` | Primary accent: actions, active nav, safe-state, donut lead. |
| `tealDeep` | `Color(red: 0.078, green: 0.722, blue: 0.651)` | `#14B8A6` | Teal pressed / gradient end. |
| `purple` | `Color(red: 0.545, green: 0.498, blue: 0.961)` | `#8B7FF5` | Secondary accent: AI/smart insight, treemap "media". |
| `purpleDeep` | `Color(red: 0.427, green: 0.369, blue: 0.941)` | `#6D5EF0` | Purple gradient end / pressed. |

### Semantic (desaturated — never neon, never a full background)
| Token | SwiftUI | Hex | Use |
|---|---|---|---|
| `success` | `Color(red: 0.204, green: 0.827, blue: 0.600)` | `#34D399` | Cleaned, healthy, freed space. |
| `warning` | `Color(red: 0.961, green: 0.710, blue: 0.267)` | `#F5B544` | Review-before-delete, low disk. |
| `danger` | `Color(red: 0.949, green: 0.329, blue: 0.357)` | `#F2545B` | Caution / system / irreversible. |

### Category ramp (donut + treemap segments) — 6 stops, ONE ramp
```swift
static let cat: [Color] = [
    Color(red: 0.176, green: 0.831, blue: 0.749), // teal       #2DD4BF  Apps
    Color(red: 0.235, green: 0.682, blue: 0.776), // teal-cyan  #3CAEC6  Documents
    Color(red: 0.357, green: 0.553, blue: 0.886), // periwinkle #5B8DE2  Photos
    Color(red: 0.545, green: 0.498, blue: 0.961), // purple     #8B7FF5  Media
    Color(red: 0.420, green: 0.451, blue: 0.616), // slate-1    #6B739D  System
    Color(red: 0.290, green: 0.318, blue: 0.435)  // slate-2    #4A516F  Other/Caches
]
```
> **Cohesion rule:** every accent/semantic shares a similar luminance band so nothing screams. Teal leads; purple is its quieter, cooler partner. Free-space track in the donut is flat `hairline`.

---

## 2. Gradient Recipes

Define as static helpers. Drawn once at the back; cards float above so the aura reads softly through their glass film.

### `auraBackground` — the window field (root only)
`bgBase` floor + two faint radial blooms (teal top-left, purple bottom-right). Atmosphere, not a poster. ~6–10% strength.
```swift
ZStack {
    Palette.bgBase                                          // floor
    RadialGradient(
        colors: [Color(red: 0.176, green: 0.831, blue: 0.749, opacity: 0.10), .clear],
        center: UnitPoint(x: 0.18, y: 0.0), startRadius: 0, endRadius: 640)
    RadialGradient(
        colors: [Color(red: 0.545, green: 0.498, blue: 0.961, opacity: 0.09), .clear],
        center: UnitPoint(x: 1.0, y: 1.0), startRadius: 0, endRadius: 760)
}
.ignoresSafeArea()
```

### `accentButtonTeal` — primary action fill
```swift
LinearGradient(colors: [Palette.teal, Palette.tealDeep],
               startPoint: .topLeading, endPoint: .bottomTrailing)
```
Add a 1px top inner highlight `white@0.12` for the "lit pill" read.

### `accentButtonPurple` — AI / "Aura suggests" action fill (purple sibling)
```swift
LinearGradient(colors: [Palette.purple, Palette.purpleDeep],
               startPoint: .topLeading, endPoint: .bottomTrailing)
```

### `dataSweep` — donut "used" lead arc & focused treemap tile border
```swift
AngularGradient(
    colors: [Palette.teal,
             Color(red: 0.357, green: 0.553, blue: 0.886), // periwinkle bridge #5B8DE2
             Palette.purple,
             Palette.teal],
    center: .center, startAngle: .degrees(-90), endAngle: .degrees(270))
```
Per-category donut/treemap segments use the fixed `cat` ramp (§1), NOT the full sweep.

---

## 3. Typography Scale

SF Pro for everything; `.monospaced` for data; `.rounded` ONLY for hero numerals. `tracking` in points.

| Role | Size (pt) | Weight | Tracking | Design | Use |
|---|---|---|---|---|---|
| `display` | 34 | `.bold` | -0.5 | rounded | The one hero number (free space on Overview). |
| `largeTitle` | 28 | `.semibold` | -0.4 | default | Page title ("Overview", "Cleanup"). |
| `title` | 20 | `.semibold` | -0.3 | default | Card / section heading. |
| `headline` | 15 | `.semibold` | -0.1 | default | Row title, card title, button text. |
| `body` | 13 | `.regular` | 0 | default | Descriptions, table cells. |
| `bodyEmph` | 13 | `.medium` | 0 | default | Emphasized rows, selected nav label. |
| `callout` | 12 | `.medium` | 0.1 | default | Sidebar items, chips, tab labels, badge text. |
| `caption` | 11 | `.regular` | 0.2 | default | Secondary meta, timestamps, axis ticks. |
| `eyebrow` | 10 | `.semibold` | 0.6 | default | UPPERCASE eyebrows / column heads, `textTertiary`. |
| `statNumber` | 22 | `.semibold` | -0.3 | rounded | Stat-card numerals & donut-center value. |
| `statUnit` | 13 | `.medium` | 0 | rounded | Unit suffix beside a stat number, `textSecondary`. |
| `mono` | 12 | `.regular` | 0 | monospaced | Table sizes, counts, %, paths, byte counts. |
| `monoSm` | 11 | `.regular` | 0.2 | monospaced | Unit suffixes / byte counts in captions. |

Helpers:
```swift
extension Font {
    static let displayNum = Font.system(size: 34, weight: .bold,     design: .rounded)
    static let statNum    = Font.system(size: 22, weight: .semibold, design: .rounded)
    static let monoData   = Font.system(size: 12, weight: .regular,  design: .monospaced)
}
```
> **Eyebrow/column-head pattern** = `eyebrow` UPPERCASE in `textTertiary`. Numbers in tables use `mono` so digit columns align. This is the Linear/Raycast tell.

---

## 4. Spacing & Radius Scale

4pt base grid. Store as enums so engineers type `Space.md` / `Radius.card`.

```swift
enum Space {
    static let xxs: CGFloat = 2
    static let xs:  CGFloat = 6
    static let sm:  CGFloat = 10
    static let md:  CGFloat = 16   // default card inner padding & inter-card gap
    static let lg:  CGFloat = 24   // section gaps / card gap on dashboards
    static let xl:  CGFloat = 32   // page content inset (horizontal)
    static let xxl: CGFloat = 48   // major vertical section breaks / hero breathing
}
enum Radius {
    static let chip:   CGFloat = 6    // chips, badges, small inputs, treemap cells, progress bars
    static let button: CGFloat = 9    // pill buttons / segmented (or .capsule for full CTAs)
    static let card:   CGFloat = 14   // glass cards, panels (the workhorse)
    static let hero:   CGFloat = 20   // donut container / large hero panel
    static let pill:   CGFloat = 999  // fully rounded CTA & badges
}
```
Use `.continuous` (squircle) curvature everywhere.

**Layout constants:** window `1280×820`; sidebar width `244`; top bar height `56`; page content inset `Space.xl` (32) horizontal / `Space.lg` (24) vertical; inter-card gap `Space.lg` (24); table row height `44`; sidebar item height `36`.

---

## 5. Elevation, Shadow & Glass

Three depth levels. Shadows are **cool navy-tinted, never pure black** (pure black looks cheap on dark UI).

```swift
enum Elevation {
    static let shadow = Color(red: 0.020, green: 0.027, blue: 0.047) // #05070C navy-black
}
```

| Level | Shadow | Radius | Y | Use |
|---|---|---|---|---|
| `e1` (rest card) | `Elevation.shadow @ 0.35` | 18 | 8 | Stat cards, table container. |
| `e2` (raised/hover) | `Elevation.shadow @ 0.45` | 28 | 14 | Hovered card, popover, donut panel. |
| `e3` (modal/overlay) | `Elevation.shadow @ 0.55` | 48 | 24 | Command palette, confirm sheet, drag preview, toast. |

### The glass-card recipe (canonical — build once as `GlassCard`, never hand-roll)
```swift
content
    .padding(Space.md)
    .background(
        ZStack {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Palette.surface)                       // 1. opaque deep-navy floor (crisp text)
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Palette.glassFill)                     // 2. glass film white@4.5%
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous) // 3. top sheen, lit from above
                .fill(LinearGradient(colors: [Color.white.opacity(0.06), .clear],
                                     startPoint: .top, endPoint: .bottom))
                .blendMode(.plusLighter)
                .mask(LinearGradient(colors: [.white, .clear],   // only top ~40%
                                     startPoint: .top, endPoint: .center))
        }
    )
    .overlay(                                                 // 4. 1px gradient hairline (bright top → dim bottom)
        RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [Palette.hairline, Palette.hairlineDim],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 1)
    )
    .shadow(color: Elevation.shadow.opacity(0.35), radius: 18, y: 8) // e1
```
**Hover:** fill film → `glassFillHi`, top hairline brightens, shadow → `e2`, `offset(y: -1)`. **Focused/active:** add a 1px inner `teal.opacity(0.45)` ring.
**Frosted variant** (popovers/tooltips over donut/treemap only): swap step 1 for `.background(.ultraThinMaterial)` under the glass film.

> The top-bright/bottom-dim hairline + plusLighter top sheen is what reads as "premium glass" — it fakes a consistent top light source across every card.

---

## 6. Component Inventory

### Sidebar item — height 36, radius `Radius.button`, h-pad `Space.sm`, icon 16pt SF Symbol + `callout`/`bodyEmph` label, 10pt gap.
- **Rest:** transparent bg, icon `textSecondary`, label `textSecondary`.
- **Hover:** bg `glassFill`, icon+label → `textPrimary`. 120ms ease.
- **Active:** bg `surfaceHi`, label `textPrimary`/.medium, icon `teal`, plus a **2pt × 16pt teal capsule** pinned to the left edge (vertically centered). Trailing: optional `mono` count badge in `textTertiary`. No glow.
- **Section group header:** `eyebrow` UPPERCASE `textTertiary`, `Space.lg` top padding.

### Top bar — 56 tall, transparent (aura shows through), single `hairline` bottom border. Title bar hidden; the empty middle is the drag region (`.windowStyle(.hiddenTitleBar)`).
- Left: page `largeTitle`.
- Right cluster: `mono` disk readout (`482 / 1000 GB`) in `textSecondary` · `⌘K` command-palette pill (hairline border, `callout` + glyph in `textTertiary`) · last-scan `caption` in `textTertiary` · settings gear. On Cleanup, the primary CTA also lives here.
- Traffic lights inset at standard 20/20.

### Stat card (KPI) — `GlassCard`, padding `Space.md`, min H ~108.
- Top row: `eyebrow` UPPERCASE label (`textTertiary`) + trailing tiny trend chip (`success`/`danger` chevron + delta in `mono`).
- Value: `statNumber` (`textPrimary`) with `statUnit` suffix (`textSecondary`), e.g. `312.8` `GB`.
- Optional 1px sparkline (teal) pinned to the card's bottom, 24pt tall, hand-drawn via `Canvas`/`Path`.

### Category scan card — `GlassCard`, padding `Space.md`, used in a grid on Cleanup.
- Header: `28×28` rounded-square icon tile (fill = category tint @14%, icon = category tint) · title `headline` · trailing reclaimable size in `statNumber` scaled to ~20.
- Body: thin usage bar `H 6`, `Radius.chip`, track `hairline`, fill = category tint, showing share of disk.
- Footer: `caption` "N items" (`textTertiary`) + secondary pill button "Review". On scan: shimmer sweep (see §7). Whole card lifts to `e2` on hover; Review pill brightens.

### Data-table row — height 44, no fill at rest, single `hairline` divider BETWEEN rows (no border around, no zebra).
- Columns: leading checkbox (teal when checked) · 16pt file icon · name (`body`, truncates middle) · path (`mono` `textTertiary`, truncated middle) · size (`mono`, right-aligned, `textPrimary`) · last-used (`mono` `textSecondary`) · safety badge · trailing ⋯.
- **Hover:** bg `surfaceHi` (radius `chip`), reveal trailing quick-actions (reveal-in-Finder, trash) as ghost icon buttons.
- **Selected:** bg `teal.opacity(0.08)`, 2pt teal left edge, checkbox filled teal.
- **Header row:** `eyebrow` UPPERCASE `textTertiary`, sortable columns show an 8pt chevron on active sort.

### Status / safety badge — pill, `Radius.pill`, height 18–20, `callout`/.semibold, h-pad `Space.xs`, 5–6pt leading dot.
- **Safe to remove:** `success.opacity(0.14)` bg, `success` text+dot.
- **Review:** `warning.opacity(0.16)` bg, `warning` text+dot.
- **Caution / system:** `danger.opacity(0.16)` bg, `danger` text+dot.
- **Cleaned:** `success.opacity(0.16)` bg, `success` text + checkmark glyph.
- **Scanning…:** `teal.opacity(0.14)` bg, `teal` text + 6pt pulsing dot.
- No borders on badges.

### Pill button — height 32–34.
- **Primary:** `accentButtonTeal` fill, label `callout`/.semibold in `bgBase` (`#0A0C12`, AAA contrast on teal), `Radius.button`/`.capsule`, pad `Space.md`, 1px top `white@0.12` highlight, shadow `teal.opacity(0.30) r12 y4`. Hover: brightness +6%, lift. Pressed: scale 0.97 + flatten to `tealDeep`.
- **Secondary:** `glassFill` fill, 1px `hairline` border, label `textPrimary`. Hover: fill `glassFillHi`, border `borderStrong`. Used for "Review", "Cancel", "Select all".
- **Destructive:** secondary shape, label + border `danger`, hover fill `danger.opacity(0.12)`. Confirm-required.
- **AI / smart:** `accentButtonPurple` fill — reserved for "Aura suggests" / Apply-suggestion actions ONLY.

### Donut chart (hand-drawn, `Canvas`/`Path.addArc` — NO SectorMark) — outer Ø ~200, ring thickness 22, 2° gaps, butt caps. Drawn `-90°` start, clockwise.
- Track = full circle in `hairline`. Used segments stroked per-category from the `cat` ramp; the single-arc "used total" mode uses `dataSweep`.
- Center stack: `display` free-space value over `caption` "of 1 TB used" + thin divider + `caption` free in `success`.
- Hover: segment ring thickness eases 22→26 (4pt lift outward) + frosted glass tooltip (`e2`) following cursor with `mono` size + %.
- Implementation: fractions → `Angle` sweeps in the view model; `context.stroke(Path { addArc... }, with: .color(cat[i]), style: StrokeStyle(lineWidth: 22))`. Animate via interpolated fraction (see §7).

### Treemap (hand-drawn, `Canvas`, squarified) — cells radius `Radius.chip`, 3pt gutter (`bgBase` grout), largest cell top-left.
- Fill = category tint @16–22% (lightness scaled by depth), 1px inner `hairline` per cell.
- Label (`caption` name + `mono` size) drawn ONLY when cell ≥ 64×40; smaller cells are tint-only (reveal in tooltip).
- Color encodes category, area encodes bytes.
- Hover: tint brightness +10%, 1px `dataSweep` outline, siblings dim to 0.6, frosted tooltip with full path.

### Live line chart (`Canvas`/`Path`) — for "space reclaimed over time" / scan throughput. H ~120, axis-less.
- Single teal stroke 1.5–2pt, `.round` joins, over a teal area-fill gradient (`teal@0.18 → 0`, top→bottom).
- 3 horizontal gridlines `hairline.opacity(0.06)`. Last point: 4pt teal dot with soft 8pt glow + floating `mono` value during live scans.
- Updates by shifting the path left (no full-redraw flash); use `TimelineView` for live throughput.

### Skeleton loader — `surfaceHi` rounded-rect placeholders at the target geometry (radius matches target), overlaid with a moving `LinearGradient` sheen (`clear → white@0.06 → clear`) sweeping left→right on a 1.1–1.2s loop via a mask. **No spinners for content** — skeletons + the scan shimmer carry all content loading. (A spinner is allowed ONLY in the active-scan status indicator.)

---

## 7. Motion Specs

Spring-forward, ease-back. Fast and quiet — nothing bounces gratuitously. Default curve `.easeOut`; springs for entrances.

| Interaction | Spec |
|---|---|
| **Page transition** | Outgoing fades to 0 over 120ms; incoming slides up 8pt + fades over 220ms with `.spring(response: 0.34, dampingFraction: 0.9)`. Title cross-fades. Sidebar selection capsule morphs position with `.spring(response: 0.32, dampingFraction: 0.8)`. No full-screen wipes. |
| **Hover** | 120ms `.easeOut` on bg/border/opacity. Cards lift via shadow `e1→e2` + `offset(y:-1)` (no scale on cards). Buttons brighten in 100ms. |
| **Active / press** | Scale `0.97`, 90ms ease; release springs back `.spring(response: 0.25, dampingFraction: 0.7)`. |
| **Scanning** | Per scan card: teal shimmer sweep loops at 1.1–1.2s; progress bar fills `.easeInOut` to live value. Donut segments grow from `0°` to target with `.spring(response: 0.6, dampingFraction: 0.85)`, staggered 60ms per segment. "Scanning…" badge dot pulses opacity 0.4↔1.0, 0.9s `.easeInOut` repeat. Live line chart appends points smoothly. |
| **Success / cleaned** | Donut used-arc shrinks to new value (spring); freed-bytes `mono` counter ticks up via `.contentTransition(.numericText())` over ~500ms; one-shot `success`-tinted ring pulse (scale 1→1.06→1, opacity 1→0, ~600ms) around the affected card; cleaned rows collapse height→0 + fade, 260ms `.spring`; reclaimed toast slides up (`e3`, frosted glass) and auto-dismisses after 3.5s. No confetti, no audible bursts — a quiet, confident settle. |
| **Command palette (⌘K)** | Sheet scales `0.96→1.0` + fade, 200ms ease; backdrop blur ramps in; `e3` shadow. |

> **Respect `@Environment(\.accessibilityReduceMotion)`:** replace all scale/slide/spring with 120ms opacity cross-fades; counters and arcs jump instantly.

---

## 8. ASCII Mockups

### 8a. OVERVIEW dashboard (1280×820)
```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ ░░ auraBackground: teal bloom top-left, purple bloom bottom-right, over graphite #0A0C12 ░░│
│ ◆ DiskAura     Overview                    482 / 1000 GB   ⌘K Search   ⚙   scanned 2m ago │ 56 top bar (hairline under)
├──────────────┬────────────────────────────────────────────────────────────────────────  │
│              │                                                                            │
│ ▎Overview ◀  │  ┌──── STORAGE ───────────┐  ┌─ FREE ────────┐ ┌─ RECLAIMABLE ──────────┐ │ stat cards (glass)
│  Cleanup     │  │        ╭───────╮         │  │ FREE          │ │ RECLAIMABLE      ▲     │ │ statNumber + statUnit
│  Large Files │  │      ╭─┤ donut ├─╮       │  │ 312.8 GB      │ │ 48.6 GB    +4 GB wk    │ │ eyebrow labels (UPPER)
│  Duplicates  │  │      │ │482 GB │ │ ring   │  └───────────────┘ └────────────────────────┘ │
│  Apps        │  │      ╰─┤of 1TB ├─╯       │  ┌─ LARGEST CAT ─┐ ┌─ HEALTH ───────────────┐ │
│ ── SYSTEM ── │  │        ╰───────╯         │  │ Media         │ │ Good ●     SSD 98%     │ │
│  Health      │  │   ● Apps ● Docs ● Media  │  │ 214 GB        │ │           ▁▂▃▅ spark   │ │
│  Schedules   │  │   ● System ● Other ● Free│  └───────────────┘ └────────────────────────┘ │
│  Settings    │  └─────────────────────────┘                                              │
│              │  ┌── STORAGE BY CATEGORY (treemap) ──────────────────────────────────────┐ │ hand-drawn treemap
│              │  │ ┌────────────┐┌──────┐┌─────┐ Media 214GB   ┌─────┐┌───┐              │ │ area=bytes
│              │  │ │   Media    ││ Apps ││Docs │                │Other││Sys│              │ │ tint=category (cat ramp)
│              │  │ │   214 GB   ││ 88GB ││48GB │                └─────┘└───┘              │ │
│              │  │ └────────────┘└──────┘└─────┘  hover block → path + size tooltip       │ │
│              │  └───────────────────────────────────────────────────────────────────────┘ │
│ [ Run Scan ▸]│  ┌── RECLAIMED (30 days) ─────────────┐ ┌── RECENT ACTIVITY ─────────────┐ │ line chart (teal) + table
│  (teal pill) │  │     ╱╲    ╱╲___                    ●│ │ ◻ Xcode DerivedData  18.2GB ✔  │ │ mono cols, hairline split
│              │  │  ___╱  ╲__╱      ╲                  │ │ ◻ Old iOS backups     9.7GB ⚠  │ │
│  ◐ 482GB free│  │  12.4 GB freed ·mono               │ │ ◻ node_modules ×214   6.1GB ◉  │ │
└──────────────┴──┴────────────────────────────────────┴─────────────────────────────────┴──┘
   244 sidebar      ▲ active item = teal capsule ▌ + teal icon       ▲ donut hero (left)
```

### 8b. CLEANUP page
```
┌────────────────────────────────────────────────────────────────────────────────────────┐
│ ░░ SAME auraBackground — not a new background color ░░                                     │
│ ◆ DiskAura     Cleanup        Selected 26.5 GB        ⌘K   Scanning ▸ 4 of 7 ··· (pulse)  │ 56 top bar + live status
├──────────────┬────────────────────────────────────────────────────────────────────────  │ + primary CTA in bar
│  Overview    │  ┌── SELECTABLE CATEGORY CARDS (grid) ──────────────────────────────────┐  │
│ ▎Cleanup ◀   │  │ ┌──────────────┐┌──────────────┐┌──────────────┐                    │  │ glass scan cards
│  Large Files │  │ │ ▢ System Junk││ ▢ User Cache ││ ▢ Dev Junk   │                    │  │ statNumber reclaimable
│  Duplicates  │  │ │  🅢 12.4 GB   ││  🅒 8.1 GB    ││  🅓 6.1 GB    │                    │  │ tinted usage bar (cat)
│  Apps        │  │ │  ▓▓▓▓░░ 58%  ││  ▓▓░░░░ 31%  ││  ▓▓▓░░░ 44%  │                    │  │
│ ── SYSTEM ── │  │ │  842 items   ││  1,204 items ││  214 folders │                    │  │
│  Health      │  │ │  ● Safe      ││  ● Safe      ││  ▲ Review    │  [Review]           │  │ safety badge + pill
│  Schedules   │  │ └──────────────┘└──────────────┘└──────────────┘                    │  │
│  Settings    │  │ ┌──────────────┐┌──────────────┐┌──────────────┐                    │  │ skeleton + shimmer
│              │  │ │ ▢ Trash Bins ││ ▢ Mail Att.  ││ ░░ skeleton ░│  scanning…         │  │
│              │  │ │  🅣 3.3 GB    ││  🅜 2.0 GB    ││  ░░░░░░░░░░░░ │                    │  │
│              │  │ └──────────────┘└──────────────┘└──────────────┘                    │  │
│              │  └───────────────────────────────────────────────────────────────────────┘  │
│              │  ┌── DETAIL: Dev Junk ──────────────────────────  [search ⌕] [Size ▾] ──┐  │ data table (glass panel)
│ Selected     │  │ ◻  NAME              PATH                SIZE    LAST   SAFETY        │  │ header = eyebrow UPPER
│ 26.5 GB      │  │ ──────────────────────────────────────────────────────────────────  │  │
│ across 3     │  │ ☑  DerivedData       ~/Library/Dev…/Xc…  18.2GB  3mo   ● Safe         │  │ checked row = teal tint
│ categories   │  │ ☑  node_modules ×214 ~/Developer/*        6.1GB  —     ● Safe         │  │ mono size right-aligned
│              │  │ ◻  .gradle caches    ~/.gradle/caches     2.4GB  1mo   ● Safe         │  │
│ [Clean 26.5GB]│ │ ◻  CocoaPods cache   ~/Library/Cach…/Co…  1.8GB  6mo   ▲ Review       │  │
│ (teal, glow) │  │ ◻  old simulators    ~/Library/Dev…/Co…   9.7GB  1yr   ▲ Review       │  │
│ [Select all] │  └───────────────────────────────────────────────────────────────────────┘  │
│ (secondary)  │  ✦ Aura suggests removing 3 stale Xcode caches → frees 28 GB   [Apply]      │ purple AI hint strip
└──────────────┴────────────────────────────────────────────────────────────────────────  ──┘
   sidebar footer = live "Selected" mono tally + sticky primary CTA;  [Apply] = accentButtonPurple
```

---

## 9. Originality Guardrails (never read as a CleanMyMac clone)

- **No mascots / illustrations.** No cartoon laptop, no robot, no waving characters, no emoji-style spot art. Data viz is the only imagery.
- **No giant glowing "Scan" hero button.** The scan trigger is a normal teal pill in the sidebar footer / top bar. No pulsing orb, no full-bleed CTA dominating a screen.
- **No per-screen color themes.** ONE graphite-navy aura everywhere; never recolor the background per section.
- **No rainbow.** Chart categories use only the single `cat` teal→periwinkle→purple→slate ramp. `warning`/`danger` are safety state, never category fills. No neon, no candy gradients.
- **No "your Mac is X% optimized" gauges / smiley health scores / radial speedometers.** Health is a quiet badge + real metrics (SSD %, free GB).
- **No skeuomorphic gauges, dials, or 3D bevels.** Flat glass + hairlines + soft navy shadows only.
- **No alarmist red banners or "CLEAN NOW" urgency.** Calm, factual; danger color is reserved and small.
- **No confetti, sparkle bursts, or sound-implied animations.** Success is a quiet counter tick + a single subtle ring pulse.
- **No heavy drop shadows or pure-black shadows.** Shadows are soft, low-opacity, navy-tinted.
- **No multiple competing accent colors per screen.** Teal leads actions/safe; purple is intelligence-only; never mix in one component.
- **No zebra-striped tables.** Hairline dividers only (Linear-like restraint).

---

**Design DNA in one line:** graphite-navy aura → opaque glass cards lit from above → real donut/treemap/line/table in SF Mono + SF Rounded, teal-as-action, purple-as-intelligence, quiet springs. Dense, calm, trustworthy — and unmistakably *not* CleanMyMac.
