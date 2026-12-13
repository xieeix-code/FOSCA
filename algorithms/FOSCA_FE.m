function [Destination_fitness, Destination_position, Convergence_curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj, opts)
% FOSCA_FE Fractional-Order Memory and Elite-Center-Guided Sine Cosine Algorithm.
%
% Official core optimizer accompanying:
%   Y. Xie, W. Li, B. Qin, K. Xu, and S. Gao, "Fractional-Order Memory and
%   Elite-Center-Guided Sine-Cosine Optimization for Feature Selection,"
%   Fractal and Fractional, vol. 10, no. 8, art. 526, 2026.
%   DOI: 10.3390/fractalfract10080526
%
% Syntax:
%   [bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj)
%   [bestFitness, bestPosition, curve] = FOSCA_FE(N, MaxFE, lb, ub, dim, fobj, opts)
%
% Inputs:
%   N     - Population size (positive integer).
%   MaxFE - Maximum number of real function evaluations (positive integer).
%   lb    - Lower bound (scalar or 1 x dim vector).
%   ub    - Upper bound (scalar or 1 x dim vector).
%   dim   - Problem dimensionality (positive integer).
%   fobj  - Objective function handle accepting a 1 x dim row vector and
%           returning a scalar fitness value to minimize.
%   opts  - Optional scalar struct with fields:
%             .alpha          Fractional order in [0.05, 0.99] (default: 0.82).
%             .useGreedy      Enable greedy individual acceptance (default: true).
%             .useEliteCenter Enable dynamic elite-center guidance (default: true).
%
% Outputs:
%   Destination_fitness  - Best fitness value found within MaxFE evaluations.
%   Destination_position - Continuous decision vector (1 x dim) attaining
%                          Destination_fitness.
%   Convergence_curve    - Row vector (1 x MaxFE) recording best-so-far
%                          fitness after each function evaluation.
%
% Notes:
%   - Each call to fobj(.) counts as exactly one function evaluation (FE).
%   - Core update equations, RNG draw order, and boundary clamping are
%     numerically identical to the archived main version (FOSCA2_FE.m).

    if nargin < 7 || isempty(opts)
        opts = struct();
    end

    alpha = getOption(opts, 'alpha', 0.82);
    alpha = min(max(alpha, 0.05), 0.99);

    useGreedy      = getOption(opts, 'useGreedy', true);
    useEliteCenter = getOption(opts, 'useEliteCenter', true);

    lbVec = expandBound(lb, dim);
    ubVec = expandBound(ub, dim);

    X = initialization(N, dim, ub, lb);
    X_prev1 = X;
    X_prev2 = X;

    Objective_values = inf(N, 1);
    Destination_fitness = inf;
    Destination_position = zeros(1, dim);

    Convergence_curve = inf(1, MaxFE);
    FE = 0;

    for i = 1:N
        Objective_values(i) = fobj(X(i, :));
        FE = FE + 1;

        if Objective_values(i) < Destination_fitness
            Destination_fitness = Objective_values(i);
            Destination_position = X(i, :);
        end

        Convergence_curve(FE) = Destination_fitness;
        if FE >= MaxFE
            return;
        end
    end

    c0 = alpha;
    c1 = 0.5 * alpha * (1 - alpha);
    c2 = (1/6) * alpha * (1 - alpha) * (2 - alpha);

    while FE < MaxFE
        tau = FE / MaxFE;

        if useEliteCenter
            Guide = computeEliteGuide(X, Objective_values, Destination_position, tau);
        else
            Guide = Destination_position;
        end

        exponent = 1 / max(alpha, eps);
        r1 = 2 * (1 - tau)^exponent;

        X_old = X;

        X_mem = c0 .* X + c1 .* X_prev1 + c2 .* X_prev2;

        R2 = 2 * pi * rand(N, dim);
        R3 = 2 * rand(N, dim);
        R4 = rand(N, dim);

        GuideMat = repmat(Guide, N, 1);
        Distance = abs(R3 .* GuideMat - X);

        Trig = sin(R2);
        cosMask = R4 >= 0.5;
        Trig(cosMask) = cos(R2(cosMask));

        X_candidate = X_mem + r1 .* Trig .* Distance;
        X_candidate = min(max(X_candidate, lbVec), ubVec);

        for i = 1:N
            if FE >= MaxFE
                break;
            end

            candidate_fit = fobj(X_candidate(i, :));
            FE = FE + 1;

            if ~useGreedy || candidate_fit <= Objective_values(i)
                X(i, :) = X_candidate(i, :);
                Objective_values(i) = candidate_fit;

                if candidate_fit < Destination_fitness
                    Destination_fitness = candidate_fit;
                    Destination_position = X_candidate(i, :);
                end
            end

            Convergence_curve(FE) = Destination_fitness;
        end

        X_prev2 = X_prev1;
        X_prev1 = X_old;
    end

    if FE < MaxFE
        Convergence_curve(FE+1:end) = Destination_fitness;
    end
end


function Guide = computeEliteGuide(X, fitness, gbest, tau)
% Dynamic fitness-weighted elite-center guide contracting smoothly toward gbest.

    N = size(X, 1);
    [~, order] = sort(fitness, 'ascend');

    L0 = max(1, round(N / 2));
    L = max(1, round(L0 - (L0 - 1) * tau));
    eliteIdx = order(1:L);

    worstFit = max(fitness);
    w = worstFit - fitness(eliteIdx);

    if sum(w) <= eps || any(~isfinite(w))
        eliteCenter = mean(X(eliteIdx, :), 1);
    else
        w = w ./ sum(w);
        eliteCenter = w' * X(eliteIdx, :);
    end

    blendToBest = tau^1.5;
    Guide = (1 - blendToBest) .* eliteCenter + blendToBest .* gbest;
end


function X = initialization(SearchAgents_no, dim, ub, lb)
    Boundary_no = size(ub, 2);

    if Boundary_no == 1
        X = rand(SearchAgents_no, dim) .* (ub - lb) + lb;
    else
        X = zeros(SearchAgents_no, dim);
        for i = 1:dim
            ub_i = ub(i);
            lb_i = lb(i);
            X(:, i) = rand(SearchAgents_no, 1) .* (ub_i - lb_i) + lb_i;
        end
    end
end


function b = expandBound(v, dim)
    if isscalar(v)
        b = repmat(v, 1, dim);
    else
        b = reshape(v, 1, []);
        if numel(b) ~= dim
            error('FOSCA:InvalidBounds', 'The bound vector length must be equal to dim.');
        end
    end
end


function val = getOption(opts, fieldName, defaultVal)
    if isstruct(opts) && isfield(opts, fieldName) && ~isempty(opts.(fieldName))
        val = opts.(fieldName);
    else
        val = defaultVal;
    end
end
