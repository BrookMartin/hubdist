# hubdist

`hubdist` is a Stata command. For every 5-digit ZIP code (or ZCTA) in the United States, it finds the road distance and drive time to the nearest **hub** facility. You decide what counts as a hub: high-intensity surgical hospitals, Level I trauma centres, cardiac centres, or any other list.

It ships with everything needed to run out of the box:
- the national ZCTA-to-ZCTA drive-time matrix of Hu et al. (2020) - see reference and source below;
- ZCTA centroids;
- a ZIP-level area file with rurality (RUCA), area deprivation (ADI, SDI), ACS income, poverty, education and health insurance, and elevation;
- an AHA hospital file (FY2023), so hospital hubs come with their characteristics.

Typical uses are distance-based instrumental variables (distance to a high-intensity hospital as an instrument for treatment) and distance-to-care covariates.

## Install

```stata
net install hubdist, from("https://raw.githubusercontent.com/BrookMartin/hubdist/main/") replace
hubdist_setup          // once: downloads the drive-time matrix and area files (about 2 GB)
help hubdist
```

`hubdist_setup` saves the data in `hubdist_data` inside your PERSONAL ado folder, and `hubdist` finds them there automatically. To use a shared drive instead, run `hubdist_setup, dir("S:/shared/hubdist_data")`. If your network blocks the download, download the files by hand from the [data release](https://github.com/BrookMartin/hubdist/releases/tag/data-v2) and run `hubdist_setup, from("folder with the files")`.

To build the matrix from the authors' original archive on [Figshare](https://doi.org/10.6084/m9.figshare.31719763) instead, run `hubdist_setup, source(figshare)`. If you downloaded the archive yourself, run `hubdist_setup, hufile("path to the .zip or its folder")`. This route is slower: the archive is about 2 GB, and its CSV files have to be imported.

To update the code, run `adoupdate hubdist, update`. Version 0.6 adds elevation and ACS covariates to the data: after updating the code, run `hubdist_setup, replace` once to download the new files.

## Quick start

For hospital hubs, all you need is a file with one variable: the hospitals' CMS Certification Numbers (`ccn`).

```stata
hubdist, hubs(my_ccns.dta) saving(dist_hubs.dta, replace)
```

Each hospital's location and its AHA characteristics come from the installed hospital file. The result has one row per ZIP code with:
- `hub_dist` (miles), `hub_time` (minutes), and `hub_id`, the nearest hub;
- that hub's characteristics: `hub_bsc` (bed size), `hub_teach_aamc`, `hub_trauma`, `hub_cbsa3`, `hub_servre`, `hub_anyrobo` and the rest of the hospital file, plus any variables of your own;
- RUCA, ADI, SDI, census division and the ACS covariates (`acs_inc`, `acs_pov`, `acs_lths`, `acs_ba`, `acs_unins`) for the ZIP;
- elevation in feet of the patient's ZIP (`elev_ft`, at its ZCTA centroid) and of the nearest hub (`hub_elev_ft`, at the hospital's own location; `hub_elev_src` says if a ZCTA centroid stood in).

It is ready to merge to patient records:

```stata
use patients, clear
merge m:1 zip5 using dist_cardiac.dta, keep(master match)
```

Ranked hubs work the same way. This example uses a file of CCNs with an intensity score. In one pass it takes the top 20% and top 10% by the score, excludes children's hospitals before ranking (`servre` comes from the hospital file), adds the differential distance to the nearest general hospital, and gives straight-line estimates beyond 6 hours:

```stata
hubdist, hubs(intensity.dta) rank(intensity) top(0.2 0.1) restrict(servre != 3) ///
    anyhosp(installed) anyif(genmedsurg == 1) beyond(line) saving(hubiv_zip.dta, replace)
```

All hospitals with a given characteristic can be hubs too, for example distance to the nearest Level I or II trauma centre:

```stata
hubdist, hubs(installed) hubif(inlist(trauma, 1, 2)) prefix(trauma)
```

Facilities that are not hospitals (clinics, imaging centres) can be given by ZIP code: `hubdist, hubs(clinics.dta) hubid(id)`, with a `zip5` variable in the file.

## Features

- **Two ways to define hubs**
  - A list you supply: every row of `hubs()`, or the rows chosen by `hubif()`.
  - A ranked list: `rank(score) top(0.2 0.1)`. Ties at the cut-off count as hubs. Optionally rank `within()` regions, or use `lowbetter` when a lower score means more intense.
- **Hospital characteristics by default:** hospitals given by CCN get their AHA characteristics and location from the installed hospital file. The characteristics can be used in `restrict()`, `hubif()` and `rank()`, and are returned for the nearest hub. Use `nohospchars` to turn this off, or `hospfile()` to use another hospital file.
- **Hubs by CCN, ZIP or ZCTA:** give facilities by CCN, by 5-digit ZIP code, or by matrix ZCTA.
- **Exclusions:** `restrict()` removes facilities (for example children's hospitals) before ranking, so they don't move the cut-off.
- **Hub characteristics:** every variable in the hub file is returned for the nearest hub.
- **Differential distance:** `anyhosp()` adds the distance to the nearest facility of any kind, and the nearest hub minus the nearest facility (McClellan, McNeil and Newhouse 1994).
- **Beyond the matrix:** `beyond(line)` gives a calibrated straight-line estimate for origins with no hub within 6 hours.
- **Results by ZIP:** results come by ZIP, with area covariates, by default. Use `nozips` for results by ZCTA.
- **Replaceable defaults:** your own matrix (`using`), coordinates (`coords()`) or area file (`zips()`) replace the installed ones.
- **Memory:** the matrix is read in chunks, so the national matrix runs on an ordinary computer.

## Included data

`hubdist_setup` downloads these files from the [data release](https://github.com/BrookMartin/hubdist/releases/tag/data-v2):

| File | Contents | Source |
|---|---|---|
| `hubdist_matrix_1.dta`, `hubdist_matrix_2.dta` | ZCTA-to-ZCTA road distance (miles) and drive time (minutes) for 123,013,582 pairs within 6 hours | Hu et al. (2020) |
| `zcta_coords.dta` | ZCTA centroids, with their elevation (`elev_ft`, feet) | SimpleMaps; Copernicus DEM via Open-Meteo |
| `area_zip.dta` | One row per 5-digit ZIP: ZCTA, ZCTA in the matrix, RUCA 2020 (primary, secondary, 4 groups), ADI, SDI, census division, elevation; from the ACS 2020–2024 by ZCTA: median household income (`acs_inc`), % below poverty (`acs_pov`), % of adults 25+ without a high school diploma (`acs_lths`) and with a bachelor's degree or more (`acs_ba`), % uninsured (`acs_unins`), population (`acs_pop`) | SimpleMaps; USDA ERS; Neighborhood Atlas; Robert Graham Center; U.S. Census Bureau; Copernicus DEM |
| `adi_zip.dta` | ADI by ZIP, with its coverage | Neighborhood Atlas; HUD-USPS crosswalk |
| `hospitals_aha2023.dta` | One row per CCN (5,903 hospitals): name, location, elevation at the hospital's location (`elev_ft`), matrix ZCTA, service, ownership, bed size, teaching, trauma level, critical access, sole community provider, orthopaedic and robotic services, volumes, payer mix, CBSA type, census division | AHA Annual Survey Database FY2023 |
| `raw/` (option `raw`) | The source files | as above |

**Terms of use.** The drive-time matrix, the AHA hospital data and the ADI are redistributed with the permission of their owners. Every data source keeps its own terms, and this repository's MIT License does not cover the data. Before using the data, read each source's terms and obtain your own access where the source requires it. For example, register with the [Neighborhood Atlas](https://www.neighborhoodatlas.medicine.wisc.edu/) to use the ADI. Cite each source you use (see [Data sources](#data-sources)).

### Rebuilding the data (`prep/`, `build/`)

The programs that built the included files are in the repository. Set `global DATA` at the top of each one to a folder with `raw/` and `derived/` subfolders. Run them in this order:

1. `prep/aha_hospital_prep.do`: AHA Annual Survey (FY2023 layout, .csv or .xlsx) → hospital file, one row per CCN, with characteristics.
2. `prep/adi_zip_prep.do`: block-group ADI → tract → 5-digit ZIP, weighted by HUD residential address shares.
3. `prep/acs_zcta_prep.do`: ACS 2020–2024 income, poverty, education and uninsured by ZCTA, from the Census Data API (needs a free [API key](https://api.census.gov/data/key_signup.html)).
4. `prep/elev_zcta_prep.do`: elevation of every ZCTA centroid (patients) and of every hospital at its latitude and longitude (hubs), from the Copernicus DEM through the Open-Meteo Elevation API (no key; about 400 requests).
5. `prep/area_zip_prep.do`: ZIP → ZCTA crosswalk with RUCA, ADI, SDI, ACS covariates, elevation and census division.
6. `build/hubdist_build_data.do` (maintainer): zips the matrix, adds each ZIP's and each hospital's matrix ZCTA, and writes the release files.

## Testing

`test/hubdist_test_CO.do` runs 18 checks on a Colorado extract of the matrix:
- matrix distances against a brute-force minimum;
- within-ZCTA trips;
- straight-line estimates;
- chunk-size invariance;
- `hubif()`, `rank()`/`top()`, `within()`, `lowbetter` and `restrict()`, each against a hand-built hub list;
- results by ZIP;
- facilities given by ZIP code;
- hospitals given by CCN alone;
- patient elevations at the ZIP centroid and hub elevations at the hub's location;
- ACS covariates and elevations in the installed data.

## Citation

If you use `hubdist`, please cite:

> Martin BI. hubdist: Stata module to compute road distance and drive time to the nearest hub facility. Version 0.6.0. 2026. https://github.com/BrookMartin/hubdist

Please also cite the drive-time matrix and each data source you use.

## Data sources

**Drive-time matrix.** Hu Y, Wang C, Li R, Wang F. Estimating a large drive time matrix between ZIP codes in the United States: a differential sampling approach. *Journal of Transport Geography* 2020;86:102770. https://doi.org/10.1016/j.jtrangeo.2020.102770 (open-access author manuscript: [PMC7363032](https://pmc.ncbi.nlm.nih.gov/articles/PMC7363032/)). Original data, ArcGIS toolkit and user guide: https://github.com/spatialnetslab/us-zip-drive-time-matrix (download: https://doi.org/10.6084/m9.figshare.31719763). Redistributed here, converted to Stata format, with the authors' permission.

**ADI.** University of Wisconsin School of Medicine and Public Health. 2024 Area Deprivation Index. Downloaded from https://www.neighborhoodatlas.medicine.wisc.edu/. Kind AJH, Buckingham W. Making neighborhood disadvantage metrics accessible: the Neighborhood Atlas. *N Engl J Med* 2018;378:2456–2458. https://doi.org/10.1056/NEJMp1802313. Redistributed with permission of the University of Wisconsin–Madison.

**RUCA.** U.S. Department of Agriculture, Economic Research Service. 2020 Rural-Urban Commuting Area (RUCA) Codes, ZIP code file. https://www.ers.usda.gov/data-products/rural-urban-commuting-area-codes

**SDI.** Robert Graham Center. Social Deprivation Index (SDI), 2022 (ACS 2018–2022), ZCTA level. https://www.graham-center.org/maps-data-tools/social-deprivation-index. Butler DC, Petterson S, Phillips RL, Bazemore AW. Measures of social deprivation that predict health care access and need within a rational area of primary care service delivery. *Health Serv Res* 2013;48(2 Pt 1):539–559. https://doi.org/10.1111/j.1475-6773.2012.01449.x

**ACS.** U.S. Census Bureau. American Community Survey 2020–2024 5-year estimates, ZCTA level, tables B01003, B19013, S1501, S1701 and S2701. Census Data API. https://www.census.gov/data/developers/data-sets/acs-5year.html

**Elevation.** Copernicus DEM GLO-90, produced using Copernicus WorldDEM-90 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA; all rights reserved. Retrieved through the [Open-Meteo](https://open-meteo.com) Elevation API (CC BY 4.0).

**HUD-USPS crosswalk.** U.S. Department of Housing and Urban Development, Office of Policy Development and Research. HUD-USPS ZIP Code Crosswalk Files, ZIP–tract, Q4 2023. https://www.huduser.gov/portal/datasets/usps_crosswalk.html

**ZIP codes.** SimpleMaps. US ZIP Codes Database. https://simplemaps.com/data/us-zips

**Hospitals.** American Hospital Association. AHA Annual Survey Database, Fiscal Year 2023. https://www.ahadata.com/aha-annual-survey-database. Redistributed with permission of the AHA.

**Differential distance.** McClellan M, McNeil BJ, Newhouse JP. Does more intensive treatment of acute myocardial infarction in the elderly reduce mortality? Analysis using instrumental variables. *JAMA* 1994;272(11):859–866.

## License

The code is released under the MIT License (see [LICENSE](LICENSE)). The included data are not covered by it; each source keeps its own terms and users need to obtain appropriate licenses (see [Included data](#included-data)).

## Author

Brook I. Martin
