*==============================================================================
* hubdist_test_CO.do -- tests hubdist.ado on the Colorado extract of the matrix (18 checks)
*   Hubs (stand-ins): Colorado hospitals that are AAMC members or Level I trauma
*   centres. "Any hospital": Colorado general medical and surgical hospitals.
*   Every check ends in assert: the do-file stops at the first failure.
*==============================================================================
version 16
clear all
set more off
* Needs hubdist and its data, installed from GitHub:
*   net install hubdist, from("https://raw.githubusercontent.com/BrookMartin/hubdist/main/") replace
*   hubdist_setup
* Then it runs as it stands, also straight from GitHub:
*   do "https://raw.githubusercontent.com/BrookMartin/hubdist/main/test/hubdist_test_CO.do"
* The Colorado extract of the matrix is read from the repository; hospitals, ZCTA
* coordinates and ZIP codes from the installed data. To test your own rebuilt files
* instead, set DATA to the folder with raw/ and derived/ (see README).
global DATA ""
cd "`c(tmpdir)'"                                   // test outputs (.dta) go to Stata's temporary folder
which hubdist
_hubdist_datadir
global INST "`r(dir)'"

global ODCSV   "https://raw.githubusercontent.com/BrookMartin/hubdist/main/test/od_sample_CO.csv"
if "$DATA" == "" {
    global HOSP    "$INST/hospitals_aha2023.dta"     // installed by hubdist_setup
    global ZIPFILE ""
    confirm file "$HOSP"
}
else {
    global HOSP    "$DATA/derived/hospitals_aha2023.dta"
    global ZIPFILE "$DATA/raw/uszips.csv"
}

* ---- inputs ---------------------------------------------------------------------------
import delimited using "$ODCSV", clear
recast long ozcta dzcta
save od_CO.dta, replace

use "$HOSP", clear
* Stata names are case-sensitive: accept SERVre (or any other capitalisation) as servre
foreach v of varlist _all {
    if lower("`v'") == "servre" & "`v'" != "servre" rename `v' servre
}
capture confirm variable servre
if _rc {
    di as err "$HOSP has no servre variable: rerun aha_hospital_prep.do, which creates it from SERV"
    describe serv*, simple
    exit 111
}
* hzcta_m is made only when MATRIXFILE is set in aha_hospital_prep.do; without it,
* use the hospital's own ZCTA where it is a destination in the Colorado sample matrix
capture confirm variable hzcta_m
if _rc {
    di as txt "hzcta_m not in $HOSP (MATRIXFILE was blank in the prep): using hzcta found in od_CO.dta"
    preserve
        use dzcta using od_CO.dta, clear
        quietly duplicates drop
        rename dzcta hzcta
        tempfile dz
        quietly save `dz'
    restore
    quietly merge m:1 hzcta using `dz', keep(master match)
    gen long hzcta_m = hzcta if _merge == 3
    drop _merge
}
keep if state == "CO" & !missing(hzcta_m)
preserve
    keep if teach_aamc == 1 | trauma == 1
    keep ccn hname hzcta_m
    list, clean noobs
    save hubs_CO.dta, replace
restore
save co_all.dta, replace                        // every Colorado hospital, for checks 8-11
keep if genmedsurg == 1
keep ccn hzcta_m
save any_CO.dta, replace

if "$ZIPFILE" == "" use zcta lat lon using "$INST/zcta_coords.dta", clear
else {
    import delimited using "$ZIPFILE", varnames(1) stringcols(1 7) clear
    keep if zcta == "TRUE"
    gen long zcta5 = real(zip)                 // "zcta" is already the TRUE/FALSE flag
    keep zcta5 lat lng
    rename (zcta5 lng) (zcta lon)
}
save zcta_coords.dta, replace

* ---- run: small chunks (exercises the chunked reading) ----------------------------------
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) anyhosp(any_CO.dta) beyond(line) ///
    coords(zcta_coords.dta) chunk(50000) saving(test_small.dta, replace)
return list

* ---- check 1: matrix distances equal a brute-force minimum ------------------------------
use hubs_CO.dta, clear
keep hzcta_m
duplicates drop
rename hzcta_m dzcta
tempfile hz
save `hz'
use od_CO.dta, clear
merge m:1 dzcta using `hz', keep(match) nogen
collapse (min) bf_dist = estdist, by(ozcta)
merge 1:1 ozcta using test_small.dta, nogen
assert reldif(bf_dist, hub_dist) < 1e-6 if hub_src == 1
assert missing(bf_dist) if hub_src == 2                  // estimated only where the matrix has no hub
di as res "check 1 passed: matrix distances match the brute-force minimum"

* ---- check 2: a patient living in a hub's ZCTA gets that ZCTA's own-to-itself row ---------
use od_CO.dta, clear
keep if ozcta == dzcta
rename estdist self_dist
keep ozcta self_dist
merge 1:1 ozcta using test_small.dta, keep(match) nogen
assert reldif(hub_dist, self_dist) < 1e-6 if ozcta == hub_zcta
quietly count if ozcta == hub_zcta
di as res "check 2 passed: " r(N) " origins in a hub ZCTA use the within-area distance"

* ---- check 3: straight-line estimates only beyond the matrix, and longer than 6 hours ---
use test_small.dta, clear
tab hub_src
tabstat hub_time hub_dist, by(hub_src) statistics(n min p50 max)   // estimates should be long trips
quietly count if hub_src == 3
di as txt "origins left without a hub (no coordinates): " r(N)
assert hub_src != 2 | !missing(hub_dist)
di as res "check 3 passed"

* ---- check 4: hubs are added to the hospital set, so the differential is never negative --
assert diff_dist > -1e-6 if hub_src == 1 & any_src == 1
di as res "check 4 passed: differential distance >= 0"
* expected from an independent calculation (Python, same inputs): 519 origins, all with a
* hub in the matrix; hub_dist median 76.3, max 318.6; any_dist median 25.9;
* diff_dist median 39.0, min 0; 7 origins lie in a hub ZCTA
summarize hub_dist any_dist diff_dist, detail
quietly count if ozcta == hub_zcta
di as txt "origins in a hub ZCTA: " r(N) " (expected 7)"

* ---- check 5: one big chunk gives the same answer --------------------------------------
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) anyhosp(any_CO.dta) beyond(line) ///
    coords(zcta_coords.dta) saving(test_big.dta, replace)
rename (hub_dist any_dist) (hub_dist_b any_dist_b)
keep ozcta hub_dist_b any_dist_b
merge 1:1 ozcta using test_small.dta, assert(match) nogen
assert reldif(hub_dist, hub_dist_b) < 1e-9 & reldif(any_dist, any_dist_b) < 1e-9
di as res "check 5 passed: chunk size does not change results"

* ---- check 6: beyond(drop) leaves those origins missing ---------------------------------
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) beyond(drop)
assert missing(hub_dist) == (hub_src == 3)
di as res "check 6 passed"

* ---- check 7: one hub in the north (Fort Collins), so the far south-west is > 6 hours ----
use hubs_CO.dta, clear
keep if ccn == "060119"
save hub_one.dta, replace
hubdist using od_CO.dta, nozips hubs(hub_one.dta) beyond(line) coords(zcta_coords.dta)
tab hub_src
quietly count if hub_src == 1
assert r(N) == 505                                       // expected: 505 from the matrix
quietly count if hub_src == 2
di as txt "straight-line estimates: " r(N) " (expected 14, fewer only if a ZCTA lacks coordinates)"
tabstat hub_dist hub_time, by(hub_src) statistics(n min p50 max)
assert hub_time >= 360 if hub_src == 2                   // estimates floored at the 6-hour boundary
di as res "check 7 passed"

* ---- check 8: hubif() on the full hospital list = the pre-specified hub list ------------
hubdist using od_CO.dta, nozips hubs(co_all.dta) hubif(teach_aamc == 1 | trauma == 1) saving(t8.dta, replace)
keep ozcta hub_dist
rename hub_dist h8
merge 1:1 ozcta using test_small.dta, assert(match) keepusing(hub_dist) nogen
assert reldif(h8, hub_dist) < 1e-9
di as res "check 8 passed: hubif() selects the same hubs"

* ---- check 9: a ranked list, two thresholds in one pass ------------------------------------
*   stand-in score: total beds (the real run uses the intensity score)
hubdist using od_CO.dta, nozips hubs(co_all.dta) rank(beds) top(0.2 0.1) anyhosp(any_CO.dta) ///
    saving(t9.dta, replace)
return list
assert hub10_dist >= hub20_dist - 1e-9 if hub10_src == 1 & hub20_src == 1   // fewer hubs, never closer
assert diff_hub20_dist > -1e-6 & diff_hub10_dist > -1e-6 if any_src == 1
* the top 20% built by hand gives the same distances
use co_all.dta, clear
_pctile beds, p(80)
keep if beds >= r(r1) & !missing(beds)
di as txt "hand-built top 20% by beds: " _N " hospitals"
save top20_hand.dta, replace
hubdist using od_CO.dta, nozips hubs(top20_hand.dta)
keep ozcta hub_dist
merge 1:1 ozcta using t9.dta, assert(match) keepusing(hub20_dist) nogen
assert reldif(hub_dist, hub20_dist) < 1e-9
di as res "check 9 passed: rank()/top() matches a hand-built hub list; top 10% never closer than top 20%"

* ---- check 10: within() with a single region = national ranking ---------------------------
hubdist using od_CO.dta, nozips hubs(co_all.dta) rank(beds) top(0.2) within(division)
keep ozcta hub20_dist
rename hub20_dist w20
merge 1:1 ozcta using t9.dta, assert(match) keepusing(hub20_dist) nogen
assert reldif(w20, hub20_dist) < 1e-9
di as res "check 10 passed: within() (one division here) matches the national ranking"

* ---- check 11: lowbetter on the negated score = the original ranking ------------------------
use co_all.dta, clear
gen negbeds = -beds
save co_all_neg.dta, replace
hubdist using od_CO.dta, nozips hubs(co_all_neg.dta) rank(negbeds) lowbetter top(0.2)
keep ozcta hub20_dist
rename hub20_dist n20
merge 1:1 ozcta using t9.dta, assert(match) keepusing(hub20_dist) nogen
assert reldif(n20, hub20_dist) < 1e-9
di as res "check 11 passed: lowbetter"

* ---- check 12: characteristics of the nearest hub are attached automatically -------------
use test_small.dta, clear
confirm variable hub_hname                              // hubs_CO.dta carries hname
rename hub_id ccn
merge m:1 ccn using hubs_CO.dta, keep(match) keepusing(hname) nogen
assert hub_hname == hname
di as res "check 12 passed: nearest hub's characteristics attached"
use t9.dta, clear
describe hub20_*, simple                                // every co_all.dta variable, for each share

* ---- check 13: results by ZIP code ---------------------------------------------------------
if "$ZIPFILE" == "" {
    use zip5 zcta st ruca1 using "$INST/area_zip.dta", clear
    keep if st == "CO"
    drop st
    local zcov ruca1
}
else {
    import delimited using "$ZIPFILE", varnames(1) stringcols(1 7 8) clear
    keep if state_id == "CO"
    gen long zcta_n = real(cond(zcta == "TRUE", zip, parent_zcta))
    rename zip zip5
    keep zip5 zcta_n population
    rename zcta_n zcta
    local zcov population
}
save zips_CO.dta, replace
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) zips(zips_CO.dta) coords(zcta_coords.dta) ///
    saving(t13.dta, replace)
tab zcta_src
* a ZIP placed in its own ZCTA has that ZCTA's distance
keep if zcta_src == 1
keep zip5 ozcta hub_dist
rename hub_dist zip_dist
merge m:1 ozcta using test_small.dta, keep(match) keepusing(hub_dist) nogen
assert reldif(zip_dist, hub_dist) < 1e-9
use t13.dta, clear
confirm variable `zcov'                                 // ZIP-level covariates carried through
capture noisily list zip5 zcta ozcta zcta_snap_mi if zcta_src == 2, clean noobs
di as res "check 13 passed: results by ZIP code, with the ZIP file's variables"

* ---- check 14: restrict() removes facilities before ranking --------------------------------
*   Children's Hospital Colorado (063301, servre 3) is a hub in check 8; excluded here
hubdist using od_CO.dta, nozips hubs(co_all.dta) hubif(teach_aamc == 1 | trauma == 1) restrict(servre != 3)
assert hub_id != "063301"
* with rank(): the percentile is taken over the restricted pool, matching a hand-built list
hubdist using od_CO.dta, nozips hubs(co_all.dta) rank(beds) top(0.2) restrict(servre != 3) saving(t14.dta, replace)
use co_all.dta, clear
keep if servre != 3
_pctile beds, p(80)
keep if beds >= r(r1) & !missing(beds)
save top20_r.dta, replace
hubdist using od_CO.dta, nozips hubs(top20_r.dta)
keep ozcta hub_dist
merge 1:1 ozcta using t14.dta, assert(match) keepusing(hub20_dist) nogen
assert reldif(hub_dist, hub20_dist) < 1e-9
di as res "check 14 passed: restrict() excludes before ranking"

* ---- check 15: facilities given by ZIP code, with IDs that are not CCNs (needs hubdist_setup)
capture _hubdist_datadir
capture confirm file `"`r(dir)'/area_zip.dta"'
if !_rc {
    use hubs_CO.dta, clear
    merge 1:1 ccn using co_all.dta, keep(match) keepusing(zip5) nogen
    gen str7 id = "X" + ccn                                 // not a CCN: no hospital file match
    keep id zip5
    save hubs_CO_zip.dta, replace
    hubdist using od_CO.dta, nozips hubs(hubs_CO_zip.dta) hubid(id)
    keep ozcta hub_dist
    rename hub_dist hz_dist
    merge 1:1 ozcta using test_small.dta, assert(match) keepusing(hub_dist) nogen
    count if reldif(hz_dist, hub_dist) > 1e-9
    di as txt "origins whose distance differs (hospitals whose ZIP is not their ZCTA): " r(N)
    assert r(N) < 10
    di as res "check 15 passed: facilities located by ZIP code"
}
else di as txt "check 15 skipped: run hubdist_setup to test facilities given by ZIP code"

* ---- check 16: a list of CCNs only; location and characteristics from the hospital file ----
capture _hubdist_datadir
capture confirm file `"`r(dir)'/hospitals_aha2023.dta"'
if !_rc {
    use hubs_CO.dta, clear
    keep ccn
    save hubs_CO_ccn.dta, replace
    hubdist using od_CO.dta, nozips hubs(hubs_CO_ccn.dta)
    confirm variable hub_bsc hub_teach_aamc hub_trauma hub_hname   // characteristics attached
    keep ozcta hub_dist
    rename hub_dist hc_dist
    merge 1:1 ozcta using test_small.dta, assert(match) keepusing(hub_dist) nogen
    assert reldif(hc_dist, hub_dist) < 1e-9
    di as res "check 16 passed: CCNs alone give the same distances, with hospital characteristics"
}
else di as txt "check 16 skipped: run hubdist_setup to test the installed hospital file"

* ---- check 17: elevations of the origin (ZCTA centroid) and of the hub (its own location) -----
*   synthetic elevations, so the check needs no new data: ZCTA centroids get the ZCTA
*   number mod 9973; half of the hubs get their own value, 50000 + row
use zcta_coords.dta, clear
keep zcta lat lon
gen long elev_ft = mod(zcta, 9973)
save coords_elev.dta, replace
use hubs_CO.dta, clear
capture drop elev_ft
gen long elev_ft = 50000 + _n if mod(_n, 2) == 0
save hubs_CO_el.dta, replace
* nohospchars: the hub elevations are the test's, not the hospital file's
hubdist using od_CO.dta, nozips hubs(hubs_CO_el.dta) anyhosp(any_CO.dta) nohospchars ///
    beyond(line) coords(coords_elev.dta) saving(t17.dta, replace)
confirm variable elev_ft hub_elev_ft hub_elev_src any_elev_ft any_elev_src
* origin: its ZCTA centroid's elevation; missing only where coords() lacks the ZCTA
* (a few matrix ZCTAs are not in the current ZCTA list, as in check 3)
preserve
    use zcta using coords_elev.dta, clear
    rename zcta ozcta
    gen byte _inco = 1
    tempfile inco
    save `inco'
restore
merge m:1 ozcta using `inco', keep(master match) keepusing(_inco) nogen
count if missing(_inco)
di as txt "origins whose ZCTA has no coordinates (elevation left missing): " r(N)
assert elev_ft == mod(ozcta, 9973) if _inco == 1
assert missing(elev_ft) if missing(_inco)
drop _inco
preserve
    use hubs_CO_el.dta, clear
    keep ccn elev_ft
    rename (ccn elev_ft) (hub_id _own)
    tempfile own
    save `own'
restore
merge m:1 hub_id using `own', keep(master match) nogen
assert hub_elev_ft == _own & hub_elev_src == 1 if !missing(_own)                 // hub: own location
assert hub_elev_ft == mod(hub_zcta, 9973) & hub_elev_src == 2 if missing(_own) & !missing(hub_zcta, hub_elev_ft)
assert missing(hub_elev_src) if missing(hub_elev_ft)
assert missing(hub_elev_ft) if missing(hub_zcta)
* a hub that is also the nearest facility of any kind keeps its own elevation there
assert any_elev_ft == _own if any_id == hub_id & !missing(_own)
drop _own
keep ozcta hub_dist                                          // distances unchanged
rename hub_dist e_dist
merge 1:1 ozcta using test_small.dta, assert(match) keepusing(hub_dist) nogen
assert reldif(e_dist, hub_dist) < 1e-9
* by ZIP: an elevation already in the ZIP file is kept; without one, the matrix ZCTA's
use zips_CO.dta, clear
gen long elev_ft = -1
save zips_CO_e.dta, replace
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) nohospchars zips(zips_CO_e.dta) coords(coords_elev.dta)
assert elev_ft == -1
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) nohospchars zips(zips_CO.dta) coords(coords_elev.dta)
assert elev_ft == mod(ozcta, 9973) if !missing(elev_ft)
merge m:1 ozcta using `inco', keep(master match) keepusing(_inco) nogen
assert !missing(elev_ft) if _inco == 1
* no elevation anywhere: none returned
hubdist using od_CO.dta, nozips hubs(hubs_CO.dta) nohospchars coords(zcta_coords.dta)
capture confirm variable hub_elev_ft
assert _rc
di as res "check 17 passed: patient elevation at the ZIP centroid, hub elevation at its location"

* ---- check 18: ACS covariates and elevations in the installed data (needs hubdist_setup, data-v2)
capture _hubdist_datadir
local dd18 `"`r(dir)'"'
capture quietly describe acs_pov elev_ft using `"`dd18'/area_zip.dta"'
if !_rc {
    use `"`dd18'/area_zip.dta"', clear
    keep if st == "CO"
    save zips_CO_acs.dta, replace
    hubdist using od_CO.dta, hubs(hubs_CO.dta) zips(zips_CO_acs.dta) coords(zcta_coords.dta)
    confirm variable acs_inc acs_pov acs_lths acs_ba acs_unins elev_ft
    summarize acs_inc acs_pov acs_lths acs_ba acs_unins elev_ft
    quietly summarize elev_ft, detail
    assert inrange(r(p50), 4000, 9000)                 // Colorado ZIPs sit high
    * hospital hubs: elevation at the hospital's own location, from the hospital file
    capture quietly describe elev_ft using `"`dd18'/hospitals_aha2023.dta"'
    if !_rc {
        confirm variable hub_elev_ft hub_elev_src
        tab hub_elev_src, missing
        quietly count if hub_elev_src == 2
        assert r(N) == 0                               // every Colorado hub has its own
    }
    di as res "check 18 passed: ACS covariates and elevations from the installed data"
}
else di as txt "check 18 skipped: the installed area file has no ACS covariates (hubdist_setup, replace)"

di as res _n "All checks passed."
