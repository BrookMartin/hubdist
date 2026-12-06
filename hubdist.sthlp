{smcl}
{* *! version 0.5.0  05dec2026}{...}
{vieweralsosee "hubdist_setup" "help hubdist_setup"}{...}
{vieweralsosee "[D] merge" "help merge"}{...}
{vieweralsosee "[R] pctile" "help pctile"}{...}
{viewerjumpto "Syntax" "hubdist##syntax"}{...}
{viewerjumpto "Installed data" "hubdist##installed"}{...}
{viewerjumpto "Description" "hubdist##description"}{...}
{viewerjumpto "Options" "hubdist##options"}{...}
{viewerjumpto "Remarks" "hubdist##remarks"}{...}
{viewerjumpto "Examples" "hubdist##examples"}{...}
{viewerjumpto "Stored results" "hubdist##results"}{...}
{viewerjumpto "References" "hubdist##references"}{...}
{title:Title}

{phang}
{bf:hubdist} {hline 2} Road distance and drive time from every ZCTA or ZIP code to the
nearest hub facility, from a ZCTA-to-ZCTA drive-time matrix


{marker syntax}{...}
{title:Syntax}

{p 8 16 2}
{cmd:hubdist} [{cmd:using} {it:matrix.dta}]{cmd:,} {opth hubs(filename)} [{it:options}]

{pstd}
Run {helpb hubdist_setup} once first: it installs the drive-time matrix and the ZIP area
file that {cmd:hubdist} uses by default. With them, {cmd:hubdist, hubs(}{it:myhubs.dta}{cmd:)}
is enough.

{synoptset 28 tabbed}{...}
{synopthdr}
{synoptline}
{syntab:Required}
{synopt:{opth hubs(filename)}}facilities ({cmd:installed}: every AHA hospital): an ID (a CCN for hospitals), and the matrix ZCTA or ZIP code if not a CCN; any characteristics{p_end}

{syntab:Which facilities are hubs}
{synopt:{opt restr:ict(exp)}}drop facilities where {it:exp} is false, before anything else{p_end}
{synopt:{opt hubif(exp)}}hubs are the rows of {cmd:hubs()} where {it:exp} is true; default all rows{p_end}
{synopt:{opth rank(varname)}}rank facilities by {it:varname}; hubs are the top share(s){p_end}
{synopt:{opth top(numlist)}}share(s) of facilities that are hubs, each in (0,1]; default {cmd:0.2}{p_end}
{synopt:{opt low:better}}lower values of {cmd:rank()} are more intense{p_end}
{synopt:{opth with:in(varname)}}rank within groups of {it:varname}, e.g. census division{p_end}

{syntab:Comparison facilities}
{synopt:{opth any:hosp(filename)}}all facilities that provide the service ({cmd:installed}: every AHA hospital); adds nearest facility and differential distance{p_end}
{synopt:{opt anyif(exp)}}keep only facilities of {cmd:anyhosp()} where {it:exp} is true{p_end}

{syntab:Variable names}
{synopt:{opth hubid(name)}}facility ID in {cmd:hubs()} and {cmd:anyhosp()}; default {cmd:ccn}{p_end}
{synopt:{opth hubz:cta(name)}}facility's matrix ZCTA; default {cmd:hzcta_m}{p_end}
{synopt:{opth hubzip(name)}}facility's 5-digit ZIP, used when {cmd:hubzcta()} is not in the file; default {cmd:zip5}{p_end}
{synopt:{opth pre:fix(name)}}stub of the hub variables; default {cmd:hub}{p_end}
{synopt:{opth orig:in(name)} {opth dest(name)}}matrix origin and destination ZCTA; default {cmd:ozcta dzcta}{p_end}
{synopt:{opth time(name)} {opth dist(name)}}matrix minutes and miles; default {cmd:esttime estdist}{p_end}

{syntab:Distance}
{synopt:{opt by(dist|time)}}nearest by road distance or by drive time; default {cmd:dist}{p_end}
{synopt:{opt bey:ond(drop|line)}}origins with no hub inside the matrix: missing, or a straight-line estimate; default {cmd:drop}{p_end}
{synopt:{opth coord:s(filename)}}ZCTA coordinates, for {cmd:beyond(line)} and {cmd:zips()}; default: installed{p_end}
{synopt:{opth cz:cta(name)} {opth cla:t(name)} {opth clo:n(name)}}variables in {cmd:coords()}; default {cmd:zcta lat lon}{p_end}
{synopt:{opt maxt:ime(#)}}the matrix's time limit in minutes; default {cmd:360}{p_end}

{syntab:Output}
{synopt:{opth zip:s(filename)}}ZIP-to-ZCTA crosswalk with ZIP-level covariates; results one row per ZIP; default: installed area file{p_end}
{synopt:{opt noz:ips}}results one row per origin ZCTA instead of per ZIP{p_end}
{synopt:{opth hosp:file(filename)}}hospital file whose characteristics are attached by CCN; default: installed AHA file{p_end}
{synopt:{opt nohosp:chars}}do not attach hospital characteristics{p_end}
{synopt:{opth data:dir(string)}}folder of the installed data, if not the one {cmd:hubdist_setup} used{p_end}
{synopt:{opth zipv:ar(name)} {opth zipz:cta(name)}}ZIP and ZCTA variables in {cmd:zips()}; default {cmd:zip5 zcta}{p_end}
{synopt:{opt maxs:nap(#)}}miles to the nearest matrix ZCTA for ZIPs outside the matrix; default {cmd:10}{p_end}
{synopt:{opt sav:ing(filename[, replace])}}save the result{p_end}
{synopt:{opt chunk(#)}}matrix rows read at a time; default {cmd:10000000}{p_end}
{synoptline}
{p 4 6 2}
{cmd:hubif()} and {cmd:rank()} cannot be combined; use {cmd:restrict()} to limit the pool that {cmd:rank()} works on.{p_end}


{marker installed}{...}
{title:Installed data}

{pstd}
{helpb hubdist_setup} downloads these files once (about 2 GB in all) into a data folder,
and {cmd:hubdist} uses them whenever the matching option is not given:

{p2colset 8 30 32 2}{...}
{p2col:{it:matrix}}Hu et al. (2020) ZCTA-to-ZCTA drive-time matrix: 123,013,582 pairs within 6 hours, in two files; used when {cmd:using} is omitted{p_end}
{p2col:{cmd:coords()}}{cmd:zcta_coords.dta}: ZCTA centroids (SimpleMaps){p_end}
{p2col:{cmd:zips()}}{cmd:area_zip.dta}: one row per 5-digit ZIP with its ZCTA, its ZCTA in the matrix ({cmd:zcta_m}), RUCA 2020 codes, the ADI and SDI, and census division{p_end}
{p2col:{cmd:hubzip()}}{cmd:area_zip.dta} also places facilities given by ZIP code{p_end}
{p2col:{cmd:hospfile()}}{cmd:hospitals_aha2023.dta}: AHA FY2023 hospitals, one row per CCN, with their matrix ZCTA and characteristics (below){p_end}
{p2colreset}{...}

{pstd}
{bf:Hospital characteristics.} When the IDs in {cmd:hubs()} (and {cmd:anyhosp()}) are CMS
Certification Numbers, every variable of the hospital file that your file does not already
have is merged in by CCN before anything else. So a file with nothing but CCNs is enough:
each hospital's matrix ZCTA comes from the hospital file; {cmd:restrict()}, {cmd:hubif()},
{cmd:rank()} and {cmd:anyif()} can use the AHA variables; and they are returned for the
nearest hub ({it:prefix}{cmd:_}{it:varname}). Facilities whose ID is not a CCN are
left as they are. The variables:

{p2colset 8 24 26 2}{...}
{p2col:{cmd:hname state zip5}}name and location; {cmd:lat lon}, {cmd:stfips}, {cmd:hzcta}, {cmd:hzcta_m}{p_end}
{p2col:{cmd:servre serv}}primary service group (7 groups; 3 = children's), AHA service code; {cmd:genmedsurg}{p_end}
{p2col:{cmd:own hosptype}}ownership (4 groups; 3 groups){p_end}
{p2col:{cmd:bsc beds}}AHA bed-size code (8 groups), total beds{p_end}
{p2col:{cmd:teach_aamc medsch acgme}}AAMC member, medical school affiliation, residency programme{p_end}
{p2col:{cmd:trauma}}trauma centre level (0 none, 1-4){p_end}
{p2col:{cmd:cah scp rrc reh}}critical access, sole community provider, rural referral centre, rural emergency hospital{p_end}
{p2col:{cmd:ortho anyorto robot anyrobo anyopsrg asc}}orthopaedic, robotic and outpatient surgery services (hospital, or hospital/system/joint venture), ambulatory surgery centre{p_end}
{p2col:{cmd:surgtot surgip surgop admits ipdays edvisits}}volumes{p_end}
{p2col:{cmd:mcr_share mcd_share vol_est}}Medicare and Medicaid shares of inpatient days; any field estimated by AHA{p_end}
{p2col:{cmd:community shortstay system}}AHA community hospital, short-term stay, health-system member{p_end}
{p2col:{cmd:cbsa3 division}}CBSA type (metropolitan, micropolitan, rural), census division{p_end}
{p2colreset}{...}

{pstd}
{cmd:adi_zip.dta} (ADI by ZIP, with its coverage) is installed as well. Each default
can be replaced with your own file. Please cite the sources ({help hubdist##references:References}).


{marker description}{...}
{title:Description}

{pstd}
{cmd:hubdist} finds, for every origin ZCTA in a ZCTA-to-ZCTA drive-time matrix, the
nearest {it:hub} facility and the road distance and drive time to it. Hubs can be any
facilities: high-intensity spine-surgery hospitals, Level I trauma centres, cardiac
centres, and so on. They are defined in one of two ways:

{phang2}1. {bf:A pre-specified list}: every row of {cmd:hubs()}, or the rows chosen by {cmd:hubif()}.{p_end}
{phang2}2. {bf:A ranked list}: {cmd:hubs()} holds every facility with a score in {cmd:rank()}, and
the hubs are the top share(s) given in {cmd:top()}. Several shares are done in one
pass through the matrix.{p_end}

{pstd}
The matrix is read in chunks and never loaded whole, so a national matrix of over 100
million rows runs on an ordinary computer. Every other variable of {cmd:hubs()} is
attached as a characteristic of the nearest hub. With {cmd:zips()}, results are returned
one row per 5-digit ZIP code, with the crosswalk's covariates attached, ready to merge
to patient records.

{pstd}
The result replaces the data in memory.


{marker options}{...}
{title:Options}

{dlgtab:Required}

{phang}
{opth hubs(filename)} is a .dta file with one row per facility: the facility ID
({cmd:hubid()}) and either the facility's ZCTA in the matrix ({cmd:hubzcta()}) or its
5-digit ZIP code ({cmd:hubzip()}, string or numeric). A ZIP code is placed in the matrix
through the installed area file: its own ZCTA, or the nearest matrix ZCTA within 10 miles. Facilities with a
missing ZCTA are ignored, with a count. Every other variable is a characteristic of the
facility and is returned for the nearest hub as {it:prefix}{cmd:_}{it:varname}.

{dlgtab:Which facilities are hubs}

{phang}
{opt restrict(exp)} drops facilities where {it:exp} is false before anything else: they
are never hubs and, with {cmd:rank()}, are not in the pool from which the percentiles are
taken. For example, {cmd:restrict(servre != 3)} leaves out children's hospitals, so they
neither become hubs nor shift the top-20% cut-off.

{phang}
{opt hubif(exp)} selects the hubs from the rows of {cmd:hubs()}, e.g.
{cmd:hubif(decile >= 8 & !missing(decile))}. Without {cmd:hubif()} or {cmd:rank()},
every row is a hub.

{phang}
{opth rank(varname)} ranks facilities by a numeric score, higher meaning more intense.
A facility is a hub when its score reaches the {bind:(1 − {it:top})} percentile of the
pool; all facilities tied at the cut-off are hubs. Facilities with a missing score are
never hubs. The score is also returned as a characteristic.

{phang}
{opth top(numlist)} gives the share(s) of facilities that are hubs, e.g.
{cmd:top(0.2 0.1)} for the top 20% and top 10%. Each share gets its own variables, named
{it:prefix} followed by the share in percent ({cmd:hub20_dist}, {cmd:hub10_dist}).
Default {cmd:0.2} when {cmd:rank()} is given.

{phang}
{opt lowbetter} reverses the ranking: lower scores are more intense.

{phang}
{opth within(varname)} ranks within groups of {it:varname} (e.g. census division), so
each group has its own top share. The nearest hub may still lie in another group.

{dlgtab:Comparison facilities}

{phang}
{opth anyhosp(filename)} gives all facilities that provide the service, with the same ID
and ZCTA variables as {cmd:hubs()}. Hubs are added to it, so the nearest facility is never
farther than the nearest hub. Adds {cmd:any_dist}, {cmd:any_time} and the differential
distance and time ({cmd:diff_dist}, {cmd:diff_time}; with several hub sets,
{cmd:diff_}{it:S}{cmd:_dist} and {cmd:diff_}{it:S}{cmd:_time}), as in McClellan, McNeil and
Newhouse (1994).

{phang}
{opt anyif(exp)} keeps only the facilities of {cmd:anyhosp()} where {it:exp} is true,
e.g. {cmd:anyif(genmedsurg == 1)}.

{dlgtab:Distance}

{phang}
{opt by(dist|time)} chooses the nearest hub by road distance ({cmd:dist}, the default) or
by drive time ({cmd:time}). Both are returned either way, for the chosen hub.

{phang}
{opt beyond(drop|line)} handles origins with no hub inside the matrix (the Hu et al.
matrix holds pairs within 6 hours). {cmd:drop} leaves them missing. {cmd:line} computes
the straight-line distance to the nearest hub and converts it with the Hu et al. (2020)
long-trip calibration: miles = 20.86 + 1.18 × straight-line miles; minutes =
33.91 + 0.88 × straight-line minutes at 50 mph. The estimates are floored at
{cmd:maxtime()} and at the origin's longest pair in the matrix, since the true trip is
longer than any pair the matrix holds. Needs {cmd:coords()}.

{phang}
{opth coords(filename)} is a .dta file of ZCTA centroids: {cmd:czcta()}, {cmd:clat()} and
{cmd:clon()} in decimal degrees.

{phang}
{opt maxtime(#)} is the matrix's time limit in minutes; default {cmd:360}.

{dlgtab:Output}

{phang}
{opth zips(filename)} is a ZIP-to-ZCTA crosswalk, one row per 5-digit ZIP
({cmd:zipvar()}, {cmd:zipzcta()}), with any ZIP-level covariates (for example rurality,
area deprivation). The result has one row per ZIP with every variable of the file
attached. A ZIP whose ZCTA is not an origin in the matrix (PO-box and business ZIPs,
new ZCTAs) takes the nearest matrix ZCTA within {cmd:maxsnap()} miles; this needs
{cmd:coords()}. {cmd:zcta_src} records how each ZIP was placed (1 own ZCTA, 2 nearest
matrix ZCTA, 3 none) and {cmd:zcta_snap_mi} the miles moved. By default the installed
area file is used, so results are by ZIP whenever {helpb hubdist_setup} has been run.

{phang}
{opt nozips} returns one row per origin ZCTA in the matrix, without the area file.

{phang}
{opth hospfile(filename)} is a hospital file with one row per {cmd:ccn} (string) whose
variables are merged into {cmd:hubs()} and {cmd:anyhosp()} by CCN; default the installed
AHA file. {opt nohospchars} turns this off.

{phang}
{opt datadir(string)} gives the folder of the installed data, when it is not the folder
{cmd:hubdist_setup} recorded (for example on a shared drive). The global
{cmd:$HUBDIST_DATA}, if set, does the same.

{phang}
{opt chunk(#)} sets how many matrix rows are read at a time. Results do not depend on
it; lower it if memory runs short.

{phang}
{opt saving(filename[, replace])} saves the result.


{marker remarks}{...}
{title:Remarks}

{pstd}
{bf:The matrix.} {it:matrix.dta} has one row per origin-destination ZCTA pair, with each
ZCTA paired with itself (the within-area trip), so a patient who lives in a hub's ZCTA
gets that ZCTA's own distance rather than zero. The default variable names follow the
stacked Hu et al. (2020) files, {cmd:ozcta dzcta esttime estdist}, with distances in
miles and times in minutes. Any matrix of the same form can be used.

{pstd}
{bf:Result variables.} For each hub set {it:S} ({cmd:hub}, or {cmd:hub20}, {cmd:hub10} ...):

{p2colset 8 30 32 2}{...}
{p2col:{it:S}{cmd:_dist}}road distance to the nearest hub (miles){p_end}
{p2col:{it:S}{cmd:_time}}drive time to it (minutes){p_end}
{p2col:{it:S}{cmd:_id}}its ID{p_end}
{p2col:{it:S}{cmd:_zcta}}its ZCTA{p_end}
{p2col:{it:S}{cmd:_src}}1 from the matrix, 2 straight-line estimate, 3 none{p_end}
{p2col:{it:S}{cmd:_}{it:varname}}each characteristic of the nearest hub, from {cmd:hubs()}{p_end}
{p2colreset}{...}

{pstd}
{bf:Missing values.} Stata treats missing as larger than any number, so
{cmd:hubif(decile >= 8)} is also true where {cmd:decile} is missing. Write
{cmd:hubif(decile >= 8 & !missing(decile))}; the same holds for {cmd:restrict()} and
{cmd:anyif()}. With {cmd:restrict(servre != 3)}, facilities with a missing
{cmd:servre} are kept.

{pstd}
{bf:Instrumental variables.} Distance to a high-intensity hub is used as an instrument for
treatment. Distance is strongly related to rurality and to area deprivation, which can
also affect outcomes. Adjusting for area covariates attached through {cmd:zips()}, and
using the differential distance from {cmd:anyhosp()} rather than the absolute distance,
reduces that confounding.


{marker examples}{...}
{title:Examples}

{pstd}Once only: install the default data{p_end}
{phang2}{cmd:. hubdist_setup}{p_end}

{pstd}Hospitals as hubs, from a list of CCNs only: location and AHA characteristics come
from the installed hospital file; results by ZIP with RUCA, ADI and SDI attached{p_end}
{phang2}{cmd:. hubdist, hubs(my_ccns.dta)}{p_end}

{pstd}Every Level I or II trauma centre as a hub, from the installed hospital file itself{p_end}
{phang2}{cmd:. hubdist, hubs(installed) hubif(inlist(trauma, 1, 2)) prefix(trauma)}{p_end}

{pstd}Facilities that are not hospitals, given by ZIP code{p_end}
{phang2}{cmd:. hubdist, hubs(cardiac_centres.dta) hubid(id) saving(dist_cardiac.dta, replace)}{p_end}

{pstd}Hubs chosen from a ranked list: the hospitals in the top two intensity deciles{p_end}
{phang2}{cmd:. hubdist, hubs(intensity.dta) hubif(decile >= 8 & !missing(decile))}{p_end}

{pstd}The top 20% and top 10% by an intensity score, in one pass, excluding children's
hospitals from the pool, with differential distance and straight-line estimates beyond
6 hours{p_end}
{phang2}{cmd:. hubdist, hubs(intensity.dta) rank(intensity) top(0.2 0.1) restrict(servre != 3) ///}{p_end}
{phang3}{cmd:anyhosp(installed) anyif(genmedsurg == 1) beyond(line) saving(hubiv_zip.dta, replace)}{p_end}

{pstd}Ranking within census divisions{p_end}
{phang2}{cmd:. hubdist, hubs(intensity.dta) rank(intensity) within(division)}{p_end}

{pstd}Your own matrix, results by ZCTA{p_end}
{phang2}{cmd:. hubdist using my_matrix.dta, hubs(myhubs.dta) nozips}{p_end}

{pstd}Merging the ZIP-level result to patients{p_end}
{phang2}{cmd:. use patients, clear}{p_end}
{phang2}{cmd:. merge m:1 zip5 using hubiv_zip.dta, keep(master match)}{p_end}


{marker results}{...}
{title:Stored results}

{pstd}
{cmd:hubdist} stores the following in {cmd:r()}:

{synoptset 22 tabbed}{...}
{p2col 5 22 26 2: Scalars}{p_end}
{synopt:{cmd:r(N_rows)}}rows of the result (origin ZCTAs, or ZIPs with {cmd:zips()}){p_end}
{synopt:{cmd:r(N_fac_}{it:S}{cmd:)}}facilities in set {it:S}{p_end}
{synopt:{cmd:r(N_matrix_}{it:S}{cmd:)}}rows with the distance from the matrix{p_end}
{synopt:{cmd:r(N_line_}{it:S}{cmd:)}}rows with a straight-line estimate{p_end}
{synopt:{cmd:r(N_none_}{it:S}{cmd:)}}rows with no distance{p_end}

{p2col 5 22 26 2: Macros}{p_end}
{synopt:{cmd:r(sets)}}names of the facility sets, e.g. {cmd:hub20 hub10 any}{p_end}
{p2colreset}{...}


{marker references}{...}
{title:References}

{phang}
Hu Y, Wang C, Li R, Wang F. 2020. Estimating a large drive time matrix between ZIP
codes in the United States: a differential sampling approach.
{it:Journal of Transport Geography} 86: 102770.
{browse "https://doi.org/10.1016/j.jtrangeo.2020.102770"}. Original data and toolkit:
{browse "https://github.com/spatialnetslab/us-zip-drive-time-matrix"}. The installed matrix
is redistributed, converted to Stata format, with the authors' permission.

{phang}
McClellan M, McNeil BJ, Newhouse JP. 1994. Does more intensive treatment of acute
myocardial infarction in the elderly reduce mortality? Analysis using instrumental
variables. {it:JAMA} 272: 859–866.

{pstd}
Installed data: please cite each source you use.

{phang}
Hospitals: American Hospital Association. AHA Annual Survey Database, Fiscal Year 2023.
{browse "https://www.ahadata.com/aha-annual-survey-database"}. Redistributed with permission.

{phang}
ZIP codes, ZIP-to-ZCTA assignments and ZCTA centroids: SimpleMaps. US ZIP Codes
Database. {browse "https://simplemaps.com/data/us-zips"}.

{phang}
RUCA: U.S. Department of Agriculture, Economic Research Service. 2020 Rural-Urban
Commuting Area Codes, ZIP code file.
{browse "https://www.ers.usda.gov/data-products/rural-urban-commuting-area-codes"}.

{phang}
ADI: University of Wisconsin School of Medicine and Public Health. 2024 Area Deprivation
Index. {browse "https://www.neighborhoodatlas.medicine.wisc.edu/"}. Kind AJH, Buckingham W.
2018. Making neighborhood disadvantage metrics accessible: the Neighborhood Atlas.
{it:New England Journal of Medicine} 378: 2456–2458. Redistributed with permission.

{phang}
SDI: Robert Graham Center. Social Deprivation Index, 2022.
{browse "https://www.graham-center.org/maps-data-tools/social-deprivation-index"}.
Butler DC, Petterson S, Phillips RL, Bazemore AW. 2013. Measures of social deprivation
that predict health care access and need within a rational area of primary care service
delivery. {it:Health Services Research} 48: 539–559.

{phang}
ZIP-to-tract weights for the ADI: U.S. Department of Housing and Urban Development.
HUD-USPS ZIP Code Crosswalk Files, Q4 2023.
{browse "https://www.huduser.gov/portal/datasets/usps_crosswalk.html"}.


{title:Author}

{pstd}
Brook I. Martin{p_end}

{pstd}
Source, issues and updates: {browse "https://github.com/BrookMartin/hubdist"}{p_end}

{pstd}
Data sources and how to build the input files: {browse "https://github.com/BrookMartin/hubdist#data-you-supply"}{p_end}
