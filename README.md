# FOSCA

[English](README.md) | [简体中文](README_CN.md)

Official pure-MATLAB implementation and reproducibility toolkit for **FOSCA (Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Algorithm)** accompanying the *Fractal and Fractional* article:

> Yuhang Xie, Wei Li, Bin Qin, Kai Xu, and Shang Gao, "Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Optimization for Feature Selection," *Fractal and Fractional*, vol. 10, no. 8, art. 526, 2026. DOI: [10.3390/fractalfract10080526](https://doi.org/10.3390/fractalfract10080526)

## Poster

<img src="FOSCA.png" style="zoom:100%;" alt="FOSCA.png" />

## Overview

FOSCA extends the Sine–Cosine Algorithm (SCA) for wrapper-based feature selection under an explicit function-evaluation (FE) budget through four coupled mechanisms:

- **Three-term Grünwald–Letnikov fractional-order memory**: reconstructs each search state from the current and two preceding positions with weights $c_0 = \alpha$, $c_1 = \frac{1}{2}\alpha(1-\alpha)$, and $c_2 = \frac{1}{6}\alpha(1-\alpha)(2-\alpha)$ (default $\alpha = 0.82$).
- **Dynamic elite-center guidance**: blends a rank-weighted elite center during exploration with global-best guidance during late exploitation.
- **$\alpha$-coupled nonlinear decay schedule**: drives the search amplitude via $r_1(\tau, \alpha) = 2(1 - \tau)^{1/\alpha}$ where $\tau = \mathrm{FE} / \mathrm{FE}_{\max}$.
- **Greedy individual acceptance and deterministic subset mapping**: retains improved candidate solutions per individual and maps continuous vectors to binary feature subsets via strict thresholding ($x_j > 0.5$) with argmax repair for empty subsets.

<table>
  <tr>
    <td align="center" valign="top" width="50%">
      <b>FOSCA mechanism visualization</b>: illustrates three-term fractional short-memory reconstruction, rank-weighted dynamic elite-center guidance, and &alpha;-coupled nonlinear amplitude decay.
      <br /><br />
      <img src="figure/A%20Visualization.png" width="100%" style="zoom:100%;" alt="A Visualization.png" />
    </td>
    <td align="center" valign="top" width="50%">
      <b>FOSCA algorithm flowchart</b>: full execution pipeline under an explicit function-evaluation budget (FE &lt; FE<sub>max</sub>), including memory reconstruction, dynamic guide blending, boundary handling, binary thresholding, and greedy update.
      <br /><br />
      <img src="figure/Flowchart.png" width="100%" style="zoom:100%;" alt="Flowchart.png" />
    </td>
  </tr>
</table>

## Main Experimental Results

### Main Figures

**Graphical abstract**: summarizes FOSCA pseudo-code, multi-metric radar charts, Friedman rankings, ablation gains, performance–sparsity Pareto fronts, Wilcoxon rank-sum outcomes, F1-score distributions, and normalized heatmaps across 14 datasets (`DS1`–`DS14`).

<img src="figure/Graphical_Abstract.png" style="zoom:100%;" alt="Graphical_Abstract.png" />

---

**Performance–sparsity Pareto fronts across 14 datasets**: compares Accuracy, F1-score, Recall, and Precision against mean selected feature ratio across `DS1`–`DS14` for FOSCA, its ablation variants, and 15 baseline algorithms.

<img src="figure/Performance--Sparsity%20Pareto%20Fronts%20across%2014%20Datasets.png" style="zoom:100%;" alt="Performance--Sparsity Pareto Fronts across 14 Datasets.png" />

---

**Runtime comparison heatmap and average runtime summary**: compares FOSCA, its ablation variants, and 15 baseline algorithms across `DS1`–`DS14` (FOSCA ranks 8th fastest with `1.53×` geometric mean relative time and `379.5` arithmetic mean runtime).

<img src="figure/timearray_runtime_heatmap_average_combined.png" style="zoom:100%;" alt="timearray_runtime_heatmap_average_combined.png" />

---

### Main Tables

**Table 1 — Details of the 14 benchmark datasets**: feature dimensions (18 to 7,129), sample counts, and class numbers for `Data 1`–`Data 14` (`DS1`–`DS14`).

<img src="figure/Table_01_p14.png" style="zoom:100%;" alt="Table_01_p14.png" />

---

**Table 2 — Classification accuracy comparison**: average accuracy (`Avg.`) and standard deviation (`Std`) of FOSCA and 15 baseline algorithms across `DS1`–`DS14`.

<img src="figure/Table_02_p15.png" style="zoom:100%;" alt="Table_02_p15.png" />

---

**Table 3 — F1-score comparison**: average F1-score (`Avg.`) and standard deviation (`Std`) of FOSCA and 15 baseline algorithms across `DS1`–`DS14`.

<img src="figure/Table_03_p15.png" style="zoom:100%;" alt="Table_03_p15.png" />

## Repository Layout

Directories marked `(local only)` are listed in `.gitignore` and are neither tracked nor redistributed.

```text
FOSCA/
├── README.md, README_CN.md, FOSCA.png, CITATION.cff, LICENSE, THIRD_PARTY_NOTICES.md, .gitignore
├── figure/                                   # Published paper figures & tables
├── setup.m                                   # Configure MATLAB search paths
├── demo.m                                    # Zero-dependency synthetic feature-selection demo
├── A_main.m                                  # Main experiment driver with split persistence & CSV export
├── algorithms/
│   ├── FOSCA_FE.m                            # Core FE-budgeted FOSCA optimizer
│   ├── FS_FOSCA_wrapper.m                    # KNN wrapper (6-arg compatible + optional opts.alpha)
│   └── baselines/                            # 15-baseline provenance, registration & contract validator
│       ├── README.md
│       ├── register_baselines.m
│       ├── validate_baselines.m
│       └── external/                         # (local only) user-supplied third-party baseline wrappers
├── helpers/
│   ├── initialization.m                      # Clean-room uniform box initialization
│   ├── runFSAlgorithm.m                      # Dispatcher for FOSCA and 15 paper baselines
│   └── evaluateSubsetKNN.m                   # Outer test-set KNN metrics & ROC evaluator
├── datasets/
│   ├── DATASET_SETUP.md                      # Format specification & UCI / ASU provenance guide
│   ├── dataset_manifest.csv                  # 14-dataset Table 1 schema & SHA-256 manifest
│   ├── validate_datasets.m                   # Local XLSX schema and SHA-256 validator
│   └── local/                                # (local only) user-supplied DS1–DS14 .xlsx files
├── analysis/
│   ├── summarize_results.m                   # Pure-CSV mean & sample std aggregation -> summary.csv
│   ├── friedman_from_csv.m                   # Pure-CSV metric-aware Friedman ranking & test
│   └── plot_convergence.m                    # Pure-CSV unsmoothed mean convergence curves
├── tests/
│   ├── verify_core.m                         # Core, initialization, demo & opts.alpha checks
│   ├── verify_driver_and_deps.m              # A_main, skipExisting, anti-overwrite, dataset/baseline checks
│   ├── verify_analysis.m                     # End-to-end pure-CSV summarization, Friedman & plotting checks
│   └── verify_fosca_release.m                # Master synthetic verification runner (28 checks)
└── outputs/                                  # (local only) runtime MAT, CSV & figure exports
```

## Requirements and Dependencies

- **Base MATLAB**: sufficient for `setup`, `demo`, `algorithms/FOSCA_FE.m`, `helpers/initialization.m`, `analysis/summarize_results.m`, and `analysis/plot_convergence.m` (verified on Windows `PCWIN64`, MATLAB R2025b Update 5).
- **Statistics and Machine Learning Toolbox**: required for `algorithms/FS_FOSCA_wrapper.m`, `helpers/evaluateSubsetKNN.m`, `A_main.m`, and MATLAB `friedman` inside `analysis/friedman_from_csv.m`.
- **Parallel Computing Toolbox** (optional): required only when setting `useParallel = true` in `A_main.m`.
- **Local third-party inputs (not redistributed)**:
  - **14 benchmark `.xlsx` datasets (`DS1`–`DS14`)**: see [datasets/DATASET_SETUP.md](datasets/DATASET_SETUP.md).
  - **15 comparative baseline wrappers**: see [algorithms/baselines/README.md](algorithms/baselines/README.md).

## Quick Start (Zero External Dependencies)

From the repository root in MATLAB:

```matlab
% 1. Add repository folders to the MATLAB path
setup

% 2. Run the standalone zero-dependency synthetic demo
demo

% 3. Run the complete synthetic release verification suite (28 checks)
addpath(fullfile(pwd, 'tests')), verify_fosca_release
```

## Core Interfaces

### Core Optimizer

```matlab
[bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj)
[bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj, opts)
```

| Parameter / Output | Description |
|---|---|
| `N`, `MaxFE`, `dim` | Population size, maximum real function evaluations, and problem dimensionality |
| `lb`, `ub` | Lower and upper bounds (scalar or `1 × dim` vector) |
| `fobj` | Objective function handle mapping a `1 × dim` row vector to a scalar fitness value |
| `opts` | Optional struct: `.alpha` in $[0.05, 0.99]$ (default `0.82`), `.useGreedy` (`true`), `.useEliteCenter` (`true`) |
| `bestFitness`, `bestPosition`, `curve` | Best scalar fitness, `1 × dim` continuous vector, and `1 × MaxFE` best-so-far history |

### KNN Feature-Selection Wrapper

```matlab
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, PopSize, MaxFE, kFold, kKNN)
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, PopSize, MaxFE, kFold, kKNN, opts)
```

- Omitting `opts` or passing `struct()` uses $\alpha = 0.82$ and produces bit-for-bit identical output to the six-argument call.
- Passing `opts.alpha` sweeps the fractional order within $[0.05, 0.99]$ under the same internal 5-fold KNN wrapper protocol:
  $$f(\mathbf{s}) = 0.99\,\mathrm{MCE}_{\mathrm{CV}}(\mathbf{s}) + 0.01\,\frac{\lvert \mathbf{s} \rvert}{D}$$
- Out-of-range, non-finite, complex, or non-scalar `opts`/`opts.alpha` values raise an explicit error.

## Running Experiments and Pure-CSV Analysis

1. **Validate local datasets and optional baselines**:
   ```matlab
   setup
   dsRep  = validate_datasets();
   regRep = register_baselines();
   valRep = validate_baselines();
   ```
2. **Run `A_main.m` (defaults to standalone `FOSCA`, `numRun = 30`, `PopSize = 30`, `MaxFE = 10000`, `kFold = 5`, `kKNN = 5`, `alpha = 0.82`, `holdoutRatio = 0.30`, `splitSeed = 2026`)**:
   ```matlab
   % Default paper configuration on datasets/local/
   rep = A_main();
   
   % Example custom fractional-order batch isolated in its own output folder
   cfg = struct('alpha', 0.75, 'batchId', 'fosca_a075_fe10000_r30');
   rep75 = A_main(cfg);
   ```
   - `A_main` saves `outputs/mat/<batchId>/<dataset>.mat` (`Results`, `splitIdx`, `config`, `datasetHash`, `completed`) and exports 17-significant-digit CSVs: `outputs/csv/<batchId>/<dataset>_runs.csv` and `<dataset>_curves.csv`.
   - With `skipExisting = true`, completed datasets are skipped only when input SHA-256, all config parameters, `splitIdx`, and per-run/curve integrity all match. Mismatched or corrupted files are never overwritten; missing CSVs are re-exported directly from a validated MAT file without rerunning optimization.
3. **Analyze user-generated CSVs**:
   ```matlab
   csvDir = char(rep.csvOutDir);
   sumRep = summarize_results(csvDir);
   friRep = friedman_from_csv(char(sumRep.summaryPath));
   pltRep = plot_convergence(csvDir, struct('outDir', fullfile('outputs', 'figures', char(rep.batchId))));
   ```
   - `friedman_from_csv` ranks full-precision means with average tie ranks and uses `opts.sigLevel = 0.05` (distinct from fractional order $\alpha$). Single-algorithm batches (such as standalone `FOSCA`) skip the Friedman test cleanly with an explicit message.
   - `plot_convergence` averages raw per-FE curves across runs identically for every algorithm without algorithm-specific smoothing.

## Reproducibility Scope

- `A_main.m` introduces deterministic per-dataset outer split persistence (`splitSeed = 2026`, saved in `splitIdx`) and uses `kKNN = 5` (matching the original experimental code; not itemized separately in the article text).
- Raw archived experimental MAT/CSV outputs from the published runs are not redistributed in this repository (published paper figures and tables are included under `figure/` for reference); fresh runs verify the standardized algorithmic and statistical pipeline rather than claiming digit-for-digit reproduction of archived historical runs.

## Verification Matrix

Executed on Windows (`PCWIN64`), MATLAB R2025b Update 5 (`25.2.0.3177638`) with Statistics and Machine Learning Toolbox and Parallel Computing Toolbox via `addpath(fullfile(pwd, 'tests')), verify_fosca_release`:

| Suite / Check | Scope | Result |
|---|---|---|
| `tests/verify_core.m` | Path resolution, clean-room `initialization`, `FOSCA_FE` FE counting/bounds/determinism, zero-dependency `demo()`, `FS_FOSCA_wrapper` 6-arg/`struct()`/`0.82` parity, boundary $\alpha \in \{0.05, 0.99\}$, 13 invalid input guards | PASS (`10/10`; `demo()` `0.0432 -> 0.0015`, `0.0338 s`) |
| `tests/verify_driver_and_deps.m` | 14-row `dataset_manifest.csv` schema & hash checks, honest empty-dir reporting, baseline registration/validation with valid & broken synthetic mocks, `evaluateSubsetKNN`, `runFSAlgorithm`, `A_main` 17-sig-fig MAT/CSV parity, `skipExisting`, MAT-to-CSV re-export, 6 conflict/corruption anti-overwrite guards | PASS (`12/12`; MAT/CSV diff `0.00e+00`, `6/6` conflicts blocked) |
| `tests/verify_analysis.m` | Pure-CSV `summarize_results` mean/sample std parity & missing/duplicate `run_id` errors, `friedman_from_csv` exact tie ranks ($\chi^2 = 7.0000$) & single-alg/insufficient-dataset skips, unsmoothed `plot_convergence` PNG export, MAT-to-CSV re-export parity | PASS (`6/6`; mean/std & curve diff `0.00e+00`) |
| **Total (`verify_fosca_release`)** | Full public synthetic verification suite | **PASS (`28/28`, `23.39 s`)** |
| Local core equivalence (separate archive check) | `algorithms/FOSCA_FE.m` and `algorithms/FS_FOSCA_wrapper.m` vs. original archived `FOSCA2_FE.m` and `FS_FOSCA2_wrapper.m` under identical seeds | PASS (bit-for-bit identical) |
| Third-party baselines (`external/`) & real datasets (`datasets/local/`) | User-supplied external files | Not verified here (not redistributed; validate locally via `validate_datasets()` and `validate_baselines()`) |

## Citation

Machine-readable metadata is available in [CITATION.cff](CITATION.cff). BibTeX for the published article:

```bibtex
@article{xie2026fosca,
  author  = {Xie, Yuhang and Li, Wei and Qin, Bin and Xu, Kai and Gao, Shang},
  title   = {Fractional-Order Memory and Elite-Center-Guided Sine--Cosine Optimization for Feature Selection},
  journal = {Fractal and Fractional},
  volume  = {10},
  number  = {8},
  pages   = {526},
  year    = {2026},
  doi     = {10.3390/fractalfract10080526},
  url     = {https://www.mdpi.com/2504-3110/10/8/526}
}
```

## License

Original source code and documentation authored by Yuhang Xie in this repository are released under the **MIT License** (`Copyright (c) 2026 Yuhang Xie`); see [LICENSE](LICENSE). Third-party exclusions and runtime dependency terms are documented in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
