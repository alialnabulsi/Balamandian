# Stage 2 · Outdoor pedestrian routing

**1 December 2026 · `feature/map-completion` · `2026-12-01-stage2`**

The production Map tab now supports walking previews and simulation on a **1.21 km** source-supported network. It reaches **14 of 56 catalog destinations** through **18 outdoor approaches**. Live guidance requires field-confirmed edges and an arrival point. The current export has **zero field-confirmed doors and zero live routes**. The accepted Stage 1.5 map, trees, buildings and catalog coordinates were preserved. [Stage 1.5 baseline](campus-stage-1-5.md) · [App data contract](../assets/maps/campus/README.md)

## Network and sources

The graph has **32 nodes and 32 edges** across four physically distinct components. These cover the upper academic core (16 nodes), lower track and east apron (11), west garage and bays (3), and southwest parking (2). Fourteen catalog destinations have a mapped approach. From the campus side of Main Gate, six other destinations are reachable within the upper component. Engineering has approaches in both the upper and lower components. Five links were retained for survey review. [All 56 destinations and Main Gate reachability](../build/campus-stage-2/evidence/destination-routing-coverage.csv) · [Graph statistics and approach IDs](../build/campus-stage-2/pedestrian-coverage.json)

The build uses the registered 2020 CAD plan, 2025 campus survey GeoJSON, Pix4D orthomosaic, DSM and DTM, and the accepted GeoPackage geometry. Review used full-resolution orthomosaic crops and 0.75 m LAS neighborhoods at selected approaches and grade changes. Sasaki corroborates the Library promenade. The university’s 2009 circulation policy identifies the pedestrian entrance gate and a separate vehicle-only exit. Its historical access terms need current confirmation. [Sasaki’s Library project](https://www.sasaki.com/projects/university-of-balamand-library-learning-center/) · [University circulation policy](https://www.balamand.edu.lb/CurrentStudents/StudentServices/Documents/StudentHousing/PoliciesRegulations.pdf#page=2) · [Point-cloud checks](../build/campus-stage-2/evidence/point-cloud-check.json)

Walkways, paved approaches, stairs, shared surfaces and the track lanes use explicit centerlines. The Library–Engineering plaza uses six visibility links contained inside traced paving after subtracting obstacles. The build constructs junctions in metres and exports WGS84 with matching node and edge endpoints, unique IDs and measured distances. It checks building and garden intersections, grade breaks, same-level crossings, mapped road centerlines, registered CAD wall candidates and clearance around nearby inferred tree centres. It screened 42 nearby tree centres and found zero footprint or road-centerline crossings on exported edges. Canopy spread remains visible on the map. Terrain slopes are endpoint estimates. [Geographic checks](../build/campus-stage-2/evidence/network-qa.json) · [Graph atlas over the orthomosaic](../build/campus-stage-2/evidence/campus-pedestrian-network.png)

The point cloud places the upper plaza near **354.4 m** and the lower track apron near **351.2 m** in the Pix4D project datum. The apparent across-plaza link crosses a grade break and stays in the survey layer. The south stands connection, west parking connection, gate-side vehicle crossing and north driveway also require access or level confirmation. The production export contains outdoor approach points where pavement and a connection are supported. Building centroids remain catalog pins. [Grade-break review](../build/campus-stage-2/evidence/track-step-levels.png) · [Projected GeoPackage](../build/campus-stage-2/uob-campus-stage1.gpkg) · [Reproduction](../tool/campus_stage1/README.md)

## Route verification

| Scenario | Source-supported result |
| --- | --- |
| Main Gate campus side → Library south promenade | 152 m |
| Main Gate campus side → Engineering west approach | 216 m |
| Engineering west approach → Administration east approach | 166 m |
| Library south promenade → Zakhem east approach | 73 m |
| Main Gate campus side → Administration east approach | 321 m |
| Track north apron → south lane bend | Two routes, 215 m and 245 m |
| Track north apron → Engineering stair landing candidate | 47 m. Avoid-stairs excludes this approach. The west Engineering approach is reachable separately from Main Gate. |
| Main Gate → lower track, Faculty Tower or Chemical Engineering | The plaza and lower apron lack a confirmed step or ramp link. |
| Main Gate → west parking areas | The pedestrian gate crossing and parking-to-campus connection require field confirmation. |
| West Access Gate, Infirmary and most outlying buildings | No resolved, connected outdoor approach in the available evidence. |

The planner handles mapped starts, map presses and GPS starts on matching paths. It supports shortest-distance and pedestrian-preferred modes, avoids mapped stairs on request, finds a reachable approach, and offers distinct alternatives to the chosen arrival point when available. The preferred mode applies nonnegative penalties to shared roads, crossings, stairs and steep grades. Accessibility remains unknown on the exported network. Live navigation, progress and recalculation were exercised with a synthetic test graph configured with confirmed access. Its GPS fixtures cover poor accuracy, sustained deviation, recalculation and arrival. A* was checked against a separate Dijkstra implementation across every ordered pair in the production graph under four policies. [Routing tests](../test/domain/services/campus_production_routing_test.dart) · [Live-flow test](../test/ui/map/campus_map_view_model_test.dart)

## Android and performance

The Galaxy A54 passed the four requested core previews, search and selection, route alternative selection, a physical map pan, simulation, arrival, and disconnected parking feedback. The preview status, duration and distance are visible above the planner form. The native map frames both routes during comparison. A separate test package preserved the installed app and its session. [Galaxy A54 test log](../build/campus-stage-2/evidence/native-test.log) · [Library route](../build/campus-stage-2/screenshots/gate-library-preview.png) · [Engineering route](../build/campus-stage-2/screenshots/gate-engineering-preview.png) · [Administration route](../build/campus-stage-2/screenshots/engineering-administration-preview.png) · [Zakhem route](../build/campus-stage-2/screenshots/library-zakhem-preview.png)

The isolated debug build loaded the complete campus bundle in **365 ms** on the Galaxy A54. Forty in-process two-option route calculations measured **0.83 ms** median and **4.78 ms** at the 95th percentile. Two Mapbox sample windows during the physical pan reported CPU render medians of **4.55–4.60 ms**, with a maximum sample of **7.72 ms**. The vectors, metadata and models grew by **47,417 bytes** from the committed Stage 1.5 baseline, or **4,912 bytes** when the assets are gzip-compressed individually. These are single-device debug measurements. [Native samples](../build/campus-stage-2/evidence/after-timings.json) · [Track alternatives](../build/campus-stage-2/screenshots/track-alternatives.png) · [Simulation](../build/campus-stage-2/screenshots/walk-simulation.png) · [Arrival](../build/campus-stage-2/screenshots/walk-arrival.png) · [Unreachable destination](../build/campus-stage-2/screenshots/unreachable-parking.png)

All **88 focused Flutter tests** passed. Production and fixture dataset validation and targeted Dart analysis passed. The GeoPackage passed integrity, endpoint, geometric clearance and route connectivity checks. The isolated test package was removed after verification. [Flutter checks](../build/campus-stage-2/evidence/focused-tests.log) · [Targeted analysis](../build/campus-stage-2/evidence/analysis.log) · [Production validation](../build/campus-stage-2/evidence/validate-campus.log) · [Fixture validation](../build/campus-stage-2/evidence/validate-fixtures.log) · [Asset sizes](../build/campus-stage-2/evidence/asset-impact.json) · [Device cleanup](../build/campus-stage-2/evidence/device-cleanup.txt)

## Field verification in walking order

1. **Main Gate and west parking.** Start at the parking structure’s south apron. Walk the signed pedestrian route to the guarded entrance. Record the vehicle-only exit, crossings, curb ramps, gates, operating hours and permit requirements. Confirm the West Access Gate’s current use.
2. **Main Gate to Library.** Walk the full promenade, record vehicle conflicts at the gate approach, and locate the two actual public door thresholds. Record step-free approaches, door operating hours and clear widths.
3. **Library to Engineering and the track.** Map the continuous stairs or ramp that connects the two levels. Record landings, levels, slopes, crossings, handrails and public access. Confirm Engineering’s west door and the stair landing at its south side. Walk the two track alternatives, inspect the southern stands, and check track access hours.
4. **Engineering to Administration and Library to Zakhem.** Walk both preview routes, verify door thresholds and check passages for vehicles, walls, wheelchair access, and steps or elevation changes.
5. **Outlying campus.** Survey northern driveway crossings, the secondary gates, parking connections, covered passages, dormitories and school access. Extend the inventory where campus authority and continuity are confirmed. Record a dated observation or photo, coordinates, level, gate or door type, access and measured slope and width for each proposed connection.

Each preview scenario in the table requires an actual campus walk before approval for live guidance. The handset tests exercise rendering and interactions outside campus. They do not establish field accuracy.
