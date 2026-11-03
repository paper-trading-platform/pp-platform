# Design system
<!-- agent-kit 1.7: template design-system -->

<!-- How the product looks: one reusable description an agent reads before building any screen, and a person reads to understand the brand. Written by /design (create, reuse, sync). Point at the real tokens file and components instead of copying values that drift. When the source is elsewhere (a Claude Design system, another repo), this file is an export: edit the source, then run /design sync. -->

## Source
<!-- Where the truth is, and how fresh this copy is. One of:
- "Claude Design: <system title> (<artifact link>), synced on <YYYY-MM-DD>. Edit it there, then /design sync."
- "Shared with <repo-name>:docs/agent/design-system.md, synced on <YYYY-MM-DD>."
- "This file. Edit it here." -->
- Source: <…>
- Tokens in code: `<path to the tokens/theme file>`; components in `<path>`.
- Visual files: <docs/design/ (brand book, mockups, assets); leave this line out until the folder has a file>

## Brand and voice
<!-- What the product should feel like in a few words, who it speaks to, the tone of its copy (formal/friendly, short/explanatory), and words it never uses. -->

## Tokens
<!-- By token name, never by raw value alone: the name is what code uses. Group by family. Say how light and dark differ when both exist. -->
| Family | Tokens | Notes |
|---|---|---|
| Color roles | <`bg`, `surface`, `text`, `muted`, `accent`, `success`, `warning`, `danger`> | <light / dark; contrast pairs> |
| Type | <families, scale steps, weights, line heights> | <which face for what> |
| Spacing | <scale> | |
| Radius, borders, shadows | <…> | |
| Motion | <durations, easing> | <prefers-reduced-motion> |

## Layout
<!-- Breakpoints, grid, page max width, mobile vs desktop navigation. -->

## Components
<!-- Each shared component, its variants and its states (default, hover, focus, active, disabled, loading, error), and where it lives in code. A component moves to shared on its second use, not speculatively. -->
| Component | Variants | States | Code |
|---|---|---|---|

## Iconography and imagery
<!-- Icon set and sizes; illustration or photo style; no emoji as UI icons unless deliberate. -->

## Do and don't
<!-- What keeps this product from the default "AI-generated" look (e.g. no purple-cyan gradients, no emoji navigation, no oversized rounded cards), and what its look is instead. -->

## Assets
<!-- Logos, fonts, images: where each lives (under docs/design/assets/ or in the source system) and its license. -->
