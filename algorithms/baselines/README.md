# Baseline Algorithms (Local External Configuration)

This repository does not redistribute third-party baseline implementations whose upstream redistribution terms have not been verified. Place locally prepared baseline wrappers and optimizers inside `algorithms/baselines/external/` (excluded from Git via `.gitignore`), then verify path resolution and interface compliance using `register_baselines()` and `validate_baselines()`.

## Expected Wrapper Contract

Each locally provided baseline wrapper must match the six-argument feature-selection interface expected by `helpers/runFSAlgorithm.m`:

```matlab
[bestFitness, bestSubset, curve] = FS_<Alg>_wrapper(X_train, Y_train, PopSize, MaxFE, kFold, kKNN)
```

| Argument / Return | Requirement |
|---|---|
| `X_train` | Numeric training feature matrix ($N_{\mathrm{train}} \times D$) |
| `Y_train` | Training class labels ($N_{\mathrm{train}} \times 1$) |
| `PopSize` | Population size (positive integer; paper setting: `30`) |
| `MaxFE` | Maximum number of real function evaluations (positive integer; paper setting: `10000`) |
| `kFold` | Internal cross-validation folds on `X_train` (paper setting: `5`) |
| `kKNN` | Number of nearest neighbors for standardized KNN (code setting: `5`) |
| `bestFitness` | Finite real scalar attaining the minimum wrapper objective |
| `bestSubset` | Binary/logical vector of length $D$ with at least one selected feature |
| `curve` | Finite numeric vector of length `MaxFE` recording non-increasing best-so-far fitness |

All wrappers in a fair comparison should evaluate the same wrapper objective used by `FS_FOSCA_wrapper.m`:

$$
f(\mathbf{s}) = 0.99\,\mathrm{MCE}_{\mathrm{CV}}(\mathbf{s}) + 0.01\,\frac{\lvert \mathbf{s} \rvert}{D}
$$

with fixed strict thresholding ($x_j > 0.5$) and argmax empty-subset repair. If an external optimizer calls `initialization(N, dim, ub, lb)`, the repository supplies a clean-room implementation at `helpers/initialization.m` that is never shadowed by `algorithms/baselines/external/`.

## Provenance Registry (15 Paper Baselines)

| Algorithm | Expected Wrapper File | Reference & DOI | Redistribution Status |
|---|---|---|---|
| `MPA` | `FS_MPA_wrapper.m` | Faramarzi et al., *Expert Syst. Appl.*, 2020, 152, 113377, DOI: [10.1016/j.eswa.2020.113377](https://doi.org/10.1016/j.eswa.2020.113377) | Not redistributed |
| `HHO` | `FS_HHO_wrapper.m` | Heidari et al., *Future Gener. Comput. Syst.*, 2019, 97, 849–872, DOI: [10.1016/j.future.2019.02.028](https://doi.org/10.1016/j.future.2019.02.028); FS context: Peng et al., *J. Adv. Res.*, 2023, 53, 261–278, DOI: [10.1016/j.jare.2023.01.014](https://doi.org/10.1016/j.jare.2023.01.014) | Not redistributed |
| `PSO` | `FS_PSO_wrapper.m` | Kennedy & Eberhart, *Proc. IEEE ICNN*, 1995, 4, 1942–1948, DOI: [10.1109/ICNN.1995.488968](https://doi.org/10.1109/ICNN.1995.488968) | Not redistributed |
| `SSA` | `FS_SSA_wrapper.m` | Mirjalili et al., *Adv. Eng. Softw.*, 2017, 114, 163–191, DOI: [10.1016/j.advengsoft.2017.07.002](https://doi.org/10.1016/j.advengsoft.2017.07.002); FS context: Tubishat et al., *Expert Syst. Appl.*, 2021, 164, 113873, DOI: [10.1016/j.eswa.2020.113873](https://doi.org/10.1016/j.eswa.2020.113873) | Not redistributed |
| `GA` | `FS_GA_wrapper.m` | Holland (1975); FS context: Zhou et al., *IEEE Trans. Cybern.*, 2022, 53, 6858–6869, DOI: [10.1109/tcyb.2022.3163577](https://doi.org/10.1109/tcyb.2022.3163577) | Not redistributed |
| `GWO` | `FS_GWO_wrapper.m` | Mirjalili et al., *Adv. Eng. Softw.*, 2014, 69, 46–61, DOI: [10.1016/j.advengsoft.2013.12.007](https://doi.org/10.1016/j.advengsoft.2013.12.007); FS context: Emary et al., *Neurocomputing*, 2016, 172, 371–381, DOI: [10.1016/j.neucom.2015.06.083](https://doi.org/10.1016/j.neucom.2015.06.083) | Not redistributed |
| `WOA` | `FS_WOA_wrapper.m` | Mirjalili & Lewis, *Adv. Eng. Softw.*, 2016, 95, 51–67, DOI: [10.1016/j.advengsoft.2016.01.008](https://doi.org/10.1016/j.advengsoft.2016.01.008); FS context: Mafarja & Mirjalili, *Appl. Soft Comput.*, 2018, 62, 441–453, DOI: [10.1016/j.asoc.2017.11.006](https://doi.org/10.1016/j.asoc.2017.11.006) | Not redistributed |
| `SCA` | `FS_SCA_wrapper.m` | Mirjalili, *Knowl.-Based Syst.*, 2016, 96, 120–133, DOI: [10.1016/j.knosys.2015.12.022](https://doi.org/10.1016/j.knosys.2015.12.022) | Not redistributed |
| `DE` | `FS_DE_wrapper.m` | Storn & Price, *J. Glob. Optim.*, 1997, 11, 341–359, DOI: [10.1023/A:1008202821328](https://doi.org/10.1023/A:1008202821328); FS context: Wang et al., *Pattern Recognit.*, 2023, 140, 109523, DOI: [10.1016/j.patcog.2023.109523](https://doi.org/10.1016/j.patcog.2023.109523) | Not redistributed |
| `LSHADE` | `FS_LSHADE_wrapper.m` | Tanabe & Fukunaga, *IEEE CEC*, 2014, DOI: [10.1109/CEC.2014.6900380](https://doi.org/10.1109/CEC.2014.6900380); paper cites Piotrowski, *Inf. Sci.*, 2018, 468, 117–141, DOI: [10.1016/j.ins.2018.08.030](https://doi.org/10.1016/j.ins.2018.08.030) | Not redistributed |
| `JADE` | `FS_JADE_wrapper.m` | Zhang & Sanderson, *IEEE Trans. Evol. Comput.*, 2009, 13, 945–958, DOI: [10.1109/tevc.2009.2014613](https://doi.org/10.1109/tevc.2009.2014613) | Not redistributed |
| `OBSCA` | `FS_OBSCA_wrapper.m` | Abd Elaziz, Oliva, & Xiong, *Expert Syst. Appl.*, 2017, 90, 484–500, DOI: [10.1016/j.eswa.2017.07.043](https://doi.org/10.1016/j.eswa.2017.07.043) | Not redistributed |
| `M-SCA` | `FS_mSCA_wrapper.m` | Gupta, Deep, Mirjalili, & Kim, *Expert Syst. Appl.*, 2020, 154, 113395, DOI: [10.1016/j.eswa.2020.113395](https://doi.org/10.1016/j.eswa.2020.113395) | Not redistributed |
| `MTVSCA` | `FS_MTVSCA_wrapper.m` | Nadimi-Shahraki et al., *Clust. Comput.*, 2024, 27, 13471–13515, DOI: [10.1007/s10586-024-04602-4](https://doi.org/10.1007/s10586-024-04602-4) | Not redistributed |
| `FOPSO` | `FS_FOPSO_wrapper.m` | Solteiro Pires et al., *Nonlinear Dyn.*, 2010, 61, 295–301, DOI: [10.1007/s11071-009-9649-y](https://doi.org/10.1007/s11071-009-9649-y) | Not redistributed |

## Registration and Validation Workflow

1. Place locally obtained baseline wrappers and their supporting `.m` files inside `algorithms/baselines/external/` (either directly or in per-algorithm subfolders).
2. Register paths and inspect availability:
   ```matlab
   setup
   reg = register_baselines();
   disp(reg.registry)
   ```
3. Run synthetic interface contract checks on all installed baselines:
   ```matlab
   val = validate_baselines();
   disp(val.summary)
   ```
