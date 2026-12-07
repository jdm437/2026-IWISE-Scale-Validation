/*==============================================================================

  Stata replication code for "Validation of the Individual Water Insecurity
  Experiences Scale in 76 countries to assess prevalence and disparities"
  (Miller, Bose, Frongillo, & Young; not yet published).

  What this file does
    It runs every Stata analysis in the paper and it writes the four data files
    read by the Mplus measurement models. The Mplus input files are in the
    mplus/ folder. README.md gives the full instructions.

  How to run it
    1. Enter two paths under "User settings" below: the folder where results
       should be written and the dataset.
    2. Run the whole file.
    3. To re-run one section later, first run the User settings and Setup
       blocks (once in every Stata session), then the section. After
       Section 1 has been run, Sections 2-9, 12, and 13 can each be run on
       their own. Section 10 reads a file written by Section 9, and Section
       11 reads a file written by Section 10, so run Sections 9-11. README.md
       describes how to do this when the paths were passed as arguments.

  Sections and the tables and figures of the paper that come from each
     1  Data cleaning; item missingness                  Table S2
     2  Aim 1, reliability: Cronbach's alpha by country  Table S3
     3  Aim 2, validity: pooled prevalence ratios        Table S4a
     4  Aim 2, validity: prevalence ratios by country    Tables S4b-S4c
     5  Aim 4, prevalence: mean scores and categories    Tables S8a-S8b
     6  Aim 4, prevalence: item figure, observed items   not in the paper
     7  Aim 4, prevalence: item figures, imputed items   Figure 1
     8  Aim 4, prevalence: categories by country         Figure 2
     9  Aim 5, disparities: differences by country       Tables S9, S10a-S10d;
                                                         Figures S1-S4
    10  Aim 5, disparities: difference vs. prevalence    Figures S5-S8
    11  Aim 5, disparities: all four characteristics     Figure 3
    12  Aim 3, equivalence: MGCFA data files             Tables 1, S5
    13  Aim 3, equivalence: alignment data files         Tables S6a-S7b
    Tables 1 and S5 to S7b are compiled from the Mplus output (see README.md).

  What it writes inside the results folder
    Stata/    the cleaned analytic file and the data behind each figure
    Output/   tables (.xlsx) and figures (.png and .pdf)
    Logs/     one log per section
    Mplus/    the data files for the Mplus models

  Requirements : Stata 17 or later (developed in Stata 19). No user-written
                 commands are needed.
  Data         : GWP_IWISE_data.dta, the Gallup World Poll data for the
                 respondents who were administered the IWISE module (see
                 README.md, "Data").
  Reference    : "Young et al. 2021" in the comments is Young SL, Bethancourt
                 HJ, Ritter ZR, Frongillo EA. The Individual Water Insecurity
                 Experiences (IWISE) Scale: reliability, equivalence and
                 validity of an individual-level measure of water security.
                 BMJ Glob Health 2021;6(10):e006460.
  License      : MIT (see LICENSE). If this code contributes to your work,
                 please cite the paper for which this code was developed.

==============================================================================*/


*==============================================================================*
* USER SETTINGS                                                                *
*                                                                              *
*  This block is the only part of the file that needs editing.                 *
*==============================================================================*

* (1) Results folder. Everything this file writes goes in the subfolders
*     Stata/, Output/, Logs/, and Mplus/, which are created if they do not
*     exist. The results folder is also created if the folder that holds it
*     exists. Use forward slashes on every platform, for example
*       Windows : "C:/Users/yourname/Documents/IWISE_results"
*       Mac     : "/Users/yourname/Documents/IWISE_results"
global root "PATH/TO/RESULTS/FOLDER"

* (2) Full path to the dataset, GWP_IWISE_data.dta (see README.md, "Data").
global raw_file "PATH/TO/GWP_IWISE_data.dta"

* (3) Date stamp (YYYY_MM_DD) of the analytic file that Sections 2-13 read.
*     Leave it blank for a full run: Section 1 saves the analytic file under
*     today's date, and the later sections read that file. Enter a date, for
*     example "2026_12_03", only to re-run later sections against an analytic
*     file that Section 1 saved on an earlier day.
global data_date ""


*==============================================================================*
* SETUP                                                                        *
*                                                                              *
*  Run the User settings block and this block once in every Stata session.     *
*==============================================================================*

clear all
version 17
set more off
set linesize 100
capture log close _all

* Paths passed as arguments replace the two globals set above.
args arg_root arg_raw_file
if `"`arg_root'"'     != "" global root     `"`arg_root'"'
if `"`arg_raw_file'"' != "" global raw_file `"`arg_raw_file'"'

* Stop with a message if a path was not set or does not exist.
if `"$root"' == "" | `"$raw_file"' == "" | ///
   strpos(`"$root"', "PATH/TO") | strpos(`"$raw_file"', "PATH/TO") {
    di as err "Set global root and global raw_file under User settings, or"
    di as err "pass the two paths as arguments (see the top of this file)."
    exit 198
}
capture confirm file "$raw_file"
if _rc {
    di as err "Dataset not found: $raw_file"
    exit 601
}
capture mkdir "$root"
mata: st_local("root_exists", strofreal(direxists(st_global("root"))))
if !`root_exists' {
    di as err "Results folder not found and could not be created: $root"
    exit 601
}

* Subfolders of the results folder
global data  "$root/Stata"
global out   "$root/Output"
global logs  "$root/Logs"
global mplus "$root/Mplus"
foreach folder in "$data" "$out" "$logs" "$mplus" {
    capture mkdir "`folder'"
}

* Date stamp (YYYY_MM_DD) added to the name of every file written, except
* the four Mplus data files, which the Mplus input files read by name. The
* stamp is set once here so that a run that continues past midnight keeps a
* single stamp.
global today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
if "$data_date" == "" global data_date "$today"

* The 12 IWISE items, in the order asked. obs_items are the observed
* responses and imp_items the item-imputed versions (see Section 1.4).
global iwise_suffixes worry interrupt clothes plans food hands body drink ///
                      angry sleep none shame
global obs_items
global imp_items
foreach s of global iwise_suffixes {
    global obs_items $obs_items iwise_`s'
    global imp_items $imp_items iwise_`s'_imp
}

* Short names of the 12 items, in the same order, for figures and tables
global iwise_labels 1 "Worry"  2 "Interruption" 3 "Clothes"   4 "Plans" ///
                    5 "Food"   6 "Hands"        7 "Body"      8 "Drink" ///
                    9 "Anger" 10 "Sleep"       11 "No water" 12 "Shame"

* Names of the five regions, the value labels of region_combined (Section
* 1.9). The figures and the workbooks of Sections 7-9 take the names from
* here. The workbooks of Sections 2, 4, and 5 show the seven-category region
* variable supplied in the dataset.
global region_labels 1 "Sub-Saharan Africa"           ///
                     2 "Middle East and North Africa" ///
                     3 "Asia"                         ///
                     4 "Latin America"                ///
                     5 "Europe, Northern America, Australia"

* Country tables are sorted alphabetically on the country name after this
* pattern is removed from its start, so that the Republic of Congo sorts
* under C, the Arab Republic of Egypt under E, and The Gambia under G.
* "Democratic" is not removed: the Democratic Republic of Congo sorts under D.
global sortkey_strip "^(The |Republic of |Arab Republic of )"

* Decimal marker in figure text (axis labels, printed estimates, r values).
* The default is a period. For a middle dot (0·5), as some journals require,
* replace the line below with
*   global mdot = uchar(183)
* Logs and Excel tables always use a period.
global mdot "."

* The figures are drawn with the stcolor scheme, the default from Stata 18
* onward. Stata 17 does not include that scheme, so figures drawn in Stata 17
* use its default scheme and look different. The numbers are the same.
if c(stata_version) >= 18 set scheme stcolor

di as txt _newline "Setup complete."
di as txt "  Results folder : $root"
di as txt "  Dataset        : $raw_file"
di as txt "  Date stamp     : $today (analytic file read: $data_date)"


*==============================================================================*
* SECTION 1.  DATA CLEANING AND ITEM MISSINGNESS                               *
*                                                                              *
*  Purpose : Rename and recode the survey variables, build the variables used  *
*            in Sections 2-13, tabulate item missingness, and save the         *
*            analytic file.                                                    *
*  Method  : Gallup's "don't know" and "refused" codes are set to missing,     *
*            the water-insecurity categories and the indicators for the        *
*            disparity analyses are derived, and the survey design is          *
*            declared. The run stops (assert) if the sample size, the IWISE    *
*            scores, the imputed items, or the country names are not as        *
*            expected.                                                         *
*  Input   : GWP_IWISE_data.dta (global raw_file)                              *
*  Output  : Stata/IWISE_analytic_<date>.dta                                   *
*            Output/SuppTable_IWISE_item_missingness_<date>.xlsx (Table S2)    *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today "$today"
capture log close _all
log using "$logs/01_clean_iwise_gallup_`today'.smcl", replace name(clean_iwise)


*------------------------------------------------------------------------------*
* 1.1  Load the dataset
*------------------------------------------------------------------------------*
use "$raw_file", clear
describe, short

* Stop here if a variable this file needs is not in the dataset.
confirm variable wpid WP5 wave country country_name_world_bank ///
    wgt wgt_using wgtnorm_using strata globalregion            ///
    year_wave_wise year_wave_gallup_recent age employment      ///
    WP12 WP1219 WP1220 WP1220RECODED_1 WP1223 WP1230 WP3117    ///
    EMP_2010 INCOME_2 INCOME_5 degurba urban_imp               ///
    waterdissatisfied WIcat4 $obs_items $imp_items             ///
    iwisescore iwise12 iwisescore_imp iwise12_imp iwise4score iwise4
forvalues i = 21123/21134 {
    confirm variable WP`i'
}

* One row per respondent
isid wpid

* Palestine (WP5 == 39) was surveyed in 2022 (wave 17.1) and 2025 (wave 20.1).
* Only the 2022 wave is analyzed. The 2025 wave has no analysis weight
* (wgt_using and wgtnorm_using are missing), so it is dropped here.
drop if WP5 == 39 & wave == 20.1
assert !missing(wgtnorm_using)

* 90,166 respondents were administered the IWISE module (Table S2). If this
* assertion fails, the dataset is not the one analyzed in the paper.
assert _N == 90166


*------------------------------------------------------------------------------*
* 1.2  Rename variables
*------------------------------------------------------------------------------*
* The dataset already has derived versions of age and employment. They are
* kept under new names. The versions used in this file are taken from the
* Gallup items WP1220 and EMP_2010, so that every recode appears below.
rename age        age_orig
rename employment employment_orig
label variable age_orig        "Age as supplied in the dataset"
label variable employment_orig "Employment status as supplied in the dataset"

* Gallup names are replaced with the names used in this file.
rename WP12             hh_size_15plus
rename WP1219           gender
rename WP1220           age
rename WP1220RECODED_1  agecat
rename WP1223           marital
rename WP1230           children_u15
rename WP3117           edu
rename EMP_2010         employment
rename INCOME_2         hh_income_intl
rename INCOME_5         income_quintile
rename degurba          urbanicity
rename wgtnorm_using    wgt_norm
rename globalregion     region
rename wgt              weight
rename strata           stratum

* IWISE items: WP21123-WP21134 become iw1-iw12. Gallup codes 1-4 are recoded
* to 0-3, and "don't know" (8) and "refused" (9) are set to missing.
forvalues i = 1/12 {
    rename WP`=21122 + `i'' iw`i'
    recode iw`i' (1 = 0) (2 = 1) (3 = 2) (4 = 3) (8 9 = .)
}


*------------------------------------------------------------------------------*
* 1.3  Variable labels
*------------------------------------------------------------------------------*
* country is an alphabetical index, 1-76. WP5 is Gallup's own country code.
label variable wpid              "Gallup unique respondent ID"
label variable weight            "Gallup base sampling weight"
label variable wgt_norm          "Normalized weight (country sums to 1)"
label variable stratum           "Gallup sampling stratum"
label variable country           "Country (alphabetical index, 1-76)"
label variable region            "World region"

label variable age               "Age in years (continuous)"
label variable agecat            "Age (5 categories)"
label variable gender            "Gender"
label variable marital           "Marital status (raw, with DK/Refused)"
label variable children_u15      "Children <15 in household (raw)"
label variable hh_size_15plus    "Household residents 15+ (raw)"
label variable urbanicity        "Degree of urbanization"
label variable employment        "Employment status"
label variable hh_income_intl    "Annual household income (international $)"
label variable income_quintile   "Per-capita household income quintile"
label variable edu               "Education (raw Gallup)"
label variable waterdissatisfied "Dissatisfied with local water quality (0/1)"

label variable year_wave_wise          "Year/wave of IWISE module"
label variable year_wave_gallup_recent "Most recent Gallup interview year"


*------------------------------------------------------------------------------*
* 1.4  IWISE items: value labels and a check on the item versions
*------------------------------------------------------------------------------*
* The dataset holds three versions of the 12 items:
*   iw1-iw12       the Gallup items, recoded in Section 1.2
*   iwise_*        the same responses under descriptive names (iwise_worry,
*                  ..., iwise_shame), supplied in the dataset
*   iwise_*_imp    the item-imputed versions, supplied in the dataset.
*                  Missing items were singly imputed for respondents missing
*                  one to three of the 12 items (see README.md). This file
*                  does not re-create them; Section 1.13 checks which
*                  respondents have them.
* Sections 2-11 use iwise_* and iwise_*_imp. Sections 12 and 13 write iw1-iw12
* and iwise_*_imp to the Mplus data files.
label define iwiseL           ///
    0 "Never"                 ///
    1 "1-2 months"            ///
    2 "Some, not all, months" ///
    3 "Almost every month", replace
label values iw1-iw12 $imp_items iwiseL

* iw1-iw12 and iwise_* must hold the same responses.
local i = 0
foreach s of global iwise_suffixes {
    local ++i
    assert iw`i' == iwise_`s'
}


*------------------------------------------------------------------------------*
* 1.5  Check the IWISE scores
*------------------------------------------------------------------------------*
* The score supplied in the dataset must equal the sum of the 12 recoded
* items for every respondent who answered all 12, and it must be missing
* for everyone else. _total12 is missing for respondents who skipped an
* item, so one comparison checks both.
egen byte _nmiss12 = rowmiss(iw1-iw12)
egen int  _total12 = rowtotal(iw1-iw12) if _nmiss12 == 0
assert iwisescore == _total12
drop _nmiss12 _total12

* The same holds for the item-imputed score and the 12 imputed items.
egen byte _nmiss12 = rowmiss($imp_items)
egen int  _total12 = rowtotal($imp_items) if _nmiss12 == 0
assert iwisescore_imp == _total12
drop _nmiss12 _total12

* iwise12_imp, the indicator of moderate-to-high water insecurity used in
* Sections 9 and 10, must be 1 for imputed scores of 12 or more, 0 for lower
* scores, and missing where there is no imputed score.
assert iwise12_imp == (iwisescore_imp >= 12) if !missing(iwisescore_imp)
assert missing(iwise12_imp) == missing(iwisescore_imp)


*------------------------------------------------------------------------------*
* 1.6  Set "don't know" and "refused" to missing on sociodemographic items
*------------------------------------------------------------------------------*
* Marital status (WP1223): 6 = don't know, 7 = refused
recode marital (6 7 = .), generate(marital_c)
label define maritalL        ///
    1 "Single/Never married" ///
    2 "Married"              ///
    3 "Separated"            ///
    4 "Divorced"             ///
    5 "Widowed"              ///
    8 "Domestic partner", replace
label values marital_c maritalL
label variable marital_c "Marital status (DK/Refused missing)"

* Age (WP1220): 15-99 = age in years (99 = 99 or older), 100 = refused.
* Refusals are set to missing, which excludes them from the education
* contrast among adults aged 25 or older (Section 1.10), as in the paper.
replace age = . if age >= 100

* Household counts (WP1230, WP12): 98 = don't know, 99 = refused
foreach v in children_u15 hh_size_15plus {
    recode `v' (98 99 = .), generate(`v'_c)
}
label variable children_u15_c   "Children <15 in household (DK/Refused missing)"
label variable hh_size_15plus_c "Household residents 15+ (DK/Refused missing)"


*------------------------------------------------------------------------------*
* 1.7  Water-insecurity categories
*------------------------------------------------------------------------------*
* Standard cutoffs on the IWISE score (0-36):
*    0-2   no-to-marginal water insecurity
*    3-11  low
*   12-23  moderate
*   24-36  high
* iwise_cat uses the complete-case score and iwise_cat_imp the item-imputed
* score.
gen byte iwise_cat = .
replace  iwise_cat = 1 if inrange(iwisescore,  0,  2)
replace  iwise_cat = 2 if inrange(iwisescore,  3, 11)
replace  iwise_cat = 3 if inrange(iwisescore, 12, 23)
replace  iwise_cat = 4 if inrange(iwisescore, 24, 36)

gen byte iwise_cat_imp = .
replace  iwise_cat_imp = 1 if inrange(iwisescore_imp,  0,  2)
replace  iwise_cat_imp = 2 if inrange(iwisescore_imp,  3, 11)
replace  iwise_cat_imp = 3 if inrange(iwisescore_imp, 12, 23)
replace  iwise_cat_imp = 4 if inrange(iwisescore_imp, 24, 36)

label define iwiseCatL       ///
    1 "No-to-marginal (0-2)" ///
    2 "Low (3-11)"           ///
    3 "Moderate (12-23)"     ///
    4 "High (24-36)", replace
label values iwise_cat     iwiseCatL
label values iwise_cat_imp iwiseCatL
label variable iwise_cat     "IWISE category, 4 levels (complete case)"
label variable iwise_cat_imp "IWISE category, 4 levels (imputed)"

tabulate iwise_cat,     missing
tabulate iwise_cat_imp, missing

* The dataset's own category variable, WIcat4 (coded 0-3 from the imputed
* score), must agree with iwise_cat_imp.
tabulate iwise_cat_imp WIcat4, missing
assert iwise_cat_imp == WIcat4 + 1 if !missing(iwise_cat_imp, WIcat4)
assert missing(iwise_cat_imp) == missing(WIcat4)


*------------------------------------------------------------------------------*
* 1.8  Country names and wave labels
*------------------------------------------------------------------------------*
* Country names follow the World Bank list at
* https://wits.worldbank.org/wits/wits/witshelp/content/codes/country_codes.htm
* and are taken from the variable country_name_world_bank, with three kinds
* of edit:
*   (a) Cote d'Ivoire, whose name is garbled in the dataset, is restored
*       with its diacritic;
*   (b) abbreviations are spelled out and the name is put in reading order
*       ("Congo, Dem. Rep." becomes "Democratic Republic of Congo");
*   (c) "West Bank and Gaza" is shown as "Palestine".
* The value label of the numeric variable country is rebuilt from these
* names, so every table and figure uses them.
gen country_str = strtrim(country_name_world_bank)
replace country_str = "Côte d'Ivoire" ///
    if ustrregexm(ustrlower(country_str), "ivoire|ivory")
replace country_str = "Democratic Republic of Congo" ///
    if country_str == "Congo, Dem. Rep."
replace country_str = "Republic of Congo" ///
    if country_str == "Congo, Rep."
replace country_str = "Arab Republic of Egypt" ///
    if country_str == "Egypt, Arab Rep."
replace country_str = "The Gambia" ///
    if country_str == "Gambia, The"
replace country_str = "Venezuela" ///
    if country_str == "Venezuela, RB"
replace country_str = "Somalia" ///
    if country_str == "Somalia, Fed. Rep."
replace country_str = "Palestine" ///
    if country_str == "West Bank and Gaza"
label variable country_str "Country (World Bank name)"

* No abbreviated name may remain.
assert !strpos(country_str, ".")

capture label drop countryWB
quietly levelsof country, local(country_codes)
foreach k of local country_codes {
    quietly levelsof country_str if country == `k', local(name) clean
    label define countryWB `k' "`name'", add
}
label values country countryWB

label define waveL                  ///
    2020 "2020 (original 31 LMICs)" ///
    2022 "2022"                     ///
    2025 "2025", replace
label values year_wave_wise waveL


*------------------------------------------------------------------------------*
* 1.9  Five-category region
*------------------------------------------------------------------------------*
* Northern America, Europe, and Australia have few countries each and are
* combined into one category. The labels are set in the Setup block.
gen byte region_combined = region
replace  region_combined = 5 if inlist(region, 5, 6, 7)
label define regComb $region_labels, replace
label values region_combined regComb
label variable region_combined "World region (5 categories)"
assert inrange(region_combined, 1, 5)

* Number of countries in each region
egen byte _one_per_country = tag(country)
tabulate region_combined if _one_per_country
drop _one_per_country


*------------------------------------------------------------------------------*
* 1.10 Indicators for the disparity analyses (Aim 5)
*------------------------------------------------------------------------------*
* Sections 9-11 compare the two extreme categories of four characteristics.
* Each indicator is coded
*   0 = the group expected to have less water insecurity (reference)
*   1 = the group expected to have more water insecurity
* so the disparity, prevalence in group 1 minus prevalence in group 0, is
* positive when the disadvantaged group has more water insecurity. This
* follows the women-minus-men convention of Young et al. 2021. Respondents
* in intermediate categories are left missing and do not enter the contrast.

* Gender (WP1219: 1 = male, 2 = female)
gen byte gender_disp = .
replace  gender_disp = 0 if gender == 1
replace  gender_disp = 1 if gender == 2
label define dispGen 0 "Male" 1 "Female", replace
label values gender_disp dispGen
label variable gender_disp "Aim 5: 0=Male, 1=Female"

* Household income per capita (INCOME_5: quintiles, 1 = lowest, 5 = highest)
gen byte income_disp = .
replace  income_disp = 0 if income_quintile == 5
replace  income_disp = 1 if income_quintile == 1
label define dispInc 0 "Highest quintile (Q5)" 1 "Lowest quintile (Q1)", replace
label values income_disp dispInc
label variable income_disp "Aim 5: 0=Q5, 1=Q1 (per-capita income)"

* Education (WP3117: 1 = elementary or less, 2 = secondary, 3 = tertiary,
* 4 = don't know, 5 = refused). The paper calls category 1 "primary or less"
* (up to eight years of basic education). The contrast is limited to adults
* aged 25 or older, because younger respondents may not have finished their
* schooling. Respondents with missing age are excluded.
gen byte edu_disp = .
replace  edu_disp = 0 if edu == 3
replace  edu_disp = 1 if edu == 1
replace  edu_disp = . if age < 25 | missing(age)
label define dispEdu 0 "Tertiary" 1 "Primary or less", replace
label values edu_disp dispEdu
label variable edu_disp "Aim 5: 0=Tertiary, 1=Primary or less (ages 25+)"

* Urbanicity (urban_imp, supplied in the dataset: 0 = rural, 1 = peri-urban
* or urban). It is Gallup's degree of urbanization (DEGURBA: rural areas = 0;
* towns and semi-dense areas, or cities = 1). For the 2.9% of respondents
* without DEGURBA, self-reported residence (WP14) is used instead (rural
* area or farm = 0; small town or village, large city, or suburb = 1).
gen byte urban_disp = .
replace  urban_disp = 0 if urban_imp == 1
replace  urban_disp = 1 if urban_imp == 0
label define dispUrb 0 "Urban/peri-urban" 1 "Rural", replace
label values urban_disp dispUrb
label variable urban_disp "Aim 5: 0=Urban/peri-urban, 1=Rural (from urban_imp)"

foreach v in gender_disp income_disp edu_disp urban_disp {
    tabulate `v', missing
}


*------------------------------------------------------------------------------*
* 1.11 Country codes for the Mplus models
*------------------------------------------------------------------------------*
* The Mplus input files identify countries by number. Codes 1-71 are the
* countries in the MGCFA models. Codes 72-76 are the five countries that
* enter the alignment models only, because their response-category cells
* were too sparse for MGCFA estimation. The position of each name in the
* list below is its code, and the codes are written into the GROUPING and
* KNOWNCLASS statements of the .inp files, so do not reorder the list.
gen byte country_mplus = .
local code = 0
foreach name in                                                             ///
    "Afghanistan" "Algeria" "Argentina" "Bangladesh" "Benin" "Bolivia"      ///
    "Botswana" "Brazil" "Burkina Faso" "Cameroon" "Chad" "Chile" "China"    ///
    "Colombia" "Comoros" "Republic of Congo" "Democratic Republic of Congo" ///
    "Dominican Republic" "Arab Republic of Egypt" "El Salvador" "Ethiopia"  ///
    "Gabon" "The Gambia" "Ghana" "Greece" "Guatemala" "Guinea" "Honduras"   ///
    "India" "Indonesia" "Iraq" "Israel" "Côte d'Ivoire" "Jamaica" "Kenya"   ///
    "Lao PDR" "Lebanon" "Liberia" "Libya" "Madagascar" "Malawi" "Mali"      ///
    "Mauritania" "Mauritius" "Morocco" "Mozambique" "Myanmar" "Namibia"     ///
    "Niger" "Nigeria" "Pakistan" "Palestine" "Panama" "Peru" "Philippines"  ///
    "Russian Federation" "Senegal" "Sierra Leone" "Somalia" "South Africa"  ///
    "Sri Lanka" "Tanzania" "Togo" "Tunisia" "Uganda" "Ukraine"              ///
    "United States" "Uruguay" "Venezuela" "Zambia" "Zimbabwe"               ///
    "Australia" "Cambodia" "Canada" "United Kingdom" "Vietnam" {
    local ++code
    replace country_mplus = `code' if country_str == "`name'"
    label define mplusL `code' "`name'", add
}
label values country_mplus mplusL
label variable country_mplus "Country code in the Mplus data files (1-76)"

* The list must hold 76 names, and every respondent must have a code.
assert `code' == 76
assert !missing(country_mplus)
quietly levelsof country_mplus
assert r(r) == 76


*------------------------------------------------------------------------------*
* 1.12 Survey design
*------------------------------------------------------------------------------*
* As in Young et al. 2021, the analyses use the normalized weight, with which
* every country contributes equally to pooled estimates, and Gallup's
* sampling strata. The settings are saved with the analytic file, so the
* later sections do not repeat them.
svyset [pweight = wgt_norm], strata(stratum) singleunit(scaled)


*------------------------------------------------------------------------------*
* 1.13 Item missingness and a check on the imputed items (Table S2)
*------------------------------------------------------------------------------*
* Tabulates the number of IWISE items each respondent is missing, checks that
* imputed scores exist only for respondents missing three or fewer items, and
* writes the workbook behind Table S2, which gives the counts and percentages
* of respondents missing 0, 1, 2, 3, or 4 or more items, by country and
* overall.
egen byte _miss_obs = rowmiss($obs_items)
egen byte _miss_imp = rowmiss($imp_items)

tabulate _miss_obs, missing

quietly count if !missing(iwisescore_imp) & _miss_obs >= 4
local n_viol = r(N)
quietly count if missing(iwisescore_imp) & _miss_obs <= 3
local n_gap = r(N)
quietly count if _miss_obs <= 3 & _miss_imp > 0
local n_itemgap = r(N)
quietly count if inrange(_miss_obs, 1, 3) & !missing(iwisescore_imp)
local n_imputed = r(N)
di as txt _newline "Check on the imputed items:"
di as txt "  Imputed score despite 4 or more missing items ........ `n_viol'"
di as txt "  Missing 3 or fewer items but no imputed score ........ `n_gap'"
di as txt "  Missing 3 or fewer items but an imputed item missing . `n_itemgap'"
di as txt "  Respondents missing 1-3 items, with an imputed score . `n_imputed'"
assert `n_viol' == 0 & `n_gap' == 0 & `n_itemgap' == 0

preserve
    gen byte _miss_cat = cond(_miss_obs >= 4, 4, _miss_obs)
    gen long _one = 1
    collapse (sum) _one, by(country_str _miss_cat)
    reshape wide _one, i(country_str) j(_miss_cat)
    forvalues k = 0/4 {
        capture confirm variable _one`k'
        if _rc gen long _one`k' = 0
        replace _one`k' = 0 if missing(_one`k')
    }
    rename (_one0 _one1 _one2 _one3 _one4) ///
           (n_miss0 n_miss1 n_miss2 n_miss3 n_miss4plus)
    tempfile bycountry
    save `bycountry'

    * Overall row, placed below the countries
    collapse (sum) n_miss0 n_miss1 n_miss2 n_miss3 n_miss4plus
    gen country_str = "Overall"
    append using `bycountry'

    gen long n_total = n_miss0 + n_miss1 + n_miss2 + n_miss3 + n_miss4plus
    foreach k in 0 1 2 3 4plus {
        gen double pct_miss`k' = 100 * n_miss`k' / n_total
        format pct_miss`k' %9.2f
    }
    gen byte _overall = (country_str == "Overall")
    gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
    sort _overall country_sort
    drop _overall country_sort
    order country_str n_total n_miss0 pct_miss0 n_miss1 pct_miss1 ///
          n_miss2 pct_miss2 n_miss3 pct_miss3 n_miss4plus pct_miss4plus
    label variable country_str   "Country"
    label variable n_total       "N respondents"
    label variable n_miss0       "Missing 0 items (n)"
    label variable pct_miss0     "Missing 0 items (%)"
    label variable n_miss1       "Missing 1 item (n)"
    label variable pct_miss1     "Missing 1 item (%)"
    label variable n_miss2       "Missing 2 items (n)"
    label variable pct_miss2     "Missing 2 items (%)"
    label variable n_miss3       "Missing 3 items (n)"
    label variable pct_miss3     "Missing 3 items (%)"
    label variable n_miss4plus   "Missing >=4 items (n; not imputed)"
    label variable pct_miss4plus "Missing >=4 items (%; not imputed)"
    local xlsx "$out/SuppTable_IWISE_item_missingness_`today'.xlsx"
    export excel using "`xlsx'", firstrow(varlabels) replace
    di as txt _newline "Saved `xlsx'"
restore
drop _miss_obs _miss_imp


*------------------------------------------------------------------------------*
* 1.14 Save the analytic file
*------------------------------------------------------------------------------*
* The file is saved last, after every check above has passed.
order  wpid country country_str country_mplus region region_combined ///
       year_wave_wise year_wave_gallup_recent                        ///
       stratum weight wgt_norm                                       ///
       iw1-iw12 $obs_items $imp_items                                ///
       iwisescore iwise12 iwisescore_imp iwise12_imp                 ///
       iwise4score iwise4                                            ///
       iwise_cat iwise_cat_imp                                       ///
       waterdissatisfied                                             ///
       gender gender_disp age agecat                                 ///
       marital marital_c                                             ///
       children_u15 hh_size_15plus                                   ///
       urbanicity urban_disp employment                              ///
       hh_income_intl income_quintile income_disp                    ///
       edu edu_disp

compress

notes: Created by Section 1 of iwise_validation_master.do on `c(current_date)'.
notes: Survey design: svyset [pw=wgt_norm], strata(stratum) singleunit(scaled).
notes: Complete-case outcomes are iwisescore and iwise_cat.
notes: Item-imputed outcomes are iwisescore_imp and iwise_cat_imp.
notes: Cutoffs: 0-2 no-to-marginal, 3-11 low, 12-23 moderate, 24-36 high.

save "$data/IWISE_analytic_`today'.dta", replace

* Sample sizes, for comparison with the paper and README.md
quietly count if !missing(iwisescore)
local n_cc = r(N)
quietly count if !missing(iwisescore_imp)
local n_imp = r(N)
di as txt _newline "Sample sizes:"
di as txt "  Respondents administered the IWISE module ........" %7.0fc _N
di as txt "  Answered all 12 items (complete case) ............" %7.0fc `n_cc'
di as txt "  With an item-imputed score ......................." %7.0fc `n_imp'

log close clean_iwise

* End of Section 1


*==============================================================================*
* SECTION 2.  AIM 1 - RELIABILITY: CRONBACH'S ALPHA BY COUNTRY                 *
*                                                                              *
*  Purpose : Internal consistency of the 12 IWISE items in each country and    *
*            in the pooled sample, for the observed and the imputed items.     *
*  Method  : Unweighted Cronbach's alpha among respondents with all 12 items   *
*            (alpha, casewise), as in Young et al. 2021. The standardized      *
*            alpha and the mean inter-item correlation are also reported.      *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Cronbach_alpha_<date>.xlsx, with the sheets Observed,      *
*            Imputed, and README (Table S3)                                    *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/02_aim1_cronbach_`today'.smcl", replace name(cronbach)

use "$data/IWISE_analytic_`data_date'.dta", clear

local xlsx "$out/Cronbach_alpha_`today'.xlsx"
capture erase "`xlsx'"

quietly levelsof country, local(countries)


*------------------------------------------------------------------------------*
* 2.1  Alpha for each item set: pooled, by country, and the workbook sheet
*------------------------------------------------------------------------------*
* The loop runs twice: s = obs for the observed items (sheet Observed) and
* s = imp for the item-imputed items (sheet Imputed).
foreach s in obs imp {
    local items ${`s'_items}
    local sheet = cond("`s'" == "obs", "Observed", "Imputed")

    * Number of items answered. alpha returns its sample size only with the
    * item option, so respondents with all 12 items are counted directly.
    egen byte n_answered = rownonmiss(`items')

    *--- Pooled sample: all countries stacked ---------------------------------*
    quietly count if n_answered == 12
    local pool_n = r(N)
    quietly alpha `items', casewise
    local pool_a = r(alpha)
    local pool_k = r(k)
    quietly alpha `items', std casewise
    local pool_sa  = r(alpha)
    local pool_rho = r(rho)
    di as txt _newline "Pooled alpha (`sheet' items) = " %5.3f `pool_a' ///
        " among " %9.0fc `pool_n' " respondents"

    *--- Each country ---------------------------------------------------------*
    tempfile results
    tempname pf
    postfile `pf' int country_code str30 country_name                       ///
                  int region_code  str30 region_name                        ///
                  str20 wave int n_complete int n_total                     ///
                  double alpha_unstd double alpha_std double avg_inter_corr ///
                  int n_items                                               ///
        using "`results'", replace

    foreach c of local countries {
        local cname : label (country) `c'

        * Region (constant within country)
        quietly summarize region if country == `c', meanonly
        local rcode = r(mean)
        local rname : label (region) `rcode'

        * Survey year or years
        quietly levelsof year_wave_wise if country == `c', local(waves) clean
        local wave_str : subinstr local waves " " ", ", all

        * Respondents in the country, and those with all 12 items
        quietly count if country == `c'
        local ntot = r(N)
        quietly count if country == `c' & n_answered == 12
        local nc = r(N)

        * Unstandardized and standardized alpha
        capture {
            quietly alpha `items' if country == `c', casewise
            local a_raw = r(alpha)
            local k     = r(k)
            quietly alpha `items' if country == `c', std casewise
            local a_std = r(alpha)
            local rho   = r(rho)
        }
        if _rc {
            di as err "alpha could not be computed for `cname' (`sheet' items)"
            continue
        }

        post `pf' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                  (`nc') (`ntot') (`a_raw') (`a_std') (`rho') (`k')
    }
    postclose `pf'
    drop n_answered

    *--- Workbook sheet: one row per country, then summary rows ---------------*
    preserve
    use "`results'", clear
    gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
    sort country_sort
    local N = _N

    * Distribution of the country alphas
    quietly summarize alpha_unstd, detail
    foreach stat in mean p50 min max {
        local un_`stat' = r(`stat')
    }
    quietly summarize alpha_std, detail
    foreach stat in mean p50 min max {
        local st_`stat' = r(`stat')
    }
    quietly summarize avg_inter_corr
    local rho_mean = r(mean)
    foreach cut in 70 80 90 {
        quietly count if alpha_unstd >= 0.`cut'
        local n`cut' = r(N)
    }

    * Eleven rows are added: a blank row, a heading, the mean, median,
    * minimum, and maximum, three counts, a blank row, and the pooled alpha.
    set obs `=`N' + 11'
    local row = `N' + 2
    replace country_name = "--- SUMMARY ACROSS COUNTRIES ---" in `row'

    local labels Mean Median Minimum Maximum
    foreach stat in mean p50 min max {
        local ++row
        gettoken label labels : labels
        replace country_name = "`label'"     in `row'
        replace alpha_unstd  = `un_`stat''   in `row'
        replace alpha_std    = `st_`stat''   in `row'
    }
    replace avg_inter_corr = `rho_mean' in `=`N' + 3'

    foreach cut in 70 80 90 {
        local ++row
        replace country_name = "# countries with alpha >= 0.`cut'" in `row'
        replace alpha_unstd  = `n`cut''                             in `row'
    }

    local row = `N' + 11
    replace country_name   = "Pooled (all countries, casewise)" in `row'
    replace n_complete     = `pool_n'                           in `row'
    replace alpha_unstd    = `pool_a'                           in `row'
    replace alpha_std      = `pool_sa'                          in `row'
    replace avg_inter_corr = `pool_rho'                         in `row'
    replace n_items        = `pool_k'                           in `row'

    label variable country_code   "Country code"
    label variable country_name   "Country"
    label variable region_code    "Region code"
    label variable region_name    "Region"
    label variable wave           "Wave(s)"
    label variable n_complete     "N with all 12 items"
    label variable n_total        "N total in country"
    label variable alpha_unstd    "Cronbach's alpha (unstandardized)"
    label variable alpha_std      "Cronbach's alpha (standardized)"
    label variable avg_inter_corr "Average inter-item correlation"
    label variable n_items        "Number of items"

    export excel country_code country_name region_code region_name wave  ///
                 n_complete n_total alpha_unstd alpha_std avg_inter_corr ///
                 n_items                                                 ///
        using "`xlsx'", sheet("`sheet'") firstrow(varlabels) sheetreplace
    restore
}


*------------------------------------------------------------------------------*
* 2.2  README sheet
*------------------------------------------------------------------------------*
preserve
clear
set obs 9
gen str200 note = ""
replace note = "Cronbach's alpha for the 12-item IWISE Scale, by country" in 1
replace note = "Source data    : IWISE_analytic_`data_date'.dta" in 2
replace note = "Generated      : `c(current_date)' `c(current_time)'" in 3
replace note = "Method         : Stata `c(stata_version)' alpha command, " + ///
               "casewise deletion, unweighted" in 4
replace note = "Observed sheet : iwise_worry to iwise_shame" in 5
replace note = "Imputed sheet  : iwise_worry_imp to iwise_shame_imp " + ///
               "(imputed for respondents missing 1 to 3 items)" in 6
replace note = "The rows below the countries give the mean, median, " + ///
               "minimum, and maximum of the country alphas," in 7
replace note = "the number of countries with an alpha of at least 0.70, " + ///
               "0.80, and 0.90, and the pooled alpha." in 8
replace note = "The pooled alpha is computed with all countries stacked. " + ///
               "It is not the mean of the country alphas." in 9
label variable note "Notes"
export excel note using "`xlsx'", sheet("README") firstrow(varlabels) ///
    sheetreplace
restore

di as txt _newline "Saved `xlsx' (sheets Observed, Imputed, README)"

log close cronbach

* End of Section 2


*==============================================================================*
* SECTION 3.  AIM 2 - VALIDITY: POOLED PREVALENCE RATIOS                       *
*                                                                              *
*  Purpose : Construct validity. Association between water insecurity and      *
*            dissatisfaction with local water quality, pooled across           *
*            countries.                                                        *
*  Method  : Modified Poisson regression (Poisson with design-based,           *
*            Taylor-linearized standard errors) of dissatisfaction on the      *
*            IWISE score, with country fixed effects, so that exp(b) is a      *
*            within-country prevalence ratio (PR). Four models: the            *
*            continuous score and the four-level category, each in the         *
*            complete-case and the item-imputed sample.                        *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Aim2_PR_waterdissat_<date>.xlsx (Table S4a)                *
*            Output/Aim2_PR_pooled_observed_<date>.png and .pdf                *
*            Output/Aim2_PR_pooled_imputed_<date>.png and .pdf                 *
*            Stata/Aim2_PR_pooled_observed_<date>.dta and                      *
*            Stata/Aim2_PR_pooled_imputed_<date>.dta (data behind the plots)   *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/03_aim2_validity_waterdissat_`today'.smcl", ///
    replace name(validity)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 3.1  Outcome, exposures, and survey design
*------------------------------------------------------------------------------*
tabulate waterdissatisfied, missing
codebook iwisescore iwisescore_imp iwise_cat iwise_cat_imp, compact
svyset


*------------------------------------------------------------------------------*
* 3.2  Fit the four models
*------------------------------------------------------------------------------*
* Each model is fitted among respondents with both the exposure and the
* outcome (subpop). The irr option reports exp(b), the prevalence ratio.
* ib1. makes no-to-marginal water insecurity the reference category. The 75
* country fixed effects absorb differences between countries in the level of
* dissatisfaction and are not reported.
foreach s in obs imp {
    local sfx = cond("`s'" == "obs", "", "_imp")

    * Continuous IWISE score (PR per 1-point increase)
    svy, subpop(if !missing(iwisescore`sfx', waterdissatisfied)): ///
        poisson waterdissatisfied iwisescore`sfx' i.country, irr
    estimates store cont_`s'

    * Four-level IWISE category
    svy, subpop(if !missing(iwise_cat`sfx', waterdissatisfied)): ///
        poisson waterdissatisfied ib1.iwise_cat`sfx' i.country, irr
    estimates store cat_`s'
}


*------------------------------------------------------------------------------*
* 3.3  Prevalence ratios for the IWISE terms
*------------------------------------------------------------------------------*
foreach s in obs imp {
    local sfx     = cond("`s'" == "obs", "", "_imp")
    local version = cond("`s'" == "obs", "complete-case", "imputed")

    di as txt _newline "Continuous IWISE score (`version')"
    estimates restore cont_`s'
    lincom iwisescore`sfx', eform

    di as txt _newline "IWISE category vs. no-to-marginal (`version')"
    estimates restore cat_`s'
    lincom 2.iwise_cat`sfx', eform     // low (3-11)
    lincom 3.iwise_cat`sfx', eform     // moderate (12-23)
    lincom 4.iwise_cat`sfx', eform     // high (24-36)
}


*------------------------------------------------------------------------------*
* 3.4  Collect the prevalence ratios in one table
*------------------------------------------------------------------------------*
* One row per estimate: PR, 95% confidence limits, p-value, the number of
* respondents in the model, and the number who were dissatisfied. Complete-
* case rows have odd row numbers and imputed rows even ones, so the two
* samples alternate in the workbook.
tempfile pr_results
tempname pf
postfile `pf' int row_idx                                 ///
              str30 panel str40 level str14 score_version ///
              double pr double lcl double ucl double pval ///
              long n_obs long n_events                    ///
    using "`pr_results'", replace

foreach s in obs imp {
    local sfx     = cond("`s'" == "obs", "", "_imp")
    local version = cond("`s'" == "obs", "Complete-case", "Imputed")
    local col     = cond("`s'" == "obs", 1, 2)

    *--- Continuous score: rows 1-2 -------------------------------------------*
    quietly count if !missing(iwisescore`sfx', waterdissatisfied)
    local n = r(N)
    quietly count if !missing(iwisescore`sfx') & waterdissatisfied == 1
    local events = r(N)

    estimates restore cont_`s'
    local b   = _b[iwisescore`sfx']
    local se  = _se[iwisescore`sfx']
    local pr  = exp(`b')
    local lcl = exp(`b' - invnormal(0.975)*`se')
    local ucl = exp(`b' + invnormal(0.975)*`se')
    local p   = 2 * normal(-abs(`b'/`se'))
    post `pf' (`col') ("Continuous (per 1-pt)") ("IWISE score") ///
        ("`version'") (`pr') (`lcl') (`ucl') (`p') (`n') (`events')

    *--- Category: reference in rows 3-4, other levels in rows 5-10 -----------*
    quietly count if !missing(iwise_cat`sfx', waterdissatisfied)
    local n = r(N)
    quietly count if !missing(iwise_cat`sfx') & waterdissatisfied == 1
    local events = r(N)

    post `pf' (2 + `col') ("4-level IWISE category") ///
        ("No-to-marginal (0-2)") ("`version'") (1) (.) (.) (.) (`n') (`events')

    estimates restore cat_`s'
    forvalues lv = 2/4 {
        local name : label iwiseCatL `lv'
        local b   = _b[`lv'.iwise_cat`sfx']
        local se  = _se[`lv'.iwise_cat`sfx']
        local pr  = exp(`b')
        local lcl = exp(`b' - invnormal(0.975)*`se')
        local ucl = exp(`b' + invnormal(0.975)*`se')
        local p   = 2 * normal(-abs(`b'/`se'))
        post `pf' (2*`lv' + `col') ("4-level IWISE category") ("`name'") ///
            ("`version'") (`pr') (`lcl') (`ucl') (`p') (`n') (`events')
    }
}
postclose `pf'


*------------------------------------------------------------------------------*
* 3.5  Export the table (Table S4a)
*------------------------------------------------------------------------------*
preserve
use "`pr_results'", clear
sort row_idx
list, abbrev(20) noobs sep(0)

label variable row_idx        "Row order"
label variable panel          "Model panel"
label variable level          "Exposure level"
label variable score_version  "IWISE version"
label variable pr             "Prevalence ratio"
label variable lcl            "95% lower CL"
label variable ucl            "95% upper CL"
label variable pval           "p-value"
label variable n_obs          "N (subpopulation)"
label variable n_events       "N (water dissatisfied)"

local xlsx "$out/Aim2_PR_waterdissat_`today'.xlsx"
capture erase "`xlsx'"
export excel panel level score_version n_obs n_events pr lcl ucl pval ///
    using "`xlsx'", sheet("PR_results") firstrow(varlabels) replace
restore

di as txt _newline "Saved `xlsx'"


*------------------------------------------------------------------------------*
* 3.6  Plots of the prevalence ratios
*------------------------------------------------------------------------------*
* One figure per sample, each with two panels: the continuous score on top
* and the four categories below. The reference category is drawn as a hollow
* square at PR = 1, and the dashed line marks PR = 1. The five plotted rows
* are also saved in Stata/. The respondent-level data are not needed after
* this point, so each plot dataset replaces the data in memory.
foreach s in obs imp {
    local sfx     = cond("`s'" == "obs", "", "_imp")
    local version = cond("`s'" == "obs", "complete-case", "imputed")
    local fname   = cond("`s'" == "obs", "observed", "imputed")

    *--- Five rows of estimates -----------------------------------------------*
    clear
    set obs 5
    gen byte panel    = .          // 1 = continuous, 2 = categorical
    gen byte position = .          // position on the y axis within the panel
    gen str40 lbl     = ""
    gen double pr     = .
    gen double lcl    = .
    gen double ucl    = .

    * Row 1: continuous score
    quietly estimates restore cont_`s'
    local b  = _b[iwisescore`sfx']
    local se = _se[iwisescore`sfx']
    replace panel    = 1 in 1
    replace position = 1 in 1
    replace lbl      = "Continuous (per 1-pt)" in 1
    replace pr       = exp(`b')                            in 1
    replace lcl      = exp(`b' - invnormal(0.975) * `se')  in 1
    replace ucl      = exp(`b' + invnormal(0.975) * `se')  in 1

    * Row 2: reference category, PR = 1 by definition
    replace panel    = 2 in 2
    replace position = 1 in 2
    replace lbl      = "No-to-marginal (0-2) [ref]" in 2
    replace pr       = 1 in 2

    * Rows 3-5: low, moderate, and high vs. no-to-marginal
    quietly estimates restore cat_`s'
    local cat_labels `" "Low (3-11)" "Moderate (12-23)" "High (24-36)" "'
    forvalues k = 1/3 {
        local row = `k' + 2
        local lev = `k' + 1
        local lab : word `k' of `cat_labels'
        local b   = _b[`lev'.iwise_cat`sfx']
        local se  = _se[`lev'.iwise_cat`sfx']
        replace panel    = 2      in `row'
        replace position = `lev'  in `row'
        replace lbl      = "`lab'" in `row'
        replace pr       = exp(`b')                            in `row'
        replace lcl      = exp(`b' - invnormal(0.975) * `se')  in `row'
        replace ucl      = exp(`b' + invnormal(0.975) * `se')  in `row'
    }

    save "$data/Aim2_PR_pooled_`fname'_`today'.dta", replace

    *--- Panel 1: continuous score --------------------------------------------*
    twoway                                                               ///
        (rcap lcl ucl position if panel == 1,                            ///
            horizontal lcolor(black) lwidth(medthin))                    ///
        (scatter position pr if panel == 1,                              ///
            msymbol(O) mcolor(black) msize(medlarge))                    ///
        ,                                                                ///
        yscale(reverse range(0.5 1.5))                                   ///
        ylabel(1 "Continuous (per 1-pt)",                                ///
            angle(0) labsize(medsmall) nogrid noticks)                   ///
        ytitle("")                                                       ///
        xline(1, lcolor(gs10) lpattern(dash) lwidth(thin))               ///
        xtitle("")                                                       ///
        subtitle("Continuous IWISE score",                               ///
            size(medsmall) justification(left) margin(small))            ///
        legend(off)                                                      ///
        graphregion(color(white)) plotregion(color(white) margin(small)) ///
        name(p1_`s', replace)

    *--- Panel 2: four-level category -----------------------------------------*
    twoway                                                               ///
        (rcap lcl ucl position if panel == 2 & !missing(lcl),            ///
            horizontal lcolor(black) lwidth(medthin))                    ///
        (scatter position pr if panel == 2 & missing(lcl),               ///
            msymbol(Sh) mcolor(black) msize(medlarge))                   ///
        (scatter position pr if panel == 2 & !missing(lcl),              ///
            msymbol(O) mcolor(black) msize(medlarge))                    ///
        ,                                                                ///
        yscale(reverse range(0.5 4.5))                                   ///
        ylabel(1 "No-to-marginal (0-2) [ref]"                            ///
               2 "Low (3-11)"                                            ///
               3 "Moderate (12-23)"                                      ///
               4 "High (24-36)",                                         ///
            angle(0) labsize(medsmall) nogrid noticks)                   ///
        ytitle("")                                                       ///
        xline(1, lcolor(gs10) lpattern(dash) lwidth(thin))               ///
        xtitle("Prevalence ratio (95% CI)", size(medsmall))              ///
        subtitle("4-level IWISE category (vs. No-to-marginal)",          ///
            size(medsmall) justification(left) margin(small))            ///
        legend(off)                                                      ///
        graphregion(color(white)) plotregion(color(white) margin(small)) ///
        name(p2_`s', replace)

    *--- Both panels in one figure --------------------------------------------*
    graph combine p1_`s' p2_`s',                                    ///
        cols(1)                                                     ///
        title("Prevalence ratio (95% CI) for water dissatisfaction" ///
              " by IWISE - `version'",                              ///
            size(medium) justification(center))                     ///
        graphregion(color(white))                                   ///
        ysize(7) xsize(9)                                           ///
        name(fig_`s', replace)

    graph export "$out/Aim2_PR_pooled_`fname'_`today'.png", width(2000) replace
    graph export "$out/Aim2_PR_pooled_`fname'_`today'.pdf", replace
    di as txt "Saved $out/Aim2_PR_pooled_`fname'_`today'.png and .pdf"
}

log close validity

* End of Section 3


*==============================================================================*
* SECTION 4.  AIM 2 - VALIDITY: PREVALENCE RATIOS BY COUNTRY                   *
*                                                                              *
*  Purpose : Repeat the Section 3 models within each of the 76 countries.      *
*  Method  : Modified Poisson regression of dissatisfaction with local water   *
*            quality on the IWISE score, fitted to one country at a time       *
*            (subpop), so there are no country fixed effects. Each country     *
*            has one PR for the continuous score and three for the low,        *
*            moderate, and high categories vs. no-to-marginal. The PR of a     *
*            category is not estimated if the category has no respondents      *
*            or none who were dissatisfied. Its row is kept with missing       *
*            values and estimated = 0.                                         *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Aim2_PR_waterdissat_bycountry_<date>.xlsx, with the        *
*            sheets Continuous_Obs, Continuous_Imp, Categorical_Obs, and       *
*            Categorical_Imp (Tables S4b-S4c)                                  *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/04_aim2_validity_waterdissat_bycountry_`today'.smcl", ///
    replace name(bycountry)

use "$data/IWISE_analytic_`data_date'.dta", clear
svyset

quietly levelsof country, local(countries)
tempfile cont_obs cont_imp cat_obs cat_imp


*------------------------------------------------------------------------------*
* 4.1  Fit the models in each country
*------------------------------------------------------------------------------*
* The outer loop runs twice: s = obs for the complete-case sample and
* s = imp for the item-imputed sample. Results are posted to two files per
* sample, one row per country for the continuous score and three rows per
* country for the categories.
foreach s in obs imp {
    local sfx = cond("`s'" == "obs", "", "_imp")

    * Respondents with both the exposure and the outcome, for each model
    gen byte in_cont = !missing(iwisescore`sfx', waterdissatisfied)
    gen byte in_cat  = !missing(iwise_cat`sfx',  waterdissatisfied)

    tempname pf_cont pf_cat
    postfile `pf_cont' int country_code str30 country_name int region_code ///
                       str30 region_name str20 wave                        ///
                       long n_obs long n_events                            ///
                       double pr double lcl double ucl double pval         ///
                       byte estimated                                      ///
        using "`cont_`s''", replace
    postfile `pf_cat'  int country_code str30 country_name int region_code ///
                       str30 region_name str20 wave                        ///
                       byte level_code str20 level_name                    ///
                       long n_obs long n_events                            ///
                       double pr double lcl double ucl double pval         ///
                       byte estimated                                      ///
        using "`cat_`s''", replace

    foreach c of local countries {
        local cname : label (country) `c'
        quietly summarize region if country == `c', meanonly
        local rcode = r(mean)
        local rname : label (region) `rcode'
        quietly levelsof year_wave_wise if country == `c', local(waves) clean
        local wave_str : subinstr local waves " " ", ", all

        *--- Continuous score -------------------------------------------------*
        quietly count if country == `c' & in_cont
        local n = r(N)
        quietly count if country == `c' & in_cont & waterdissatisfied == 1
        local events = r(N)

        local b  = .
        local se = .
        capture quietly svy, subpop(if country == `c' & in_cont): ///
            poisson waterdissatisfied iwisescore`sfx', irr
        if _rc == 0 {
            local b  = _b[iwisescore`sfx']
            local se = _se[iwisescore`sfx']
        }
        else {
            di as err "Continuous-score model not fitted for `cname' (`s')"
        }

        local pr  = .
        local lcl = .
        local ucl = .
        local p   = .
        local estimated = !missing(`b', `se') & `se' > 0
        if `estimated' {
            local pr  = exp(`b')
            local lcl = exp(`b' - invnormal(0.975)*`se')
            local ucl = exp(`b' + invnormal(0.975)*`se')
            local p   = 2 * normal(-abs(`b'/`se'))
        }
        post `pf_cont' (`c') ("`cname'") (`rcode') ("`rname'") ///
                       ("`wave_str'") (`n') (`events')         ///
                       (`pr') (`lcl') (`ucl') (`p') (`estimated')

        *--- Categories, with no-to-marginal as the reference -----------------*
        quietly count if country == `c' & in_cat
        local n = r(N)
        quietly count if country == `c' & in_cat & waterdissatisfied == 1
        local events = r(N)

        capture quietly svy, subpop(if country == `c' & in_cat): ///
            poisson waterdissatisfied ib1.iwise_cat`sfx', irr
        local fitted = (_rc == 0)
        if !`fitted' {
            di as err "Category model not fitted for `cname' (`s')"
        }

        forvalues lev = 2/4 {
            local lname : label iwiseCatL `lev'

            * The PR of a category is estimated only if at least one of
            * its respondents was dissatisfied. Without one, the coefficient
            * has no finite estimate, and the value Stata reports (a PR near
            * zero) should not be used.
            quietly count if country == `c' & in_cat & ///
                iwise_cat`sfx' == `lev' & waterdissatisfied == 1
            local events_lev = r(N)

            local b  = .
            local se = .
            if `fitted' & `events_lev' > 0 {
                capture local b  = _b[`lev'.iwise_cat`sfx']
                capture local se = _se[`lev'.iwise_cat`sfx']
            }

            local pr  = .
            local lcl = .
            local ucl = .
            local p   = .
            local estimated = !missing(`b', `se') & `se' > 0
            if `estimated' {
                local pr  = exp(`b')
                local lcl = exp(`b' - invnormal(0.975)*`se')
                local ucl = exp(`b' + invnormal(0.975)*`se')
                local p   = 2 * normal(-abs(`b'/`se'))
            }
            post `pf_cat' (`c') ("`cname'") (`rcode') ("`rname'") ///
                          ("`wave_str'") (`lev') ("`lname'")      ///
                          (`n') (`events')                        ///
                          (`pr') (`lcl') (`ucl') (`p') (`estimated')
        }
    }
    postclose `pf_cont'
    postclose `pf_cat'
    drop in_cont in_cat
    di as txt "Models fitted in `: word count `countries'' countries (`s')"
}


*------------------------------------------------------------------------------*
* 4.2  Export the workbook (Tables S4b-S4c)
*------------------------------------------------------------------------------*
local xlsx "$out/Aim2_PR_waterdissat_bycountry_`today'.xlsx"
capture erase "`xlsx'"

foreach model in cont cat {
    foreach s in obs imp {
        local sheet = cond("`model'" == "cont", "Continuous", "Categorical") ///
                    + cond("`s'" == "obs", "_Obs", "_Imp")

        preserve
        use "``model'_`s''", clear

        quietly count if estimated == 1
        di as txt "`sheet': `r(N)' of `=_N' prevalence ratios estimated"

        gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
        label variable country_code "Country code"
        label variable country_name "Country"
        label variable region_code  "Region code"
        label variable region_name  "Region"
        label variable wave         "Wave(s)"
        label variable n_obs        "N analyzed"
        label variable n_events     "N water-dissatisfied"
        label variable lcl          "95% LCL"
        label variable ucl          "95% UCL"
        label variable pval         "p-value"
        label variable estimated    "Estimated (1=yes)"

        if "`model'" == "cont" {
            sort country_sort
            label variable pr "PR (per 1-pt IWISE)"
            local levelvars
        }
        else {
            sort country_sort level_code
            label variable pr         "PR vs No-to-marginal"
            label variable level_code "Level code"
            label variable level_name "IWISE category"
            local levelvars level_code level_name
        }

        export excel country_code country_name region_code region_name wave ///
                     `levelvars' n_obs n_events pr lcl ucl pval estimated   ///
            using "`xlsx'", sheet("`sheet'") firstrow(varlabels) sheetreplace
        restore
    }
}

di as txt _newline "Saved `xlsx'"

log close bycountry

* End of Section 4


*==============================================================================*
* SECTION 5.  AIM 4 - PREVALENCE: MEAN SCORES AND CATEGORIES                   *
*                                                                              *
*  Purpose : For each country, the mean IWISE score (0-36) and the proportion  *
*            of the population in each water-insecurity category, with 95%     *
*            confidence intervals, in the complete-case and the item-imputed   *
*            sample.                                                           *
*  Method  : svy: mean and svy: proportion, one country at a time (subpop),    *
*            with Taylor-linearized standard errors. Confidence limits are     *
*            those reported by Stata; for proportions they are computed on     *
*            the logit scale.                                                  *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Aim4_prevalence_bycountry_<date>.xlsx, with the sheets     *
*            Mean_Obs, Mean_Imp, Cat_Obs, and Cat_Imp (Tables S8a-S8b)         *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/05_aim4_prevalence_bycountry_`today'.smcl", replace name(prev)

use "$data/IWISE_analytic_`data_date'.dta", clear
svyset

quietly levelsof country, local(countries)
tempfile mean_obs mean_imp cat_obs cat_imp


*------------------------------------------------------------------------------*
* 5.1  Estimate the mean score and the category proportions in each country
*------------------------------------------------------------------------------*
* The outer loop runs twice: s = obs for the complete-case sample and
* s = imp for the item-imputed sample. Estimates are read from r(table),
* whose rows 1, 2, 5, and 6 hold the estimate, its standard error, and the
* lower and upper 95% confidence limits.
foreach s in obs imp {
    local sfx = cond("`s'" == "obs", "", "_imp")

    tempname pf_mean pf_cat
    postfile `pf_mean' int country_code str30 country_name int region_code ///
                       str30 region_name str20 wave                        ///
                       long n_obs                                          ///
                       double(mean se lcl ucl)                             ///
                       byte estimated                                      ///
        using "`mean_`s''", replace
    postfile `pf_cat'  int country_code str30 country_name int region_code ///
                       str30 region_name str20 wave                        ///
                       long n_obs byte level_code str25 level_name         ///
                       long n_in_level                                     ///
                       double(prop lcl ucl)                                ///
                       byte estimated                                      ///
        using "`cat_`s''", replace

    foreach c of local countries {
        local cname : label (country) `c'
        quietly summarize region if country == `c', meanonly
        local rcode = r(mean)
        local rname : label (region) `rcode'
        quietly levelsof year_wave_wise if country == `c', local(waves) clean
        local wave_str : subinstr local waves " " ", ", all

        *--- Mean score -------------------------------------------------------*
        quietly count if country == `c' & !missing(iwisescore`sfx')
        local n = r(N)

        local m   = .
        local se  = .
        local lcl = .
        local ucl = .
        local est = 0
        capture quietly svy, subpop(if country == `c' & ///
                !missing(iwisescore`sfx')): mean iwisescore`sfx'
        if _rc == 0 {
            matrix T = r(table)
            local m   = T[1, 1]
            local se  = T[2, 1]
            local lcl = T[5, 1]
            local ucl = T[6, 1]
            local est = 1
        }
        else {
            di as err "Mean score not estimated for `cname' (`s')"
        }
        post `pf_mean' (`c') ("`cname'") (`rcode') ("`rname'") ///
                       ("`wave_str'") (`n') (`m') (`se') (`lcl') (`ucl') (`est')

        *--- Category proportions ---------------------------------------------*
        quietly count if country == `c' & !missing(iwise_cat`sfx')
        local n = r(N)

        * r(table) has one column per category, named 1bn.iwise_cat,
        * 2.iwise_cat, and so on. The digit that starts each name gives the
        * category, and col_1 to col_4 record where each one is.
        forvalues lev = 1/4 {
            local col_`lev' = 0
        }
        capture quietly svy, subpop(if country == `c' & ///
                !missing(iwise_cat`sfx')): proportion iwise_cat`sfx'
        if _rc == 0 {
            matrix T = r(table)
            local j = 0
            foreach name in `: colnames T' {
                local ++j
                local col_`=substr("`name'", 1, 1)' = `j'
            }
        }
        else {
            di as err "Category proportions not estimated for `cname' (`s')"
        }

        forvalues lev = 1/4 {
            local lname : label iwiseCatL `lev'
            quietly count if country == `c' & iwise_cat`sfx' == `lev'
            local nlev = r(N)

            local prop = .
            local lcl = .
            local ucl = .
            local est = 0
            if `col_`lev'' > 0 {
                local prop = T[1, `col_`lev'']
                local lcl = T[5, `col_`lev'']
                local ucl = T[6, `col_`lev'']
                local est = 1
            }
            post `pf_cat' (`c') ("`cname'") (`rcode') ("`rname'")           ///
                          ("`wave_str'") (`n') (`lev') ("`lname'") (`nlev') ///
                          (`prop') (`lcl') (`ucl') (`est')
        }
    }
    postclose `pf_mean'
    postclose `pf_cat'
    di as txt "Estimates made in `: word count `countries'' countries (`s')"
}


*------------------------------------------------------------------------------*
* 5.2  Export the workbook (Tables S8a-S8b)
*------------------------------------------------------------------------------*
local xlsx "$out/Aim4_prevalence_bycountry_`today'.xlsx"
capture erase "`xlsx'"

foreach stat in mean cat {
    foreach s in obs imp {
        local sheet = cond("`stat'" == "mean", "Mean", "Cat") ///
                    + cond("`s'" == "obs", "_Obs", "_Imp")

        preserve
        use "``stat'_`s''", clear

        quietly count if estimated == 1
        di as txt "`sheet': `r(N)' of `=_N' rows estimated"

        gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
        label variable country_code "Country code"
        label variable country_name "Country"
        label variable region_code  "Region code"
        label variable region_name  "Region"
        label variable wave         "Wave(s)"
        label variable lcl          "95% LCL"
        label variable ucl          "95% UCL"
        label variable estimated    "Estimated (1=yes)"

        if "`stat'" == "mean" {
            sort country_sort
            label variable n_obs "N analyzed"
            label variable se    "SE"
            label variable mean  "Mean IWISE score (0-36)"
            if "`s'" == "imp" {
                label variable mean "Mean IWISE score (0-36, imputed)"
            }
            local columns n_obs mean se lcl ucl estimated
        }
        else {
            sort country_sort level_code
            label variable n_obs      "N analyzed (country)"
            label variable level_code "Level code"
            label variable level_name "IWISE category"
            label variable n_in_level "N in category"
            label variable prop       "Proportion"
            if "`s'" == "imp" {
                label variable prop "Proportion (imputed)"
            }
            local columns n_obs level_code level_name n_in_level ///
                          prop lcl ucl estimated
        }

        export excel country_code country_name region_code region_name wave ///
                     `columns'                                              ///
            using "`xlsx'", sheet("`sheet'") firstrow(varlabels) sheetreplace
        restore
    }
}

di as txt _newline "Saved `xlsx'"

log close prev

* End of Section 5


*==============================================================================*
* SECTION 6.  AIM 4 - PREVALENCE: ITEM FIGURE, OBSERVED ITEMS                  *
*                                                                              *
*  Purpose : Percentage of respondents affirming each of the 12 IWISE items    *
*            (any response other than "never"), one line per country,          *
*            colored by region. The figure follows Figure 2 of Young et al.    *
*            2021 but shows the percentage affirming, not the mean response.   *
*            It is not in the paper.                                           *
*  Method  : Weighted percentage in each country (wgt_norm), using the         *
*            observed items. The combined line is the unweighted mean of the   *
*            76 country values.                                                *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Figure_item_affirm_<date>.png and .pdf                     *
*            Stata/item_affirm_plotdata_<date>.dta and .csv                    *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/06_aim4_item_affirm_figure_`today'.smcl", replace name(itemfig)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 6.1  Percentage affirming each item, by country
*------------------------------------------------------------------------------*
* An item is affirmed if the response is anything other than "never".
foreach it of global iwise_suffixes {
    gen byte aff_`it' = (iwise_`it' > 0) if !missing(iwise_`it')
}

collapse (mean) aff_* (first) region_combined [pweight = wgt_norm], by(country)
decode country, gen(country_str)

* One row per country and item
reshape long aff_, i(country) j(item) string
rename aff_ pct
replace pct = pct * 100


*------------------------------------------------------------------------------*
* 6.2  Item names and order, and the mean across countries
*------------------------------------------------------------------------------*
* Items are plotted in the order asked in the survey. Every country counts
* equally in the combined mean.
gen str20 item_disp = ""
bysort item: egen combined_mean = mean(pct)
gen byte item_order = .
label variable item_order "IWISE item (survey order)"

label define itemL $iwise_labels, replace
local k = 0
foreach it of global iwise_suffixes {
    local ++k
    replace item_order = `k'                    if item == "`it'"
    replace item_disp  = "`: label itemL `k''"  if item == "`it'"
}
label values item_order itemL

tabstat combined_mean, by(item_order) statistics(mean) nototal format(%5.1f)


*------------------------------------------------------------------------------*
* 6.3  Plot variables
*------------------------------------------------------------------------------*
* One y variable per region, missing outside that region, so that each
* region's lines can have their own color.
forvalues r = 1/5 {
    gen pct_r`r' = pct if region_combined == `r'
    label variable pct_r`r' "% affirming (region == `r')"
}

* The combined mean is the same in every country, so it is plotted from the
* rows of one country only.
quietly summarize country, meanonly
local first_country = r(min)
gen combined_plot = combined_mean if country == `first_country'

sort country item_order
save "$data/item_affirm_plotdata_`today'.dta", replace
export delimited "$data/item_affirm_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 6.4  Figure: percentage affirming each item
*------------------------------------------------------------------------------*
* With the data sorted by country and item, connect(L) draws a line only
* while x increases. The item number falls from 12 to 1 between countries,
* so every country gets its own line. The region names in the legend are
* those set in the Setup block.
label define regComb $region_labels, replace
forvalues r = 1/5 {
    local region`r' : label regComb `r'
}

twoway                                                                 ///
    (connected pct_r1 item_order, connect(L) lcolor(orange%60)         ///
        lwidth(thin) mcolor(orange%60) msymbol(O) msize(vsmall))       ///
    (connected pct_r2 item_order, connect(L) lcolor(forest_green%60)   ///
        lwidth(thin) mcolor(forest_green%60) msymbol(T) msize(vsmall)) ///
    (connected pct_r3 item_order, connect(L) lcolor(cranberry%60)      ///
        lwidth(thin) mcolor(cranberry%60) msymbol(Oh) msize(vsmall))   ///
    (connected pct_r4 item_order, connect(L) lcolor(ebblue%60)         ///
        lwidth(thin) mcolor(ebblue%60) msymbol(S) msize(vsmall))       ///
    (connected pct_r5 item_order, connect(L) lcolor(purple%60)         ///
        lwidth(thin) mcolor(purple%60) msymbol(Dh) msize(vsmall))      ///
    (connected combined_plot item_order if country == `first_country', ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)      ///
        lwidth(thick) lpattern(dash))                                  ///
    ,                                                                  ///
    ytitle("Percent affirming (%)", size(medium))                      ///
    xtitle("")                                                         ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)        ///
    ylabel(0(20)100, angle(0) labsize(small) grid)                     ///
    legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"             ///
                 4 "`region4'" 5 "`region5'"                           ///
                 6 "Combined country means")                           ///
           position(2) ring(0) cols(1) size(small)                     ///
           region(lstyle(none) fcolor(white%80)))                      ///
    graphregion(color(white)) plotregion(color(white))                 ///
    name(item_affirm, replace)                                         ///
    xsize(10) ysize(6)

graph export "$out/Figure_item_affirm_`today'.png", width(2400) replace
graph export "$out/Figure_item_affirm_`today'.pdf", replace

di as txt _newline "Saved $out/Figure_item_affirm_`today'.png and .pdf"
di as txt "Saved $data/item_affirm_plotdata_`today'.dta and .csv"

log close itemfig

* End of Section 6


*==============================================================================*
* SECTION 7.  AIM 4 - PREVALENCE: ITEM FIGURES, IMPUTED ITEMS                  *
*                                                                              *
*  Purpose : For each of the 12 IWISE items, the percentage of respondents     *
*            affirming it and the mean response (0-3) in each country, using   *
*            the item-imputed items. The mean-response figure is Figure 1.     *
*  Method  : Weighted percentages and means in each country (wgt_norm). The    *
*            combined values are unweighted means of the 76 country values.    *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Figure_mean_response_imputed_<date>.png and .pdf (Figure 1)*
*            Output/Figure_pct_affirm_imputed_<date>.png and .pdf              *
*            Output/Aim4_item_summary_imputed_<date>.xlsx, with the sheets     *
*            Percent_affirming and Mean_response                               *
*            Stata/item_summary_plotdata_imputed_<date>.dta and .csv           *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/07_aim4_item_figures_`today'.smcl", replace name(itemfigs)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 7.1  Percentage affirming and mean response for each item, by country
*------------------------------------------------------------------------------*
* aff_* is 1 if the response is anything other than "never"; resp_* is the
* response itself (0-3).
foreach it of global iwise_suffixes {
    gen byte  aff_`it'  = (iwise_`it'_imp > 0) if !missing(iwise_`it'_imp)
    gen float resp_`it' = iwise_`it'_imp
}

collapse (mean) aff_* resp_* (first) region_combined ///
    [pweight = wgt_norm], by(country)
decode country, gen(country_str)

foreach it of global iwise_suffixes {
    replace aff_`it' = aff_`it' * 100
}

tempfile country_wide
save "`country_wide'"


*------------------------------------------------------------------------------*
* 7.2  Workbook: one row per country, then the mean across countries
*------------------------------------------------------------------------------*
local xlsx "$out/Aim4_item_summary_imputed_`today'.xlsx"
capture erase "`xlsx'"

foreach stat in aff resp {
    local sheet = cond("`stat'" == "aff", "Percent_affirming", "Mean_response")
    local unit  = cond("`stat'" == "aff", "%", "mean")

    use "`country_wide'", clear

    * Value labels are not kept by collapse, so they are defined here.
    * regComb gives the Region column its names, and itemL holds the item
    * names used in the column headings.
    label define regComb $region_labels, replace
    label define itemL   $iwise_labels,  replace
    label values region_combined regComb

    local last = _N + 1
    set obs `last'
    replace country_str = "Combined across countries" in `last'

    local k = 0
    foreach it of global iwise_suffixes {
        local ++k
        quietly summarize `stat'_`it', meanonly
        local combined = r(mean)
        replace `stat'_`it' = `combined' in `last'
        label variable `stat'_`it' "`: label itemL `k'' (`unit')"
    }

    * Countries in alphabetical order, with the combined row last
    gen byte combined_row = (_n == `last')
    gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
    sort combined_row country_sort

    label variable country_str     "Country"
    label variable region_combined "Region"
    export excel country_str region_combined `stat'_* ///
        using "`xlsx'", sheet("`sheet'") firstrow(varlabels) sheetreplace
}


*------------------------------------------------------------------------------*
* 7.3  Plot data: one row per country and item
*------------------------------------------------------------------------------*
use "`country_wide'", clear
reshape long aff_ resp_, i(country) j(item) string
rename aff_  pct
rename resp_ mean_resp

* Items are plotted in the order asked in the survey.
gen byte item_order = .
local k = 0
foreach it of global iwise_suffixes {
    local ++k
    replace item_order = `k' if item == "`it'"
}
label define itemL $iwise_labels, replace
label values item_order itemL

* Mean across countries, in which every country counts equally
bysort item_order: egen combined_mean_pct  = mean(pct)
bysort item_order: egen combined_mean_resp = mean(mean_resp)

* One y variable per region, missing outside that region, so that each
* region's lines can have their own color.
forvalues r = 1/5 {
    gen pct_r`r'  = pct       if region_combined == `r'
    gen resp_r`r' = mean_resp if region_combined == `r'
}

* The combined means are the same in every country, so they are plotted
* from the rows of one country only.
quietly summarize country, meanonly
local first_country = r(min)
gen combined_pct_plot  = combined_mean_pct  if country == `first_country'
gen combined_resp_plot = combined_mean_resp if country == `first_country'

sort country item_order
save "$data/item_summary_plotdata_imputed_`today'.dta", replace
export delimited "$data/item_summary_plotdata_imputed_`today'.csv", replace


*------------------------------------------------------------------------------*
* 7.4  Figure: percentage affirming each item
*------------------------------------------------------------------------------*
* With the data sorted by country and item, connect(L) draws a line only
* while x increases. The item number falls from 12 to 1 between countries,
* so every country gets its own line. The region names in the legends of
* this figure and the next are those set in the Setup block.
label define regComb $region_labels, replace
forvalues r = 1/5 {
    local region`r' : label regComb `r'
}

twoway                                                                     ///
    (connected pct_r1 item_order, connect(L) lcolor(orange%60)             ///
        lwidth(thin) mcolor(orange%60) msymbol(O) msize(vsmall))           ///
    (connected pct_r2 item_order, connect(L) lcolor(forest_green%60)       ///
        lwidth(thin) mcolor(forest_green%60) msymbol(T) msize(vsmall))     ///
    (connected pct_r3 item_order, connect(L) lcolor(cranberry%60)          ///
        lwidth(thin) mcolor(cranberry%60) msymbol(Oh) msize(vsmall))       ///
    (connected pct_r4 item_order, connect(L) lcolor(ebblue%60)             ///
        lwidth(thin) mcolor(ebblue%60) msymbol(S) msize(vsmall))           ///
    (connected pct_r5 item_order, connect(L) lcolor(purple%60)             ///
        lwidth(thin) mcolor(purple%60) msymbol(Dh) msize(vsmall))          ///
    (connected combined_pct_plot item_order if country == `first_country', ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)          ///
        lwidth(thick) lpattern(dash))                                      ///
    ,                                                                      ///
    ytitle("Percent affirming (%)", size(medium))                          ///
    xtitle("")                                                             ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)            ///
    ylabel(0(20)100, angle(0) labsize(small) grid)                         ///
    legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"                 ///
                 4 "`region4'" 5 "`region5'"                               ///
                 6 "Combined country means")                               ///
           position(2) ring(0) cols(1) size(small)                         ///
           region(lstyle(none) fcolor(white%80)))                          ///
    graphregion(color(white)) plotregion(color(white))                     ///
    name(fig_pct, replace) xsize(10) ysize(6)

graph export "$out/Figure_pct_affirm_imputed_`today'.png", width(2400) replace
graph export "$out/Figure_pct_affirm_imputed_`today'.pdf", replace


*------------------------------------------------------------------------------*
* 7.5  Figure 1: mean response to each item (0-3)
*------------------------------------------------------------------------------*
twoway                                                                      ///
    (connected resp_r1 item_order, connect(L) lcolor(orange%60)             ///
        lwidth(thin) mcolor(orange%60) msymbol(O) msize(vsmall))            ///
    (connected resp_r2 item_order, connect(L) lcolor(forest_green%60)       ///
        lwidth(thin) mcolor(forest_green%60) msymbol(T) msize(vsmall))      ///
    (connected resp_r3 item_order, connect(L) lcolor(cranberry%60)          ///
        lwidth(thin) mcolor(cranberry%60) msymbol(Oh) msize(vsmall))        ///
    (connected resp_r4 item_order, connect(L) lcolor(ebblue%60)             ///
        lwidth(thin) mcolor(ebblue%60) msymbol(S) msize(vsmall))            ///
    (connected resp_r5 item_order, connect(L) lcolor(purple%60)             ///
        lwidth(thin) mcolor(purple%60) msymbol(Dh) msize(vsmall))           ///
    (connected combined_resp_plot item_order if country == `first_country', ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)           ///
        lwidth(thick) lpattern(dash))                                       ///
    ,                                                                       ///
    ytitle("Mean response score (0-3)", size(medium))                       ///
    xtitle("")                                                              ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)             ///
    ylabel(0 "0" 0.5 "0${mdot}5" 1 "1" 1.5 "1${mdot}5" 2 "2"                ///
           2.5 "2${mdot}5" 3 "3", angle(0) labsize(small) grid)             ///
    legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"                  ///
                 4 "`region4'" 5 "`region5'"                                ///
                 6 "Combined country means")                                ///
           position(2) ring(0) cols(1) size(small)                          ///
           region(lstyle(none) fcolor(white%80)))                           ///
    graphregion(color(white)) plotregion(color(white))                      ///
    name(fig_resp, replace) xsize(10) ysize(6)

graph export "$out/Figure_mean_response_imputed_`today'.png", ///
    width(2400) replace
graph export "$out/Figure_mean_response_imputed_`today'.pdf", replace

di as txt _newline "Saved in $out:"
di as txt "  Figure_pct_affirm_imputed_`today'.png and .pdf"
di as txt "  Figure_mean_response_imputed_`today'.png and .pdf"
di as txt "  Aim4_item_summary_imputed_`today'.xlsx"
di as txt "Saved $data/item_summary_plotdata_imputed_`today'.dta and .csv"

log close itemfigs

* End of Section 7


*==============================================================================*
* SECTION 8.  AIM 4 - PREVALENCE: CATEGORIES BY COUNTRY                        *
*                                                                              *
*  Purpose : Stacked horizontal bars showing the percentage of each country's  *
*            population with low, moderate, and high water insecurity.         *
*            No-to-marginal is not drawn; it is 100 minus the bar length.      *
*            Countries are grouped by region and sorted within region by the   *
*            total percentage with any water insecurity.                       *
*  Method  : Weighted percentages in each country (wgt_norm), from the         *
*            item-imputed category (iwise_cat_imp).                            *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Figure_WI_categories_by_country_imputed_<date>.png and     *
*            .pdf (Figure 2)                                                   *
*            Output/Aim4_WI_categories_by_country_imputed_<date>.xlsx          *
*            Stata/wi_categories_plotdata_imputed_<date>.dta and .csv          *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/08_aim4_wi_categories_figure_`today'.smcl", replace name(wifig)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 8.1  Percentage in each category, by country
*------------------------------------------------------------------------------*
* iwise_cat_imp: 1 = no-to-marginal, 2 = low, 3 = moderate, 4 = high
gen byte low_ind  = (iwise_cat_imp == 2) if !missing(iwise_cat_imp)
gen byte mod_ind  = (iwise_cat_imp == 3) if !missing(iwise_cat_imp)
gen byte high_ind = (iwise_cat_imp == 4) if !missing(iwise_cat_imp)

collapse (mean) low_ind mod_ind high_ind (first) region_combined ///
    [pweight = wgt_norm], by(country)

foreach v in low_ind mod_ind high_ind {
    replace `v' = `v' * 100
}
rename low_ind  pct_low
rename mod_ind  pct_mod
rename high_ind pct_high

* Any water insecurity (low, moderate, or high), used to sort the countries,
* and no-to-marginal as the remainder
gen pct_total_wi = pct_low + pct_mod + pct_high
decode country, gen(country_str)
gen pct_nomarg = 100 - pct_total_wi

save "$data/wi_categories_plotdata_imputed_`today'.dta", replace
export delimited "$data/wi_categories_plotdata_imputed_`today'.csv", replace

* The ten countries with the most water insecurity
gsort -pct_total_wi
list country_str region_combined pct_low pct_mod pct_high pct_total_wi ///
    in 1/10, abbrev(20) noobs sep(0)


*------------------------------------------------------------------------------*
* 8.2  Workbook with the percentages behind the figure
*------------------------------------------------------------------------------*
* The figure shows no numbers, so the percentages are exported here. Table
* S8a, from Section 5, reports the same percentages with confidence
* intervals.

* collapse drops the value label of region_combined. It is attached again,
* and the region names are kept as a string for the workbook and the figure.
label define regComb $region_labels, replace
label values region_combined regComb
decode region_combined, gen(region_name)

* The nolabel option writes the two code columns as numbers.
preserve
gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
sort region_combined country_sort

label variable country         "Country code"
label variable country_str     "Country"
label variable region_combined "Region code"
label variable region_name     "Region"
label variable pct_nomarg      "% No-to-marginal (0-2)"
label variable pct_low         "% Low (3-11)"
label variable pct_mod         "% Moderate (12-23)"
label variable pct_high        "% High (24-36)"
label variable pct_total_wi    "% with any water insecurity (Low+Mod+High)"

local xlsx "$out/Aim4_WI_categories_by_country_imputed_`today'.xlsx"
capture erase "`xlsx'"
export excel country country_str region_combined region_name  ///
             pct_nomarg pct_low pct_mod pct_high pct_total_wi ///
    using "`xlsx'", sheet("By country") firstrow(varlabels) nolabel replace
restore

di as txt _newline "Saved `xlsx'"


*------------------------------------------------------------------------------*
* 8.3  Figure 2
*------------------------------------------------------------------------------*
* graph hbar with two over() groups repeats all 76 country names in every
* region panel, so the chart is drawn with twoway rbar instead. Each country
* has its own position on the y axis, with a gap between regions. The region
* names are part of the y-axis labels, in bold, in the gap above the first
* country of each region.

* Countries by region, then by descending total water insecurity. The
* country name breaks ties, so the order is the same on every run.
gsort region_combined -pct_total_wi country_str

* Position on the y axis, leaving two empty rows between regions
egen region_grp = group(region_combined)
gen y_pos = _n + (region_grp - 1) * 2

* Start and end of each stacked segment
gen low_start  = 0
gen low_end    = pct_low
gen mod_start  = pct_low
gen mod_end    = pct_low + pct_mod
gen high_start = pct_low + pct_mod
gen high_end   = pct_total_wi

* y-axis labels: country names, then the region names in bold
local ylabs ""
forvalues i = 1/`=_N' {
    local cty = country_str[`i']
    local pos = y_pos[`i']
    local ylabs `"`ylabs' `pos' "`cty'""'
}
quietly levelsof region_grp, local(rgs)
foreach r of local rgs {
    quietly summarize y_pos if region_grp == `r', meanonly
    local label_y = r(min) - 1
    quietly levelsof region_name if region_grp == `r', local(r_name) clean
    local ylabs `"`ylabs' `label_y' "{bf:`r_name'}""'
}

* y-axis range, with room above the first region name and below the last
* country
quietly summarize y_pos
local ymin = r(min) - 1.7
local ymax = r(max) + 1

twoway                                                      ///
    (rbar low_start low_end y_pos, horizontal               ///
        fcolor("250 200 50%70") lcolor("250 200 50%70")     ///
        lwidth(none) barwidth(0.75))                        ///
    (rbar mod_start mod_end y_pos, horizontal               ///
        fcolor("240 130 40%70") lcolor("240 130 40%70")     ///
        lwidth(none) barwidth(0.75))                        ///
    (rbar high_start high_end y_pos, horizontal             ///
        fcolor("200 35 40%70")  lcolor("200 35 40%70")      ///
        lwidth(none) barwidth(0.75))                        ///
    ,                                                       ///
    yscale(reverse range(`ymin' `ymax'))                    ///
    ylabel(`ylabs', labsize(*0.45) angle(0) nogrid noticks) ///
    ytitle("")                                              ///
    xlabel(0(10)100, labsize(small) grid)                   ///
    xtitle("Percentage of population", size(medsmall))      ///
    legend(order(1 "Low (IWISE 3-11)"                       ///
                 2 "Moderate (IWISE 12-23)"                 ///
                 3 "High (IWISE 24-36)")                    ///
           position(6) ring(2) cols(1) size(small)          ///
           symxsize(4) keygap(2) rowgap(0.5)                ///
           title("Level of water insecurity", size(small))  ///
           region(lstyle(none)))                            ///
    graphregion(color(white) margin(l+5))                   ///
    plotregion(color(white) margin(small))                  ///
    name(wi_cats, replace)                                  ///
    xsize(9) ysize(18)

graph export "$out/Figure_WI_categories_by_country_imputed_`today'.png", ///
    width(2400) replace
graph export "$out/Figure_WI_categories_by_country_imputed_`today'.pdf", ///
    replace

di as txt _newline "Saved in $out:"
di as txt "  Figure_WI_categories_by_country_imputed_`today'.png and .pdf"
di as txt "Saved in $data:"
di as txt "  wi_categories_plotdata_imputed_`today'.dta and .csv"

log close wifig

* End of Section 8


*==============================================================================*
* SECTION 9.  AIM 5 - DISPARITIES: DIFFERENCES BY COUNTRY                      *
*                                                                              *
*  Purpose : In each country, the difference between two groups in the         *
*            prevalence of moderate-to-high water insecurity (IWISE score of   *
*            12 or more, item-imputed), for four characteristics:              *
*              gender      women vs. men                                       *
*              income      lowest vs. highest quintile                         *
*              education   primary or less vs. tertiary, ages 25 or older      *
*              urbanicity  rural vs. urban or peri-urban                       *
*            and the prevalence in every category of each characteristic.      *
*  Method  : Survey-weighted linear regression of the 0/1 outcome on the       *
*            group indicator, one country at a time (subpop). The coefficient  *
*            is the difference in prevalence. Prevalences by category are      *
*            survey-weighted means. All 95% confidence limits are the          *
*            estimate plus or minus 1.96 standard errors.                      *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Output/Aim5_disparity_forest_<date>.xlsx, with one sheet of       *
*            differences per characteristic (Table S9) and one sheet of        *
*            prevalences by category per characteristic (Tables S10a-S10d      *
*            are gender, education, urbanicity, and income, in that order)     *
*            Output/Figure_<key>_wi_disparity_<date>.png and .pdf, where       *
*            <key> is gender (Figure S1), education (S2), urbanicity (S3),     *
*            or income (S4)                                                    *
*            Stata/Aim5_disparities_allchars_<date>.dta and .csv (read by      *
*            Section 10)                                                       *
*            Stata/Aim5_disparities_groups_<date>.dta                          *
*            Stata/<key>_wi_disparity_plotdata_<date>.dta and .csv             *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/09_aim5_disparity_forests_`today'.smcl", replace name(disp9)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 9.1  Outcome and settings for the four characteristics
*------------------------------------------------------------------------------*
* Outcome: moderate-to-high water insecurity, from the item-imputed score
gen byte modhigh = iwise12_imp
label variable modhigh "Moderate-to-high WI (IWISE score >=12, imputed)"
tabulate modhigh, missing

* For each characteristic:
*   key       name used in file and sheet names
*   contrast  0/1 indicator from Section 1.10 (1 = group expected to have
*             more water insecurity, 0 = reference group)
*   high, low names of group 1 and group 0 (and short forms for the figure)
*   title     wording for the x-axis title of the figure
*   catvar    variable with all categories, and cats, the values to report,
*             for the prevalences by category. The value label cat_<key>
*             holds the category names used in Tables S10a-S10d.
*   catif     extra restriction on the prevalences by category

local key1      gender
local contrast1 gender_disp
local high1     "Women"
local low1      "Men"
local high_sh1  "Women"
local low_sh1   "Men"
local title1    "women vs. men"
local catvar1   gender
local cats1     1 2
local catif1
label define cat_gender 1 "Men" 2 "Women", replace

local key2      income
local contrast2 income_disp
local high2     "Lowest quintile (Q1)"
local low2      "Highest quintile (Q5)"
local high_sh2  "Q1"
local low_sh2   "Q5"
local title2    "lowest vs. highest income quintile"
local catvar2   income_quintile
local cats2     1 2 3 4 5
local catif2
label define cat_income 1 "Q1 (lowest)" 2 "Q2" 3 "Q3" 4 "Q4" ///
                        5 "Q5 (highest)", replace

* Education: as for the contrast, the prevalences by category are limited to
* adults aged 25 or older.
local key3      education
local contrast3 edu_disp
local high3     "Primary or less (25+)"
local low3      "Tertiary (25+)"
local high_sh3  "Primary"
local low_sh3   "Tertiary"
local title3    "primary-or-less vs. tertiary education (ages 25+)"
local catvar3   edu
local cats3     1 2 3
local catif3    "& age >= 25 & !missing(age)"
label define cat_education 1 "Primary or less"               ///
                           2 "Secondary up to some tertiary" ///
                           3 "Completed tertiary", replace

local key4      urbanicity
local contrast4 urban_disp
local high4     "Rural"
local low4      "Urban/peri-urban"
local high_sh4  "Rural"
local low_sh4   "Urban"
local title4    "rural vs. urban/peri-urban"
local catvar4   urban_imp
local cats4     0 1
local catif4
label define cat_urbanicity 0 "Rural" 1 "Urban/peri-urban", replace

quietly levelsof country, local(countries)


*------------------------------------------------------------------------------*
* 9.2  Difference between the two groups, by country
*------------------------------------------------------------------------------*
* One row per country and characteristic. The regression constant is the
* prevalence in the reference group, and the coefficient is the difference
* (group 1 minus group 0). Both are multiplied by 100. The results are read
* by Sections 10 and 11.
tempfile results_all
tempname pf_all
postfile `pf_all' str20 char_key str50 row_label int region_grp ///
                  double pct_high double pct_low                ///
                  double diff double lcl double ucl             ///
                  long n_high long n_low                        ///
    using "`results_all'", replace

forvalues a = 1/4 {
    local key  `key`a''
    local axis `contrast`a''

    di as txt _newline "Differences by `key' (`title`a'')"

    foreach c of local countries {
        local cname : label (country) `c'
        quietly summarize region_combined if country == `c', meanonly
        local rgrp = r(mean)

        local diff  = .
        local lcl   = .
        local ucl   = .
        local pct_h = .
        local pct_l = .

        * Respondents in each group
        quietly count if country == `c' & !missing(modhigh) & `axis' == 1
        local n_h = r(N)
        quietly count if country == `c' & !missing(modhigh) & `axis' == 0
        local n_l = r(N)

        * The difference is not estimated where a group has no respondents
        * (for example, a country with no one in a tertiary-education or
        * income-quintile group).
        if `n_h' > 0 & `n_l' > 0 {
            capture quietly svy, subpop(if country == `c' & ///
                    !missing(modhigh, `axis')): regress modhigh ib0.`axis'
            if _rc == 0 {
                local cons_p = _b[_cons]
                local diff_p = _b[1.`axis']
                local se_p   = _se[1.`axis']
                local diff   = `diff_p' * 100
                local lcl    = (`diff_p' - 1.96 * `se_p') * 100
                local ucl    = (`diff_p' + 1.96 * `se_p') * 100
                local pct_l  = `cons_p' * 100
                local pct_h  = (`cons_p' + `diff_p') * 100
            }
            else {
                di as err "  `cname': regression not fitted"
            }
        }
        else {
            di as txt "  `cname': not estimated (group sizes `n_h' and `n_l')"
        }

        post `pf_all' ("`key'") ("`cname'") (`rgrp')               ///
                      (`pct_h') (`pct_l') (`diff') (`lcl') (`ucl') ///
                      (`n_h') (`n_l')
    }
}
postclose `pf_all'


*------------------------------------------------------------------------------*
* 9.3  Prevalence in every category, by country
*------------------------------------------------------------------------------*
* The differences above compare the two extreme categories. Here the
* prevalence is estimated in every category of each characteristic (for
* example, all five income quintiles), in each country.
tempfile groups_all
tempname pf_grp
postfile `pf_grp' str20 char_key str50 row_label int region_grp ///
                  int level_code str40 level_label              ///
                  double pct double lcl double ucl long n_group ///
    using "`groups_all'", replace

gen byte in_group = 0

forvalues a = 1/4 {
    local key `key`a''

    di as txt _newline "Prevalence by category of `key' (`catvar`a'')"

    foreach c of local countries {
        local cname : label (country) `c'
        quietly summarize region_combined if country == `c', meanonly
        local rgrp = r(mean)

        foreach level of local cats`a' {
            local llab : label cat_`key' `level'

            quietly replace in_group = country == `c' ///
                & `catvar`a'' == `level' & !missing(modhigh) `catif`a''

            quietly count if in_group
            local n_g = r(N)
            local p = .
            local l = .
            local u = .
            if `n_g' > 0 {
                capture quietly svy, subpop(in_group): mean modhigh
                if _rc == 0 {
                    local p = _b[modhigh] * 100
                    local l = (_b[modhigh] - 1.96 * _se[modhigh]) * 100
                    local u = (_b[modhigh] + 1.96 * _se[modhigh]) * 100
                }
            }
            post `pf_grp' ("`key'") ("`cname'") (`rgrp') ///
                          (`level') ("`llab'") (`p') (`l') (`u') (`n_g')
        }
    }
}
postclose `pf_grp'
drop in_group


*------------------------------------------------------------------------------*
* 9.4  Save the differences
*------------------------------------------------------------------------------*
* The respondent-level data are not needed after this point.
use "`results_all'", clear

label define regComb $region_labels, replace
label values region_grp regComb

label variable char_key   "Characteristic (gender/income/education/urbanicity)"
label variable row_label  "Country"
label variable region_grp "Region"
label variable pct_high   "% mod-to-high WI in high (disadvantaged) group"
label variable pct_low    "% mod-to-high WI in low (advantaged) group"
label variable diff       "Difference (pp), high - low group"
label variable lcl        "95% LCL (pp)"
label variable ucl        "95% UCL (pp)"
label variable n_high     "N in high group"
label variable n_low      "N in low group"

save "$data/Aim5_disparities_allchars_`today'.dta", replace
export delimited "$data/Aim5_disparities_allchars_`today'.csv", replace


*------------------------------------------------------------------------------*
* 9.5  Forest plot and workbook sheet for each characteristic
*------------------------------------------------------------------------------*
* Countries are grouped by region and sorted within region from the largest
* to the smallest difference. Region names are printed in bold in the gap
* above each region. Three columns to the right of the plot give the
* difference and the prevalence in each group.
local xlsx "$out/Aim5_disparity_forest_`today'.xlsx"
capture erase "`xlsx'"

forvalues a = 1/4 {
    local key      `key`a''
    local axis_ttl "`title`a''"
    local hi_short "`high_sh`a''"
    local lo_short "`low_sh`a''"

    use "$data/Aim5_disparities_allchars_`today'.dta", clear
    keep if char_key == "`key'"

    * Position on the y axis, leaving two empty rows between regions.
    * The country name breaks ties, so the order is the same on every run.
    gsort region_grp -diff row_label
    egen region_idx = group(region_grp)
    gen y_pos = _n + (region_idx - 1) * 2

    save "$data/`key'_wi_disparity_plotdata_`today'.dta", replace
    export delimited "$data/`key'_wi_disparity_plotdata_`today'.csv", replace

    *--- y-axis labels: country names, then the region names in bold ----------*
    local ylabs ""
    forvalues i = 1/`=_N' {
        local name = row_label[`i']
        local pos  = y_pos[`i']
        local ylabs `"`ylabs' `pos' "`name'""'
    }
    quietly levelsof region_idx, local(rgs)
    foreach r of local rgs {
        quietly summarize y_pos if region_idx == `r', meanonly
        local label_y = r(min) - 1
        quietly levelsof region_grp if region_idx == `r', local(rg_real) clean
        local r_name : label regComb `rg_real'
        local ylabs `"`ylabs' `label_y' "{bf:`r_name'}""'
    }

    *--- x-axis range, rounded outward to the nearest 10 ----------------------*
    quietly summarize lcl
    local diff_min = floor(r(min) / 10) * 10
    quietly summarize ucl
    local diff_max = ceil(r(max) / 10) * 10
    local diff_min = min(`diff_min', -10)
    local diff_max = max(`diff_max', 10)

    *--- Columns of printed estimates to the right of the plot ----------------*
    * The offsets are proportions of the axis range, so the three columns
    * stay apart whatever the range.
    local span   = `diff_max' - `diff_min'
    local col1_x = `diff_max' + 0.12 * `span'
    local col2_x = `diff_max' + 0.25 * `span'
    local col3_x = `diff_max' + 0.38 * `span'
    local x_min  = `diff_min' - 0.02 * `span'
    local x_max  = `col3_x'  + 0.05 * `span'

    gen col1_x_var = `col1_x' if !missing(diff)
    gen col2_x_var = `col2_x' if !missing(pct_high)
    gen col3_x_var = `col3_x' if !missing(pct_low)

    * Printed estimates, with the decimal marker chosen in Setup
    foreach v in diff pct_high pct_low {
        gen str20 `v'_lbl = subinstr(string(`v', "%4.1f"), ".", "$mdot", .) ///
            if !missing(`v')
    }

    quietly summarize y_pos
    local ymin = -5
    local ymax = r(max) + 1
    local head_top = -4
    local head_bot = -2.5

    *--- Figure ---------------------------------------------------------------*
    twoway                                                                  ///
        (rcap lcl ucl y_pos, horizontal lcolor(black) lwidth(thin))         ///
        (scatter y_pos diff, msymbol(O) mcolor(black) msize(vsmall))        ///
        (scatter y_pos col1_x_var, msymbol(i)                               ///
            mlabel(diff_lbl) mlabposition(9) mlabgap(0)                     ///
            mlabsize(*0.5) mlabcolor(black))                                ///
        (scatter y_pos col2_x_var, msymbol(i)                               ///
            mlabel(pct_high_lbl) mlabposition(9) mlabgap(0)                 ///
            mlabsize(*0.5) mlabcolor(black))                                ///
        (scatter y_pos col3_x_var, msymbol(i)                               ///
            mlabel(pct_low_lbl) mlabposition(9) mlabgap(0)                  ///
            mlabsize(*0.5) mlabcolor(black))                                ///
        ,                                                                   ///
        yscale(reverse range(`ymin' `ymax'))                                ///
        ylabel(`ylabs', labsize(*0.42) angle(0) nogrid noticks)             ///
        ytitle("")                                                          ///
        xscale(range(`x_min' `x_max'))                                      ///
        xlabel(`diff_min'(10)`diff_max', labsize(small))                    ///
        xtitle("Difference (percentage points, 95% CI) in moderate-to-high" ///
               "water insecurity: `axis_ttl'", size(vsmall))                ///
        xline(0, lcolor(gs10) lpattern(dash) lwidth(thin))                  ///
        text(`head_top' `col1_x' "{bf:Diff}",       size(*0.55) place(c))   ///
        text(`head_bot' `col1_x' "{bf:(pp)}",       size(*0.55) place(c))   ///
        text(`head_top' `col2_x' "{bf:`hi_short'}", size(*0.55) place(c))   ///
        text(`head_bot' `col2_x' "{bf:(%)}",        size(*0.55) place(c))   ///
        text(`head_top' `col3_x' "{bf:`lo_short'}", size(*0.55) place(c))   ///
        text(`head_bot' `col3_x' "{bf:(%)}",        size(*0.55) place(c))   ///
        legend(off)                                                         ///
        graphregion(color(white) margin(l+6 r+4 b+5 t+3))                   ///
        plotregion(color(white) margin(medsmall))                           ///
        name(forest_`key', replace)                                         ///
        xsize(14) ysize(22)

    graph export "$out/Figure_`key'_wi_disparity_`today'.png", ///
        width(2400) replace
    graph export "$out/Figure_`key'_wi_disparity_`today'.pdf", replace
    di as txt "Saved $out/Figure_`key'_wi_disparity_`today'.png and .pdf"

    *--- Workbook sheet -------------------------------------------------------*
    decode region_grp, gen(region_name)
    gen str40 high_group = "`high`a''"
    gen str40 low_group  = "`low`a''"

    label variable row_label   "Country"
    label variable region_name "Region"
    label variable high_group  "High-WI group"
    label variable low_group   "Low-WI group"
    label variable pct_high    "High group: mod-to-high WI (%)"
    label variable pct_low     "Low group: mod-to-high WI (%)"
    label variable diff        "Difference (pp), high - low"
    label variable lcl         "95% LCL (pp)"
    label variable ucl         "95% UCL (pp)"
    label variable n_high      "N (high group)"
    label variable n_low       "N (low group)"

    export excel row_label region_name high_group low_group ///
                 pct_high pct_low diff lcl ucl n_high n_low ///
        using "`xlsx'", sheet("`key'") firstrow(varlabels) sheetreplace
}


*------------------------------------------------------------------------------*
* 9.6  Save and export the prevalences by category (Tables S10a-S10d)
*------------------------------------------------------------------------------*
use "`groups_all'", clear
label define regComb $region_labels, replace
label values region_grp regComb
decode region_grp, gen(region_name)

label variable row_label   "Country"
label variable region_name "Region"
label variable level_code  "Category code"
label variable level_label "Category"
label variable pct         "Mod-to-high WI (%)"
label variable lcl         "95% LCL"
label variable ucl         "95% UCL"
label variable n_group     "N in category"

* Countries in alphabetical order within region, then category
gen country_sort = ustrregexrf(row_label, "$sortkey_strip", "")
sort char_key region_grp country_sort level_code

save "$data/Aim5_disparities_groups_`today'.dta", replace
forvalues a = 1/4 {
    export excel row_label region_name level_label pct lcl ucl n_group ///
        using "`xlsx'" if char_key == "`key`a''",                      ///
        sheet("`key`a''_groups") firstrow(varlabels) sheetreplace
}

di as txt _newline "Saved `xlsx'"
di as txt "Saved $data/Aim5_disparities_allchars_`today'.dta and .csv"
di as txt "Saved $data/Aim5_disparities_groups_`today'.dta"

log close disp9

* End of Section 9


*==============================================================================*
* SECTION 10. AIM 5 - DISPARITIES: DIFFERENCE VS. PREVALENCE                   *
*                                                                              *
*  Purpose : For each characteristic, a scatter of the country differences     *
*            from Section 9 (y axis) against the country prevalence of         *
*            moderate-to-high water insecurity (x axis), with a linear fit,    *
*            to show whether the differences are larger where water            *
*            insecurity is more common.                                        *
*  Method  : Country prevalence is the survey-weighted mean of the 0/1         *
*            outcome. The correlation and the linear fit are across            *
*            countries, each counted once.                                     *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*            Stata/Aim5_disparities_allchars_<date>.dta (Section 9, same day)  *
*  Output  : Output/Figure_<key>_disparity_vs_prevalence_<date>.png and .pdf,  *
*            where <key> is gender (Figure S5), education (S6), urbanicity     *
*            (S7), or income (S8)                                              *
*            Output/Figure_disparity_vs_prevalence_2x2_<date>.png and .pdf     *
*            Stata/disparity_vs_prevalence_plotdata_<date>.dta and .csv        *
*            (read by Section 11)                                              *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/10_aim5_disparity_vs_prevalence_`today'.smcl", ///
    replace name(dvp)

use "$data/IWISE_analytic_`data_date'.dta", clear

* The four characteristics, with the y-axis title of each scatter and the
* title of each panel in the combined figure
local key1    gender
local ytitle1 "Difference (pp), women vs. men"
local panel1  "Gender (women vs. men)"

local key2    income
local ytitle2 "Difference (pp), Q1 vs. Q5 income"
local panel2  "Household income (Q1 vs. Q5)"

local key3    education
local ytitle3 "Difference (pp), primary or less vs. tertiary (25+)"
local panel3  "Education (primary or less vs. tertiary, 25+)"

local key4    urbanicity
local ytitle4 "Difference (pp), rural vs. urban/peri-urban"
local panel4  "Urbanicity (rural vs. urban/peri-urban)"


*------------------------------------------------------------------------------*
* 10.1 Prevalence of moderate-to-high water insecurity, by country
*------------------------------------------------------------------------------*
gen byte modhigh = iwise12_imp
label variable modhigh "Moderate-to-high WI (IWISE score >=12, imputed)"

tempfile prevalence
tempname pf
postfile `pf' str50 row_label double pct_modhigh using "`prevalence'", replace

quietly levelsof country, local(countries)
foreach c of local countries {
    local cname : label (country) `c'
    local pct_mh = .
    capture quietly svy, subpop(if country == `c' & !missing(modhigh)): ///
        mean modhigh
    if _rc == 0 {
        local pct_mh = _b[modhigh] * 100
    }
    post `pf' ("`cname'") (`pct_mh')
}
postclose `pf'


*------------------------------------------------------------------------------*
* 10.2 Add the prevalence to the differences from Section 9
*------------------------------------------------------------------------------*
* The respondent-level data are not needed after this point. Each country's
* prevalence is repeated on its four rows, one per characteristic. merge
* re-sorts the rows, so the row order of the Section 9 file is restored
* afterwards.
use "$data/Aim5_disparities_allchars_`today'.dta", clear
gen long row = _n
merge m:1 row_label using "`prevalence'", keepusing(pct_modhigh) nogen
sort row
drop row

label variable pct_modhigh "% moderate-to-high WI (country-level)"
label define regComb $region_labels, replace
label values region_grp regComb

* Region names for the legends, as set in the Setup block
forvalues r = 1/5 {
    local region`r' : label regComb `r'
}

save "$data/disparity_vs_prevalence_plotdata_`today'.dta", replace
export delimited "$data/disparity_vs_prevalence_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 10.3 Correlation and linear regression across countries
*------------------------------------------------------------------------------*
* r_<key> is printed in the legend of each figure.
forvalues a = 1/4 {
    local key `key`a''
    di as txt _newline "`key': difference vs. prevalence across countries"
    pwcorr pct_modhigh diff if char_key == "`key'", sig obs
    local r_`key' = r(rho)
    regress diff pct_modhigh if char_key == "`key'"
    summarize diff if char_key == "`key'", detail
}


*------------------------------------------------------------------------------*
* 10.4 Scatter for each characteristic
*------------------------------------------------------------------------------*
* Regions have the colors used in Sections 6 and 7: orange for Sub-Saharan
* Africa, green for the Middle East and North Africa, cranberry for Asia,
* blue for Latin America, and purple for Europe, Northern America, and
* Australia. Each scatter is drawn twice: at full size, and as a small panel
* without a legend (nodraw) for the combined figure in Section 10.5.
forvalues a = 1/4 {
    local key      `key`a''
    local ytitle_a "`ytitle`a''"
    local sub_a    "`panel`a''"

    use "$data/disparity_vs_prevalence_plotdata_`today'.dta", clear
    keep if char_key == "`key'"

    * r, with the decimal marker chosen in Setup, and the legend entry of
    * the fitted line
    local rtxt = subinstr(strtrim(string(`r_`key'', "%4.2f")), ".", "$mdot", .)
    local fit_lbl "Linear fit (r = `rtxt'; countries equally weighted)"

    * One pair of plot variables per region, so each region has its own
    * marker and legend entry
    forvalues r = 1/5 {
        gen pct_r`r'  = pct_modhigh if region_grp == `r'
        gen diff_r`r' = diff        if region_grp == `r'
    }

    *--- Full-size figure -----------------------------------------------------*
    twoway                                                               ///
        (scatter diff_r1 pct_r1, msymbol(O) mcolor(orange%70)            ///
            msize(medlarge))                                             ///
        (scatter diff_r2 pct_r2, msymbol(T) mcolor(forest_green%70)      ///
            msize(medlarge))                                             ///
        (scatter diff_r3 pct_r3, msymbol(D) mcolor(cranberry%70)         ///
            msize(medlarge))                                             ///
        (scatter diff_r4 pct_r4, msymbol(S) mcolor(ebblue%70)            ///
            msize(medlarge))                                             ///
        (scatter diff_r5 pct_r5, msymbol(O) mcolor(purple%70)            ///
            msize(medlarge))                                             ///
        (lfit diff pct_modhigh, lcolor(gs8) lpattern(dash) lwidth(thin)) ///
        ,                                                                ///
        yline(0, lcolor(gs12) lpattern(solid) lwidth(thin))              ///
        ytitle("`ytitle_a'", size(medium))                               ///
        xtitle("Percentage of population with moderate-to-high"          ///
               " water insecurity (IWISE score {&ge} 12)", size(medium)) ///
        ylabel(, angle(0) labsize(small) grid)                           ///
        xlabel(0(10)80, labsize(small) grid)                             ///
        legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"           ///
                     4 "`region4'" 5 "`region5'"                         ///
                     6 "`fit_lbl'")                                      ///
               position(3) cols(1) size(small)                           ///
               region(lstyle(none)))                                     ///
        graphregion(color(white)) plotregion(color(white))               ///
        name(disp_prev_`key', replace)                                   ///
        xsize(12) ysize(7)

    graph export "$out/Figure_`key'_disparity_vs_prevalence_`today'.png", ///
        width(2400) replace
    graph export "$out/Figure_`key'_disparity_vs_prevalence_`today'.pdf", ///
        replace

    *--- Panel for the combined figure ----------------------------------------*
    twoway                                                               ///
        (scatter diff_r1 pct_r1, msymbol(O) mcolor(orange%70)            ///
            msize(small))                                                ///
        (scatter diff_r2 pct_r2, msymbol(T) mcolor(forest_green%70)      ///
            msize(small))                                                ///
        (scatter diff_r3 pct_r3, msymbol(D) mcolor(cranberry%70)         ///
            msize(small))                                                ///
        (scatter diff_r4 pct_r4, msymbol(S) mcolor(ebblue%70)            ///
            msize(small))                                                ///
        (scatter diff_r5 pct_r5, msymbol(O) mcolor(purple%70)            ///
            msize(small))                                                ///
        (lfit diff pct_modhigh, lcolor(gs8) lpattern(dash) lwidth(thin)) ///
        ,                                                                ///
        yline(0, lcolor(gs12) lpattern(solid) lwidth(thin))              ///
        ytitle("Diff (pp)", size(small))                                 ///
        xtitle("% mod-to-high WI", size(small))                          ///
        ylabel(, angle(0) labsize(vsmall) grid)                          ///
        xlabel(0(20)80, labsize(vsmall) grid)                            ///
        subtitle("`sub_a'; r = `rtxt'", size(small)                      ///
            justification(left) margin(small))                           ///
        legend(off)                                                      ///
        graphregion(color(white)) plotregion(color(white))               ///
        name(panel_`key', replace) nodraw
}


*------------------------------------------------------------------------------*
* 10.5 Combined figure with the four panels
*------------------------------------------------------------------------------*
* The shared legend is a separate graph, drawn from an empty six-row dataset
* and placed under the four panels.
preserve
clear
set obs 6
gen byte g = _n
gen x = .
gen y = .
twoway                                                                    ///
    (scatter y x if g == 1, msymbol(O) mcolor(orange%70) msize(small))    ///
    (scatter y x if g == 2, msymbol(T) mcolor(forest_green%70)            ///
        msize(small))                                                     ///
    (scatter y x if g == 3, msymbol(D) mcolor(cranberry%70) msize(small)) ///
    (scatter y x if g == 4, msymbol(S) mcolor(ebblue%70) msize(small))    ///
    (scatter y x if g == 5, msymbol(O) mcolor(purple%70) msize(small))    ///
    (line y x if g == 6, lcolor(gs8) lpattern(dash))                      ///
    ,                                                                     ///
    legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"                ///
                 4 "`region4'" 5 "`region5'"                              ///
                 6 "Linear fit")                                          ///
           cols(3) size(small) region(lstyle(none)))                      ///
    yscale(off) xscale(off)                                               ///
    ylabel("", noticks nogrid) xlabel("", noticks nogrid)                 ///
    ytitle("") xtitle("")                                                 ///
    graphregion(color(white)) plotregion(color(white))                    ///
    name(panel_legend, replace) nodraw
restore

graph combine panel_gender panel_income panel_education panel_urbanicity, ///
    cols(2) rows(2)                                                       ///
    title("Country-level disparity vs. prevalence, by characteristic",    ///
        size(medsmall) justification(center))                             ///
    graphregion(color(white))                                             ///
    ysize(9) xsize(12)                                                    ///
    name(disp_prev_2x2_nolegend, replace) nodraw

graph combine disp_prev_2x2_nolegend panel_legend, ///
    cols(1) rows(2)                                ///
    imargin(zero)                                  ///
    graphregion(color(white))                      ///
    ysize(10) xsize(12)                            ///
    name(disp_prev_2x2, replace)

graph export "$out/Figure_disparity_vs_prevalence_2x2_`today'.png", ///
    width(2400) replace
graph export "$out/Figure_disparity_vs_prevalence_2x2_`today'.pdf", replace

di as txt _newline "Saved in $out:"
forvalues a = 1/4 {
    di as txt "  Figure_`key`a''_disparity_vs_prevalence_`today'.png and .pdf"
}
di as txt "  Figure_disparity_vs_prevalence_2x2_`today'.png and .pdf"
di as txt "Saved $data/disparity_vs_prevalence_plotdata_`today'.dta and .csv"

log close dvp

* End of Section 10


*==============================================================================*
* SECTION 11. AIM 5 - DISPARITIES: ALL FOUR CHARACTERISTICS                    *
*                                                                              *
*  Purpose : One figure with the country differences from Section 9 for all    *
*            four characteristics: gender (women minus men), education         *
*            (primary or less minus tertiary), household income (lowest        *
*            minus highest quintile), and urbanicity (rural minus urban or     *
*            peri-urban). Each characteristic has a position on the x axis,    *
*            and each country is a dot colored by region. The dashed line      *
*            marks no difference.                                              *
*  Method  : Dots are moved sideways by a random amount (jitter) so that       *
*            they overlap less. The seed and the row order are fixed, so the   *
*            figure is the same on every run.                                  *
*  Input   : Stata/disparity_vs_prevalence_plotdata_<date>.dta (Section 10,    *
*            same day)                                                         *
*  Output  : Output/Figure_disparity_overview_<date>.png and .pdf (Figure 3)   *
*            Stata/disparity_overview_plotdata_<date>.dta and .csv             *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today "$today"
capture log close _all
log using "$logs/11_aim5_disparity_overview_`today'.smcl", replace name(over11)


*------------------------------------------------------------------------------*
* 11.1 Load the differences and set the x-axis positions
*------------------------------------------------------------------------------*
use "$data/disparity_vs_prevalence_plotdata_`today'.dta", clear
keep row_label region_grp char_key diff
drop if missing(diff)

* Positions follow the order in Figure 3: gender, education, household
* income, urbanicity.
gen byte char_x = .
replace  char_x = 1 if char_key == "gender"
replace  char_x = 2 if char_key == "education"
replace  char_x = 3 if char_key == "income"
replace  char_x = 4 if char_key == "urbanicity"
label define charXL 1 "Gender" 2 "Education" 3 "Household income" ///
                    4 "Urbanicity", replace
label values char_x charXL
label variable char_x "Sociodemographic characteristic"


*------------------------------------------------------------------------------*
* 11.2 Jitter and plot variables
*------------------------------------------------------------------------------*
* Each dot is moved by up to 0.30 to either side of its position. The random
* numbers are assigned row by row, so the rows are sorted before the seed is
* set.
sort char_x row_label
set seed 20260603
gen double char_x_jit = char_x + (runiform() - 0.5) * 0.60

* One pair of plot variables per region, so each region has its own marker
forvalues r = 1/5 {
    gen double x_r`r' = char_x_jit if region_grp == `r'
    gen double y_r`r' = diff       if region_grp == `r'
}

save "$data/disparity_overview_plotdata_`today'.dta", replace
export delimited "$data/disparity_overview_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 11.3 Summary of the differences, by characteristic
*------------------------------------------------------------------------------*
tabstat diff, by(char_x) stats(mean median sd min p25 p75 max n) format(%5.1f)

di as txt _newline "Countries with a positive difference (more water " ///
    "insecurity in the group expected to have more):"
forvalues k = 1/4 {
    quietly count if char_x == `k' & diff > 0
    local n_pos = r(N)
    quietly count if char_x == `k'
    di as txt "  `: label charXL `k'': `n_pos' of `r(N)'"
}


*------------------------------------------------------------------------------*
* 11.4 Figure 3
*------------------------------------------------------------------------------*
* Regions have the colors used in Section 10. The region names in the legend
* are those set in the Setup block.
label define regComb $region_labels, replace
forvalues r = 1/5 {
    local region`r' : label regComb `r'
}

twoway                                                                   ///
    (scatter y_r1 x_r1, msymbol(O) mcolor(orange%60)       msize(small)) ///
    (scatter y_r2 x_r2, msymbol(T) mcolor(forest_green%60) msize(small)) ///
    (scatter y_r3 x_r3, msymbol(D) mcolor(cranberry%60)    msize(small)) ///
    (scatter y_r4 x_r4, msymbol(S) mcolor(ebblue%60)       msize(small)) ///
    (scatter y_r5 x_r5, msymbol(O) mcolor(purple%60)       msize(small)) ///
    ,                                                                    ///
    yline(0, lcolor(gs10) lpattern(dash) lwidth(thin))                   ///
    ytitle("Percentage point difference"                                 ///
           "in moderate-to-high water insecurity",                       ///
        size(small))                                                     ///
    xtitle("")                                                           ///
    xscale(range(0.4 4.6))                                               ///
    xlabel(1 `" "Gender" "(Women vs. Men)" "'                            ///
           2 `" "Education" "(Primary or less vs. Tertiary, 25+)" "'     ///
           3 `" "Household income" "(Lowest vs. Highest quintile)" "'    ///
           4 `" "Urbanicity" "(Rural vs. Urban/peri-urban)" "',          ///
        labsize(vsmall) noticks)                                         ///
    ylabel(, angle(0) labsize(small) grid)                               ///
    legend(order(1 "`region1'" 2 "`region2'" 3 "`region3'"               ///
                 4 "`region4'" 5 "`region5'")                            ///
           position(6) ring(1) cols(3) size(small)                       ///
           region(lstyle(none)))                                         ///
    graphregion(color(white) margin(medium))                             ///
    plotregion(color(white) margin(medium))                              ///
    name(disp_overview, replace)                                         ///
    xsize(14) ysize(8)

graph export "$out/Figure_disparity_overview_`today'.png", width(2400) replace
graph export "$out/Figure_disparity_overview_`today'.pdf", replace

di as txt _newline "Saved $out/Figure_disparity_overview_`today'.png and .pdf"
di as txt "Saved $data/disparity_overview_plotdata_`today'.dta and .csv"

log close over11

* End of Section 11


*==============================================================================*
* SECTION 12. AIM 3 - EQUIVALENCE: MGCFA DATA FILES                            *
*                                                                              *
*  Purpose : Write the two data files read by the MGCFA models in              *
*            mplus/mgcfa/, one with the observed items and one with the        *
*            item-imputed items (Tables 1 and S5).                             *
*  Method  : The files hold the 71 countries with country_mplus codes 1-71     *
*            (Section 1.11). Each row is one respondent: country code,         *
*            weight, stratum, and the 12 items, separated by spaces, with no   *
*            header row. Missing responses are written as 999.                 *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Mplus/iwise_cc_71.dat   observed items                            *
*            Mplus/iwise_imp_71.dat  item-imputed items                        *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/12_mgcfa_dataprep_`today'.smcl", replace name(mgcfaprep)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 12.1 Keep the 71 MGCFA countries
*------------------------------------------------------------------------------*
* Codes 72-76 (Australia, Cambodia, Canada, the United Kingdom, and Vietnam)
* are left out, because their response-category cells were too sparse for
* MGCFA estimation. All 76 countries are in the alignment models
* (Section 13).
keep if country_mplus <= 71

* Respondents by country code
tabulate country_mplus
quietly levelsof country_mplus
assert r(r) == 71


*------------------------------------------------------------------------------*
* 12.2 Write the two data files
*------------------------------------------------------------------------------*
* The suffix in each file name matches the suffix of the Mplus input files
* that read it.
*   cc   The observed items, iw1-iw12. Mplus uses every respondent who
*        answered at least one item, so this is the observed-item
*        (unimputed) sample of the paper. The suffix dates from an earlier
*        version of the files and does not mean that the file is limited
*        to respondents who answered all 12 items.
*   imp  The item-imputed items. Respondents missing four or more items
*        have no imputed items, so all 12 are written as 999 and Mplus
*        leaves these respondents out.
*
* The weight is wgt_using. It equals Gallup's weight (wgt) in 75 countries.
* In India, where three samples from the 2020 round are pooled, it is the
* combined-sample weight supplied with the dataset, on which wgt_norm
* (Sections 1-11) is also based.
assert !missing(wgt_using, stratum)

foreach s in cc imp {
    preserve

    * For the imputed file, the imputed items take the names iw1-iw12.
    if "`s'" == "imp" {
        drop iw1-iw12
        local k = 0
        foreach it of global iwise_suffixes {
            local ++k
            rename iwise_`it'_imp iw`k'
        }
    }

    * Responses must be 0, 1, 2, or 3, or missing.
    forvalues k = 1/12 {
        assert inlist(iw`k', 0, 1, 2, 3) | missing(iw`k')
    }

    * Every response category of every item must occur in every country.
    * The MGCFA models estimate three thresholds per item in each country
    * and cannot be estimated otherwise.
    local n_empty = 0
    forvalues k = 1/12 {
        forvalues level = 0/3 {
            forvalues c = 1/71 {
                quietly count if country_mplus == `c' & iw`k' == `level'
                if r(N) == 0 {
                    di as err "  `: label mplusL `c'': item `k', " ///
                        "response `level' not observed"
                    local ++n_empty
                }
            }
        }
    }
    assert `n_empty' == 0

    * Rows with at least one non-missing item. Mplus leaves out rows on
    * which all 12 items are missing and reports this number as its total
    * sample size.
    egen byte n_nonmiss = rownonmiss(iw1-iw12)
    quietly count if n_nonmiss > 0
    local n_used = r(N)

    * Rows are sorted by country code and respondent ID, so the file is the
    * same on every run.
    sort  country_mplus wpid
    keep  country_mplus wgt_using stratum iw1-iw12
    order country_mplus wgt_using stratum iw1-iw12

    * Mplus reads 999 as missing (MISSING ARE ALL (999) in the input files).
    forvalues k = 1/12 {
        quietly replace iw`k' = 999 if missing(iw`k')
    }

    * Columns: country code, weight (10 decimals), stratum, and the 12 items
    tempname fh
    file open `fh' using "$mplus/iwise_`s'_71.dat", write replace text
    forvalues i = 1/`=_N' {
        file write `fh' (country_mplus[`i']) " "
        file write `fh' %14.10f (wgt_using[`i']) " "
        file write `fh' (stratum[`i'])
        forvalues k = 1/12 {
            file write `fh' " " (iw`k'[`i'])
        }
        file write `fh' _n
    }
    file close `fh'

    di as txt "Saved $mplus/iwise_`s'_71.dat: `=_N' rows, of which " ///
        "`n_used' have at least one non-missing item"
    restore
}

log close mgcfaprep

* End of Section 12


*==============================================================================*
* SECTION 13. AIM 3 - EQUIVALENCE: ALIGNMENT DATA FILES                        *
*                                                                              *
*  Purpose : Write the two data files read by the alignment models in          *
*            mplus/alignment/, one with the observed items and one with the    *
*            item-imputed items (Tables S6a-S7b).                              *
*  Method  : As in Section 12, but for all 76 countries (country_mplus codes   *
*            1-76). Afghanistan, code 1, is the reference group of the fixed   *
*            alignment models.                                                 *
*  Input   : Stata/IWISE_analytic_<date>.dta                                   *
*  Output  : Mplus/iwise_cc_76.dat   observed items                            *
*            Mplus/iwise_imp_76.dat  item-imputed items                        *
*==============================================================================*

clear all
version 17

if "$today" == "" {
    di as err "Run the User settings and Setup blocks at the top of this"
    di as err "do-file before this section."
    exit 198
}
local today     "$today"
local data_date "$data_date"
capture log close _all
log using "$logs/13_alignment_dataprep_`today'.smcl", replace name(aligndp)

use "$data/IWISE_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 13.1 Countries
*------------------------------------------------------------------------------*
* Respondents by country code
tabulate country_mplus
quietly levelsof country_mplus
assert r(r) == 76


*------------------------------------------------------------------------------*
* 13.2 Write the two data files
*------------------------------------------------------------------------------*
* The file suffixes (cc for the observed items, imp for the item-imputed
* items), the weight, and the layout of the files are described in
* Section 12.2.
assert !missing(wgt_using, stratum)

foreach s in cc imp {
    preserve

    * For the imputed file, the imputed items take the names iw1-iw12.
    if "`s'" == "imp" {
        drop iw1-iw12
        local k = 0
        foreach it of global iwise_suffixes {
            local ++k
            rename iwise_`it'_imp iw`k'
        }
    }

    * Responses must be 0, 1, 2, or 3, or missing.
    forvalues k = 1/12 {
        assert inlist(iw`k', 0, 1, 2, 3) | missing(iw`k')
    }

    * Response categories that no respondent in a country chose. They are
    * listed in the log and do not stop the run. They occur only in the
    * five countries left out of the MGCFA models, and the alignment models
    * were estimated with them.
    local n_empty = 0
    forvalues k = 1/12 {
        forvalues level = 0/3 {
            forvalues c = 1/76 {
                quietly count if country_mplus == `c' & iw`k' == `level'
                if r(N) == 0 {
                    di as txt "  `: label mplusL `c'': item `k', " ///
                        "response `level' not observed"
                    local ++n_empty
                }
            }
        }
    }
    di as txt "  Empty response categories (`s' file): `n_empty'"

    * Rows with at least one non-missing item. Mplus leaves out rows on
    * which all 12 items are missing and reports this number as its number
    * of observations.
    egen byte n_nonmiss = rownonmiss(iw1-iw12)
    quietly count if n_nonmiss > 0
    local n_used = r(N)

    * Rows are sorted by country code and respondent ID, so the file is the
    * same on every run.
    sort  country_mplus wpid
    keep  country_mplus wgt_using stratum iw1-iw12
    order country_mplus wgt_using stratum iw1-iw12

    * Mplus reads 999 as missing (MISSING ARE ALL (999) in the input files).
    forvalues k = 1/12 {
        quietly replace iw`k' = 999 if missing(iw`k')
    }

    * Columns: country code, weight (10 decimals), stratum, and the 12 items
    tempname fh
    file open `fh' using "$mplus/iwise_`s'_76.dat", write replace text
    forvalues i = 1/`=_N' {
        file write `fh' (country_mplus[`i']) " "
        file write `fh' %14.10f (wgt_using[`i']) " "
        file write `fh' (stratum[`i'])
        forvalues k = 1/12 {
            file write `fh' " " (iw`k'[`i'])
        }
        file write `fh' _n
    }
    file close `fh'

    di as txt "Saved $mplus/iwise_`s'_76.dat: `=_N' rows, of which " ///
        "`n_used' have at least one non-missing item"
    restore
}

log close aligndp

* End of Section 13


*==============================================================================*
* End of iwise_validation_master.do                                            *
*==============================================================================*
