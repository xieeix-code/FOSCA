# FOSCA

Official MATLAB implementation of **FOSCA (Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Optimization for Feature Selection)** accompanying the *Fractal and Fractional* article:

> Yuhang Xie, Wei Li, Bin Qin, Kai Xu, and Shang Gao, "Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Optimization for Feature Selection," *Fractal and Fractional*, vol. 10, no. 8, art. 526, 2026. DOI: [10.3390/fractalfract10080526](https://doi.org/10.3390/fractalfract10080526)

## Overview

FOSCA enhances the internal continuous search dynamics of the Sine Cosine Algorithm (SCA) for wrapper-based feature selection under an exact function-evaluation (FE) budget:

- **Short-memory Grünwald–Letnikov fractional position reconstruction** using the current and two preceding states weighted by $(c_0, c_1, c_2)$ derived from fractional order $\alpha \in [0.05, 0.99]$ (default $\alpha = 0.82$).
- **Dynamic fitness-weighted elite-center guidance** contracting the active elite set from $\max(1, \operatorname{round}(N/2))$ toward the incumbent global best via $\eta = \tau^{3/2}$.
- **$\alpha$-coupled nonlinear amplitude decay** $r_1 = 2(1 - \tau)^{1/\alpha}$ suppressing late-stage discrete oscillation.
- **Greedy individual acceptance** with deterministic thresholding ($x_j > 0.5$) and argmax empty-subset repair.

## Repository Layout (Commit 1: Core & Standalone Demo)

```text
FOSCA/
├── algorithms/
│   ├── FOSCA_FE.m            # Core FE-budgeted FOSCA optimizer
│   └── FS_FOSCA_wrapper.m    # 5-fold KNN wrapper (supports optional opts.alpha)
├── helpers/
│   └── initialization.m      # Clean-room uniform box initialization
├── tests/
│   └── verify_core.m         # Synthetic verification suite for core, wrapper, and demo
├── setup.m                   # Path configuration helper
├── demo.m                    # Zero-dependency synthetic feature-selection demo
├── LICENSE                   # MIT License (Copyright (c) 2026 Yuhang Xie)
├── .gitignore
└── README.md
```

## Requirements

- **Core optimizer and `demo.m`**: base MATLAB (verified target: MATLAB R2025b on Windows); zero external datasets, third-party baselines, or toolboxes required.
- **`FS_FOSCA_wrapper.m`**: requires **Statistics and Machine Learning Toolbox** (`cvpartition`, `fitcknn`).

## Quick Start

From the repository root in MATLAB:

```matlab
% 1. Add repository directories to MATLAB path
setup

% 2. Run zero-dependency synthetic feature-selection demo
demo

% 3. Run core verification suite
run(fullfile('tests', 'verify_core.m'))
```

## Wrapper Interface

```matlab
% Default fractional order (alpha = 0.82), backward-compatible 6-argument call
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, 30, 10000, 5, 5);

% Custom fractional order via optional 7th argument (valid range: [0.05, 0.99])
opts = struct('alpha', 0.75);
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, 30, 10000, 5, 5, opts);
```

Wrapper fitness minimizes $0.99\,\mathrm{MCE}_{\mathrm{CV}} + 0.01\,\lvert S\rvert / D$ with standardized $K=5$ KNN ($K=5$ comes from the codebase; it was not listed explicitly in the paper text) and a fresh 5-fold `cvpartition` per objective call.

## Citation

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

Original source code and documentation authored by Yuhang Xie are released under the **MIT License** (`Copyright (c) 2026 Yuhang Xie`); see [LICENSE](LICENSE).
