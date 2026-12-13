function report = plot_convergence(curveInput, opts)
% PLOT_CONVERGENCE Plot mean best-so-far convergence curves from *_curves.csv.
%
% Syntax:
%   report = plot_convergence(curveInput)
%   report = plot_convergence(curveInput, opts)
%
% Inputs:
%   curveInput - Path to a single *_curves.csv file OR a batch CSV directory
%                containing one or more *_curves.csv files exported by A_main.m.
%   opts       - Optional scalar struct:
%                  .outDir    Directory for saving exported figures.
%                             Default: '' (no file written unless specified).
%                  .formats   Cellstr of formats to save (e.g. {'png', 'pdf'}).
%                             Default: {'png'}.
%                  .visible   Show interactive MATLAB figure windows (default: false
%                             when outDir is specified, true otherwise).
%                  .dpi       Export raster resolution for PNG (default: 300).
%
% Behavior:
%   - Reads only user-generated *_curves.csv files.
%   - Averages best_fitness across all runs at each FE identically for every
%     algorithm (zero algorithm-specific smoothing or post-hoc filtering).
%   - Validates run completeness and FE contiguity per algorithm group.
%
% Output:
%   report - Struct containing curveInput, numFiles, datasets (struct array
%            holding datasetId, datasetName, curves, figurePaths).

    if nargin < 1 || isempty(curveInput)
        error('FOSCA:MissingInput', 'Provide a *_curves.csv file or batch CSV directory.');
    end
    curveInput = char(curveInput);

    if nargin < 2 || isempty(opts)
        opts = struct();
    end
    outDir  = char(getOpt(opts, 'outDir', ''));
    formats = cellstr(string(getOpt(opts, 'formats', {'png'})));
    dpi     = double(getOpt(opts, 'dpi', 300));
    if isfield(opts, 'visible') && ~isempty(opts.visible)
        isVisible = logical(opts.visible);
    else
        isVisible = isempty(outDir);
    end

    if isfolder(curveInput)
        files = dir(fullfile(curveInput, '*_curves.csv'));
        if isempty(files)
            error('FOSCA:NoCurvesCSV', 'No *_curves.csv files found in: %s', curveInput);
        end
        [~, ord] = sort({files.name});
        files = files(ord);
        filePaths = arrayfun(@(f) fullfile(f.folder, f.name), files, 'UniformOutput', false);
    elseif isfile(curveInput)
        filePaths = {curveInput};
    else
        error('FOSCA:MissingInput', 'Curves CSV path not found: %s', curveInput);
    end

    if ~isempty(outDir) && ~isfolder(outDir)
        mkdir(outDir);
    end

    reqCols = {'dataset_id', 'dataset_name', 'algorithm', 'alpha', 'run_id', 'fe', 'best_fitness'};
    tables = cell(numel(filePaths), 1);
    for i = 1:numel(filePaths)
        impOpts = detectImportOptions(filePaths{i}, 'VariableNamingRule', 'preserve');
        strCols = intersect({'dataset_id', 'dataset_name', 'algorithm'}, impOpts.VariableNames);
        if ~isempty(strCols)
            impOpts = setvartype(impOpts, strCols, 'string');
        end
        numCols = intersect({'alpha', 'run_id', 'fe', 'best_fitness'}, impOpts.VariableNames);
        if ~isempty(numCols)
            impOpts = setvartype(impOpts, numCols, 'double');
        end
        Ti = readtable(filePaths{i}, impOpts);
        for c = 1:numel(reqCols)
            if ~ismember(reqCols{c}, Ti.Properties.VariableNames)
                error('FOSCA:InvalidCurvesCSV', 'File %s missing required column "%s".', filePaths{i}, reqCols{c});
            end
        end
        tables{i} = Ti(:, reqCols);
    end
    Tall = vertcat(tables{:});
    if height(Tall) == 0
        error('FOSCA:EmptyCurvesCSV', 'Loaded *_curves.csv files contain zero rows.');
    end

    dsKeys = Tall.dataset_id + "|" + Tall.dataset_name;
    [uniqDs, firstDs, dsIdx] = unique(dsKeys, 'stable');
    nDS = numel(uniqDs);

    dsOut = repmat(struct( ...
        'datasetId', "", 'datasetName', "", ...
        'curves', struct([]), 'figurePaths', strings(0, 1)), nDS, 1);

    for d = 1:nDS
        subT = Tall(dsIdx == d, :);
        dsId = Tall.dataset_id(firstDs(d));
        dsNm = Tall.dataset_name(firstDs(d));

        % Build algorithm/alpha keys within this dataset
        nSub = height(subT);
        alphaStr = repmat("", nSub, 1);
        for r = 1:nSub
            if isnan(subT.alpha(r))
                alphaStr(r) = "NaN";
            else
                alphaStr(r) = string(sprintf('%.17g', subT.alpha(r)));
            end
        end
        algKeys = subT.algorithm + "|" + alphaStr;
        [uniqAlgs, firstAlg, algGrp] = unique(algKeys, 'stable');
        nAlgs = numel(uniqAlgs);

        % Detect if any algorithm appears under multiple alphas
        baseAlgs = subT.algorithm(firstAlg);
        curveEntries = repmat(struct( ...
            'label', "", 'algorithm', "", 'alpha', NaN, ...
            'numRuns', 0, 'fe', [], 'meanCurve', [], 'stdCurve', []), nAlgs, 1);

        for a = 1:nAlgs
            aRows = subT(algGrp == a, :);
            algNm = subT.algorithm(firstAlg(a));
            alVal = subT.alpha(firstAlg(a));
            if sum(baseAlgs == algNm) > 1 && ~isnan(alVal)
                lbl = algNm + sprintf(' (alpha=%.4g)', alVal);
            else
                lbl = algNm;
            end

            runIds = sort(unique(aRows.run_id));
            if any(~isfinite(runIds)) || any(runIds < 1) || any(floor(runIds) ~= runIds)
                error('FOSCA:InvalidRunId', 'Invalid run_id in curves CSV for %s/%s.', dsId, lbl);
            end
            if ~isequal(runIds(:), (1:max(runIds))')
                error('FOSCA:MissingRunId', 'Missing run_id(s) in curves CSV for %s/%s.', dsId, lbl);
            end

            feGrid = sort(unique(aRows.fe));
            nFE = numel(feGrid);
            nRuns = numel(runIds);
            if any(~isfinite(feGrid)) || ~isequal(feGrid(:), (1:nFE)')
                error('FOSCA:InvalidFEGrid', 'FE values must be contiguous 1..MaxFE for %s/%s.', dsId, lbl);
            end
            if height(aRows) ~= nRuns * nFE
                error('FOSCA:IncompleteCurves', ...
                    'Expected %d rows (%d runs x %d FEs) for %s/%s, got %d.', ...
                    nRuns * nFE, nRuns, nFE, dsId, lbl, height(aRows));
            end

            mat = nan(nRuns, nFE);
            for k = 1:height(aRows)
                rr = aRows.run_id(k);
                ff = aRows.fe(k);
                val = aRows.best_fitness(k);
                if ~isfinite(val)
                    error('FOSCA:NonFiniteCurve', 'Non-finite best_fitness in %s/%s.', dsId, lbl);
                end
                if ~isnan(mat(rr, ff))
                    error('FOSCA:DuplicateCurvePoint', ...
                        'Duplicate (run_id=%d, fe=%d) in %s/%s.', rr, ff, dsId, lbl);
                end
                mat(rr, ff) = val;
            end
            if any(isnan(mat(:)))
                error('FOSCA:IncompleteCurves', 'Missing FE points detected in %s/%s.', dsId, lbl);
            end

            curveEntries(a).label     = lbl;
            curveEntries(a).algorithm = algNm;
            curveEntries(a).alpha     = alVal;
            curveEntries(a).numRuns   = nRuns;
            curveEntries(a).fe        = feGrid(:)';
            curveEntries(a).meanCurve = mean(mat, 1);
            if nRuns >= 2
                curveEntries(a).stdCurve = std(mat, 0, 1);
            else
                curveEntries(a).stdCurve = nan(1, nFE);
            end
        end

        % Plot uniformly for all algorithms (no per-algorithm smoothing)
        visMode = 'off';
        if isVisible; visMode = 'on'; end
        fig = figure('Visible', visMode, 'Color', 'w', 'Position', [100 100 760 480]);
        if ~isVisible
            figCleanup = onCleanup(@() closeIfValid(fig)); %#ok<NASGU>
        end
        ax = axes('Parent', fig);
        hold(ax, 'on');

        colors = lines(max(nAlgs, 7));
        for a = 1:nAlgs
            plot(ax, curveEntries(a).fe, curveEntries(a).meanCurve, ...
                'LineWidth', 1.8, 'Color', colors(a, :), ...
                'DisplayName', char(curveEntries(a).label));
        end

        grid(ax, 'on');
        box(ax, 'on');
        xlabel(ax, 'Function Evaluations (FE)');
        ylabel(ax, 'Mean Best-So-Far Fitness');
        title(ax, sprintf('Convergence Curves: %s (%s)', char(dsId), char(dsNm)), 'Interpreter', 'none');
        legend(ax, 'Location', 'northeast', 'Interpreter', 'none');
        hold(ax, 'off');

        savedPaths = strings(0, 1);
        if ~isempty(outDir)
            safeName = regexprep(char(dsNm), '[^A-Za-z0-9_\-]', '_');
            for fi = 1:numel(formats)
                fmt = lower(strtrim(formats{fi}));
                outFile = fullfile(outDir, sprintf('%s_convergence.%s', safeName, fmt));
                if strcmp(fmt, 'png')
                    exportgraphics(fig, outFile, 'Resolution', dpi);
                elseif strcmp(fmt, 'pdf')
                    exportgraphics(fig, outFile, 'ContentType', 'vector');
                elseif strcmp(fmt, 'fig')
                    savefig(fig, outFile);
                else
                    error('FOSCA:UnsupportedFormat', 'Unsupported export format: %s', fmt);
                end
                savedPaths(end+1, 1) = string(outFile); %#ok<AGROW>
            end
        end

        if ~isVisible
            closeIfValid(fig);
        end

        dsOut(d).datasetId   = dsId;
        dsOut(d).datasetName = dsNm;
        dsOut(d).curves      = curveEntries;
        dsOut(d).figurePaths = savedPaths;
    end

    report = struct( ...
        'curveInput', string(curveInput), ...
        'numFiles', numel(filePaths), ...
        'datasets', dsOut);
end


function closeIfValid(figHandle)
    if ~isempty(figHandle) && isgraphics(figHandle)
        close(figHandle);
    end
end


function val = getOpt(s, field, defaultVal)
    if isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = defaultVal;
    end
end
