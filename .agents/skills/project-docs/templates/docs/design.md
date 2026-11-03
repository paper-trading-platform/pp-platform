# Design
<!-- agent-kit 1.7: template design -->

<!-- How this project designs its UI: the process and the rules for screens. How the product looks (tokens, components, brand) is in design-system.md; this doc never repeats a value from it, it links. -->

## Design system
<!-- One line: where the look is described and its source. -->
- How it looks: [design-system.md](design-system.md) (source: <Claude Design system / another repo / that file>).
- Never hard-code a color, size or font in a component: use a token, or add one through the design system.

## Screens and flows
<!-- The main screens and how a user moves between them; link the feature docs that own each. -->

## States
<!-- Every data-driven view designs all of: loading, empty, error, success, and offline/slow where relevant. Say how each looks here. -->

## Accessibility
- Text contrast at least WCAG AA (4.5:1 body, 3:1 large text and UI controls).
- Every interactive element is reachable and visible with the keyboard (focus ring never removed without a replacement).
- Touch targets at least 44×44 px.
- Images and icon-only buttons have text alternatives (`alt`, `aria-label`).
- Don't rely on color alone to carry meaning.

## UI language and copy
<!-- Language of UI strings, tone (from design-system.md "Brand and voice"), how errors are phrased (what happened + what to do), where strings live. -->

## Mockups
<!-- When a change gets a mockup before code (always for new screens / ask per change / never), where mockups live (a Claude Design canvas, or docs/design/mockups/<change-slug>/), and who approves them. The spec records each answer. -->

## Gotchas
