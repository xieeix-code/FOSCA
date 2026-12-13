function report = validate_baselines(requestedAlgs, externalDir)
% VALIDATE_BASELINES Verify locally installed baseline wrappers against the
% FOSCA six-argument feature-selection interface on synthetic data.
%
% Syntax:
%   report = validate_baselines()
%   report = validate_baselines(requestedAlgs)
%   report = validate_baselines(requestedAlgs, externalDir)
%
% Checks per installed baseline:
%   - Function header declares the expected FS_<Alg>_wrapper name
%   - Executes [bestFitness, bestSubset, curve] = wrapper(Xtr, Ytr, PopSize, MaxFE, kFold, kKNN)
%   - Verifies finite scalar bestFitness, valid non-empty binary bestSubset (length D),
%     and finite monotonically non-increasing convergence curve of length MaxFE
%   - Verifies repository FOSCA_FE.m and clean-room helpers/initialization.m
%     are not shadowed by externalDir
%
% Notes:
%   - Missing baselines are reported as Present = false and are never marked
%     as verified.

    thisDir = fileparts(mfilename('fullpath'));
    rootDir = fileparts(fileparts(thisDir));

    if nargin < 1, requestedAlgs = {}; end
    if nargin < 2, externalDir = ''; end

    reg = register_baselines(requestedAlgs, externalDir);

    % Check core shadowing guard
    corePath = which('FOSCA_FE');
    initPath = which('initialization');
    coreUnshadowed = strcmpi(corePath, fullfile(rootDir, 'algorithms', 'FOSCA_FE.m')) && ...
                     strcmpi(initPath, fullfile(rootDir, 'helpers', 'initialization.m'));

    % Deterministic synthetic binary FS problem
    rng(2026, 'twister');
    nPerClass = 18;
    dim = 6;
    Xtr = [randn(nPerClass, dim) + 1.0; randn(nPerClass, dim) - 1.0];
    Ytr = [ones(nPerClass, 1); 2 * ones(nPerClass, 1)];
    PopSize = 6;
    MaxFE   = 18;
    kFold   = 3;
    kKNN    = 3;

    nReq = numel(reg.requested);
    Algorithm       = strings(nReq, 1);
    WrapperFunction = strings(nReq, 1);
    Present         = false(nReq, 1);
    HeaderOK        = false(nReq, 1);
    ContractOK      = false(nReq, 1);
    Notes           = strings(nReq, 1);

    for k = 1:nReq
        alg    = reg.requested{k};
        wrapFn = reg.expectedWrappers{k};
        fieldKey = matlab.lang.makeValidName(alg);
        filePath = reg.resolvedPaths.(fieldKey);

        Algorithm(k)       = string(alg);
        WrapperFunction(k) = string(wrapFn);

        if isempty(filePath)
            Notes(k) = "missing in external/";
            continue;
        end
        Present(k) = true;
        noteList = {};

        src = fileread(filePath);
        declTok = regexp(src, '(?m)^\s*function\s+[^=\r\n]*=\s*([A-Za-z_]\w*)\s*\(', 'tokens', 'once');
        if ~isempty(declTok) && strcmp(declTok{1}, wrapFn)
            HeaderOK(k) = true;
        elseif ~isempty(declTok)
            noteList{end+1} = sprintf('header declares %s instead of %s', declTok{1}, wrapFn); %#ok<AGROW>
        else
            noteList{end+1} = 'function declaration not parsed'; %#ok<AGROW>
        end

        try
            rng(42, 'twister');
            [fb, sub, cv] = feval(wrapFn, Xtr, Ytr, PopSize, MaxFE, kFold, kKNN);
            subVec = double(sub(:));
            cvVec  = double(cv(:));

            okFit = isnumeric(fb) && isreal(fb) && isscalar(fb) && isfinite(fb);
            okSub = (numel(subVec) == dim) && all(ismember(subVec, [0, 1])) && (sum(subVec) >= 1);
            okCv  = (numel(cvVec) == MaxFE) && all(isfinite(cvVec)) && all(diff(cvVec) <= 1e-12);

            ContractOK(k) = okFit && okSub && okCv;
            if ~okFit
                noteList{end+1} = 'bestFitness is not a finite real scalar'; %#ok<AGROW>
            end
            if ~okSub
                noteList{end+1} = sprintf('bestSubset invalid (len=%d, sum=%.0f)', numel(subVec), sum(subVec)); %#ok<AGROW>
            end
            if ~okCv
                noteList{end+1} = sprintf('curve invalid (len=%d, expected %d)', numel(cvVec), MaxFE); %#ok<AGROW>
            end
        catch ME
            noteList{end+1} = sprintf('runtime error: %s', ME.message); %#ok<AGROW>
        end

        if isempty(noteList)
            Notes(k) = "ok";
        else
            Notes(k) = string(strjoin(noteList, '; '));
        end
    end

    summaryTable = table(Algorithm, WrapperFunction, Present, HeaderOK, ContractOK, Notes);
    allPresentValid = coreUnshadowed && all(HeaderOK(Present) & ContractOK(Present));

    report = struct( ...
        'registration', reg, ...
        'coreUnshadowed', coreUnshadowed, ...
        'summary', summaryTable, ...
        'numRequested', nReq, ...
        'numPresent', sum(Present), ...
        'numPassed', sum(Present & HeaderOK & ContractOK), ...
        'allPresentValid', allPresentValid);
end
