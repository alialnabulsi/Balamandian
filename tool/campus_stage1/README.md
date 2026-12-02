# Stage 1 geographic data build

The pipeline reads the CAD, GeoJSON and Pix4D originals and writes derived evidence into `build/campus-stage-1/`. It can run independently of Flutter. The released app assets are the WGS 84 export under `assets/maps/campus/`. The GeoPackage master stays outside the Flutter asset bundle. See [the implementation report](../../Docs/campus-stage-1.md) for sources and verification.

## Reproduce the export on Windows

Run from the repository root. Set the inputs to the original acquired files. Python 3.13 was used for this build.

```powershell
$work = 'build/campus-stage-1'
$evidence = "$work/evidence"
$cad = 'C:/Users/user/Desktop/Senior/Map/Balamand_Mass_Plan_2020.dxf'
$survey = 'C:/Users/user/Desktop/uob_campus_survey_2025.geojson'
$hand = 'C:/Users/user/Downloads/Project-2026-11-17T03_44_31.412Z.geojson'
$pix4d = 'C:/Users/user/Desktop/Balamand/UNI'
python -m venv "$work/python"
$python = "$work/python/Scripts/python.exe"
& $python -m pip install -r tool/campus_stage1/requirements.txt
& $python tool/campus_stage1/extract_cad.py $cad "$evidence/cad-extract.json"
& $python tool/campus_stage1/register_cad.py "$evidence/cad-extract.json" "$evidence/cad-registration.json"
```

Reuse the local `mapbox-building-comparison.json` evidence for the reviewed revision. To refresh it, use an ignored public-token defines file. Tile data is compared in memory and only overlap and height metrics are written. A later Mapbox snapshot may produce different decisions. Omitting the comparison causes the build to preserve the basemap for unresolved buildings.

```powershell
& $python tool/campus_stage1/compare_mapbox.py $survey config/mapbox.local.json "$evidence/mapbox-building-comparison.json"
& $python tool/campus_stage1/build_dataset.py --survey $survey --hand $hand --cad "$evidence/cad-extract.json" --registration "$evidence/cad-registration.json" --pix4d $pix4d --mapbox "$evidence/mapbox-building-comparison.json" --assets "$work/export" --output $work
& $python tool/campus_stage1/render_comparison.py "$work/uob-campus-stage1.gpkg" "$pix4d/1_initial/report/html/orthomosaic_preview.png" "$evidence/geographic-comparison.png"
dart tool/validate_campus.dart "$work/export"
```

Review the decision CSV, overlap residuals and visual comparisons before copying the complete export into `assets/maps/campus/`. Keep the matched controls in `register_cad.py` and manual surface traces and name overrides in `curation.json` under source control when they are revised. Changes to authoring sources require a new dataset revision and a fresh same-area comparison. Geometry candidates that fail checks stay in the master or unresolved report.

Stage 1.3 adds reviewed clip extents, imagery-checked roof corrections and footprint matching overrides to `curation.json`. The extra clip extents use EPSG:32636. Roof corrections use WGS 84 longitude and latitude. The build retains the original candidate geometries in the master and applies the reviewed corrections only to the published layers. [Stage 1.3 review](../../Docs/campus-stage-1-3.md)

Stage 1.4 uses per-building metre tolerances and join styles to refine selected owned extrusions. The export retains the original masks, roof section IDs and heights. The same command produces the two mobile GLB meshes, authored infrastructure traces and ground-relative tree dimensions. Recent sources are listed in the [Stage 1.4 report](../../Docs/campus-stage-1-4.md).

Stage 1.5 uses `straight_wall_tolerances_m` to simplify six angular buildings after generating the site surfaces. The Technology roof sections are simplified together as an edge-matched coverage. The build checks section and footprint topology, shared seams, neighboring footprints, symmetric difference and boundary displacement. The mobile export retains the accepted catalog coordinates, surface traces, masks and canopy dimensions. [Stage 1.5 report](../../Docs/campus-stage-1-5.md)

The Stage 2.1 outdoor graph uses `--pedestrian tool/campus_stage1/pedestrian_curation.json`. Use a separate output directory to retain your base geographic evidence. The curation paths are measured on the same registered Pix4D preview grid. Graph edges, arrival points and the plaza visibility links are constructed in EPSG:32636. The build checks roof, garden, grade-break and inferred tree stem clearance before exporting WGS84 routing collections.

```powershell
$stage2 = 'build/campus-stage-21'
& $python tool/campus_stage1/build_dataset.py --survey $survey --hand $hand --cad "$evidence/cad-extract.json" --registration "$evidence/cad-registration.json" --pix4d $pix4d --mapbox "$evidence/mapbox-building-comparison.json" --pedestrian tool/campus_stage1/pedestrian_curation.json --assets "$stage2/export" --output $stage2
& $python tool/campus_stage1/pedestrian_qa.py "$stage2/uob-campus-stage1.gpkg" "$pix4d/1_initial/report/html/orthomosaic_preview.png" "$stage2/evidence"
dart tool/validate_campus.dart "$stage2/export"
```

The GeoPackage keeps the routeable network, plaza, grade-break, excluded links and survey points. The QA command emits the network atlas, obstacle checks, per-destination coverage, and separate preview and field-confirmed reachability matrices. [Stage 2.1 report](../../Docs/campus-stage-2-1.md)

After field verification, record `verification: field_confirmed` and the dated evidence in `source` on a path or walkable area. Record a surveyed lateral GPS tolerance in `snap_radius_m` where the field record supports it. An arrival can carry the same verification and source in a sixth object in its curation row, with optional `accessibility` and `restricted` fields. Set the arrival kind to `door` for a confirmed threshold. Use the field-confirmed reachability matrix to check the effect of approvals.

The DTM and downsampled DSM used for tree checks ship with the audited Pix4D project. The full-resolution DSM is sampled at building interiors and the DTM is sampled beside the footprints. Derived geometry previews use the existing Pix4D preview and the same projected affine. None of these rasters is bundled into Flutter. The source notice requests attribution to the UOB GIS Center, Ali Ahmad Al Nabulsi and Mohammad Hani Abou Naasse. Confirm permissions before distributing derivatives.
