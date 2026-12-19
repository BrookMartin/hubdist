*==============================================================================
* elev_zcta_prep.do
* Version: 19 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
* Data sources, licences and the order to run the prep programs: see the README there.
*
* Elevation (altitude), in feet, at two kinds of point:
*   - every ZCTA centroid: the patient's (origin) elevation, by ZIP code
*   - every hospital's own location (AHA latitude/longitude): the hub's elevation
* Elevations come from the Copernicus DEM GLO-90 (90 m), queried through the
* Open-Meteo Elevation API, 100 points per request (about 400 requests in all;
* free for non-commercial use, no key). Attribution required: see the README.
*
* A ZCTA value is the ground elevation at the centroid point, not an average over
* the ZCTA: in large mountain ZCTAs it can differ from where people live.
*
* Inputs : uszips.csv (SimpleMaps; the same file as in area_zip_prep.do)
*          hospitals_aha2023.dta (from aha_hospital_prep.do; ccn lat lon)
* Outputs: elev_zcta.dta (zcta elev_ft), elev_hosp.dta (ccn elev_ft)
*==============================================================================
version 16
clear all
set more off

* ---- SET THIS ONCE -----------------------------------------------------------------------------
global DATA     "C:\Users\Brook\Desktop\GitHub\hubdist_public"
global ZIPFILE  "$DATA/raw/uszips.csv"
global HOSPFILE "$DATA/derived/hospitals_aha2023.dta"
global ELEVZCTA "$DATA/derived/elev_zcta.dta"
global ELEVHOSP "$DATA/derived/elev_hosp.dta"
global PAUSE    250             // milliseconds between requests (the API allows 600 a minute)

* ---- elevation, in feet, for the points in memory (variables lat lon) -> elev_ft ----------------
capture program drop _elev_points
program define _elev_points
    syntax , LAT(varname numeric) LON(varname numeric)
    tempvar em
    quietly gen double `em' = .
    local N  = _N
    local nb = ceil(`N' / 100)
    di as txt "points: " `N' "; requests: " `nb'
    tempfile js
    tempname fh
    forvalues b = 1/`nb' {
        local a = (`b' - 1) * 100 + 1
        local z = min(`b' * 100, `N')
        local la ""
        local lo ""
        forvalues i = `a'/`z' {
            local sep = cond(`i' > `a', ",", "")
            local la = "`la'`sep'" + strtrim(strofreal(`lat'[`i'], "%10.5f"))
            local lo = "`lo'`sep'" + strtrim(strofreal(`lon'[`i'], "%11.5f"))
        }
        local url "https://api.open-meteo.com/v1/elevation?latitude=`la'&longitude=`lo'"
        * a few tries, waiting longer each time (rate limit or a dropped connection)
        local ok 0
        forvalues t = 1/5 {
            capture copy "`url'" "`js'", replace
            if !_rc {
                local ok 1
                continue, break
            }
            sleep `= 5000 * `t''
        }
        if !`ok' {
            di as err "request `b' of `nb' failed 5 times (rows `a' to `z'); rerun later"
            exit 631
        }
        * the answer is one line: {"elevation":[1609.0,1650.0,...]}
        file open `fh' using "`js'", read text
        file read `fh' line
        file close `fh'
        if !ustrregexm(`"`line'"', "\[([^\]]*)\]") {
            di as err `"request `b': unexpected answer: `line'"'
            exit 498
        }
        local vals = ustrregexs(1)
        local vals : subinstr local vals "," " ", all
        local j = `a'
        foreach v of local vals {
            quietly replace `em' = real("`v'") in `j'        // "nan" (no data) becomes missing
            local ++j
        }
        if `j' != `z' + 1 {
            di as err "request `b': " `j' - `a' " elevations for " `z' - `a' + 1 " points"
            exit 498
        }
        if mod(`b', 25) == 0 di as txt "  `b' of `nb'"
        sleep $PAUSE
    }
    gen long elev_ft = round(`em' * 3.28084)
    * US range: -282 ft (Badwater Basin) to about 14,500 ft
    assert inrange(elev_ft, -300, 14600) if !missing(elev_ft)
    quietly count if missing(elev_ft)
    di as txt "points without an elevation: " r(N)
end

* ---- 1. ZCTA centroids (origins) --------------------------------------------------------------
import delimited using "$ZIPFILE", varnames(1) stringcols(1 7) clear
keep if zcta == "TRUE"                                     // "zcta" is the TRUE/FALSE flag
gen long zc = real(zip)
keep zc lat lng
drop if missing(zc, lat, lng)
rename zc zcta
isid zcta
sort zcta
_elev_points, lat(lat) lon(lng)
summarize elev_ft, detail
list zcta elev_ft if inlist(zcta, 80202, 10001, 33139, 80435), clean noobs   // Denver about 5,300
keep zcta elev_ft
format zcta %05.0f
label variable zcta    "ZCTA"
label variable elev_ft "Elevation at the ZCTA centroid, feet (Copernicus DEM GLO-90)"
label data "ZCTA centroid elevation: Copernicus DEM GLO-90 via the Open-Meteo Elevation API"
compress
save "$ELEVZCTA", replace
di as res "Saved $ELEVZCTA: " _N " ZCTAs"

* ---- 2. hospitals, at their own location (hubs) -------------------------------------------------
use ccn lat lon using "$HOSPFILE", clear
isid ccn
count if missing(lat, lon)
di as txt "hospitals without latitude/longitude (no elevation; hubdist falls back to the ZCTA centroid): " r(N)
drop if missing(lat, lon)
sort ccn
_elev_points, lat(lat) lon(lon)
summarize elev_ft, detail
keep ccn elev_ft
label variable elev_ft "Elevation at the hospital's location, feet (Copernicus DEM GLO-90)"
label data "Hospital elevation at the AHA latitude/longitude: Copernicus DEM GLO-90 via Open-Meteo"
compress
save "$ELEVHOSP", replace
di as res "Saved $ELEVHOSP: " _N " hospitals"
