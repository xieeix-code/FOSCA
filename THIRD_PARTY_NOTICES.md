# Third-Party Notices

The MIT License in `LICENSE` applies solely to original MATLAB source files and documentation authored by Yuhang Xie in this repository. It grants no rights over third-party metaheuristic implementations, third-party benchmark datasets, or commercial MATLAB toolboxes.

## Redistribution Policy

No third-party algorithm source code, raw third-party benchmark datasets, or historical result archives are redistributed in this repository. Local directories reserved for user-supplied third-party files (`algorithms/baselines/external/`, `datasets/local/`) and runtime artifacts (`outputs/`) are excluded via `.gitignore`.

## 1. Clean-Room Initialization Helper

- `helpers/initialization.m` is an independent clean-room implementation of uniform box initialization (`initialization(N, dim, ub, lb)`) authored specifically for this public release.
- Earlier internal scripts used a third-party `initialization.m` file; that third-party file is excluded from this repository.

## 2. External Baseline Algorithms (Not Redistributed)

The 15 comparative metaheuristic algorithms evaluated in the paper (`MPA`, `HHO`, `PSO`, `SSA`, `GA`, `GWO`, `WOA`, `SCA`, `DE`, `LSHADE`, `JADE`, `OBSCA`, `M-SCA`, `MTVSCA`, `FOPSO`) are excluded because upstream redistribution licenses were not verified across archived copies.

To run multi-algorithm experiments, obtain each algorithm from its original publication or author release, wrap it to the six-argument feature-selection contract documented in [algorithms/baselines/README.md](algorithms/baselines/README.md), place the files under `algorithms/baselines/external/`, and run `register_baselines()` and `validate_baselines()`.

## 3. Benchmark Datasets (Not Redistributed)

The 14 classification benchmark datasets (`DS1`–`DS14`) are excluded from redistribution:

- `DS1`–`DS7`: UCI Machine Learning Repository (`https://archive.ics.uci.edu/`).
- `DS8`, `DS10`, `DS11`, `DS12`, `DS14`: ASU Feature Selection Repository / `scikit-feature` `.mat` distributions converted to standardized `.xlsx` tables.
- `DS9`, `DS13`: standard high-dimensional microarray benchmarks (`M_Colon`, `O_Leukemia`).

This repository provides only metadata, format specifications, SHA-256 checksums (`datasets/dataset_manifest.csv`), and local validation (`datasets/validate_datasets.m`). See [datasets/DATASET_SETUP.md](datasets/DATASET_SETUP.md).

## 4. Commercial Runtime Dependencies (MathWorks, Inc.)

- **MATLAB** (base): runs `algorithms/FOSCA_FE.m`, `helpers/initialization.m`, `demo.m`, and pure-CSV aggregation/plotting.
- **Statistics and Machine Learning Toolbox**: required by `algorithms/FS_FOSCA_wrapper.m` (`cvpartition`, `fitcknn`), `helpers/evaluateSubsetKNN.m` (`fitcknn`, `confusionmat`, `perfcurve`), `A_main.m`, and `friedman` inside `analysis/friedman_from_csv.m` (which otherwise falls back to tie-corrected chi-square evaluation).
- **Parallel Computing Toolbox** (optional): required only when setting `useParallel = true` in `A_main.m`.

MathWorks products are proprietary commercial software governed by MathWorks licensing terms.
