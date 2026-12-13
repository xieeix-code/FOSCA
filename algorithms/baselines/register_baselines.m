function reg = register_baselines(requestedAlgs, externalDir)
% REGISTER_BASELINES Register locally supplied third-party baseline wrappers
% from algorithms/baselines/external/ without shadowing repository core files.
%
% Syntax:
%   reg = register_baselines()
%   reg = register_baselines(requestedAlgs)
%   reg = register_baselines(requestedAlgs, externalDir)
%
% Inputs:
%   requestedAlgs - Optional cellstr/string array of baseline names (subset of
%                   the 15 published paper baselines). Default: all 15.
%   externalDir   - Optional directory containing external baseline wrappers.
%                   Default: algorithms/baselines/external/.
%
% Outputs:
%   reg - Struct with fields:
%           externalDir, externalDirExists, requested, expectedWrappers,
%           available, missing, shadowed, resolvedPaths, registry (table),
%           modeRecommendation ('standalone' | 'partial_comparison' | 'full_comparison').

    thisDir = fileparts(mfilename('fullpath'));
    rootDir = fileparts(fileparts(thisDir));

    catalog = { ...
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
    allPaperBaselines = catalog(:, 1).';

    if nargin < 1 || isempty(requestedAlgs)
        requested = allPaperBaselines;
    else
        requested = cellstr(string(requestedAlgs(:).'));
        requested = cellfun(@(s) upper(strtrim(s)), requested, 'UniformOutput', false);
    end

    if nargin < 2 || isempty(externalDir)
        externalDir = fullfile(thisDir, 'external');
    else
        externalDir = char(externalDir);
    end

    dirExists = isfolder(externalDir);
    if dirExists
        addpath(genpath(externalDir), '-begin');
        rehash;
    end
    % Pin repository core & clean-room helpers ahead of externalDir
    addpath(fullfile(rootDir, 'helpers'), '-begin');
    addpath(fullfile(rootDir, 'algorithms'), '-begin');

    nReq = numel(requested);
    expectedWrappers = cell(1, nReq);
    available = {};
    missing   = {};
    shadowed  = {};
    resolvedPaths = struct();

    algCol  = strings(nReq, 1);
    wrapCol = strings(nReq, 1);
    presCol = false(nReq, 1);
    pathCol = strings(nReq, 1);

    for k = 1:nReq
        alg = requested{k};
        cIdx = find(strcmp(catalog(:, 1), alg), 1);
        if isempty(cIdx)
            error('FOSCA:UnknownBaseline', ...
                'Baseline "%s" is not in the 15-method paper registry.', alg);
        end
        wrapFn = catalog{cIdx, 2};
        expectedWrappers{k} = wrapFn;
        fieldKey = matlab.lang.makeValidName(alg);

        algCol(k)  = string(alg);
        wrapCol(k) = string(wrapFn);

        foundPath = '';
        if dirExists
            matches = dir(fullfile(externalDir, '**', [wrapFn '.m']));
            if ~isempty(matches)
                foundPath = fullfile(matches(1).folder, matches(1).name);
            end
        end

        if ~isempty(foundPath)
            available{end+1} = alg; %#ok<AGROW>
            presCol(k) = true;
            allMatches = which(wrapFn, '-all');
            if isempty(allMatches)
                resolvedPaths.(fieldKey) = foundPath;
                pathCol(k) = string(foundPath);
            else
                resolvedPaths.(fieldKey) = allMatches{1};
                pathCol(k) = string(allMatches{1});
                if numel(allMatches) > 1 || ~strcmpi(allMatches{1}, foundPath)
                    shadowed{end+1} = sprintf('%s (%s) -> %s (%d matches)', ...
                        alg, wrapFn, allMatches{1}, numel(allMatches)); %#ok<AGROW>
                end
            end
        else
            missing{end+1} = alg; %#ok<AGROW>
            resolvedPaths.(fieldKey) = '';
            pathCol(k) = "";
        end
    end

    if isempty(available)
        modeRec = 'standalone';
    elseif numel(available) == numel(allPaperBaselines) && isempty(setdiff(allPaperBaselines, available))
        modeRec = 'full_comparison';
    else
        modeRec = 'partial_comparison';
    end

    registryTable = table(algCol, wrapCol, presCol, pathCol, ...
        'VariableNames', {'Algorithm', 'WrapperFunction', 'Present', 'ResolvedPath'});

    reg = struct( ...
        'externalDir', externalDir, ...
        'externalDirExists', dirExists, ...
        'requested', {requested}, ...
        'expectedWrappers', {expectedWrappers}, ...
        'available', {available}, ...
        'missing', {missing}, ...
        'shadowed', {shadowed}, ...
        'resolvedPaths', resolvedPaths, ...
        'registry', registryTable, ...
        'modeRecommendation', modeRec);
end
