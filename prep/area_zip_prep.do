*==============================================================================
* area_zip_prep.do
* Version: 19 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
* Data sources, licences and the order to run the prep programs: see the README there.
* One area file by 5-digit ZIP code, for the IV models and for the case-mix
* adjustment of the hospital intensity ranking:
*   rurality  : 2020 RUCA codes, ZIP version (USDA ERS)
*   ADI       : ZIP-level ADI from adi_zip_prep.do
*   SDI       : Social Deprivation Index by ZCTA (Robert Graham Center), optional
*   division  : census division, from the ZIP's state
*   ACS       : median household income, % poverty, % without a high school diploma,
*               % bachelor's or higher, % uninsured (ACS 2020-2024 by ZCTA), optional
*   elevation : ground elevation at the ZCTA centroid (feet), optional
* The output is joined to patient records by 5-digit ZIP, e.g. after upload to a
* secure data enclave.
*
* Inputs : RUCA-codes-2020-zipcode.csv (ZIPCode State ZIPCodeType POName PrimaryRUCA SecondaryRUCA)
*          adi_zip.dta (from adi_zip_prep.do)
*          uszips.csv (SimpleMaps; ZIP -> ZCTA for the SDI)
*          SDI ZCTA file (optional)
*          acs_zcta.dta, elev_zcta.dta (optional; from acs_zcta_prep.do, elev_zcta_prep.do)
* Output : area_zip.dta  (also the ZIP-to-ZCTA crosswalk for hubdist, variable zcta)
*==============================================================================
version 16
clear all
set more off

* ---- where your data are: SET THIS ONCE --------------------------------------------------
*   $DATA/raw      source files you obtained (see README: none are distributed here)
*   $DATA/derived  files built by the prep programs
global DATA "C:\Users\Brook\Desktop\GitHub\hubdist_public"
global RUCAFILE "$DATA/raw/RUCA-codes-2020-zipcode.csv"
global ADIZIP   "$DATA/derived/adi_zip.dta"
global ZIPFILE  "$DATA/raw/uszips.csv"
global SDIFILE  "$DATA/raw/xl_sdi_zcta_2022.csv"   // Social Deprivation Index, ZCTA level (2022 = ACS 2018-2022)
global SDIZCTA  "zcta5_fips"  // its ZCTA variable (check the file's header)
global SDISCORE "sdi_score"   // its 1-100 score variable
global ACSFILE  "$DATA/derived/acs_zcta.dta"   // optional: from acs_zcta_prep.do ("" to leave out)
global ELEVFILE "$DATA/derived/elev_zcta.dta"  // optional: from elev_zcta_prep.do ("" to leave out)
global AREAOUT  "$DATA/derived/area_zip.dta"

* ---- RUCA -------------------------------------------------------------------------------
import delimited using "$RUCAFILE", varnames(1) stringcols(_all) clear
rename *, lower
rename (zipcode state primaryruca secondaryruca) (zip5 st ruca1 ruca2)
replace zip5 = substr("00000" + strtrim(zip5), -5, 5)
destring ruca1 ruca2, replace force
isid zip5
* four groups (ERS convention): metropolitan 1-3, micropolitan 4-6, small town 7-9, rural 10
gen byte ruca4 = cond(ruca1 <= 3, 1, cond(ruca1 <= 6, 2, cond(ruca1 <= 9, 3, 4))) if inrange(ruca1, 1, 10)
label define ruca4 1 "Metropolitan" 2 "Micropolitan" 3 "Small town" 4 "Rural", replace
label values ruca4 ruca4
gen byte ruca_pobox = (zipcodetype != "ZIP Code Area")
* census division from the state
gen byte division = .
replace division = 1 if inlist(st, "CT", "ME", "MA", "NH", "RI", "VT")
replace division = 2 if inlist(st, "NJ", "NY", "PA")
replace division = 3 if inlist(st, "IL", "IN", "MI", "OH", "WI")
replace division = 4 if inlist(st, "IA", "KS", "MN", "MO", "NE", "ND", "SD")
replace division = 5 if inlist(st, "DE", "DC", "FL", "GA", "MD", "NC", "SC", "VA") | st == "WV"
replace division = 6 if inlist(st, "AL", "KY", "MS", "TN")
replace division = 7 if inlist(st, "AR", "LA", "OK", "TX")
replace division = 8 if inlist(st, "AZ", "CO", "ID", "MT", "NV", "NM", "UT", "WY")
replace division = 9 if inlist(st, "AK", "CA", "HI", "OR", "WA")
label define division 1 "New England" 2 "Middle Atlantic" 3 "East North Central" 4 "West North Central" ///
    5 "South Atlantic" 6 "East South Central" 7 "West South Central" 8 "Mountain" 9 "Pacific", replace
label values division division
keep zip5 st ruca1 ruca2 ruca4 ruca_pobox division
tempfile ruca
save `ruca'

* ---- ADI --------------------------------------------------------------------------------
use "$ADIZIP", clear
keep zip5 adi_zip adi_cover adi_src
merge 1:1 zip5 using `ruca'
rename _merge _m_ruca_adi
label define mra 1 "ADI only" 2 "RUCA only" 3 "Both", replace
label values _m_ruca_adi mra

* ---- ZIP -> ZCTA (PO-box and single-site ZIPs take their parent ZCTA) --------------------------
*      makes this file the ZIP-to-ZCTA crosswalk that hubdist uses to return results by ZIP
preserve
    import delimited using "$ZIPFILE", varnames(1) stringcols(1 7 8) clear
    gen long zcta_n = real(cond(zcta == "TRUE", zip, parent_zcta))   // "zcta" is the TRUE/FALSE flag
    rename zip zip5
    keep zip5 zcta_n
    rename zcta_n zcta
    tempfile zz
    save `zz'
restore
merge 1:1 zip5 using `zz', keep(master match) nogen
label variable zcta "ZCTA of the ZIP code (parent ZCTA for PO-box ZIPs; SimpleMaps)"
quietly count if missing(zcta)
di as txt "ZIP codes without a ZCTA: " r(N)

* ---- SDI (optional): ZIP -> ZCTA -> SDI ----------------------------------------------------
if "$SDIFILE" != "" {
    preserve
        import delimited using "$SDIFILE", varnames(1) stringcols(_all) clear
        rename *, lower
        * the file starts with a byte-order mark, which garbles the first column's name:
        * if the ZCTA variable is not found, take the first column
        capture confirm variable $SDIZCTA, exact
        if _rc {
            unab allv : *
            local v1 : word 1 of `allv'
            di as txt "  first column read as `v1'; renamed $SDIZCTA"
            rename `v1' $SDIZCTA
        }
        keep $SDIZCTA $SDISCORE                     // the file also has a raw "sdi" column: not used
        rename ($SDIZCTA $SDISCORE) (zcta5 sdi)
        replace zcta5 = substr("00000" + strtrim(zcta5), -5, 5)
        destring sdi, replace force
        keep zcta5 sdi
        tempfile sdi
        save `sdi'
        import delimited using "$ZIPFILE", varnames(1) stringcols(1 7 8) clear
        gen str5 zcta5 = cond(zcta == "TRUE", zip, parent_zcta)
        rename zip zip5
        keep zip5 zcta5
        merge m:1 zcta5 using `sdi', keep(match) nogen
        keep zip5 sdi
        tempfile zsdi
        save `zsdi'
    restore
    merge 1:1 zip5 using `zsdi', keep(master match) nogen
    label variable sdi "Social Deprivation Index (ZCTA), centile 1-100"
    quietly count if missing(sdi)
    di as txt "ZIP codes without an SDI: " r(N)
    tabstat sdi, by(ruca4) statistics(n mean p50)
    correlate adi_zip sdi
}

* ---- ACS socioeconomic covariates and elevation (optional), by the ZIP's ZCTA ---------------
*      income, poverty, education, uninsured: acs_zcta_prep.do; elevation: elev_zcta_prep.do
foreach f in ACS ELEV {
    if "${`f'FILE}" == "" continue
    preserve
        use "${`f'FILE}", clear
        confirm variable zcta
        isid zcta
        tempfile zf
        save `zf'
    restore
    merge m:1 zcta using `zf', keep(master match) nogen
}
if "$ACSFILE" != "" {
    quietly count if missing(acs_pov)
    di as txt "ZIP codes without ACS poverty: " r(N)
    tabstat acs_inc acs_pov acs_lths acs_ba acs_unins, by(ruca4) statistics(n p50)
}
if "$ELEVFILE" != "" {
    quietly count if missing(elev_ft)
    di as txt "ZIP codes without an elevation: " r(N)
    label variable elev_ft "Elevation at the ZIP's ZCTA centroid, feet"
}

* ---- labels, checks, save ------------------------------------------------------------------
label variable zip5       "ZIP code (5-digit)"
label variable st         "State (RUCA file)"
label variable ruca1      "Primary RUCA code, 2020"
label variable ruca2      "Secondary RUCA code, 2020"
label variable ruca4      "RUCA, four groups"
label variable ruca_pobox "PO box or large-volume-customer ZIP (RUCA file)"
label variable division   "Census division"
tab _m_ruca_adi
tab ruca4, missing
tabstat adi_zip, by(ruca4) statistics(n mean p50)
compress
save "$AREAOUT", replace
di as res "Saved $AREAOUT: " _N " ZIP codes"
