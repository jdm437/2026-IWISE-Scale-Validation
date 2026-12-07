# Changelog

## v3.0 (December 2026): updated dataset and revised code

Changes since the last release.

The Stata do-file reads the updated dataset, `GWP_IWISE_data.dta`. With it, the code reproduces the sample sizes reported in the paper: 90,166 respondents administered the IWISE module; 86,956 complete-case and 89,740 item-imputed respondents; 85,119 (observed-item) and 84,715 (item-imputed) respondents in the 71-country MGCFA files; and 90,144 and 89,740 in the 76-country alignment files. The income-difficulty (`WP2319`) and birthplace (`WP4657`) items are not in this dataset and are no longer created.

The Stata do-file and the Mplus input files were also reorganized so that they can be run without editing and are easier to follow. Estimates are the same as before except where listed under "Changes that affect results".

### Changes that affect results

- **Age refusals are excluded from the education contrast.** Gallup codes a refused age as 100 (`WP1220`). These respondents were previously treated as aged 25 or older; they are now set to missing, as described in the paper. This affects 169 respondents with primary or tertiary education. Country education contrasts (Table S9, Table S10b, and Figures 3, S2, and S6) change by at most 0.7 percentage points. The largest contrast, in Chad, moves from +68.2 to +68.5 percentage points. The summary results (higher prevalence with primary or less in 57 of 75 countries; median +7.8 percentage points) are unchanged.
- **India's weight in the Mplus data files.** The Mplus data files now carry `wgt_using` instead of `wgt`. The two are identical in 75 countries. In India, `wgt_using` is the combined-sample weight for the three pooled 2020-round samples, the weight that underlies the weighted Stata estimates. India's parameters in the MGCFA and alignment models may change slightly.
- **Prevalence ratios for categories in which no one was dissatisfied.** In Section 4, the prevalence ratio of a water-insecurity category is now left missing when no respondent in that category was dissatisfied with local water quality. This applies to one cell in each sample: the high category in Canada, which has one respondent. The model previously returned a prevalence ratio near zero for that cell. The paper reports it as not estimated (Tables S4b and S4c).

### Changes to how the Stata do-file is run and organized

- **Paths.** The results folder and the dataset can be passed as arguments (`do iwise_validation_master.do "<results folder>" "<dataset>"`), so the file can be run unedited. The two paths in the file are placeholders, and the Setup block stops with a message if a path is not set, the dataset is not found, or the results folder cannot be created.
- **Analytic file name.** Section 1 saves `IWISE_analytic_<date>.dta` (previously `IWISE_022026_analytic_<date>.dta`).
- **One date stamp.** The date stamp in the file names is set once in the Setup block, so a run that continues past midnight keeps a single stamp. The four Mplus data files have fixed names.
- **Country codes for Mplus.** Section 1.11 creates `country_mplus` (1 to 76), and Sections 12 and 13 write it to the Mplus data files. It replaces the two lookup tables that those sections held. The codes are the same as before. The files are sorted by country code and respondent ID, so they are identical on every run.
- **Checks.** Section 1 stops if a required variable is missing, if the cleaned sample is not 90,166 respondents, or if a country has no Mplus code. Three checks that printed a warning (the IWISE score against the sum of its items, abbreviated country names, and the region assignment) now stop the run. Two checks are new: the item-imputed score against the sum of the imputed items, and the supplied indicator of moderate-to-high water insecurity against the imputed score. The check against the source variable `WIcat4` uses the imputed categories, on which `WIcat4` is defined. The analytic file is saved after all of these checks, and the Section 1 log ends with the three sample sizes. Section 12 stops if a response category of an item is not observed in one of the 71 MGCFA countries.
- **Structure.** Every section starts with the same header (purpose, method, input, and output) and the same opening lines, and it stops with a message if the Setup block has not been run. Sections 4 and 5 loop over the two samples instead of repeating each block, and Section 9 keeps the settings for the four characteristics in one place. The do-file is about 3,400 lines, down from about 5,200, and no line is longer than 80 characters.
- **Region names.** The figure legends take the names of the five regions from the Setup block (`global region_labels`), as the workbooks of Sections 7 to 9 do.
- **Figure 2.** Section 8 held code that was meant to print percentages on the bars. A format error kept it from printing anything, and it was removed. The figure is unchanged.
- **Comments.** Comments describe the imputed items, the urbanicity variable, and the weights. References to old file names and to variables no longer in the dataset were removed.

### Changes to output files that leave the estimates unchanged

- **Section 2 workbook** (`Cronbach_alpha`). The column that counts respondents with all 12 items is headed "N with all 12 items", and the README sheet was reworded.
- **Section 4 workbook** (`Aim2_PR_waterdissat_bycountry`). The last column is headed "Estimated (1=yes)" instead of "Converged (1=yes)". It marks the rows that have an estimate.
- **Section 5 workbook** (`Aim4_prevalence_bycountry`). Standard errors and confidence limits are stored in double precision. They were stored as floats, so they differ from earlier files after the seventh significant figure.
- **Section 7 workbook** (`Aim4_item_summary_imputed`). The Region column shows region names instead of codes.
- **Section 8 workbook** (`Aim4_WI_categories_by_country_imputed`). The country code and region code columns hold the codes. They previously showed the names, which repeated the two name columns.
- **Section 9 workbook** (`Aim5_disparity_forest`). In the `education` sheet, the first group is labeled "Primary or less (25+)", to match "Tertiary (25+)".
- **Section 10.** The rows of the plot data are in the same order as the Section 9 tables. The log shows the correlation between each disparity and national prevalence.
- **Section 11 (Figure 3).** The rows are sorted before the random sideways offsets of the dots are drawn, so the figure is the same on every run. The dots sit in different horizontal positions than in earlier versions of the figure; the estimates are the same.
- **Row order.** Sorts with ties have a tiebreaker (Sections 8 and 9), so tables and figures list countries in the same order on every run.
- **Figure text.** A period is the decimal marker (`global mdot` in the Setup block). The fifth region is labeled "Europe, Northern America, Australia" in every figure and in every workbook that shows the five regions.
- **Last digits.** Stata's survey commands sort the data internally and break ties at random. Unrounded standard errors in the Section 4 and Section 9 workbooks, and a few point estimates, therefore differ from earlier files after about ten significant figures.

### Changes to the Mplus files

- **Alignment reference group stated explicitly.** The fixed alignment models specify `ALIGNMENT = FIXED(1)`, and all alignment models list the 76 country codes in `KNOWNCLASS`. Afghanistan (class 1) is therefore the reference group, as reported in the paper, whatever Mplus's default reference group and whatever the row order of the data file.
- **Headers and comments.** Every input file starts with a header in one format (purpose, method, input, output, and how to run it). The header of each MGCFA file states the identification constraints, and every header gives the sample size that Mplus should report and the number of cases it leaves out. Comments mark the weight, the strata, and the source of the country codes. The model commands are unchanged.
- **Titles.** The `TITLE` lines were shortened. One line in `IWISE_Alignment_02_Fixed_cc.inp` had 91 characters, one more than Mplus reads.
