function X = initialization(N, dim, ub, lb)
% INITIALIZATION Clean-room uniform box initialization for population optimizers.
%
% Syntax:
%   X = initialization(N, dim, ub, lb)
%
% Inputs:
%   N   - Population size (positive integer scalar).
%   dim - Decision-space dimensionality (positive integer scalar).
%   ub  - Upper bound (finite real scalar or vector of length dim).
%   lb  - Lower bound (finite real scalar or vector of length dim).
%
% Output:
%   X   - N x dim matrix sampled uniformly inside [lb, ub].
%
% Provenance:
%   Independent clean-room implementation authored for this public release
%   to support locally supplied external baseline optimizers without
%   redistributing third-party initialization source files.

    validatePositiveInt(N, 'N');
    validatePositiveInt(dim, 'dim');

    if ~isnumeric(lb) || ~isreal(lb) || any(~isfinite(lb(:)))
        error('FOSCA:InvalidLowerBound', 'lb must contain finite real values.');
    end
    if ~isnumeric(ub) || ~isreal(ub) || any(~isfinite(ub(:)))
        error('FOSCA:InvalidUpperBound', 'ub must contain finite real values.');
    end

    if isscalar(lb) && isscalar(ub)
        if lb > ub
            error('FOSCA:InvalidBoundOrder', 'lb must be <= ub.');
        end
        X = double(lb) + (double(ub) - double(lb)) .* rand(N, dim);
        return;
    end

    lbRow = expandToRow(lb, dim, 'lb');
    ubRow = expandToRow(ub, dim, 'ub');
    if any(lbRow > ubRow)
        error('FOSCA:InvalidBoundOrder', 'Every element of lb must be <= ub.');
    end

    X = zeros(N, dim);
    for j = 1:dim
        X(:, j) = lbRow(j) + (ubRow(j) - lbRow(j)) .* rand(N, 1);
    end
end


function validatePositiveInt(val, name)
    if ~isnumeric(val) || ~isreal(val) || ~isscalar(val) || ...
            ~isfinite(val) || val < 1 || floor(val) ~= val
        error('FOSCA:InvalidDimension', '%s must be a positive integer scalar.', name);
    end
end


function row = expandToRow(v, dim, name)
    if isscalar(v)
        row = repmat(double(v), 1, dim);
    else
        row = double(reshape(v, 1, []));
        if numel(row) ~= dim
            error('FOSCA:InvalidBoundLength', '%s must be scalar or have length %d.', name, dim);
        end
    end
end
