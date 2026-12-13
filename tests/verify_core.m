function report = verify_core()
% VERIFY_CORE Verification suite for FOSCA core, wrapper, initialization, and demo.
%
% Uses strictly synthetic data (no local archive, no external datasets,
% no third-party baseline code).
%
% Usage from repository root:
%   run(fullfile('tests', 'verify_core.m'))

    repoRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(repoRoot);
    setup();

    checks = struct('name', {}, 'passed', {}, 'detail', {});

    fprintf('=== Running tests/verify_core.m ===\n');

    %% 1. Path resolution & clean-room initialization
    initPath = which('initialization');
    okPath = contains(initPath, fullfile(repoRoot, 'helpers', 'initialization.m'));
    checks(end+1) = makeCheck('setup & clean-room initialization path', okPath, initPath);

    rng(7, 'twister');
    Xs = initialization(12, 5, 1, 0);
    Xv = initialization(12, 5, [1 2 3 4 5], [-1 0 1 2 3]);
    okInitBounds = isequal(size(Xs), [12, 5]) && all(Xs(:) >= 0 & Xs(:) <= 1) && ...
                   isequal(size(Xv), [12, 5]) && ...
                   all(Xv >= repmat([-1 0 1 2 3], 12, 1), 'all') && ...
                   all(Xv <= repmat([1 2 3 4 5], 12, 1), 'all');
    checks(end+1) = makeCheck('initialization scalar & vector bounds', okInitBounds, ...
        sprintf('scalar=%s, vector=%s', mat2str(size(Xs)), mat2str(size(Xv))));

    okInitReject = expectError(@() initialization(0, 5, 1, 0)) && ...
                   expectError(@() initialization(5, 3, [1 2], [0 0])) && ...
                   expectError(@() initialization(5, 3, 0, 1));
    checks(end+1) = makeCheck('initialization invalid argument guards', okInitReject, 'invalid N/dim/bounds rejected');

    %% 2. FOSCA_FE exact FE counting, small & non-multiple budgets, monotonicity, bounds, determinism
    feCounter = 0;
    function y = countedSphere(x)
        feCounter = feCounter + 1;
        y = sum((x - 0.35).^2);
    end

    % Small budget (MaxFE < N)
    feCounter = 0;
    rng(11, 'twister');
    [fSmall, pSmall, cSmall] = FOSCA_FE(20, 7, 0, 1, 6, @countedSphere);
    okSmall = (feCounter == 7) && (numel(cSmall) == 7) && all(isfinite(cSmall)) && ...
              all(diff(cSmall) <= 1e-15) && (cSmall(end) == fSmall) && ...
              all(pSmall >= 0 & pSmall <= 1);
    checks(end+1) = makeCheck('FOSCA_FE small budget (MaxFE < N)', okSmall, ...
        sprintf('FE=%d, len=%d, f=%.6f', feCounter, numel(cSmall), fSmall));

    % Non-multiple budget (MaxFE = 37 with N = 10)
    feCounter = 0;
    rng(22, 'twister');
    [fNonMul, pNonMul, cNonMul] = FOSCA_FE(10, 37, [-1 -2 -3 -4], [1 2 3 4], 4, @countedSphere);
    okNonMul = (feCounter == 37) && (numel(cNonMul) == 37) && all(isfinite(cNonMul)) && ...
               all(diff(cNonMul) <= 1e-15) && (cNonMul(end) == fNonMul) && ...
               all(pNonMul >= [-1 -2 -3 -4] & pNonMul <= [1 2 3 4]);
    checks(end+1) = makeCheck('FOSCA_FE non-multiple budget & vector bounds', okNonMul, ...
        sprintf('FE=%d, len=%d, f=%.6f', feCounter, numel(cNonMul), fNonMul));

    % Determinism under identical seed
    rng(42, 'twister');
    [fDet1, pDet1, cDet1] = FOSCA_FE(12, 80, 0, 1, 8, @(x) sum((x - 0.25).^2));
    rng(42, 'twister');
    [fDet2, pDet2, cDet2] = FOSCA_FE(12, 80, 0, 1, 8, @(x) sum((x - 0.25).^2));
    okDet = isequal(fDet1, fDet2) && isequal(pDet1, pDet2) && isequal(cDet1, cDet2);
    checks(end+1) = makeCheck('FOSCA_FE deterministic repeatability', okDet, sprintf('f=%.6f', fDet1));

    %% 3. Standalone zero-dependency demo
    demoRes = demo();
    okDemo = isfinite(demoRes.bestFitness) && numel(demoRes.curve) == 400 && ...
             demoRes.curve(end) <= demoRes.curve(1) && sum(demoRes.bestMask) >= 1;
    checks(end+1) = makeCheck('demo.m zero-dependency execution', okDemo, ...
        sprintf('init=%.4f -> final=%.4f, |S|=%d', demoRes.curve(1), demoRes.bestFitness, sum(demoRes.bestMask)));

    %% 4. FS_FOSCA_wrapper backward compatibility & opts.alpha validation
    if exist('fitcknn', 'file') && exist('cvpartition', 'file')
        rng(101, 'twister');
        Xsyn = [randn(30, 8) + 1.0; randn(30, 8) - 1.0];
        Ysyn = [ones(30, 1); 2 * ones(30, 1)];

        % 6-arg vs struct() vs opts.alpha=0.82 exact equivalence
        rng(99, 'twister');
        [f6, s6, c6] = FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5);
        rng(99, 'twister');
        [fEmpty, sEmpty, cEmpty] = FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct());
        rng(99, 'twister');
        [fExp, sExp, cExp] = FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 0.82));

        okCompat = isequal(f6, fEmpty) && isequal(s6, sEmpty) && isequal(c6, cEmpty) && ...
                   isequal(f6, fExp) && isequal(s6, sExp) && isequal(c6, cExp) && ...
                   numel(s6) == 8 && sum(s6) >= 1 && numel(c6) == 18;
        checks(end+1) = makeCheck('FS_FOSCA_wrapper 6-arg / struct() / alpha=0.82 parity', okCompat, ...
            sprintf('f=%.6f, |S|=%d', f6, sum(s6)));

        % Boundary values 0.05 and 0.99 succeed
        rng(99, 'twister');
        [fLo, sLo, cLo] = FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 0.05));
        rng(99, 'twister');
        [fHi, sHi, cHi] = FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 0.99));
        okAlphaBnd = isfinite(fLo) && isfinite(fHi) && sum(sLo) >= 1 && sum(sHi) >= 1 && ...
                     numel(cLo) == 18 && numel(cHi) == 18;
        checks(end+1) = makeCheck('FS_FOSCA_wrapper boundary alpha (0.05 & 0.99)', okAlphaBnd, ...
            sprintf('f(0.05)=%.4f, f(0.99)=%.4f', fLo, fHi));

        % Invalid opts & alpha inputs rejected
        invalidCalls = { ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 0.04)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 1.0)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', NaN)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', Inf)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', -0.5)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', [0.5 0.8])), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', [])), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', '0.82')), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', 0.5 + 1i)), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, 0.82), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, []), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct([])), ...
            @() FS_FOSCA_wrapper(Xsyn, Ysyn, 6, 18, 5, 5, struct('alpha', {0.5, 0.8})) ...
        };
        rejectFlags = cellfun(@expectError, invalidCalls);
        okReject = all(rejectFlags);
        checks(end+1) = makeCheck('FS_FOSCA_wrapper invalid opts/alpha rejection', okReject, ...
            sprintf('%d/%d invalid cases rejected', sum(rejectFlags), numel(rejectFlags)));
    else
        checks(end+1) = makeCheck('FS_FOSCA_wrapper toolbox checks (SKIPPED: no Stats Toolbox)', true, ...
            'Statistics and Machine Learning Toolbox not installed');
    end

    %% Summary
    nPass = sum([checks.passed]);
    nTot  = numel(checks);
    for k = 1:nTot
        statusStr = 'PASS';
        if ~checks(k).passed; statusStr = 'FAIL'; end
        fprintf('  [%s] %s -- %s\n', statusStr, checks(k).name, checks(k).detail);
    end
    fprintf('=== verify_core result: %d / %d PASSED ===\n', nPass, nTot);

    report = struct('passed', nPass == nTot, 'nPass', nPass, 'nTotal', nTot, 'checks', checks);
    if nPass ~= nTot
        error('FOSCA:VerifyCoreFailed', 'verify_core failed (%d/%d passed).', nPass, nTot);
    end
end


function c = makeCheck(name, ok, detail)
    c = struct('name', name, 'passed', logical(ok), 'detail', string(detail));
end


function didError = expectError(fn)
    didError = false;
    try
        fn();
    catch
        didError = true;
    end
end
