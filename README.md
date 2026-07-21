# Replication code: IWISE Scale validation in 76 countries

Stata and Mplus code for:

> Miller JD, Bose I, Frongillo EA, Young SL. **Validation of the Individual Water Insecurity Experiences Scale in 76 countries to assess prevalence and disparities.** *Not yet published — this citation will be updated upon publication.*

The study evaluates the reliability, construct validity, and cross-country measurement equivalence of the 12-item Individual Water Insecurity Experiences (IWISE) Scale in 89,740 adults across 76 countries (Gallup World Poll, 2020, 2022, and 2025), and reports national prevalence estimates and within-country disparities in water insecurity.

Archived release: https://doi.org/10.5281/zenodo.21479810

## What's in this repository

```
stata/
  iwise_validation_master.do        One do-file reproducing all Stata analyses
                                    (cleaning, reliability, validity, prevalence,
                                    disparities, figures, and Mplus data prep)
mplus/
  mgcfa/                            Multigroup CFA: configural, metric, and scalar
                                    models (71 countries)
  alignment/                        Alignment optimization: free and fixed models
                                    (76 countries)
```

Every analysis exists in two versions, named by sample:

- `_imp` — **item-imputed sample** (primary analyses): respondents missing one to three of the 12 IWISE items have those items singly imputed.
- `_cc` — **observed-item (unimputed) sample** (sensitivity analyses): items exactly as recorded. The `cc` suffix is a legacy label kept so file names match the datasets the Stata code writes.

## Data access

This repository contains **code only** — no data.

- **Gallup World Poll microdata** are proprietary and were used under license. Information on access is available from [Gallup](https://www.gallup.com/analytics/318875/global-research.aspx).
- **IWISE Scale responses** are not currently publicly available. They are expected to be made open access in the future; until then, they may be requested from the authors (see the paper's Data sharing statement).

## What you need

1. **Stata** 17 or later (analyses were run in Stata 19). Base Stata only — no user-written packages.
2. **Mplus** 8 or later with the mixture add-on (analyses were run in Mplus 8.10; the alignment models use `TYPE = COMPLEX MIXTURE`, which requires the add-on).
3. The **Gallup World Poll working dataset** (.dta) — see Data access above.

## How to reproduce the analyses

**Step 1 — Point the code at your data (two lines).**
Open `stata/iwise_validation_master.do`. The block at the very top, marked `>>> EDIT THIS BLOCK BEFORE RUNNING <<<`, has two lines to change:

- `global root` — the folder where all output will be written (subfolders `Stata/`, `Output/`, `Logs/`, and `Mplus/` are created automatically);
- `global raw_file` — the full path to your Gallup World Poll .dta file.

Nothing else in the file needs to be edited.

**Step 2 — Run the Stata master, top to bottom.**

- **Section 1** cleans and harmonizes the raw data and saves a date-stamped analytic file to `Stata/`.
- **Sections 2–11** reproduce the Stata analyses and figures: reliability (Cronbach's α), construct validity (modified Poisson models), prevalence, disparities, and all main and supplementary figures. Tables and figures are written to `Output/`; logs to `Logs/`.
- **Sections 12–13** write the four datasets the Mplus models read into `Mplus/`: `iwise_imp_71.dat` and `iwise_cc_71.dat` (MGCFA) and `iwise_imp_76.dat` and `iwise_cc_76.dat` (alignment).

Each section prints its own verification checks (country counts, item range checks, the excluded-wave check) — glance at these before moving on. Once Section 1 has been run, any later section can also be re-run on its own.

**Step 3 — Run the MGCFA models.**
Copy the six files in `mplus/mgcfa/` into the `Mplus/` folder that Step 2 created, so they sit next to the `.dat` files. For each sample, run the three models **in order**:

1. `IWISE_MGCFA_01_Configural_imp.inp`
2. `IWISE_MGCFA_02_Metric_imp.inp`
3. `IWISE_MGCFA_03_Scalar_imp.inp`

and likewise for the `_cc` versions. The order matters: each step saves a `DIFFTEST` derivatives file that the next step reads, so keep all files in the same folder and do not skip steps.

**Step 4 — Run the alignment models.**
Copy the four files in `mplus/alignment/` into the same folder. For each sample, run `IWISE_Alignment_01_Free_*.inp` first (a diagnostic run — with 76 groups the free solution is weakly identified), then `IWISE_Alignment_02_Fixed_*.inp`, which is the model reported in the paper. The country codes 1–76 used by `KNOWNCLASS` are defined in Section 13 of the Stata master.

## Citing

If this code contributes to your work, please cite the paper above (citation to be updated upon publication). For more on the WISE Scales, including the scale items and implementation guidance, see the [WISE Scales website](https://sites.northwestern.edu/wisescales/).

## License

Code is released under the [MIT License](LICENSE). The Gallup World Poll data are subject to Gallup's licensing terms and are not covered by this license.

## Contact

Repository and code: Joshua D. Miller, Department of Epidemiology and Environmental Health, University at Buffalo — jdm67@buffalo.edu

Corresponding author for the paper: Sera L. Young — sera.young@northwestern.edu
