*==============================================================================
* acs_zcta_prep.do
* Version: 19 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
* Data sources, licences and the order to run the prep programs: see the README there.
*
* Socioeconomic covariates by ZCTA from the American Community Survey 5-year
* estimates (2020-2024), downloaded from the Census Data API. The ACS is public
* domain, so these can go into the released area file. (SimpleMaps' paid ZIP
* files carry the same ACS fields, but their licence does not allow redistribution.)
*
*   acs_pop    total population                                   B01003_001E
*   acs_inc    median household income, 2024 dollars              B19013_001E
*              (top-coded: 250,001 means 250,000 or more)
*   acs_pov    % below 100% of the federal poverty level          S1701_C02_001E / S1701_C01_001E
*              (population for whom poverty status is determined)
*   acs_lths   % of adults 25+ without a high school diploma      1 - S1501_C01_014E / S1501_C01_006E
*   acs_ba     % of adults 25+ with a bachelor's degree or higher S1501_C01_015E / S1501_C01_006E
*   acs_unins  % without health insurance                         S2701_C04_001E / S2701_C01_001E
*              (civilian noninstitutionalized population)
*
* Percentages are computed from the counts here, so they do not depend on the
* position of the percent columns in the subject tables, which moves between years.
* Census "annotation" codes (negative values, e.g. -666666666 where a median
* cannot be computed) are set to missing.
*
* Inputs : a Census API key (free: https://api.census.gov/data/key_signup.html)
* Output : acs_zcta.dta (zcta acs_*), and the API responses in raw/ (acs5_2024_*.json)
*==============================================================================
version 16
clear all
set more off

* ---- SET THESE ONCE ------------------------------------------------------------------------
global DATA      "C:\Users\Brook\Desktop\GitHub\hubdist_public"
global CENSUSKEY ""             // your Census API key; every API query now needs one
global ACSYEAR   2024           // last year of the 5-year period (2024 = 2020-2024)
global REFRESH   0              // 1 = download again even if the raw/ responses exist
global ACSOUT    "$DATA/derived/acs_zcta.dta"

if "$CENSUSKEY" == "" {
    di as err "set global CENSUSKEY at the top of this do-file (free key: https://api.census.gov/data/key_signup.html)"
    exit 198
}

* ---- one API query -> one .dta by ZCTA ---------------------------------------------------------
* The API answers with JSON rows: [["VAR1","VAR2","zip code tabulation area"],["123","456","80202"],...]
capture program drop _acs_get
program define _acs_get
    syntax , URL(string) RAWfile(string) SAVing(string)
    capture confirm file `"`rawfile'"'
    if _rc | "$REFRESH" == "1" {
        di as txt "downloading `rawfile'"
        copy `"`url'"' `"`rawfile'"', replace
    }
    * one line per row; quotes taken literally, then brackets, quotes and spaces removed
    import delimited using `"`rawfile'"', delimiters("\t") varnames(nonames) stringcols(_all) ///
        bindquote(nobind) clear
    keep v1
    if substr(strtrim(v1[1]), 1, 2) != "[[" {
        di as err `"`rawfile' is not an API table. Its first line:"'
        di as err v1[1]
        di as err "(a wrong or missing key, or a variable not in this year's tables; delete the file and rerun)"
        exit 498
    }
    quietly replace v1 = ustrregexra(v1, `"[\[\]"\s]"', "")
    quietly replace v1 = ustrregexra(v1, ",$", "")
    quietly drop if v1 == ""
    quietly split v1, parse(",") gen(_c)
    drop v1
    foreach c of varlist _c* {
        local nm = lower(`c'[1])
        if "`nm'" == "zipcodetabulationarea" local nm zcta5
        rename `c' `nm'
    }
    quietly drop in 1
    confirm variable zcta5
    quietly replace zcta5 = substr("00000" + zcta5, -5, 5)
    foreach v of varlist _all {
        if "`v'" == "zcta5" continue
        quietly destring `v', replace force
        quietly replace `v' = . if `v' < 0              // ACS annotation codes
    }
    isid zcta5
    di as txt "  " _N " ZCTAs"
    quietly save `"`saving'"', replace
end

local api "https://api.census.gov/data/$ACSYEAR/acs/acs5"
local geo "for=zip%20code%20tabulation%20area:*&key=$CENSUSKEY"
tempfile det sub

* detailed tables: population, median household income
_acs_get, url(`"`api'?get=B01003_001E,B19013_001E&`geo'"') ///
    rawfile("$DATA/raw/acs5_${ACSYEAR}_detailed.json") saving(`det')

* subject tables: poverty, education, health insurance (counts)
local sv S1701_C01_001E,S1701_C02_001E,S1501_C01_006E,S1501_C01_014E,S1501_C01_015E,S2701_C01_001E,S2701_C04_001E
_acs_get, url(`"`api'/subject?get=`sv'&`geo'"') ///
    rawfile("$DATA/raw/acs5_${ACSYEAR}_subject.json") saving(`sub')

use `det', clear
merge 1:1 zcta5 using `sub', nogen

gen long   zcta      = real(zcta5)
gen long   acs_pop   = b01003_001e
gen double acs_inc   = b19013_001e
gen double acs_pov   = 100 * s1701_c02_001e / s1701_c01_001e        if s1701_c01_001e > 0
gen double acs_lths  = 100 * (1 - s1501_c01_014e / s1501_c01_006e)  if s1501_c01_006e > 0
gen double acs_ba    = 100 * s1501_c01_015e / s1501_c01_006e        if s1501_c01_006e > 0
gen double acs_unins = 100 * s2701_c04_001e / s2701_c01_001e        if s2701_c01_001e > 0

* checks: percentages in range; national rates near the published ones
foreach v in acs_pov acs_lths acs_ba acs_unins {
    assert inrange(`v', 0, 100) if !missing(`v')
}
foreach p in "s1701_c02_001e s1701_c01_001e pov" "s2701_c04_001e s2701_c01_001e unins" "s1501_c01_015e s1501_c01_006e ba" {
    tokenize `p'
    quietly summarize `1'
    local num = r(sum)
    quietly summarize `2'
    di as txt "national % `3' (sum over ZCTAs): " as res %5.1f 100 * `num' / r(sum)
}
di as txt "(expect roughly: poverty 12-13%, uninsured 8-9%, bachelor's or higher 35-37%)"

keep zcta acs_*
format zcta %05.0f
label variable zcta      "ZCTA"
label variable acs_pop   "Population (ACS 5-yr, ZCTA)"
label variable acs_inc   "Median household income, dollars (ACS 5-yr, ZCTA; 250001 = 250,000+)"
label variable acs_pov   "% below poverty level (ACS 5-yr, ZCTA)"
label variable acs_lths  "% aged 25+ without high school diploma (ACS 5-yr, ZCTA)"
label variable acs_ba    "% aged 25+ with bachelor's degree or higher (ACS 5-yr, ZCTA)"
label variable acs_unins "% without health insurance (ACS 5-yr, ZCTA)"
local y0 = $ACSYEAR - 4
label data "ACS 5-year estimates `y0'-$ACSYEAR by ZCTA (U.S. Census Bureau, Census Data API)"
summarize acs_*
compress
save "$ACSOUT", replace
di as res "Saved $ACSOUT: " _N " ZCTAs"
