# Design System Specification: The Architectural Lens

## 1. Overview & Creative North Star
**Creative North Star: "The Precision Architect"**

For a Dealer Management System (DMS), we must move beyond the "utilitarian spreadsheet" aesthetic. This design system treats data as an architectural element. We are building a high-performance cockpit for mobile, where professional efficiency meets an editorial, premium finish. 

This system rejects the "boxed-in" feel of traditional enterprise software. Instead of rigid grids and heavy borders, we utilize **Intentional Asymmetry** and **Tonal Depth**. By breaking the "template" look, we guide the dealer's eye through complex inventory and logistics data using hierarchical "zones" rather than visual clutter. The result is a system that feels authoritative, bespoke, and inherently trustworthy.

---

## 2. Colors & Surface Philosophy
The palette is grounded in **Slate (`primary: #545f73`)** and **Professional Blue (`tertiary: #00649a`)**, providing a foundation of stability and precision.

### The "No-Line" Rule
To achieve a high-end feel, **prohibit 1px solid borders for sectioning.** Physical boundaries must be defined solely through:
- **Background Tonal Shifts:** Use `surface-container-low` for secondary sections and `surface-container-highest` for high-priority interactive zones.
- **Micro-Emanation:** Let the contrast between `surface` (#fcf8f9) and `surface-container` tiers create the edge.

### Surface Hierarchy & Nesting
Treat the mobile screen as a series of physical layers—like stacked sheets of fine, heavy-weight paper.
- **Base Layer:** `surface` (#fcf8f9).
- **In-Set Content:** `surface-container-low` (#f6f3f4) for grouping related data points.
- **Elevated Interactive Cards:** `surface-container-lowest` (#ffffff) to make critical dealer actions "pop" against the muted background.

### The "Glass & Gradient" Rule
For floating action bars or persistent navigation, utilize **Glassmorphism**. Apply a backdrop-blur (12px - 20px) to semi-transparent versions of `surface_container_lowest`. 
- **Signature Gradient:** Use a subtle linear gradient from `primary` (#545f73) to `primary_container` (#d8e3fb) at a 15-degree angle for primary CTAs to add "soul" and depth to the interface.

---

## 3. Typography: The Editorial Scale
We use a dual-typeface system to balance character with extreme legibility.

*   **Display & Headlines (Manrope):** A modern geometric sans-serif that feels engineered yet approachable. Use `headline-md` (1.75rem) for main dashboard metrics to give them an "editorial" presence.
*   **Body & Labels (Inter):** The workhorse of the system. Chosen for its high x-height and exceptional readability during rapid data entry.

**Hierarchy as Brand:** Use `label-sm` (0.6875rem) in all-caps with a +5% letter spacing for category headers (e.g., "INVENTORY STATUS"). This creates an authoritative, "ledger-like" feel that signals professionalism.

---

## 4. Elevation & Depth: Tonal Layering
Traditional drop shadows are too "digital." We utilize **Tonal Layering** to convey hierarchy.

*   **The Layering Principle:** Place a `surface-container-lowest` card on a `surface-container` background to create a soft, natural lift.
*   **Ambient Shadows:** For floating elements (like a "Add Vehicle" button), use extra-diffused shadows. 
    *   *Spec:* Blur: 24px, Opacity: 6% of `on-surface` (#323235).
*   **The "Ghost Border" Fallback:** If a border is required for accessibility, use `outline-variant` (#b3b1b4) at 20% opacity. **Never use 100% opaque borders.**
*   **Motion Depth:** When a dealer taps a list item, transition the background from `surface` to `surface-container-high` rather than using a "glow" effect.

---

## 5. Components

### Action-Oriented Buttons
*   **Primary:** Uses the **Signature Gradient** (Primary to Primary-Container). Radius: `md` (0.375rem). Text: `title-sm` (Inter, Bold).
*   **Secondary:** Ghost style. No background, `outline-variant` ghost border (20% opacity). Text color: `primary`.
*   **Status Indicators:** Small, pill-shaped chips using `full` (9999px) roundedness. 
    *   *Delivered:* Background `tertiary_container`, Text `on_tertiary_container`.
    *   *Pending:* Background `primary_container`, Text `on_primary_container`.

### Structured Lists (The "Border-Free" List)
*   **Forbid Divider Lines.** Separate inventory items using `surface-container-low` as a background for the entire list, with individual items separated by 8px of vertical white space (Spacing Scale).
*   **Leading Elements:** Use `primary_fixed_dim` for icons to keep them subtle but distinct.

### Input Fields & Forms
*   **Focus State:** Instead of a heavy border, a focused field should shift its background to `surface_container_lowest` and gain a 2px "glow" using the `primary` color at 15% opacity.
*   **Typography:** Labels must use `label-md` (0.875rem) in `on_surface_variant` for a sophisticated, low-contrast look that doesn't distract from the data.

### Dealer-Specific Components
*   **Metric Strips:** A horizontal, scrolling row of `headline-sm` figures (e.g., "32 Units In Transit") set against a `surface-variant` background to provide immediate situational awareness.
*   **Data Scanners:** Compact list items using `body-sm` for secondary metadata (VIN, Stock #) to maximize information density without sacrificing touch targets.

---

## 6. Do’s and Don'ts

### Do
*   **Do** use white space as a structural tool. If elements feel cluttered, increase the gap, don't add a line.
*   **Do** use `tertiary` (#00649a) for data-driven accents like sparks or progress bars; it provides a "tech-forward" energy.
*   **Do** ensure all touch targets are at least 44x44dp, even if the visual element (like a small edit icon) appears smaller.

### Don’t
*   **Don’t** use pure black (#000000) for text. Use `on_surface` (#323235) to maintain a premium, ink-on-paper feel.
*   **Don’t** use standard Material Design "elevated" cards with heavy shadows. This system relies on tonal shifts, not "floating" objects.
*   **Don’t** use high-saturation reds for errors. Use the sophisticated `error` (#9f403d) and `error_container` (#fe8983) tones to keep the UI feeling calm and professional, even when issues arise.