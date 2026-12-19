*==============================================================================
* hubdist_build_data.do
* Version: 19 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
*
* MAINTAINER ONLY. Builds the data files that hubdist_setup downloads, ready to
* attach to the GitHub release named in hubdist_setup (tag data-v2):
*
*   hubdist_matrix_1.zip   Hu et al. (2020) drive-time matrix, 0-3 hours
*   hubdist_matrix_2.zip   Hu et al. (2020) drive-time matrix, 3-6 hours
*                          (each: ozcta dzcta esttime estdist; zipped, under 2 GiB)
*   zcta_coords.dta        ZCTA centroids (SimpleMaps): zcta lat lon, and the
*                          centroid's elevation elev_ft (Copernicus DEM GLO-90)
*   area_zip.dta           one row per 5-digit ZIP: ZIP-to-ZCTA crosswalk, the
*                          ZIP's ZCTA in the matrix (zcta_m), RUCA 2020, ADI, SDI,
*                          ACS income, poverty, education and uninsured, elevation,
*                          census division
*   adi_zip.dta            ADI summarised to 5-digit ZIP
*   hospitals_aha2023.dta  AHA FY2023 hospital file, one row per CCN, with each
*                          hospital's ZCTA in the matrix (hzcta_m) and the
*                          elevation at its location (elev_ft)
*   hubdist_raw.zip        the source files, for users who want to rebuild
*
* Run the prep programs first (aha_hospital_prep, adi_zip_prep, acs_zcta_prep,
* elev_zcta_prep, then area_zip_prep): this program reads their outputs from
* $DATA/derived.
*==============================================================================
version 16
clear all
set more off

global DATA    "C:\Users\Brook\Desktop\GitHub\hubdist_public"                   // raw/ and derived/, as in prep/
* Hu et al. files: https://github.com/spatialnetslab/us-zip-drive-time-matrix
*   (download https://doi.org/10.6084/m9.figshare.31719763; check the CSV names in the archive)
global OD1     "$DATA/raw/NA_OD_0-3hours.csv"              // Hu et al. Level 1 file
global OD2     "$DATA/raw/NA_OD_3-6hours.csv"              // Hu et al. Level 2 file
global ZIPFILE "$DATA/raw/uszips.csv"
global RAWFILES `" "AHA_2023.csv" "uszips.csv" "RUCA-codes-2020-zipcode.csv" "adi2024.dta" "xl_sdi_zcta_2022.csv" "ZIP-TRACT_122023.xlsx" "acs5_2024_detailed.json" "acs5_2024_subject.json" "'
global OUT     "$DATA/release"                             // release assets are written here
global ELEVFILE "$DATA/derived/elev_zcta.dta"               // from elev_zcta_prep.do ("" to leave out)
global ELEVHOSP "$DATA/derived/elev_hosp.dta"               // from elev_zcta_prep.do ("" to leave out)
global MAXSNAP 10                                          // miles, ZIP ZCTA to nearest matrix ZCTA

capture mkdir "$OUT"
local home `"`c(pwd)'"'

* ---- 1. the matrix, as two files ------------------------------------------------------------
local k 0
foreach f in "$OD1" "$OD2" {
    local ++k
    di as res _n "Importing `f'"
    import delimited using "`f'", varnames(1) case(lower) clear
    confirm numeric variable ozcta dzcta esttime estdist
    keep ozcta dzcta esttime estdist
    recast long ozcta dzcta
    format ozcta dzcta %05.0f
    label variable ozcta   "Origin ZCTA"
    label variable dzcta   "Destination ZCTA"
    label variable esttime "Estimated drive time (minutes)"
    label variable estdist "Estimated road distance (miles)"
    label data "Hu Y, Wang C, Li R, Wang F. J Transp Geogr 2020;86:102770 (part `k' of 2)"
    compress
    di as txt "rows: " %15.0fc _N
    local n`k' = _N
    save "$OUT/hubdist_matrix_`k'.dta", replace
    quietly cd "$OUT"
    zipfile hubdist_matrix_`k'.dta, saving(hubdist_matrix_`k'.zip, replace)
    checksum hubdist_matrix_`k'.zip
    di as txt "hubdist_matrix_`k'.zip: " %15.0fc r(filelen) " bytes"
    assert r(filelen) < 2^31 - 1                           // GitHub release limit: 2 GiB a file
    quietly cd `"`home'"'
}
di as res "matrix rows, both parts: " %15.0fc `n1' + `n2'

* ---- 2. the ZCTAs in the matrix (origins) ----------------------------------------------------
tempfile mz
use ozcta using "$OUT/hubdist_matrix_1.dta", clear
quietly duplicates drop
save `mz'
use ozcta using "$OUT/hubdist_matrix_2.dta", clear
quietly duplicates drop
append using `mz'
quietly duplicates drop
rename ozcta zcta
save `mz', replace
di as txt "origin ZCTAs in the matrix: " _N

* ---- 3. ZCTA coordinates ----------------------------------------------------------------------
import delimited using "$ZIPFILE", varnames(1) stringcols(1 7) clear
keep if zcta == "TRUE"
gen long zcta5 = real(zip)                                 // "zcta" is the TRUE/FALSE flag
keep zcta5 lat lng
rename (zcta5 lng) (zcta lon)
format zcta %05.0f
label variable zcta "ZCTA"
label variable lat  "Latitude (decimal degrees)"
label variable lon  "Longitude (decimal degrees)"
label data "ZCTA centroids. Source: SimpleMaps US ZIP Codes Database, https://simplemaps.com/data/us-zips"
if "$ELEVFILE" != "" {
    merge 1:1 zcta using "$ELEVFILE", keep(master match) keepusing(elev_ft) nogen
    label variable elev_ft "Elevation at the ZCTA centroid, feet (Copernicus DEM GLO-90)"
    count if missing(elev_ft)
    di as txt "ZCTA centroids without an elevation: " r(N)
    label data "ZCTA centroids (SimpleMaps) and their elevation (Copernicus DEM GLO-90, via Open-Meteo)"
    notes: Elevation: Copernicus DEM GLO-90, produced using Copernicus WorldDEM-90 (c) DLR e.V. 2010-2014 and (c) Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. Retrieved through the Open-Meteo Elevation API (https://open-meteo.com), CC BY 4.0.
}
compress
save "$OUT/zcta_coords.dta", replace
tempfile co
keep zcta lat lon
rename (zcta lat lon) (_z _lat _lon)
save `co'

* ---- 4. area_zip: add each ZIP's ZCTA in the matrix --------------------------------------------
use "$DATA/derived/area_zip.dta", clear
confirm variable zip5 zcta
capture drop _m_ruca_adi
capture drop zcta_m zcta_m_mi zcta_m_src
tempfile az mzz
save `az'
use `mz', clear
rename zcta _z
gen byte _in = 1
save `mzz'
use `az', clear
gen long _z = zcta
merge m:1 _z using `mzz', keep(master match) nogen
gen long  zcta_m     = zcta if _in == 1
gen double zcta_m_mi = 0    if _in == 1
* ZCTAs not in the matrix: nearest matrix ZCTA within $MAXSNAP miles
preserve
    keep if missing(_in) & !missing(_z)
    keep _z
    quietly duplicates drop
    merge 1:1 _z using `co', keep(match) nogen
    gen long _blk = ceil(_n / 50)
    tempfile um mo snap
    save `um'
    local nun = _N
    use `mzz', clear
    merge 1:1 _z using `co', keep(match) nogen
    rename (_z _lat _lon) (_mz _mlat _mlon)
    keep _mz _mlat _mlon
    save `mo'
    use `um', clear
    quietly summarize _blk
    local nb = cond(`nun', r(max), 0)
    local first 1
    gen long _mz = .
    gen double _mi = .
    keep _z _mz _mi
    save `snap', replace                                  // empty unless filled below
    forvalues b = 1/`nb' {
        use `um' if _blk == `b', clear
        cross using `mo'
        gen double _mi = 3958.8 * 2 * asin(sqrt(sin((_mlat - _lat) * _pi / 360)^2 + ///
            cos(_lat * _pi / 180) * cos(_mlat * _pi / 180) * sin((_mlon - _lon) * _pi / 360)^2))
        sort _z _mi
        quietly by _z: keep if _n == 1
        keep _z _mz _mi
        if !`first' append using `snap'
        save `snap', replace
        local first 0
    }
    use `snap', clear
    keep if _mi <= $MAXSNAP
    save `snap', replace
restore
merge m:1 _z using `snap', keep(master match) nogen
replace zcta_m    = _mz if missing(zcta_m) & !missing(_mz)
replace zcta_m_mi = _mi if missing(zcta_m_mi) & !missing(_mz)
gen byte zcta_m_src = cond(_in == 1, 1, cond(!missing(zcta_m), 2, 3))
label define zmsrc 1 "Own ZCTA in matrix" 2 "Nearest matrix ZCTA (within $MAXSNAP miles)" 3 "None", replace
label values zcta_m_src zmsrc
label variable zcta_m     "ZCTA in the drive-time matrix used for this ZIP"
label variable zcta_m_mi  "Miles from the ZIP's ZCTA to zcta_m"
label variable zcta_m_src "How zcta_m was assigned"
drop _z _in _mz _mi
format zcta zcta_m %05.0f
order zip5 zcta zcta_m zcta_m_src zcta_m_mi
tab zcta_m_src
label data "hubdist area file by 5-digit ZIP: SimpleMaps, USDA ERS RUCA 2020, Neighborhood Atlas ADI 2024, Robert Graham Center SDI 2022, ACS 2020-2024, Copernicus DEM"
notes: ZIP-to-ZCTA: SimpleMaps US ZIP Codes Database, https://simplemaps.com/data/us-zips
notes: RUCA: USDA ERS, 2020 Rural-Urban Commuting Area Codes (ZIP), https://www.ers.usda.gov/data-products/rural-urban-commuting-area-codes
notes: ADI: University of Wisconsin School of Medicine and Public Health. 2024 Area Deprivation Index. https://www.neighborhoodatlas.medicine.wisc.edu/ ; Kind AJH, Buckingham W. N Engl J Med 2018;378:2456-2458. Redistributed with permission.
notes: SDI: Robert Graham Center, Social Deprivation Index 2022 (ZCTA), https://www.graham-center.org/maps-data-tools/social-deprivation-index
notes: ACS (acs_*): U.S. Census Bureau, American Community Survey 5-year estimates 2020-2024, ZCTA level, Census Data API (tables B01003, B19013, S1501, S1701, S2701)
notes: Elevation (elev_ft): Copernicus DEM GLO-90 (c) DLR e.V. 2010-2014 and (c) Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA; via the Open-Meteo Elevation API (https://open-meteo.com), CC BY 4.0
compress
isid zip5
save "$OUT/area_zip.dta", replace

* ---- 4b. hospitals: each hospital's ZCTA in the matrix ------------------------------------------
*   own ZCTA (hzcta, from its ZIP) if it is in the matrix; else the nearest matrix ZCTA to
*   the hospital's latitude/longitude within $MAXSNAP miles (as in aha_hospital_prep.do)
use "$DATA/derived/hospitals_aha2023.dta", clear
confirm variable ccn hzcta lat lon
capture drop hzcta_m hzcta_src snap_mi
gen long _z = hzcta
merge m:1 _z using `mzz', keep(master match) nogen
gen long hzcta_m = hzcta if _in == 1
preserve
    keep if missing(_in) & !missing(lat, lon)
    keep ccn lat lon
    local nh = _N
    tempfile hn
    if `nh' {
        cross using `mo'
        gen double snap_mi = 3958.8 * 2 * asin(sqrt(sin((_mlat - lat) * _pi / 360)^2 + ///
            cos(lat * _pi / 180) * cos(_mlat * _pi / 180) * sin((_mlon - lon) * _pi / 360)^2))
        bysort ccn (snap_mi): keep if _n == 1
        keep ccn _mz snap_mi
    }
    else {
        gen long _mz = .
        gen double snap_mi = .
        keep ccn _mz snap_mi
    }
    save `hn'
restore
merge 1:1 ccn using `hn', keep(master match) nogen
gen byte hzcta_src = cond(_in == 1, 1, cond(snap_mi <= $MAXSNAP, 2, 3))
replace hzcta_m = _mz if hzcta_src == 2
label define hzsrc 1 "Own ZCTA in matrix" 2 "Moved to nearest matrix ZCTA" 3 "No matrix ZCTA within MAXSNAP", replace
label values hzcta_src hzsrc
label variable hzcta_m   "Hospital ZCTA in the drive-time matrix"
label variable hzcta_src "How hzcta_m was assigned"
label variable snap_mi   "Miles from hospital to the matrix ZCTA it was moved to"
drop _z _in _mz
format hzcta hzcta_m %05.0f
tab hzcta_src
if "$ELEVHOSP" != "" {
    capture drop elev_ft
    merge 1:1 ccn using "$ELEVHOSP", keep(master match) keepusing(elev_ft) nogen
    label variable elev_ft "Elevation at the hospital's location, feet (Copernicus DEM GLO-90)"
    count if missing(elev_ft)
    di as txt "hospitals without an elevation: " r(N)
    notes: Elevation (elev_ft): Copernicus DEM GLO-90 (c) DLR e.V. 2010-2014 and (c) Airbus Defence and Space GmbH 2014-2018, provided under COPERNICUS by the European Union and ESA; via the Open-Meteo Elevation API (https://open-meteo.com), CC BY 4.0
}
label data "AHA Annual Survey Database FY2023, by CCN (hubdist). Redistributed with permission of the AHA."
notes: American Hospital Association. AHA Annual Survey Database, Fiscal Year 2023. https://www.ahadata.com/aha-annual-survey-database . Redistributed with permission.
compress
isid ccn
save "$OUT/hospitals_aha2023.dta", replace

* ---- 5. adi_zip --------------------------------------------------------------------------------
use "$DATA/derived/adi_zip.dta", clear
label data "Neighborhood Atlas ADI 2024 by 5-digit ZIP (HUD-USPS weights). Redistributed with permission."
notes: University of Wisconsin School of Medicine and Public Health. 2024 Area Deprivation Index. https://www.neighborhoodatlas.medicine.wisc.edu/ ; Kind AJH, Buckingham W. N Engl J Med 2018;378:2456-2458.
save "$OUT/adi_zip.dta", replace

* ---- 6. the source files -----------------------------------------------------------------------
quietly cd "$DATA/raw"
zipfile $RAWFILES, saving("$OUT/hubdist_raw.zip", replace)
quietly cd `"`home'"'

* ---- 7. what to upload -------------------------------------------------------------------------
di as res _n "Attach these files to the GitHub release (tag data-v2):"
foreach f in hubdist_matrix_1.zip hubdist_matrix_2.zip zcta_coords.dta area_zip.dta adi_zip.dta hospitals_aha2023.dta hubdist_raw.zip {
    checksum "$OUT/`f'"
    di as txt %-24s "`f'" %16.0fc r(filelen) " bytes"
}
di as txt "(hubdist_matrix_1.dta and _2.dta in $OUT are working copies: do not upload)"
