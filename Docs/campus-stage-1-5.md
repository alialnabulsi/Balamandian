# Campus map geographic acceptance · Stage 1.5

**1 December 2026 · `feature/map-completion` · `2026-12-01-stage1-5`**

The map now goes directly from mapped green areas to individual trees. One native model layer uses the accepted 1,840 tree positions, dimensions and shared mesh in top-down and pitched views. A single native destination layer places each map label with its pin and resolves collisions by feature priority. A separate overlay keeps the selected destination and active search result visible at every zoom, and the current location retains its top overlay. Search and detail sheets keep the full catalog names and aliases. [Stage 1.4 baseline](campus-stage-1-4.md) · [Zoom and priority configuration](../lib/ui/map/mapbox/campus_cartography.dart)

## Zoom and feature priorities

| Zoom | Map content |
| --- | --- |
| 14–15.59 | University identity, Main Gate, woodland and other broad geography. |
| 15.6–16.99 | Campus overview at 45° by default. Road traces start at 15.6. Major landmarks join at 16, including the Library, Gymnasium, Monastery and Athletics Track. Walkways start at 16.8. |
| 17–17.79 | Academic buildings and key facilities join. The Main Gate shelter appears at a pitch of at least 12°. Parking surfaces start at 17.4. |
| 17.8–18.59 | Individual trees fade to full opacity by 18.05. Secondary destinations join at 18, including the West Access Gate and parking markers. |
| 18.6–21 | Visible steps appear at 18.6. Nearby and local destinations join at 19. |

At campus latitude, the Galaxy A54’s 384 logical-pixel width corresponds to roughly 1.51 km at zoom 14, 500 m at 15.6 and 109 m at 17.8 in a flat view. Pitch changes the visible ground span. The zoom bands use that scale and preserve the Stage 1.4 pitched tree threshold for comparison. Destination stops use integer zooms because Mapbox evaluates zoom-based filters at integer levels. Lower sort keys win collisions. The selected marker is omitted from the regular layer during selection. Seven uncorroborated plan pins are accessible through search. The three mapped school wings share one overview label. Road and walkway strokes have separate widths and fade in across half a zoom level. [Google zoom styling](https://developers.google.com/maps/documentation/android-sdk/cloud-customization/zoom-levels) · [Google POI density](https://developers.google.com/maps/documentation/android-sdk/cloud-customization/poi-behavior-customization) · [Mapbox style rules](https://docs.mapbox.com/style-spec/reference/layers/) · [Mapbox model layers](https://docs.mapbox.com/flutter/maps/examples/model_layer/)

## Source-supported geography

The reproducible CAD, Pix4D and GeoJSON pipeline exported **49 building footprints, 61 roof sections, 56 catalog destinations and eight approved replacement masks**. The building decisions are 37 Standard, eight replacements and four app-owned additions. The 1,867 site features comprise **1,840 trees, four green areas, five roads, ten walkways, two parking areas, two sports surfaces, one stair area and three gate records**. The gate records describe two sites. The Main Gate has an area and a shelter model anchor, and the West Access Gate has an approximate point. The export comparisons checked every published ID, feature geometry and attribute against the accepted dataset. The original sources and the two meshes are preserved. [Reproduction instructions](../tool/campus_stage1/README.md) · [Projected GeoPackage](../build/campus-stage-15/uob-campus-stage1.gpkg) · [Export summary](../build/campus-stage-15/geographic-validation.json) · [Geometry and bundle checks](../build/campus-stage-15/evidence/geometry-and-assets.json)

| Refined building | Rendered vertices | Area change | Max outline displacement |
| --- | ---: | ---: | ---: |
| Faculty of Technology | 167 → 153 | −0.030% | 0.078 m |
| Issam Fares Library | 56 → 52 | +0.022% | 0.264 m |
| Faculty Housing, Survey 23 | 29 → 26 | +0.019% | 0.341 m |
| Faculty Tower | 15 → 13 | −0.009% | 0.011 m |
| Hall south of Faculty Tower | 15 → 14 | +0.0003% | <0.001 m |
| Building northwest of Engineering | 29 → 28 | −0.060% | 0.028 m |

Topology-preserving simplification removes redundant vertices on these straight walls. The Technology sections are simplified together so shared edges stay aligned. The review retained the Gymnasium curve and existing angled walls, wings and roof levels. Stronger candidates shifted roof seams or approached neighboring footprints and were rejected. The report measures both the Stage 1.4 delta shown above and the distance from the reconciled survey candidates. That comparison retains pre-existing source discrepancies, including about 4.56 m on the northwest Engineering outline. Published section IDs, heights and component and courtyard counts are stable. The largest overlap between owned exported sections fell from 0.080 to 0.013 m², within GeoJSON rounding and legacy seam residuals. Selection and hit testing still use the same rendered section geometry and the eight approved Standard clip geometries. [Projected comparisons by building and section](../build/campus-stage-15/evidence/geometry-and-assets.json) · [QGIS geometry processing reference](https://documentation.qgis.org/3.44/en/docs/user_manual/processing_algs/qgis/vectorgeometry.html)

## Software and native verification

The 78 focused Flutter tests passed, including category filtering and search-to-selection framing. The production and fixture datasets passed validation, the GeoPackage passed its integrity check, and targeted Dart analysis was clean. Raw production geographic and model assets are **883,488 bytes**, down **578 bytes** from Stage 1.4. Both GLBs are byte-identical to the accepted assets. [Focused tests](../build/campus-stage-15/evidence/focused-tests.log) · [Targeted analysis](../build/campus-stage-15/evidence/analysis.log) · [Production validation](../build/campus-stage-15/evidence/validate-campus.log) · [Fixture validation](../build/campus-stage-15/evidence/validate-fixtures.log)

The isolated Galaxy A54 build passed Library search, a native tap on the Technology roof, Gymnasium selection, an approximate search result at zoom 14.8, Day and Night, 2D and 3D controls, north reset, overview and style reload. The tree transition was checked at zoom 17.7 and 17.85. Highlights were continuous in the sampled Day selection views. The earlier 49-building scan covers catalog-wide selection and selected roofs at night. The earlier physical pan test covers the existing gesture path. [Stage 1.5 native run](../build/campus-stage-15/evidence/native-test.log) · [Catalog-wide selection](campus-stage-1-3.md#galaxy-a54-verification) · [Native pan verification](campus-map-ui-refinement.md)

| Galaxy A54 view | Stage 1.4 | Stage 1.5 |
| --- | --- | --- |
| Pitched campus core, zoom 16.9 | [Before](../build/campus-stage-14/screenshots/after-far-3d.png) | [After](../build/campus-stage-15/screenshots/after-far-3d.png) |
| Tree transition at 52° pitch | [Before at 17.9](../build/campus-stage-14/screenshots/after-core-3d.png) | [Below at 17.7](../build/campus-stage-15/screenshots/after-below-tree-zoom.png) · [Above at 17.85](../build/campus-stage-15/screenshots/after-above-tree-zoom.png) · [After at 17.9](../build/campus-stage-15/screenshots/after-core-3d.png) |
| Top-down campus core, zoom 17.9 | [Before](../build/campus-stage-14/screenshots/after-core-2d.png) | [After](../build/campus-stage-15/screenshots/after-core-2d.png) |
| Building selection | [Library](../build/campus-stage-14/screenshots/after-library-3d.png) · [Technology](../build/campus-stage-14/screenshots/after-technology-3d.png) · [Gymnasium](../build/campus-stage-14/screenshots/after-gymnasium-3d.png) | [Library](../build/campus-stage-15/screenshots/after-library-3d.png) · [Technology](../build/campus-stage-15/screenshots/after-technology-3d.png) · [Gymnasium](../build/campus-stage-15/screenshots/after-gymnasium-3d.png) |
| Campus priorities and search |  | [Overview](../build/campus-stage-15/screenshots/after-campus-overview.png) · [Approximate destination selected at 14.8](../build/campus-stage-15/screenshots/after-search-override-selected.png) |
| Gates and local infrastructure | [Main Gate](../build/campus-stage-14/screenshots/after-gate-3d.png) | [Main Gate](../build/campus-stage-15/screenshots/after-gate-3d.png) · [West Access Gate](../build/campus-stage-15/screenshots/after-west-gate.png) · [Engineering steps](../build/campus-stage-15/screenshots/after-stairs-detail.png) · [Athletics](../build/campus-stage-15/screenshots/after-infrastructure.png) |
| Night | [Before](../build/campus-stage-14/screenshots/after-core-night.png) | [After](../build/campus-stage-15/screenshots/after-core-night.png) · [After style reload](../build/campus-stage-15/screenshots/after-core-night-reload.png) |

The same 3.5-second zoom and rotation sweep produced six 550 ms sampling windows in Stage 1.4 and seven in Stage 1.5. The median of the Mapbox CPU render medians fell from **8.24 to 5.75 ms**. Peak sampled draw calls fell from **221 to 217**, and peak sampled vertex memory fell from **2.34 to 2.29 MB**. The highest CPU render sample rose from **18.08 to 31.87 ms**. These measurements describe a short debug run on one handset. [Stage 1.4 renderer samples](../build/campus-stage-14/evidence/after-timings.json) · [Stage 1.5 renderer samples](../build/campus-stage-15/evidence/after-timings.json)

## Field verification and navigation readiness

The ten walkway traces cover about **569 m** of visible pavement and the five road traces about **1,069 m**. The dataset gives the next stage route-planning inputs for field inspection and a stable destination catalog. Production contains **zero verified entrances, pedestrian nodes or edges**. Confirm door thresholds and public access, walk connectivity and crossings, stairs, ramps and gradients, accessible routes, parking designations, secondary-gate operations and the official campus boundary. Current use of the sports surfaces and the names and limits of uncorroborated buildings, including the English School wings, Khoury and the roof candidate beside Humanities, also require confirmation. The CAD fit, imagery and roof heights support a visual map. Independent horizontal control and the project’s vertical datum remain unverified. [Source limitations](campus-stage-1.md#source-reconciliation) · [Reviewed fringe roofs and gate evidence](campus-stage-1-4.md)
