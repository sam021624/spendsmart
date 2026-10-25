---
inclusion: always
---

# Flutter UI conventions

Apply these rules to every UI change in this workspace:

- Reuse existing shared components before creating or using raw Material widgets. Prefer project components such as `WidgetButton`, `WidgetTextField`, `WidgetText`, and existing feature-specific reusable widgets.
- Follow the spacing scale: use `8.h` for regular gaps and `16.h` for large section gaps. Only use another spacing value when matching an established local component pattern or when a layout has a documented accessibility requirement.
- Use `AppColors` for brand, interactive, status, and accent colors. Do not introduce ad-hoc `Color(...)`, hex values, or generated theme primary colors for these purposes.
- Use `AppColors.primary` for primary actions, selected states, and progress fills. For a progress track, derive the color from `AppColors.primary` with reduced opacity.
- Preserve theme-aware semantic colors (for example, `onSurface` and surface backgrounds) only where they are needed for light/dark-mode readability.
- Keep visual styling consistent with the nearest established screen. When matching an existing UI flow, reuse its components, spacing, sizing, and palette rather than introducing a new variant.
- Preserve existing interaction, validation, accessibility, and data behavior when making visual-only changes.
