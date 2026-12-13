function res = demo()
% DEMO Zero-dependency standalone demonstration of FOSCA_FE.
%
% Runs FOSCA_FE on a synthetic 20-feature binary classification task using
% a pure base-MATLAB nearest-centroid evaluator (no external datasets, no
% third-party baselines, and no MATLAB toolboxes required).
%
% Usage:
%   demo
%   res = demo();

    setup();
    rng(42, 'twister');

    % 1. Build deterministic synthetic dataset (180 samples x 20 features):
    %    Features 1..4 are informative; features 5..20 are pure Gaussian noise.
    nPerClass = 90;
    dim = 20;
    signal = [1.3, -1.1, 1.0, -1.2];

    Xpos = randn(nPerClass, dim);
    Xneg = randn(nPerClass, dim);
    Xpos(:, 1:4) = Xpos(:, 1:4) + signal;
    Xneg(:, 1:4) = Xneg(:, 1:4) - signal;

    X = [Xpos; Xneg];
    Y = [ones(nPerClass, 1); zeros(nPerClass, 1)];

    % Fixed 70/30 stratified split without Statistics Toolbox dependency
    trIdx = [1:63, (nPerClass + 1):(nPerClass + 63)];
    vaIdx = [64:90, (nPerClass + 64):(nPerClass + 90)];
    Xtr = X(trIdx, :); Ytr = Y(trIdx);
    Xva = X(vaIdx, :); Yva = Y(vaIdx);

    % 2. Base-MATLAB wrapper objective matching Eq. (6): 0.99 * MCE + 0.01 * (|S|/D)
    fobj = @(x) syntheticCentroidFitness(x, Xtr, Ytr, Xva, Yva);

    % 3. Run FOSCA_FE with default fractional order alpha = 0.82
    PopSize = 20;
    MaxFE   = 400;
    opts = struct('alpha', 0.82);

    t0 = tic;
    [bestFit, bestPos, curve] = FOSCA_FE(PopSize, MaxFE, 0, 1, dim, fobj, opts);
    elapsed = toc(t0);

    bestMask = continuousToBinaryDemo(bestPos);
    selectedIdx = find(bestMask == 1);

    fprintf('=== FOSCA Standalone Demo (Zero External Dependencies) ===\n');
    fprintf('Problem        : Synthetic 20D binary FS (features 1..4 informative)\n');
    fprintf('Budget         : PopSize = %d, MaxFE = %d, alpha = %.2f\n', PopSize, MaxFE, opts.alpha);
    fprintf('Initial fit    : %.6f\n', curve(1));
    fprintf('Final best fit : %.6f\n', bestFit);
    fprintf('Selected (%d/%d): [%s]\n', sum(bestMask), dim, num2str(selectedIdx));
    fprintf('Elapsed time   : %.4f s\n', elapsed);

    if nargout > 0
        res = struct( ...
            'bestFitness', bestFit, ...
            'bestPosition', bestPos, ...
            'bestMask', bestMask, ...
            'selectedIdx', selectedIdx, ...
            'curve', curve, ...
            'elapsed', elapsed);
    end
end


function mask = continuousToBinaryDemo(x)
    mask = x > 0.5;
    if ~any(mask)
        [~, idx] = max(x);
        mask(idx) = true;
    end
    mask = double(mask);
end


function fit = syntheticCentroidFitness(x, Xtr, Ytr, Xva, Yva)
    mask = logical(continuousToBinaryDemo(x));
    XsTr = Xtr(:, mask);
    XsVa = Xva(:, mask);

    % Standardize using training statistics
    mu = mean(XsTr, 1);
    sd = std(XsTr, 0, 1);
    sd(sd < eps) = 1;
    XsTr = (XsTr - mu) ./ sd;
    XsVa = (XsVa - mu) ./ sd;

    % Two-class nearest centroid classifier (pure base MATLAB)
    c1 = mean(XsTr(Ytr == 1, :), 1);
    c0 = mean(XsTr(Ytr == 0, :), 1);
    d1 = sum((XsVa - c1).^2, 2);
    d0 = sum((XsVa - c0).^2, 2);
    Ypred = double(d1 < d0);

    mce = mean(Ypred ~= Yva);
    featRatio = sum(mask) / size(Xtr, 2);
    fit = 0.99 * mce + 0.01 * featRatio;
end
