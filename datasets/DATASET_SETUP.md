# Dataset Setup Guide

Raw third-party benchmark datasets are not redistributed in this repository. To run `A_main.m` on the 14 paper benchmarks (Table 1 of *Fractal and Fractional*, 2026, 10(8), 526), prepare the datasets locally in `datasets/local/` (excluded from Git via `.gitignore`) and validate them with `validate_datasets()`.

## Required Table Format

Each dataset file must be a single-sheet `.xlsx` workbook readable by MATLAB `readtable`:

- Row 1: header names (`F1, F2, ..., FD, label`).
- Columns `1` to `D`: finite numeric feature values (no missing/`NaN`/`Inf` entries).
- Column `D + 1` (final column): class label (numeric scalar or categorical/string label).
- Filename must match the `file_name` column in `datasets/dataset_manifest.csv` so `A_main.m` resolves the Table 1 ordering (`DS1` to `DS14`).

## Paper Benchmark Registry (`DS1`–`DS14`)

The published paper cites UCI as the general benchmark repository; local provenance inspection confirms that the high-dimensional face-image and biological datasets (`DS8`, `DS10`, `DS11`, `DS12`, `DS14`) were converted from ASU Feature Selection / `scikit-feature` `.mat` files (`X`, `Y`), while `DS9` and `DS13` follow standard microarray tabular releases.

| ID | File Name | Features ($D$) | Samples ($N$) | Classes ($C$) | Source Family |
|---|---|---:|---:|---:|---|
| DS1 | `A_Vehicle.xlsx` | 18 | 846 | 4 | UCI Machine Learning Repository |
| DS2 | `C_GermanCredit.xlsx` | 20 | 1,000 | 2 | UCI Machine Learning Repository |
| DS3 | `B_WallRobot.xlsx` | 24 | 5,456 | 4 | UCI Machine Learning Repository |
| DS4 | `D_Ionosphere.xlsx` | 34 | 351 | 2 | UCI Machine Learning Repository |
| DS5 | `E_Promoters.xlsx` | 57 | 106 | 2 | UCI Machine Learning Repository |
| DS6 | `G_MUSK1.xlsx` | 166 | 476 | 2 | UCI Machine Learning Repository |
| DS7 | `K_Isolet.xlsx` | 617 | 1,560 | 26 | UCI Machine Learning Repository |
| DS8 | `ORL.xlsx` | 1,024 | 400 | 40 | ASU Feature Selection / `scikit-feature` |
| DS9 | `M_Colon.xlsx` | 2,000 | 62 | 2 | Microarray / ASU-style benchmark |
| DS10 | `warpPIE10P.xlsx` | 2,420 | 210 | 10 | ASU Feature Selection / `scikit-feature` |
| DS11 | `GLIOMA.xlsx` | 4,434 | 50 | 4 | ASU Feature Selection / `scikit-feature` |
| DS12 | `TOX-171.xlsx` | 5,748 | 171 | 4 | ASU Feature Selection / `scikit-feature` |
| DS13 | `O_Leukemia.xlsx` | 7,070 | 72 | 2 | Microarray / ASU-style benchmark |
| DS14 | `ALLAML.xlsx` | 7,129 | 72 | 2 | ASU Feature Selection / `scikit-feature` |

Exact byte counts and lowercase SHA-256 checksums for the standardized `.xlsx` inputs are recorded in `datasets/dataset_manifest.csv`.

## Validation Commands

1. Place `.xlsx` files into `datasets/local/`.
2. Run strict validation (checks file presence, exact `(N, D, C)`, finite features, and SHA-256 match):
   ```matlab
   setup
   rep = validate_datasets();
   disp(rep.summary)
   ```
3. If you generated `.xlsx` files locally from upstream raw archives (identical numeric tables with different workbook metadata bytes), run schema-only validation with `checkHash = false`:
   ```matlab
   rep = validate_datasets([], [], false);
   ```
