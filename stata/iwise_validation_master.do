/*==============================================================================

  Replication code (Stata): "Validation of the Individual Water Insecurity
  Experiences Scale in 76 countries to assess prevalence and disparities"
  (Miller, Bose, Frongillo, & Young; not yet published)

  This single do-file reproduces all Stata analyses. The Mplus measurement
  models (MGCFA and alignment) are in the accompanying /mplus folder;
  Sections 12-13 below export the datasets those models read.
  See README.md for full instructions.

  Released under the MIT License (see LICENSE). If this code contributes to
  your work, please cite the paper above.

  Sections (run top to bottom; after Section 1 has been run once, any
  section can also be run on its own):
    1   Data cleaning and harmonization (Gallup World Poll working dataset).
        Subsection 1.11 exports the supplementary item-missingness workbook
        and verifies that single imputation was limited to respondents
        missing three or fewer of the 12 IWISE items.
    2   Aim 1  Reliability - Cronbach's alpha, by country
    3   Aim 2  Construct validity - pooled prevalence ratios
    4   Aim 2  Construct validity - by-country prevalence ratios
    5   Aim 4  Prevalence - by-country means and category prevalences
    6   Aim 4  Item-affirmation figure (observed items)
    7   Aim 4  Item-level figures and summary workbook (imputed items)
    8   Aim 4  Water-insecurity categories stacked-bar figure
    9   Aim 5  Disparity forest plots (gender, income, education, urbanicity)
    10  Aim 5  Disparity vs. prevalence scatters
    11  Aim 5  Cross-characteristic disparity overview figure
    12  Aim 3  Mplus data prep - MGCFA .dat files (71 countries)
    13  Aim 3  Mplus data prep - alignment .dat files (76 countries)

  Requirements : Stata 17 or later (developed in Stata 19); base Stata only.
  Data         : Gallup World Poll microdata are proprietary and are not
                 distributed with this code. See README.md.

==============================================================================*/


*==============================================================================*
*  >>> EDIT THIS BLOCK BEFORE RUNNING - nothing else needs to be changed <<<   *
*==============================================================================*

* (1) Project root - the folder where all output will be written. Subfolders
*     Stata/, Output/, Logs/, and Mplus/ are created here if they do not
*     exist. Use forward slashes on every platform, eg:
*       Windows : "C:/Users/yourname/Documents/IWISE_validation"
*       Mac     : "/Users/yourname/Documents/IWISE_validation"
global root  "PATH/TO/YOUR/PROJECT/FOLDER"

* (2) Full path to the Gallup World Poll working dataset (.dta). Gallup World
*     Poll microdata are proprietary and are NOT distributed with this code;
*     they must be obtained from Gallup under license (see README.md).
global raw_file "PATH/TO/YOUR/GALLUP_WORLD_POLL_WORKING_DATASET.dta"

* (3) Date stamp (YYYY_MM_DD) of the cleaned analytic file to analyze.
*     Leave blank for a full top-to-bottom run: Section 1 writes the analytic
*     file with today's stamp and Sections 2-13 read that same file. Set a
*     specific date only to re-run later sections against an analytic file
*     cleaned on an earlier day.
global data_date ""

*==============================================================================*
*  Setup (no edits needed below this line)                                     *
*==============================================================================*

clear all
set more off
set linesize 100
capture log close _all

global data  "$root/Stata"
global out   "$root/Output"
global logs  "$root/Logs"
global mplus "$root/Mplus"
cap mkdir "$data"
cap mkdir "$out"
cap mkdir "$logs"
cap mkdir "$mplus"

* Today's date stamp (YYYY_MM_DD) for output and log filenames.
local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
global today "`today'"
if "$data_date" == "" global data_date "$today"

* Regex stripped from the front of display names to form the traditional
* alphabetical sort key (see Section 1.8). "Democratic ..." is intentionally
* not stripped so the Democratic Republic of Congo sorts under D.
global sortkey_strip "^(The |Republic of |Arab Republic of |Islamic Republic of |Federated States of )"

* Lancet journals print decimals with a middle dot (0·5 rather than 0.5).
* Figure text that shows decimals is built through this global so the exported
* images match the journal style; logs and Excel tables keep ordinary periods.
global mdot = uchar(183)

* 12 IWISE item suffixes and the observed / imputed item-variable lists.
global iwise_suffixes "worry interrupt clothes plans food hands body drink angry sleep none shame"
global obs_items "iwise_worry iwise_interrupt iwise_clothes iwise_plans iwise_food iwise_hands iwise_body iwise_drink iwise_angry iwise_sleep iwise_none iwise_shame"
global imp_items "iwise_worry_imp iwise_interrupt_imp iwise_clothes_imp iwise_plans_imp iwise_food_imp iwise_hands_imp iwise_body_imp iwise_drink_imp iwise_angry_imp iwise_sleep_imp iwise_none_imp iwise_shame_imp"

di as txt _newline "Setup complete: root=$root | data_date=$data_date | today=$today"


*==============================================================================*
* SECTION 1.  DATA CLEANING AND HARMONIZATION                                  *
*                                                                              *
*  Purpose     : Clean and harmonize the Gallup IWISE working dataset for      *
*                downstream validity, prevalence, and disparity analyses.      *
*  Output      : IWISE_022026_analytic_<data_date>.dta                         *
*==============================================================================*

clear all
set more off
set linesize 100

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
capture log close _all
log using "$logs/01_clean_iwise_gallup_`today'.smcl", replace name(clean_iwise)


*------------------------------------------------------------------------------*
* 1.1  Load working dataset and basic orientation
*------------------------------------------------------------------------------*
use "$raw_file", clear

describe, short
isid wpid
count    
* Drop the excluded Palestine wave; keep 2022 only (WP5 39 = Palestine,
* wave 20.1 = the excluded wave; see Section 12.1 for details).
drop if WP5 == 39 & wave == 20.1

*------------------------------------------------------------------------------*
* 1.2  Harmonize variable names
*------------------------------------------------------------------------------*
* 1.2a  Archive pre-existing `age` and `employment` rather than dropping them
*       (they appear to be earlier-cleaned versions; we keep them in case they
*       contain something different from WP1220 / EMP_2010).
foreach v in age employment {
    capture confirm variable `v'
    if !_rc {
        rename `v' `v'_orig
        label variable `v'_orig "Original `v' variable (pre-rename, archived)"
    }
}

* 1.2b  Rename remaining WP* and Gallup-coded variables to readable names.
*       Wrapped in `capture confirm` so the script does not error if a
*       variable has already been renamed in a prior run.
capture confirm variable WP12
if !_rc rename WP12               hh_size_15plus
capture confirm variable WP1219
if !_rc rename WP1219             gender
capture confirm variable WP1220
if !_rc rename WP1220             age
capture confirm variable WP1220RECODED_1
if !_rc rename WP1220RECODED_1    agecat
capture confirm variable WP1223
if !_rc rename WP1223             marital
capture confirm variable WP1230
if !_rc rename WP1230             children_u15
capture confirm variable WP2319
if !_rc rename WP2319             hh_income_feel
capture confirm variable WP3117
if !_rc rename WP3117             edu
capture confirm variable WP4657
if !_rc rename WP4657             bornincountry
capture confirm variable EMP_2010
if !_rc rename EMP_2010           employment
capture confirm variable INCOME_2
if !_rc rename INCOME_2           hh_income_intl
capture confirm variable INCOME_5
if !_rc rename INCOME_5           income_quintile
capture confirm variable degurba
if !_rc rename degurba            urbanicity
capture confirm variable wgtnorm_using
if !_rc rename wgtnorm_using      wgt_norm
capture confirm variable globalregion
if !_rc rename globalregion       region
capture confirm variable wgt
if !_rc rename wgt                weight
capture confirm variable strata
if !_rc rename strata             stratum

* 1.2c  Rename the raw IWISE items WP21123-WP21134 -> iw1-iw12 and recode
*       1-4 to 0-3, with DK (8) / Refused (9) set to MISSING (not 999).
forvalues k = 21123/21134 {
    local i = `k' - 21122
    capture confirm variable WP`k'
    if !_rc rename WP`k' iw`i'
}

foreach x of numlist 1/12 {
    recode iw`x' (1 = 0) (2 = 1) (3 = 2) (4 = 3) (8 9 = .)
    label values iw`x' .   // strip any inherited Gallup label; iwiseL added below
}


*------------------------------------------------------------------------------*
* 1.3  Variable labels
*------------------------------------------------------------------------------*
label variable wpid                      "Gallup unique respondent ID"
label variable weight                    "Gallup base sampling weight"
label variable wgt_norm                  "Normalized weight (country sums to 1)"
label variable stratum                   "Gallup sampling stratum"
label variable country                   "Country (Gallup numeric code)"
label variable region                    "World region"

label variable age                       "Age in years (continuous)"
label variable agecat                    "Age (5 categories)"
label variable gender                    "Gender"
label variable marital                   "Marital status (raw, with DK/Refused)"
label variable children_u15              "Children <15 in household (raw)"
label variable hh_size_15plus            "Household residents 15+ (raw)"
label variable bornincountry             "Born in this country (raw)"
label variable urbanicity                "Degree of urbanization"
label variable employment                "Employment status"
label variable hh_income_intl            "Annual household income (international $)"
label variable income_quintile           "Per-capita household income quintile"
label variable hh_income_feel            "Feel about household income (raw, with DK/Refused)"
capture label variable edu               "Education (raw Gallup)"

label variable year_wave_wise            "Year/wave of WISE module"
label variable year_wave_gallup_recent   "Most recent Gallup interview year"

label variable waterdissatisfied         "Dissatisfied with local water quality (0/1)"


*------------------------------------------------------------------------------*
* 1.4  IWISE items - attach value labels
*------------------------------------------------------------------------------*
* The iwise_* variables already carry the iwiseL label, but iw1-iw12 and
* iwise_*_imp do not (per the 2026-05-18 codebook). Attach iwiseL.
capture label define iwiseL ///
    0 "Never" ///
    1 "1-2 months" ///
    2 "Some, not all, months" ///
    3 "Almost every month", replace

foreach v of varlist iw1-iw12 {
    label values `v' iwiseL
}

local impvars iwise_worry_imp iwise_interrupt_imp iwise_clothes_imp ///
              iwise_plans_imp iwise_food_imp      iwise_hands_imp   ///
              iwise_body_imp  iwise_drink_imp     iwise_angry_imp   ///
              iwise_sleep_imp iwise_none_imp      iwise_shame_imp
foreach v of local impvars {
    capture confirm variable `v'
    if !_rc label values `v' iwiseL
}


*------------------------------------------------------------------------------*
* 1.5  Sanity-check IWISE scoring
*------------------------------------------------------------------------------*
* Confirm that the iwisescore in the working dataset matches the row total of
* iw1-iw12 on complete cases (i.e., none of our renames/recodes altered the
* underlying scoring).
egen byte _nmiss12        = rowmiss(iw1-iw12)
egen int  _chk_iwisescore = rowtotal(iw1-iw12) if _nmiss12 == 0

quietly count if !missing(iwisescore) & iwisescore != _chk_iwisescore
local _discrep = r(N)
if `_discrep' > 0 {
    di as err "WARNING: `_discrep' discrepancies between iwisescore and " ///
              "rowtotal(iw1-iw12). Investigate before proceeding."
}
else {
    di as txt "Sanity check passed: iwisescore == rowtotal(iw1-iw12) for all " ///
              "complete cases."
}
drop _nmiss12 _chk_iwisescore


*------------------------------------------------------------------------------*
* 1.6  Recode DK / Refused as missing on sociodemographic items
*------------------------------------------------------------------------------*
* Marital status (WP1223 -> marital): 6 = (DK), 7 = (Refused)
recode marital (6 7 = .), generate(marital_c)
label define maritalL ///
    1 "Single/Never married" ///
    2 "Married" ///
    3 "Separated" ///
    4 "Divorced" ///
    5 "Widowed" ///
    8 "Domestic partner", replace
label values marital_c maritalL
label variable marital_c "Marital status (DK/Refused -> missing)"

* Born in country (WP4657 -> bornincountry): 3 = (DK), 4 = (Refused)
recode bornincountry (3 4 = .), generate(bornincountry_c)
label define borninL ///
    1 "Born in this country" ///
    2 "Born in another country", replace
label values bornincountry_c borninL
label variable bornincountry_c "Born in country (DK/Refused -> missing)"

* Household income feel (WP2319 -> hh_income_feel): 1-4 substantive,
* 8 = DK, 9 = Refused. Per Young et al. 2021, dichotomize as
* "not having difficulty" (1-2) vs "having difficulty" (3-4).
recode hh_income_feel (8 9 = .), generate(hh_income_feel_c)
label define incFeelL ///
    1 "Living comfortably" ///
    2 "Getting by" ///
    3 "Finding it difficult" ///
    4 "Finding it very difficult", replace
label values hh_income_feel_c incFeelL
label variable hh_income_feel_c "Income feel (DK/Refused -> missing)"

gen byte difficulty_getting_by = .
replace  difficulty_getting_by = 0 if inlist(hh_income_feel_c, 1, 2)
replace  difficulty_getting_by = 1 if inlist(hh_income_feel_c, 3, 4)
label define diffByL 0 "Not having difficulty" 1 "Having difficulty", replace
label values difficulty_getting_by diffByL
label variable difficulty_getting_by ///
    "Difficulty getting by on current income (Young 2021 dichotomy)"

* Count variables: 98 = DK, 99 = Refused on Gallup. Create _c versions where
* applicable. (Note: the dataset already contains HHchildren and HHadults,
* which appear to be the cleaned equivalents. The _c versions here are kept
* for transparency and verification.)
foreach v in children_u15 hh_size_15plus {
    quietly summarize `v'
    if r(max) >= 98 {
        recode `v' (98 99 = .), generate(`v'_c)
        label variable `v'_c "`: variable label `v'' (DK/Refused -> missing)"
    }
}


*------------------------------------------------------------------------------*
* 1.7  Create 4-level IWISE water-insecurity categories
*------------------------------------------------------------------------------*
* Cutoffs (standard HWISE/IWISE literature):
*    0-2   No-to-marginal water insecurity
*    3-11  Low water insecurity
*   12-23  Moderate water insecurity
*   24-36  High water insecurity
*
* Note: the working dataset already contains a variable named WIcat4. We
* construct our own iwise_cat / iwise_cat_imp for transparency and compare
* against WIcat4 below.

* Complete-case categorization
gen byte iwise_cat = .
replace  iwise_cat = 1 if inrange(iwisescore, 0,  2)
replace  iwise_cat = 2 if inrange(iwisescore, 3, 11)
replace  iwise_cat = 3 if inrange(iwisescore,12, 23)
replace  iwise_cat = 4 if inrange(iwisescore,24, 36)

* Imputed categorization
gen byte iwise_cat_imp = .
replace  iwise_cat_imp = 1 if inrange(iwisescore_imp, 0,  2)
replace  iwise_cat_imp = 2 if inrange(iwisescore_imp, 3, 11)
replace  iwise_cat_imp = 3 if inrange(iwisescore_imp,12, 23)
replace  iwise_cat_imp = 4 if inrange(iwisescore_imp,24, 36)

label define iwiseCatL ///
    1 "No-to-marginal (0-2)" ///
    2 "Low (3-11)" ///
    3 "Moderate (12-23)" ///
    4 "High (24-36)", replace
label values iwise_cat     iwiseCatL
label values iwise_cat_imp iwiseCatL
label variable iwise_cat     "IWISE category, 4 levels (complete case)"
label variable iwise_cat_imp "IWISE category, 4 levels (imputed)"

* QC tabulations
tabulate iwise_cat,     missing
tabulate iwise_cat_imp, missing

* Compare against the pre-existing WIcat4 if present
capture confirm variable WIcat4
if !_rc {
    di as txt _newline "Cross-tab: new iwise_cat vs. pre-existing WIcat4 " ///
        "(should align if cutoffs match)"
    tabulate iwise_cat WIcat4, missing
}


*------------------------------------------------------------------------------*
* 1.8  Country and wave labels
*------------------------------------------------------------------------------*
* Country names follow World Bank conventions, taken from the working-dataset
* variable country_name_world_bank. The value label of the numeric `country'
* variable is rebuilt from these names so that every downstream
* `decode country' call and figure/workbook uses the same World Bank names.
capture confirm variable country_name_world_bank
if _rc {
    di as err "WARNING: country_name_world_bank not found; falling back to existing labels."
    capture confirm variable country_str
    if _rc decode country, generate(country_str)
}
else {
    capture drop country_str
    gen country_str = strtrim(country_name_world_bank)

    * --- Standardize names to the World Bank (WITS) country list ------------*
    * Reference: https://wits.worldbank.org/wits/wits/witshelp/content/codes/country_codes.htm
    * Rules: (a) repair the mojibake in Cote d'Ivoire (double-encoded UTF-8 in
    * the working dataset) and restore diacritics; (b) expand abbreviations
    * containing periods to the full word (Dem. -> Democratic, Rep. ->
    * Republic, etc.) while keeping the World Bank comma ordering; (c) one
    * deliberate exception: "West Bank and Gaza" is presented as "Palestine".
    replace country_str = "Côte d'Ivoire" ///
        if ustrregexm(ustrlower(country_str), "ivoire|ivory")
    replace country_str = "Democratic Republic of Congo" if country_str == "Congo, Dem. Rep."
    replace country_str = "Republic of Congo"             if country_str == "Congo, Rep."
    replace country_str = "Arab Republic of Egypt"        if country_str == "Egypt, Arab Rep."
    replace country_str = "The Gambia"                    if country_str == "Gambia, The"
    replace country_str = "Venezuela"                     if country_str == "Venezuela, RB"
    replace country_str = "Somalia"                       if country_str == "Somalia, Fed. Rep."
    replace country_str = "Palestine"                     if country_str == "West Bank and Gaza"
    * Future-proofing for comma/period forms not currently in the sample:
    replace country_str = "The Bahamas"                          if country_str == "Bahamas, The"
    replace country_str = "Islamic Republic of Iran"             if country_str == "Iran, Islamic Rep."
    replace country_str = "Republic of Yemen"                    if country_str == "Yemen, Rep."
    replace country_str = "Republic of Korea"                    if country_str == "Korea, Rep."
    replace country_str = "Democratic People's Republic of Korea" if strpos(country_str, "Korea, Dem.")
    replace country_str = "Federated States of Micronesia"       if country_str == "Micronesia, Fed. Sts."
    * (Names already matching the WITS list pass through unchanged, e.g.,
    * "Lao PDR", "Russian Federation", "Kyrgyz Republic", "Vietnam".)
    *
    * Alphabetical presentation uses a TRADITIONAL sort key, derived wherever
    * country-level output is sorted: leading articles and "Republic of"
    * prefixes are ignored (Republic of Congo sorts under C, Arab Republic of
    * Egypt under E, The Gambia under G), while "Democratic Republic of Congo"
    * keeps its D position. Pattern:
    *   gen country_sort = ustrregexrf(<name>, "$sortkey_strip", "")
    * Flag any remaining period-abbreviated names so they can be added above.
    quietly levelsof country_str if strpos(country_str, "."), local(_dotforms)
    if `"`_dotforms'"' != "" {
        di as err "NOTE: abbreviated country names remain; expand them in the " ///
                  "WITS-name cleanup above: `_dotforms'"
    }

    capture label drop countryWB
    quietly levelsof country, local(_cclist)
    foreach k of local _cclist {
        quietly levelsof country_str if country == `k', local(_wbnm) clean
        label define countryWB `k' "`_wbnm'", add
    }
    label values country countryWB
}
label variable country_str "Country (World Bank name)"

label define waveL ///
    2020 "2020 (original 31 LMICs)" ///
    2022 "2022" ///
    2025 "2025", replace
label values year_wave_wise waveL


*------------------------------------------------------------------------------*
* 1.8b  Combined 5-category region (used by the figures throughout) + check
*------------------------------------------------------------------------------*
* Five-region scheme. Europe / North America / Australia collapsed to one
* category (#5) given small per-region country counts. Created here once and
* saved to the analytic file so downstream sections do not need to redefine
* it (though each section also defensively re-creates it for stand-alone runs).
gen byte region_combined = .
replace region_combined = 1 if region == 1                       // Sub-Saharan Africa
replace region_combined = 2 if region == 2                       // MENA
replace region_combined = 3 if region == 3                       // Asia
replace region_combined = 4 if region == 4                       // Latin America
replace region_combined = 5 if inlist(region, 5, 6, 7)           // N. America + Europe + Australia
label define regComb ///
    1 "Sub-Saharan Africa" ///
    2 "Middle East and North Africa" ///
    3 "Asia" ///
    4 "Latin America" ///
    5 "Europe, North America, Australia", replace
label values region_combined regComb
label variable region_combined "World region (5 categories)"

* Verification - report respondents and countries with missing region_combined.
quietly count if missing(region_combined)
local n_miss = r(N)
if `n_miss' > 0 {
    di as err "WARNING: `n_miss' respondents have missing region_combined."
    di as err "Their raw region values fall outside the expected 1-7 range."
    quietly levelsof country if missing(region_combined), local(miss_ctys) clean
    di as err "Affected country codes: `miss_ctys'"
}

preserve
collapse (first) region_combined region country_str, by(country)
quietly count if missing(region_combined)
local n_ctry_miss = r(N)
di as txt _newline "Region assignment check (one row per country):"
if `n_ctry_miss' > 0 {
    di as err "WARNING: `n_ctry_miss' countries have no region_combined assignment."
    list country country_str region region_combined ///
        if missing(region_combined), abbrev(30) noobs
}
else {
    di as txt "  Verified: all `=_N' countries assigned to a region_combined."
}
di as txt "Country counts by region_combined:"
tabulate region_combined, missing
restore


*------------------------------------------------------------------------------*
* 1.8c  Aim 5 disparity comparison indicators (high-WI vs. low-WI group)
*------------------------------------------------------------------------------*
* Sections 9, 10, and 11 contrast the two extreme categories of each
* sociodemographic axis using 0/1 indicators. CODING CONVENTION:
*   0 = group expected to have LOWER water insecurity (advantaged ref)
*   1 = group expected to have HIGHER water insecurity (compared to ref)
* The "disparity" is therefore (mean WI | high) - (mean WI | low), and is
* positive when the disadvantaged group has more water insecurity, mirroring
* the Young et al. 2021 women-minus-men convention.
*
* Intermediate categories are left missing so each regression contrasts the
* extremes directly. If a survey wave codes one of these variables differently
* and your sample shrinks unexpectedly, revisit the value(s) below.

* Gender (WP1219: 1=Male, 2=Female)
gen byte gender_disp = .
replace gender_disp = 0 if gender == 1
replace gender_disp = 1 if gender == 2
label define dispGen 0 "Male" 1 "Female", replace
label values gender_disp dispGen
label variable gender_disp "Aim 5: 0=Male, 1=Female"

* Income (INCOME_5 -> income_quintile, 1=lowest .. 5=highest)
gen byte income_disp = .
replace income_disp = 0 if income_quintile == 5
replace income_disp = 1 if income_quintile == 1
label define dispInc 0 "Highest quintile (Q5)" 1 "Lowest quintile (Q1)", replace
label values income_disp dispInc
label variable income_disp "Aim 5: 0=Q5, 1=Q1 (per-capita income)"

* Education (Gallup WP3117 -> edu; Gallup codes 1=Elementary or less,
* 2=Secondary, 3=Tertiary; 4=DK, 5=Refused). The paper reports category 1 as
* "primary or less" (up to eight years of basic education), so that is the
* label used everywhere below. Restricted to adults aged 25 and older:
* younger respondents may not yet have completed schooling, so they (and
* respondents with missing age) are excluded from the education contrast.
gen byte edu_disp = .
replace edu_disp = 0 if edu == 3
replace edu_disp = 1 if edu == 1
replace edu_disp = . if age < 25 | missing(age)
label define dispEdu 0 "Tertiary" 1 "Primary or less", replace
label values edu_disp dispEdu
label variable edu_disp "Aim 5: 0=Tertiary, 1=Primary or less (ages 25+)"

* Urbanicity (urban_imp: 0 = rural, 1 = peri-urban/urban). The contrast keeps
* the convention 0 = advantaged reference (urban/peri-urban), 1 = disadvantaged
* comparison (rural), so positive disparities mean a higher rural burden.
capture confirm variable urban_imp
if _rc di as err "WARNING: urban_imp not found; urban_disp will be all missing."
gen byte urban_disp = .
capture replace urban_disp = 0 if urban_imp == 1
capture replace urban_disp = 1 if urban_imp == 0
label define dispUrb 0 "Urban/peri-urban" 1 "Rural", replace
label values urban_disp dispUrb
label variable urban_disp "Aim 5: 0=Urban/peri-urban, 1=Rural (from urban_imp)"

di as txt _newline "Disparity indicators (Aim 5) distributions:"
foreach v in gender_disp income_disp edu_disp urban_disp {
    di as txt _newline "  `v':"
    tabulate `v', missing
}


*------------------------------------------------------------------------------*
* 1.9  Survey design
*------------------------------------------------------------------------------*
* Per Young et al. 2021, pooled multi-country analyses use the normalized
* weight (each country contributes equally) with Gallup stratum.
svyset [pweight = wgt_norm], strata(stratum) singleunit(scaled)

* Alternative using raw Gallup weights (uncomment for sensitivity):
* svyset [pweight = weight], strata(stratum) singleunit(scaled)


*------------------------------------------------------------------------------*
* 1.10  Order, compress, save
*------------------------------------------------------------------------------*
order  wpid country country_str region region_combined                       ///
       year_wave_wise year_wave_gallup_recent                                 ///
       stratum weight wgt_norm                                                ///
       iw1-iw12                                                               ///
       iwise_worry iwise_interrupt iwise_clothes iwise_plans iwise_food       ///
       iwise_hands iwise_body iwise_drink iwise_angry iwise_sleep             ///
       iwise_none iwise_shame                                                 ///
       iwise_worry_imp iwise_interrupt_imp iwise_clothes_imp iwise_plans_imp  ///
       iwise_food_imp  iwise_hands_imp     iwise_body_imp    iwise_drink_imp  ///
       iwise_angry_imp iwise_sleep_imp     iwise_none_imp    iwise_shame_imp  ///
       iwisescore iwise12 iwisescore_imp iwise12_imp                          ///
       iwise4score iwise4                                                     ///
       iwise_cat iwise_cat_imp                                                ///
       waterdissatisfied                                                      ///
       gender gender_disp age agecat                                          ///
       marital marital_c                                                      ///
       bornincountry bornincountry_c                                          ///
       children_u15 hh_size_15plus                                            ///
       urbanicity urban_disp employment                                       ///
       hh_income_intl income_quintile income_disp                             ///
       edu edu_disp                                                           ///
       hh_income_feel hh_income_feel_c difficulty_getting_by

compress

notes: Cleaned by 00_master_iwise_validation.do (Section 1) on `c(current_date)' at `c(current_time)'.
notes: Survey design: svyset [pw=wgt_norm], strata(stratum), singleunit(scaled).
notes: Primary water-insecurity outcomes -- iwisescore / iwise_cat (complete ///
       case) and iwisescore_imp / iwise_cat_imp (imputed). 4-level cutoffs: ///
       0-2 no/marginal, 3-11 low, 12-23 moderate, 24-36 high.
notes: difficulty_getting_by derived from hh_income_feel (WP2319) per Young ///
       et al. 2021 (1-2 = not having difficulty, 3-4 = having difficulty).

save "$data/IWISE_022026_analytic_`today'.dta", replace

*------------------------------------------------------------------------------*
* 1.11 IWISE item missingness and imputation verification
*------------------------------------------------------------------------------*
* Distribution of the number of missing IWISE items per respondent (observed
* items), verification that single imputation was limited to respondents
* missing three or fewer of the 12 items, and export of the supplementary
* item-missingness workbook (counts and percentages of respondents missing
* 0, 1, 2, 3, or >=4 items, by country and overall).

capture drop __miss_n __miss_imp
egen byte __miss_n   = rowmiss($obs_items)
egen byte __miss_imp = rowmiss($imp_items)

di as result _newline "===== IWISE item missingness (observed items) ====="
tabulate __miss_n, missing

* Verification: imputed scores must exist only for respondents missing <=3 items.
quietly count if !missing(iwisescore_imp) & __miss_n >= 4
local n_viol = r(N)
quietly count if missing(iwisescore_imp) & __miss_n <= 3
local n_gap = r(N)
quietly count if inrange(__miss_n, 1, 3) & !missing(iwisescore_imp)
local n_imputed = r(N)
quietly count if __miss_n <= 3 & __miss_imp > 0
local n_itemgap = r(N)
di as txt _newline "Imputation verification:"
di as txt "  Imputed score despite >=4 missing items . . . `n_viol'  (must be 0)"
di as txt "  Missing <=3 items but no imputed score  . . . `n_gap'  (expected 0)"
di as txt "  Missing <=3 items but >=1 missing imputed item `n_itemgap'  (expected 0)"
di as txt "  Respondents with 1-3 missing items, imputed .  `n_imputed'"
assert `n_viol' == 0

* Supplementary workbook: by-country and overall counts and percentages.
preserve
    gen byte __miss_cat = cond(__miss_n >= 4, 4, __miss_n)
    gen long __one = 1
    collapse (sum) __one, by(country_str __miss_cat)
    reshape wide __one, i(country_str) j(__miss_cat)
    forvalues k = 0/4 {
        capture confirm variable __one`k'
        if _rc gen long __one`k' = 0
        replace __one`k' = 0 if missing(__one`k')
    }
    rename (__one0 __one1 __one2 __one3 __one4) ///
           (n_miss0 n_miss1 n_miss2 n_miss3 n_miss4plus)
    tempfile bycountry
    save `bycountry'
    collapse (sum) n_miss0 n_miss1 n_miss2 n_miss3 n_miss4plus
    gen country_str = "Overall"
    append using `bycountry'
    gen long n_total = n_miss0 + n_miss1 + n_miss2 + n_miss3 + n_miss4plus
    foreach k in 0 1 2 3 4plus {
        gen double pct_miss`k' = 100 * n_miss`k' / n_total
        format pct_miss`k' %9.2f
    }
    gen byte __ovr = (country_str == "Overall")
    capture drop country_sort
    gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
    sort __ovr country_sort
    drop __ovr country_sort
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
    export excel using "$out/SuppTable_IWISE_item_missingness_$today.xlsx", ///
        firstrow(varlabels) replace
    di as txt _newline "  Wrote $out/SuppTable_IWISE_item_missingness_$today.xlsx"
restore
drop __miss_n __miss_imp


log close clean_iwise

* End of Section 1



*==============================================================================*
* SECTION 2.  AIM 1 - CRONBACH'S ALPHA, BY COUNTRY                             *
*                                                                              *
*  Purpose     : Reliability via Cronbach's alpha, by country, for both the    *
*                12 observed IWISE items and the 12 imputed IWISE items.       *
*  Method      : Unweighted alpha within each country, complete cases          *
*                (Stata's `alpha` with `casewise` option). Standardized        *
*                alpha and the average inter-item correlation are reported     *
*                as supplementary indicators. Mirrors Young et al. 2021.       *
*  Output      : $out/Cronbach_alpha_<today>.xlsx                              *
*                  - README, Observed, Imputed tabs.                           *
*==============================================================================*

clear all
set more off
version 17

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/02_aim1_cronbach_`today'.smcl", replace name(cronbach)


*------------------------------------------------------------------------------*
* 2.1  Load analytic dataset
*------------------------------------------------------------------------------*
use "$data/IWISE_022026_analytic_`data_date'.dta", clear

local obs_items $obs_items
local imp_items $imp_items

* Per-respondent "non-missing on all 12 items" indicators. We use these to
* count the casewise sample size that alpha actually uses, because Stata's
* built-in `alpha` only returns r(N) when called with the `item` option.
tempvar nonmiss_obs nonmiss_imp
egen byte `nonmiss_obs' = rownonmiss(`obs_items')
egen byte `nonmiss_imp' = rownonmiss(`imp_items')


*------------------------------------------------------------------------------*
* 2.2  Pooled alphas across all countries (footer values for each sheet)
*------------------------------------------------------------------------------*
quietly count if `nonmiss_obs' == 12
local pool_obs_n  = r(N)
quietly alpha `obs_items', casewise
local pool_obs_a  = r(alpha)
local pool_obs_k  = r(k)
quietly alpha `obs_items', std casewise
local pool_obs_sa  = r(alpha)
local pool_obs_rho = r(rho)

quietly count if `nonmiss_imp' == 12
local pool_imp_n  = r(N)
quietly alpha `imp_items', casewise
local pool_imp_a  = r(alpha)
local pool_imp_k  = r(k)
quietly alpha `imp_items', std casewise
local pool_imp_sa  = r(alpha)
local pool_imp_rho = r(rho)

di as txt _newline ///
    "Pooled alpha (observed, casewise) = " %5.3f `pool_obs_a' ///
    "  on " %9.0fc `pool_obs_n' " obs"
di as txt ///
    "Pooled alpha (imputed,  casewise) = " %5.3f `pool_imp_a' ///
    "  on " %9.0fc `pool_imp_n' " obs"


*------------------------------------------------------------------------------*
* 2.3  By-country alphas - OBSERVED items
*------------------------------------------------------------------------------*
tempfile obs_results
tempname pf_obs
postfile `pf_obs' int country_code str30 country_name ///
                  int region_code   str30 region_name ///
                  str20 wave int n_complete int n_total                    ///
                  double alpha_unstd double alpha_std double avg_inter_corr ///
                  int n_items                                               ///
    using "`obs_results'", replace

quietly levelsof country, local(ctys)

foreach c of local ctys {
    local cname : label (country) `c'

    * Region (constant within country)
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'

    * Wave(s) the country was surveyed in (a country may appear in >1 wave)
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    * Total N in country
    quietly count if country == `c'
    local ntot = r(N)

    * Casewise sample size for the alpha calculation (Stata's alpha does not
    * save r(N) without the `item` option, so we count explicitly).
    quietly count if country == `c' & `nonmiss_obs' == 12
    local nc = r(N)

    * Alpha (unstandardized and standardized; casewise deletion)
    capture {
        quietly alpha `obs_items' if country == `c', casewise
        local a_raw = r(alpha)
        local k     = r(k)
        quietly alpha `obs_items' if country == `c', std casewise
        local a_std = r(alpha)
        local rho   = r(rho)
    }
    if _rc {
        di as err "WARNING: alpha (observed) failed for country `c' (`cname')"
        continue
    }

    post `pf_obs' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                  (`nc') (`ntot') (`a_raw') (`a_std') (`rho') (`k')
}
postclose `pf_obs'


*------------------------------------------------------------------------------*
* 2.4  By-country alphas - IMPUTED items
*------------------------------------------------------------------------------*
tempfile imp_results
tempname pf_imp
postfile `pf_imp' int country_code str30 country_name ///
                  int region_code   str30 region_name ///
                  str20 wave int n_complete int n_total                    ///
                  double alpha_unstd double alpha_std double avg_inter_corr ///
                  int n_items                                               ///
    using "`imp_results'", replace

foreach c of local ctys {
    local cname : label (country) `c'

    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'

    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c'
    local ntot = r(N)

    * Casewise sample size for the alpha calculation
    quietly count if country == `c' & `nonmiss_imp' == 12
    local nc = r(N)

    capture {
        quietly alpha `imp_items' if country == `c', casewise
        local a_raw = r(alpha)
        local k     = r(k)
        quietly alpha `imp_items' if country == `c', std casewise
        local a_std = r(alpha)
        local rho   = r(rho)
    }
    if _rc {
        di as err "WARNING: alpha (imputed) failed for country `c' (`cname')"
        continue
    }

    post `pf_imp' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                  (`nc') (`ntot') (`a_raw') (`a_std') (`rho') (`k')
}
postclose `pf_imp'


*------------------------------------------------------------------------------*
* 2.5  Export to Excel (Observed and Imputed tabs, with summary footers)
*------------------------------------------------------------------------------*
local xlsx "$out/Cronbach_alpha_`today'.xlsx"

* Remove any prior version of the workbook so the first write creates fresh.
capture rm "`xlsx'"

* Preserve master analytic data; both exports overwrite the dataset in memory.
preserve

*--- Observed tab -----------------------------------------------------------*
use "`obs_results'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort

* Distribution stats across countries
quietly summarize alpha_unstd, detail
local n_ctry = r(N)
local m_un   = r(mean)
local md_un  = r(p50)
local mn_un  = r(min)
local mx_un  = r(max)

quietly summarize alpha_std, detail
local m_st  = r(mean)
local md_st = r(p50)
local mn_st = r(min)
local mx_st = r(max)

quietly summarize avg_inter_corr
local m_rho = r(mean)

quietly count if alpha_unstd >= 0.70
local n70 = r(N)
quietly count if alpha_unstd >= 0.80
local n80 = r(N)
quietly count if alpha_unstd >= 0.90
local n90 = r(N)

* Append summary footer (blank separator + 9 rows + pooled)
local Norig = _N
set obs `=`Norig'+11'

replace country_name = ""                                 in `=`Norig'+1'
replace country_name = "--- SUMMARY ACROSS COUNTRIES ---" in `=`Norig'+2'

replace country_name    = "Mean"   in `=`Norig'+3'
replace alpha_unstd     = `m_un'   in `=`Norig'+3'
replace alpha_std       = `m_st'   in `=`Norig'+3'
replace avg_inter_corr  = `m_rho'  in `=`Norig'+3'

replace country_name    = "Median" in `=`Norig'+4'
replace alpha_unstd     = `md_un'  in `=`Norig'+4'
replace alpha_std       = `md_st'  in `=`Norig'+4'

replace country_name    = "Minimum" in `=`Norig'+5'
replace alpha_unstd     = `mn_un'   in `=`Norig'+5'
replace alpha_std       = `mn_st'   in `=`Norig'+5'

replace country_name    = "Maximum" in `=`Norig'+6'
replace alpha_unstd     = `mx_un'   in `=`Norig'+6'
replace alpha_std       = `mx_st'   in `=`Norig'+6'

replace country_name = "# countries with alpha >= 0.70" in `=`Norig'+7'
replace alpha_unstd  = `n70'  in `=`Norig'+7'

replace country_name = "# countries with alpha >= 0.80" in `=`Norig'+8'
replace alpha_unstd  = `n80'  in `=`Norig'+8'

replace country_name = "# countries with alpha >= 0.90" in `=`Norig'+9'
replace alpha_unstd  = `n90'  in `=`Norig'+9'

replace country_name = ""     in `=`Norig'+10'

replace country_name   = "Pooled (all countries, casewise)" in `=`Norig'+11'
replace n_complete     = `pool_obs_n'   in `=`Norig'+11'
replace alpha_unstd    = `pool_obs_a'   in `=`Norig'+11'
replace alpha_std      = `pool_obs_sa'  in `=`Norig'+11'
replace avg_inter_corr = `pool_obs_rho' in `=`Norig'+11'
replace n_items        = `pool_obs_k'   in `=`Norig'+11'

label var country_code     "Country code"
label var country_name     "Country"
label var region_code      "Region code"
label var region_name      "Region"
label var wave             "Wave(s)"
label var n_complete       "N with complete IWISE-12 data"
label var n_total          "N total in country"
label var alpha_unstd      "Cronbach's alpha (unstandardized)"
label var alpha_std        "Cronbach's alpha (standardized)"
label var avg_inter_corr   "Average inter-item correlation"
label var n_items          "Number of items"

export excel country_code country_name region_code region_name wave        ///
             n_complete n_total alpha_unstd alpha_std avg_inter_corr n_items ///
    using "`xlsx'", sheet("Observed") firstrow(varlabels) replace

*--- Imputed tab ------------------------------------------------------------*
use "`imp_results'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort

quietly summarize alpha_unstd, detail
local n_ctry = r(N)
local m_un   = r(mean)
local md_un  = r(p50)
local mn_un  = r(min)
local mx_un  = r(max)

quietly summarize alpha_std, detail
local m_st  = r(mean)
local md_st = r(p50)
local mn_st = r(min)
local mx_st = r(max)

quietly summarize avg_inter_corr
local m_rho = r(mean)

quietly count if alpha_unstd >= 0.70
local n70 = r(N)
quietly count if alpha_unstd >= 0.80
local n80 = r(N)
quietly count if alpha_unstd >= 0.90
local n90 = r(N)

local Norig = _N
set obs `=`Norig'+11'

replace country_name = ""                                 in `=`Norig'+1'
replace country_name = "--- SUMMARY ACROSS COUNTRIES ---" in `=`Norig'+2'

replace country_name    = "Mean"   in `=`Norig'+3'
replace alpha_unstd     = `m_un'   in `=`Norig'+3'
replace alpha_std       = `m_st'   in `=`Norig'+3'
replace avg_inter_corr  = `m_rho'  in `=`Norig'+3'

replace country_name    = "Median" in `=`Norig'+4'
replace alpha_unstd     = `md_un'  in `=`Norig'+4'
replace alpha_std       = `md_st'  in `=`Norig'+4'

replace country_name    = "Minimum" in `=`Norig'+5'
replace alpha_unstd     = `mn_un'   in `=`Norig'+5'
replace alpha_std       = `mn_st'   in `=`Norig'+5'

replace country_name    = "Maximum" in `=`Norig'+6'
replace alpha_unstd     = `mx_un'   in `=`Norig'+6'
replace alpha_std       = `mx_st'   in `=`Norig'+6'

replace country_name = "# countries with alpha >= 0.70" in `=`Norig'+7'
replace alpha_unstd  = `n70'  in `=`Norig'+7'

replace country_name = "# countries with alpha >= 0.80" in `=`Norig'+8'
replace alpha_unstd  = `n80'  in `=`Norig'+8'

replace country_name = "# countries with alpha >= 0.90" in `=`Norig'+9'
replace alpha_unstd  = `n90'  in `=`Norig'+9'

replace country_name = ""     in `=`Norig'+10'

replace country_name   = "Pooled (all countries, casewise)" in `=`Norig'+11'
replace n_complete     = `pool_imp_n'   in `=`Norig'+11'
replace alpha_unstd    = `pool_imp_a'   in `=`Norig'+11'
replace alpha_std      = `pool_imp_sa'  in `=`Norig'+11'
replace avg_inter_corr = `pool_imp_rho' in `=`Norig'+11'
replace n_items        = `pool_imp_k'   in `=`Norig'+11'

label var country_code     "Country code"
label var country_name     "Country"
label var region_code      "Region code"
label var region_name      "Region"
label var wave             "Wave(s)"
label var n_complete       "N with complete IWISE-12 data"
label var n_total          "N total in country"
label var alpha_unstd      "Cronbach's alpha (unstandardized)"
label var alpha_std        "Cronbach's alpha (standardized)"
label var avg_inter_corr   "Average inter-item correlation"
label var n_items          "Number of items"

export excel country_code country_name region_code region_name wave        ///
             n_complete n_total alpha_unstd alpha_std avg_inter_corr n_items ///
    using "`xlsx'", sheet("Imputed") firstrow(varlabels) sheetreplace

*--- README tab -------------------------------------------------------------*
clear
set obs 9
gen str200 note = ""
replace note = "Cronbach's alpha for the IWISE-12 by country"                                              in 1
replace note = "Source data : IWISE_022026_analytic_`data_date'.dta"                                       in 2
replace note = "Generated   : `c(current_date)' `c(current_time)'"                                         in 3
replace note = "Method      : Stata `c(stata_version)' alpha command, casewise deletion, unweighted"       in 4
replace note = "Observed tab: items iwise_worry .. iwise_shame"                                            in 5
replace note = "Imputed  tab: items iwise_worry_imp .. iwise_shame_imp (imputed when respondent missing <4)" in 6
replace note = "Each tab footer reports the mean/median/min/max of country-level alphas, counts above"     in 7
replace note = "0.70/0.80/0.90 thresholds, and the pooled alpha across all countries combined."           in 8
replace note = "Pooled alpha is computed on the stacked dataset (not the average of country-level alphas)." in 9

label var note "Notes"
export excel note using "`xlsx'", sheet("README") firstrow(varlabels) sheetreplace

restore

di as txt _newline ///
    "Cronbach's alpha workbook saved to:" _newline ///
    "    `xlsx'" _newline ///
    "Tabs: Observed, Imputed, README"

log close cronbach

* End of Section 2



*==============================================================================*
* SECTION 3.  AIM 2 - POOLED WITHIN-COUNTRY VALIDITY (POISSON PR)              *
*                                                                              *
*  Purpose     : Association between IWISE water insecurity (predictor) and    *
*                reporting dissatisfaction with local water quality (outcome). *
*  Method      : Modified Poisson regression (Poisson with robust/Taylor SEs)  *
*                with country fixed effects. exp(beta) is interpreted as the   *
*                prevalence ratio (PR). Survey-design Taylor linearization     *
*                replaces the Huber-White sandwich SE.                         *
*  Models      :                                                               *
*       1a. Continuous IWISE  (complete-case, iwisescore)     -> waterdissat   *
*       1b. Continuous IWISE  (imputed, iwisescore_imp)       -> waterdissat   *
*       2a. 4-level IWISE cat (complete-case, ref=No-to-marg) -> waterdissat   *
*       2b. 4-level IWISE cat (imputed,        ref=No-to-marg)-> waterdissat   *
*  Output      : $out/Aim2_PR_waterdissat_<today>.xlsx                         *
*                $out/Aim2_PR_pooled_observed_<today>.png/.pdf                 *
*                $out/Aim2_PR_pooled_imputed_<today>.png/.pdf                  *
*==============================================================================*

clear all
version 17
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/03_aim2_validity_waterdissat_`today'.smcl", replace name(validity)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 3.1  Sanity checks
*------------------------------------------------------------------------------*
di as txt _newline "Outcome distribution:"
tab waterdissatisfied, missing

di as txt _newline "Exposure summaries:"
codebook iwisescore iwisescore_imp iwise_cat iwise_cat_imp, compact

di as txt _newline "Confirm survey design:"
svyset


*------------------------------------------------------------------------------*
* 3.2  Fit the four Poisson models
*------------------------------------------------------------------------------*
* `irr` displays exp(beta) -> the PR. Country fixed effects (i.country) are
* included but suppressed in the coefficient display section (3.3).

* --- Model 1a: Continuous IWISE (complete-case score) ----------------------*
svy, subpop(if !missing(iwisescore, waterdissatisfied)): ///
    poisson waterdissatisfied iwisescore i.country, irr
estimates store m1_cont_obs

* --- Model 1b: Continuous IWISE (imputed score) ----------------------------*
svy, subpop(if !missing(iwisescore_imp, waterdissatisfied)): ///
    poisson waterdissatisfied iwisescore_imp i.country, irr
estimates store m1_cont_imp

* --- Model 2a: 4-level IWISE category (complete-case) ----------------------*
*     ib1.iwise_cat sets the No-to-marginal (0-2) group as reference
svy, subpop(if !missing(iwise_cat, waterdissatisfied)): ///
    poisson waterdissatisfied ib1.iwise_cat i.country, irr
estimates store m2_cat_obs

* --- Model 2b: 4-level IWISE category (imputed) ----------------------------*
svy, subpop(if !missing(iwise_cat_imp, waterdissatisfied)): ///
    poisson waterdissatisfied ib1.iwise_cat_imp i.country, irr
estimates store m2_cat_imp


*------------------------------------------------------------------------------*
* 3.3  Display IWISE coefficients cleanly
*------------------------------------------------------------------------------*
di _newline as result "================================================================="
di as result          "  Prevalence ratios for water dissatisfaction by IWISE"
di as result          "================================================================="

di _newline as txt    "--- 1a. Continuous IWISE (complete-case) ----------------------"
estimates restore m1_cont_obs
lincom iwisescore, eform

di _newline as txt    "--- 1b. Continuous IWISE (imputed) ----------------------------"
estimates restore m1_cont_imp
lincom iwisescore_imp, eform

di _newline as txt    "--- 2a. 4-level IWISE category (complete-case) ----------------"
di as txt             "    Reference: No-to-marginal (0-2)"
estimates restore m2_cat_obs
lincom 2.iwise_cat, eform     // Low (3-11)        vs No-to-marginal
lincom 3.iwise_cat, eform     // Moderate (12-23)  vs No-to-marginal
lincom 4.iwise_cat, eform     // High (24-36)      vs No-to-marginal

di _newline as txt    "--- 2b. 4-level IWISE category (imputed) ----------------------"
di as txt             "    Reference: No-to-marginal (0-2)"
estimates restore m2_cat_imp
lincom 2.iwise_cat_imp, eform
lincom 3.iwise_cat_imp, eform
lincom 4.iwise_cat_imp, eform


*------------------------------------------------------------------------------*
* 3.4  Build a tidy PR table and export to Excel
*------------------------------------------------------------------------------*
tempfile pr_results
tempname pf
postfile `pf' int row_idx                                             ///
              str30 panel str40 level str14 score_version             ///
              double pr double lcl double ucl double pval             ///
              long n_obs long n_events                                ///
    using "`pr_results'", replace

* --- Counts (subpop N and N events) for each model ------------------------ *
quietly count if !missing(iwisescore, waterdissatisfied)
local n_o_obs_cont = r(N)
quietly count if !missing(iwisescore, waterdissatisfied) & waterdissatisfied == 1
local n_e_obs_cont = r(N)

quietly count if !missing(iwisescore_imp, waterdissatisfied)
local n_o_imp_cont = r(N)
quietly count if !missing(iwisescore_imp, waterdissatisfied) & waterdissatisfied == 1
local n_e_imp_cont = r(N)

quietly count if !missing(iwise_cat, waterdissatisfied)
local n_o_obs_cat = r(N)
quietly count if !missing(iwise_cat, waterdissatisfied) & waterdissatisfied == 1
local n_e_obs_cat = r(N)

quietly count if !missing(iwise_cat_imp, waterdissatisfied)
local n_o_imp_cat = r(N)
quietly count if !missing(iwise_cat_imp, waterdissatisfied) & waterdissatisfied == 1
local n_e_imp_cat = r(N)


*--- 3.4a  Continuous PR rows ----------------------------------------------*
estimates restore m1_cont_obs
local b = _b[iwisescore]
local se = _se[iwisescore]
local pr = exp(`b')
local lcl = exp(`b' - invnormal(0.975)*`se')
local ucl = exp(`b' + invnormal(0.975)*`se')
local p   = 2 * normal(-abs(`b'/`se'))
post `pf' (1) ("Continuous (per 1-pt)") ("IWISE score") ("Complete-case") ///
    (`pr') (`lcl') (`ucl') (`p') (`n_o_obs_cont') (`n_e_obs_cont')

estimates restore m1_cont_imp
local b = _b[iwisescore_imp]
local se = _se[iwisescore_imp]
local pr = exp(`b')
local lcl = exp(`b' - invnormal(0.975)*`se')
local ucl = exp(`b' + invnormal(0.975)*`se')
local p   = 2 * normal(-abs(`b'/`se'))
post `pf' (2) ("Continuous (per 1-pt)") ("IWISE score") ("Imputed") ///
    (`pr') (`lcl') (`ucl') (`p') (`n_o_imp_cont') (`n_e_imp_cont')


*--- 3.4b  Categorical PR rows ---------------------------------------------*
* Reference rows (No-to-marginal): PR = 1 by definition
post `pf' (3) ("4-level IWISE category") ("No-to-marginal (0-2)") ("Complete-case") ///
    (1) (.) (.) (.) (`n_o_obs_cat') (`n_e_obs_cat')
post `pf' (4) ("4-level IWISE category") ("No-to-marginal (0-2)") ("Imputed") ///
    (1) (.) (.) (.) (`n_o_imp_cat') (`n_e_imp_cat')

* Non-reference categories
local levels    "2 3 4"
local lev_names `" "Low (3-11)" "Moderate (12-23)" "High (24-36)" "'

forvalues i = 1/3 {
    local lv : word `i' of `levels'
    local nm : word `i' of `lev_names'

    * Complete-case
    estimates restore m2_cat_obs
    local b   = _b[`lv'.iwise_cat]
    local se  = _se[`lv'.iwise_cat]
    local pr  = exp(`b')
    local lcl = exp(`b' - invnormal(0.975)*`se')
    local ucl = exp(`b' + invnormal(0.975)*`se')
    local p   = 2 * normal(-abs(`b'/`se'))
    local row = 4 + 2*`i' - 1
    post `pf' (`row') ("4-level IWISE category") ("`nm'") ("Complete-case") ///
        (`pr') (`lcl') (`ucl') (`p') (`n_o_obs_cat') (`n_e_obs_cat')

    * Imputed
    estimates restore m2_cat_imp
    local b   = _b[`lv'.iwise_cat_imp]
    local se  = _se[`lv'.iwise_cat_imp]
    local pr  = exp(`b')
    local lcl = exp(`b' - invnormal(0.975)*`se')
    local ucl = exp(`b' + invnormal(0.975)*`se')
    local p   = 2 * normal(-abs(`b'/`se'))
    local row = 4 + 2*`i'
    post `pf' (`row') ("4-level IWISE category") ("`nm'") ("Imputed") ///
        (`pr') (`lcl') (`ucl') (`p') (`n_o_imp_cat') (`n_e_imp_cat')
}

postclose `pf'


*------------------------------------------------------------------------------*
* 3.5  Export PR table to Excel
*------------------------------------------------------------------------------*
preserve

use "`pr_results'", clear
sort row_idx
list, abbrev(20) noobs sep(0)

label var row_idx        "Row order"
label var panel          "Model panel"
label var level          "Exposure level"
label var score_version  "IWISE version"
label var pr             "Prevalence ratio"
label var lcl            "95% lower CL"
label var ucl            "95% upper CL"
label var pval           "p-value"
label var n_obs          "N (subpopulation)"
label var n_events       "N (water dissatisfied)"

local xlsx "$out/Aim2_PR_waterdissat_`today'.xlsx"
capture rm "`xlsx'"

export excel panel level score_version n_obs n_events pr lcl ucl pval ///
    using "`xlsx'", sheet("PR_results") firstrow(varlabels) replace

restore


*------------------------------------------------------------------------------*
* 3.6  Coefficient plots (forest plot of PRs with 95% CI)
*------------------------------------------------------------------------------*
* Two figures, one per IWISE version:
*   Aim2_PR_pooled_observed_<today>.png   (complete-case models)
*   Aim2_PR_pooled_imputed_<today>.png    (imputed models)
*
* Each figure stacks two panels:
*   Top    - Continuous IWISE score (PR per 1-pt increase)
*   Bottom - 4-level IWISE category (No-to-marginal shown as reference at
*            PR = 1 with hollow square marker; Low / Moderate / High shown
*            with filled circles + 95% CI error bars)
* Dashed vertical reference line at PR = 1.

tempfile analytic_state
save "`analytic_state'", replace

foreach ver in obs imp {

    * Version-specific model names, coefficients, and labels
    if "`ver'" == "obs" {
        local m_cont       "m1_cont_obs"
        local m_cat        "m2_cat_obs"
        local cont_coef    "iwisescore"
        local cat_var      "iwise_cat"
        local verlabel     "complete-case"
        local fname_suffix "observed"
    }
    else {
        local m_cont       "m1_cont_imp"
        local m_cat        "m2_cat_imp"
        local cont_coef    "iwisescore_imp"
        local cat_var      "iwise_cat_imp"
        local verlabel     "imputed"
        local fname_suffix "imputed"
    }

    *--- Build a 5-row temp dataset of point estimates and 95% CIs -----------*
    clear
    set obs 5
    gen byte panel    = .          // 1 = continuous, 2 = categorical
    gen byte position = .          // y-axis position within panel
    gen str40 lbl     = ""
    gen double pr     = .
    gen double lcl    = .
    gen double ucl    = .

    * Row 1 - Continuous IWISE (panel 1)
    quietly estimates restore `m_cont'
    local b  = _b[`cont_coef']
    local se = _se[`cont_coef']
    replace panel    = 1 in 1
    replace position = 1 in 1
    replace lbl      = "Continuous (per 1-pt)" in 1
    replace pr       = exp(`b')                            in 1
    replace lcl      = exp(`b' - invnormal(0.975) * `se')  in 1
    replace ucl      = exp(`b' + invnormal(0.975) * `se')  in 1

    * Row 2 - Categorical reference (No-to-marginal): PR = 1 by definition
    replace panel    = 2 in 2
    replace position = 1 in 2
    replace lbl      = "No-to-marginal (0-2) [ref]" in 2
    replace pr       = 1 in 2

    * Rows 3-5 - Categorical Low / Moderate / High vs No-to-marginal
    quietly estimates restore `m_cat'
    local cat_labels `" "Low (3-11)" "Moderate (12-23)" "High (24-36)" "'
    forvalues k = 1/3 {
        local row = `k' + 2
        local pos = `k' + 1
        local lev = `k' + 1
        local lab : word `k' of `cat_labels'
        local b   = _b[`lev'.`cat_var']
        local se  = _se[`lev'.`cat_var']
        replace panel    = 2 in `row'
        replace position = `pos' in `row'
        replace lbl      = "`lab'" in `row'
        replace pr       = exp(`b')                            in `row'
        replace lcl      = exp(`b' - invnormal(0.975) * `se')  in `row'
        replace ucl      = exp(`b' + invnormal(0.975) * `se')  in `row'
    }

    save "$data/Aim2_PR_pooled_`fname_suffix'_`today'.dta", replace

    *--- Panel 1: Continuous IWISE -----------------------------------------*
    twoway                                                                 ///
        (rcap lcl ucl position if panel == 1,                              ///
            horizontal lcolor(black) lwidth(medthin))                      ///
        (scatter position pr if panel == 1,                                ///
            msymbol(O) mcolor(black) msize(medlarge))                      ///
        ,                                                                  ///
        yscale(reverse range(0.5 1.5))                                     ///
        ylabel(1 "Continuous (per 1-pt)",                                  ///
            angle(0) labsize(medsmall) nogrid noticks)                     ///
        ytitle("")                                                         ///
        xline(1, lcolor(gs10) lpattern(dash) lwidth(thin))                 ///
        xtitle("")                                                         ///
        subtitle("Continuous IWISE score",                                 ///
            size(medsmall) justification(left) margin(small))              ///
        legend(off)                                                        ///
        graphregion(color(white)) plotregion(color(white) margin(small))   ///
        name(p1_`ver', replace)

    *--- Panel 2: Categorical IWISE ---------------------------------------*
    twoway                                                                 ///
        (rcap lcl ucl position if panel == 2 & !missing(lcl),              ///
            horizontal lcolor(black) lwidth(medthin))                      ///
        (scatter position pr if panel == 2 & missing(lcl),                 ///
            msymbol(Sh) mcolor(black) msize(medlarge))                     ///
        (scatter position pr if panel == 2 & !missing(lcl),                ///
            msymbol(O) mcolor(black) msize(medlarge))                      ///
        ,                                                                  ///
        yscale(reverse range(0.5 4.5))                                     ///
        ylabel(1 "No-to-marginal (0-2) [ref]"                              ///
               2 "Low (3-11)"                                              ///
               3 "Moderate (12-23)"                                        ///
               4 "High (24-36)",                                           ///
            angle(0) labsize(medsmall) nogrid noticks)                     ///
        ytitle("")                                                         ///
        xline(1, lcolor(gs10) lpattern(dash) lwidth(thin))                 ///
        xtitle("Prevalence ratio (95% CI)", size(medsmall))                ///
        subtitle("4-level IWISE category (vs. No-to-marginal)",            ///
            size(medsmall) justification(left) margin(small))              ///
        legend(off)                                                        ///
        graphregion(color(white)) plotregion(color(white) margin(small))   ///
        name(p2_`ver', replace)

    *--- Combine the two panels into one figure ----------------------------*
    graph combine p1_`ver' p2_`ver',                                       ///
        cols(1)                                                            ///
        title("Prevalence ratio (95% CI) for water dissatisfaction"        ///
              " by IWISE - `verlabel'",                                    ///
            size(medium) justification(center))                            ///
        graphregion(color(white))                                          ///
        ysize(7) xsize(9)                                                  ///
        name(fig_`ver', replace)

    graph export "$out/Aim2_PR_pooled_`fname_suffix'_`today'.png",         ///
        width(2000) replace
    graph export "$out/Aim2_PR_pooled_`fname_suffix'_`today'.pdf",         ///
        replace
}

* Restore the analytic respondent-level dataset
use "`analytic_state'", clear

di as txt _newline "Coefficient plots saved:"
di as txt "    $out/Aim2_PR_pooled_observed_`today'.png  (.pdf)"
di as txt "    $out/Aim2_PR_pooled_imputed_`today'.png   (.pdf)"


*------------------------------------------------------------------------------*
* 3.7  Notes
*------------------------------------------------------------------------------*
* - The model coefficient table above includes 75 country fixed effects that
*   are not displayed in the PR summary; they absorb baseline differences in
*   water dissatisfaction across countries and are typically not interpreted.
* - For a more clinically interpretable contrast, use:
*       margins, dydx(iwisescore)               // marginal effect on probability
*       margins, at(iwisescore=(0 12 24 36))    // predicted P(dissat) at IWISE scores
*   The first is the absolute change in dissatisfaction probability per 1-pt;
*   the second mirrors the 2021 paper's marginal probability tables.

log close validity

* End of Section 3



*==============================================================================*
* SECTION 4.  AIM 2 - BY-COUNTRY VALIDITY (POISSON PR)                         *
*                                                                              *
*  Purpose     : Repeat the Section 3 PR analyses SEPARATELY WITHIN EACH of    *
*                the 76 countries. Each country yields its own PR for          *
*                continuous IWISE and for the three non-reference IWISE        *
*                categories (Low / Moderate / High vs No-to-marginal).         *
*  Method      : svy: poisson with subpop(country == c). No country fixed      *
*                effects (only one country per estimation).                    *
*  Notes       : Small countries may have empty categorical cells. Failures    *
*                are caught with `capture`; affected rows are posted as        *
*                missing with converged=0. Inspect the log for diagnostics.    *
*  Output      : $out/Aim2_PR_waterdissat_bycountry_<today>.xlsx               *
*                Tabs: Continuous_Obs, Continuous_Imp, Categorical_Obs,        *
*                      Categorical_Imp.                                        *
*==============================================================================*

clear all
version 17
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/04_aim2_validity_waterdissat_bycountry_`today'.smcl", replace ///
    name(bycountry)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

* Confirm svy design
svyset

* All country codes
quietly levelsof country, local(ctys)
local n_countries : word count `ctys'
di as txt "Looping over `n_countries' countries"

* Level labels for the categorical model (must match label values on iwise_cat)
local lev2_name "Low (3-11)"
local lev3_name "Moderate (12-23)"
local lev4_name "High (24-36)"


*------------------------------------------------------------------------------*
* 4.1  Continuous IWISE, complete-case (iwisescore)
*------------------------------------------------------------------------------*
tempfile fcont_obs
tempname pf_co
postfile `pf_co' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs long n_events                                      ///
                 double pr double lcl double ucl double pval                   ///
                 byte converged                                                ///
    using "`fcont_obs'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwisescore, waterdissatisfied)
    local n_o = r(N)
    quietly count if country == `c' & !missing(iwisescore, waterdissatisfied) & waterdissatisfied == 1
    local n_e = r(N)

    local converged = 1
    local pr  = .
    local lcl = .
    local ucl = .
    local p   = .

    capture {
        quietly svy, subpop(if country == `c' & !missing(iwisescore, waterdissatisfied)): ///
            poisson waterdissatisfied iwisescore, irr
    }
    if _rc == 0 {
        local b  = _b[iwisescore]
        local se = _se[iwisescore]
        if !missing(`b') & !missing(`se') & `se' > 0 {
            local pr  = exp(`b')
            local lcl = exp(`b' - invnormal(0.975)*`se')
            local ucl = exp(`b' + invnormal(0.975)*`se')
            local p   = 2 * normal(-abs(`b'/`se'))
        }
        else {
            local converged = 0
        }
    }
    else {
        local converged = 0
        di as err "  Country `c' (`cname'): continuous-observed model failed (rc=`_rc')"
    }

    post `pf_co' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                 (`n_o') (`n_e') (`pr') (`lcl') (`ucl') (`p') (`converged')

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (continuous-observed)"
}
postclose `pf_co'


*------------------------------------------------------------------------------*
* 4.2  Continuous IWISE, imputed (iwisescore_imp)
*------------------------------------------------------------------------------*
tempfile fcont_imp
tempname pf_ci
postfile `pf_ci' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs long n_events                                      ///
                 double pr double lcl double ucl double pval                   ///
                 byte converged                                                ///
    using "`fcont_imp'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwisescore_imp, waterdissatisfied)
    local n_o = r(N)
    quietly count if country == `c' & !missing(iwisescore_imp, waterdissatisfied) & waterdissatisfied == 1
    local n_e = r(N)

    local converged = 1
    local pr  = .
    local lcl = .
    local ucl = .
    local p   = .

    capture {
        quietly svy, subpop(if country == `c' & !missing(iwisescore_imp, waterdissatisfied)): ///
            poisson waterdissatisfied iwisescore_imp, irr
    }
    if _rc == 0 {
        local b  = _b[iwisescore_imp]
        local se = _se[iwisescore_imp]
        if !missing(`b') & !missing(`se') & `se' > 0 {
            local pr  = exp(`b')
            local lcl = exp(`b' - invnormal(0.975)*`se')
            local ucl = exp(`b' + invnormal(0.975)*`se')
            local p   = 2 * normal(-abs(`b'/`se'))
        }
        else {
            local converged = 0
        }
    }
    else {
        local converged = 0
        di as err "  Country `c' (`cname'): continuous-imputed model failed (rc=`_rc')"
    }

    post `pf_ci' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                 (`n_o') (`n_e') (`pr') (`lcl') (`ucl') (`p') (`converged')

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (continuous-imputed)"
}
postclose `pf_ci'


*------------------------------------------------------------------------------*
* 4.3  Categorical IWISE, complete-case (iwise_cat, ref=No-to-marginal)
*------------------------------------------------------------------------------*
tempfile fcat_obs
tempname pf_ko
postfile `pf_ko' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 byte level_code str20 level_name                              ///
                 long n_obs long n_events                                      ///
                 double pr double lcl double ucl double pval                   ///
                 byte converged                                                ///
    using "`fcat_obs'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwise_cat, waterdissatisfied)
    local n_o = r(N)
    quietly count if country == `c' & !missing(iwise_cat, waterdissatisfied) & waterdissatisfied == 1
    local n_e = r(N)

    local model_ok = 1
    capture {
        quietly svy, subpop(if country == `c' & !missing(iwise_cat, waterdissatisfied)): ///
            poisson waterdissatisfied ib1.iwise_cat, irr
    }
    if _rc != 0 {
        local model_ok = 0
        di as err "  Country `c' (`cname'): categorical-observed model failed (rc=`_rc')"
    }

    foreach lev in 2 3 4 {
        local pr  = .
        local lcl = .
        local ucl = .
        local p   = .
        local lev_ok = `model_ok'

        if `model_ok' == 1 {
            capture local b  = _b[`lev'.iwise_cat]
            if _rc != 0 {
                local lev_ok = 0
            }
            else {
                capture local se = _se[`lev'.iwise_cat]
                if _rc != 0 | missing(`b') | missing(`se') | `se' <= 0 {
                    local lev_ok = 0
                }
                else {
                    local pr  = exp(`b')
                    local lcl = exp(`b' - invnormal(0.975)*`se')
                    local ucl = exp(`b' + invnormal(0.975)*`se')
                    local p   = 2 * normal(-abs(`b'/`se'))
                }
            }
        }

        local lname "`lev`lev'_name'"
        post `pf_ko' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                     (`lev') ("`lname'") (`n_o') (`n_e') ///
                     (`pr') (`lcl') (`ucl') (`p') (`lev_ok')
    }

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (categorical-observed)"
}
postclose `pf_ko'


*------------------------------------------------------------------------------*
* 4.4  Categorical IWISE, imputed (iwise_cat_imp, ref=No-to-marginal)
*------------------------------------------------------------------------------*
tempfile fcat_imp
tempname pf_ki
postfile `pf_ki' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 byte level_code str20 level_name                              ///
                 long n_obs long n_events                                      ///
                 double pr double lcl double ucl double pval                   ///
                 byte converged                                                ///
    using "`fcat_imp'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwise_cat_imp, waterdissatisfied)
    local n_o = r(N)
    quietly count if country == `c' & !missing(iwise_cat_imp, waterdissatisfied) & waterdissatisfied == 1
    local n_e = r(N)

    local model_ok = 1
    capture {
        quietly svy, subpop(if country == `c' & !missing(iwise_cat_imp, waterdissatisfied)): ///
            poisson waterdissatisfied ib1.iwise_cat_imp, irr
    }
    if _rc != 0 {
        local model_ok = 0
        di as err "  Country `c' (`cname'): categorical-imputed model failed (rc=`_rc')"
    }

    foreach lev in 2 3 4 {
        local pr  = .
        local lcl = .
        local ucl = .
        local p   = .
        local lev_ok = `model_ok'

        if `model_ok' == 1 {
            capture local b  = _b[`lev'.iwise_cat_imp]
            if _rc != 0 {
                local lev_ok = 0
            }
            else {
                capture local se = _se[`lev'.iwise_cat_imp]
                if _rc != 0 | missing(`b') | missing(`se') | `se' <= 0 {
                    local lev_ok = 0
                }
                else {
                    local pr  = exp(`b')
                    local lcl = exp(`b' - invnormal(0.975)*`se')
                    local ucl = exp(`b' + invnormal(0.975)*`se')
                    local p   = 2 * normal(-abs(`b'/`se'))
                }
            }
        }

        local lname "`lev`lev'_name'"
        post `pf_ki' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                     (`lev') ("`lname'") (`n_o') (`n_e') ///
                     (`pr') (`lcl') (`ucl') (`p') (`lev_ok')
    }

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (categorical-imputed)"
}
postclose `pf_ki'


*------------------------------------------------------------------------------*
* 4.5  Quick summary of country-level results
*------------------------------------------------------------------------------*
di _newline as result "================================================================="
di as result          "  Per-country PR analyses: convergence summary"
di as result          "================================================================="

foreach pair in "Continuous-Observed fcont_obs" ///
                "Continuous-Imputed  fcont_imp" ///
                "Categorical-Obs     fcat_obs"  ///
                "Categorical-Imp     fcat_imp" {
    tokenize "`pair'"
    local label "`1'"
    local tf  "``2''"
    preserve
    use "`tf'", clear
    quietly count
    local total = r(N)
    quietly count if converged == 1 & !missing(pr)
    local good = r(N)
    di as txt "  `label': `good'/`total' rows successfully estimated"
    restore
}


*------------------------------------------------------------------------------*
* 4.6  Export to Excel
*------------------------------------------------------------------------------*
local xlsx "$out/Aim2_PR_waterdissat_bycountry_`today'.xlsx"
capture rm "`xlsx'"

* --- Tab: Continuous_Obs --------------------------------------------------- *
preserve
use "`fcont_obs'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed"
label var n_events     "N water-dissatisfied"
label var pr           "PR (per 1-pt IWISE)"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var pval         "p-value"
label var converged    "Converged (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs n_events pr lcl ucl pval converged                          ///
    using "`xlsx'", sheet("Continuous_Obs") firstrow(varlabels) replace
restore

* --- Tab: Continuous_Imp --------------------------------------------------- *
preserve
use "`fcont_imp'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed"
label var n_events     "N water-dissatisfied"
label var pr           "PR (per 1-pt IWISE)"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var pval         "p-value"
label var converged    "Converged (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs n_events pr lcl ucl pval converged                          ///
    using "`xlsx'", sheet("Continuous_Imp") firstrow(varlabels) sheetreplace
restore

* --- Tab: Categorical_Obs -------------------------------------------------- *
preserve
use "`fcat_obs'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort level_code
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var level_code   "Level code"
label var level_name   "IWISE category"
label var n_obs        "N analyzed"
label var n_events     "N water-dissatisfied"
label var pr           "PR vs No-to-marginal"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var pval         "p-value"
label var converged    "Converged (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             level_code level_name n_obs n_events pr lcl ucl pval converged    ///
    using "`xlsx'", sheet("Categorical_Obs") firstrow(varlabels) sheetreplace
restore

* --- Tab: Categorical_Imp -------------------------------------------------- *
preserve
use "`fcat_imp'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort level_code
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var level_code   "Level code"
label var level_name   "IWISE category"
label var n_obs        "N analyzed"
label var n_events     "N water-dissatisfied"
label var pr           "PR vs No-to-marginal"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var pval         "p-value"
label var converged    "Converged (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             level_code level_name n_obs n_events pr lcl ucl pval converged    ///
    using "`xlsx'", sheet("Categorical_Imp") firstrow(varlabels) sheetreplace
restore

di as txt _newline "Per-country PR workbook saved to:" _newline "    `xlsx'"

log close bycountry

* End of Section 4



*==============================================================================*
* SECTION 5.  AIM 4 - BY-COUNTRY PREVALENCE (MEAN AND CATEGORIES)              *
*                                                                              *
*  Purpose     : Country-level prevalence estimates of water insecurity:       *
*                  (a) Mean IWISE score (0-36) with 95% CI                     *
*                  (b) % in each 4-level IWISE category with 95% CI            *
*                Each estimated on complete-case and imputed scores.           *
*  Method      : svy: mean / svy: proportion with subpop(). Logit-transformed  *
*                CIs from r(table) for proportions; Taylor-linearization SEs.  *
*  Output      : $out/Aim4_prevalence_bycountry_<today>.xlsx                   *
*                Tabs: Mean_Obs, Mean_Imp, Cat_Obs, Cat_Imp.                   *
*==============================================================================*

clear all
version 17
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/05_aim4_prevalence_bycountry_`today'.smcl", replace name(prev)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

* Confirm survey design
svyset

quietly levelsof country, local(ctys)
local n_countries : word count `ctys'
di as txt "Looping over `n_countries' countries"

* IWISE-category level labels (must match the iwiseCatL value label)
local lev1_name "No-to-marginal (0-2)"
local lev2_name "Low (3-11)"
local lev3_name "Moderate (12-23)"
local lev4_name "High (24-36)"


*------------------------------------------------------------------------------*
* 5.1  Mean IWISE score (complete-case), by country
*------------------------------------------------------------------------------*
tempfile fmean_obs
tempname pf_mo
postfile `pf_mo' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs                                                    ///
                 double mean se lcl ucl                                        ///
                 byte estimated                                                ///
    using "`fmean_obs'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwisescore)
    local n = r(N)

    local m   = .
    local se  = .
    local lcl = .
    local ucl = .
    local est = 0

    if `n' > 0 {
        capture {
            quietly svy, subpop(if country == `c' & !missing(iwisescore)): ///
                mean iwisescore
        }
        if _rc == 0 {
            matrix M = r(table)
            local m   = M[1, 1]
            local se  = M[2, 1]
            local lcl = M[5, 1]
            local ucl = M[6, 1]
            local est = 1
        }
        else {
            di as err "  Country `c' (`cname'): mean-observed failed (rc=`_rc')"
        }
    }

    post `pf_mo' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                 (`n') (`m') (`se') (`lcl') (`ucl') (`est')

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (mean iwisescore)"
}
postclose `pf_mo'


*------------------------------------------------------------------------------*
* 5.2  Mean IWISE score (imputed), by country
*------------------------------------------------------------------------------*
tempfile fmean_imp
tempname pf_mi
postfile `pf_mi' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs                                                    ///
                 double mean se lcl ucl                                        ///
                 byte estimated                                                ///
    using "`fmean_imp'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwisescore_imp)
    local n = r(N)

    local m   = .
    local se  = .
    local lcl = .
    local ucl = .
    local est = 0

    if `n' > 0 {
        capture {
            quietly svy, subpop(if country == `c' & !missing(iwisescore_imp)): ///
                mean iwisescore_imp
        }
        if _rc == 0 {
            matrix M = r(table)
            local m   = M[1, 1]
            local se  = M[2, 1]
            local lcl = M[5, 1]
            local ucl = M[6, 1]
            local est = 1
        }
        else {
            di as err "  Country `c' (`cname'): mean-imputed failed (rc=`_rc')"
        }
    }

    post `pf_mi' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                 (`n') (`m') (`se') (`lcl') (`ucl') (`est')

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (mean iwisescore_imp)"
}
postclose `pf_mi'


*------------------------------------------------------------------------------*
* 5.3  Proportion in each IWISE category (complete-case), by country
*------------------------------------------------------------------------------*
tempfile fcat_obs
tempname pf_co
postfile `pf_co' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs byte level_code str25 level_name long n_in_level   ///
                 double pct lcl ucl                                            ///
                 byte estimated                                                ///
    using "`fcat_obs'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwise_cat)
    local n = r(N)

    local model_ok = 0
    if `n' > 0 {
        capture {
            quietly svy, subpop(if country == `c' & !missing(iwise_cat)): ///
                proportion iwise_cat
        }
        if _rc == 0 {
            matrix M = r(table)
            local model_ok = 1
        }
        else {
            di as err "  Country `c' (`cname'): proportion-observed failed (rc=`_rc')"
        }
    }

    * Build map from level to column index. Stata's factor-variable naming
    * uses "1bn.iwise_cat" for the lowest (base) level and plain
    * "N.iwise_cat" for the others; older Stata may use "_prop_N".
    if `model_ok' {
        local cn : colfullnames M
        forvalues lev = 1/4 {
            local col_`lev' = 0
        }
        local idx = 0
        foreach colname of local cn {
            local ++idx
            forvalues lev = 1/4 {
                if inlist("`colname'",                                  ///
                          "`lev'.iwise_cat",  "`lev'b.iwise_cat",      ///
                          "`lev'bn.iwise_cat","`lev'o.iwise_cat",      ///
                          "_prop_`lev'") {
                    local col_`lev' = `idx'
                }
            }
        }
        * Diagnostic on first country only - confirms column names found
        if `i' == 1 {
            di as txt "  [diag] proportion iwise_cat column names: `cn'"
            di as txt "  [diag] mapped: 1->`col_1' 2->`col_2' 3->`col_3' 4->`col_4'"
        }
    }

    forvalues lev = 1/4 {
        local lname "`lev`lev'_name'"
        quietly count if country == `c' & iwise_cat == `lev'
        local nlev = r(N)

        local pct = .
        local lcl = .
        local ucl = .
        local est = 0

        if `model_ok' {
            if `col_`lev'' > 0 {
                local pct = M[1, `col_`lev'']
                local lcl = M[5, `col_`lev'']
                local ucl = M[6, `col_`lev'']
                local est = 1
            }
        }

        post `pf_co' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                     (`n') (`lev') ("`lname'") (`nlev') ///
                     (`pct') (`lcl') (`ucl') (`est')
    }

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (proportion iwise_cat)"
}
postclose `pf_co'


*------------------------------------------------------------------------------*
* 5.4  Proportion in each IWISE category (imputed), by country
*------------------------------------------------------------------------------*
tempfile fcat_imp
tempname pf_ci
postfile `pf_ci' int country_code str30 country_name int region_code           ///
                 str30 region_name str20 wave                                  ///
                 long n_obs byte level_code str25 level_name long n_in_level   ///
                 double pct lcl ucl                                            ///
                 byte estimated                                                ///
    using "`fcat_imp'", replace

local i = 0
foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    quietly summarize region if country == `c', meanonly
    local rcode = r(mean)
    local rname : label (region) `rcode'
    quietly levelsof year_wave_wise if country == `c', local(waves) clean
    local wave_str : subinstr local waves " " ", ", all

    quietly count if country == `c' & !missing(iwise_cat_imp)
    local n = r(N)

    local model_ok = 0
    if `n' > 0 {
        capture {
            quietly svy, subpop(if country == `c' & !missing(iwise_cat_imp)): ///
                proportion iwise_cat_imp
        }
        if _rc == 0 {
            matrix M = r(table)
            local model_ok = 1
        }
        else {
            di as err "  Country `c' (`cname'): proportion-imputed failed (rc=`_rc')"
        }
    }

    if `model_ok' {
        local cn : colfullnames M
        forvalues lev = 1/4 {
            local col_`lev' = 0
        }
        local idx = 0
        foreach colname of local cn {
            local ++idx
            forvalues lev = 1/4 {
                if inlist("`colname'",                                          ///
                          "`lev'.iwise_cat_imp",  "`lev'b.iwise_cat_imp",      ///
                          "`lev'bn.iwise_cat_imp","`lev'o.iwise_cat_imp",      ///
                          "_prop_`lev'") {
                    local col_`lev' = `idx'
                }
            }
        }
        if `i' == 1 {
            di as txt "  [diag] proportion iwise_cat_imp column names: `cn'"
            di as txt "  [diag] mapped: 1->`col_1' 2->`col_2' 3->`col_3' 4->`col_4'"
        }
    }

    forvalues lev = 1/4 {
        local lname "`lev`lev'_name'"
        quietly count if country == `c' & iwise_cat_imp == `lev'
        local nlev = r(N)

        local pct = .
        local lcl = .
        local ucl = .
        local est = 0

        if `model_ok' {
            if `col_`lev'' > 0 {
                local pct = M[1, `col_`lev'']
                local lcl = M[5, `col_`lev'']
                local ucl = M[6, `col_`lev'']
                local est = 1
            }
        }

        post `pf_ci' (`c') ("`cname'") (`rcode') ("`rname'") ("`wave_str'") ///
                     (`n') (`lev') ("`lname'") (`nlev') ///
                     (`pct') (`lcl') (`ucl') (`est')
    }

    if mod(`i', 10) == 0 di as txt "  ... `i'/`n_countries' (proportion iwise_cat_imp)"
}
postclose `pf_ci'


*------------------------------------------------------------------------------*
* 5.5  Convergence summary
*------------------------------------------------------------------------------*
di _newline as result "================================================================="
di as result          "  Per-country prevalence: estimation summary"
di as result          "================================================================="

foreach pair in "Mean-Observed     fmean_obs" ///
                "Mean-Imputed      fmean_imp" ///
                "Categorical-Obs   fcat_obs"  ///
                "Categorical-Imp   fcat_imp" {
    tokenize "`pair'"
    local label "`1'"
    local tf  "``2''"
    preserve
    use "`tf'", clear
    quietly count
    local total = r(N)
    quietly count if estimated == 1
    local good = r(N)
    di as txt "  `label': `good'/`total' rows successfully estimated"
    restore
}


*------------------------------------------------------------------------------*
* 5.6  Export to Excel
*------------------------------------------------------------------------------*
local xlsx "$out/Aim4_prevalence_bycountry_`today'.xlsx"
capture rm "`xlsx'"

* --- Tab: Mean_Obs ---------------------------------------------------------*
preserve
use "`fmean_obs'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed"
label var mean         "Mean IWISE score (0-36)"
label var se           "SE"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var estimated    "Estimated (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs mean se lcl ucl estimated                                   ///
    using "`xlsx'", sheet("Mean_Obs") firstrow(varlabels) replace
restore

* --- Tab: Mean_Imp ---------------------------------------------------------*
preserve
use "`fmean_imp'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed"
label var mean         "Mean IWISE score (0-36, imputed)"
label var se           "SE"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var estimated    "Estimated (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs mean se lcl ucl estimated                                   ///
    using "`xlsx'", sheet("Mean_Imp") firstrow(varlabels) sheetreplace
restore

* --- Tab: Cat_Obs ----------------------------------------------------------*
preserve
use "`fcat_obs'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort level_code
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed (country)"
label var level_code   "Level code"
label var level_name   "IWISE category"
label var n_in_level   "N in category"
label var pct          "Proportion"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var estimated    "Estimated (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs level_code level_name n_in_level pct lcl ucl estimated      ///
    using "`xlsx'", sheet("Cat_Obs") firstrow(varlabels) sheetreplace
restore

* --- Tab: Cat_Imp ----------------------------------------------------------*
preserve
use "`fcat_imp'", clear
capture drop country_sort
gen country_sort = ustrregexrf(country_name, "$sortkey_strip", "")
sort country_sort level_code
label var country_code "Country code"
label var country_name "Country"
label var region_code  "Region code"
label var region_name  "Region"
label var wave         "Wave(s)"
label var n_obs        "N analyzed (country)"
label var level_code   "Level code"
label var level_name   "IWISE category"
label var n_in_level   "N in category"
label var pct          "Proportion (imputed)"
label var lcl          "95% LCL"
label var ucl          "95% UCL"
label var estimated    "Estimated (1=yes)"
export excel country_code country_name region_code region_name wave            ///
             n_obs level_code level_name n_in_level pct lcl ucl estimated      ///
    using "`xlsx'", sheet("Cat_Imp") firstrow(varlabels) sheetreplace
restore

di as txt _newline "Per-country prevalence workbook saved to:" _newline "    `xlsx'"

log close prev

* End of Section 5



*==============================================================================*
* SECTION 6.  AIM 4 - ITEM AFFIRMATION FIGURE (OBSERVED ITEMS)                 *
*                                                                              *
*  Purpose     : Figure showing % affirming each of the 12 IWISE items,        *
*                one line per country, colored by world region. Mirrors        *
*                Figure 2 of Young et al. (2021) but uses % affirming          *
*                (response > 0) instead of mean response.                      *
*  Regions     : Europe + North America + Australia combined into one 5th      *
*                category given small country counts.                          *
*  Method      : Country-level weighted mean of 0/1 indicator using            *
*                normalized Gallup weights (wgt_norm).                         *
*  Output      : $out/Figure_item_affirm_<today>.png/.pdf                      *
*                $data/item_affirm_plotdata_<today>.dta/.csv                   *
*==============================================================================*

clear all
version 17
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/06_aim4_item_affirm_figure_`today'.smcl", replace name(itemfig)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

local items "$iwise_suffixes"


*------------------------------------------------------------------------------*
* 6.1  Build 5-category combined region
*------------------------------------------------------------------------------*
* Defensive: region_combined is created in Section 1.8b and saved in the
* analytic file; drop and rebuild so this section also runs on older files.
capture drop region_combined
gen byte region_combined = .
replace region_combined = 1 if region == 1                       // Sub-Saharan Africa
replace region_combined = 2 if region == 2                       // MENA
replace region_combined = 3 if region == 3                       // Asia
replace region_combined = 4 if region == 4                       // Latin America
replace region_combined = 5 if inlist(region, 5, 6, 7)           // N. America + Europe + Australia
label define regComb ///
    1 "Sub-Saharan Africa" ///
    2 "Middle East and North Africa" ///
    3 "Asia" ///
    4 "Latin America" ///
    5 "Europe, North America, Australia", replace
label values region_combined regComb
label variable region_combined "World region (5 categories)"

tab region_combined, missing


*------------------------------------------------------------------------------*
* 6.2  Build affirmation indicators (1 if response > 0, i.e., not "Never")
*------------------------------------------------------------------------------*
foreach it of local items {
    capture drop aff_`it'
    gen byte aff_`it' = (iwise_`it' > 0) if !missing(iwise_`it')
    label variable aff_`it' "Affirmed (any frequency) for `it'"
}


*------------------------------------------------------------------------------*
* 6.3  Collapse to country level using normalized weights
*------------------------------------------------------------------------------*
* Save the respondent-level analytic data to a tempfile so we can transform
* the dataset freely below without using `preserve` (which would conflict
* with inner preserve/restore blocks in the item-ordering and label sections).
tempfile analytic_data
save "`analytic_data'", replace

* Each country's weighted % affirming for each of the 12 items
collapse (mean) aff_worry aff_interrupt aff_clothes aff_plans aff_food         ///
                aff_hands aff_body  aff_drink aff_angry aff_sleep aff_none aff_shame ///
         (first) region_combined                                               ///
    [pweight=wgt_norm], by(country)

decode country, gen(country_str)


*------------------------------------------------------------------------------*
* 6.4  Reshape long: one row per (country, item)
*------------------------------------------------------------------------------*
reshape long aff_, i(country) j(item) string
rename aff_ pct
replace pct = pct * 100

* Display labels for each item
gen str20 item_disp = ""
replace item_disp = "Worry"        if item == "worry"
replace item_disp = "Interruption" if item == "interrupt"
replace item_disp = "Clothes"      if item == "clothes"
replace item_disp = "Plans"        if item == "plans"
replace item_disp = "Food"         if item == "food"
replace item_disp = "Hands"        if item == "hands"
replace item_disp = "Body"         if item == "body"
replace item_disp = "Drink"        if item == "drink"
replace item_disp = "Anger"        if item == "angry"
replace item_disp = "Sleep"        if item == "sleep"
replace item_disp = "No water"     if item == "none"
replace item_disp = "Shame"        if item == "shame"


*------------------------------------------------------------------------------*
* 6.5  Combined country means per item, and FIXED survey-order item axis
*------------------------------------------------------------------------------*
* Combined country mean = mean across countries (each country contributes
* equally because wgt_norm sums to 1 within country)
bysort item: egen combined_mean = mean(pct)

* x-axis ordering follows the IWISE survey order (iw1 .. iw12), NOT the
* dynamic descending-mean ordering.
gen byte item_order = .
replace item_order = 1  if item == "worry"
replace item_order = 2  if item == "interrupt"
replace item_order = 3  if item == "clothes"
replace item_order = 4  if item == "plans"
replace item_order = 5  if item == "food"
replace item_order = 6  if item == "hands"
replace item_order = 7  if item == "body"
replace item_order = 8  if item == "drink"
replace item_order = 9  if item == "angry"
replace item_order = 10 if item == "sleep"
replace item_order = 11 if item == "none"
replace item_order = 12 if item == "shame"
label variable item_order "IWISE item (survey order)"

* Value label - hardcoded so it cannot be lost to preserve/restore
capture label drop itemL
label define itemL                       ///
    1  "Worry"                           ///
    2  "Interruption"                    ///
    3  "Clothes"                         ///
    4  "Plans"                           ///
    5  "Food"                            ///
    6  "Hands"                           ///
    7  "Body"                            ///
    8  "Drink"                           ///
    9  "Anger"                           ///
    10 "Sleep"                           ///
    11 "No water"                        ///
    12 "Shame", replace
label values item_order itemL

* Sanity prints (visible in log)
di as txt _newline "Item-order value label:"
label list itemL
di as txt _newline "Cross-check: item -> item_order mapping:"
tabulate item item_order, missing

* Quick QC: show item ordering and combined means
preserve
bysort item_order: keep if _n == 1
sort item_order
di _newline as result "Item order by combined country mean (descending):"
list item_order item_disp combined_mean, sep(0) abbrev(20) noobs
restore


*------------------------------------------------------------------------------*
* 6.6  Prepare plot variables
*------------------------------------------------------------------------------*
* Per-region y-variables: pct value if in that region, missing otherwise.
* This is the trick that lets `connect(L)` plus sort-by-(country, item_order)
* draw one line per country, colored by region.
forvalues r = 1/5 {
    gen pct_r`r' = pct if region_combined == `r'
    label variable pct_r`r' "% affirming (region == `r')"
}

* For the combined-mean line, anchor to one country's set of 12 rows so the
* line is plotted exactly once (not once per country).
quietly summarize country, meanonly
local first_country = r(min)
gen combined_plot = combined_mean if country == `first_country'

* Sort for connect(L) to break the line between countries
sort country item_order

* Persist the plotting data
save  "$data/item_affirm_plotdata_`today'.dta", replace
export delimited "$data/item_affirm_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 6.7  The figure
*------------------------------------------------------------------------------*
* connect(L) connects only points whose x is greater than the predecessor's;
* x decreases between countries (item_order goes 12 -> 1), so the line
* breaks there. Missing pct_rN values for countries outside that region also
* break the line, so each region's plot draws only that region's countries.
twoway ///
    (connected pct_r1 item_order, connect(L) lcolor(orange%60)       lwidth(thin) ///
        mcolor(orange%60)       msymbol(O)  msize(vsmall))                        ///
    (connected pct_r2 item_order, connect(L) lcolor(forest_green%60) lwidth(thin) ///
        mcolor(forest_green%60) msymbol(T)  msize(vsmall))                        ///
    (connected pct_r3 item_order, connect(L) lcolor(cranberry%60)    lwidth(thin) ///
        mcolor(cranberry%60)    msymbol(Oh) msize(vsmall))                        ///
    (connected pct_r4 item_order, connect(L) lcolor(ebblue%60)       lwidth(thin) ///
        mcolor(ebblue%60)       msymbol(S)  msize(vsmall))                        ///
    (connected pct_r5 item_order, connect(L) lcolor(purple%60)       lwidth(thin) ///
        mcolor(purple%60)       msymbol(Dh) msize(vsmall))                        ///
    (connected combined_plot item_order if country == `first_country',            ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)                 ///
        lwidth(thick) lpattern(dash))                                             ///
    ,                                                                       ///
    ytitle("Percent affirming (%)", size(medium))                           ///
    xtitle("")                                                              ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)             ///
    ylabel(0(20)100, angle(0) labsize(small) grid)                          ///
    legend(order(1 "Sub-Saharan Africa"                                  ///
                 2 "Middle East and North Africa"                        ///
                 3 "Asia"                                                ///
                 4 "Latin America"                                       ///
                 5 "Europe, North America, Australia"                    ///
                 6 "Combined country means")                             ///
           position(2) ring(0) cols(1) size(small)                       ///
           region(lstyle(none) fcolor(white%80)))                        ///
    graphregion(color(white)) plotregion(color(white))                   ///
    name(item_affirm, replace)                                           ///
    xsize(10) ysize(6)

graph export "$out/Figure_item_affirm_`today'.png", width(2400) replace
graph export "$out/Figure_item_affirm_`today'.pdf", replace

* Reload the respondent-level analytic data
use "`analytic_data'", clear

di as txt _newline "Figure files saved to:"
di as txt "    $out/Figure_item_affirm_`today'.png"
di as txt "    $out/Figure_item_affirm_`today'.pdf"
di as txt "Plot data:"
di as txt "    $data/item_affirm_plotdata_`today'.dta"
di as txt "    $data/item_affirm_plotdata_`today'.csv"

log close itemfig

* End of Section 6



*==============================================================================*
* SECTION 7.  AIM 4 - ITEM-LEVEL FIGURES AND EXCEL SUMMARY (IMPUTED)           *
*                                                                              *
*  Purpose     : Country-level summaries of the 12 IWISE items using the       *
*                IMPUTED item set (iwise_*_imp). Produces two figures plus a   *
*                two-tab Excel workbook.                                       *
*  Method      : Country-level weighted means using normalized Gallup          *
*                weights (wgt_norm). "Combined across countries" is the        *
*                unweighted mean of the 76 country values.                     *
*  Output      : $out/Figure_pct_affirm_imputed_<today>.png/.pdf               *
*                $out/Figure_mean_response_imputed_<today>.png/.pdf            *
*                $out/Aim4_item_summary_imputed_<today>.xlsx                   *
*                $data/item_summary_plotdata_imputed_<today>.dta/.csv          *
*==============================================================================*

clear all
version 17
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/07_aim4_item_figures_`today'.smcl", replace name(itemfigs)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

local items "$iwise_suffixes"


*------------------------------------------------------------------------------*
* 7.1  5-category combined region (E/NA/Aus merged into one)
*------------------------------------------------------------------------------*
* Defensive: region_combined is created in Section 1.8b and saved in the
* analytic file; drop and rebuild so this section also runs on older files.
capture drop region_combined
gen byte region_combined = .
replace region_combined = 1 if region == 1
replace region_combined = 2 if region == 2
replace region_combined = 3 if region == 3
replace region_combined = 4 if region == 4
replace region_combined = 5 if inlist(region, 5, 6, 7)
label define regComb ///
    1 "Sub-Saharan Africa" ///
    2 "Middle East and North Africa" ///
    3 "Asia" ///
    4 "Latin America" ///
    5 "Europe, North America, Australia", replace
label values region_combined regComb


*------------------------------------------------------------------------------*
* 7.2  Build affirmation (0/1) and response (0-3) variables from IMPUTED items
*------------------------------------------------------------------------------*
foreach it of local items {
    capture drop aff_`it' resp_`it'
    gen byte  aff_`it'  = (iwise_`it'_imp > 0) if !missing(iwise_`it'_imp)
    gen float resp_`it' = iwise_`it'_imp
    label variable aff_`it'  "Affirmed (any frequency, imputed): `it'"
    label variable resp_`it' "Response score 0-3 (imputed): `it'"
}


*------------------------------------------------------------------------------*
* 7.3  Collapse to country-level wide format
*------------------------------------------------------------------------------*
tempfile analytic_data
save "`analytic_data'", replace

collapse (mean) aff_worry  aff_interrupt  aff_clothes  aff_plans  aff_food  ///
                aff_hands  aff_body  aff_drink  aff_angry  aff_sleep  aff_none  aff_shame  ///
                resp_worry resp_interrupt resp_clothes resp_plans resp_food ///
                resp_hands resp_body resp_drink resp_angry resp_sleep resp_none resp_shame ///
         (first) region_combined                                                            ///
    [pweight=wgt_norm], by(country)

decode country, gen(country_str)

* Convert affirmation proportions (0-1) to percentages (0-100)
foreach it of local items {
    replace aff_`it' = aff_`it' * 100
}

tempfile country_wide
save "`country_wide'", replace


*------------------------------------------------------------------------------*
* 7.4  Excel workbook (one row per country + combined row, two tabs)
*------------------------------------------------------------------------------*
local xlsx "$out/Aim4_item_summary_imputed_`today'.xlsx"
capture rm "`xlsx'"

*--- Tab 1: Percent_affirming ---------------------------------------------*
use "`country_wide'", clear

* Compute the combined-across-countries mean for each item, then append it
foreach it of local items {
    quietly summarize aff_`it', meanonly
    local combined_`it' = r(mean)
}
quietly count
local newrow = r(N) + 1
set obs `newrow'
replace country_str = "Combined across countries" in `newrow'
foreach it of local items {
    replace aff_`it' = `combined_`it'' in `newrow'
}

* Sort countries alphabetically, with the combined row at the very bottom
gen byte _combined_flag = (country_str == "Combined across countries")
capture drop country_sort
gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
sort _combined_flag country_sort
drop _combined_flag

label var country_str     "Country"
label var region_combined "Region"
label var aff_worry       "Worry (%)"
label var aff_interrupt   "Interruption (%)"
label var aff_clothes     "Clothes (%)"
label var aff_plans       "Plans (%)"
label var aff_food        "Food (%)"
label var aff_hands       "Hands (%)"
label var aff_body        "Body (%)"
label var aff_drink       "Drink (%)"
label var aff_angry       "Anger (%)"
label var aff_sleep       "Sleep (%)"
label var aff_none        "No water (%)"
label var aff_shame       "Shame (%)"

export excel country_str region_combined                                          ///
             aff_worry aff_interrupt aff_clothes aff_plans aff_food aff_hands     ///
             aff_body aff_drink aff_angry aff_sleep aff_none aff_shame            ///
    using "`xlsx'", sheet("Percent_affirming") firstrow(varlabels) replace

*--- Tab 2: Mean_response -------------------------------------------------*
use "`country_wide'", clear

foreach it of local items {
    quietly summarize resp_`it', meanonly
    local combined_`it' = r(mean)
}
quietly count
local newrow = r(N) + 1
set obs `newrow'
replace country_str = "Combined across countries" in `newrow'
foreach it of local items {
    replace resp_`it' = `combined_`it'' in `newrow'
}

gen byte _combined_flag = (country_str == "Combined across countries")
capture drop country_sort
gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
sort _combined_flag country_sort
drop _combined_flag

label var country_str     "Country"
label var region_combined "Region"
label var resp_worry      "Worry (mean)"
label var resp_interrupt  "Interruption (mean)"
label var resp_clothes    "Clothes (mean)"
label var resp_plans      "Plans (mean)"
label var resp_food       "Food (mean)"
label var resp_hands      "Hands (mean)"
label var resp_body       "Body (mean)"
label var resp_drink      "Drink (mean)"
label var resp_angry      "Anger (mean)"
label var resp_sleep      "Sleep (mean)"
label var resp_none       "No water (mean)"
label var resp_shame      "Shame (mean)"

export excel country_str region_combined                                             ///
             resp_worry resp_interrupt resp_clothes resp_plans resp_food resp_hands  ///
             resp_body resp_drink resp_angry resp_sleep resp_none resp_shame         ///
    using "`xlsx'", sheet("Mean_response") firstrow(varlabels) sheetreplace


*------------------------------------------------------------------------------*
* 7.5  Reshape long for plotting
*------------------------------------------------------------------------------*
use "`country_wide'", clear

reshape long aff_ resp_, i(country) j(item) string
rename aff_  pct
rename resp_ mean_resp

* Fixed item order = survey order (iw1 .. iw12)
gen byte item_order = .
replace item_order = 1  if item == "worry"
replace item_order = 2  if item == "interrupt"
replace item_order = 3  if item == "clothes"
replace item_order = 4  if item == "plans"
replace item_order = 5  if item == "food"
replace item_order = 6  if item == "hands"
replace item_order = 7  if item == "body"
replace item_order = 8  if item == "drink"
replace item_order = 9  if item == "angry"
replace item_order = 10 if item == "sleep"
replace item_order = 11 if item == "none"
replace item_order = 12 if item == "shame"

capture label drop itemL
label define itemL ///
    1  "Worry"          ///
    2  "Interruption"   ///
    3  "Clothes"        ///
    4  "Plans"          ///
    5  "Food"           ///
    6  "Hands"          ///
    7  "Body"           ///
    8  "Drink"          ///
    9  "Anger"          ///
    10 "Sleep"          ///
    11 "No water"       ///
    12 "Shame", replace
label values item_order itemL

di as txt _newline "Item-order labels:"
label list itemL
tabulate item item_order, missing

* Combined country means per item (each country contributes equally)
bysort item_order: egen combined_mean_pct  = mean(pct)
bysort item_order: egen combined_mean_resp = mean(mean_resp)

* Per-region y variables (region-specific colored lines)
forvalues r = 1/5 {
    gen pct_r`r'  = pct       if region_combined == `r'
    gen resp_r`r' = mean_resp if region_combined == `r'
}

* Anchor combined-mean lines to one country so they plot once, not 76 times
quietly summarize country, meanonly
local first_country = r(min)
gen combined_pct_plot  = combined_mean_pct  if country == `first_country'
gen combined_resp_plot = combined_mean_resp if country == `first_country'

sort country item_order

save  "$data/item_summary_plotdata_imputed_`today'.dta", replace
export delimited "$data/item_summary_plotdata_imputed_`today'.csv", replace


*------------------------------------------------------------------------------*
* 7.6  Figure A: Percent affirming (imputed)
*------------------------------------------------------------------------------*
twoway ///
    (connected pct_r1 item_order, connect(L) lcolor(orange%60)       lwidth(thin) ///
        mcolor(orange%60)       msymbol(O)  msize(vsmall))                        ///
    (connected pct_r2 item_order, connect(L) lcolor(forest_green%60) lwidth(thin) ///
        mcolor(forest_green%60) msymbol(T)  msize(vsmall))                        ///
    (connected pct_r3 item_order, connect(L) lcolor(cranberry%60)    lwidth(thin) ///
        mcolor(cranberry%60)    msymbol(Oh) msize(vsmall))                        ///
    (connected pct_r4 item_order, connect(L) lcolor(ebblue%60)       lwidth(thin) ///
        mcolor(ebblue%60)       msymbol(S)  msize(vsmall))                        ///
    (connected pct_r5 item_order, connect(L) lcolor(purple%60)       lwidth(thin) ///
        mcolor(purple%60)       msymbol(Dh) msize(vsmall))                        ///
    (connected combined_pct_plot item_order if country == `first_country',        ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)                 ///
        lwidth(thick) lpattern(dash))                                             ///
    ,                                                                             ///
    ytitle("Percent affirming (%)", size(medium))                                 ///
    xtitle("")                                                                    ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)                   ///
    ylabel(0(20)100, angle(0) labsize(small) grid)                                ///
    legend(order(1 "Sub-Saharan Africa"                                           ///
                 2 "Middle East and North Africa"                                 ///
                 3 "Asia"                                                         ///
                 4 "Latin America"                                                ///
                 5 "Europe, North America, Australia"                             ///
                 6 "Combined country means")                                      ///
           position(2) ring(0) cols(1) size(small)                                ///
           region(lstyle(none) fcolor(white%80)))                                 ///
    graphregion(color(white)) plotregion(color(white))                            ///
    name(fig_pct, replace) xsize(10) ysize(6)

graph export "$out/Figure_pct_affirm_imputed_`today'.png", width(2400) replace
graph export "$out/Figure_pct_affirm_imputed_`today'.pdf", replace


*------------------------------------------------------------------------------*
* 7.7  Figure B: Mean response score, 0-3 (imputed)
*------------------------------------------------------------------------------*
twoway ///
    (connected resp_r1 item_order, connect(L) lcolor(orange%60)       lwidth(thin) ///
        mcolor(orange%60)       msymbol(O)  msize(vsmall))                         ///
    (connected resp_r2 item_order, connect(L) lcolor(forest_green%60) lwidth(thin) ///
        mcolor(forest_green%60) msymbol(T)  msize(vsmall))                         ///
    (connected resp_r3 item_order, connect(L) lcolor(cranberry%60)    lwidth(thin) ///
        mcolor(cranberry%60)    msymbol(Oh) msize(vsmall))                         ///
    (connected resp_r4 item_order, connect(L) lcolor(ebblue%60)       lwidth(thin) ///
        mcolor(ebblue%60)       msymbol(S)  msize(vsmall))                         ///
    (connected resp_r5 item_order, connect(L) lcolor(purple%60)       lwidth(thin) ///
        mcolor(purple%60)       msymbol(Dh) msize(vsmall))                         ///
    (connected combined_resp_plot item_order if country == `first_country',       ///
        sort lcolor(black) mcolor(black) msymbol(D) msize(medium)                  ///
        lwidth(thick) lpattern(dash))                                              ///
    ,                                                                              ///
    ytitle("Mean response score (0-3)", size(medium))                              ///
    xtitle("")                                                                     ///
    xlabel(1(1)12, valuelabel angle(45) labsize(small) noticks)                    ///
    ylabel(0 "0" 0.5 "0${mdot}5" 1 "1" 1.5 "1${mdot}5" 2 "2" 2.5 "2${mdot}5" 3 "3", angle(0) labsize(small) grid)                                  ///
    legend(order(1 "Sub-Saharan Africa"                                            ///
                 2 "Middle East and North Africa"                                  ///
                 3 "Asia"                                                          ///
                 4 "Latin America"                                                 ///
                 5 "Europe, North America, Australia"                              ///
                 6 "Combined country means")                                       ///
           position(2) ring(0) cols(1) size(small)                                 ///
           region(lstyle(none) fcolor(white%80)))                                  ///
    graphregion(color(white)) plotregion(color(white))                             ///
    name(fig_resp, replace) xsize(10) ysize(6)

graph export "$out/Figure_mean_response_imputed_`today'.png", width(2400) replace
graph export "$out/Figure_mean_response_imputed_`today'.pdf", replace


*------------------------------------------------------------------------------*
* 7.8  Restore respondent-level analytic data and report outputs
*------------------------------------------------------------------------------*
use "`analytic_data'", clear

di as txt _newline "Outputs saved:"
di as txt "  Figures:"
di as txt "    $out/Figure_pct_affirm_imputed_`today'.png"
di as txt "    $out/Figure_pct_affirm_imputed_`today'.pdf"
di as txt "    $out/Figure_mean_response_imputed_`today'.png"
di as txt "    $out/Figure_mean_response_imputed_`today'.pdf"
di as txt "  Excel summary:"
di as txt "    $out/Aim4_item_summary_imputed_`today'.xlsx"
di as txt "  Plot data (long format):"
di as txt "    $data/item_summary_plotdata_imputed_`today'.dta"
di as txt "    $data/item_summary_plotdata_imputed_`today'.csv"

log close itemfigs

* End of Section 7



*==============================================================================*
* SECTION 8.  AIM 4 - WI CATEGORIES STACKED-BAR FIGURE (BY COUNTRY)            *
*                                                                              *
*  Purpose     : Horizontal stacked-bar figure showing % of each country's     *
*                population in each higher IWISE category (Low / Moderate /    *
*                High). No-to-marginal is omitted (= 100 - bar length).        *
*  Layout      : One horizontal bar per country; bars stacked yellow (Low) +   *
*                orange (Moderate) + red (High); countries grouped by 5-       *
*                region scheme and sorted within region by descending total    *
*                water insecurity.                                             *
*  Source data : Imputed IWISE category (iwise_cat_imp).                       *
*  Output      : $out/Figure_WI_categories_by_country_imputed_<today>.png/.pdf *
*                $data/wi_categories_plotdata_imputed_<today>.dta/.csv         *
*==============================================================================*

clear all
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/08_aim4_wi_categories_figure_`today'.smcl", replace name(wifig)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 8.1  5-category combined region (Europe / N. America / Australia merged)
*------------------------------------------------------------------------------*
* Defensive: region_combined is created in Section 1.8b and saved in the
* analytic file; drop and rebuild so this section also runs on older files.
capture drop region_combined
gen byte region_combined = .
replace region_combined = 1 if region == 1
replace region_combined = 2 if region == 2
replace region_combined = 3 if region == 3
replace region_combined = 4 if region == 4
replace region_combined = 5 if inlist(region, 5, 6, 7)
label define regComb ///
    1 "Sub-Saharan Africa"                  ///
    2 "Middle East and North Africa"        ///
    3 "Asia"                                ///
    4 "Latin America"                       ///
    5 "Europe, North America, Australia",   ///
    replace
label values region_combined regComb


*------------------------------------------------------------------------------*
* 8.2  Build per-category 0/1 indicators (from imputed iwise_cat_imp)
*------------------------------------------------------------------------------*
* iwise_cat_imp: 1 = No-to-marginal, 2 = Low, 3 = Moderate, 4 = High
gen byte low_ind  = (iwise_cat_imp == 2) if !missing(iwise_cat_imp)
gen byte mod_ind  = (iwise_cat_imp == 3) if !missing(iwise_cat_imp)
gen byte high_ind = (iwise_cat_imp == 4) if !missing(iwise_cat_imp)


*------------------------------------------------------------------------------*
* 8.3  Collapse to country level (weighted by wgt_norm)
*------------------------------------------------------------------------------*
tempfile analytic_data
save "`analytic_data'", replace

collapse (mean) low_ind mod_ind high_ind                                   ///
         (first) region_combined                                           ///
    [pweight=wgt_norm], by(country)

* Convert proportions to percentages
foreach v in low_ind mod_ind high_ind {
    replace `v' = `v' * 100
}

rename low_ind  pct_low
rename mod_ind  pct_mod
rename high_ind pct_high

* Total water insecurity (any level above No-to-marginal); used for sorting
gen pct_total_wi = pct_low + pct_mod + pct_high

* String country name
decode country, gen(country_str)

* Compute No-to-marginal as the residual so the Excel export totals to 100
gen pct_nomarg = 100 - pct_total_wi

* Persist the plotting dataset
save  "$data/wi_categories_plotdata_imputed_`today'.dta", replace
export delimited "$data/wi_categories_plotdata_imputed_`today'.csv", replace

* Quick QC: print top 10 most water-insecure countries
gsort -pct_total_wi
di as txt _newline "Top 10 most water-insecure countries (highest Low+Mod+High %):"
list country_str region_combined pct_low pct_mod pct_high pct_total_wi in 1/10, abbrev(20) noobs sep(0)


*------------------------------------------------------------------------------*
* 8.3b Export country-level point estimates to Excel
*------------------------------------------------------------------------------*
* So that readers can look up the exact value of each stacked-bar segment for
* any country (the figure rounds segments to integers, and segments <8% have
* their data labels suppressed for legibility).
preserve
* `collapse` preserves variable labels but DROPS value labels, so the regComb
* value label needs to be re-attached before `decode`.
label values region_combined regComb
capture drop country_sort
gen country_sort = ustrregexrf(country_str, "$sortkey_strip", "")
gsort region_combined country_sort
decode region_combined, gen(region_name)

label var country         "Country code"
label var country_str     "Country"
label var region_combined "Region code"
label var region_name     "Region"
label var pct_nomarg      "% No-to-marginal (0-2)"
label var pct_low         "% Low (3-11)"
label var pct_mod         "% Moderate (12-23)"
label var pct_high        "% High (24-36)"
label var pct_total_wi    "% with any water insecurity (Low+Mod+High)"

local xlsx_cats "$out/Aim4_WI_categories_by_country_imputed_`today'.xlsx"
capture rm "`xlsx_cats'"
export excel country country_str region_combined region_name                  ///
             pct_nomarg pct_low pct_mod pct_high pct_total_wi                 ///
    using "`xlsx_cats'", sheet("By country") firstrow(varlabels) replace

di as txt _newline "Country-level WI category percentages exported to:"
di as txt "    `xlsx_cats'"
restore


*------------------------------------------------------------------------------*
* 8.4  Plot: horizontal stacked bar chart via twoway rbar
*------------------------------------------------------------------------------*
* `graph hbar` with two `over()` levels duplicates all 76 country labels in
* each region panel, making the chart illegible. We instead build the chart
* manually with `twoway rbar`, assigning each country its own y-position
* (with a small gap between regions). Region labels are written into the
* ylabel itself (bold, in the gap row above each region's first country) so
* they appear OUTSIDE the plot on the y-axis margin.

* Sort by region then by descending total water insecurity within region
gsort region_combined -pct_total_wi

* Compute y-positions; insert a 2-unit gap between regions
egen region_grp = group(region_combined)
gen y_pos = _n + (region_grp - 1) * 2

* Cumulative endpoints for stacking (low + moderate + high)
gen low_start  = 0
gen low_end    = pct_low
gen mod_start  = pct_low
gen mod_end    = pct_low + pct_mod
gen high_start = pct_low + pct_mod
gen high_end   = pct_total_wi

* Midpoint x-positions and label strings for segments >= 8%
gen low_lbl_pos  = (low_start  + low_end ) / 2  if pct_low  >= 8
gen low_lbl_str  = string(pct_low,  "%.0f")     if pct_low  >= 8
gen mod_lbl_pos  = (mod_start  + mod_end ) / 2  if pct_mod  >= 8
gen mod_lbl_str  = string(pct_mod,  "%.0f")     if pct_mod  >= 8
gen high_lbl_pos = (high_start + high_end) / 2  if pct_high >= 8
gen high_lbl_str = string(pct_high, "%.0f")     if pct_high >= 8

* Build the ylabel macro: countries at their y-positions
local ylabs ""
forvalues i = 1/`=_N' {
    local cty = country_str[`i']
    local pos = y_pos[`i']
    local ylabs `"`ylabs' `pos' "`cty'""'
}
* Plus bold region labels placed in the gap above each region's first country
quietly levelsof region_grp, local(rgs)
foreach r of local rgs {
    quietly summarize y_pos if region_grp == `r', meanonly
    local label_y = r(min) - 1
    quietly levelsof region_combined if region_grp == `r', local(rc) clean
    local r_name : label regComb `rc'
    local ylabs `"`ylabs' `label_y' "{bf:`r_name'}""'
}

* y-axis range (extra space above first region label and below last country)
quietly summarize y_pos
local ymin = r(min) - 1.7
local ymax = r(max) + 1

twoway                                                                        ///
    (rbar low_start low_end y_pos, horizontal                                 ///
        fcolor("250 200 50%70") lcolor("250 200 50%70") lwidth(none) barwidth(0.75)) ///
    (rbar mod_start mod_end y_pos, horizontal                                 ///
        fcolor("240 130 40%70") lcolor("240 130 40%70") lwidth(none) barwidth(0.75)) ///
    (rbar high_start high_end y_pos, horizontal                               ///
        fcolor("200 35 40%70")  lcolor("200 35 40%70")  lwidth(none) barwidth(0.75)) ///
    (scatter y_pos low_lbl_pos,  msymbol(i)                                   ///
        mlabel(low_lbl_str)  mlabposition(0) mlabsize(vsmall) mlabcolor(black)) ///
    (scatter y_pos mod_lbl_pos,  msymbol(i)                                   ///
        mlabel(mod_lbl_str)  mlabposition(0) mlabsize(vsmall) mlabcolor(black)) ///
    (scatter y_pos high_lbl_pos, msymbol(i)                                   ///
        mlabel(high_lbl_str) mlabposition(0) mlabsize(vsmall) mlabcolor(black)) ///
    ,                                                                         ///
    yscale(reverse range(`ymin' `ymax'))                                      ///
    ylabel(`ylabs', labsize(*0.45) angle(0) nogrid noticks)                   ///
    ytitle("")                                                                ///
    xlabel(0(10)100, labsize(small) grid)                                     ///
    xtitle("Percentage of population", size(medsmall))                        ///
    legend(order(1 "Low (IWISE 3-11)"                                         ///
                 2 "Moderate (IWISE 12-23)"                                   ///
                 3 "High (IWISE 24-36)")                                        ///
           position(6) ring(2) cols(1) size(small)                            ///
           symxsize(4) keygap(2) rowgap(0.5)                                  ///
           title("Level of water insecurity", size(small))                    ///
           region(lstyle(none)))                                              ///
    graphregion(color(white) margin(l+5)) plotregion(color(white) margin(small)) ///
    name(wi_cats, replace)                                                    ///
    xsize(9) ysize(18)

graph export "$out/Figure_WI_categories_by_country_imputed_`today'.png",   ///
    width(2400) replace
graph export "$out/Figure_WI_categories_by_country_imputed_`today'.pdf",   ///
    replace


*------------------------------------------------------------------------------*
* 8.5  Reload respondent-level analytic data
*------------------------------------------------------------------------------*
use "`analytic_data'", clear

di as txt _newline "Outputs saved:"
di as txt "    $out/Figure_WI_categories_by_country_imputed_`today'.png"
di as txt "    $out/Figure_WI_categories_by_country_imputed_`today'.pdf"
di as txt "Plot data:"
di as txt "    $data/wi_categories_plotdata_imputed_`today'.dta"
di as txt "    $data/wi_categories_plotdata_imputed_`today'.csv"

log close wifig

* End of Section 8



*==============================================================================*
* SECTION 9.  AIM 5 - WI DISPARITY FOREST PLOTS (GENDER, INCOME, EDUCATION,    *
*             URBANICITY)                                                      *
*                                                                              *
*  Purpose     : Country-level forest plots of the percentage-point            *
*                difference (95% CI) in moderate-to-high water insecurity      *
*                (IWISE >= 12) between the disadvantaged and advantaged        *
*                groups on four sociodemographic characteristics:              *
*                  - Gender     : Women vs. Men                                *
*                  - Income     : Lowest income quintile vs. Highest           *
*                  - Education  : Primary or less vs. Tertiary                 *
*                  - Urbanicity : Rural vs. Urban/peri-urban                   *
*                                                                              *
*  Layout      : One horizontal CI line per country (one figure per axis).     *
*                Countries grouped by 5-region scheme and sorted within        *
*                region by descending disparity. Right-side columns show       *
*                difference (pp), % high group, % low group.                   *
*                                                                              *
*  Source data : Imputed water insecurity status (iwise12_imp); the 0/1        *
*                comparison indicators created in Section 1.8c                 *
*                (gender_disp, income_disp, edu_disp, urban_disp).             *
*                                                                              *
*  Outputs (per characteristic, with key = gender / income / education /       *
*  urbanicity):                                                                *
*    $out/Figure_<key>_wi_disparity_<today>.png/.pdf                           *
*    $data/<key>_wi_disparity_plotdata_<today>.dta/.csv                        *
*    All four tabs in $out/Aim5_disparity_forest_<today>.xlsx                  *
*==============================================================================*

clear all
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/09_aim5_disparity_forests_`today'.smcl", replace name(disp9)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 9.1  5-region grouping (defensive; already in analytic file from Section 1)
*------------------------------------------------------------------------------*
capture confirm variable region_combined
if _rc {
    gen byte region_combined = .
    replace region_combined = 1 if region == 1
    replace region_combined = 2 if region == 2
    replace region_combined = 3 if region == 3
    replace region_combined = 4 if region == 4
    replace region_combined = 5 if inlist(region, 5, 6, 7)
}
label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_combined regComb


*------------------------------------------------------------------------------*
* 9.1b Disparity contrast indicators (defensive; created in Section 1.8c but
*      rebuilt here so an older analytic .dta still works)
*------------------------------------------------------------------------------*
* See Section 1.8c for the coding convention. 0 = advantaged (lower-WI) ref;
* 1 = disadvantaged (higher-WI) comparison group.

capture confirm variable gender_disp
if _rc {
    gen byte gender_disp = .
    replace gender_disp = 0 if gender == 1
    replace gender_disp = 1 if gender == 2
    label define dispGen 0 "Male" 1 "Female", replace
    label values gender_disp dispGen
    label variable gender_disp "Aim 5: 0=Male, 1=Female"
}

capture confirm variable income_disp
if _rc {
    gen byte income_disp = .
    replace income_disp = 0 if income_quintile == 5
    replace income_disp = 1 if income_quintile == 1
    label define dispInc 0 "Highest quintile (Q5)" 1 "Lowest quintile (Q1)", replace
    label values income_disp dispInc
    label variable income_disp "Aim 5: 0=Q5, 1=Q1 (per-capita income)"
}

capture confirm variable edu_disp
if _rc {
    gen byte edu_disp = .
    replace edu_disp = 0 if edu == 3
    replace edu_disp = 1 if edu == 1
    replace edu_disp = . if age < 25 | missing(age)
    label define dispEdu 0 "Tertiary" 1 "Primary or less", replace
    label values edu_disp dispEdu
    label variable edu_disp "Aim 5: 0=Tertiary, 1=Primary or less (ages 25+)"
}

capture confirm variable urban_disp
if _rc {
    gen byte urban_disp = .
    capture replace urban_disp = 0 if urban_imp == 1
    capture replace urban_disp = 1 if urban_imp == 0
    label define dispUrb 0 "Urban/peri-urban" 1 "Rural", replace
    label values urban_disp dispUrb
    label variable urban_disp "Aim 5: 0=Urban/peri-urban, 1=Rural (from urban_imp)"
}


*------------------------------------------------------------------------------*
* 9.2  Moderate-to-high WI indicator (imputed): IWISE category 3 or 4
*------------------------------------------------------------------------------*
gen byte modhigh = iwise12_imp
label variable modhigh "Moderate-to-high WI (IWISE score >=12, imputed)"

tab modhigh, missing


*------------------------------------------------------------------------------*
* 9.3  Configure the four characteristics
*------------------------------------------------------------------------------*
* Each axis uses a 0/1 contrast (created in Section 1.8c) where 0 = advantaged
* reference and 1 = disadvantaged comparison group. The per-country regression
* estimates (disadvantaged - advantaged) on the modhigh percentage scale, so a
* positive disparity means the disadvantaged group has more water insecurity
* (mirroring the Young et al. 2021 women-minus-men convention).
*
*   gender_disp : 0=Male,            1=Female
*   income_disp : 0=Highest quintile 1=Lowest quintile
*   edu_disp    : 0=Tertiary         1=Primary or less
*   urban_disp  : 0=Urban            1=Rural
*
* Per-axis configuration. Keep the four entries below aligned column-wise.
local axes        "gender_disp income_disp edu_disp urban_disp"
local keys        "gender income education urbanicity"
local hightxt     `" "Women" "Lowest quintile (Q1)" "Primary or less" "Rural" "'
local lowtxt      `" "Men" "Highest quintile (Q5)" "Tertiary (25+)" "Urban/peri-urban" "'
local hightxt_sh  `" "Women" "Q1" "Primary" "Rural" "'    /* short, column header */
local lowtxt_sh   `" "Men" "Q5" "Tertiary" "Urban" "'      /* short, column header */
local axis_title  `" "women vs. men" "lowest vs. highest income quintile" "primary-or-less vs. tertiary education (ages 25+)" "rural vs. urban/peri-urban" "'


*------------------------------------------------------------------------------*
* 9.4  Per-country disparities for each axis (postfile)
*------------------------------------------------------------------------------*
tempfile analytic_data
save "`analytic_data'", replace

quietly levelsof country, local(ctys)
local n_countries : word count `ctys'

* One combined results dataset (one row per country x characteristic). It is
* the input to Sections 10 and 11 as well as the per-axis Excel and figure
* exports below.
tempfile results_all
tempname pf_all
postfile `pf_all' str20 char_key str50 row_label int region_grp                ///
                  double pct_high double pct_low                                ///
                  double diff double lcl double ucl                             ///
                  long n_high long n_low                                        ///
    using "`results_all'", replace

forvalues a = 1/4 {
    local axis     : word `a' of `axes'
    local key      : word `a' of `keys'
    local axis_ttl : word `a' of `axis_title'

    di as result _newline "==============================================="
    di as result          "  Per-country disparities: `key' (`axis_ttl')"
    di as result          "==============================================="

    local i = 0
    foreach c of local ctys {
        local ++i
        local cname : label (country) `c'
        quietly summarize region_combined if country == `c', meanonly
        local rgrp = r(mean)

        local diff   = .
        local lcl    = .
        local ucl    = .
        local pct_h  = .
        local pct_l  = .

        * Counts of respondents in each extreme within the country
        quietly count if country == `c' & !missing(modhigh) & `axis' == 1
        local n_h = r(N)
        quietly count if country == `c' & !missing(modhigh) & `axis' == 0
        local n_l = r(N)

        * Skip estimation if either group is empty (some small countries
        * lack respondents in the lowest or highest income quintile, the
        * tertiary education category, or rural/urban DEGURBA strata).
        if `n_h' > 0 & `n_l' > 0 {
            capture {
                quietly svy, subpop(if country == `c' & !missing(modhigh, `axis')): ///
                    regress modhigh ib0.`axis'
            }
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
                di as err "  `cname': regress failed (rc=`_rc')"
            }
        }
        else {
            di as txt "  `cname': skipped (n_high=`n_h', n_low=`n_l')"
        }

        post `pf_all' ("`key'") ("`cname'") (`rgrp') ///
                      (`pct_h') (`pct_l') (`diff') (`lcl') (`ucl') ///
                      (`n_h') (`n_l')

        if mod(`i', 20) == 0 di as txt "  ... `i'/`n_countries' (`key')"
    }
}

postclose `pf_all'


*------------------------------------------------------------------------------*
* 9.5  Save combined results dataset (used by Sections 10 and 11)
*------------------------------------------------------------------------------*
use "`results_all'", clear

label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_grp regComb

label var char_key   "Characteristic (gender/income/education/urbanicity)"
label var row_label  "Country"
label var region_grp "Region"
label var pct_high   "% mod-to-high WI in high (disadvantaged) group"
label var pct_low    "% mod-to-high WI in low (advantaged) group"
label var diff       "Difference (pp), high - low group"
label var lcl        "95% LCL (pp)"
label var ucl        "95% UCL (pp)"
label var n_high     "N in high group"
label var n_low      "N in low group"

save "$data/Aim5_disparities_allchars_`today'.dta", replace
export delimited "$data/Aim5_disparities_allchars_`today'.csv", replace


*------------------------------------------------------------------------------*
* 9.6  Per-axis forest plots and Excel tabs
*------------------------------------------------------------------------------*
* For each axis: subset the combined results, sort by region asc + diff desc
* within region, lay bold region headers in a 2-row gap above each region
* block, and draw the forest plot with three right-side columns (difference,
* % high group, % low group). Each axis writes one tab to the combined
* workbook and its own PNG/PDF figure.

local xlsx_forest "$out/Aim5_disparity_forest_`today'.xlsx"
capture rm "`xlsx_forest'"
local first_tab = 1

forvalues a = 1/4 {
    local axis     : word `a' of `axes'
    local key      : word `a' of `keys'
    local axis_ttl : word `a' of `axis_title'
    local hi_full  : word `a' of `hightxt'
    local lo_full  : word `a' of `lowtxt'
    local hi_short : word `a' of `hightxt_sh'
    local lo_short : word `a' of `lowtxt_sh'

    use "$data/Aim5_disparities_allchars_`today'.dta", clear
    keep if char_key == "`key'"

    gsort region_grp -diff

    egen region_idx = group(region_grp)
    gen y_pos = _n + (region_idx - 1) * 2

    save  "$data/`key'_wi_disparity_plotdata_`today'.dta", replace
    export delimited "$data/`key'_wi_disparity_plotdata_`today'.csv", replace

    *--- y-axis labels: country rows + bold region headers ----------------*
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

    *--- x-axis ranges -----------------------------------------------------*
    quietly summarize lcl
    local diff_min = floor(r(min) / 10) * 10
    quietly summarize ucl
    local diff_max = ceil(r(max) / 10) * 10
    local diff_min = min(`diff_min', -10)
    local diff_max = max(`diff_max', 10)

    *--- Side-column x-positions and helper variables ----------------------*
    * Offsets are proportional to the axis span so the three numeric columns
    * and their headers stay separated whatever the data range.
    local span   = `diff_max' - `diff_min'
    local col1_x = `diff_max' + 0.12 * `span'
    local col2_x = `diff_max' + 0.25 * `span'
    local col3_x = `diff_max' + 0.38 * `span'
    local x_min  = `diff_min' - 0.02 * `span'
    local x_max  = `col3_x'  + 0.05 * `span' 

    gen col1_x_var = `col1_x' if !missing(diff)
    gen col2_x_var = `col2_x' if !missing(pct_high)
    gen col3_x_var = `col3_x' if !missing(pct_low)

    * Decimal points become middle dots ($mdot) to match Lancet figure style.
    gen str20 diff_lbl = cond(missing(diff),     "", subinstr(string(diff,     "%4.1f"), ".", "$mdot", .))
    gen str20 hi_lbl   = cond(missing(pct_high), "", subinstr(string(pct_high, "%4.1f"), ".", "$mdot", .))
    gen str20 lo_lbl   = cond(missing(pct_low),  "", subinstr(string(pct_low,  "%4.1f"), ".", "$mdot", .))

    quietly summarize y_pos
    local ymin = -5
    local ymax = r(max) + 1
    local header_y_top = -4
    local header_y_bot = -2.5

    *--- Plot --------------------------------------------------------------*
    twoway                                                                    ///
        (rcap lcl ucl y_pos, horizontal lcolor(black) lwidth(thin))           ///
        (scatter y_pos diff, msymbol(O) mcolor(black) msize(vsmall))          ///
        (scatter y_pos col1_x_var, msymbol(i)                                 ///
            mlabel(diff_lbl) mlabposition(9) mlabgap(0)                       ///
            mlabsize(*0.5) mlabcolor(black))                                  ///
        (scatter y_pos col2_x_var, msymbol(i)                                 ///
            mlabel(hi_lbl)   mlabposition(9) mlabgap(0)                       ///
            mlabsize(*0.5) mlabcolor(black))                                  ///
        (scatter y_pos col3_x_var, msymbol(i)                                 ///
            mlabel(lo_lbl)   mlabposition(9) mlabgap(0)                       ///
            mlabsize(*0.5) mlabcolor(black))                                  ///
        ,                                                                     ///
        yscale(reverse range(`ymin' `ymax'))                                  ///
        ylabel(`ylabs', labsize(*0.42) angle(0) nogrid noticks)               ///
        ytitle("")                                                            ///
        xscale(range(`x_min' `x_max'))                                        ///
        xlabel(`diff_min'(10)`diff_max', labsize(small))                      ///
        xtitle("Difference (percentage points, 95% CI) in moderate-to-high"   ///
               "water insecurity: `axis_ttl'", size(vsmall))                  ///
        xline(0, lcolor(gs10) lpattern(dash) lwidth(thin))                    ///
        text(`header_y_top' `col1_x' "{bf:Diff}",       size(*0.55) place(c)) ///
        text(`header_y_bot' `col1_x' "{bf:(pp)}",       size(*0.55) place(c)) ///
        text(`header_y_top' `col2_x' "{bf:`hi_short'}", size(*0.55) place(c)) ///
        text(`header_y_bot' `col2_x' "{bf:(%)}",        size(*0.55) place(c)) ///
        text(`header_y_top' `col3_x' "{bf:`lo_short'}", size(*0.55) place(c)) ///
        text(`header_y_bot' `col3_x' "{bf:(%)}",        size(*0.55) place(c)) ///
        legend(off)                                                           ///
        graphregion(color(white) margin(l+6 r+4 b+5 t+3))                     ///
        plotregion(color(white) margin(medsmall))                             ///
        name(forest_`key', replace)                                           ///
        xsize(14) ysize(22)

    graph export "$out/Figure_`key'_wi_disparity_`today'.png", width(2400) replace
    graph export "$out/Figure_`key'_wi_disparity_`today'.pdf", replace

    *--- Excel tab (one per axis) ------------------------------------------*
    decode region_grp, gen(region_name)
    gen str40 high_group = "`hi_full'"
    gen str40 low_group  = "`lo_full'"
    gsort region_grp -diff

    label var row_label   "Country"
    label var region_name "Region"
    label var high_group  "High-WI group"
    label var low_group   "Low-WI group"
    label var pct_high    "High group: mod-to-high WI (%)"
    label var pct_low     "Low group: mod-to-high WI (%)"
    label var diff        "Difference (pp), high - low"
    label var lcl         "95% LCL (pp)"
    label var ucl         "95% UCL (pp)"
    label var n_high      "N (high group)"
    label var n_low       "N (low group)"

    local sheet_opt "sheetreplace"
    if `first_tab' == 1 local sheet_opt "replace"
    export excel row_label region_name high_group low_group                     ///
                 pct_high pct_low diff lcl ucl n_high n_low                     ///
        using "`xlsx_forest'", sheet("`key'") firstrow(varlabels) `sheet_opt'
    local first_tab = 0
}


*------------------------------------------------------------------------------*
* 9.6b Per-group prevalence of moderate-to-high WI for ALL categories
*------------------------------------------------------------------------------*
* The contrasts above compare the extreme categories only. Here the
* survey-weighted percentage with moderate-to-high water insecurity is
* estimated for EVERY category of each characteristic (e.g., all five income
* quintiles, all three education levels), by country, and written to one
* additional tab per characteristic in the same workbook. The education
* estimates keep the ages-25+ restriction used for the education contrast.

use "`analytic_data'", clear

local gvar_gender     gender
local glv_gender      "1 2"
local glab_gender     `" "Men" "Women" "'
local gcond_gender    ""

local gvar_income     income_quintile
local glv_income      "1 2 3 4 5"
local glab_income     `" "Q1 (lowest)" "Q2" "Q3" "Q4" "Q5 (highest)" "'
local gcond_income    ""

local gvar_education  edu
local glv_education   "1 2 3"
local glab_education  `" "Primary or less" "Secondary up to some tertiary" "Completed tertiary" "'
local gcond_education "& age >= 25 & !missing(age)"

local gvar_urbanicity  urban_imp
local glv_urbanicity   "0 1"
local glab_urbanicity  `" "Rural" "Urban/peri-urban" "'
local gcond_urbanicity ""

tempfile groups_all
tempname pf_grp
postfile `pf_grp' str20 char_key str50 row_label int region_grp                ///
                  int level_code str40 level_label                             ///
                  double pct double lcl double ucl long n_group                ///
    using "`groups_all'", replace

capture drop __sp
gen byte __sp = 0

forvalues a = 1/4 {
    local key  : word `a' of `keys'
    local gvar   `gvar_`key''
    local levels `glv_`key''
    local gcond  `gcond_`key''

    di as result _newline "===== Per-group prevalence: `key' (`gvar') ====="

    foreach c of local ctys {
        local cname : label (country) `c'
        quietly summarize region_combined if country == `c', meanonly
        local rgrp = r(mean)

        local j = 0
        foreach L of local levels {
            local ++j
            local llab : word `j' of `glab_`key''

            quietly replace __sp = country == `c' & `gvar' == `L'              ///
                                   & !missing(modhigh) `gcond'

            quietly count if __sp
            local n_g = r(N)
            local p = .
            local l = .
            local u = .
            if `n_g' > 0 {
                capture quietly svy, subpop(__sp): mean modhigh
                if _rc == 0 {
                    local p = _b[modhigh] * 100
                    local l = (_b[modhigh] - 1.96 * _se[modhigh]) * 100
                    local u = (_b[modhigh] + 1.96 * _se[modhigh]) * 100
                }
            }
            post `pf_grp' ("`key'") ("`cname'") (`rgrp') (`L') ("`llab'")      ///
                          (`p') (`l') (`u') (`n_g')
        }
    }
}
postclose `pf_grp'
drop __sp

use "`groups_all'", clear
label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_grp regComb
decode region_grp, gen(region_name)

label var row_label   "Country"
label var region_name "Region"
label var level_code  "Category code"
label var level_label "Category"
label var pct         "Mod-to-high WI (%)"
label var lcl         "95% LCL"
label var ucl         "95% UCL"
label var n_group     "N in category"

* Traditional alphabetical order within region (see Section 1.8), then category.
capture drop country_sort
gen country_sort = ustrregexrf(row_label, "$sortkey_strip", "")
sort char_key region_grp country_sort level_code

save "$data/Aim5_disparities_groups_`today'.dta", replace
foreach key in gender income education urbanicity {
    export excel row_label region_name level_label pct lcl ucl n_group         ///
        using "`xlsx_forest'" if char_key == "`key'",                          ///
        sheet("`key'_groups") firstrow(varlabels) sheetreplace
}
di as txt _newline "  Added per-group prevalence tabs (gender_groups, income_groups," ///
    " education_groups, urbanicity_groups) to `xlsx_forest'"


*------------------------------------------------------------------------------*
* 9.7  Reload analytic data and report outputs
*------------------------------------------------------------------------------*
use "`analytic_data'", clear

di as txt _newline "Forest figures (PNG + PDF) saved:"
foreach key in gender income education urbanicity {
    di as txt "    $out/Figure_`key'_wi_disparity_`today'.png"
}
di as txt _newline "Excel workbook (one tab per characteristic):"
di as txt "    `xlsx_forest'"
di as txt _newline "Combined plot data (used by Sections 10 and 11):"
di as txt "    $data/Aim5_disparities_allchars_`today'.dta"

log close disp9

* End of Section 9



*==============================================================================*
* SECTION 10. AIM 5 - DISPARITY VS. PREVALENCE SCATTERS (GENDER, INCOME,       *
*             EDUCATION, URBANICITY)                                           *
*                                                                              *
*  Purpose     : One scatter per characteristic comparing the country-level    *
*                prevalence of moderate-to-high water insecurity (x-axis)      *
*                with the percentage-point disparity (high - low group;        *
*                y-axis).                                                      *
*                Companion to the Section 9 forest plots. A linear fit shows   *
*                whether the disparity scales with absolute prevalence.        *
*                                                                              *
*  Method      : Disparities are read from the combined results file produced  *
*                in Section 9.5 (Aim5_disparities_allchars_<today>.dta).       *
*                Country prevalence is the weighted mean of modhigh (svy:      *
*                mean modhigh), computed once and merged onto the disparities. *
*                                                                              *
*  Outputs     : $out/Figure_<key>_disparity_vs_prevalence_<today>.png/.pdf    *
*                (one per characteristic; key in gender/income/education/      *
*                 urbanicity)                                                  *
*                $out/Figure_disparity_vs_prevalence_2x2_<today>.png/.pdf      *
*                (combined 2x2 panel of all four characteristics)              *
*                $data/disparity_vs_prevalence_plotdata_<today>.dta/.csv       *
*                (one row per country x characteristic; used by Section 11)    *
*==============================================================================*

clear all
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/10_aim5_disparity_vs_prevalence_`today'.smcl", replace name(dvp)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear


*------------------------------------------------------------------------------*
* 10.1 5-region grouping (defensive)
*------------------------------------------------------------------------------*
capture confirm variable region_combined
if _rc {
    gen byte region_combined = .
    replace region_combined = 1 if region == 1
    replace region_combined = 2 if region == 2
    replace region_combined = 3 if region == 3
    replace region_combined = 4 if region == 4
    replace region_combined = 5 if inlist(region, 5, 6, 7)
}
label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_combined regComb


*------------------------------------------------------------------------------*
* 10.1b Disparity contrast indicators (defensive; see Section 1.8c)
*------------------------------------------------------------------------------*
capture confirm variable gender_disp
if _rc {
    gen byte gender_disp = .
    replace gender_disp = 0 if gender == 1
    replace gender_disp = 1 if gender == 2
}
capture confirm variable income_disp
if _rc {
    gen byte income_disp = .
    replace income_disp = 0 if income_quintile == 5
    replace income_disp = 1 if income_quintile == 1
}
capture confirm variable edu_disp
if _rc {
    gen byte edu_disp = .
    replace edu_disp = 0 if edu == 3
    replace edu_disp = 1 if edu == 1
    replace edu_disp = . if age < 25 | missing(age)
}
capture confirm variable urban_disp
if _rc {
    gen byte urban_disp = .
    capture replace urban_disp = 0 if urban_imp == 1
    capture replace urban_disp = 1 if urban_imp == 0
}


*------------------------------------------------------------------------------*
* 10.2 Moderate-to-high WI indicator (imputed)
*------------------------------------------------------------------------------*
gen byte modhigh = iwise12_imp
label variable modhigh "Moderate-to-high WI (IWISE score >= 12, imputed)"


*------------------------------------------------------------------------------*
* 10.3 Per-country prevalence of moderate-to-high WI (computed once)
*------------------------------------------------------------------------------*
tempfile analytic_data
save "`analytic_data'", replace

tempfile prev_results
tempname pf_p
postfile `pf_p' str50 country_name double pct_modhigh ///
    using "`prev_results'", replace

di as txt _newline "Per-country prevalence (modhigh)..."
quietly levelsof country, local(ctys)
local n_countries : word count `ctys'
local i = 0

foreach c of local ctys {
    local ++i
    local cname : label (country) `c'
    local pct_mh = .
    capture {
        quietly svy, subpop(if country == `c' & !missing(modhigh)): ///
            mean modhigh
    }
    if _rc == 0 {
        local pct_mh = _b[modhigh] * 100
    }
    post `pf_p' ("`cname'") (`pct_mh')
    if mod(`i', 20) == 0 di as txt "  ... `i'/`n_countries'"
}
postclose `pf_p'


*------------------------------------------------------------------------------*
* 10.4 Merge prevalence onto the Section 9 disparities and persist
*------------------------------------------------------------------------------*
* Rename the prevalence file's country_name to row_label so it matches the
* disparities dataset, then merge m:1 (each prevalence row is repeated across
* the four characteristics).
use "`prev_results'", clear
rename country_name row_label
tempfile prev_results2
save "`prev_results2'", replace

use "$data/Aim5_disparities_allchars_`today'.dta", clear
merge m:1 row_label using "`prev_results2'", keepusing(pct_modhigh) nogen

label var pct_modhigh "% moderate-to-high WI (country-level)"

* Re-attach region label
label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_grp regComb

save  "$data/disparity_vs_prevalence_plotdata_`today'.dta", replace
export delimited "$data/disparity_vs_prevalence_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 10.5 Descriptive statistics for each axis (log / manuscript)
*------------------------------------------------------------------------------*
foreach key in gender income education urbanicity {
    di as result _newline "===== `key' ====="
    preserve
    keep if char_key == "`key'"
    di as txt "Correlation between country-level prevalence and disparity:"
    capture pwcorr pct_modhigh diff, sig
    quietly pwcorr pct_modhigh diff
    local r_`key' = r(rho)
    di as result "  Pearson r (prevalence vs. disparity) = " strtrim(string(r(rho), "%6.3f"))
    di as txt _newline "Linear regression: disparity ~ prevalence (countries equally weighted):"
    capture regress diff pct_modhigh
    di as txt _newline "Range of disparities (pp):"
    capture summarize diff, detail
    restore
}


*------------------------------------------------------------------------------*
* 10.6 Per-axis scatter plots
*------------------------------------------------------------------------------*
* Region colors match Sections 6-7 for cross-figure consistency:
*   SSA   = orange       O   (filled circle)
*   MENA  = forest_green T   (filled triangle)
*   Asia  = cranberry    D   (filled diamond)
*   LatAm = ebblue       S   (filled square)
*   HIC   = purple       O   (filled circle; distinguished by color)
* 70% opacity preserves overlap legibility.

local keys        "gender income education urbanicity"
local ytitle_lbl  `" "Difference (pp), women vs. men" "Difference (pp), Q1 vs. Q5 income" "Difference (pp), primary or less vs. tertiary (25+)" "Difference (pp), rural vs. urban/peri-urban" "'

forvalues a = 1/4 {
    local key       : word `a' of `keys'
    local ytitle_a  : word `a' of `ytitle_lbl'

    use "$data/disparity_vs_prevalence_plotdata_`today'.dta", clear
    keep if char_key == "`key'"

    * Middle-dot decimal for the r value shown on the figure (Lancet style).
    local rtxt = subinstr(strtrim(string(`r_`key'', "%4.2f")), ".", "$mdot", .)

    * Per-region (x, y) pairs for clean legend
    forvalues r = 1/5 {
        gen pct_r`r'  = pct_modhigh if region_grp == `r'
        gen diff_r`r' = diff         if region_grp == `r'
    }

    twoway                                                                    ///
        (scatter diff_r1 pct_r1, msymbol(O) mcolor(orange%70)                 ///
            msize(medlarge))                                                  ///
        (scatter diff_r2 pct_r2, msymbol(T) mcolor(forest_green%70)           ///
            msize(medlarge))                                                  ///
        (scatter diff_r3 pct_r3, msymbol(D) mcolor(cranberry%70)              ///
            msize(medlarge))                                                  ///
        (scatter diff_r4 pct_r4, msymbol(S) mcolor(ebblue%70)                 ///
            msize(medlarge))                                                  ///
        (scatter diff_r5 pct_r5, msymbol(O) mcolor(purple%70)                 ///
            msize(medlarge))                                                  ///
        (lfit diff pct_modhigh, lcolor(gs8) lpattern(dash) lwidth(thin))      ///
        ,                                                                     ///
        yline(0, lcolor(gs12) lpattern(solid) lwidth(thin))                   ///
        ytitle("`ytitle_a'", size(medium))                                    ///
        xtitle("Percentage of population with moderate-to-high"               ///
               " water insecurity (IWISE score {&ge} 12)", size(medium))      ///
        ylabel(, angle(0) labsize(small) grid)                                ///
        xlabel(0(10)80, labsize(small) grid)                                  ///
        legend(order(1 "Sub-Saharan Africa"                                   ///
                     2 "Middle East and North Africa"                         ///
                     3 "Asia"                                                 ///
                     4 "Latin America"                                        ///
                     5 "Europe, N. America, Australia"                        ///
                     6 "Linear fit (r = `rtxt'; countries equally weighted)")             ///
               position(3) cols(1) size(small)                                ///
               region(lstyle(none)))                                          ///
        graphregion(color(white)) plotregion(color(white))                    ///
        name(disp_prev_`key', replace)                                        ///
        xsize(12) ysize(7)

    graph export "$out/Figure_`key'_disparity_vs_prevalence_`today'.png",     ///
        width(2400) replace
    graph export "$out/Figure_`key'_disparity_vs_prevalence_`today'.pdf",     ///
        replace
}


*------------------------------------------------------------------------------*
* 10.7 Combined 2x2 figure (one panel per characteristic)
*------------------------------------------------------------------------------*
* Same plotting code as 10.6 but with `nodraw` so we can graph combine. Legend
* is suppressed in panel plots and re-added once on the combined figure.

local subtitles `" "Gender (women vs. men)" "Household income (Q1 vs. Q5)" "Education (primary or less vs. tertiary, 25+)" "Urbanicity (rural vs. urban/peri-urban)" "'

forvalues a = 1/4 {
    local key      : word `a' of `keys'
    local sub_a    : word `a' of `subtitles'

    use "$data/disparity_vs_prevalence_plotdata_`today'.dta", clear
    keep if char_key == "`key'"

    * Middle-dot decimal for the r value shown on the figure (Lancet style).
    local rtxt = subinstr(strtrim(string(`r_`key'', "%4.2f")), ".", "$mdot", .)

    forvalues r = 1/5 {
        gen pct_r`r'  = pct_modhigh if region_grp == `r'
        gen diff_r`r' = diff         if region_grp == `r'
    }

    twoway                                                                    ///
        (scatter diff_r1 pct_r1, msymbol(O) mcolor(orange%70) msize(small))   ///
        (scatter diff_r2 pct_r2, msymbol(T) mcolor(forest_green%70) msize(small)) ///
        (scatter diff_r3 pct_r3, msymbol(D) mcolor(cranberry%70) msize(small)) ///
        (scatter diff_r4 pct_r4, msymbol(S) mcolor(ebblue%70) msize(small))   ///
        (scatter diff_r5 pct_r5, msymbol(O) mcolor(purple%70) msize(small))   ///
        (lfit diff pct_modhigh, lcolor(gs8) lpattern(dash) lwidth(thin))      ///
        ,                                                                     ///
        yline(0, lcolor(gs12) lpattern(solid) lwidth(thin))                   ///
        ytitle("Diff (pp)", size(small))                                      ///
        xtitle("% mod-to-high WI", size(small))                               ///
        ylabel(, angle(0) labsize(vsmall) grid)                               ///
        xlabel(0(20)80, labsize(vsmall) grid)                                 ///
        subtitle("`sub_a'; r = `rtxt'", size(small) justification(left) margin(small))    ///
        legend(off)                                                           ///
        graphregion(color(white)) plotregion(color(white))                    ///
        name(panel_`key', replace) nodraw
}

* Legend-only graph (built from a tiny dummy dataset) so the combined figure
* carries a single, shared legend.
preserve
clear
set obs 6
gen byte g = _n
gen x = .
gen y = .
twoway                                                                    ///
    (scatter y x if g == 1, msymbol(O) mcolor(orange%70) msize(small))    ///
    (scatter y x if g == 2, msymbol(T) mcolor(forest_green%70) msize(small)) ///
    (scatter y x if g == 3, msymbol(D) mcolor(cranberry%70) msize(small)) ///
    (scatter y x if g == 4, msymbol(S) mcolor(ebblue%70) msize(small))    ///
    (scatter y x if g == 5, msymbol(O) mcolor(purple%70) msize(small))    ///
    (line y x if g == 6, lcolor(gs8) lpattern(dash))                      ///
    ,                                                                     ///
    legend(order(1 "Sub-Saharan Africa"                                   ///
                 2 "Middle East and North Africa"                         ///
                 3 "Asia"                                                 ///
                 4 "Latin America"                                        ///
                 5 "Europe, N. America, Australia"                        ///
                 6 "Linear fit")                                          ///
           cols(3) size(small) region(lstyle(none)))                      ///
    yscale(off) xscale(off)                                               ///
    ylabel("", noticks nogrid) xlabel("", noticks nogrid)                 ///
    ytitle("") xtitle("")                                                 ///
    graphregion(color(white)) plotregion(color(white))                    ///
    name(panel_legend, replace) nodraw
restore

graph combine panel_gender panel_income panel_education panel_urbanicity,  ///
    cols(2) rows(2)                                                       ///
    title("Country-level disparity vs. prevalence, by characteristic",    ///
        size(medsmall) justification(center))                             ///
    graphregion(color(white))                                             ///
    ysize(9) xsize(12)                                                    ///
    name(disp_prev_2x2_nolegend, replace) nodraw

graph combine disp_prev_2x2_nolegend panel_legend,                        ///
    cols(1) rows(2)                                                       ///
    imargin(zero)                                                         ///
    graphregion(color(white))                                             ///
    ysize(10) xsize(12)                                                   ///
    name(disp_prev_2x2, replace)

graph export "$out/Figure_disparity_vs_prevalence_2x2_`today'.png",       ///
    width(2400) replace
graph export "$out/Figure_disparity_vs_prevalence_2x2_`today'.pdf", replace


*------------------------------------------------------------------------------*
* 10.8 Reload respondent-level analytic data and report outputs
*------------------------------------------------------------------------------*
use "`analytic_data'", clear

di as txt _newline "Per-axis scatters (PNG + PDF) saved:"
foreach key in gender income education urbanicity {
    di as txt "    $out/Figure_`key'_disparity_vs_prevalence_`today'.png"
}
di as txt _newline "Combined 2x2 figure:"
di as txt "    $out/Figure_disparity_vs_prevalence_2x2_`today'.png"
di as txt _newline "Plot data (one row per country x characteristic):"
di as txt "    $data/disparity_vs_prevalence_plotdata_`today'.dta"

log close dvp

* End of Section 10



*==============================================================================*
* SECTION 11. AIM 5 - CROSS-CHARACTERISTIC DISPARITY OVERVIEW                  *
*                                                                              *
*  Purpose     : Single figure summarizing country-level disparities in        *
*                moderate-to-high water insecurity (IWISE >= 12) across all    *
*                four sociodemographic characteristics. Each characteristic    *
*                occupies one x-axis "slot"; one dot per country per slot,     *
*                colored by the 5-region scheme.                               *
*                                                                              *
*  Y-axis      : Difference (percentage points), high-WI group - low-WI group, *
*                using the same contrast convention as Sections 9 and 10:      *
*                  Gender     = Women - Men                                    *
*                  Income     = Q1 - Q5                                        *
*                  Education  = Primary or less - Tertiary                     *
*                  Urbanicity = Rural - Urban/peri-urban                       *
*                                                                              *
*  X-axis      : Categorical (gender, education, household income,             *
*                urbanicity). Country dots are jittered horizontally within    *
*                each slot so they read as a "swarm" rather than stacking on   *
*                the slot center.                                              *
*                A horizontal line at 0 marks the no-disparity reference.      *
*                                                                              *
*  Inputs      : $data/disparity_vs_prevalence_plotdata_<today>.dta            *
*                (created in Section 10.4; contains one row per country x      *
*                 characteristic with the disparity value).                    *
*                                                                              *
*  Outputs     : $out/Figure_disparity_overview_<today>.png/.pdf               *
*                $data/disparity_overview_plotdata_<today>.dta/.csv            *
*==============================================================================*

clear all
set more off

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")

capture log close _all
log using "$logs/11_aim5_disparity_overview_`today'.smcl", replace name(over11)


*------------------------------------------------------------------------------*
* 11.1 Load combined disparity dataset from Section 10
*------------------------------------------------------------------------------*
use "$data/disparity_vs_prevalence_plotdata_`today'.dta", clear

* Keep only the columns we need
keep row_label region_grp char_key diff
drop if missing(diff)

* Numeric x-position for each characteristic. Slots follow the manuscript's
* figure 3 ordering (gender, education, household income, urbanicity); the
* household-income contrast is stored under char_key == "income".
gen byte char_x = .
replace char_x = 1 if char_key == "gender"
replace char_x = 2 if char_key == "education"
replace char_x = 3 if char_key == "income"
replace char_x = 4 if char_key == "urbanicity"

label define charXL                       ///
    1 "Gender"                            ///
    2 "Education"                         ///
    3 "Household income"                  ///
    4 "Urbanicity",                       ///
    replace
label values char_x charXL
label variable char_x "Sociodemographic characteristic"


*------------------------------------------------------------------------------*
* 11.2 Horizontal jitter for visibility ("swarm" effect)
*------------------------------------------------------------------------------*
* runiform() jitter is reproducible if we set a seed. The 0.30 half-width
* keeps points well within their slot (which is 1 unit wide).
set seed 20260603
gen double char_x_jit = char_x + (runiform() - 0.5) * 0.60

* Re-attach region label (postfile/merge can lose it)
label define regComb                                              ///
    1 "Sub-Saharan Africa"                                        ///
    2 "Middle East and North Africa"                              ///
    3 "Asia"                                                      ///
    4 "Latin America"                                             ///
    5 "Europe, N. America, Australia",                            ///
    replace
label values region_grp regComb


*------------------------------------------------------------------------------*
* 11.3 Region-stratified x/y variables (clean per-region scatter layers)
*------------------------------------------------------------------------------*
forvalues r = 1/5 {
    gen double x_r`r' = char_x_jit if region_grp == `r'
    gen double y_r`r' = diff        if region_grp == `r'
}


*------------------------------------------------------------------------------*
* 11.4 Persist the plotting dataset
*------------------------------------------------------------------------------*
save  "$data/disparity_overview_plotdata_`today'.dta", replace
export delimited "$data/disparity_overview_plotdata_`today'.csv", replace


*------------------------------------------------------------------------------*
* 11.5 Descriptive summaries for the log
*------------------------------------------------------------------------------*
di as result _newline "Summary of country-level disparities (pp), by characteristic:"
tabstat diff, by(char_x) stats(mean median sd min p25 p75 max n) format(%5.1f)

di as txt _newline "Number of countries with positive disparity (high > low) by characteristic:"
foreach k of numlist 1/4 {
    local lbl : label charXL `k'
    quietly count if char_x == `k' & diff > 0 & !missing(diff)
    local n_pos = r(N)
    quietly count if char_x == `k' & !missing(diff)
    local n_tot = r(N)
    di as txt "  `lbl': `n_pos' / `n_tot'"
}


*------------------------------------------------------------------------------*
* 11.6 Build the figure
*------------------------------------------------------------------------------*
* Region colors match Section 10 (and Sections 6-7) for cross-figure
* consistency. 60% opacity preserves overlap legibility in the swarm.

twoway                                                                        ///
    (scatter y_r1 x_r1, msymbol(O) mcolor(orange%60)       msize(small))      ///
    (scatter y_r2 x_r2, msymbol(T) mcolor(forest_green%60) msize(small))      ///
    (scatter y_r3 x_r3, msymbol(D) mcolor(cranberry%60)    msize(small))      ///
    (scatter y_r4 x_r4, msymbol(S) mcolor(ebblue%60)       msize(small))      ///
    (scatter y_r5 x_r5, msymbol(O) mcolor(purple%60)       msize(small))      ///
    ,                                                                         ///
    yline(0, lcolor(gs10) lpattern(dash) lwidth(thin))                        ///
    ytitle("Percentage point difference"                                      ///
           "in moderate-to-high water insecurity",                            ///
        size(small))                                                          ///
    xtitle("")                                                                ///
    xscale(range(0.4 4.6))                                                    ///
    xlabel(1 `" "Gender" "(Women vs. Men)" "'                                 ///
           2 `" "Education" "(Primary or less vs. Tertiary, 25+)" "'          ///
           3 `" "Household income" "(Lowest vs. Highest quintile)" "'         ///
           4 `" "Urbanicity" "(Rural vs. Urban/peri-urban)" "',               ///
        labsize(vsmall) noticks)                                              ///
    ylabel(, angle(0) labsize(small) grid)                                    ///
    legend(order(1 "Sub-Saharan Africa"                                       ///
                 2 "Middle East and North Africa"                             ///
                 3 "Asia"                                                     ///
                 4 "Latin America"                                            ///
                 5 "Europe, N. America, Australia")                           ///
           position(6) ring(1) cols(3) size(small)                            ///
           region(lstyle(none)))                                              ///
    graphregion(color(white) margin(medium))                                  ///
    plotregion(color(white) margin(medium))                                   ///
    name(disp_overview, replace)                                              ///
    xsize(14) ysize(8)

graph export "$out/Figure_disparity_overview_`today'.png", width(2400) replace
graph export "$out/Figure_disparity_overview_`today'.pdf", replace


*------------------------------------------------------------------------------*
* 11.7 Report outputs
*------------------------------------------------------------------------------*
di as txt _newline "Figure saved:"
di as txt "    $out/Figure_disparity_overview_`today'.png"
di as txt "    $out/Figure_disparity_overview_`today'.pdf"
di as txt _newline "Plot data:"
di as txt "    $data/disparity_overview_plotdata_`today'.dta"
di as txt "    $data/disparity_overview_plotdata_`today'.csv"

log close over11

* End of Section 11




*==============================================================================*
* SECTION 12. AIM 3 - MPLUS DATA PREP: MGCFA .dat FILES (71 COUNTRIES)         *
*                                                                              *
*  Purpose : Export the observed-item (unimputed) and single-imputation        *
*            datasets read by the MGCFA models (mplus/IWISE_MGCFA_01-03).      *
*            Five countries with sparse response-category cells (Australia,    *
*            Cambodia, Canada, United Kingdom, Vietnam) are excluded by the    *
*            1-71 mapping below.                                               *
*  Output  : $mplus/iwise_cc_71.dat, $mplus/iwise_imp_71.dat                   *
*==============================================================================*

clear all
set more off
version 17

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/12_mgcfa_dataprep_`today'.smcl", replace name(mgcfaprep)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

*==============================================================================*
* 12.1  Palestine fix
*==============================================================================*
* Drop the unwanted Palestine wave; keep 2022 only. This uses the same
* condition as the existing fix in the master cleaning file:
*     drop if WP5 == 39 & wave == 20.1
* WP5 is the Gallup country code (39 = Palestine) and `wave' tags the wave
* identifier (20.1 = the 2025 Palestine wave being excluded). Applied here on
* the loaded respondent-level data BEFORE either downstream dataset is
* derived, so both the observed-item and single-imputation .dat files
* inherit the restriction.

* Verify the variables exist; if either has been renamed in your local copy
* of the analytic file, this will flag it rather than silently failing.
drop if WP5 == 39 & wave == 20.1



*==============================================================================*
* 12.2  Build 1-71 country index matching the prior configural .inp
*==============================================================================*
* Reproduce the exact 1..71 mapping used in the MGCFA .inp files (mplus/mgcfa/) via
* case-insensitive substring matches against the lowercased country_str
* label. Patterns are unique within the 71-country list. Order of the
* `replace` statements matters where one name is a substring of another
* (e.g., Niger / Nigeria; Mali / Somalia; India / Indonesia; Congo Brz vs
* Congo Kin); those cases are handled explicitly with `!strpos(...)` guards
* or by checking the longer name first.
* Each `replace` is conditioned on `missing(country_mgcfa)' so re-matches
* are impossible.

gen str40 _cn = lower(country_str)
gen byte country_mgcfa = .

replace country_mgcfa = 1  if strpos(_cn, "afghan")    & missing(country_mgcfa)
replace country_mgcfa = 2  if strpos(_cn, "algeria")   & missing(country_mgcfa)
replace country_mgcfa = 3  if strpos(_cn, "argentin")  & missing(country_mgcfa)
replace country_mgcfa = 4  if strpos(_cn, "banglad")   & missing(country_mgcfa)
replace country_mgcfa = 5  if strpos(_cn, "benin")     & missing(country_mgcfa)
replace country_mgcfa = 6  if strpos(_cn, "bolivia")   & missing(country_mgcfa)
replace country_mgcfa = 7  if strpos(_cn, "botswana")  & missing(country_mgcfa)
replace country_mgcfa = 8  if strpos(_cn, "brazil")    & missing(country_mgcfa)
replace country_mgcfa = 9  if strpos(_cn, "burkina")   & missing(country_mgcfa)
replace country_mgcfa = 10 if strpos(_cn, "cameroon")  & missing(country_mgcfa)
replace country_mgcfa = 11 if strpos(_cn, "chad")      & missing(country_mgcfa)
replace country_mgcfa = 12 if strpos(_cn, "chile")     & missing(country_mgcfa)
replace country_mgcfa = 13 if strpos(_cn, "china")     & missing(country_mgcfa)
replace country_mgcfa = 14 if strpos(_cn, "colombia")  & missing(country_mgcfa)
replace country_mgcfa = 15 if strpos(_cn, "comoros")   & missing(country_mgcfa)

* Two Congos - match the more specific one first (DRC / Kinshasa).
replace country_mgcfa = 17 if (strpos(_cn, "democratic republic") ///
                              | strpos(_cn, "congo, dem")         ///
                              | strpos(_cn, "kinshasa")           ///
                              | strpos(_cn, "dr congo")           ///
                              | strpos(_cn, "drc"))               ///
                              & missing(country_mgcfa)
replace country_mgcfa = 16 if (strpos(_cn, "congo")               ///
                              | strpos(_cn, "brazzaville"))       ///
                              & missing(country_mgcfa)

replace country_mgcfa = 18 if (strpos(_cn, "dominican")           ///
                              | strpos(_cn, "domin rep"))         ///
                              & missing(country_mgcfa)
replace country_mgcfa = 19 if strpos(_cn, "egypt")     & missing(country_mgcfa)
replace country_mgcfa = 20 if strpos(_cn, "salvador")  & missing(country_mgcfa)
replace country_mgcfa = 21 if strpos(_cn, "ethiopia")  & missing(country_mgcfa)
replace country_mgcfa = 22 if strpos(_cn, "gabon")     & missing(country_mgcfa)
replace country_mgcfa = 23 if strpos(_cn, "gambia")    & missing(country_mgcfa)
replace country_mgcfa = 24 if strpos(_cn, "ghana")     & missing(country_mgcfa)
replace country_mgcfa = 25 if strpos(_cn, "greece")    & missing(country_mgcfa)
replace country_mgcfa = 26 if strpos(_cn, "guatem")    & missing(country_mgcfa)
replace country_mgcfa = 27 if strpos(_cn, "guinea")    & missing(country_mgcfa)
replace country_mgcfa = 28 if strpos(_cn, "honduras")  & missing(country_mgcfa)
replace country_mgcfa = 29 if strpos(_cn, "india")     & !strpos(_cn, "indones") ///
                              & missing(country_mgcfa)
replace country_mgcfa = 30 if strpos(_cn, "indones")   & missing(country_mgcfa)
replace country_mgcfa = 31 if strpos(_cn, "iraq")      & missing(country_mgcfa)
replace country_mgcfa = 32 if strpos(_cn, "israel")    & missing(country_mgcfa)
replace country_mgcfa = 33 if (strpos(_cn, "ivory")    | strpos(_cn, "ivoire") ///
                              | strpos(_cn, "cote d")) & missing(country_mgcfa)
replace country_mgcfa = 34 if strpos(_cn, "jamaica")   & missing(country_mgcfa)
replace country_mgcfa = 35 if strpos(_cn, "kenya")     & missing(country_mgcfa)
replace country_mgcfa = 36 if (strpos(_cn, "laos") | strpos(_cn, "lao pdr")) & missing(country_mgcfa)
replace country_mgcfa = 37 if strpos(_cn, "lebanon")   & missing(country_mgcfa)
replace country_mgcfa = 38 if strpos(_cn, "liberia")   & missing(country_mgcfa)
replace country_mgcfa = 39 if strpos(_cn, "libya")     & missing(country_mgcfa)
replace country_mgcfa = 40 if strpos(_cn, "madagas")   & missing(country_mgcfa)
replace country_mgcfa = 41 if strpos(_cn, "malawi")    & missing(country_mgcfa)
replace country_mgcfa = 42 if strpos(_cn, "mali")      & !strpos(_cn, "somali") ///
                              & missing(country_mgcfa)
replace country_mgcfa = 43 if strpos(_cn, "mauritan")  & missing(country_mgcfa)
replace country_mgcfa = 44 if strpos(_cn, "mauritiu")  & missing(country_mgcfa)
replace country_mgcfa = 45 if strpos(_cn, "morocco")   & missing(country_mgcfa)
replace country_mgcfa = 46 if strpos(_cn, "mozamb")    & missing(country_mgcfa)
replace country_mgcfa = 47 if strpos(_cn, "myanmar")   & missing(country_mgcfa)
replace country_mgcfa = 48 if strpos(_cn, "namibia")   & missing(country_mgcfa)
replace country_mgcfa = 49 if strpos(_cn, "niger")     & !strpos(_cn, "nigeria") ///
                              & missing(country_mgcfa)
replace country_mgcfa = 50 if strpos(_cn, "nigeria")   & missing(country_mgcfa)
replace country_mgcfa = 51 if strpos(_cn, "pakistan")  & missing(country_mgcfa)
replace country_mgcfa = 52 if (strpos(_cn, "palestin") | strpos(_cn, "west bank")) & missing(country_mgcfa)
replace country_mgcfa = 53 if strpos(_cn, "panama")    & missing(country_mgcfa)
replace country_mgcfa = 54 if strpos(_cn, "peru")      & missing(country_mgcfa)
replace country_mgcfa = 55 if strpos(_cn, "philippi")  & missing(country_mgcfa)
replace country_mgcfa = 56 if strpos(_cn, "russia")    & missing(country_mgcfa)
replace country_mgcfa = 57 if strpos(_cn, "senegal")   & missing(country_mgcfa)
replace country_mgcfa = 58 if strpos(_cn, "sierra")    & missing(country_mgcfa)
replace country_mgcfa = 59 if strpos(_cn, "somalia")   & missing(country_mgcfa)
replace country_mgcfa = 60 if (strpos(_cn, "south afr") | strpos(_cn, "southafr")) ///
                              & missing(country_mgcfa)
replace country_mgcfa = 61 if (strpos(_cn, "sri lanka") | strpos(_cn, "srilanka")) ///
                              & missing(country_mgcfa)
replace country_mgcfa = 62 if strpos(_cn, "tanzania")  & missing(country_mgcfa)
replace country_mgcfa = 63 if strpos(_cn, "togo")      & missing(country_mgcfa)
replace country_mgcfa = 64 if strpos(_cn, "tunisia")   & missing(country_mgcfa)
replace country_mgcfa = 65 if strpos(_cn, "uganda")    & missing(country_mgcfa)
replace country_mgcfa = 66 if strpos(_cn, "ukraine")   & missing(country_mgcfa)
replace country_mgcfa = 67 if (strpos(_cn, "united states") | _cn == "us" ///
                              | strpos(_cn, "u.s.")  | strpos(_cn, "u.s.a")) ///
                              & missing(country_mgcfa)
replace country_mgcfa = 68 if strpos(_cn, "uruguay")   & missing(country_mgcfa)
replace country_mgcfa = 69 if strpos(_cn, "venezuel")  & missing(country_mgcfa)
replace country_mgcfa = 70 if strpos(_cn, "zambia")    & missing(country_mgcfa)
replace country_mgcfa = 71 if strpos(_cn, "zimbabwe")  & missing(country_mgcfa)

label define mgcfaL ///
    1 "Afghan"   2 "Algeria"  3 "Argentin" 4 "Banglade" 5 "Benin"    ///
    6 "Bolivia"  7 "Botswana" 8 "Brazil"   9 "BurkinaF" 10 "Cameroon" ///
    11 "Chad"    12 "Chile"   13 "China"   14 "Colombia" 15 "Comoros" ///
    16 "CongoBrz" 17 "CongoKin" 18 "DominRep" 19 "Egypt" 20 "ElSalvad" ///
    21 "Ethiopia" 22 "Gabon"  23 "Gambia"  24 "Ghana"   25 "Greece"   ///
    26 "Guatemal" 27 "Guinea" 28 "Honduras" 29 "India"  30 "Indonesi" ///
    31 "Iraq"    32 "Israel"  33 "IvoryCst" 34 "Jamaica" 35 "Kenya"   ///
    36 "Laos"    37 "Lebanon" 38 "Liberia" 39 "Libya"   40 "Madagasc" ///
    41 "Malawi"  42 "Mali"    43 "Mauritan" 44 "Mauritiu" 45 "Morocco" ///
    46 "Mozambiq" 47 "Myanmar" 48 "Namibia" 49 "Niger"  50 "Nigeria"  ///
    51 "Pakistan" 52 "Palestin" 53 "Panama" 54 "Peru"   55 "Philippi" ///
    56 "Russia"  57 "Senegal" 58 "SierraLe" 59 "Somalia" 60 "SouthAfr" ///
    61 "SriLanka" 62 "Tanzania" 63 "Togo"  64 "Tunisia" 65 "Uganda"   ///
    66 "Ukraine" 67 "US"      68 "Uruguay" 69 "Venezuel" 70 "Zambia"  ///
    71 "Zimbabwe", replace
label values country_mgcfa mgcfaL

drop _cn


*------------------------------------------------------------------------------*
* 12.2b  Print the mapping for verification
*------------------------------------------------------------------------------*
di as result _newline "===== Country index mapping (prior 1-71 .inp scheme) ====="
preserve
keep country country_str country_mgcfa
duplicates drop country country_str country_mgcfa, force
sort country_mgcfa country_str
di as txt "Matched countries (Stata label -> MGCFA index):"
list country_str country_mgcfa if !missing(country_mgcfa), noobs abbrev(35) sep(0)

quietly count if missing(country_mgcfa)
local n_unmatched = r(N)
if `n_unmatched' > 0 {
    di as err _newline "Countries in data with NO MGCFA index (will be dropped):"
    list country_str if missing(country_mgcfa), noobs abbrev(35) sep(0)
}
else {
    di as txt _newline "All in-data countries received an MGCFA index."
}

* Check that all 71 prior indices are represented
di as txt _newline "Prior 1-71 indices NOT seen in current data (potentially dropped):"
forvalues k = 1/71 {
    quietly count if country_mgcfa == `k'
    if r(N) == 0 {
        local nm : label mgcfaL `k'
        di as err "  Missing: `k' = `nm'"
    }
}
restore


*------------------------------------------------------------------------------*
* 12.2c  Restrict to the 71 mapped countries
*------------------------------------------------------------------------------*
keep if !missing(country_mgcfa)

quietly levelsof country_mgcfa, local(idxlist) clean
local n_in_data : word count `idxlist'
di as txt _newline "Distinct MGCFA-indexed countries in data: `n_in_data' (expected 71)"
if `n_in_data' != 71 {
    di as err "*** WARNING: country count is not 71. Review mapping above before exporting. ***"
}


*==============================================================================*
* 12.3  Dataset A: OBSERVED ITEMS (UNIMPUTED)
*    Use iw1..iw12 exactly as recorded, with missing responses written as 999.
*    Mplus declares 999 as MISSING, so estimation keeps every respondent with
*    at least one observed item - the observed-item (unimputed) sensitivity
*    sample reported in the paper (n=85,119 across the 71 MGCFA countries).
*    The historical "cc" file suffix is kept so the released .inp files run
*    unchanged.
*==============================================================================*
preserve

di as result _newline "===== Dataset A: observed items (unimputed) check ====="

* Sanity: confirm iw1..iw12 are integer 0..3 (or missing).
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    quietly count if !missing(`v') & !inlist(`v', 0, 1, 2, 3)
    if r(N) > 0 {
        di as err "  `v': `r(N)' values outside {0,1,2,3} - INVESTIGATE"
    }
}

* Country x item presence check: each (country, item) must contain at least
* one observation at each of the 4 levels {0,1,2,3}.
local empty_count = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    forvalues lev = 0/3 {
        quietly bysort country_mgcfa: egen byte _max = max(`v' == `lev')
        quietly levelsof country_mgcfa if _max == 0, local(empty_ctry) clean
        if "`empty_ctry'" != "" {
            foreach cc of local empty_ctry {
                local cname : label mgcfaL `cc'
                di as err "  EMPTY CELL (obs): `v' level `lev' missing in " ///
                          "country `cc' (`cname')"
                local empty_count = `empty_count' + 1
            }
        }
        drop _max
    }
}
if `empty_count' == 0 {
    di as txt _newline "  Observed items: all `n_in_data' countries x 12 items x 4 " ///
                      "levels populated (no empty cells)."
}
else {
    di as err _newline "  Observed items: `empty_count' empty country-item-level cells. " ///
                      "See above."
}

* Build the export columns
keep country_mgcfa weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12
order country_mgcfa weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12

* Recode missing to 999 for items
foreach v of varlist iw1-iw12 {
    replace `v' = 999 if missing(`v')
}
* Defensive: weight and stratum should never be missing - flag and replace.
foreach v of varlist weight stratum {
    quietly count if missing(`v')
    if r(N) > 0 di as err "  WARNING: `r(N)' missing values in `v' replaced with 999."
    replace `v' = 999 if missing(`v')
}

* Write space-delimited, no header. file write gives byte-precise format
* control (avoids leading-space padding from `export delimited').
tempname mh
file open `mh' using "$mplus/iwise_cc_71.dat", write replace text
forvalues i = 1/`=_N' {
    file write `mh' (country_mgcfa[`i']) " "
    file write `mh' %14.10f (weight[`i']) " "
    file write `mh' (stratum[`i'])
    forvalues k = 1/12 {
        file write `mh' " " (iw`k'[`i'])
    }
    file write `mh' _n
}
file close `mh'
di as txt _newline "  Wrote $mplus/iwise_cc_71.dat (`=_N' rows)"
restore


*==============================================================================*
* 12.4  Dataset B: SINGLE-IMPUTATION
*    Use iwise_*_imp variables (item-level imputed for respondents missing <4
*    of 12 items). Re-map to iw1..iw12 column positions, check, export.
*==============================================================================*
preserve

di as result _newline "===== Dataset B: SINGLE-IMPUTATION check ====="

* Free the iw1-iw12 names so we can rename the imputed series into them.
drop iw1-iw12

rename iwise_worry_imp     iw1
rename iwise_interrupt_imp iw2
rename iwise_clothes_imp   iw3
rename iwise_plans_imp     iw4
rename iwise_food_imp      iw5
rename iwise_hands_imp     iw6
rename iwise_body_imp      iw7
rename iwise_drink_imp     iw8
rename iwise_angry_imp     iw9
rename iwise_sleep_imp     iw10
rename iwise_none_imp      iw11
rename iwise_shame_imp     iw12

* Sanity: imputed values must be integer 0..3 (or missing for respondents
* missing too many items to impute).
local total_bad = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    quietly count if !missing(`v') & !inlist(`v', 0, 1, 2, 3)
    local nbad = r(N)
    if `nbad' > 0 {
        di as err "  `v' (imputed): `nbad' values outside {0,1,2,3} - INVESTIGATE"
        local total_bad = `total_bad' + `nbad'
    }
    quietly count if !missing(`v') & `v' != int(`v')
    if r(N) > 0 {
        di as err "  `v' (imputed): `r(N)' non-integer values - INVESTIGATE"
        local total_bad = `total_bad' + r(N)
    }
}
if `total_bad' == 0 {
    di as txt "  All non-missing imputed iw1..iw12 values are integer codes in {0,1,2,3}."
}

* Country x item presence check
local empty_count = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    forvalues lev = 0/3 {
        quietly bysort country_mgcfa: egen byte _max = max(`v' == `lev')
        quietly levelsof country_mgcfa if _max == 0, local(empty_ctry) clean
        if "`empty_ctry'" != "" {
            foreach cc of local empty_ctry {
                local cname : label mgcfaL `cc'
                di as err "  EMPTY CELL (imp): `v' level `lev' missing in " ///
                          "country `cc' (`cname')"
                local empty_count = `empty_count' + 1
            }
        }
        drop _max
    }
}
if `empty_count' == 0 {
    di as txt _newline "  Imputed: all `n_in_data' countries x 12 items x 4 " ///
                      "levels populated (no empty cells)."
}
else {
    di as err _newline "  Imputed: `empty_count' empty country-item-level cells. See above."
}

* Build export columns
keep country_mgcfa weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12
order country_mgcfa weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12

foreach v of varlist iw1-iw12 {
    replace `v' = 999 if missing(`v')
}
foreach v of varlist weight stratum {
    quietly count if missing(`v')
    if r(N) > 0 di as err "  WARNING: `r(N)' missing values in `v' replaced with 999."
    replace `v' = 999 if missing(`v')
}

tempname mh2
file open `mh2' using "$mplus/iwise_imp_71.dat", write replace text
forvalues i = 1/`=_N' {
    file write `mh2' (country_mgcfa[`i']) " "
    file write `mh2' %14.10f (weight[`i']) " "
    file write `mh2' (stratum[`i'])
    forvalues k = 1/12 {
        file write `mh2' " " (iw`k'[`i'])
    }
    file write `mh2' _n
}
file close `mh2'
di as txt _newline "  Wrote $mplus/iwise_imp_71.dat (`=_N' rows)"
restore


*==============================================================================*
* 12.5  Summary
*==============================================================================*
di as result _newline "===== Data prep complete ====="
di as txt "Files for the Mplus MGCFA models in mplus/mgcfa/ (the _cc .inp files"
di as txt "read the observed-item dataset; the _imp .inp files read the imputed one):"
di as txt "    $mplus/iwise_cc_71.dat"
di as txt "    $mplus/iwise_imp_71.dat"
di as txt _newline "Review checklist before running the .inp files:"
di as txt "  1. The country mapping printout shows 71 matched countries and 0 unmatched."
di as txt "  2. Each dataset's country x item presence report shows 0 empty cells."
di as txt "  3. The Palestine post-fix tabulation shows 2022 only (no 2025)."

log close mgcfaprep

* End of Section 12


*==============================================================================*
* SECTION 13. AIM 3 - MPLUS DATA PREP: ALIGNMENT .dat FILES (76 COUNTRIES)     *
*                                                                              *
*  Purpose : Export the observed-item (unimputed) and single-imputation        *
*            datasets read by the alignment models (mplus/IWISE_Alignment_01   *
*            and _02). All 76 countries are included; slots 1-71 match the     *
*            MGCFA mapping and 72-76 add Australia, Cambodia, Canada, United   *
*            Kingdom, Vietnam.                                                 *
*  Output  : $mplus/iwise_cc_76.dat, $mplus/iwise_imp_76.dat                   *
*==============================================================================*

clear all
set more off
version 17

local today : display %tdCCYY!_NN!_DD daily("`c(current_date)'", "DMY")
local data_date "$data_date"

capture log close _all
log using "$logs/13_alignment_dataprep_`today'.smcl", replace name(aligndp)

use "$data/IWISE_022026_analytic_`data_date'.dta", clear

*==============================================================================*
* 13.1  Palestine fix (drop the 2025 Palestine wave; keep 2022 only)
*==============================================================================*
* Same condition as the existing fix in 00_master Section 1 and the prior
* 12_mgcfa_dataprep.do. Applied here so both the observed-item (cc) and
* imputed (imp) downstream datasets inherit the restriction.

drop if WP5 == 39 & wave == 20.1


*==============================================================================*
* 13.2  Build 1-76 country index
*==============================================================================*
* Slots 1..71 reuse the prior MGCFA mapping verbatim; slots 72..76 add the
* five countries that were excluded from the prior MGCFA in alphabetical
* order (Australia, Cambodia, Canada, United Kingdom, Vietnam).
* Order of the `replace` statements matters where one name is a substring of
* another; those cases are handled with `!strpos(...)` guards or by checking
* the more specific name first. Each `replace` is conditioned on
* `missing(country_align)' so re-matches are impossible.

gen str40 _cn = lower(country_str)
gen byte country_align = .

* ---- Slots 1..71: identical to the prior MGCFA mapping ---------------------*
replace country_align = 1  if strpos(_cn, "afghan")    & missing(country_align)
replace country_align = 2  if strpos(_cn, "algeria")   & missing(country_align)
replace country_align = 3  if strpos(_cn, "argentin")  & missing(country_align)
replace country_align = 4  if strpos(_cn, "banglad")   & missing(country_align)
replace country_align = 5  if strpos(_cn, "benin")     & missing(country_align)
replace country_align = 6  if strpos(_cn, "bolivia")   & missing(country_align)
replace country_align = 7  if strpos(_cn, "botswana")  & missing(country_align)
replace country_align = 8  if strpos(_cn, "brazil")    & missing(country_align)
replace country_align = 9  if strpos(_cn, "burkina")   & missing(country_align)
replace country_align = 10 if strpos(_cn, "cameroon")  & missing(country_align)
replace country_align = 11 if strpos(_cn, "chad")      & missing(country_align)
replace country_align = 12 if strpos(_cn, "chile")     & missing(country_align)
replace country_align = 13 if strpos(_cn, "china")     & missing(country_align)
replace country_align = 14 if strpos(_cn, "colombia")  & missing(country_align)
replace country_align = 15 if strpos(_cn, "comoros")   & missing(country_align)

* Two Congos - match the more specific one first (DRC / Kinshasa).
replace country_align = 17 if (strpos(_cn, "democratic republic") ///
                              | strpos(_cn, "congo, dem")         ///
                              | strpos(_cn, "kinshasa")           ///
                              | strpos(_cn, "dr congo")           ///
                              | strpos(_cn, "drc"))               ///
                              & missing(country_align)
replace country_align = 16 if (strpos(_cn, "congo")               ///
                              | strpos(_cn, "brazzaville"))       ///
                              & missing(country_align)

replace country_align = 18 if (strpos(_cn, "dominican")           ///
                              | strpos(_cn, "domin rep"))         ///
                              & missing(country_align)
replace country_align = 19 if strpos(_cn, "egypt")     & missing(country_align)
replace country_align = 20 if strpos(_cn, "salvador")  & missing(country_align)
replace country_align = 21 if strpos(_cn, "ethiopia")  & missing(country_align)
replace country_align = 22 if strpos(_cn, "gabon")     & missing(country_align)
replace country_align = 23 if strpos(_cn, "gambia")    & missing(country_align)
replace country_align = 24 if strpos(_cn, "ghana")     & missing(country_align)
replace country_align = 25 if strpos(_cn, "greece")    & missing(country_align)
replace country_align = 26 if strpos(_cn, "guatem")    & missing(country_align)
replace country_align = 27 if strpos(_cn, "guinea")    & missing(country_align)
replace country_align = 28 if strpos(_cn, "honduras")  & missing(country_align)
replace country_align = 29 if strpos(_cn, "india")     & !strpos(_cn, "indones") ///
                              & missing(country_align)
replace country_align = 30 if strpos(_cn, "indones")   & missing(country_align)
replace country_align = 31 if strpos(_cn, "iraq")      & missing(country_align)
replace country_align = 32 if strpos(_cn, "israel")    & missing(country_align)
replace country_align = 33 if (strpos(_cn, "ivory")    | strpos(_cn, "ivoire") ///
                              | strpos(_cn, "cote d")) & missing(country_align)
replace country_align = 34 if strpos(_cn, "jamaica")   & missing(country_align)
replace country_align = 35 if strpos(_cn, "kenya")     & missing(country_align)
replace country_align = 36 if (strpos(_cn, "laos") | strpos(_cn, "lao pdr")) & missing(country_align)
replace country_align = 37 if strpos(_cn, "lebanon")   & missing(country_align)
replace country_align = 38 if strpos(_cn, "liberia")   & missing(country_align)
replace country_align = 39 if strpos(_cn, "libya")     & missing(country_align)
replace country_align = 40 if strpos(_cn, "madagas")   & missing(country_align)
replace country_align = 41 if strpos(_cn, "malawi")    & missing(country_align)
replace country_align = 42 if strpos(_cn, "mali")      & !strpos(_cn, "somali") ///
                              & missing(country_align)
replace country_align = 43 if strpos(_cn, "mauritan")  & missing(country_align)
replace country_align = 44 if strpos(_cn, "mauritiu")  & missing(country_align)
replace country_align = 45 if strpos(_cn, "morocco")   & missing(country_align)
replace country_align = 46 if strpos(_cn, "mozamb")    & missing(country_align)
replace country_align = 47 if strpos(_cn, "myanmar")   & missing(country_align)
replace country_align = 48 if strpos(_cn, "namibia")   & missing(country_align)
replace country_align = 49 if strpos(_cn, "niger")     & !strpos(_cn, "nigeria") ///
                              & missing(country_align)
replace country_align = 50 if strpos(_cn, "nigeria")   & missing(country_align)
replace country_align = 51 if strpos(_cn, "pakistan")  & missing(country_align)
replace country_align = 52 if (strpos(_cn, "palestin") | strpos(_cn, "west bank")) & missing(country_align)
replace country_align = 53 if strpos(_cn, "panama")    & missing(country_align)
replace country_align = 54 if strpos(_cn, "peru")      & missing(country_align)
replace country_align = 55 if strpos(_cn, "philippi")  & missing(country_align)
replace country_align = 56 if strpos(_cn, "russia")    & missing(country_align)
replace country_align = 57 if strpos(_cn, "senegal")   & missing(country_align)
replace country_align = 58 if strpos(_cn, "sierra")    & missing(country_align)
replace country_align = 59 if strpos(_cn, "somalia")   & missing(country_align)
replace country_align = 60 if (strpos(_cn, "south afr") | strpos(_cn, "southafr")) ///
                              & missing(country_align)
replace country_align = 61 if (strpos(_cn, "sri lanka") | strpos(_cn, "srilanka")) ///
                              & missing(country_align)
replace country_align = 62 if strpos(_cn, "tanzania")  & missing(country_align)
replace country_align = 63 if strpos(_cn, "togo")      & missing(country_align)
replace country_align = 64 if strpos(_cn, "tunisia")   & missing(country_align)
replace country_align = 65 if strpos(_cn, "uganda")    & missing(country_align)
replace country_align = 66 if strpos(_cn, "ukraine")   & missing(country_align)
replace country_align = 67 if (strpos(_cn, "united states") | _cn == "us" ///
                              | strpos(_cn, "u.s.")  | strpos(_cn, "u.s.a")) ///
                              & missing(country_align)
replace country_align = 68 if strpos(_cn, "uruguay")   & missing(country_align)
replace country_align = 69 if strpos(_cn, "venezuel")  & missing(country_align)
replace country_align = 70 if strpos(_cn, "zambia")    & missing(country_align)
replace country_align = 71 if strpos(_cn, "zimbabwe")  & missing(country_align)

* ---- Slots 72..76: five countries added for the alignment-method runs ------*
replace country_align = 72 if strpos(_cn, "australi")  & missing(country_align)
replace country_align = 73 if strpos(_cn, "cambodia")  & missing(country_align)
replace country_align = 74 if strpos(_cn, "canada")    & missing(country_align)
replace country_align = 75 if (strpos(_cn, "united kingdom") | _cn == "uk"        ///
                              | strpos(_cn, "u.k."))                              ///
                              & missing(country_align)
replace country_align = 76 if (strpos(_cn, "vietnam") | strpos(_cn, "viet nam")) & missing(country_align)

label define alignL ///
    1  "Afghan"    2  "Algeria"  3  "Argentin" 4  "Banglade" 5  "Benin"    ///
    6  "Bolivia"   7  "Botswana" 8  "Brazil"   9  "BurkinaF" 10 "Cameroon" ///
    11 "Chad"      12 "Chile"    13 "China"    14 "Colombia" 15 "Comoros"  ///
    16 "CongoBrz"  17 "CongoKin" 18 "DominRep" 19 "Egypt"    20 "ElSalvad" ///
    21 "Ethiopia"  22 "Gabon"    23 "Gambia"   24 "Ghana"    25 "Greece"   ///
    26 "Guatemal"  27 "Guinea"   28 "Honduras" 29 "India"    30 "Indonesi" ///
    31 "Iraq"      32 "Israel"   33 "IvoryCst" 34 "Jamaica"  35 "Kenya"    ///
    36 "Laos"      37 "Lebanon"  38 "Liberia"  39 "Libya"    40 "Madagasc" ///
    41 "Malawi"    42 "Mali"     43 "Mauritan" 44 "Mauritiu" 45 "Morocco"  ///
    46 "Mozambiq"  47 "Myanmar"  48 "Namibia"  49 "Niger"    50 "Nigeria"  ///
    51 "Pakistan"  52 "Palestin" 53 "Panama"   54 "Peru"     55 "Philippi" ///
    56 "Russia"    57 "Senegal"  58 "SierraLe" 59 "Somalia"  60 "SouthAfr" ///
    61 "SriLanka"  62 "Tanzania" 63 "Togo"     64 "Tunisia"  65 "Uganda"   ///
    66 "Ukraine"   67 "US"       68 "Uruguay"  69 "Venezuel" 70 "Zambia"   ///
    71 "Zimbabwe"  72 "Australi" 73 "Cambodia" 74 "Canada"   75 "UK"       ///
    76 "Vietnam", replace
label values country_align alignL

drop _cn


*------------------------------------------------------------------------------*
* 13.2b  Print the mapping for verification
*------------------------------------------------------------------------------*
di as result _newline "===== Country index mapping (1-76 alignment scheme) ====="
preserve
keep country country_str country_align
duplicates drop country country_str country_align, force
sort country_align country_str
di as txt "Matched countries (Stata label -> alignment index):"
list country_str country_align if !missing(country_align), noobs abbrev(35) sep(0)

quietly count if missing(country_align)
local n_unmatched = r(N)
if `n_unmatched' > 0 {
    di as err _newline "Countries in data with NO alignment index (will be dropped):"
    list country_str if missing(country_align), noobs abbrev(35) sep(0)
}
else {
    di as txt _newline "All in-data countries received an alignment index."
}

* Check that all 76 expected indices are represented
di as txt _newline "Expected 1-76 indices NOT seen in current data:"
local n_missing_idx = 0
forvalues k = 1/76 {
    quietly count if country_align == `k'
    if r(N) == 0 {
        local nm : label alignL `k'
        di as err "  Missing: `k' = `nm'"
        local n_missing_idx = `n_missing_idx' + 1
    }
}
if `n_missing_idx' == 0 di as txt "  (none)"
restore


*------------------------------------------------------------------------------*
* 13.2c  Restrict to the mapped (1..76) countries
*------------------------------------------------------------------------------*
keep if !missing(country_align)

quietly levelsof country_align, local(idxlist) clean
local n_in_data : word count `idxlist'
di as txt _newline "Distinct alignment-indexed countries in data: `n_in_data' (expected 76)"
if `n_in_data' != 76 {
    di as err "*** WARNING: country count is not 76. Review mapping above before exporting. ***"
}


*==============================================================================*
* 13.3  Dataset A: OBSERVED ITEMS (UNIMPUTED), 76 countries
*    As in Section 12.3: observed responses with missing written as 999, which
*    Mplus declares MISSING - the observed-item (unimputed) sensitivity sample
*    for the alignment models (n=90,144 across all 76 countries). The "cc"
*    file suffix is historical.
*==============================================================================*
preserve

di as result _newline "===== Dataset A (76-country): observed items (unimputed) check ====="

* Sanity: confirm iw1..iw12 are integer 0..3 (or missing).
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    quietly count if !missing(`v') & !inlist(`v', 0, 1, 2, 3)
    if r(N) > 0 {
        di as err "  `v': `r(N)' values outside {0,1,2,3} - INVESTIGATE"
    }
}

* Country x item presence check: each (country, item) must contain at least
* one observation at each of the 4 levels {0,1,2,3}. Empty cells are far less
* problematic in alignment than in MGCFA (alignment tolerates partial
* non-invariance by design), but we report them for transparency.
local empty_count = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    forvalues lev = 0/3 {
        quietly bysort country_align: egen byte _max = max(`v' == `lev')
        quietly levelsof country_align if _max == 0, local(empty_ctry) clean
        if "`empty_ctry'" != "" {
            foreach cc of local empty_ctry {
                local cname : label alignL `cc'
                di as err "  EMPTY CELL (obs): `v' level `lev' missing in " ///
                          "country `cc' (`cname')"
                local empty_count = `empty_count' + 1
            }
        }
        drop _max
    }
}
if `empty_count' == 0 {
    di as txt _newline "  Observed items (76): all `n_in_data' countries x 12 items x 4 " ///
                      "levels populated (no empty cells)."
}
else {
    di as err _newline "  Observed items (76): `empty_count' empty country-item-level cells. " ///
                      "These are tolerated by the alignment method (Asparouhov & Muthen, 2014)."
}

* Build the export columns
keep country_align weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12
order country_align weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12

* Recode missing to 999
foreach v of varlist iw1-iw12 {
    replace `v' = 999 if missing(`v')
}
foreach v of varlist weight stratum {
    quietly count if missing(`v')
    if r(N) > 0 di as err "  WARNING: `r(N)' missing values in `v' replaced with 999."
    replace `v' = 999 if missing(`v')
}

* Write space-delimited, no header. file write gives byte-precise format
* control (avoids leading-space padding from `export delimited').
tempname mh
file open `mh' using "$mplus/iwise_cc_76.dat", write replace text
forvalues i = 1/`=_N' {
    file write `mh' (country_align[`i']) " "
    file write `mh' %14.10f (weight[`i']) " "
    file write `mh' (stratum[`i'])
    forvalues k = 1/12 {
        file write `mh' " " (iw`k'[`i'])
    }
    file write `mh' _n
}
file close `mh'
di as txt _newline "  Wrote $mplus/iwise_cc_76.dat (`=_N' rows)"
restore


*==============================================================================*
* 13.4  Dataset B: SINGLE-IMPUTATION (76-country)
*    Use iwise_*_imp from the analytic file (item-level imputed for
*    respondents missing <4 of 12 items). Re-map to iw1..iw12 column
*    positions, check, export.
*==============================================================================*
preserve

di as result _newline "===== Dataset B (76-country): SINGLE-IMPUTATION check ====="

* Free the iw1-iw12 names so we can rename the imputed series into them.
drop iw1-iw12

rename iwise_worry_imp     iw1
rename iwise_interrupt_imp iw2
rename iwise_clothes_imp   iw3
rename iwise_plans_imp     iw4
rename iwise_food_imp      iw5
rename iwise_hands_imp     iw6
rename iwise_body_imp      iw7
rename iwise_drink_imp     iw8
rename iwise_angry_imp     iw9
rename iwise_sleep_imp     iw10
rename iwise_none_imp      iw11
rename iwise_shame_imp     iw12

* Sanity: imputed values must be integer 0..3 (or missing for respondents
* missing too many items to impute).
local total_bad = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    quietly count if !missing(`v') & !inlist(`v', 0, 1, 2, 3)
    local nbad = r(N)
    if `nbad' > 0 {
        di as err "  `v' (imputed): `nbad' values outside {0,1,2,3} - INVESTIGATE"
        local total_bad = `total_bad' + `nbad'
    }
    quietly count if !missing(`v') & `v' != int(`v')
    if r(N) > 0 {
        di as err "  `v' (imputed): `r(N)' non-integer values - INVESTIGATE"
        local total_bad = `total_bad' + r(N)
    }
}
if `total_bad' == 0 {
    di as txt "  All non-missing imputed iw1..iw12 values are integer codes in {0,1,2,3}."
}

* Country x item presence check
local empty_count = 0
foreach v of varlist iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12 {
    forvalues lev = 0/3 {
        quietly bysort country_align: egen byte _max = max(`v' == `lev')
        quietly levelsof country_align if _max == 0, local(empty_ctry) clean
        if "`empty_ctry'" != "" {
            foreach cc of local empty_ctry {
                local cname : label alignL `cc'
                di as err "  EMPTY CELL (imp): `v' level `lev' missing in " ///
                          "country `cc' (`cname')"
                local empty_count = `empty_count' + 1
            }
        }
        drop _max
    }
}
if `empty_count' == 0 {
    di as txt _newline "  Imputed (76): all `n_in_data' countries x 12 items x 4 " ///
                      "levels populated (no empty cells)."
}
else {
    di as err _newline "  Imputed (76): `empty_count' empty country-item-level cells. " ///
                      "These are tolerated by the alignment method."
}

* Build export columns
keep country_align weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12
order country_align weight stratum iw1 iw2 iw3 iw4 iw5 iw6 iw7 iw8 iw9 iw10 iw11 iw12

foreach v of varlist iw1-iw12 {
    replace `v' = 999 if missing(`v')
}
foreach v of varlist weight stratum {
    quietly count if missing(`v')
    if r(N) > 0 di as err "  WARNING: `r(N)' missing values in `v' replaced with 999."
    replace `v' = 999 if missing(`v')
}

tempname mh2
file open `mh2' using "$mplus/iwise_imp_76.dat", write replace text
forvalues i = 1/`=_N' {
    file write `mh2' (country_align[`i']) " "
    file write `mh2' %14.10f (weight[`i']) " "
    file write `mh2' (stratum[`i'])
    forvalues k = 1/12 {
        file write `mh2' " " (iw`k'[`i'])
    }
    file write `mh2' _n
}
file close `mh2'
di as txt _newline "  Wrote $mplus/iwise_imp_76.dat (`=_N' rows)"
restore


*==============================================================================*
* 13.5  Summary
*==============================================================================*
di as result _newline "===== Alignment data prep complete ====="
di as txt "Files for Mplus alignment runs:"
di as txt "    $mplus/iwise_cc_76.dat"
di as txt "    $mplus/iwise_imp_76.dat"
di as txt _newline "Use with the .inp files in mplus/alignment/ (_cc versions read the observed-item dataset; _imp versions read the imputed one)."
di as txt _newline "Review checklist before running the .inp files:"
di as txt "  1. The country mapping printout shows 76 matched countries and 0 unmatched."
di as txt "  2. The Palestine post-fix tabulation showed 2022 only (no 2025)."
di as txt "  3. Any empty cells reported above are noted (alignment tolerates them)."

log close aligndp

* End of Section 13


*==============================================================================*
* End of iwise_validation_master.do                                            *
*==============================================================================*
