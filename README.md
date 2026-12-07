# Replication code: IWISE Scale validation in 76 countries

Stata and Mplus code for

> Miller JD, Bose I, Frongillo EA, Young SL. **Validation of the Individual Water Insecurity Experiences Scale in 76 countries to assess prevalence and disparities.**

The paper evaluates the reliability, construct validity, and cross-country measurement equivalence of the 12-item Individual Water Insecurity Experiences (IWISE) Scale among 89,740 respondents in 76 countries (Gallup World Poll, 2020, 2022, and 2025). It also reports national prevalence estimates and within-country disparities in water insecurity.

- Code repository: https://github.com/jdm437/2026-IWISE-Scale-Validation
- Archived release: https://doi.org/10.5281/zenodo.21479810

## Contents

```
stata/
  iwise_validation_master.do   All Stata analyses: cleaning, reliability, validity,
                               prevalence, disparities, figures, and the data
                               files for Mplus
mplus/
  mgcfa/                       Multiple-group confirmatory factor analysis
                               (MGCFA) in 71 countries: configural, metric,
                               and scalar models
  alignment/                   Alignment in 76 countries: free and fixed models
README.md                      This file
CHANGELOG.md                   Changes between releases of the code
LICENSE                        MIT License
```

Every Mplus model comes in two versions, which differ only in the data file they read.

| Suffix | Sample | Used for |
|---|---|---|
| `_imp` | Item-imputed. Respondents missing one to three of the 12 items have those items singly imputed. | Primary analyses |
| `_cc` | Observed-item (unimputed). The items as answered; Mplus uses every respondent who answered at least one item. | Sensitivity analyses |

The suffix `cc` dates from an earlier version of the files. It does not mean that the sample is limited to respondents who answered all 12 items.

## Requirements

- **Stata 17 or later.** The code was developed in Stata 19 and uses no user-written commands. Figures drawn in Stata 17 use that version's default graph scheme and look different from those in the paper; the numbers are the same.
- **Mplus 8 or later with the Mixture or Combination add-on.** The alignment models use `TYPE = COMPLEX MIXTURE`. The models were last run in Mplus 9.1.
- **The dataset**, `GWP_IWISE_data.dta` (see Data).
- **Time and disk space.** The Stata do-file takes about 6 minutes on a 2024 laptop. The ten Mplus models take about 15 hours in total on the same laptop and write about 3.6 GB of files (see Step 3).

## Data

This repository holds code only. The Gallup World Poll data are proprietary and were used under license; information on access is available from [Gallup](https://www.gallup.com/analytics/318875/global-research.aspx). The IWISE data will be shared by the authors on reasonable request (see Contact).

The code reads one file, `GWP_IWISE_data.dta` (Stata format). It holds the Gallup World Poll respondents in 76 countries who were administered the IWISE module, with Gallup's sampling variables and the sociodemographic items used in the paper. The code relies on the following features of the file.

- **Sample.** The file has 91,166 rows. Palestine was surveyed in 2022 and 2025, and only the 2022 wave is analyzed. Section 1.1 drops the 2025 wave (`WP5 == 39 & wave == 20.1`), which has no analysis weight. This leaves the 90,166 respondents who were administered the module.
- **Weights.** `wgt` is Gallup's sampling weight. `wgt_using` equals `wgt` except in India, where three samples from the 2020 round are pooled and the combined-sample weight is used. `wgtnorm_using` rescales `wgt_using` to sum to 1 within each country. Section 1 renames it `wgt_norm`, and every weighted Stata estimate uses it, so each country counts equally in pooled estimates. Cronbach's alpha (Section 2) is unweighted. The Mplus data files carry `wgt_using`.
- **Survey design.** Standard errors are Taylor-linearized, with Gallup's sampling strata (`strata`).
- **Imputed items.** The item-imputed variables (`iwise_*_imp`, `iwisescore_imp`, and `iwise12_imp`) are supplied in the dataset. Missing items were singly imputed for respondents missing one to three of the 12 items. Respondents missing four or more items have no imputed values. Section 1.13 checks this.
- **Urbanicity.** `urban_imp` is Gallup's degree of urbanization (rural areas vs. towns, semi-dense areas, and cities). For the 2.9% of respondents without it, self-reported residence (`WP14`) is used instead.

## How to run the analyses

### Step 1. Get the code and the data

Download this repository and obtain the dataset (see Data). Choose a folder for the results. It can be an empty folder or one that does not exist yet, as long as the folder that will hold it exists. The code never writes to the repository folder or changes the dataset.

### Step 2. Run the Stata do-file

The do-file needs two paths: the results folder and the dataset. Give them in either of two ways. Write paths with forward slashes on every operating system.

**Option A. Edit two lines.** Open `stata/iwise_validation_master.do` in Stata's Do-file Editor. Under "User settings", near the top, set

```stata
global root     "C:/Users/yourname/Documents/IWISE_results"
global raw_file "C:/Users/yourname/Documents/GWP_IWISE_data.dta"
```

then run the whole file.

**Option B. Leave the file unedited.** Type one line in Stata's Command window, with the path to the do-file, the results folder, and the dataset.

```stata
do "C:/path/to/stata/iwise_validation_master.do" "C:/Users/yourname/Documents/IWISE_results" "C:/Users/yourname/Documents/GWP_IWISE_data.dta"
```

The run creates four subfolders in the results folder.

| Folder | Contents |
|---|---|
| `Stata/` | The cleaned analytic file, `IWISE_analytic_<date>.dta`, and the data behind each figure |
| `Output/` | 8 Excel workbooks and 16 figures, each figure as a PNG and a PDF |
| `Logs/` | 13 logs, one per section |
| `Mplus/` | 4 data files for the Mplus models |

File names end in the date of the run, written `YYYY_MM_DD`. The exceptions are the four Mplus data files (`iwise_imp_71.dat`, `iwise_cc_71.dat`, `iwise_imp_76.dat`, and `iwise_cc_76.dat`), which the Mplus input files read by name. The logs are in Stata's SMCL format. Open one in Stata with `view "<log file>"`, or convert it to plain text with `translate "<name>.smcl" "<name>.log"`. On a first run, the logs show notes such as `(file ... not found)` wherever a `replace` option had no earlier file to replace. They are not errors.

**What the sections do.** The Setup block defines the folders, the date stamp, and a few settings shared by the sections. Section 1 cleans the data and saves the analytic file. Sections 2 to 11 produce the tables and figures (see "Where each result comes from"). Sections 12 and 13 write the Mplus data files. Each section starts with a short description of its purpose, method, inputs, and outputs.

**Checks.** The run stops with an error if a path is missing, a required variable is not in the dataset, the cleaned sample is not 90,166 respondents, a supplied IWISE score does not equal the sum of its 12 items, an imputed score exists for a respondent missing four or more items, a country has no code for the Mplus models, or a response category of an item is not observed in one of the 71 MGCFA countries. A successful run reproduces these counts.

| Quantity | Value | Where to find it |
|---|---|---|
| Respondents after cleaning | 90,166 | End of the Section 1 log |
| Respondents with all 12 items (complete case) | 86,956 | End of the Section 1 log |
| Respondents with item-imputed scores | 89,740 | End of the Section 1 log |
| Rows in each MGCFA data file (71 countries) | 85,141 | Section 12 log |
| Rows in each alignment data file (76 countries) | 90,166 | Section 13 log |

**Running one section.** In a new Stata session, first run the do-file from its top through the end of the Setup block. In the Do-file Editor, select those lines and click Execute (do). Then select the whole section, from its banner to the line `* End of Section N`, and run it the same way. After Section 1 has been run, Sections 2 to 9, 12, and 13 can each be run on their own. Section 10 reads a file written by Section 9, and Section 11 reads a file written by Section 10, so run Sections 9 to 11 in order on the same day. To run later sections against an analytic file saved on an earlier day, set `global data_date` under "User settings" to that file's date stamp.

If you use Option B, the two paths in the file are still placeholders, and arguments cannot be passed to a selection. Type the two `global` lines shown under Option A in the Command window, and then run the Setup block alone, without the User settings block above it.

### Step 3. Run the MGCFA models

Copy the six files in `mplus/mgcfa/` into the `Mplus/` folder that Step 2 created, so that they sit next to the `.dat` files. Run each file from that folder, either from the Mplus Editor (open the file and click Run) or from a terminal opened in that folder.

```
mplus IWISE_MGCFA_01_Configural_imp.inp
```

For each sample, run the three models in this order.

1. `IWISE_MGCFA_01_Configural_imp.inp`
2. `IWISE_MGCFA_02_Metric_imp.inp`
3. `IWISE_MGCFA_03_Scalar_imp.inp`

Then run the three `_cc` files in the same order. The order matters because the metric model reads a file of derivatives saved by the configural model, and the scalar model reads one saved by the metric model (the `DIFFTEST` option). Keep all the files in one folder.

Things to expect:

- **Sample size.** Mplus should report a total sample size of 84,715 for the `_imp` models and 85,119 for the `_cc` models. Each data file has 85,141 rows, and Mplus warns that it left out the cases that are missing on all variables. In the `_imp` file these are the 426 respondents missing four or more items, who have no imputed items. In the `_cc` file they are the 22 respondents who answered no items.
- **Disk space.** The derivative files are large: about 0.9 GB (configural), 0.65 GB (metric), and 0.2 GB (scalar) for each sample. They can be deleted once the three models of a sample have finished.

### Step 4. Run the alignment models

Copy the four files in `mplus/alignment/` into the same folder and run them the same way. The two models of a sample do not depend on each other.

- `IWISE_Alignment_01_Free_*.inp` estimates the factor mean of every country. Mplus reports that this model may be poorly identified and suggests the fixed option, which is why the paper reports the fixed model.
- `IWISE_Alignment_02_Fixed_*.inp` fixes the factor mean of Afghanistan (country code 1) at 0. This is the model reported in the paper.

Before running, set `PROCESS = 8` in the `ANALYSIS` command to the number of processor cores you want Mplus to use. Mplus should report 89,740 observations for the `_imp` models and 90,144 for the `_cc` models, after leaving out the same 426 and 22 cases as in Step 3. Each alignment model took between 35 and 65 minutes on the laptop described above.

The country codes in the `GROUPING` (MGCFA) and `KNOWNCLASS` (alignment) statements are assigned in Section 1.11 of the Stata do-file. Codes 1 to 71 are the MGCFA countries. Codes 72 to 76 (Australia, Cambodia, Canada, the United Kingdom, and Vietnam) are in the alignment models only, because their response-category cells were too sparse for MGCFA estimation.

## Where each result comes from

Stata output is in `Output/`. Mplus output is in the `.out` file of each model. In the Stata workbooks, sheets ending in `_Imp` hold the item-imputed sample and sheets ending in `_Obs` the complete-case sample.

| Paper output | Produced by | File |
|---|---|---|
| Table 1 | Mplus MGCFA, `_imp` files | Model fit information in the three `.out` files |
| Table S2 | Stata Section 1.13 | `SuppTable_IWISE_item_missingness_<date>.xlsx` |
| Table S3 | Stata Section 2 | `Cronbach_alpha_<date>.xlsx`, sheets `Observed` and `Imputed` |
| Table S4a | Stata Section 3 | `Aim2_PR_waterdissat_<date>.xlsx` |
| Table S4b | Stata Section 4 | `Aim2_PR_waterdissat_bycountry_<date>.xlsx`, sheets `Continuous_Imp` and `Categorical_Imp` |
| Table S4c | Stata Section 4 | The same workbook, sheets `Continuous_Obs` and `Categorical_Obs` |
| Table S5 | Mplus MGCFA, `_cc` files | Model fit information in the three `.out` files |
| Tables S6a and S7a | Mplus fixed alignment, `_imp` file | Alignment output in the `.out` file, and the ranking file |
| Tables S6b and S7b | Mplus fixed alignment, `_cc` file | Alignment output in the `.out` file, and the ranking file |
| Table S8a | Stata Section 5 | `Aim4_prevalence_bycountry_<date>.xlsx`, sheets `Mean_Imp` and `Cat_Imp` |
| Table S8b | Stata Section 5 | The same workbook, sheets `Mean_Obs` and `Cat_Obs` |
| Table S9 | Stata Section 9 | `Aim5_disparity_forest_<date>.xlsx`, sheets `gender`, `education`, `income`, and `urbanicity` (the columns of the table, from left to right) |
| Tables S10a to S10d | Stata Section 9 | The same workbook, sheets `gender_groups` (S10a), `education_groups` (S10b), `urbanicity_groups` (S10c), and `income_groups` (S10d) |
| Figure 1 | Stata Section 7 | `Figure_mean_response_imputed_<date>`; the plotted values are in `Aim4_item_summary_imputed_<date>.xlsx`, sheet `Mean_response` |
| Figure 2 | Stata Section 8 | `Figure_WI_categories_by_country_imputed_<date>`; the plotted values are in `Aim4_WI_categories_by_country_imputed_<date>.xlsx` |
| Figure 3 | Stata Section 11 | `Figure_disparity_overview_<date>` |
| Figures S1 to S4 | Stata Section 9 | `Figure_<characteristic>_wi_disparity_<date>`, with `gender` (S1), `education` (S2), `urbanicity` (S3), and `income` (S4) |
| Figures S5 to S8 | Stata Section 10 | `Figure_<characteristic>_disparity_vs_prevalence_<date>`, with `gender` (S5), `education` (S6), `urbanicity` (S7), and `income` (S8) |

Table S1 lists the scale items and has no code. The pooled prevalence-ratio plots (Section 3), the item-affirmation figures (Sections 6 and 7), and the four-panel version of Figures S5 to S8 (Section 10) are not in the paper.

## Notes on the output

- **Estimates that are not made.** The prevalence ratio for high water insecurity is missing for three countries in Tables S4b and S4c. Australia and Cambodia have no respondents in that category, and Canada has one, who was not dissatisfied with local water quality. Zimbabwe has no household-income data, and Mozambique has no respondents aged 25 or older with completed tertiary education, so those two contrasts are missing in Table S9.
- **Regions.** The figures and the workbooks of Sections 7 to 9 group the countries into five regions, whose names are set in the Setup block. The Region column in the workbooks of Sections 2, 4, and 5 shows the seven regions supplied in the dataset, in which North America, Europe, and Australia are separate.
- **Figures.** Each figure is saved as a PNG (2,400 pixels wide; 2,000 for the Section 3 plots) and as a vector PDF, which can be converted to any resolution a journal asks for.
- **Decimal marker.** Figure text uses a period. For a middle dot (0·5), change the line in the Setup block to `global mdot = uchar(183)`.
- **Figure 3.** Dots are moved sideways by a random amount so that they overlap less. The seed and the row order are fixed, so the figure is the same on every run.
- **Last digits.** Stata's survey commands sort the data internally and break ties at random. Unrounded values in the workbooks can therefore differ after about ten significant figures, depending on what was run earlier in the Stata session. A full run in a new Stata session gives the same values every time.

## If the run stops

| Message | Meaning |
|---|---|
| `Set global root and global raw_file ...` | The two paths were not set (Step 2). |
| `Dataset not found` | The path in `global raw_file`, or the last path in the `do` command, does not point to the dataset. |
| `Results folder not found and could not be created` | The folder that should hold the results folder does not exist. Create it, or choose another results folder. |
| `Run the User settings and Setup blocks ...` | A section was run before the Setup block in this Stata session (see "Running one section"). |
| `variable ... not found` in Section 1.1 | The dataset lacks a variable the code needs, so it is not the file described under Data. |
| `assertion is false` in Section 1 | The dataset is not the one analyzed in the paper. The command above the message shows which check failed. |
| `assertion is false` in Section 12 or 13 | The analytic file is not the one Section 1 saves from the dataset. The lines above the message show which check failed. |
| `file ... IWISE_analytic_<date>.dta not found` | Section 1 has not been run today. Run it, or set `global data_date` to the date of an existing analytic file. |
| `file ... not found` in Section 10 or 11 | Sections 9 to 11 were not run in order on the same day. Run Section 9, then 10, then 11. |
| Mplus cannot find a `.dat` data file | The `.inp` file is not in the folder that holds the four data files (Step 3). |
| Mplus cannot find a `difftest.dat` file | The previous MGCFA model of that sample has not been run in the same folder. |

## References

- Asparouhov T, Muthén B. Multiple-group factor analysis alignment. *Structural Equation Modeling* 2014;21(4):495–508.
- Young SL, Bethancourt HJ, Ritter ZR, Frongillo EA. The Individual Water Insecurity Experiences (IWISE) Scale: reliability, equivalence and validity of an individual-level measure of water security. *BMJ Global Health* 2021;6(10):e006460. The do-file cites this paper as "Young et al. 2021".

## Citing

If this code contributes to your work, please cite the paper for which the code was developed. For more on the WISE Scales, including the scale items and guidance on using them, see the [WISE Scales website](https://sites.northwestern.edu/wisescales/).

## License

The code is released under the [MIT License](LICENSE). The dataset is not covered by this license (see Data).

## Contact

Repository and code: Joshua D. Miller, Department of Epidemiology and Environmental Health, University at Buffalo (jdm67@buffalo.edu)

Corresponding author for the paper: Sera L. Young (sera.young@northwestern.edu)
