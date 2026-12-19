*! hubdist_setup 1.2.0  19dec2026  Brook I. Martin
*! https://github.com/BrookMartin/hubdist
*! Downloads the data hubdist uses by default (run once):
*!   hubdist_matrix_1.dta, hubdist_matrix_2.dta  Hu et al. (2020) drive-time matrix
*!   zcta_coords.dta  area_zip.dta  adi_zip.dta    ZCTA centroids and elevation; area file by ZIP
*!   hospitals_aha2023.dta                         AHA FY2023 hospitals, by CCN
*!   raw/ (with option raw)                        the source files
*
*  hubdist_setup [, dir(folder) from(url or folder) tag(name) raw replace
*                  source(github|figshare) hufile(zip or folder)]
*
*  source(figshare) builds the matrix from the authors' own archive on Figshare
*  (https://doi.org/10.6084/m9.figshare.31719763) instead of the GitHub release;
*  hufile() gives that archive, or the folder it was unzipped to, if already downloaded
*------------------------------------------------------------------------------
program define hubdist_setup, rclass
    version 16
    syntax [, DIR(string) FROM(string) TAG(string) RAW REPLACE SOURCE(string) HUFile(string)]
    if "`source'" == "" local source github
    if !inlist("`source'", "github", "figshare") {
        di as err "source() must be github or figshare"
        exit 198
    }
    if `"`hufile'"' != "" local source figshare

    if "`tag'" == "" local tag "data-v2"
    local rel "https://github.com/BrookMartin/hubdist/releases/tag/`tag'"
    if `"`from'"' == "" local from "https://github.com/BrookMartin/hubdist/releases/download/`tag'"
    if inlist(substr(`"`from'"', -1, 1), "/", char(92)) local from = substr(`"`from'"', 1, strlen(`"`from'"') - 1)
    if `"`dir'"' != "" _hubdist_datadir, dir(`"`dir'"')
    else               _hubdist_datadir
    local dir `"`r(dir)'"'

    * ---- the folder ---------------------------------------------------------------------------
    foreach d in `"`c(sysdir_oldplace)'"' `"`c(sysdir_personal)'"' `"`dir'"' {
        capture mkdir `"`d'"'
    }
    mata: st_local("ok", strofreal(direxists(st_local("dir"))))
    if !`ok' {
        di as err `"could not create the folder `dir'; give an existing folder with dir()"'
        exit 693
    }
    di as txt _n "hubdist data folder: " as res `"`dir'"'

    * ---- download -------------------------------------------------------------------------------
    if "`source'" == "figshare" {
        local hopt ""
        if `"`hufile'"' != "" local hopt `"hufile(`"`hufile'"')"'
        _hubdist_figshare, dir(`"`dir'"') `hopt' `replace'
        local files zcta_coords.dta area_zip.dta adi_zip.dta hospitals_aha2023.dta
    }
    else local files hubdist_matrix_1.zip hubdist_matrix_2.zip zcta_coords.dta area_zip.dta adi_zip.dta hospitals_aha2023.dta
    if "`raw'" != "" local files `files' hubdist_raw.zip
    local home `"`c(pwd)'"'
    foreach f of local files {
        local israw = ("`f'" == "hubdist_raw.zip")
        local isz   = (substr("`f'", -4, 4) == ".zip")
        local made  = cond(`isz' & !`israw', subinstr("`f'", ".zip", ".dta", 1), "`f'")
        if `israw' local made "raw/uszips.csv"
        capture confirm file `"`dir'/`made'"'
        if !_rc & "`replace'" == "" {
            di as txt "  `f': already installed (replace to download again)"
            continue
        }
        di as txt "  `f': downloading ..." _continue
        local rc 0
        local copied = (`"`from'"' != `"`dir'"')
        if `copied' {
            capture copy `"`from'/`f'"' `"`dir'/`f'"', replace
            local rc = _rc
        }
        if `rc' {
            di as err _n `"could not copy `from'/`f' (error `rc')"'
            di as err `"Download the files by hand from `rel',"'
            di as err `"save them in one folder and run: hubdist_setup, from("that folder")"'
            exit `rc'
        }
        di as txt " done"
        if `isz' {
            local into `"`dir'"'
            if `israw' {
                local into `"`dir'/raw"'
                capture mkdir `"`into'"'
            }
            quietly cd `"`into'"'
            capture quietly unzipfile `"`dir'/`f'"', replace
            local rc = _rc
            if `rc' di as err _n "could not unzip `f' (error `rc')"
            quietly cd `"`home'"'
            if `rc' exit `rc'
            if `copied' erase `"`dir'/`f'"'
        }
    }

    * ---- check the matrix ---------------------------------------------------------------------
    local N 0
    forvalues k = 1/2 {
        quietly describe ozcta dzcta esttime estdist using `"`dir'/hubdist_matrix_`k'.dta"'
        local N = `N' + r(N)
    }
    di as txt "  drive-time matrix rows: " as res %15.0fc `N'
    if `N' != 123013582 di as err "  (expected 123,013,582: the download may be incomplete; rerun with replace)"
    return scalar N_matrix = `N'

    * ---- remember a folder other than the default ---------------------------------------------
    tempname fh
    quietly file open `fh' using `"`c(sysdir_personal)'hubdist_datadir.txt"', write text replace
    file write `fh' `"`dir'"' _n
    file close `fh'
    return local dir `"`dir'"'

    di as txt _n "hubdist is ready: {cmd:hubdist, hubs(}{it:yourfile}{cmd:)} uses these files by default."
    di as txt "Please cite the data you use (see {help hubdist##references:help hubdist}):"
    di as txt "  drive times: Hu Y, Wang C, Li R, Wang F. J Transp Geogr 2020;86:102770"
    di as txt "  ADI: Kind AJH, Buckingham W. N Engl J Med 2018;378:2456-2458, and the Neighborhood Atlas"
    di as txt "  hospitals: American Hospital Association, AHA Annual Survey Database FY2023"
    di as txt "  RUCA: USDA ERS 2020; SDI: Robert Graham Center 2022; ZIP codes: SimpleMaps"
end

* ---- the matrix from the authors' Figshare archive -----------------------------------------
program define _hubdist_figshare
    syntax , DIR(string) [HUFile(string) REPLACE]
    capture confirm file `"`dir'/hubdist_matrix_1.dta"'
    local h1 = !_rc
    capture confirm file `"`dir'/hubdist_matrix_2.dta"'
    if !_rc & `h1' & "`replace'" == "" {
        di as txt "  drive-time matrix: already installed (replace to build it again)"
        exit
    }
    local fs `"`dir'/figshare"'
    capture mkdir `"`fs'"'
    local home `"`c(pwd)'"'
    * 1. the archive: given, or downloaded
    local isdir 0
    if `"`hufile'"' != "" {
        mata: st_local("isdir", strofreal(direxists(st_local("hufile"))))
        if `isdir' local fs `"`hufile'"'
        else {
            confirm file `"`hufile'"'
            local zip `"`hufile'"'
        }
    }
    else {
        local zip `"`fs'/hu_figshare.zip"'
        local url "https://figshare.com/ndownloader/articles/31719763"
        di as txt "  downloading the Hu et al. archive from Figshare (about 2 GB) ..." _continue
        capture copy "`url'" `"`zip'"', replace
        if _rc {
            local rc = _rc
            di as err _n "could not download `url' (error `rc')."
            di as err "Download the archive by hand from https://doi.org/10.6084/m9.figshare.31719763"
            di as err `"and run: hubdist_setup, source(figshare) hufile("path to the .zip or its unzipped folder")"'
            exit `rc'
        }
        di as txt " done"
    }
    * 2. unzip, then any archives inside it (one level)
    if !`isdir' {
        quietly cd `"`fs'"'
        capture noisily unzipfile `"`zip'"', replace
        local rc = _rc
        quietly cd `"`home'"'
        if `rc' {
            di as err "could not unzip the archive in Stata; unzip it yourself and give the folder in hufile()"
            exit `rc'
        }
    }
    mata: _hd_find(st_local("fs"), "*.zip", "inner")
    local zip_fwd = subinstr(`"`zip'"', char(92), "/", .)
    foreach z of local inner {
        if subinstr(`"`z'"', char(92), "/", .) == `"`zip_fwd'"' continue
        mata: st_local("zd", pathgetparent(st_local("z")))
        quietly cd `"`zd'"'
        capture noisily unzipfile `"`z'"', replace
        quietly cd `"`home'"'
    }
    * 3. the two matrix files: NA_OD_*.csv, the 3-6 hour one is part 2
    mata: _hd_find(st_local("fs"), "*.csv", "csvs")
    local p1 ""
    local p2 ""
    foreach c of local csvs {
        mata: st_local("b", strlower(pathbasename(st_local("c"))))
        if substr("`b'", 1, 5) != "na_od" continue
        if strpos("`b'", "3-6") local p2 `"`c'"'
        else                    local p1 `"`c'"'
    }
    if `"`p1'"' == "" | `"`p2'"' == "" {
        di as err "could not find both matrix files (NA_OD_*.csv) in `fs'. CSV files found:"
        foreach c of local csvs {
            di as err `"  `c'"'
        }
        exit 601
    }
    * 4. import each and save in Stata format
    local k 0
    foreach c in `"`p1'"' `"`p2'"' {
        local ++k
        di as txt `"  importing `c' (this takes a while and needs several GB of memory) ..."'
        import delimited using `"`c'"', varnames(1) case(lower) clear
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
        quietly save `"`dir'/hubdist_matrix_`k'.dta"', replace
        di as txt "    saved hubdist_matrix_`k'.dta: " %15.0fc _N " rows"
    }
    clear
    di as txt `"  the downloaded and unzipped files in `fs' are no longer needed and can be deleted"'
end

mata:
string colvector _hd_findr(string scalar d, string scalar pat)
{
    string colvector f, s
    string scalar b
    real scalar i
    f = dir(d, "files", pat, 1)
    s = dir(d, "dirs", "*", 1)
    for (i = 1; i <= rows(s); i++) {
        b = pathbasename(s[i])
        if (b != "." & b != ".." & b != "__MACOSX") f = f \ _hd_findr(s[i], pat)
    }
    return(f)
}
void _hd_find(string scalar d, string scalar pat, string scalar mac)
{
    string colvector f
    string scalar out
    real scalar i
    f = _hd_findr(d, pat)
    out = ""
    for (i = 1; i <= rows(f); i++) out = out + " " + char(96) + char(34) + f[i] + char(34) + char(39)
    st_local(mac, out)
}
end
