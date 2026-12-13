function report = summarize_results(csvDir, outCsvPath)
% SUMMARIZE_RESULTS Aggregate per-run *_runs.csv files into full-precision summary.csv.
%
% Syntax:
%   report = summarize_results(csvDir)
%   report = summarize_results(csvDir, outCsvPath)
%
% Inputs:
%   csvDir     - Directory containing one or more *_runs.csv files exported by A_main.m.
%   outCsvPath - Optional destination path for summary CSV.
%                Default: fullfile(csvDir, 'summary.csv').
%
% Behavior:
%   - Groups rows by (dataset_id, dataset_name, algorithm, alpha).
%   - Validates run_id integrity per group: positive integers, no duplicates,
%     and contiguous 1..N without missing runs.
%   - Computes full-precision mean and sample standard deviation (std(x, 0))
%     for Fitness, Accuracy, MCE, Precision, Recall, F1, NumFeat (and TimeSec
%     when present).
%   - Writes all floating-point values with 17 significant digits (%.17g).
%
% Output:
%   report - Struct containing csvDir, summaryPath, numFiles, numGroups, summary (table).

    if nargin < 1 || isempty(csvDir)
        error('FOSCA:MissingInput', 'Specify csvDir containing *_runs.csv files.');
    end
    csvDir = char(csvDir);
    if ~isfolder(csvDir)
        error('FOSCA:MissingDirectory', 'CSV directory not found: %s', csvDir);
    end
    if nargin < 2 || isempty(outCsvPath)
        outCsvPath = fullfile(csvDir, 'summary.csv');
    else
        outCsvPath = char(outCsvPath);
    end

    files = dir(fullfile(csvDir, '*_runs.csv'));
    if isempty(files)
        error('FOSCA:NoRunsCSV', 'No *_runs.csv files found in: %s', csvDir);
    end
    [~, ord] = sort({files.name});
    files = files(ord);

    reqCols = {'dataset_id', 'dataset_name', 'algorithm', 'alpha', 'run_id', ...
               'Fitness', 'Accuracy', 'MCE', 'Precision', 'Recall', 'F1', 'NumFeat'};
    coreMetrics = {'Fitness', 'Accuracy', 'MCE', 'Precision', 'Recall', 'F1', 'NumFeat'};

    tables = cell(numel(files), 1);
    hasTimeSec = true;
    for i = 1:numel(files)
        fpath = fullfile(files(i).folder, files(i).name);
        opts = detectImportOptions(fpath, 'VariableNamingRule', 'preserve');
        strCols = intersect({'dataset_id', 'dataset_name', 'algorithm'}, opts.VariableNames);
        if ~isempty(strCols)
            opts = setvartype(opts, strCols, 'string');
        end
        numCols = intersect([{'alpha', 'run_id'}, coreMetrics, {'TimeSec'}], opts.VariableNames);
        if ~isempty(numCols)
            opts = setvartype(opts, numCols, 'double');
        end
        Ti = readtable(fpath, opts);
        for c = 1:numel(reqCols)
            if ~ismember(reqCols{c}, Ti.Properties.VariableNames)
                error('FOSCA:InvalidRunsCSV', 'File %s missing required column "%s".', fpath, reqCols{c});
            end
        end
        if ~ismember('TimeSec', Ti.Properties.VariableNames)
            hasTimeSec = false;
        end
        tables{i} = Ti;
    end

    if hasTimeSec
        metrics = [coreMetrics, {'TimeSec'}];
    else
        metrics = coreMetrics;
    end

    % Keep consistent columns before vertical concatenation
    keepCols = [{'dataset_id', 'dataset_name', 'algorithm', 'alpha', 'run_id'}, metrics];
    for i = 1:numel(tables)
        tables{i} = tables{i}(:, keepCols);
    end
    Tall = vertcat(tables{:});
    if height(Tall) == 0
        error('FOSCA:EmptyRunsCSV', 'Loaded *_runs.csv files contain zero rows.');
    end

    % Build stable group keys preserving exact alpha (or "NaN" for baselines)
    nRows = height(Tall);
    alphaStr = repmat("", nRows, 1);
    for r = 1:nRows
        aVal = Tall.alpha(r);
        if isnan(aVal)
            alphaStr(r) = "NaN";
        else
            alphaStr(r) = string(sprintf('%.17g', aVal));
        end
    end

    groupKeys = Tall.dataset_id + "|" + Tall.dataset_name + "|" + Tall.algorithm + "|" + alphaStr;
    [uniqKeys, firstIdx, grpIdx] = unique(groupKeys, 'stable');
    nGroups = numel(uniqKeys);

    outDatasetId   = strings(nGroups, 1);
    outDatasetName = strings(nGroups, 1);
    outAlgorithm   = strings(nGroups, 1);
    outAlpha       = nan(nGroups, 1);
    outValidRuns   = zeros(nGroups, 1);

    nMet = numel(metrics);
    meanMat = nan(nGroups, nMet);
    stdMat  = nan(nGroups, nMet);

    for g = 1:nGroups
        rows = find(grpIdx == g);
        fRow = firstIdx(g);
        dsId  = Tall.dataset_id(fRow);
        dsNm  = Tall.dataset_name(fRow);
        algNm = Tall.algorithm(fRow);
        alVal = Tall.alpha(fRow);
        grpLabel = sprintf('%s/%s (alpha=%s)', dsId, algNm, alphaStr(fRow));

        runIds = Tall.run_id(rows);
        if any(~isfinite(runIds)) || any(runIds < 1) || any(floor(runIds) ~= runIds)
            error('FOSCA:InvalidRunId', ...
                'Group %s contains non-positive or non-integer run_id values.', grpLabel);
        end

        [sortedIds, ~] = sort(runIds);
        if numel(unique(sortedIds)) ~= numel(sortedIds)
            dupMask = [false; diff(sortedIds) == 0];
            dupVals = unique(sortedIds(dupMask));
            error('FOSCA:DuplicateRunId', ...
                'Group %s contains duplicate run_id(s): %s.', ...
                grpLabel, mat2str(dupVals(:)'));
        end

        expectedIds = (1:max(sortedIds))';
        missingIds = setdiff(expectedIds, sortedIds);
        if ~isempty(missingIds)
            error('FOSCA:MissingRunId', ...
                'Group %s is missing run_id(s): %s (found %d of %d expected).', ...
                grpLabel, mat2str(missingIds(:)'), numel(sortedIds), max(sortedIds));
        end

        outDatasetId(g)   = dsId;
        outDatasetName(g) = dsNm;
        outAlgorithm(g)   = algNm;
        outAlpha(g)       = alVal;
        outValidRuns(g)   = numel(rows);

        for m = 1:nMet
            vals = double(Tall.(metrics{m})(rows));
            if any(~isfinite(vals))
                error('FOSCA:NonFiniteMetric', ...
                    'Group %s has non-finite value(s) in metric "%s".', grpLabel, metrics{m});
            end
            meanMat(g, m) = mean(vals);
            if numel(vals) >= 2
                stdMat(g, m) = std(vals, 0);
            else
                stdMat(g, m) = NaN;
            end
        end
    end

    % Build output summary table
    summaryTable = table(outDatasetId, outDatasetName, outAlgorithm, outAlpha, outValidRuns, ...
        'VariableNames', {'dataset_id', 'dataset_name', 'algorithm', 'alpha', 'valid_runs'});
    for m = 1:nMet
        summaryTable.([metrics{m} '_mean']) = meanMat(:, m);
        summaryTable.([metrics{m} '_std'])  = stdMat(:, m);
    end

    % Write 17-significant-digit summary.csv atomically
    outParent = fileparts(outCsvPath);
    if ~isempty(outParent) && ~isfolder(outParent)
        mkdir(outParent);
    end
    tmpPath = [outCsvPath '.tmp'];
    fid = fopen(tmpPath, 'w');
    if fid < 0
        error('FOSCA:CSVWriteError', 'Cannot open summary CSV for writing: %s', tmpPath);
    end
    cObj = onCleanup(@() closeIfOpen(fid));

    headers = summaryTable.Properties.VariableNames;
    fprintf(fid, '%s\n', strjoin(headers, ','));
    for g = 1:nGroups
        if isnan(outAlpha(g))
            aTxt = 'NaN';
        else
            aTxt = sprintf('%.17g', outAlpha(g));
        end
        fprintf(fid, '%s,%s,%s,%s,%d', ...
            outDatasetId(g), outDatasetName(g), outAlgorithm(g), aTxt, outValidRuns(g));
        for m = 1:nMet
            fprintf(fid, ',%.17g,%.17g', meanMat(g, m), stdMat(g, m));
        end
        fprintf(fid, '\n');
    end
    fclose(fid);
    clear cObj;
    movefile(tmpPath, outCsvPath, 'f');

    report = struct( ...
        'csvDir', string(csvDir), ...
        'summaryPath', string(outCsvPath), ...
        'numFiles', numel(files), ...
        'numGroups', nGroups, ...
        'metrics', {metrics}, ...
        'summary', summaryTable);
end


function closeIfOpen(fid)
    try
        if ~isempty(fid) && fid > 0 && ~isempty(fopen(fid))
            fclose(fid);
        end
    catch
    end
end
