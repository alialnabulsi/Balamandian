# Campus walking routes and coverage

Dataset revision: 2026-12-01-stage2-1

The Map tab has one searchable From/To planner and a foreground GPS navigation flow. The campus export has mapped approaches for **19 of 56 catalog destinations** and supports **142 ordered place-to-place previews**. Live guidance requires a connected route with field-confirmed edges and an arrival point. **The current campus export has zero field-confirmed routes.** [Geographic data contract](../assets/maps/campus/README.md)

## Geographic coverage

| Measure | Stage 2 | Stage 2.1 |
| --- | ---: | ---: |
| Pedestrian nodes | 32 | 46 |
| Pedestrian edges | 32 | 46 |
| Sum of mapped edge lengths | 1,206 m | 1,480 m |
| Outdoor approaches | 18 | 24 |
| Catalog destinations with mapped approaches | 14 / 56 | 19 / 56 |
| Connected areas | 4 | 4 |
| Field-confirmed public doors | 0 | 0 |

The four areas contain 28 nodes in the upper academic core, 13 around the lower track and east apron, three at the west garage and bays, and two at southwest parking. Southwest parking can be previewed from a matched GPS fix or selected point within its apron. Eighteen destinations connect to another catalog destination. The expansion adds approaches to Humanities, the Northwest Engineering Building, North Engineering Hall, the North Campus Light-roof Structure and Green Field. Gymnasium gets a second approach from the west court via mapped stairs. Main Gate to Humanities is about 307 m, to Northwest Engineering 244 m, to North Engineering Hall 366 m, and to the Light-roof Structure 349 m. The lower track reaches Green Field through the paved south apron. The northern drive is marked as a shared road with provisional access.
The registered CAD, accepted GeoPackage and 2025 Pix4D orthomosaic located the visible pavement and stairs. The DSM, DTM and LAS neighborhoods supported the terrain review. The north road samples have only 3–10 cm between the 10th and 90th LAS height percentiles. The field approach samples cluster around 351.56 m. The east passage rises from 349.19 m to a mapped surface at 354.61 m before returning to roughly 349.84 m. The Library–track break remains about 3.2 m. Both proposed cross-level links stay in the review layer. Heights are in the Pix4D project datum. Imagery and photogrammetry are credited to the UOB GIS Center, Ali Ahmad Al Nabulsi and Mohammad Hani Abou Naasse.
The projected master keeps the graph, walkable polygons, obstacles, held links and survey points. QA checked GeoPackage integrity, endpoint alignment, valid line geometry, duplicate edges, crossings, mapped walls, grade breaks and 52 inferred tree-stem clearances. It found zero building overlap and zero unreviewed road-centerline crossings. Five contacts with the mapped eastern road have explicit shared-road attribution. The published routes use continuous geometry with round joins, round caps and casing. Route distance and progress use the same deduplicated line. The accepted Stage 1.5 building shapes, vegetation, surfaces and catalog locations are preserved. · [Reproduction commands](../tool/campus_stage1/README.md)

## Planning and navigation

From accepts Your location, a searchable campus place or a point on the map. To searches the entire catalog, including places with no mapped approach. Selecting valid endpoints automatically precomputes a route over the best reachable departure and arrival. Two place endpoints can be swapped. Distinct routes to the selected approach are available where the graph supports them. Avoid stairs and Prefer pedestrian paths are in Walking preferences.

Start navigation uses foreground precise permission and a fix no more than 20 seconds old with reported accuracy of 25 m or better. It offers to route from the current position when the fix is away from the chosen origin. The router checks nearby eligible segments, competing levels, obstacles and field approval. Active guidance shows the next instruction, distance to the maneuver, remaining walking time and distance, Recenter and End navigation. It handles sustained deviation by recalculating over eligible edges. Denied permission, disabled services, approximate or stale fixes and unmatched origins are surfaced in the UI.

Demo mode uses the same progress, camera, instructions and arrival logic with a simulated location stream. A floating play button appears after a valid preview in a non-release demo build. Pause, resume, speed and stop controls appear during the demo. Start a demo against the actual campus dataset with the local Mapbox config.

```powershell
flutter run --dart-define-from-file=config/mapbox.local.json --dart-define=MAP_DEMO_MODE=true
```

## Verification and performance

All 102 focused Flutter tests and the 21-test demo build run passed. Independent Dijkstra checks cover every ordered pair of graph nodes across four policies and every distinct ordered pair of catalog destinations. GPS origin checks sample a plaza, junction, mid-edge, lower track and both parking areas. The test suite covers route alternatives, separation by level, walls, poor fixes and disconnected routes. [Routing correctness tests](../test/domain/services/campus_production_routing_test.dart)
The Galaxy A54 granted precise Android foreground permission and delivered a fix from the actual Geolocator stream with reported accuracy of 20.3 m. A separate controlled test used injected fixes and temporary, in-memory approvals to exercise current-location and building previews, starting away from the selected origin, active guidance, Day and Night style reload, and arrival. Those approvals exist only in the test harness. The normal build measured 348 ms for initial dataset and ViewModel loading. Thirty route queries for the two track alternatives measured 1.31 ms median and 4.29 ms at the 95th percentile. The measured Mapbox CPU render median was 4.11 ms. These are Galaxy A54 debug measurements.
The separate demo build loaded the unmodified campus dataset in 548 ms. It exercised search, a building preview, track route alternatives, an unmapped destination, speed adjustment, pause and resume, and simulated arrival. Its median route query was 1.36 ms and its 95th percentile was 6.66 ms. Both Android runs used separate test packages.
## Field verification priorities

1. **Link the upper academic core and lower track.** Walk from the Library’s east plaza to the track north apron and trace the actual stair or ramp through the 3.2 m level change. Check the east passage from the north road toward Faculty Tower in both directions. Identify what the raised strip covers, whether the lower passage is continuous, and where doors, stairs and clearances sit. Review the separate approach beside the southern bleachers to Administration.
2. **Link Main Gate and the parking areas.** Locate the signed public walkway from the west garage apron and bays to the guarded gate, then verify the southwest parking connection. Record the road divider, curbs, crossing points, traffic directions and vehicle-only openings. The garage-to-southwest path has no established pedestrian crossing or sidewalk in the source imagery.
3. **Confirm core route and public thresholds.** Walk Main Gate, Library, Engineering, Zakhem and Administration, then verify each public door or outdoor arrival and the approaches that connect it. Record coordinates, level, clear width, steps, grade, gates and access hours. Repeat with ordinary phone GPS to assess whether matching distinguishes adjacent paths and separate levels.
4. **Verify northern and recreational access.** Confirm pedestrian permission on the shared north road, the Humanities and Gymnasium stairs, the west court, track access and the Green Field approach. Identify the public function and threshold of the lightly documented northern buildings before enabling live routes.
5. **Extend coverage to the unmapped catalog entries.** Of the 56 entries, 37 still lack a mapped approach, including the West Access Gate, Infirmary and many outlying buildings. Inventory signed public entrances and trace continuous routes into the four areas. Approve live segments and arrivals only with a dated field record or campus authority confirmation.
