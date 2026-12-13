function report = A_main(userCfg)
% A_MAIN Main feature-selection experiment driver for FOSCA.
%
% Implements the published experimental protocol (Fractal and Fractional,
% 2026, 10(8), 526) with reproducible per-dataset split persistence,
% integrity-checked dataset-level resumption (skipExisting), and automatic
% full-precision CSV export for downstream pure-CSV analysis.
%
% Syntax:
%   report = A_main()
%   report = A_main(userCfg)
%
% Optional userCfg struct fields (defaults match the paper main setup):
%   algNames       - Cell array / string array of methods (default: {'FOSCA'}).
%                    External baselines must first be installed under
%                    algorithms/baselines/external/ and registered via
%                    register_baselines().
%   numRun         - Independent runs per algorithm (default: 30).
%   PopSize        - Population size (default: 30).
%   MaxFE          - Real function evaluation budget (default: 10000).
%   kFold          - Internal CV folds on training split (default: 5).
%   kKNN           - KNN neighbors for inner/outer evaluation (default: 5).
%   alpha          - Fractional order for FOSCA in [0.05, 0.99] (default: 0.82).
%   holdoutRatio   - Stratified outer test split ratio in (0, 1) (default: 0.30).
%   splitSeed      - Reproducibility enhancement: RNG seed applied per dataset
%                    before the 70/30 holdout split so all algorithms, runs,
%                    and alpha sweeps share identical outer indices (default: 2026).
%   batchId        - Output batch folder name isolating MAT and CSV artifacts
%                    under outputs/mat/<batchId>/ and outputs/csv/<batchId>/.
%                    Default: auto-derived from alpha, MaxFE, and numRun.
%   skipExisting   - Skip already completed datasets only when input SHA-256,
%                    config, splitIdx, and result integrity all match (default: true).
%                    Existing mismatched/corrupted files are NEVER overwritten.
%   useParallel    - Use parfor across runs (requires Parallel Computing Toolbox;
%                    default: false).
%   dataDir        - Directory containing .xlsx datasets (default: datasets/local/).
%   outputRoot     - Output base directory (default: outputs/).
%   targetDatasets - Optional subset of dataset basenames (without .xlsx).
%                    Default: {} (process all .xlsx files found in dataDir).
%
% Dependencies:
%   - Statistics and Machine Learning Toolbox (cvpartition, fitcknn, confusionmat, perfcurve)
%   - Parallel Computing Toolbox (optional, only when useParallel = true)

    repoRoot = fileparts(mfilename('fullpath'));
    addpath(repoRoot);
    setup();

    if ~exist('fitcknn', 'file') || ~exist('cvpartition', 'file')
        error('FOSCA:MissingToolbox', ...
            'A_main requires Statistics and Machine Learning Toolbox (fitcknn, cvpartition).');
    end

    if nargin < 1 || isempty(userCfg)
        userCfg = struct();
    end
    cfg = parseConfig(userCfg, repoRoot);

    % Verify parallel toolbox only when requested
    if cfg.useParallel
        if ~license('test', 'Distrib_Computing_Toolbox') || isempty(which('parfor'))
            error('FOSCA:MissingParallelToolbox', ...
                'useParallel = true requires Parallel Computing Toolbox.');
        end
    end

    % Verify all requested external baselines are installed before starting
    verifyRequestedAlgorithmsInstalled(cfg.algNames);

    % Discover datasets in dataDir (ordered by dataset_manifest.csv when matching)
    [dsList, idMap] = discoverDatasets(cfg.dataDir, cfg.targetDatasets, ...
        fullfile(repoRoot, 'datasets', 'dataset_manifest.csv'));
    if isempty(dsList)
        error('FOSCA:NoDatasetsFound', ...
            ['No matching .xlsx datasets found in "%s". ' ...
             'See datasets/DATASET_SETUP.md to configure local benchmark inputs.'], ...
            cfg.dataDir);
    end

    matOutDir = fullfile(cfg.outputRoot, 'mat', cfg.batchId);
    csvOutDir = fullfile(cfg.outputRoot, 'csv', cfg.batchId);
    if ~isfolder(matOutDir); mkdir(matOutDir); end
    if ~isfolder(csvOutDir); mkdir(csvOutDir); end

    savedConfig = buildSavedConfig(cfg);
    nDS = numel(dsList);
    dsReports = repmat(struct( ...
        'datasetId', "", 'datasetName', "", 'datasetHash', "", ...
        'matPath', "", 'runsCsvPath', "", 'curvesCsvPath', "", ...
        'action', "", 'completed', false, 'mismatches', {{}}), nDS, 1);

    fprintf('=================================================================\n');
    fprintf('FOSCA Experiment Driver (A_main)\n');
    fprintf('Batch     : %s\n', cfg.batchId);
    fprintf('Algorithms: %s\n', strjoin(cfg.algNames, ', '));
    fprintf('Budget    : numRun=%d, PopSize=%d, MaxFE=%d, kFold=%d, kKNN=%d, alpha=%.4g\n', ...
        cfg.numRun, cfg.PopSize, cfg.MaxFE, cfg.kFold, cfg.kKNN, cfg.alpha);
    fprintf('Split     : holdout=%.2f, splitSeed=%d (reproducibility setting)\n', ...
        cfg.holdoutRatio, cfg.splitSeed);
    fprintf('Datasets  : %d found in %s\n', nDS, cfg.dataDir);
    fprintf('=================================================================\n');

    for d = 1:nDS
        dsFile      = dsList(d).fullPath;
        datasetName = dsList(d).name;
        if isKey(idMap, datasetName)
            datasetId = idMap(datasetName);
        else
            datasetId = datasetName;
        end

        fprintf('\n[%d/%d] Dataset: %s (%s)\n', d, nDS, datasetId, datasetName);

        [X, Y] = loadDatasetTable(dsFile);
        nSamples = size(X, 1);
        nFeat    = size(X, 2);
        datasetHash = computeFileSHA256(dsFile);

        % Deterministic outer 70/30 stratified split shared across all algorithms & runs
        rng(cfg.splitSeed, 'twister');
        cvOuter = cvpartition(Y, 'HoldOut', cfg.holdoutRatio);
        expectedSplit = struct( ...
            'train', find(training(cvOuter)), ...
            'test',  find(test(cvOuter)), ...
            'holdoutRatio', cfg.holdoutRatio, ...
            'splitSeed',    cfg.splitSeed);

        matPath       = fullfile(matOutDir, [datasetName '.mat']);
        runsCsvPath   = fullfile(csvOutDir, [datasetName '_runs.csv']);
        curvesCsvPath = fullfile(csvOutDir, [datasetName '_curves.csv']);

        rec = dsReports(d);
        rec.datasetId     = string(datasetId);
        rec.datasetName   = string(datasetName);
        rec.datasetHash   = datasetHash;
        rec.matPath       = string(matPath);
        rec.runsCsvPath   = string(runsCsvPath);
        rec.curvesCsvPath = string(curvesCsvPath);

        if isfile(matPath)
            [isValidExisting, existingData, mismatches] = validateExistingMat( ...
                matPath, datasetId, datasetName, datasetHash, nSamples, nFeat, ...
                savedConfig, expectedSplit);

            if cfg.skipExisting && isValidExisting
                if ~isfile(runsCsvPath) || ~isfile(curvesCsvPath)
                    exportDatasetCSVs(existingData.Results, existingData.config, ...
                        datasetId, datasetName, runsCsvPath, curvesCsvPath);
                    rec.action = "skipped_reexported_csv";
                    fprintf('  -> Valid MAT reused; missing CSV(s) re-exported without rerunning optimization.\n');
                else
                    rec.action = "skipped";
                    fprintf('  -> Valid MAT and CSVs verified; dataset skipped (splitIdx reused).\n');
                end
                rec.completed = true;
                dsReports(d) = rec;
                continue;
            end

            if ~cfg.skipExisting && isValidExisting
                mismatches{end+1} = 'skipExisting is false, but an existing MAT file is present in this batch directory.'; %#ok<AGROW>
            end
            rec.action     = "rejected_existing";
            rec.completed  = false;
            rec.mismatches = mismatches;
            dsReports(d)   = rec;

            fprintf('  [CONFLICT] Existing result file NOT overwritten: %s\n', matPath);
            for mIdx = 1:numel(mismatches)
                fprintf('    - %s\n', mismatches{mIdx});
            end
            error('FOSCA:ExistingOutputConflict', ...
                ['Existing MAT for dataset "%s" (%s) cannot be reused and will not be ' ...
                 'overwritten. Use a new batchId or outputRoot. Discrepancies:\n  - %s'], ...
                datasetName, matPath, strjoin(mismatches, '\n  - '));
        end

        % Fresh computation for this dataset
        splitIdx = expectedSplit;
        X_train = X(splitIdx.train, :);
        Y_train = Y(splitIdx.train);
        X_test  = X(splitIdx.test, :);
        Y_test  = Y(splitIdx.test);

        nAlg = numel(cfg.algNames);
        Results = initResultsStruct(cfg.algNames, cfg.numRun, cfg.alpha);

        for a = 1:nAlg
            algName = cfg.algNames{a};
            fprintf('  Algorithm [%d/%d]: %s (%d runs)\n', a, nAlg, algName, cfg.numRun);

            fit_run  = inf(1, cfg.numRun);
            sub_run  = cell(1, cfg.numRun);
            cg_run   = cell(1, cfg.numRun);
            nf_run   = nan(1, cfg.numRun);
            cm_run   = cell(1, cfg.numRun);
            mce_run  = nan(1, cfg.numRun);
            pre_run  = nan(1, cfg.numRun);
            acc_run  = nan(1, cfg.numRun);
            rec_run  = nan(1, cfg.numRun);
            f1_run   = nan(1, cfg.numRun);
            roc_run  = cell(1, cfg.numRun);
            time_run = nan(1, cfg.numRun);

            popSz = cfg.PopSize;
            maxFe = cfg.MaxFE;
            kF    = cfg.kFold;
            kK    = cfg.kKNN;
            algAlpha = cfg.alpha;

            if cfg.useParallel
                parfor r = 1:cfg.numRun
                    [fit_run(r), sub_run{r}, cg_run{r}, nf_run(r), cm_run{r}, ...
                     mce_run(r), pre_run(r), acc_run(r), rec_run(r), f1_run(r), ...
                     roc_run{r}, time_run(r)] = executeSingleRun( ...
                        algName, X_train, Y_train, X_test, Y_test, ...
                        popSz, maxFe, kF, kK, algAlpha, r);
                end
            else
                for r = 1:cfg.numRun
                    [fit_run(r), sub_run{r}, cg_run{r}, nf_run(r), cm_run{r}, ...
                     mce_run(r), pre_run(r), acc_run(r), rec_run(r), f1_run(r), ...
                     roc_run{r}, time_run(r)] = executeSingleRun( ...
                        algName, X_train, Y_train, X_test, Y_test, ...
                        popSz, maxFe, kF, kK, algAlpha, r);
                end
            end

            Results(a).Fitness   = fit_run;
            Results(a).Subset    = sub_run;
            Results(a).cg        = cg_run;
            Results(a).NumFeat   = nf_run;
            Results(a).ConfMat   = cm_run;
            Results(a).MCE       = mce_run;
            Results(a).Precision = pre_run;
            Results(a).Accuracy  = acc_run;
            Results(a).Recall    = rec_run;
            Results(a).F1        = f1_run;
            Results(a).ROC       = roc_run;
            Results(a).Time      = time_run;
            Results(a).meanTime  = mean(time_run);

            [bestFitVal, bestIdx]      = min(fit_run);
            Results(a).bestFitness     = bestFitVal;
            Results(a).bestRunIdx      = bestIdx;
            Results(a).bestSubset      = sub_run{bestIdx};
            Results(a).bestcg          = cg_run{bestIdx};
            Results(a).bestNumFeat     = nf_run(bestIdx);
            Results(a).bestConfMat     = cm_run{bestIdx};
            Results(a).bestMCE         = mce_run(bestIdx);
            Results(a).bestPrecision   = pre_run(bestIdx);
            Results(a).bestAccuracy    = acc_run(bestIdx);
            Results(a).bestRecall      = rec_run(bestIdx);
            Results(a).bestF1          = f1_run(bestIdx);
            Results(a).bestROC         = roc_run{bestIdx};
        end

        % Integrity check BEFORE setting completed = true and persisting
        intErrors = validateResultsIntegrity(Results, savedConfig, nFeat);
        if ~isempty(intErrors)
            error('FOSCA:IntegrityCheckFailed', ...
                'Computed results for %s failed integrity check:\n  - %s', ...
                datasetName, strjoin(intErrors, '\n  - '));
        end

        config    = savedConfig; %#ok<NASGU>
        completed = true; %#ok<NASGU>
        tmpMatPath = [matPath '.tmp.mat'];
        save(tmpMatPath, 'Results', 'splitIdx', 'config', ...
            'datasetId', 'datasetName', 'datasetHash', 'completed', '-v7.3');
        movefile(tmpMatPath, matPath, 'f');

        exportDatasetCSVs(Results, savedConfig, datasetId, datasetName, runsCsvPath, curvesCsvPath);

        rec.action    = "computed";
        rec.completed = true;
        dsReports(d)  = rec;
        fprintf('  -> Completed & exported: MAT + runs CSV + curves CSV.\n');
    end

    report = struct( ...
        'config', savedConfig, ...
        'batchId', string(cfg.batchId), ...
        'matOutDir', string(matOutDir), ...
        'csvOutDir', string(csvOutDir), ...
        'datasets', dsReports);
end


function [fitVal, bestSub, curve, nFeatSel, cm, mce, pre, acc, rec, f1, rocInfo, elapsed] = ...
    executeSingleRun(algName, X_train, Y_train, X_test, Y_test, PopSize, MaxFE, kFold, kKNN, alphaVal, runSeed)

    rng(runSeed, 'twister');
    t0 = tic;
    if strcmpi(algName, 'FOSCA')
        [fitVal, bestSub, curve] = runFSAlgorithm( ...
            algName, X_train, Y_train, PopSize, MaxFE, kFold, kKNN, struct('alpha', alphaVal));
    else
        [fitVal, bestSub, curve] = runFSAlgorithm( ...
            algName, X_train, Y_train, PopSize, MaxFE, kFold, kKNN);
    end
    elapsed = toc(t0);

    bestSub = reshape(double(logical(bestSub)), 1, []);
    curve   = reshape(double(curve), 1, []);
    nFeatSel = sum(bestSub);

    [cm, mce, pre, acc, rec, f1, rocInfo] = evaluateSubsetKNN( ...
        bestSub, X_train, Y_train, X_test, Y_test, kKNN);
end


function cfg = parseConfig(userCfg, repoRoot)
    if ~isstruct(userCfg) || ~isscalar(userCfg)
        error('FOSCA:InvalidConfig', 'userCfg must be a scalar struct.');
    end

    cfg = struct();
    cfg.algNames       = {'FOSCA'};
    cfg.numRun         = 30;
    cfg.PopSize        = 30;
    cfg.MaxFE          = 10000;
    cfg.kFold          = 5;
    cfg.kKNN           = 5;
    cfg.alpha          = 0.82;
    cfg.holdoutRatio   = 0.30;
    cfg.splitSeed      = 2026;
    cfg.batchId        = '';
    cfg.skipExisting   = true;
    cfg.useParallel    = false;
    cfg.dataDir        = fullfile(repoRoot, 'datasets', 'local');
    cfg.outputRoot     = fullfile(repoRoot, 'outputs');
    cfg.targetDatasets = {};

    knownFields = fieldnames(cfg);
    inFields = fieldnames(userCfg);
    for i = 1:numel(inFields)
        if ~ismember(inFields{i}, knownFields)
            error('FOSCA:UnknownConfigField', ...
                'Unknown configuration field: "%s".', inFields{i});
        end
        cfg.(inFields{i}) = userCfg.(inFields{i});
    end

    % Normalize and validate algNames
    if ischar(cfg.algNames)
        cfg.algNames = {strtrim(cfg.algNames)};
    elseif isstring(cfg.algNames) || iscellstr(cfg.algNames) || iscell(cfg.algNames)
        cfg.algNames = cellfun(@(s) strtrim(char(s)), cellstr(string(cfg.algNames(:).')), 'UniformOutput', false);
    else
        error('FOSCA:InvalidConfig', 'algNames must be a cellstr or string array.');
    end
    if isempty(cfg.algNames) || any(cellfun(@isempty, cfg.algNames))
        error('FOSCA:InvalidConfig', 'algNames must be a non-empty list of algorithm names.');
    end
    allowedAlgs = {'FOSCA','MPA','HHO','PSO','SSA','GA','GWO','WOA','SCA', ...
                   'DE','LSHADE','JADE','OBSCA','M-SCA','MTVSCA','FOPSO'};
    canonicalAlgs = cell(size(cfg.algNames));
    for i = 1:numel(cfg.algNames)
        idx = find(strcmpi(allowedAlgs, cfg.algNames{i}), 1);
        if isempty(idx)
            error('FOSCA:UnknownAlgorithm', ...
                'Unsupported algorithm "%s". Supported methods: %s.', ...
                cfg.algNames{i}, strjoin(allowedAlgs, ', '));
        end
        canonicalAlgs{i} = allowedAlgs{idx};
    end
    if numel(unique(canonicalAlgs)) ~= numel(canonicalAlgs)
        error('FOSCA:DuplicateAlgorithm', 'algNames must not contain duplicate entries.');
    end
    cfg.algNames = canonicalAlgs;

    validatePosInt(cfg.numRun,  'numRun',  1);
    validatePosInt(cfg.PopSize, 'PopSize', 1);
    validatePosInt(cfg.MaxFE,   'MaxFE',   1);
    validatePosInt(cfg.kFold,   'kFold',   2);
    validatePosInt(cfg.kKNN,    'kKNN',    1);

    if ~isnumeric(cfg.alpha) || ~isreal(cfg.alpha) || ~isscalar(cfg.alpha) || ...
            ~isfinite(cfg.alpha) || cfg.alpha < 0.05 || cfg.alpha > 0.99
        error('FOSCA:InvalidAlpha', 'config.alpha must be a finite real scalar in [0.05, 0.99].');
    end
    cfg.alpha = double(cfg.alpha);

    if ~isnumeric(cfg.holdoutRatio) || ~isreal(cfg.holdoutRatio) || ~isscalar(cfg.holdoutRatio) || ...
            ~isfinite(cfg.holdoutRatio) || cfg.holdoutRatio <= 0 || cfg.holdoutRatio >= 1
        error('FOSCA:InvalidHoldoutRatio', 'holdoutRatio must be strictly in (0, 1).');
    end
    cfg.holdoutRatio = double(cfg.holdoutRatio);

    if ~isnumeric(cfg.splitSeed) || ~isreal(cfg.splitSeed) || ~isscalar(cfg.splitSeed) || ...
            ~isfinite(cfg.splitSeed) || cfg.splitSeed < 0 || floor(cfg.splitSeed) ~= cfg.splitSeed
        error('FOSCA:InvalidSplitSeed', 'splitSeed must be a non-negative integer scalar.');
    end
    cfg.splitSeed = double(cfg.splitSeed);

    if ~islogical(cfg.skipExisting) || ~isscalar(cfg.skipExisting)
        error('FOSCA:InvalidConfig', 'skipExisting must be a logical scalar.');
    end
    if ~islogical(cfg.useParallel) || ~isscalar(cfg.useParallel)
        error('FOSCA:InvalidConfig', 'useParallel must be a logical scalar.');
    end

    cfg.dataDir    = char(cfg.dataDir);
    cfg.outputRoot = char(cfg.outputRoot);
    cfg.batchId    = strtrim(char(cfg.batchId));
    if isempty(cfg.batchId)
        cfg.batchId = sprintf('fosca_a%03d_fe%d_r%d', round(cfg.alpha * 100), cfg.MaxFE, cfg.numRun);
    end
    if ~isempty(regexp(cfg.batchId, '[\\/:*?"<>|]', 'once'))
        error('FOSCA:InvalidBatchId', 'batchId contains invalid path characters: %s', cfg.batchId);
    end

    if isempty(cfg.targetDatasets)
        cfg.targetDatasets = {};
    else
        cfg.targetDatasets = cellstr(string(cfg.targetDatasets(:).'));
    end
end


function validatePosInt(val, name, minVal)
    if ~isnumeric(val) || ~isreal(val) || ~isscalar(val) || ...
            ~isfinite(val) || val < minVal || floor(val) ~= val
        error('FOSCA:InvalidConfig', '%s must be an integer >= %d.', name, minVal);
    end
end


function verifyRequestedAlgorithmsInstalled(algNames)
    wrapperMap = { ...
        'MPA',    'FS_MPA_wrapper'; ...
        'HHO',    'FS_HHO_wrapper'; ...
        'PSO',    'FS_PSO_wrapper'; ...
        'SSA',    'FS_SSA_wrapper'; ...
        'GA',     'FS_GA_wrapper'; ...
        'GWO',    'FS_GWO_wrapper'; ...
        'WOA',    'FS_WOA_wrapper'; ...
        'SCA',    'FS_SCA_wrapper'; ...
        'DE',     'FS_DE_wrapper'; ...
        'LSHADE', 'FS_LSHADE_wrapper'; ...
        'JADE',   'FS_JADE_wrapper'; ...
        'OBSCA',  'FS_OBSCA_wrapper'; ...
        'M-SCA',  'FS_mSCA_wrapper'; ...
        'MTVSCA', 'FS_MTVSCA_wrapper'; ...
        'FOPSO',  'FS_FOPSO_wrapper' ...
    };
    missingMsgs = {};
    for i = 1:numel(algNames)
        alg = algNames{i};
        if strcmpi(alg, 'FOSCA')
            continue;
        end
        idx = find(strcmp(wrapperMap(:, 1), alg), 1);
        wrapFn = wrapperMap{idx, 2};
        if isempty(which(wrapFn))
            missingMsgs{end+1} = sprintf('%s (expected %s.m)', alg, wrapFn); %#ok<AGROW>
        end
    end
    if ~isempty(missingMsgs)
        error('FOSCA:BaselineNotInstalled', ...
            ['Requested external baseline(s) are not installed on the MATLAB path: %s. ' ...
             'Place locally obtained wrappers under algorithms/baselines/external/ and run ' ...
             'register_baselines() (see algorithms/baselines/README.md).'], ...
            strjoin(missingMsgs, ', '));
    end
end


function [dsList, idMap] = discoverDatasets(dataDir, targetDatasets, manifestPath)
    idMap = containers.Map('KeyType', 'char', 'ValueType', 'char');
    manifestOrder = {};
    if isfile(manifestPath)
        opts = detectImportOptions(manifestPath, 'VariableNamingRule', 'preserve');
        strCols = intersect({'dataset_id', 'dataset_name'}, opts.VariableNames);
        if ~isempty(strCols)
            opts = setvartype(opts, strCols, 'string');
        end
        M = readtable(manifestPath, opts);
        for i = 1:height(M)
            nm = char(M.dataset_name(i));
            idMap(nm) = char(M.dataset_id(i));
            manifestOrder{end+1} = nm; %#ok<AGROW>
        end
    end

    if ~isfolder(dataDir)
        dsList = struct('name', {}, 'fullPath', {});
        return;
    end

    files = dir(fullfile(dataDir, '*.xlsx'));
    % Ignore Excel temporary lock files (~$*.xlsx)
    files = files(~startsWith({files.name}, '~$'));

    allItems = struct('name', {}, 'fullPath', {});
    for i = 1:numel(files)
        [~, nm] = fileparts(files(i).name);
        if ~isempty(targetDatasets) && ~any(strcmp(nm, targetDatasets))
            continue;
        end
        allItems(end+1) = struct( ... %#ok<AGROW>
            'name', nm, ...
            'fullPath', fullfile(files(i).folder, files(i).name));
    end

    % Order by manifest DS1..DS14 first, then alphabetically for custom datasets
    if isempty(allItems)
        dsList = allItems;
        return;
    end
    names = {allItems.name};
    rank = inf(1, numel(names));
    for i = 1:numel(names)
        pos = find(strcmp(manifestOrder, names{i}), 1);
        if ~isempty(pos)
            rank(i) = pos;
        end
    end
    [~, alphaOrd] = sort(names);
    allItems = allItems(alphaOrd);
    rank = rank(alphaOrd);
    [~, finalOrd] = sort(rank, 'ascend');
    dsList = allItems(finalOrd);
end


function [X, Y] = loadDatasetTable(filePath)
    T = readtable(filePath);
    if width(T) < 2
        error('FOSCA:InvalidDataset', 'Dataset must contain at least 1 feature column and 1 label column: %s', filePath);
    end
    X = T{:, 1:end-1};
    Y = T{:, end};
    if ~isnumeric(X) || ~isreal(X) || any(~isfinite(X(:)))
        error('FOSCA:InvalidDataset', 'Feature matrix must be finite real numeric in: %s', filePath);
    end
    if iscell(Y) || isstring(Y) || ischar(Y)
        Y = categorical(Y);
    end
    Y = Y(:);
end


function savedCfg = buildSavedConfig(cfg)
    savedCfg = struct( ...
        'algNames',     {cfg.algNames}, ...
        'numRun',       cfg.numRun, ...
        'PopSize',      cfg.PopSize, ...
        'MaxFE',        cfg.MaxFE, ...
        'kFold',        cfg.kFold, ...
        'kKNN',         cfg.kKNN, ...
        'alpha',        cfg.alpha, ...
        'holdoutRatio', cfg.holdoutRatio, ...
        'splitSeed',    cfg.splitSeed);
end


function Results = initResultsStruct(algNames, numRun, foscaAlpha)
    nAlg = numel(algNames);
    template = struct( ...
        'name', '', 'alpha', NaN, ...
        'Fitness', inf(1, numRun), 'Subset', {cell(1, numRun)}, 'cg', {cell(1, numRun)}, ...
        'NumFeat', nan(1, numRun), 'ConfMat', {cell(1, numRun)}, 'MCE', nan(1, numRun), ...
        'Precision', nan(1, numRun), 'Accuracy', nan(1, numRun), 'Recall', nan(1, numRun), ...
        'F1', nan(1, numRun), 'ROC', {cell(1, numRun)}, 'Time', nan(1, numRun), 'meanTime', NaN, ...
        'bestFitness', Inf, 'bestRunIdx', NaN, 'bestSubset', [], 'bestcg', [], ...
        'bestNumFeat', NaN, 'bestConfMat', [], 'bestMCE', NaN, 'bestPrecision', NaN, ...
        'bestAccuracy', NaN, 'bestRecall', NaN, 'bestF1', NaN, 'bestROC', []);
    Results = repmat(template, 1, nAlg);
    for a = 1:nAlg
        Results(a).name = algNames{a};
        if strcmpi(algNames{a}, 'FOSCA')
            Results(a).alpha = foscaAlpha;
        else
            Results(a).alpha = NaN;
        end
    end
end


function [isValid, S, mismatches] = validateExistingMat( ...
    matPath, expectedId, expectedName, expectedHash, nSamples, nFeat, expectedCfg, expectedSplit)

    isValid = false;
    S = struct();
    mismatches = {};

    % 1. File readability & required top-level variables
    try
        S = load(matPath);
    catch ME
        mismatches{end+1} = sprintf('MAT file unreadable or corrupted: %s', ME.message);
        return;
    end

    reqTop = {'Results', 'splitIdx', 'config', 'datasetId', 'datasetName', 'datasetHash', 'completed'};
    for i = 1:numel(reqTop)
        if ~isfield(S, reqTop{i})
            mismatches{end+1} = sprintf('Missing required variable "%s" in MAT.', reqTop{i}); %#ok<AGROW>
        end
    end
    if ~isempty(mismatches)
        return;
    end

    % 1b. Dataset identity & input SHA-256
    if ~strcmp(char(string(S.datasetId)), expectedId)
        mismatches{end+1} = sprintf('datasetId mismatch (saved="%s", current="%s").', ...
            char(string(S.datasetId)), expectedId);
    end
    if ~strcmp(char(string(S.datasetName)), expectedName)
        mismatches{end+1} = sprintf('datasetName mismatch (saved="%s", current="%s").', ...
            char(string(S.datasetName)), expectedName);
    end
    if ~strcmpi(char(string(S.datasetHash)), char(expectedHash))
        mismatches{end+1} = sprintf('Input file SHA-256 mismatch (saved=%s, current=%s).', ...
            char(string(S.datasetHash)), char(expectedHash));
    end

    % 2. Full configuration match
    if ~isstruct(S.config) || ~isscalar(S.config)
        mismatches{end+1} = 'Saved config is not a scalar struct.';
    else
        cfgFields = {'algNames', 'numRun', 'PopSize', 'MaxFE', 'kFold', 'kKNN', ...
                     'alpha', 'holdoutRatio', 'splitSeed'};
        for i = 1:numel(cfgFields)
            fn = cfgFields{i};
            if ~isfield(S.config, fn)
                mismatches{end+1} = sprintf('Saved config missing field "%s".', fn); %#ok<AGROW>
                continue;
            end
            savedVal = S.config.(fn);
            currVal  = expectedCfg.(fn);
            if strcmp(fn, 'algNames')
                savedStr = cellstr(string(savedVal(:).'));
                if ~isequal(savedStr, currVal)
                    mismatches{end+1} = sprintf('config.algNames mismatch (saved=[%s], current=[%s]).', ...
                        strjoin(savedStr, ','), strjoin(currVal, ',')); %#ok<AGROW>
                end
            else
                if ~isnumeric(savedVal) || ~isscalar(savedVal) || ~isfinite(savedVal) || ...
                        abs(double(savedVal) - double(currVal)) > 1e-15
                    mismatches{end+1} = sprintf('config.%s mismatch (saved=%g, current=%g).', ...
                        fn, double(savedVal), double(currVal)); %#ok<AGROW>
                end
            end
        end
    end

    % 3. splitIdx structural validity + consistency with current split settings
    if ~isstruct(S.splitIdx) || ~isscalar(S.splitIdx) || ...
            ~isfield(S.splitIdx, 'train') || ~isfield(S.splitIdx, 'test')
        mismatches{end+1} = 'splitIdx missing required train/test index vectors.';
    else
        tr = S.splitIdx.train(:);
        te = S.splitIdx.test(:);
        validTypes = isnumeric(tr) && isnumeric(te) && ~isempty(tr) && ~isempty(te) && ...
                     all(isfinite(tr)) && all(isfinite(te)) && ...
                     all(floor(tr) == tr) && all(floor(te) == te);
        if ~validTypes
            mismatches{end+1} = 'splitIdx contains empty or non-integer indices.';
        else
            inBounds  = all(tr >= 1 & tr <= nSamples) && all(te >= 1 & te <= nSamples);
            noDups    = (numel(unique(tr)) == numel(tr)) && (numel(unique(te)) == numel(te));
            disjoint  = isempty(intersect(tr, te));
            fullCover = isequal(sort([tr; te]), (1:nSamples)');
            if ~(inBounds && noDups && disjoint && fullCover)
                mismatches{end+1} = sprintf( ...
                    'splitIdx invalid (inBounds=%d, noDups=%d, disjoint=%d, fullCover=%d).', ...
                    inBounds, noDups, disjoint, fullCover);
            elseif ~isequal(sort(tr), sort(expectedSplit.train(:))) || ...
                   ~isequal(sort(te), sort(expectedSplit.test(:)))
                mismatches{end+1} = 'splitIdx indices do not match current holdoutRatio/splitSeed.';
            end
        end
    end

    % 4. completed flag & full per-run / curve integrity
    if ~islogical(S.completed) || ~isscalar(S.completed) || ~S.completed
        mismatches{end+1} = 'MAT completed flag is not scalar logical true.';
    end

    resErrors = validateResultsIntegrity(S.Results, expectedCfg, nFeat);
    mismatches = [mismatches, resErrors];

    isValid = isempty(mismatches);
end


function errs = validateResultsIntegrity(Results, cfg, nFeat)
    errs = {};
    if ~isstruct(Results) || numel(Results) ~= numel(cfg.algNames)
        errs{end+1} = sprintf('Results struct length (%d) does not match expected algorithm count (%d).', ...
            numel(Results), numel(cfg.algNames));
        return;
    end
    if ~isfield(Results, 'name')
        errs{end+1} = 'Results struct missing "name" field.';
        return;
    end

    metricFields = {'Fitness', 'Accuracy', 'MCE', 'Precision', 'Recall', 'F1', 'NumFeat', 'Time'};
    for a = 1:numel(cfg.algNames)
        if ~strcmp(char(string(Results(a).name)), cfg.algNames{a})
            errs{end+1} = sprintf('Results(%d).name="%s" does not match expected "%s".', ...
                a, char(string(Results(a).name)), cfg.algNames{a}); %#ok<AGROW>
        end

        for m = 1:numel(metricFields)
            mf = metricFields{m};
            if ~isfield(Results, mf)
                errs{end+1} = sprintf('Results(%d) missing field "%s".', a, mf); %#ok<AGROW>
                continue;
            end
            vals = Results(a).(mf);
            if ~isnumeric(vals) || numel(vals) ~= cfg.numRun || any(~isfinite(vals(:)))
                errs{end+1} = sprintf('Results(%d).%s incomplete or non-finite (len=%d, expected=%d).', ...
                    a, mf, numel(vals), cfg.numRun); %#ok<AGROW>
            end
        end

        if ~isfield(Results, 'Subset') || ~iscell(Results(a).Subset) || numel(Results(a).Subset) ~= cfg.numRun
            errs{end+1} = sprintf('Results(%d).Subset incomplete.', a); %#ok<AGROW>
        else
            for r = 1:cfg.numRun
                sub = Results(a).Subset{r};
                if ~(isnumeric(sub) || islogical(sub)) || numel(sub) ~= nFeat || sum(double(sub(:))) < 1
                    errs{end+1} = sprintf('Results(%d).Subset{%d} invalid.', a, r); %#ok<AGROW>
                    break;
                end
            end
        end

        if ~isfield(Results, 'cg') || ~iscell(Results(a).cg) || numel(Results(a).cg) ~= cfg.numRun
            errs{end+1} = sprintf('Results(%d).cg incomplete.', a); %#ok<AGROW>
        else
            for r = 1:cfg.numRun
                cv = Results(a).cg{r};
                if ~isnumeric(cv) || numel(cv) ~= cfg.MaxFE || any(~isfinite(cv(:)))
                    errs{end+1} = sprintf('Results(%d).cg{%d} invalid (len=%d, expected=%d).', ...
                        a, r, numel(cv), cfg.MaxFE); %#ok<AGROW>
                    break;
                end
            end
        end
    end
end


function exportDatasetCSVs(Results, cfg, datasetId, datasetName, runsCsvPath, curvesCsvPath)
% Write 17-significant-digit IEEE-754 double CSVs atomically.

    % 1. Per-run metrics CSV
    tmpRuns = [runsCsvPath '.tmp'];
    fidR = fopen(tmpRuns, 'w');
    if fidR < 0
        error('FOSCA:CSVWriteError', 'Cannot open runs CSV for writing: %s', tmpRuns);
    end
    cR = onCleanup(@() closeIfOpen(fidR));
    fprintf(fidR, 'dataset_id,dataset_name,algorithm,alpha,run_id,Fitness,Accuracy,MCE,Precision,Recall,F1,NumFeat,TimeSec\n');

    for a = 1:numel(Results)
        algName = char(string(Results(a).name));
        if strcmpi(algName, 'FOSCA')
            alphaStr = sprintf('%.17g', double(cfg.alpha));
        else
            alphaStr = 'NaN';
        end
        for r = 1:cfg.numRun
            fprintf(fidR, '%s,%s,%s,%s,%d,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g\n', ...
                datasetId, datasetName, algName, alphaStr, r, ...
                double(Results(a).Fitness(r)), ...
                double(Results(a).Accuracy(r)), ...
                double(Results(a).MCE(r)), ...
                double(Results(a).Precision(r)), ...
                double(Results(a).Recall(r)), ...
                double(Results(a).F1(r)), ...
                double(Results(a).NumFeat(r)), ...
                double(Results(a).Time(r)));
        end
    end
    fclose(fidR);
    fidR = -1; %#ok<NASGU>
    clear cR;
    movefile(tmpRuns, runsCsvPath, 'f');

    % 2. Per-FE convergence curves CSV
    tmpCurves = [curvesCsvPath '.tmp'];
    fidC = fopen(tmpCurves, 'w');
    if fidC < 0
        error('FOSCA:CSVWriteError', 'Cannot open curves CSV for writing: %s', tmpCurves);
    end
    cC = onCleanup(@() closeIfOpen(fidC));
    fprintf(fidC, 'dataset_id,dataset_name,algorithm,alpha,run_id,fe,best_fitness\n');

    for a = 1:numel(Results)
        algName = char(string(Results(a).name));
        if strcmpi(algName, 'FOSCA')
            alphaStr = sprintf('%.17g', double(cfg.alpha));
        else
            alphaStr = 'NaN';
        end
        for r = 1:cfg.numRun
            cv = double(Results(a).cg{r}(:));
            for fe = 1:numel(cv)
                fprintf(fidC, '%s,%s,%s,%s,%d,%d,%.17g\n', ...
                    datasetId, datasetName, algName, alphaStr, r, fe, cv(fe));
            end
        end
    end
    fclose(fidC);
    fidC = -1; %#ok<NASGU>
    clear cC;
    movefile(tmpCurves, curvesCsvPath, 'f');
end


function closeIfOpen(fid)
    try
        if ~isempty(fid) && fid > 0 && ~isempty(fopen(fid))
            fclose(fid);
        end
    catch
    end
end


function h = computeFileSHA256(filePath)
    md = java.security.MessageDigest.getInstance('SHA-256');
    fid = fopen(filePath, 'rb');
    if fid < 0
        error('FOSCA:FileReadError', 'Cannot open file for SHA-256: %s', filePath);
    end
    c = onCleanup(@() fclose(fid));
    while ~feof(fid)
        buf = fread(fid, 1048576, '*uint8');
        if ~isempty(buf)
            md.update(buf);
        end
    end
    digest = typecast(md.digest(), 'uint8');
    h = string(lower(reshape(dec2hex(digest, 2).', 1, [])));
end
