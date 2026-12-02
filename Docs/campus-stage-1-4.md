# Campus environmental and geographic completion · Stage 1.4

The `2026-12-01-stage1-4` export preserves the Stage 1.3 building masks, section IDs and heights, corrected track and walkway traces, and all 1,840 tree positions. The existing pipeline regenerates the geographic files and both model assets from the reviewed inputs. [Reproduction workflow](../tool/campus_stage1/README.md) · [Stage 1.3 review](campus-stage-1-3.md) · [Export checks](../build/campus-stage-14/evidence/bundle-impact.json)

## Building silhouettes

The build regularizes ten app-owned footprints in metres with per-building tolerances. It removes narrow spikes and shallow recesses, uses straight joins on angular buildings and retains the Gymnasium’s curve. Geometry checks preserve component and courtyard counts and constrain the amount removed. The existing Mapbox extrusion remains the source for rendering, roof hits and teal selection. The 61 published sections and their heights are unchanged. [Section and geometry comparison](../build/campus-stage-14/evidence/geometry-comparison.json) · [Library architect’s reference](https://www.sasaki.com/projects/university-of-balamand-library-learning-center/)

| Rendered geometry | Before vertices | After vertices | Maximum outline change |
| --- | ---: | ---: | ---: |
| Library | 112 | 56 | 1.04 m |
| Faculty of Technology, three roof sections | 396 | 167 | 1.16 m |
| Gymnasium | 53 | 24 | 0.87 m |
| All app-owned extrusions | 909 | 487 | 1.55 m across the edited outlines |

The seven unresolved plan locations were checked individually against the 2024 aerial imagery and the prior live Standard inventory. They fall across vegetation or open ground and lack corroborating roof geometry. All seven stay searchable with approximate pins. The official Lady of Balamand High School name and abbreviation are searchable aliases for the two nearest confirmed school buildings. Individual wing names remain open. [Fringe imagery comparison](../build/campus-stage-14/evidence/fringe-evidence.png) · [School contact and location](https://english.lbhs.balamand.edu.lb/contact-02/)

## Vegetation and infrastructure

- **Vegetation.** An indexed 136-triangle, untextured canopy model uses the original crown sizes and local DSM-minus-DTM height measurements, with visual heights capped at 20 m. Instances share one asset and vary in rotation. Mapbox draws the models from zoom 17.8 in pitched views and uses circles from zoom 16.7 in top-down and more distant views. The canopy is a generic olive-toned visual representation. [Mapbox model layer](https://docs.mapbox.com/flutter/maps/examples/model_layer/)
- **Gates.** The Main Gate shelter is a 72-triangle architectural approximation. Its location and orientation follow Pix4D, and the university cover photograph corroborates the overhang and recessed frontage. The West Access Gate barrier appears in 2024 imagery at the OSM position. Its catalog pin is approximate and carries unverified access and operating status. [Gate orthomosaic](../build/campus-stage-14/evidence/gate-detail.png) · [University gate photograph](https://www.balamand.edu.lb/AboutUOB/Vice-President/Documents/SDG/2024_SDG12.pdf#page=1) · [West gate comparison](../build/campus-stage-14/evidence/satellite-west-gate.png)
- **Physical infrastructure.** The export adds the Gate West Drive, Library East Plaza Walk, West Approach Parking Bays, Library West Garden and visible Engineering Plaza Steps. The athletics track and green field remain mapped. Ramp classification, additional court extents, retaining-wall alignment, and building door thresholds remain unconfirmed. The Engineering steps represent visible treads. Entrance and routing collections are empty. [Engineering orthomosaic](../build/campus-stage-14/evidence/engineering-detail.png) · [Parking orthomosaic](../build/campus-stage-14/evidence/parking-detail-grid.png)
- **Terrain.** The Pix4D DTM covers a 507 × 511 m rectangle with about 63% valid samples in the review grid. The central 96% of valid values spans approximately 306–368 m in the project datum. Mapbox Terrain-DEM supports broader elevation coverage at lower source resolution and draws on mixed vertical datums. The map retains relative roof and canopy heights pending a checked vertical tie and edge transition. [DTM measurements](../build/campus-stage-14/evidence/terrain-assessment.json) · [Mapbox Terrain-DEM](https://docs.mapbox.com/data/tilesets/reference/mapbox-terrain-dem-v1/)

The production export contains **49 building footprints, 61 roof sections, 56 destinations and 1,867 site features**. The site total includes 1,840 trees, five roads, ten walks, two parking areas, two sports surfaces, four greenspace areas, one stair area and three gate records. Geographic and model assets grew from **729,107 to 884,066 bytes**, an increase of about **151 KiB**. The two reusable GLBs account for about **24 KiB**. [Bundle measurements](../build/campus-stage-14/evidence/bundle-impact.json)

## Galaxy A54 verification

The isolated Android build passed Library search, a device tap on the Technology roof, Gymnasium selection, model and circle visibility in close 3D, 2D and distant views, Day/Night, and style reload. Controls use the existing map screen. The original app was restored to the foreground after testing. The first non-indexed model prototype crashed inside the native SDK. The final indexed meshes rendered in two successful device runs. [Device log](../build/campus-stage-14/evidence/native-test.log)

The same 3.5-second camera sweep produced six native timing windows per build. The median of the CPU render medians rose from **7.05 to 8.24 ms**. Peak draw calls in those windows rose from **178 to 221**, while sampled peak vertex memory fell from **2.57 to 2.34 MB**. These are Mapbox renderer samples from one debug handset. [Before timings](../build/campus-stage-14/evidence/before-timings.json) · [After timings](../build/campus-stage-14/evidence/after-timings.json)

| Native view | Stage 1.3 | Stage 1.4 |
| --- | --- | --- |
| Library | [Before](../build/campus-stage-14/screenshots/before-library-3d.png) | [After](../build/campus-stage-14/screenshots/after-library-3d.png) |
| Faculty of Technology | [Before](../build/campus-stage-14/screenshots/before-technology-3d.png) | [After](../build/campus-stage-14/screenshots/after-technology-3d.png) |
| Gymnasium | [Before](../build/campus-stage-14/screenshots/before-gymnasium-3d.png) | [After](../build/campus-stage-14/screenshots/after-gymnasium-3d.png) |
| Canopy and campus core | [Before 3D](../build/campus-stage-14/screenshots/before-core-3d.png) | [Day 3D](../build/campus-stage-14/screenshots/after-core-3d.png) · [2D](../build/campus-stage-14/screenshots/after-core-2d.png) · [Distant](../build/campus-stage-14/screenshots/after-far-3d.png) · [Night](../build/campus-stage-14/screenshots/after-core-night.png) |
| Gates and infrastructure | [Before Main Gate](../build/campus-stage-14/screenshots/before-gate-3d.png) | [Main Gate shelter](../build/campus-stage-14/screenshots/after-gate-3d.png) · [West gate](../build/campus-stage-14/screenshots/after-west-gate.png) · [Athletics and approaches](../build/campus-stage-14/screenshots/after-infrastructure.png) |

All 63 focused Flutter tests passed. Production and fixture dataset validation passed. Targeted Dart analysis was clean. The eight approved clip geometries match Stage 1.3, and the export check found only sub-0.11 m² rounding slivers along shared section edges. [Focused tests](../build/campus-stage-14/evidence/focused-tests.log) · [Targeted analysis](../build/campus-stage-14/evidence/analysis.log) · [Production validation](../build/campus-stage-14/evidence/validate-campus.log) · [Fixture validation](../build/campus-stage-14/evidence/validate-fixtures.log)
