# Design QA

## Comparison target

- Source visual truth: `/var/folders/lj/dd698r1n6hs0t6d2tkyrlb5h0000gp/T/codex-clipboard-8c43013d-52c7-4371-9da3-b70b71db739f.png`
- Implementation screenshot: `/private/tmp/weather_app_iphone17promax_region_fix_qa.png`
- Combined comparison input: `/private/tmp/weather_app_iphone17promax_region_fix_comparison.png`
- State: Seoul location on the iPhone 17 Pro Max simulator, live Korea Meteorological Administration data, day/clear scene.

## Viewport and normalization

- Source: 395 × 730 px, density 1.
- Implementation capture: 1320 × 2868 px, iPhone 17 Pro Max logical viewport 440 × 956 pt, density 3.
- Comparison normalization: removed the 177 px system-status-bar crop, resized the app content to 395 px wide, then compared the top 730 px content region. Both comparison artifacts are 395 × 730 px.

## Evidence

- Full-view comparison: the side-by-side comparison shows the same hierarchy—location header, left-aligned hero weather, 2 × 3 detail grid, and two-column precipitation/sunset summary—over the retained weather background.
- Focused regions: the hero-to-detail transition and the lower summary card were compared at the same normalized crop. Card start positions, outer margins, corner radii, and vertical rhythm are aligned closely enough for the requested redesign.
- Interaction smoke check: refresh remains connected to the weather refresh action, the favorite button still opens favorites, and pull-to-refresh remains available.

## Required fidelity surfaces

- Fonts and typography: preserved the existing Pretendard/token system; the hero uses white high-contrast text and cards use the existing dark content hierarchy.
- Spacing and layout rhythm: adjusted hero spacing, detail-card separation, tile grid, and summary-card height to match the source composition.
- Colors and visual tokens: retained the existing background scene; tuned overlay text, translucent controls, glass fill, and borders for the supplied blue-sky reference.
- Image quality and asset fidelity: no new raster or handcrafted visual assets were introduced; the existing weather scene and Material weather icons remain in use.
- Copy and content: kept app-specific Korean labels and mapped precipitation probability to the live API POP value.

## Comparison history

### Iteration 1

- Findings: top overlay text was dark against the blue background; circular controls were too opaque; the summary card was too short.
- Fixes: switched hero/header overlay treatment to white, softened control tint, and increased summary-card vertical spacing.
- Evidence: `/private/tmp/weather_app_iphone17promax_comparison.png`

### Iteration 2

- Findings: the implementation's detail and summary regions started too high compared with the source.
- Fixes: added the source-matched vertical gap before the details card, increased hero top spacing, and added summary-card padding.
- Evidence: `/private/tmp/weather_app_iphone17promax_comparison_v3.png`

### Iteration 3

- Findings: humidity, wind, pressure, and related detail labels were too light over the translucent tiles.
- Fixes: darkened detail labels to `grey800`, increased their weight, and darkened neutral weather icons to `grey700`.
- Evidence: `/private/tmp/weather_app_iphone17promax_contrast_comparison.png`

### Iteration 4

- Findings: the large current-temperature hero included a duplicate clear/cloud weather icon beside the temperature.
- Fixes: removed the adjacent hero weather icon while keeping the condition label, background scene, and detail-card weather icons unchanged.
- Evidence: `/private/tmp/weather_app_iphone17promax_no_weather_icon_comparison.png`

### Iteration 5

- Findings: detail progress indicators were visually plain, and the summary card did not expose sunrise separately.
- Fixes: replaced the indicators with rounded gradient tracks and expanded the summary card to three columns: precipitation probability, sunrise, and sunset.
- Follow-up fix: gave the custom progress fill an explicit size after the first render check found the fill was not painting.
- Evidence: `/private/tmp/weather_app_iphone17promax_summary3_comparison.png`

### Iteration 6

- Findings: the summary chips exposed English labels (`clear`, `sunrise`, `sunset`) that were not needed in the compact layout.
- Fixes: removed the chip text while retaining the color-coded icons.
- Evidence: `/private/tmp/weather_app_iphone17promax_no_chip_text_comparison.png`

### Iteration 7

- Findings: the hero's daily high/low values were blank, and debug-only scene controls remained visible at the bottom of the screen.
- Fixes: derive today's high/low from all same-day KMA forecast temperature values, and remove the debug control overlay from the production screen tree.
- Evidence: `/private/tmp/weather_app_iphone17promax_region_fix_comparison.png`

## Findings

- No actionable P0, P1, or P2 visual findings remain.
- The live API state differs from the source mockup: 29° and 0% precipitation versus 23° and 45%, and clear weather versus partly cloudy. This is expected runtime data, not a UI mismatch.

## Implementation checklist

- [x] Preserve the existing weather background and effects.
- [x] Match the reference header, hero, detail grid, and summary-card structure.
- [x] Keep refresh, favorites, and pull-to-refresh behavior connected.
- [x] Verify the rendered result on iPhone 17 Pro Max.

## Follow-up polish

- If exact mockup parity is needed for demonstrations, add a fixture mode for the reference values and partly-cloudy scene.

final result: passed
