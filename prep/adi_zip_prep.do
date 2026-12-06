*==============================================================================
* adi_zip_prep.do
* Version: 5 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
* Data sources, licences and the order to run the prep programs: see the README there.
* Area Deprivation Index (Neighborhood Atlas) summarised to 5-digit ZIP codes,
* for (1) case-mix adjustment of hospital operative rates when the intensity
* ranking is built (e.g. within a secure data enclave), and (2) an area-deprivation covariate.
*
* Steps
*   1. Block-group ADI (national percentile 1-100): suppressed block groups
*      (codes such as GQ, PH, GQ-PH, QDI) set to missing.
*   2. Tract ADI = mean of its block groups' national percentiles.
*   3. ZIP ADI   = average of tract ADI weighted by the share of the ZIP's
*      residential addresses in each tract (HUD-USPS ZIP-to-tract crosswalk).
*
* The Neighborhood Atlas validates the ADI for block groups and 9-digit ZIPs only;
* a 5-digit ZIP summary averages over several neighbourhoods. Report it as a
* ZIP-level average of the ADI. ADI data may not be redistributed: keep the
* input and output out of public repositories.
*
* Inputs : adi2024.dta  (gisjoin fips adi_natrank adi_staternk; 242,297 block groups)
*          HUD-USPS ZIP-to-tract crosswalk (Excel or CSV), from HUD User
* Output : adi_zip.dta  (zip5 adi_zip adi_zip_q adi_cover)
*==============================================================================
version 16
clear all
set more off

* ---- where your data are: SET THIS ONCE --------------------------------------------------
*   $DATA/raw      source files you obtained (see README: none are distributed here)
*   $DATA/derived  files built by the prep programs
global DATA "C:\Users\Brook\Desktop\GitHub\hubdist_public"
global ADIFILE  "$DATA/raw/adi2024.dta"
global HUDFILE  "$DATA/raw/ZIP-TRACT_122023.xlsx"   // HUD-USPS ZIP-tract crosswalk; a 2023-or-later file uses 2020 tracts, matching the 2024 ADI
global ZIPFILE  "$DATA/raw/uszips.csv"   // optional: SimpleMaps uszips.csv, to give PO-box-only ZIPs (absent from the HUD file) their parent ZCTA's value
global HUDZIP   "zip"                   // variable names in the HUD file, after rename *, lower
global HUDTRACT "geoid"
global HUDRES   "res_ratio"
global HUDTOT   "tot_ratio"             // all addresses: used only for ZIPs with no residential addresses
global ADIOUT   "$DATA/derived/adi_zip.dta"

* ---- 1. block groups ----------------------------------------------------------------
use "$ADIFILE", clear
gen str12 bg = string(fips, "%012.0f")
assert strlen(bg) == 12
gen adi_nat = real(adi_natrank)                  // suppression codes -> missing
quietly count if missing(adi_nat)
di as txt "Block groups: " _N "; ADI suppressed or missing: " r(N)
tab adi_natrank if missing(adi_nat), sort

* ---- 2. tracts -------------------------------------------------------------------------
gen str11 tract = substr(bg, 1, 11)
collapse (mean) adi_tract = adi_nat (count) n_bg = adi_nat, by(tract)
quietly count if missing(adi_tract)
di as txt "Tracts: " _N "; with no unsuppressed block group: " r(N)
tempfile tr
save `tr'

* ---- 3. ZIP codes ------------------------------------------------------------------------
if "$HUDFILE" == "" {
    di as err "Set HUDFILE to the HUD-USPS ZIP-to-tract crosswalk to finish the ZIP-level ADI."
    exit
}
if strpos(lower("$HUDFILE"), ".csv") import delimited using "$HUDFILE", varnames(1) stringcols(_all) clear
else                                 import excel using "$HUDFILE", firstrow allstring clear
rename *, lower
rename ($HUDZIP $HUDTRACT $HUDRES $HUDTOT) (_z _t _r _a)
rename (_z _t _r _a) (zip5 tract res_ratio tot_ratio)
replace zip5  = substr("00000" + strtrim(zip5), -5, 5)
replace tract = substr("00000000000" + strtrim(tract), -11, 11)
destring res_ratio tot_ratio, replace force
keep zip5 tract res_ratio tot_ratio
merge m:1 tract using `tr', keep(master match) nogen
gen double w  = res_ratio if !missing(adi_tract)
gen double wa = w * adi_tract
gen double v  = tot_ratio if !missing(adi_tract)     // all-address weights, for business-only ZIPs
gen double va = v * adi_tract
collapse (sum) w wa res_ratio v va tot_ratio, by(zip5)
gen adi_zip   = wa / w if w > 0
gen adi_cover = w / res_ratio if res_ratio > 0     // share of residential addresses with an ADI
gen byte bizonly = (res_ratio == 0)
replace adi_zip   = va / v if bizonly & v > 0          // ZIPs with no residential addresses
replace adi_cover = v / tot_ratio if bizonly & tot_ratio > 0
quietly count if bizonly
di as txt "ZIPs with no residential addresses (all-address weights used): " r(N)
xtile adi_zip_q = adi_zip, n(5)
label variable adi_zip   "ADI national percentile, residential-address-weighted ZIP average"
label variable adi_zip_q "ZIP ADI quintile (1 = least deprived)"
label variable adi_cover "Share of the ZIP's residential addresses in tracts with an ADI"
keep zip5 adi_zip adi_zip_q adi_cover bizonly
gen byte adi_src = 1 if !missing(adi_zip)
* PO-box-only ZIPs are not in the HUD file: give them their parent ZCTA's value
if "$ZIPFILE" != "" {
    tempfile zx
    preserve
        import delimited using "$ZIPFILE", varnames(1) stringcols(1 7 8) clear
        keep if zcta == "FALSE" & parent_zcta != ""
        keep zip parent_zcta
        rename (zip parent_zcta) (zip5 pzip)
        save `zx'
    restore
    preserve
        keep zip5 adi_zip adi_cover
        rename (zip5 adi_zip adi_cover) (pzip p_adi p_cover)
        tempfile par
        save `par'
    restore
    preserve
        use `zx', clear
        merge m:1 pzip using `par', keep(match) nogen
        rename (p_adi p_cover) (adi_zip adi_cover)
        gen byte adi_src = 2
        drop pzip
        tempfile pob
        save `pob'
    restore
    merge 1:1 zip5 using `pob', update nogen          // fills only ZIPs missing here
    drop adi_zip_q
    quietly _pctile adi_zip if adi_src == 1, nquantiles(5)      // quintile cut-points from HUD ZIPs
    gen byte adi_zip_q = 1 + irecode(adi_zip, r(r1), r(r2), r(r3), r(r4)) if !missing(adi_zip)
    label variable adi_zip_q "ZIP ADI quintile (1 = least deprived)"
}
label define adisrc 1 "HUD ZIP-to-tract" 2 "Parent ZCTA (PO-box ZIP)", replace
label values adi_src adisrc
label variable adi_src "Source of the ZIP ADI"
quietly count if missing(adi_zip)
di as txt "ZIP codes: " _N "; without an ADI (no residential addresses or all suppressed): " r(N)
summarize adi_zip adi_cover, detail
compress
save "$ADIOUT", replace
