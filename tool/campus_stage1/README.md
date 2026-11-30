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

The DTM and downsampled DSM used for tree checks ship with the audited Pix4D project. The full-resolution DSM is sampled at building interiors and the DTM is sampled beside the footprints. Derived geometry previews use the existing Pix4D preview and the same projected affine. None of these rasters is bundled into Flutter. The source notice requests attribution to the UOB GIS Center, Ali Ahmad Al Nabulsi and Mohammad Hani Abou Naasse. Confirm permissions before distributing derivatives.
