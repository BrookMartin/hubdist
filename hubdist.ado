*! hubdist 0.6.0  19dec2026  Brook I. Martin
*! https://github.com/BrookMartin/hubdist
*! Distance and drive time from every origin ZCTA to the nearest hub facility,
*! from a ZCTA-to-ZCTA drive-time matrix (e.g. Hu et al. 2020). Hubs are a list
*! given by the user, or the top share of a ranked list (several shares in one
*! pass through the matrix). Optional: nearest facility of any kind and the
*! differential distance; straight-line estimates beyond the matrix.
*
*  hubdist [using <matrix>], hubs(<file>) [options]
*
*  Installed data (hubdist_setup, run once) are the defaults:
*    matrix      Hu et al. (2020), when using is omitted
*    coords()    ZCTA centroids, with their elevation (elev_ft)
*    zips()      area file by 5-digit ZIP (RUCA, ADI, SDI, ACS income, poverty,
*                education and uninsured, elevation, census division):
*                results are by ZIP unless nozips is given
*    hospital    AHA 2023 hospital file: its characteristics are attached to every
*                facility in hubs() and anyhosp() whose ID is a CCN (nohospchars to
*                turn off; hospfile() for another file), so restrict(), hubif() and
*                rank() can use them and they are returned for the nearest hub;
*                anyhosp(installed) uses it as the set of all hospitals
*    hubs()      may give only a CCN, or a ZIP code (hubzip(), default zip5),
*                instead of a matrix ZCTA
*    datadir()   folder of the installed data, if not the one hubdist_setup used
*
*  <matrix>  .dta, one row per origin-destination ZCTA pair, each ZCTA to itself
*            included; read in chunks, never whole
*  hubs()    .dta of facilities: an ID and the facility's ZCTA in the matrix
*
*  Which facilities are hubs
*    restrict(exp)      keep only facilities where exp is true, before anything
*                       else: they are neither hubs nor ranked (e.g. exclude
*                       children's hospitals: restrict(servre != 3)); with
*                       rank(), this sets the pool the percentiles come from
*    (default)          every remaining row of hubs() is a hub
*    hubif(exp)         only rows where exp is true, e.g. hubif(decile >= 8)
*    rank(var)          rank facilities by var (higher = more intense) and take
*    top(numlist)       the top share(s), e.g. top(0.2 0.1)          [0.2]
*    lowbetter          lower values of rank() are more intense
*    within(var)        rank within groups of var (e.g. census region)
*    A facility is a hub when its rank() value reaches the group's
*    (1 - top) percentile; ties at the cut-off are all hubs.
*
*  Other options
*    hubid(name) hubzcta(name)    ID and matrix ZCTA in hubs()/anyhosp() [ccn hzcta_m]
*    prefix(name)                 name of the hub variables              [hub]
*                                 with top(): prefix + share, e.g. hub20 hub10
*    anyhosp(file)   all facilities that provide the service (hubs are added):
*                    nearest of them (any_*) and differential distance
*    anyif(exp)      keep only facilities of anyhosp() where exp is true
*    Missing values count as large in Stata: hubif(decile >= 8) is also true where
*    decile is missing; write hubif(decile >= 8 & !missing(decile)).
*    origin() dest() time() dist()   matrix variables [ozcta dzcta esttime estdist]
*    by(dist|time)   nearest by road distance or by drive time       [dist]
*    beyond(drop|line)  origins with no hub inside the matrix: missing, or a
*                    straight-line estimate with the Hu et al. long-trip
*                    calibration (miles = 20.86 + 1.18 x straight-line miles;
*                    minutes = 33.91 + 0.88 x straight-line minutes at 50 mph),
*                    floored at maxtime() and at the origin's longest matrix pair
*    coords(file) czcta() clat() clon()   ZCTA coordinates for beyond(line) and
*                                         for zips() snapping [zcta lat lon]
*    celev(name)     elevation variable [elev_ft]. Nearest hub (S_elev_ft): the
*                    facility's own elevation where hubs()/anyhosp() has it (the
*                    installed hospital file does, at each hospital's location),
*                    else its ZCTA centroid's from coords(); S_elev_src says which.
*                    Origin (elev_ft): the ZIP's ZCTA centroid from zips() (the
*                    installed area file), else the matrix ZCTA's from coords()
*    zips(file)      ZIP-to-ZCTA crosswalk, with any ZIP-level covariates
*                    (e.g. area_zip.dta): results are returned one row per ZIP,
*                    ready to merge to patients by 5-digit ZIP, with every other
*                    variable of the file attached. ZIPs whose ZCTA is not in the
*                    matrix use the nearest matrix ZCTA within maxsnap() miles
*                    (needs coords())
*    zipvar(name) zipzcta(name)   ZIP and ZCTA variables in zips()   [zip5 zcta]
*    maxsnap(#)      miles                                           [10]
*    maxtime(#)      the matrix's time limit in minutes              [360]
*    chunk(#)        matrix rows read at a time                      [10000000]
*    saving(file[, replace])
*
*  Result in memory: one row per origin ZCTA in the matrix (one per ZIP with
*  zips()), for each hub set S
*    S_dist S_time S_id S_zcta S_src   (src: 1 matrix, 2 straight-line, 3 none)
*    S_<var> for every other variable in hubs() (e.g. teaching status, bed size):
*    the characteristics of the nearest hub, attached automatically
*    S_elev_ft S_elev_src and elev_ft: elevation of the nearest hub (its location,
*    or its ZCTA centroid) and of the origin (ZCTA centroid)
*    with anyhosp(): any_* and diff_S_dist diff_S_time (diff_dist, diff_time
*    when there is a single hub set)
*------------------------------------------------------------------------------

program define hubdist, rclass
    version 16
    syntax [using/], HUBs(string) [HUBID(name) HUBZcta(name) HUBZip(name) NOZips DATAdir(string) HOSPfile(string) NOHOSPchars HUBIF(string) RESTRict(string) ANYIF(string) RANK(name) ///
        TOP(numlist >0 <=1) LOWbetter WITHin(name) PREfix(name) ANYhosp(string) ///
        ORIGin(name) DEST(name) TIME(name) DIST(name) BY(string) BEYond(string) ///
        COORDs(string) CZcta(name) CLat(name) CLon(name) CELev(name) CHUNK(integer 10000000) ///
        MAXTime(real 360) ZIPs(string) ZIPVar(name) ZIPZcta(name) MAXSnap(real 10) ///
        SAVing(string)]

    foreach o in hubid:ccn hubzcta:hzcta_m origin:ozcta dest:dzcta time:esttime ///
                 dist:estdist by:dist beyond:drop czcta:zcta clat:lat clon:lon prefix:hub ///
                 zipvar:zip5 zipzcta:zcta hubzip:zip5 celev:elev_ft {
        gettoken nm df : o, parse(":")
        local df = substr("`df'", 2, .)
        if "``nm''" == "" local `nm' `df'
    }
    * ---- installed data (hubdist_setup) as defaults --------------------------------------
    if `"`datadir'"' != "" _hubdist_datadir, dir(`"`datadir'"')
    else                   _hubdist_datadir
    local dd `"`r(dir)'"'
    local xwalk `"`dd'/area_zip.dta"'
    if `"`using'"' == "" {
        local mfiles `"`"`dd'/hubdist_matrix_1.dta"' `"`dd'/hubdist_matrix_2.dta"'"'
        foreach mf of local mfiles {
            capture confirm file `"`mf'"'
            if _rc _hubdist_err `"no matrix given (using) and none installed in `dd': run {cmd:hubdist_setup} once, or give {cmd:using} {it:matrix.dta}"'
        }
        di as txt "matrix: Hu et al. (2020), installed in " as res `"`dd'"'
    }
    else local mfiles `"`"`using'"'"'
    local hinst `"`dd'/hospitals_aha2023.dta"'
    if "`nohospchars'" != "" local hospfile ""
    else if `"`hospfile'"' == "" {
        capture confirm file `"`hinst'"'
        if !_rc local hospfile `"`hinst'"'
    }
    if `"`hubs'"' == "installed" {
        capture confirm file `"`hinst'"'
        if _rc _hubdist_err `"hubs(installed) needs the installed hospital file: run {cmd:hubdist_setup}"'
        local hubs `"`hinst'"'
    }
    if `"`anyhosp'"' == "installed" {
        capture confirm file `"`hinst'"'
        if _rc _hubdist_err `"anyhosp(installed) needs the installed hospital file: run {cmd:hubdist_setup}"'
        local anyhosp `"`hinst'"'
    }
    if `"`coords'"' == "" {
        capture confirm file `"`dd'/zcta_coords.dta"'
        if !_rc local coords `"`dd'/zcta_coords.dta"'
    }
    if `"`zips'"' == "" & "`nozips'" == "" {
        capture confirm file `"`xwalk'"'
        if !_rc {
            local zips `"`xwalk'"'
            di as txt "results by ZIP code, with the installed area file (nozips for results by ZCTA)"
        }
    }

    if !inlist("`by'", "dist", "time")         _hubdist_err "by() must be dist or time"
    if !inlist("`beyond'", "drop", "line")     _hubdist_err "beyond() must be drop or line"
    if "`beyond'" == "line" & "`coords'" == "" _hubdist_err "beyond(line) needs coords()"
    if "`top'" != "" & "`rank'" == ""          _hubdist_err "top() needs rank()"
    if "`within'" != "" & "`rank'" == ""       _hubdist_err "within() needs rank()"
    if "`lowbetter'" != "" & "`rank'" == ""    _hubdist_err "lowbetter needs rank()"
    if `"`hubif'"' != "" & "`rank'" != ""      _hubdist_err "use hubif() or rank(), not both (restrict() sets the pool for rank())"
    if `"`anyif'"' != "" & "`anyhosp'" == ""   _hubdist_err "anyif() needs anyhosp()"
    if "`rank'" != "" & "`top'" == ""          local top 0.2
    foreach mf of local mfiles {
        confirm file `"`mf'"'
    }
    confirm file "`hubs'"
    if "`anyhosp'" != "" confirm file "`anyhosp'"
    if `"`hospfile'"' != "" confirm file `"`hospfile'"'
    if "`coords'"  != "" confirm file "`coords'"
    if "`zips'"    != "" confirm file "`zips'"
    local key = cond("`by'" == "time", "_t", "_d")

    tempfile base dt orgs oc cf ec fe
    * ==== 1. facilities, and the hub set(s) each belongs to ===============================
    use "`hubs'", clear
    confirm variable `hubid'
    if `"`hospfile'"' != "" _hubdist_hc, hubid(`hubid') hospfile(`"`hospfile'"') what(hubs())
    _hubdist_hz, hubzcta(`hubzcta') hubzip(`hubzip') xwalk(`"`xwalk'"') what(hubs())
    if "`rank'" != "" confirm numeric variable `rank'
    quietly count if missing(`hubzcta')
    if r(N) di as txt "facilities without a matrix ZCTA (ignored): " r(N)
    quietly drop if missing(`hubzcta')
    if `"`restrict'"' != "" {
        quietly count if !(`restrict')
        di as txt "facilities excluded by restrict(): " r(N)
        quietly keep if `restrict'
    }
    * every other variable of hubs() is a characteristic of the facility
    unab allv : *
    local excl `hubid' `hubzcta' `celev'  // the rank score is kept as a characteristic;
                                          // elevation is handled in step 4
    local chars : list allv - excl
    if "`chars'" != "" {
        preserve
            keep `hubid' `chars'
            quietly duplicates drop `hubid', force
            quietly save "`cf'"
        restore
    }
    local sets ""
    if "`rank'" == "" {
        if `"`hubif'"' != "" gen byte _in_`prefix' = (`hubif')
        else                 gen byte _in_`prefix' = 1
        local sets `prefix'
    }
    else {
        quietly count if missing(`rank')
        if r(N) di as txt "facilities without a rank() value (never hubs): " r(N)
        local byo = cond("`within'" != "", "by(`within')", "")
        foreach t of numlist `top' {
            local nm = "`prefix'" + string(round(100 * `t'), "%02.0f")
            local p  = cond("`lowbetter'" == "", 100 * (1 - `t'), 100 * `t')
            tempvar q
            quietly egen `q' = pctile(`rank'), p(`p') `byo'
            if "`lowbetter'" == "" gen byte _in_`nm' = (`rank' >= `q') if !missing(`rank', `q')
            else                   gen byte _in_`nm' = (`rank' <= `q') if !missing(`rank', `q')
            quietly replace _in_`nm' = 0 if missing(_in_`nm')
            drop `q'
            local sets `sets' `nm'
        }
    }
    local felv ""
    capture confirm numeric variable `celev'
    if !_rc local felv `celev'
    keep `hubid' `hubzcta' `rank' _in_* `felv'
    local allsets `sets'
    if "`anyhosp'" != "" {
        gen byte _in_any = 0
        foreach s of local sets {
            quietly replace _in_any = 1 if _in_`s'           // every hub is also a facility
        }
        preserve
            use "`anyhosp'", clear
            confirm variable `hubid'
            if `"`hospfile'"' != "" _hubdist_hc, hubid(`hubid') hospfile(`"`hospfile'"') what(anyhosp())
            _hubdist_hz, hubzcta(`hubzcta') hubzip(`hubzip') xwalk(`"`xwalk'"') what(anyhosp())
            if `"`anyif'"' != "" {
                quietly count if !(`anyif')
                di as txt "facilities excluded by anyif(): " r(N)
                quietly keep if `anyif'
            }
            local afelv ""
            capture confirm numeric variable `celev'
            if !_rc local afelv `celev'
            keep `hubid' `hubzcta' `afelv'
            quietly drop if missing(`hubzcta')
            gen byte _in_any = 1
            tempfile ah
            quietly save "`ah'"
        restore
        append using "`ah'"
        foreach s of local sets {
            quietly replace _in_`s' = 0 if missing(_in_`s')
        }
        local allsets `sets' any
    }
    rename (`hubid' `hubzcta') (_id _dz)
    * the facilities' own elevations (e.g. at each hospital's location), where given
    capture confirm variable `celev'
    if !_rc rename `celev' _fel
    else    gen double _fel = .
    quietly save "`base'"
    preserve
        keep _id _fel
        quietly drop if missing(_fel)
        if _N quietly duplicates drop _id, force           // none: e.g. facilities given by ZIP
        local nfel = _N
        quietly save "`fe'"
    restore

    * one row per destination ZCTA; for each set, the facility it stands for
    * (highest-ranked in a ranked set, else the lowest ID)
    local first 1
    foreach s of local allsets {
        use "`base'", clear
        quietly keep if _in_`s' == 1
        quietly count
        local nf_`s' = r(N)
        if "`rank'" != "" & "`s'" != "any" {
            if "`lowbetter'" == "" gsort _dz -`rank' _id
            else                   gsort _dz `rank' _id
        }
        else sort _dz _id
        quietly by _dz: keep if _n == 1
        local nz_`s' = _N
        keep _dz _id
        rename _id _id_`s'
        gen byte _in_`s' = 1
        if !`first' quietly merge 1:1 _dz using "`dt'", nogen
        quietly save "`dt'", replace
        local first 0
    }
    foreach s of local allsets {
        quietly replace _in_`s' = 0 if missing(_in_`s')
    }
    quietly save "`dt'", replace
    di as txt _n "hubdist: nearest facility by `by'"
    foreach s of local allsets {
        local lab = cond("`s'" == "any", "any facility (hubs included)", "`s'")
        di as txt "  `lab': " as res `nf_`s'' as txt " facilities in " as res `nz_`s'' as txt " ZCTAs"
        return scalar N_fac_`s' = `nf_`s''
    }

    * ==== 2. one pass through the matrix ===============================================
    foreach s of local allsets {
        tempfile a_`s'
    }
    local first 1
    local nmf : word count `mfiles'
    local imf 0
    foreach mf of local mfiles {
    local ++imf
    quietly describe using `"`mf'"'
    local N = r(N)
    forvalues a0 = 1(`chunk')`N' {
        local b0 = min(`a0' + `chunk' - 1, `N')
        local pt = cond(`nmf' > 1, " (file `imf' of `nmf')", "")
        di as txt "  rows " %12.0fc `a0' " to " %12.0fc `b0' " of " %12.0fc `N' "`pt'"
        use `origin' `dest' `time' `dist' in `a0'/`b0' using `"`mf'"', clear
        rename (`origin' `dest' `time' `dist') (_oz _dz _t _d)
        preserve                                       // every origin, and its longest pair
            keep _oz _d
            quietly collapse (max) _dmax = _d, by(_oz)
            if !`first' {
                append using "`orgs'"
                quietly collapse (max) _dmax, by(_oz)
            }
            quietly save "`orgs'", replace
        restore
        quietly merge m:1 _dz using "`dt'", keep(match) nogen
        foreach s of local allsets {
            preserve
                quietly keep if _in_`s' == 1
                keep _oz _dz _t _d _id_`s'
                if !`first' append using "`a_`s''"
                sort _oz `key' _id_`s'
                quietly by _oz: keep if _n == 1
                quietly save "`a_`s''", replace
            restore
        }
        local first 0
    }
    }

    * ==== 3. per set: beyond the matrix, labels =========================================
    if "`coords'" != "" {
        use `czcta' `clat' `clon' using "`coords'", clear
        rename (`czcta' `clat' `clon') (_oz _olat _olon)
        quietly save "`oc'"
    }
    foreach s of local allsets {
        use "`a_`s''", clear
        rename _id_`s' _id
        gen byte _src = 1
        quietly save "`a_`s''", replace
        if "`beyond'" == "line" {
            tempfile miss hc
            use "`orgs'", clear
            quietly merge 1:1 _oz using "`a_`s''", keep(master) keepusing(_src) nogen
            capture drop _src
            if _N {
                quietly merge 1:1 _oz using "`oc'", keep(master match) nogen
                quietly count if missing(_olat)
                if r(N) di as txt "  `s': origins beyond the matrix without coordinates (left missing): " r(N)
                quietly drop if missing(_olat)
                quietly save "`miss'"
                use _dz _id_`s' _in_`s' using "`dt'", clear
                quietly keep if _in_`s' == 1
                rename (_dz _id_`s') (_oz _id)
                quietly merge 1:1 _oz using "`oc'", keep(match) nogen
                rename (_oz _olat _olon) (_dz _hlat _hlon)
                keep _dz _id _hlat _hlon
                quietly save "`hc'"
                use "`miss'", clear
                if _N {
                    cross using "`hc'"
                    gen double _g = 3958.8 * 2 * asin(sqrt(sin((_hlat - _olat) * _pi / 360)^2 + ///
                        cos(_olat * _pi / 180) * cos(_hlat * _pi / 180) * sin((_hlon - _olon) * _pi / 360)^2))
                    gen double _d = 20.86 + 1.18 * _g
                    gen double _t = 33.91 + 0.88 * (_g / 50 * 60)
                    sort _oz `key' _id
                    quietly by _oz: keep if _n == 1
                    quietly replace _t = max(_t, `maxtime')      // the true trip exceeds the matrix limit
                    quietly replace _d = max(_d, _dmax)           // and the origin's longest matrix pair
                    keep _oz _dz _id _d _t
                    gen byte _src = 2
                    di as txt "  `s': origins given a straight-line estimate: " _N
                    append using "`a_`s''"
                    quietly save "`a_`s''", replace
                }
            }
        }
        use "`a_`s''", clear
        keep _oz _dz _id _d _t _src
        rename (_d _t _id _dz _src) (`s'_dist `s'_time `s'_id `s'_zcta `s'_src)
        local w = cond("`s'" == "any", "facility of any kind", "hub (`s')")
        label variable `s'_dist "Road distance to nearest `w' (miles)"
        label variable `s'_time "Drive time to nearest `w' (minutes)"
        label variable `s'_id   "ID of nearest `w'"
        label variable `s'_zcta "ZCTA of nearest `w'"
        label variable `s'_src  "Source of the distance to nearest `w'"
        quietly save "`a_`s''", replace
    }

    * ==== 4. one row per origin ========================================================
    use "`orgs'", clear
    drop _dmax
    foreach s of local allsets {
        quietly merge 1:1 _oz using "`a_`s''", nogen
    }
    label define hdsrc 1 "Drive-time matrix" 2 "Straight-line estimate" 3 "None: beyond the matrix", replace
    foreach s of local allsets {
        quietly replace `s'_src = 3 if missing(`s'_src)
        label values `s'_src hdsrc
    }
    if "`anyhosp'" != "" {
        local ns : word count `sets'
        foreach s of local sets {
            local dn = cond(`ns' == 1, "diff", "diff_`s'")
            gen double `dn'_dist = `s'_dist - any_dist
            gen double `dn'_time = `s'_time - any_time
            label variable `dn'_dist "Differential distance: nearest `s' minus nearest facility (miles)"
            label variable `dn'_time "Differential time: nearest `s' minus nearest facility (minutes)"
        }
    }
    * characteristics of the nearest hub
    if "`chars'" != "" {
        foreach s of local sets {
            tempfile cfs
            preserve
                use "`cf'", clear
                rename `hubid' `s'_id
                foreach v of local chars {
                    local nv = substr("`s'_`v'", 1, 32)
                    rename `v' `nv'
                }
                quietly save "`cfs'"
            restore
            quietly merge m:1 `s'_id using "`cfs'", keep(master match) nogen
        }
    }
    * elevation of the nearest hub: the facility's own (its location) where hubs() or
    * anyhosp() gave one, else its ZCTA centroid's from coords()
    local haselev 0
    if "`coords'" != "" {
        capture quietly describe `celev' using "`coords'"
        if !_rc {
            local haselev 1
            preserve
                use `czcta' `celev' using "`coords'", clear
                rename (`czcta' `celev') (_ez _elev)
                quietly drop if missing(_ez)
                quietly duplicates drop _ez, force
                quietly save "`ec'"
            restore
        }
        else {
            di as txt "no `celev' in coords(): ZCTA-centroid elevations not attached"
            if `"`coords'"' == `"`dd'/zcta_coords.dta"' di as txt "  (installed data from before hubdist 0.6: {cmd:hubdist_setup, replace} adds them)"
        }
    }
    if `haselev' | `nfel' {
        label define hdelsrc 1 "Facility location" 2 "ZCTA centroid", replace
        foreach s of local allsets {
            local nv = substr("`s'_`celev'", 1, 32)
            local ns = substr("`s'_elev_src", 1, 32)
            local w  = cond("`s'" == "any", "facility of any kind", "hub (`s')")
            if `nfel' {
                tempfile fes
                preserve
                    use "`fe'", clear
                    rename _id `s'_id
                    quietly save "`fes'"
                restore
                quietly merge m:1 `s'_id using "`fes'", keep(master match) nogen
            }
            else gen double _fel = .
            gen byte `ns' = 1 if !missing(_fel)
            if `haselev' {
                gen long _ez = `s'_zcta
                quietly merge m:1 _ez using "`ec'", keep(master match) keepusing(_elev) nogen
                quietly replace `ns' = 2 if missing(_fel) & !missing(_elev)
                quietly replace _fel = _elev if missing(_fel)
                drop _ez _elev
            }
            rename _fel `nv'
            label variable `nv' "Elevation of nearest `w' (`celev')"
            label variable `ns' "Where the elevation of nearest `w' was taken"
            label values `ns' hdelsrc
        }
    }
    rename _oz `origin'
    label variable `origin' "Origin ZCTA"
    order `origin'

    * ==== 5. by ZIP code ==============================================================
    if "`zips'" != "" {
        tempfile zres um mo snap
        quietly save "`zres'"
        use "`zips'", clear
        confirm variable `zipvar' `zipzcta'
        gen long _oz = `zipzcta'
        quietly merge m:1 _oz using "`orgs'", keep(master match) keepusing(_dmax) gen(_inmat)
        drop _dmax
        gen byte zcta_src = 1 if _inmat == 3
        quietly count if _inmat == 1 & !missing(_oz)
        local nun = r(N)
        if `nun' & "`coords'" != "" {
            preserve
                quietly keep if _inmat == 1 & !missing(_oz)
                keep _oz
                quietly duplicates drop
                quietly merge 1:1 _oz using "`oc'", keep(match) nogen
                gen long _blk = ceil(_n / 50)
                quietly save "`um'"
                use "`orgs'", clear
                keep _oz
                quietly merge 1:1 _oz using "`oc'", keep(match) nogen
                rename (_oz _olat _olon) (_mz _mlat _mlon)
                quietly save "`mo'"
                use "`um'", clear
                quietly summarize _blk
                local nb = r(max)
                local first 1
                forvalues k = 1/`nb' {
                    use "`um'" if _blk == `k', clear
                    cross using "`mo'"
                    gen double zcta_snap_mi = 3958.8 * 2 * asin(sqrt(sin((_mlat - _olat) * _pi / 360)^2 + ///
                        cos(_olat * _pi / 180) * cos(_mlat * _pi / 180) * sin((_mlon - _olon) * _pi / 360)^2))
                    sort _oz zcta_snap_mi
                    quietly by _oz: keep if _n == 1
                    keep _oz _mz zcta_snap_mi
                    if !`first' append using "`snap'"
                    quietly save "`snap'", replace
                    local first 0
                }
                quietly keep if zcta_snap_mi <= `maxsnap'
                quietly save "`snap'", replace
            restore
            quietly merge m:1 _oz using "`snap'", keep(master match) nogen
            quietly replace zcta_src = 2 if missing(zcta_src) & !missing(_mz)
            quietly replace _oz = _mz if zcta_src == 2
            drop _mz
            label variable zcta_snap_mi "Miles from the ZIP's ZCTA to the matrix ZCTA used"
        }
        quietly replace zcta_src = 3 if missing(zcta_src)
        drop _inmat
        label define zsrc 1 "Own ZCTA in matrix" 2 "Nearest matrix ZCTA (within maxsnap)" 3 "No matrix ZCTA", replace
        label values zcta_src zsrc
        label variable zcta_src "How the ZIP was placed in the matrix"
        rename _oz `origin'
        quietly merge m:1 `origin' using "`zres'", keep(master match) nogen
        label variable `origin' "Matrix ZCTA used for the ZIP"
        order `zipvar' `zipzcta' zcta_src `origin'
        foreach k in 1 2 3 {
            quietly count if zcta_src == `k'
            local z`k' = r(N)
        }
        di as txt _n "ZIP codes: " as res _N as txt "; own ZCTA in the matrix: " as res `z1' ///
            as txt "; nearest matrix ZCTA: " as res `z2' as txt "; none (e.g. territories): " as res `z3'
        return scalar N_zips = _N
        return scalar N_zips_snapped = `z2'
        return scalar N_zips_none = `z3'
    }

    * elevation of the origin: the ZIP's own from zips() if it has one, else the
    * centroid of the matrix ZCTA used for the origin
    if `haselev' {
        capture confirm variable `celev'
        if _rc {
            gen long _ez = `origin'
            quietly merge m:1 _ez using "`ec'", keep(master match) keepusing(_elev) nogen
            drop _ez
            rename _elev `celev'
            label variable `celev' "Elevation of the origin's matrix ZCTA centroid (`celev')"
        }
    }

    quietly count
    return scalar N_rows = r(N)
    di as txt _n "Rows (" cond(`"`zips'"' != "", "ZIP codes", "origin ZCTAs") "): " as res r(N)
    di as txt %-28s "Set" %12s "from matrix" %16s "straight-line" %8s "none" %14s "median dist"
    foreach s of local allsets {
        foreach k in 1 2 3 {
            quietly count if `s'_src == `k'
            local c`k' = r(N)
        }
        quietly summarize `s'_dist, detail
        di as txt %-28s "`s'" as res %12.0fc `c1' %16.0fc `c2' %8.0fc `c3' %14.1f r(p50)
        return scalar N_matrix_`s' = `c1'
        return scalar N_line_`s'   = `c2'
        return scalar N_none_`s'   = `c3'
    }
    return local sets "`allsets'"
    if "`saving'" != "" save `saving'
end

* hospital characteristics by CCN: every variable of the hospital file that the
* facility file does not already have (the hospital file's own CCN is not kept)
program define _hubdist_hc
    syntax , HUBID(name) HOSPfile(string) WHAT(string)
    tempvar key mm
    capture confirm string variable `hubid'
    if _rc gen str6 `key' = string(`hubid', "%06.0f")
    else   gen str6 `key' = upper(strtrim(`hubid'))
    unab mv : *
    preserve
        use `"`hospfile'"', clear
        confirm variable ccn
        rename ccn `key'
        unab hv : *
        local dup : list mv & hv
        local dup : list dup - key
        if "`dup'" != "" drop `dup'
        quietly duplicates drop `key', force
        tempfile h
        quietly save "`h'"
    restore
    quietly merge m:1 `key' using "`h'", keep(master match) gen(`mm')
    quietly count if `mm' == 3
    di as txt "`what': hospital characteristics attached by CCN for " as res r(N) as txt " of " as res _N as txt " facilities"
end

* the facility's matrix ZCTA: hubzcta() if the file has it (or the hospital file
* gave it), else from its ZIP code through the installed area file (zcta_m: the
* ZIP's ZCTA, or the nearest one in the matrix)
program define _hubdist_hz
    syntax , HUBZcta(name) HUBZip(name) XWALK(string) WHAT(string)
    capture confirm variable `hubzcta'
    local has = !_rc
    if `has' {
        quietly count if missing(`hubzcta')
        if r(N) == 0 exit
    }
    capture confirm variable `hubzip'
    if _rc {
        if `has' exit
        di as err "`what' has neither `hubzcta' (matrix ZCTA) nor `hubzip' (ZIP code), and its IDs are not CCNs of the installed hospital file; see hubzcta() and hubzip()"
        exit 111
    }
    capture confirm file `"`xwalk'"'
    if _rc {
        if `has' exit
        di as err "`what' gives ZIP codes (`hubzip'): mapping them to the matrix needs the installed area file; run hubdist_setup"
        exit 601
    }
    tempvar z zm
    capture confirm string variable `hubzip'
    if _rc gen str5 `z' = string(`hubzip', "%05.0f")
    else   gen str5 `z' = substr("00000" + strtrim(substr(`hubzip', 1, 5)), -5, 5)
    preserve
        use zip5 zcta_m using `"`xwalk'"', clear
        rename (zip5 zcta_m) (`z' `zm')
        tempfile x
        quietly save "`x'"
    restore
    quietly merge m:1 `z' using "`x'", keep(master match) nogen
    if `has' {
        quietly count if missing(`hubzcta') & !missing(`zm')
        local nf = r(N)
        quietly replace `hubzcta' = `zm' if missing(`hubzcta')
        di as txt "`what': matrix ZCTA taken from the ZIP code (`hubzip') for `nf' facilities"
    }
    else {
        gen long `hubzcta' = `zm'
        quietly count if missing(`hubzcta')
        di as txt "`what': matrix ZCTA taken from the ZIP code (`hubzip'); facilities without one: " r(N)
    }
end

program define _hubdist_err
    di as err `0'
    exit 198
end
