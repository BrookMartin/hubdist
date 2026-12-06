{smcl}
{* *! version 1.1.0  05dec2026}{...}
{vieweralsosee "hubdist" "help hubdist"}{...}
{title:Title}

{phang}
{bf:hubdist_setup} {hline 2} Install the data that {helpb hubdist} uses by default


{title:Syntax}

{p 8 16 2}
{cmd:hubdist_setup} [{cmd:,} {opt dir(folder)} {opt from(url|folder)} {opt tag(name)} {opt raw} {opt replace}
{opt source(github|figshare)} {opt hufile(zip|folder)}]


{title:Description}

{pstd}
{cmd:hubdist_setup} downloads, once, the files that {cmd:hubdist} uses when you do not give
your own: the Hu et al. (2020) ZCTA-to-ZCTA drive-time matrix (two files, 123,013,582 pairs),
ZCTA centroids, an area file by 5-digit ZIP with RUCA, ADI and SDI, and an AHA hospital
file by CCN. The files come from
the {browse "https://github.com/BrookMartin/hubdist/releases":hubdist release on GitHub}. The
matrix is large (about 2 GB on disk); allow some minutes for the download.

{pstd}
Files already installed are skipped, so the command can be rerun after an interrupted
download. The folder used is recorded, so {cmd:hubdist} finds it in later sessions.

{pstd}
Installed files:

{p2colset 8 32 34 2}{...}
{p2col:{cmd:hubdist_matrix_1.dta}}drive-time matrix, trips up to 3 hours ({cmd:ozcta dzcta esttime estdist}){p_end}
{p2col:{cmd:hubdist_matrix_2.dta}}drive-time matrix, 3 to 6 hours{p_end}
{p2col:{cmd:zcta_coords.dta}}ZCTA centroids: {cmd:zcta lat lon}{p_end}
{p2col:{cmd:area_zip.dta}}by ZIP: {cmd:zip5 zcta zcta_m} (ZCTA in the matrix), RUCA, ADI, SDI, census division{p_end}
{p2col:{cmd:adi_zip.dta}}ADI by ZIP, with coverage{p_end}
{p2col:{cmd:hospitals_aha2023.dta}}AHA FY2023 hospitals, one row per CCN: characteristics and {cmd:hzcta_m}{p_end}
{p2col:{cmd:raw/}}with {opt raw}: the source files (AHA, SimpleMaps, RUCA, ADI, SDI, HUD crosswalk){p_end}
{p2colreset}{...}


{title:Options}

{phang}
{opt dir(folder)} is where the files go; default {cmd:hubdist_data} in your PERSONAL ado
folder ({cmd:sysdir}). Use it for a shared drive. {cmd:hubdist} then finds the folder by
itself.

{phang}
{opt from(url|folder)} is where the files come from; default the GitHub release. If your
network blocks the download, fetch the files by hand from the release page, put them in
one folder and give that folder here.

{phang}
{opt tag(name)} is the release to download; default {cmd:data-v1}.

{phang}
{opt raw} also downloads the source files, into {cmd:raw/}, for rebuilding the area files
with the programs in {cmd:prep/}.

{phang}
{opt replace} downloads again files that are already installed.

{phang}
{opt source(figshare)} builds the drive-time matrix from the authors' own archive on
Figshare ({browse "https://doi.org/10.6084/m9.figshare.31719763"}) instead of the GitHub
release. The archive is about 2 GB and also holds an ArcGIS toolkit and the user guide;
{cmd:hubdist_setup} unzips it, finds the two matrix files ({cmd:NA_OD_*.csv}) and imports
them, which takes longer and needs several GB of memory. Use it if GitHub is blocked, or to
build from the original files. The area files still come from the GitHub release (or
{opt from()}).

{phang}
{opt hufile(zip|folder)} gives the Figshare archive, or the folder it was unzipped to, if
you downloaded it yourself; implies {cmd:source(figshare)}.


{title:Examples}

{phang2}{cmd:. hubdist_setup}{p_end}
{phang2}{cmd:. hubdist_setup, dir("S:/shared/hubdist_data")}{p_end}
{phang2}{cmd:. hubdist_setup, from("C:/Downloads/hubdist_release")}{p_end}
{phang2}{cmd:. hubdist_setup, source(figshare)}{p_end}
{phang2}{cmd:. hubdist_setup, hufile("C:/Downloads/31719763.zip")}{p_end}


{title:Stored results}

{p2colset 5 20 24 2}{...}
{p2col:{cmd:r(dir)}}the data folder{p_end}
{p2col:{cmd:r(N_matrix)}}rows in the drive-time matrix{p_end}
{p2colreset}{...}


{title:Data and licences}

{pstd}
The data are redistributed with permission of their owners. Each keeps its own terms: before
using the files, read the terms of each source and obtain your own access where the
source requires it (for example, register with the Neighborhood Atlas for the ADI). Please
cite each source you use; see {help hubdist##references:help hubdist}.


{title:Author}

{pstd}
Brook I. Martin, {browse "https://github.com/BrookMartin/hubdist"}{p_end}
