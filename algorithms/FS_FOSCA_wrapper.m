function [bestFitness, bestSubset, curve] = FS_FOSCA_wrapper( ...
    X_train, Y_train, PopSize, MaxFE, kFold, kKNN, opts)
% FS_FOSCA_wrapper Wrapper-based KNN feature selection using FOSCA_FE.
%
% Syntax:
%   [bestFitness, bestSubset, curve] = FS_FOSCA_wrapper( ...
%       X_train, Y_train, PopSize, MaxFE, kFold, kKNN)
%   [bestFitness, bestSubset, curve] = FS_FOSCA_wrapper( ...
%       X_train, Y_train, PopSize, MaxFE, kFold, kKNN, opts)
%
% Inputs:
%   X_train - Training feature matrix (N_train x D).
%   Y_train - Training class labels (N_train x 1).
%   PopSize - Population size (paper setting: 30).
%   MaxFE   - Maximum number of function evaluations (paper setting: 10000).
%   kFold   - Internal cross-validation folds on training set (paper setting: 5).
%   kKNN    - Number of nearest neighbors for KNN (code setting: 5).
%   opts    - Optional scalar struct supporting:
%               .alpha  Fractional order in [0.05, 0.99] (default: 0.82).
%             Omitting opts or passing struct() uses alpha = 0.82 and is
%             bit-for-bit identical to the original six-argument call.
%
% Outputs:
%   bestFitness - Minimum wrapper objective achieved within MaxFE evaluations.
%   bestSubset  - Binary row vector (1 x D, double) of selected features.
%   curve       - Best-so-far fitness history (1 x MaxFE).
%
% Evaluation protocol:
%   - Binarization: fixed strict threshold (x > 0.5) with argmax repair for
%     empty subsets.
%   - Objective: 0.99 * MCE_cv + 0.01 * (|S| / D), where MCE_cv is the mean
%     k-fold cross-validation misclassification error of a standardized KNN
%     classifier rebuilt via cvpartition on each fitness evaluation.
%
% Dependency:
%   Statistics and Machine Learning Toolbox (cvpartition, fitcknn).

    if nargin < 7
        alpha = 0.82;
    else
        alpha = parseAlphaOption(opts);
    end

    dim = size(X_train, 2);
    lb  = 0;
    ub  = 1;

    fobj = @(x) wrapperFitness(x, X_train, Y_train, kFold, kKNN);

    coreOpts = struct();
    coreOpts.alpha = alpha;
    coreOpts.useGreedy = true;
    coreOpts.useEliteCenter = true;

    [bestFitness, bestPos, curve] = FOSCA_FE(PopSize, MaxFE, lb, ub, dim, fobj, coreOpts);

    bestSubset = continuousToBinary(bestPos);
end


function alpha = parseAlphaOption(opts)
    defaultAlpha = 0.82;

    if ~isstruct(opts) || ~isscalar(opts)
        error('FOSCA:InvalidOpts', ...
            'Optional argument opts must be a scalar struct.');
    end

    if ~isfield(opts, 'alpha')
        alpha = defaultAlpha;
        return;
    end

    rawAlpha = opts.alpha;
    if ~isnumeric(rawAlpha) || ~isreal(rawAlpha) || ~isscalar(rawAlpha) || ...
            ~isfinite(rawAlpha) || rawAlpha < 0.05 || rawAlpha > 0.99
        error('FOSCA:InvalidAlpha', ...
            'opts.alpha must be a finite real scalar in [0.05, 0.99].');
    end

    alpha = double(rawAlpha);
end


function subset = continuousToBinary(x)
    subset = x > 0.5;

    if sum(subset) == 0
        [~, idx] = max(x);
        subset(idx) = 1;
    end

    subset = double(subset);
end


function fit = wrapperFitness(x, X_train, Y_train, kFold, kKNN)
    subset = continuousToBinary(x);
    fit = fitnessFunction(subset, X_train, Y_train, kFold, kKNN);
end


function fit = fitnessFunction(subset, X_train, Y_train, kFold, kKNN)
% Matches the main experimental protocol: a fresh k-fold cvpartition is
% generated on each objective evaluation.

    if sum(subset) == 0
        fit = 1e6;
        return;
    end

    Xs = X_train(:, logical(subset));
    cv = cvpartition(Y_train, 'KFold', kFold);

    mce_list = zeros(kFold, 1);

    for f = 1:kFold
        idxTr = training(cv, f);
        idxVa = test(cv, f);

        Xtr = Xs(idxTr, :);
        Ytr = Y_train(idxTr);

        Xva = Xs(idxVa, :);
        Yva = Y_train(idxVa);

        mdl = fitcknn(Xtr, Ytr, ...
            'NumNeighbors', kKNN, ...
            'Standardize', true);

        Ypred = predict(mdl, Xva);
        mce_list(f) = mean(Ypred ~= Yva);
    end

    MCE_cv    = mean(mce_list);
    featRatio = sum(subset) / size(X_train, 2);

    fit = 0.99 * MCE_cv + 0.01 * featRatio;
end
