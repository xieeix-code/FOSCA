function report = friedman_from_csv(summaryInput, metrics, opts)
% FRIEDMAN_FROM_CSV Perform metric-aware Friedman ranking and test from summary.csv.
%
% Syntax:
%   report = friedman_from_csv(summaryInput)
%   report = friedman_from_csv(summaryInput, metrics)
%   report = friedman_from_csv(summaryInput, metrics, opts)
%
% Inputs:
%   summaryInput - Path to summary.csv (produced by summarize_results.m) or
%                  a directory containing summary.csv.
%   metrics      - Optional cellstr/string array of metrics to evaluate.
%                  Default: {'Accuracy', 'Recall', 'Precision', 'F1'}.
%                  Supported: Accuracy, Recall, Precision, F1 (higher is better);
%                             Fitness, MCE, NumFeat (lower is better).
%   opts         - Optional scalar struct:
%                    .sigLevel   Significance threshold (default: 0.05; kept
%                                distinct from fractional order alpha).
%                    .saveCsv    Write friedman_ranks.csv beside summary.csv
%                                when not skipped (default: false).
%                    .outCsvPath Optional explicit output CSV path.
%
% Behavior:
%   - Uses full-precision means from summary.csv without pre-rounding.
%   - Ranks algorithms per dataset respecting metric direction with average
%     tie ranks (rank 1 = best).
%   - Runs only on complete common datasets shared by all compared algorithms
%     under matching valid_runs configuration.
%   - Skips gracefully with an explicit skipReason (no error) when fewer than
%     2 algorithms or fewer than 2 complete common datasets are available.
%
% Dependency:
%   Statistics and Machine Learning Toolbox (friedman) for p-value computation;
%   falls back to chi-square upper-tail evaluation if unavailable.

    if nargin < 1 || isempty(summaryInput)
        error('FOSCA:MissingInput', 'Provide summary.csv path or batch CSV directory.');
    end
    summaryInput = char(summaryInput);
    if isfolder(summaryInput)
        summaryPath = fullfile(summaryInput, 'summary.csv');
    else
        summaryPath = summaryInput;
    end
    if ~isfile(summaryPath)
        error('FOSCA:MissingSummaryCSV', 'Summary CSV not found: %s', summaryPath);
    end

    if nargin < 2 || isempty(metrics)
        metrics = {'Accuracy', 'Recall', 'Precision', 'F1'};
    else
        metrics = cellstr(string(metrics(:).'));
    end

    if nargin < 3 || isempty(opts)
        opts = struct();
    end
    sigLevel = getOpt(opts, 'sigLevel', 0.05);
    saveCsv  = getOpt(opts, 'saveCsv', false);
    outCsvPath = getOpt(opts, 'outCsvPath', fullfile(fileparts(summaryPath), 'friedman_ranks.csv'));

    if ~isnumeric(sigLevel) || ~isscalar(sigLevel) || ~isfinite(sigLevel) || sigLevel <= 0 || sigLevel >= 1
        error('FOSCA:InvalidSigLevel', 'opts.sigLevel must be strictly inside (0, 1).');
    end

    maximizeSet = {'Accuracy', 'Recall', 'Precision', 'F1'};
    minimizeSet = {'Fitness', 'MCE', 'NumFeat'};
    allowedMetrics = [maximizeSet, minimizeSet];

    for i = 1:numel(metrics)
        if ~ismember(metrics{i}, allowedMetrics)
            error('FOSCA:UnsupportedMetric', ...
                'Metric "%s" is not supported. Allowed: %s.', ...
                metrics{i}, strjoin(allowedMetrics, ', '));
        end
    end

    impOpts = detectImportOptions(summaryPath, 'VariableNamingRule', 'preserve');
    strCols = intersect({'dataset_id', 'dataset_name', 'algorithm'}, impOpts.VariableNames);
    if ~isempty(strCols)
        impOpts = setvartype(impOpts, strCols, 'string');
    end
    T = readtable(summaryPath, impOpts);

    reqBase = {'dataset_id', 'dataset_name', 'algorithm', 'alpha', 'valid_runs'};
    for c = 1:numel(reqBase)
        if ~ismember(reqBase{c}, T.Properties.VariableNames)
            error('FOSCA:InvalidSummaryCSV', 'summary.csv missing column "%s".', reqBase{c});
        end
    end
    for i = 1:numel(metrics)
        colNm = [metrics{i} '_mean'];
        if ~ismember(colNm, T.Properties.VariableNames)
            error('FOSCA:InvalidSummaryCSV', 'summary.csv missing column "%s".', colNm);
        end
    end

    % Build distinct algorithm/config labels so different FOSCA alpha values are not conflated
    nRows = height(T);
    if nRows == 0
        error('FOSCA:EmptySummaryCSV', 'summary.csv contains zero rows: %s', summaryPath);
    end
    algLabels = strings(nRows, 1);
    algUniqueNames = unique(T.algorithm, 'stable');
    multiAlphaAlgs = strings(0, 1);
    for k = 1:numel(algUniqueNames)
        subA = T.alpha(T.algorithm == algUniqueNames(k));
        subKey = strings(numel(subA), 1);
        for j = 1:numel(subA)
            if isnan(subA(j)); subKey(j) = "NaN"; else; subKey(j) = string(sprintf('%.17g', subA(j))); end
        end
        if numel(unique(subKey)) > 1
            multiAlphaAlgs(end+1, 1) = algUniqueNames(k); %#ok<AGROW>
        end
    end
    for r = 1:nRows
        if any(T.algorithm(r) == multiAlphaAlgs) && ~isnan(T.alpha(r))
            algLabels(r) = T.algorithm(r) + sprintf('(alpha=%.4g)', T.alpha(r));
        else
            algLabels(r) = T.algorithm(r);
        end
    end

    % Ensure consistent valid_runs configuration across compared rows
    uniqRuns = unique(T.valid_runs);
    if numel(uniqRuns) > 1
        error('FOSCA:InconsistentRunConfig', ...
            'summary.csv mixes different valid_runs counts (%s); compare results from a uniform configuration.', ...
            mat2str(uniqRuns(:)'));
    end

    allAlgs = unique(algLabels, 'stable');
    allDatasets = unique(T.dataset_id, 'stable');
    nAlgs = numel(allAlgs);

    % Check duplicate (dataset, algLabel) entries
    pairKeys = T.dataset_id + "|" + algLabels;
    if numel(unique(pairKeys)) ~= nRows
        error('FOSCA:DuplicateSummaryEntry', ...
            'summary.csv contains duplicate entries for the same (dataset_id, algorithm, alpha).');
    end

    % Identify complete common datasets present across all algorithms
    commonMask = false(numel(allDatasets), 1);
    for d = 1:numel(allDatasets)
        presentAlgs = algLabels(T.dataset_id == allDatasets(d));
        commonMask(d) = all(ismember(allAlgs, presentAlgs));
    end
    commonDatasets = allDatasets(commonMask);
    excludedDatasets = allDatasets(~commonMask);
    nCommon = numel(commonDatasets);

    report = struct( ...
        'summaryPath', string(summaryPath), ...
        'sigLevel', sigLevel, ...
        'validRuns', uniqRuns(1), ...
        'algorithms', allAlgs(:).', ...
        'commonDatasets', commonDatasets(:), ...
        'excludedIncompleteDatasets', excludedDatasets(:), ...
        'skipped', false, ...
        'skipReason', "", ...
        'results', struct(), ...
        'rankSummary', table(), ...
        'outCsvPath', "");

    % Graceful skip conditions
    if nAlgs < 2
        report.skipped = true;
        report.skipReason = sprintf( ...
            'Friedman test skipped: only %d algorithm (%s) found in summary.csv; at least 2 algorithms are required.', ...
            nAlgs, strjoin(allAlgs, ', '));
        fprintf('[friedman_from_csv] %s\n', report.skipReason);
        return;
    end
    if nCommon < 2
        report.skipped = true;
        report.skipReason = sprintf( ...
            'Friedman test skipped: only %d complete common dataset(s) across all %d algorithms; at least 2 datasets are required.', ...
            nCommon, nAlgs);
        fprintf('[friedman_from_csv] %s\n', report.skipReason);
        return;
    end

    % Compute Friedman ranks and test per metric
    summaryRows = cell(0, 6);
    hasToolboxFriedman = exist('friedman', 'file') == 2;

    for mi = 1:numel(metrics)
        met = metrics{mi};
        colNm = [met '_mean'];
        higherIsBetter = ismember(met, maximizeSet);

        meanMat = nan(nCommon, nAlgs);
        rankMat = nan(nCommon, nAlgs);

        for d = 1:nCommon
            for a = 1:nAlgs
                rIdx = find(T.dataset_id == commonDatasets(d) & algLabels == allAlgs(a), 1);
                val = double(T.(colNm)(rIdx));
                if ~isfinite(val)
                    error('FOSCA:NonFiniteSummaryMean', ...
                        'Non-finite %s for %s / %s.', colNm, commonDatasets(d), allAlgs(a));
                end
                meanMat(d, a) = val;
            end
            rankMat(d, :) = averageTieRank(meanMat(d, :), higherIsBetter);
        end

        avgRank = mean(rankMat, 1);

        % Tie-corrected Friedman chi-square statistic
        [chi2Manual, pManual] = computeFriedmanExact(rankMat, meanMat, higherIsBetter);
        if hasToolboxFriedman
            if higherIsBetter
                [pVal, tbl] = friedman(-meanMat, 1, 'off');
            else
                [pVal, tbl] = friedman(meanMat, 1, 'off');
            end
            chi2Val = double(tbl{2, 5});
            if isnan(chi2Val) || isnan(pVal)
                % All rows completely tied -> zero rank variance
                chi2Val = chi2Manual;
                pVal    = pManual;
            end
            methodUsed = "MATLAB_friedman";
        else
            chi2Val    = chi2Manual;
            pVal       = pManual;
            methodUsed = "chi2_tie_corrected_fallback";
        end

        [~, rankOrder] = sort(avgRank, 'ascend');
        rankTable = table(allAlgs(:), avgRank(:), 'VariableNames', {'Algorithm', 'AverageRank'});
        rankTable = rankTable(rankOrder, :);

        resM = struct( ...
            'metric', string(met), ...
            'direction', string(ternary(higherIsBetter, 'maximize', 'minimize')), ...
            'meanMatrix', meanMat, ...
            'rankMatrix', rankMat, ...
            'avgRanks', avgRank, ...
            'rankTable', rankTable, ...
            'chi2', chi2Val, ...
            'df', nAlgs - 1, ...
            'pValue', pVal, ...
            'significant', pVal < sigLevel, ...
            'method', methodUsed);

        report.results.(met) = resM;

        for a = 1:nAlgs
            summaryRows(end+1, :) = {met, char(allAlgs(a)), avgRank(a), chi2Val, pVal, pVal < sigLevel}; %#ok<AGROW>
        end
    end

    rankSummary = cell2table(summaryRows, ...
        'VariableNames', {'Metric', 'Algorithm', 'AverageRank', 'FriedmanChi2', 'pValue', 'Significant'});
    rankSummary.Metric    = string(rankSummary.Metric);
    rankSummary.Algorithm = string(rankSummary.Algorithm);
    report.rankSummary = rankSummary;

    if saveCsv
        tmpPath = [outCsvPath '.tmp'];
        fid = fopen(tmpPath, 'w');
        if fid < 0
            error('FOSCA:CSVWriteError', 'Cannot write Friedman CSV: %s', tmpPath);
        end
        cObj = onCleanup(@() closeIfOpen(fid));
        fprintf(fid, 'Metric,Algorithm,AverageRank,FriedmanChi2,pValue,Significant\n');
        for r = 1:height(rankSummary)
            fprintf(fid, '%s,%s,%.17g,%.17g,%.17g,%d\n', ...
                rankSummary.Metric(r), rankSummary.Algorithm(r), ...
                rankSummary.AverageRank(r), rankSummary.FriedmanChi2(r), ...
                rankSummary.pValue(r), double(rankSummary.Significant(r)));
        end
        fclose(fid);
        clear cObj;
        movefile(tmpPath, outCsvPath, 'f');
        report.outCsvPath = string(outCsvPath);
    end
end


function ranks = averageTieRank(rowVals, higherIsBetter)
    if higherIsBetter
        key = -double(rowVals(:)');
    else
        key = double(rowVals(:)');
    end
    k = numel(key);
    [sortedKey, ord] = sort(key, 'ascend');
    sortedRanks = zeros(1, k);
    i = 1;
    while i <= k
        j = i;
        while j < k && sortedKey(j + 1) == sortedKey(i)
            j = j + 1;
        end
        avgPos = 0.5 * (i + j);
        sortedRanks(i:j) = avgPos;
        i = j + 1;
    end
    ranks = zeros(1, k);
    ranks(ord) = sortedRanks;
end


function [chi2Val, pVal] = computeFriedmanExact(rankMat, meanMat, higherIsBetter)
    [N, k] = size(rankMat);
    R = sum(rankMat, 1);
    tieTerm = 0;
    for i = 1:N
        row = meanMat(i, :);
        if higherIsBetter; row = -row; end
        sRow = sort(row);
        idx = 1;
        while idx <= k
            j = idx;
            while j < k && sRow(j + 1) == sRow(idx)
                j = j + 1;
            end
            t = j - idx + 1;
            if t > 1
                tieTerm = tieTerm + (t^3 - t);
            end
            idx = j + 1;
        end
    end
    denom = N * k * (k + 1) - tieTerm / (k - 1);
    if denom <= 0
        chi2Val = 0;
        pVal = 1;
        return;
    end
    expectedSum = 0.5 * N * (k + 1);
    chi2Val = (12 / denom) * sum((R - expectedSum).^2);
    % Upper tail of chi-square(df = k - 1) via base MATLAB gammainc
    pVal = gammainc(chi2Val / 2, (k - 1) / 2, 'upper');
end


function val = getOpt(s, field, defaultVal)
    if isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = defaultVal;
    end
end


function out = ternary(cond, a, b)
    if cond; out = a; else; out = b; end
end


function closeIfOpen(fid)
    try
        if ~isempty(fid) && fid > 0 && ~isempty(fopen(fid))
            fclose(fid);
        end
    catch
    end
end
