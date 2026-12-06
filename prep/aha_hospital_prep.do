*==============================================================================
* aha_hospital_prep.do
* Version: 5 Dec 2026
* Part of hubdist: https://github.com/BrookMartin/hubdist
* Data sources, licences and the order to run the prep programs: see the README there.
* Builds a clean hospital file, one row per CMS Certification Number (CCN),
* from the AHA Annual Survey (FY2023 extract, sheet "FY23"), for:
*   - hospital characteristics (of hubs, and of the hospitals where patients
*     were treated)
*   - the hospital intensity IV: each hospital's location (ZIP, ZCTA, latitude,
*     longitude) for distance to the nearest hub
*
* AHA data are licensed and are not distributed with hubdist: obtain the Annual
* Survey database from the AHA, and keep it and this program's output out of any
* public repository. Coding follows the AHA FY2023 file layout (sheet AS2023layout and
* Appendices A, B, D).
*
* Input : AHA_2023.csv, or AHA_2023.xlsx (sheet FY23)
* Output: hospitals_aha2023.dta   (one row per CCN)
*==============================================================================
version 16
clear all
set more off

* ---- where your data are: SET THIS ONCE --------------------------------------------------
*   $DATA/raw      source files you obtained (see README: none are distributed here)
*   $DATA/derived  files built by the prep programs
global DATA "C:\Users\Brook\Desktop\GitHub\hubdist_public"
global AHAFILE  "$DATA/raw/AHA_2023.xlsx"                   // the AHA file: .csv, or .xlsx (sheet AHASHEET)
global AHASHEET "FY23"
global AHAOUT   "$DATA/derived/hospitals_aha2023.dta"
global ZIPFILE  "$DATA/raw/uszips.csv"      // optional: SimpleMaps uszips.csv, to add each hospital's ZCTA (parent ZCTA for PO-box ZIPs)

if lower(substr("$AHAFILE", -4, 4)) == ".csv" {
    import delimited using "$AHAFILE", varnames(1) stringcols(_all) case(upper) bindquote(strict) clear
}
else import excel using "$AHAFILE", sheet("$AHASHEET") firstrow allstring clear
rename (LAT LONG SERV) (lat_s lon_s serv_s)      // "long" is a reserved word in Stata
rename *, lower
di as txt "AHA hospitals read: " _N

* ---- identifiers and location ----------------------------------------------------
gen str6 ccn = upper(strtrim(mcrnum))
quietly count if ccn == ""
di as txt "  without a Medicare provider number (CCN): " r(N) "  -> dropped (cannot link to claims)"
drop if ccn == ""
isid ccn                                          // stops if a CCN repeats
gen str5 zip5  = substr(strtrim(mloczip), 1, 5)
gen double lat = real(lat_s)
gen double lon = real(lon_s)
gen byte stfips = real(fstcd)
rename (id mname mstate) (aha_id hname state)

* ---- service and ownership ----------------------------------------------------------
gen int serv = real(serv_s)
gen byte genmedsurg = (serv == 10)                 // general medical and surgical
gen int  cntrl_n = real(cntrl)
gen byte own = .
replace own = 1 if inrange(cntrl_n, 12, 16)        // government, non-federal
replace own = 2 if inlist(cntrl_n, 21, 23)         // not-for-profit
replace own = 3 if inrange(cntrl_n, 31, 33)        // investor-owned
replace own = 4 if inrange(cntrl_n, 40, 48)        // government, federal
label define own 1 "Government, non-federal" 2 "Not-for-profit" 3 "For-profit" 4 "Federal", replace
label values own own

* ownership in three groups (HospType): government (federal or not), not-for-profit, for-profit
gen byte hosptype = cond(inlist(own, 1, 4), 1, cond(own == 2, 2, cond(own == 3, 3, .)))
label define hosptype 1 "Government" 2 "Not-for-profit" 3 "For-profit", replace
label values hosptype hosptype

* primary service group (SERVre), from AHA Appendix B
gen byte servre = .
replace servre = 1 if serv == 10
replace servre = 2 if inlist(serv, 13, 33, 41, 42, 44, 45, 47, 48, 49)
replace servre = 3 if inrange(serv, 50, 59) | inlist(serv, 90, 91)
replace servre = 4 if inlist(serv, 22, 82)
replace servre = 5 if serv == 46
replace servre = 6 if serv == 80
replace servre = 7 if inlist(serv, 11, 12, 18, 62)
label define servre 1 "General medical and surgical" 2 "Surgical or specialty acute" 3 "Children's" ///
    4 "Psychiatric or substance use" 5 "Rehabilitation" 6 "Long-term acute care" 7 "Other", replace
label values servre servre

* ---- size ---------------------------------------------------------------------------
gen byte bsc_n = real(bsc)
label define bsc 1 "6-24 beds" 2 "25-49 beds" 3 "50-99 beds" 4 "100-199 beds" 5 "200-299 beds" ///
    6 "300-399 beds" 7 "400-499 beds" 8 "500 or more beds", replace
gen beds     = real(hospbd)
gen surgtot  = real(suroptot)                      // inpatient + outpatient surgical operations
gen surgip   = real(suropip)
gen surgop   = real(suropop)
gen admits   = real(admtot)
gen ipdays   = real(ipdtot)
gen edvisits = real(vem)
* payer mix: shares of inpatient days (high Medicaid share = safety-net hospital)
gen mcr_share = real(mcripd) / real(ipdtot) if real(ipdtot) > 0 & !missing(real(mcripd))
gen mcd_share = real(mcdipd) / real(ipdtot) if real(ipdtot) > 0 & !missing(real(mcdipd))
* AHA estimates volumes for hospitals that did not report them: flag any estimated value
gen byte vol_est = 0
foreach e in esuropip esuropop evem eipdtot emcripd emcdipd {
    capture confirm variable `e'
    if !_rc quietly replace vol_est = 1 if real(`e') > 0 & !missing(real(`e'))
}
* which hospitals to rank: AHA community hospitals, short-term stay
gen byte community = (chc == "1") if inlist(chc, "1", "2")
gen byte shortstay = (los == "1") if inlist(los, "1", "2")

* ---- teaching and designations (AHA codes 1 = yes, 2 = no -> 1/0) ----------------------
foreach p in mapp3 mapp5 mapp8 mapp18 mapp19 mapp20 {
    gen byte `p'_n = cond(`p' == "1", 1, cond(`p' == "2", 0, .))
}
rename (mapp8_n mapp5_n mapp3_n mapp18_n mapp20_n mapp19_n) (teach_aamc medsch acgme cah scp rrc)

* ---- trauma: level; "not a trauma centre" only where the facilities section was answered ----
*   TRAUML90: 1 regional resource (level I), 2 community (level II), 3 rural (level III), 4+ other
gen byte trauma = .
replace trauma = 0 if traumhos == "0"
replace trauma = real(trauml90) if inlist(trauml90, "1", "2", "3")
replace trauma = 4 if traumhos == "1" & (real(trauml90) >= 4 | trauml90 == "")
label define trauma 0 "Not a trauma centre" 1 "Level I (regional resource)" 2 "Level II (community)" ///
    3 "Level III (rural)" 4 "Other or level not reported", replace
label values trauma trauma

* ---- services (missing = facilities section not answered, kept missing, NOT "no") ---------
foreach f in ortohos ortosys ortoven robohos robosys roboven opsrghos opsrgsys opsrgven {
    gen byte `f'_n = real(`f')
}
gen byte ortho = real(ortohos)
gen byte robot = real(robohos)
* "any" access (ANYORTO, ANYROBO, outpatient surgery): hospital, its health system, or a joint venture
egen byte anyorto  = rowmax(ortohos_n ortosys_n ortoven_n)
egen byte anyrobo  = rowmax(robohos_n robosys_n roboven_n)
egen byte anyopsrg = rowmax(opsrghos_n opsrgsys_n opsrgven_n)
gen byte asc    = real(jntamb)                     // ambulatory surgery centre (answered by few)
gen byte reh_n  = real(reh)                        // rural emergency hospital

* ---- geography ------------------------------------------------------------------------
gen byte cbsa3 = cond(cbsatype == "Metro", 1, cond(cbsatype == "Micro", 2, cond(cbsatype == "Rural", 3, .)))
label define cbsa3 1 "Metropolitan" 2 "Micropolitan" 3 "Rural", replace
label values cbsa3 cbsa3
* Census division from the state FIPS code (AHA DIVNAME is the METROPOLITAN division)
gen byte division = .
replace division = 1 if inlist(stfips, 9, 23, 25, 33, 44, 50)
replace division = 2 if inlist(stfips, 34, 36, 42)
replace division = 3 if inlist(stfips, 17, 18, 26, 39, 55)
replace division = 4 if inlist(stfips, 19, 20, 27, 29, 31, 38, 46)
replace division = 5 if inlist(stfips, 10, 11, 12, 13, 24, 37, 45, 51, 54)
replace division = 6 if inlist(stfips, 1, 21, 28, 47)
replace division = 7 if inlist(stfips, 5, 22, 40, 48)
replace division = 8 if inlist(stfips, 4, 8, 16, 30, 32, 35, 49, 56)
replace division = 9 if inlist(stfips, 2, 6, 15, 41, 53)
label define division 1 "New England" 2 "Middle Atlantic" 3 "East North Central" 4 "West North Central" ///
    5 "South Atlantic" 6 "East South Central" 7 "West South Central" 8 "Mountain" 9 "Pacific", replace
label values division division            // territories stay missing
gen byte system = (strtrim(sysid) != "")

* ---- optional: hospital ZCTA (for the drive-time matrix) ----------------------------------
if "$ZIPFILE" != "" {
    preserve
        import delimited using "$ZIPFILE", varnames(1) stringcols(1 7 8) clear
        keep zip zcta parent_zcta
        gen str5 zcta5 = cond(zcta == "TRUE", zip, parent_zcta)
        rename zip zip5
        keep zip5 zcta5
        tempfile zx
        save `zx'
    restore
    merge m:1 zip5 using `zx', keep(master match) nogen
    gen long hzcta = real(zcta5)
    quietly count if missing(hzcta)
    di as txt "  hospitals without a ZCTA from their ZIP: " r(N)
    drop zcta5
}

* ---- optional: hospital ZCTA as it appears in the drive-time matrix ----------------------
*   The matrix uses 2010 ZCTAs. A hospital whose ZCTA is not a matrix destination
*   (often a campus's own single-site ZIP, e.g. 21287 Johns Hopkins) is moved to
*   the nearest matrix ZCTA by straight-line distance from the hospital's own
*   latitude/longitude, if that ZCTA lies within MAXSNAP miles. Hospitals with no
*   matrix ZCTA that close (territories: the matrix covers the 50 states and DC)
*   keep hzcta_m missing and cannot be hubs or destinations.
global MATRIXFILE ""   // optional: a stacked matrix, to add hzcta_m here; build/hubdist_build_data.do adds it for the release
global MAXSNAP    10     // miles
if "$MATRIXFILE" != "" & "$ZIPFILE" != "" {
    tempfile mlist mcoord near
    preserve
        use dzcta using "$MATRIXFILE", clear
        contract dzcta
        drop _freq
        rename dzcta mzcta
        save `mlist'
        import delimited using "$ZIPFILE", varnames(1) stringcols(1 7) clear
        keep if zcta == "TRUE"
        gen long mzcta = real(zip)
        rename (lat lng) (mlat mlon)
        keep mzcta mlat mlon
        merge 1:1 mzcta using `mlist', keep(match) nogen     // matrix ZCTAs with coordinates
        save `mcoord'
    restore
    gen long mzcta = hzcta
    merge m:1 mzcta using `mlist', keep(master match) gen(_inm)
    drop mzcta
    gen long hzcta_m = hzcta if _inm == 3
    quietly count if _inm == 1
    di as txt "  hospital ZCTAs not in the matrix: " r(N)
    preserve
        keep if _inm == 1
        keep ccn lat lon
        cross using `mcoord'
        gen double snap_mi = 3958.8 * 2 * asin(sqrt(sin((mlat - lat) * _pi / 360)^2 + ///
            cos(lat * _pi / 180) * cos(mlat * _pi / 180) * sin((mlon - lon) * _pi / 360)^2))
        bysort ccn (snap_mi): keep if _n == 1
        keep ccn mzcta snap_mi
        save `near'
    restore
    merge 1:1 ccn using `near', keep(master match) nogen
    gen byte hzcta_src = cond(_inm == 3, 1, cond(snap_mi <= $MAXSNAP, 2, 3))
    replace hzcta_m = mzcta if hzcta_src == 2
    label define hzsrc 1 "Own ZCTA in matrix" 2 "Moved to nearest matrix ZCTA" 3 "No matrix ZCTA within MAXSNAP", replace
    label values hzcta_src hzsrc
    label variable hzcta_m   "Hospital ZCTA in the drive-time matrix"
    label variable hzcta_src "How hzcta_m was assigned"
    label variable snap_mi   "Miles from hospital to the matrix ZCTA it was moved to"
    tab hzcta_src
    list ccn hname state hzcta hzcta_m snap_mi if hzcta_src == 2, clean noobs
    drop _inm mzcta
}

* ---- labels and save --------------------------------------------------------------------
label variable ccn        "CMS Certification Number"
label variable genmedsurg "General medical and surgical hospital"
label variable own        "Ownership"
label variable beds       "Total hospital beds"
label variable surgtot    "Surgical operations, inpatient + outpatient"
label variable surgip     "Inpatient surgical operations"
label variable teach_aamc "Major teaching (AAMC member)"
label variable medsch     "Medical school affiliation"
label variable acgme      "ACGME residency programme"
label variable cah        "Critical access hospital"
label variable scp        "Sole community provider"
label variable rrc        "Rural referral centre"
label variable trauma     "Trauma centre level"
label variable ortho      "Orthopaedic services"
label variable anyorto    "Orthopaedic services: hospital, system or joint venture"
label variable anyopsrg   "Outpatient surgery: hospital, system or joint venture"
label variable asc        "Ambulatory surgery centre"
label variable reh_n      "Rural emergency hospital"
label variable surgop     "Outpatient surgical operations"
label variable admits     "Total admissions"
label variable ipdays     "Total inpatient days"
label variable edvisits   "Emergency department visits"
label variable mcr_share  "Medicare share of inpatient days"
label variable mcd_share  "Medicaid share of inpatient days"
label variable vol_est    "Any volume or payer field estimated by AHA"
label variable community  "AHA community hospital"
label variable shortstay  "Short-term stay hospital"
label variable anyrobo    "Robotic surgery: hospital, system or joint venture"
label variable hosptype   "Ownership (3 groups)"
label variable servre     "Primary service group"
label variable bsc_n      "Bed size (AHA code)"
label variable robot      "Robotic surgery"
label variable cbsa3      "Core-based statistical area"
label variable division   "Census division"
label variable system     "Member of a health system"
label variable lat        "Latitude"
label variable lon        "Longitude"
label variable zip5       "ZIP code (5-digit)"
label define yesno 0 "No" 1 "Yes", replace
label values genmedsurg teach_aamc medsch acgme cah scp rrc ortho robot anyorto anyrobo anyopsrg asc ///
    reh_n vol_est community shortstay system yesno

local hz ""
foreach v in hzcta hzcta_m hzcta_src snap_mi {
    capture confirm variable `v'
    if !_rc local hz `hz' `v'
}
drop bsc
rename bsc_n bsc
label values bsc bsc
keep ccn aha_id hname state stfips zip5 `hz' lat lon serv servre genmedsurg own hosptype bsc beds ///
     surgtot surgip surgop admits ipdays edvisits mcr_share mcd_share vol_est community shortstay ///
     teach_aamc medsch acgme cah scp rrc trauma ortho robot anyorto anyrobo anyopsrg asc reh_n ///
     cbsa3 division system
rename reh_n reh
order ccn aha_id hname state zip5
compress
save "$AHAOUT", replace
di as res "Saved $AHAOUT: " _N " hospitals with a CCN"
tab1 own bsc trauma cbsa3 community shortstay vol_est, missing
summarize surgip surgop edvisits mcr_share mcd_share, detail
