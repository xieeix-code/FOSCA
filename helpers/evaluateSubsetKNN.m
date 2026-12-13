function [cm, mce, pre, acc, rec, f1, rocInfo] = evaluateSubsetKNN( ...
    subset, X_train, Y_train, X_test, Y_test, kKNN)
% EVALUATESUBSETKNN Evaluate a binary feature subset on the outer test set using KNN.
%
% Syntax:
%   [cm, mce, pre, acc, rec, f1, rocInfo] = evaluateSubsetKNN( ...
%       subset, X_train, Y_train, X_test, Y_test, kKNN)
%
% Inputs:
%   subset  - Binary/logical vector of length D indicating selected features.
%             If all entries are zero, feature 1 is selected as a fallback.
%   X_train - Training feature matrix (N_train x D).
%   Y_train - Training labels (N_train x 1).
%   X_test  - Test feature matrix (N_test x D).
%   Y_test  - Test labels (N_test x 1).
%   kKNN    - Number of nearest neighbors (positive integer, code default: 5).
%
% Outputs:
%   cm      - Confusion matrix ordered by unique([Y_train; Y_test]).
%   mce     - Misclassification error (1 - acc).
%   pre     - Macro-averaged precision across all classes.
%   acc     - Classification accuracy on X_test.
%   rec     - Macro-averaged recall across all classes.
%   f1      - Macro-averaged F1-score across all classes.
%   rocInfo - Struct with one-vs-rest ROC fields: classNames, FPR, TPR, AUC.
%
% Dependency:
%   Statistics and Machine Learning Toolbox (fitcknn, confusionmat, perfcurve).

    nFeat = size(X_train, 2);
    if ~isvector(subset) || numel(subset) ~= nFeat
        error('FOSCA:InvalidSubset', ...
            'subset must be a vector of length %d.', nFeat);
    end
    if size(X_test, 2) ~= nFeat
        error('FOSCA:FeatureDimMismatch', ...
            'X_test must have the same number of columns (%d) as X_train.', nFeat);
    end
    if ~isnumeric(kKNN) || ~isscalar(kKNN) || ~isfinite(kKNN) || kKNN < 1 || floor(kKNN) ~= kKNN
        error('FOSCA:InvalidKNN', 'kKNN must be a positive integer scalar.');
    end

    subset = reshape(logical(subset), 1, []);
    if ~any(subset)
        subset(1) = true;
    end

    Xtr = X_train(:, subset);
    Xte = X_test(:, subset);

    mdl = fitcknn(Xtr, Y_train, ...
        'NumNeighbors', kKNN, ...
        'Standardize', true);

    [Ypred, score] = predict(mdl, Xte);

    order = unique([Y_train(:); Y_test(:)]);
    cm = confusionmat(Y_test(:), Ypred(:), 'Order', order);

    acc = mean(Ypred(:) == Y_test(:));
    mce = 1 - acc;

    numClass = numel(order);
    precision_c = zeros(numClass, 1);
    recall_c    = zeros(numClass, 1);
    f1_c        = zeros(numClass, 1);

    for c = 1:numClass
        TP = cm(c, c);
        FP = sum(cm(:, c)) - TP;
        FN = sum(cm(c, :)) - TP;

        if TP + FP > 0
            precision_c(c) = TP / (TP + FP);
        end
        if TP + FN > 0
            recall_c(c) = TP / (TP + FN);
        end
        if precision_c(c) + recall_c(c) > 0
            f1_c(c) = 2 * precision_c(c) * recall_c(c) / (precision_c(c) + recall_c(c));
        end
    end

    pre = mean(precision_c);
    rec = mean(recall_c);
    f1  = mean(f1_c);

    classNames = mdl.ClassNames;
    numScoreClass = numel(classNames);

    rocInfo = struct();
    rocInfo.classNames = classNames;
    rocInfo.FPR = cell(numScoreClass, 1);
    rocInfo.TPR = cell(numScoreClass, 1);
    rocInfo.AUC = nan(numScoreClass, 1);

    for c = 1:numScoreClass
        posClass = classNames(c);
        isPos = (Y_test(:) == posClass);

        if numel(unique(isPos)) < 2
            rocInfo.FPR{c} = [];
            rocInfo.TPR{c} = [];
            rocInfo.AUC(c) = NaN;
        else
            [Xroc, Yroc, ~, auc] = perfcurve(Y_test(:), score(:, c), posClass);
            rocInfo.FPR{c} = Xroc;
            rocInfo.TPR{c} = Yroc;
            rocInfo.AUC(c) = auc;
        end
    end
end
