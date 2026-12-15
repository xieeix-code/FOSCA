# FOSCA

[English](README.md) | [简体中文](README_CN.md)

**FOSCA（分数阶记忆与精英中心引导正余弦特征选择算法，Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Algorithm）** 的官方纯 MATLAB 实现与复现工具包，对应发表于 *Fractal and Fractional* 的论文：

> Yuhang Xie, Wei Li, Bin Qin, Kai Xu, and Shang Gao, "Fractional-Order Memory and Elite-Center-Guided Sine–Cosine Optimization for Feature Selection," *Fractal and Fractional*, vol. 10, no. 8, art. 526, 2026. DOI: [10.3390/fractalfract10080526](https://doi.org/10.3390/fractalfract10080526)

## 研究海报（Poster）

<img src="FOSCA.png" style="zoom:100%;" alt="FOSCA.png" />

## 算法简介

FOSCA 在显式函数评价次数（FE）预算下对正余弦算法（SCA）进行扩展，用于封装式特征选择，包含四项核心机制：

- **三项 Grünwald–Letnikov 分数阶短记忆重构**：基于当前位置与前两代历史位置构造记忆状态，系数为 $c_0 = \alpha$、$c_1 = \frac{1}{2}\alpha(1-\alpha)$、$c_2 = \frac{1}{6}\alpha(1-\alpha)(2-\alpha)$（默认 $\alpha = 0.82$）。
- **动态精英中心引导**：前期结合按适应度加权的精英群体中心引导探索，后期平滑过渡到全局最优引导以增强开发能力。
- **$\alpha$ 耦合非线性衰减因子**：通过 $r_1(\tau, \alpha) = 2(1 - \tau)^{1/\alpha}$（其中 $\tau = \mathrm{FE} / \mathrm{FE}_{\max}$）控制搜索振幅衰减。
- **个体贪婪接收与确定性子集映射**：仅在候选解适应度更优时更新个体，并通过严格阈值（$x_j > 0.5$）与空集最大值修复策略将连续解映射为二值特征子集。

<table>
  <tr>
    <td align="center" valign="top" width="50%">
      <b>FOSCA 核心机制可视化</b>：展示三项分数阶短记忆重构、按适应度加权的动态精英中心引导，以及 &alpha; 耦合非线性振幅衰减的几何更新过程。
      <br /><br />
      <img src="figure/A%20Visualization.png" width="100%" style="zoom:100%;" alt="A Visualization.png" />
    </td>
    <td align="center" valign="top" width="50%">
      <b>FOSCA 算法流程图</b>：呈现显式函数评价次数预算（FE &lt; FE<sub>max</sub>）下的完整迭代流程，涵盖记忆位置重构、动态引导融合、边界处理、二值映射与贪婪接收更新。
      <br /><br />
      <img src="figure/Flowchart.png" width="100%" style="zoom:100%;" alt="Flowchart.png" />
    </td>
  </tr>
</table>

## 主要实验结果

### 主图展示

**论文图形摘要（Graphical Abstract）**：汇总 FOSCA 伪代码、多指标雷达图、Friedman 排名、消融增益热图、性能–稀疏度帕累托前沿、Wilcoxon 秩和检验结果、F1 分数分布以及 14 个数据集（`DS1`–`DS14`）上的归一化综合热图。

<img src="figure/Graphical_Abstract.png" style="zoom:100%;" alt="Graphical_Abstract.png" />

---

**14 个基准数据集上的性能–稀疏度帕累托前沿**：展示 FOSCA、消融变体与 15 种对比算法在 Accuracy、F1-score、Recall 与 Precision 四项指标及平均特征选择比例上的权衡表现。

<img src="figure/Performance--Sparsity%20Pareto%20Fronts%20across%2014%20Datasets.png" style="zoom:100%;" alt="Performance--Sparsity Pareto Fronts across 14 Datasets.png" />

---

**运行时间对比热图与平均耗时汇总**：展示 FOSCA、消融变体与 15 种对比算法在 14 个数据集上的运行耗时（FOSCA 几何平均相对耗时 `1.53×`，算术平均耗时 `379.5`，在 20 个算法/变体中排第 8 快）。

<img src="figure/timearray_runtime_heatmap_average_combined.png" style="zoom:100%;" alt="timearray_runtime_heatmap_average_combined.png" />

---

### 主表展示

**Table 1 — 14 个基准数据集基本信息**：列出 `Data 1`–`Data 14`（`DS1`–`DS14`）的特征维度（18 至 7,129 维）、样本数与类别数。

<img src="figure/Table_01_p14.png" style="zoom:100%;" alt="Table_01_p14.png" />

---

**Table 2 — 分类准确率（Accuracy）对比结果**：展示 FOSCA 与 15 种对比算法在 `DS1`–`DS14` 上的均值（`Avg.`）与标准差（`Std`）。

<img src="figure/Table_02_p15.png" style="zoom:100%;" alt="Table_02_p15.png" />

---

**Table 3 — F1 分数（F1-score）对比结果**：展示 FOSCA 与 15 种对比算法在 `DS1`–`DS14` 上的均值（`Avg.`）与标准差（`Std`）。

<img src="figure/Table_03_p15.png" style="zoom:100%;" alt="Table_03_p15.png" />

## 仓库结构

标为`（仅本地）`的目录已加入 `.gitignore`，不随本仓库再分发，也不会被 Git 跟踪。

```text
FOSCA/
├── README.md、README_CN.md、FOSCA.png、CITATION.cff、LICENSE、THIRD_PARTY_NOTICES.md、.gitignore
├── figure/                                   # 正式论文图表截图
├── setup.m                                   # 配置 MATLAB 搜索路径
├── demo.m                                    # 零外部依赖合成数据特征选择演示
├── A_main.m                                  # 主实验驱动（含划分保存、跳过校验与 CSV 导出）
├── algorithms/
│   ├── FOSCA_FE.m                            # 真实 FE 计数的 FOSCA 核心优化器
│   ├── FS_FOSCA_wrapper.m                    # KNN 封装函数（兼容 6 参数与可选 opts.alpha）
│   └── baselines/                            # 15 个对比算法出处、注册与接口契约校验
│       ├── README.md
│       ├── register_baselines.m
│       ├── validate_baselines.m
│       └── external/                         # （仅本地）用户自行配置的第三方对比算法封装
├── helpers/
│   ├── initialization.m                      # 独立净室实现的均匀盒初始化函数
│   ├── runFSAlgorithm.m                      # FOSCA 与 15 个定刊基线分派器
│   └── evaluateSubsetKNN.m                   # 外测集 KNN 多指标与 ROC 评估函数
├── datasets/
│   ├── DATASET_SETUP.md                      # 数据格式规范与 UCI / ASU 来源说明
│   ├── dataset_manifest.csv                  # 表 1 对应 14 个数据集维度与 SHA-256 清单
│   ├── validate_datasets.m                   # 本地 XLSX 结构与 SHA-256 校验工具
│   └── local/                                # （仅本地）用户自行准备的 DS1–DS14 .xlsx 文件
├── analysis/
│   ├── summarize_results.m                   # 纯 CSV 均值与样本标准差汇总 -> summary.csv
│   ├── friedman_from_csv.m                   # 纯 CSV 指标方向感知 Friedman 排名检验
│   └── plot_convergence.m                    # 纯 CSV 无平滑平均收敛曲线绘制
├── tests/
│   ├── verify_core.m                         # 核心算法、净室初始化、演示与 opts.alpha 检查
│   ├── verify_driver_and_deps.m              # A_main、skipExisting、防覆盖与数据/基线校验测试
│   ├── verify_analysis.m                     # 端到端纯 CSV 汇总、Friedman 与曲线绘图测试
│   └── verify_fosca_release.m                # 公开合成数据总回归入口（28 项检查）
└── outputs/                                  # （仅本地）运行时导出的 MAT、CSV 与图片
```

## 运行环境与依赖

- **基础 MATLAB**：可直接运行 `setup`、`demo`、`algorithms/FOSCA_FE.m`、`helpers/initialization.m`、`analysis/summarize_results.m` 与 `analysis/plot_convergence.m`（已在 Windows `PCWIN64`、MATLAB R2025b Update 5 上验证）。
- **Statistics and Machine Learning Toolbox**：运行 `algorithms/FS_FOSCA_wrapper.m`、`helpers/evaluateSubsetKNN.m`、`A_main.m` 以及 `analysis/friedman_from_csv.m` 中的 `friedman` 时需要。
- **Parallel Computing Toolbox**（可选）：仅在 `A_main.m` 中开启 `useParallel = true` 时需要。
- **本地第三方输入（不随本仓库再分发）**：
  - **14 个基准 `.xlsx` 数据集（`DS1`–`DS14`）**：详见 [datasets/DATASET_SETUP.md](datasets/DATASET_SETUP.md)。
  - **15 个外部对比算法封装**：详见 [algorithms/baselines/README.md](algorithms/baselines/README.md)。

## 快速开始（零外部依赖）

在 MATLAB 中切换至仓库根目录后直接运行：

```matlab
% 1. 配置仓库搜索路径
setup

% 2. 运行零外部依赖的合成数据演示
demo

% 3. 运行全套合成数据回归验收测试（共 28 项）
addpath(fullfile(pwd, 'tests')), verify_fosca_release
```

## 核心接口说明

### 核心优化器

```matlab
[bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj)
[bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj, opts)
```

| 参数 / 返回值 | 说明 |
|---|---|
| `N`、`MaxFE`、`dim` | 种群规模、最大真实函数评价次数、搜索维度 |
| `lb`、`ub` | 搜索下界与上界（标量或 `1 × dim` 向量） |
| `fobj` | 目标函数句柄，输入 `1 × dim` 行向量，返回待最小化的标量适应度 |
| `opts` | 可选结构体：`.alpha` $\in [0.05, 0.99]$（默认 `0.82`）、`.useGreedy`（默认 `true`）、`.useEliteCenter`（默认 `true`） |
| `bestFitness`、`bestPosition`、`curve` | 最优适应度标量、`1 × dim` 连续决策向量、`1 × MaxFE` 逐次最优收敛曲线 |

### KNN 特征选择封装函数

```matlab
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, PopSize, MaxFE, kFold, kKNN)
[bestFitness, bestSubset, curve] = FS_FOSCA_wrapper(X_train, Y_train, PopSize, MaxFE, kFold, kKNN, opts)
```

- 省略 `opts` 或传入 `struct()` 时默认使用 $\alpha = 0.82$，输出与原六参数接口逐位一致。
- 传入 `opts.alpha` 可在 $[0.05, 0.99]$ 内扫描分数阶参数，且严格复用同一内部 5 折 KNN 适应度协议：
  $$f(\mathbf{s}) = 0.99\,\mathrm{MCE}_{\mathrm{CV}}(\mathbf{s}) + 0.01\,\frac{\lvert \mathbf{s} \rvert}{D}$$
- 越界、非有限、复数或非标量结构体输入均会直接报错并提示有效范围。

## 运行实验与纯 CSV 分析流程

1. **校验本地数据集与可选基线算法**：
   ```matlab
   setup
   dsRep  = validate_datasets();
   regRep = register_baselines();
   valRep = validate_baselines();
   ```
2. **运行 `A_main.m`（默认仅运行 `FOSCA`，`numRun = 30`、`PopSize = 30`、`MaxFE = 10000`、`kFold = 5`、`kKNN = 5`、`alpha = 0.82`、`holdoutRatio = 0.30`、`splitSeed = 2026`）**：
   ```matlab
   % 按论文默认配置运行 datasets/local/ 下的全部数据集
   rep = A_main();

   % 示例：在独立批次目录中运行不同分数阶配置
   cfg = struct('alpha', 0.75, 'batchId', 'fosca_a075_fe10000_r30');
   rep75 = A_main(cfg);
   ```
   - `A_main` 将每个数据集的 `Results`、`splitIdx`、`config`、`datasetHash`、`completed` 原子保存至 `outputs/mat/<batchId>/<dataset>.mat`，并同步以 17 位有效数字导出 `outputs/csv/<batchId>/<dataset>_runs.csv` 与 `<dataset>_curves.csv`。
   - 开启 `skipExisting = true` 时，仅当输入 SHA-256、全部配置项、`splitIdx` 以及逐次指标/曲线长度全部通过核验后才跳过计算；已有结果若配置不符或文件损坏，一律拒绝覆盖并列明差异；若有效 MAT 缺失对应 CSV，则直接无损补导而无需重跑优化。
3. **对自产 CSV 执行统计汇总与基础绘图**：
   ```matlab
   csvDir = char(rep.csvOutDir);
   sumRep = summarize_results(csvDir);
   friRep = friedman_from_csv(char(sumRep.summaryPath));
   pltRep = plot_convergence(csvDir, struct('outDir', fullfile('outputs', 'figures', char(rep.batchId))));
   ```
   - `friedman_from_csv` 基于全精度均值与并列平均秩执行检验，显著性水平使用独立参数 `opts.sigLevel = 0.05`（与分数阶 $\alpha$ 分离）；单算法批次（如仅运行 `FOSCA`）或共同数据集不足 2 个时明确提示原因并跳过。
   - `plot_convergence` 对所有算法按相同规则计算逐 FE 跨运行均值曲线，不对特定算法做单独平滑。

## 复现范围说明

- `A_main.m` 新增的固定外部分区种子（`splitSeed = 2026`，随 `splitIdx` 持久化）属于复现实验增强设置；内外 KNN 邻居数 `kKNN = 5` 来自实验代码，定刊正文未单独列明。
- 本仓库不预置历史论文原始运行 MAT/CSV 结果文件（正式论文图表截图存放于 `figure/` 供参考）；本地重新运行验证的是标准化算法与统计流程，不承诺重跑后与历史归档表格逐位一致。

## 实测验证矩阵

在 Windows（`PCWIN64`）、MATLAB R2025b Update 5（`25.2.0.3177638`，已安装 Statistics and Machine Learning Toolbox 与 Parallel Computing Toolbox）下通过 `addpath(fullfile(pwd, 'tests')), verify_fosca_release` 实测结果如下：

| 验证套件 / 检查项 | 覆盖范围 | 实测结果 |
|---|---|---|
| `tests/verify_core.m` | 路径解析、净室 `initialization`、`FOSCA_FE` 精确 FE 计数/边界/确定性、零依赖 `demo()`、`FS_FOSCA_wrapper` 六参数/`struct()`/`0.82` 一致性、边界 $\alpha \in \{0.05, 0.99\}$ 及 13 项非法输入拦截 | 通过（`10/10`；`demo()` `0.0432 -> 0.0015`，耗时 `0.0338 s`） |
| `tests/verify_driver_and_deps.m` | 14 行 `dataset_manifest.csv` 结构与哈希校验、空目录诚实报告、正常/损坏合成基线注册与契约校验、`evaluateSubsetKNN`、`runFSAlgorithm`、`A_main` 17 位 MAT/CSV 一致性、`skipExisting`、MAT 补导 CSV 及 6 类冲突防覆盖拦截 | 通过（`12/12`；MAT/CSV 误差 `0.00e+00`，`6/6` 冲突拦截成功） |
| `tests/verify_analysis.m` | 纯 CSV `summarize_results` 均值/样本标准差一致性及缺/重 `run_id` 拦截、`friedman_from_csv` 精确并列秩（$\chi^2 = 7.0000$）与单算法/数据不足跳过、无平滑 `plot_convergence` PNG 导出、MAT 补导 CSV 一致性 | 通过（`6/6`；均值/标准差与曲线误差 `0.00e+00`） |
| **总套件（`verify_fosca_release`）** | 公开合成数据全量回归验证 | **通过（`28/28`，耗时 `23.39 s`）** |
| 本地核心数值等价性（另行本地核验） | `algorithms/FOSCA_FE.m`、`algorithms/FS_FOSCA_wrapper.m` 与历史归档原版 `FOSCA2_FE.m`、`FS_FOSCA2_wrapper.m` 同种子比对 | 通过（逐位等价） |
| 第三方基线（`external/`）与真实数据集（`datasets/local/`） | 用户本地配置项 | 未在本套公开测试中实测（未再分发；配置后请本地运行 `validate_datasets()` 与 `validate_baselines()`） |

## 引用方式

机器可读引用元数据见 [CITATION.cff](CITATION.cff)，论文 BibTeX 如下：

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

## 许可协议

本仓库中由 Yuhang Xie 独立编写的源码与文档采用 **MIT License**（`Copyright (c) 2026 Yuhang Xie`），详见 [LICENSE](LICENSE)。第三方排除项与运行工具箱说明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
