*! _hubdist_datadir 1.0.0  05dec2026  Brook I. Martin
*! https://github.com/BrookMartin/hubdist
*! Where hubdist's installed data are: dir(), else global HUBDIST_DATA, else the
*! folder recorded by hubdist_setup, else PERSONAL/hubdist_data.
program define _hubdist_datadir, rclass
    version 16
    syntax [, DIR(string)]
    if `"`dir'"' == "" & `"$HUBDIST_DATA"' != "" local dir `"$HUBDIST_DATA"'
    if `"`dir'"' == "" {
        local ptr `"`c(sysdir_personal)'hubdist_datadir.txt"'
        capture confirm file `"`ptr'"'
        if !_rc {
            tempname fh
            file open `fh' using `"`ptr'"', read text
            file read `fh' line
            file close `fh'
            local dir = strtrim(`"`line'"')
        }
    }
    if `"`dir'"' == "" local dir `"`c(sysdir_personal)'hubdist_data"'
    * drop a trailing separator
    if inlist(substr(`"`dir'"', -1, 1), "/", char(92)) local dir = substr(`"`dir'"', 1, strlen(`"`dir'"') - 1)
    return local dir `"`dir'"'
end
