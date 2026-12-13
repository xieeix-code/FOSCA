function report = validate_datasets(dataDir, manifestPath, checkHash)
% VALIDATE_DATASETS Verify local XLSX benchmark datasets against dataset_manifest.csv.
%
% Syntax:
%   report = validate_datasets()
%   report = validate_datasets(dataDir)
%   report = validate_datasets(dataDir, manifestPath)
%   report = validate_datasets(dataDir, manifestPath, checkHash)
%
% Inputs:
%   dataDir      - Folder containing local .xlsx datasets.
%                  Default: datasets/local/
%   manifestPath - Path to dataset manifest CSV.
%                  Default: datasets/dataset_manifest.csv
%   checkHash    - Logical flag controlling SHA-256 enforcement (default: true).
%                  Set false to validate only existence, dimensions (N, D, C),
%                  and finite numeric features for user-rebuilt workbooks.
%
% Output:
%   report - Struct with fields dataDir, manifestPath, checkHash, summary (table),
%            numExpected, numFound, numSchemaValid, numHashMatched, allValid.

    thisDir = fileparts(mfilename('fullpath'));

    if nargin < 1 || isempty(dataDir)
        dataDir = fullfile(thisDir, 'local');
    else
        dataDir = char(dataDir);
    end
    if nargin < 2 || isempty(manifestPath)
        manifestPath = fullfile(thisDir, 'dataset_manifest.csv');
    else
        manifestPath = char(manifestPath);
    end
    if nargin < 3 || isempty(checkHash)
        checkHash = true;
    else
        checkHash = logical(checkHash);
    end

    if ~isfile(manifestPath)
        error('FOSCA:MissingManifest', 'Dataset manifest not found: %s', manifestPath);
    end

    opts = detectImportOptions(manifestPath, 'VariableNamingRule', 'preserve');
    strCols = intersect({'dataset_id', 'dataset_name', 'file_name', 'sha256', 'source_family', 'source_note'}, opts.VariableNames);
    if ~isempty(strCols)
        opts = setvartype(opts, strCols, 'string');
    end
    M = readtable(manifestPath, opts);

    reqCols = {'dataset_id', 'dataset_name', 'file_name', 'features', 'samples', 'classes', 'sha256'};
    for c = 1:numel(reqCols)
        if ~ismember(reqCols{c}, M.Properties.VariableNames)
            error('FOSCA:InvalidManifest', 'Manifest missing required column: %s', reqCols{c});
        end
    end

    nDS = height(M);
    DatasetID      = M.dataset_id;
    DatasetName    = M.dataset_name;
    FileName       = M.file_name;
    Exists         = false(nDS, 1);
    DimsOK         = false(nDS, 1);
    FiniteOK       = false(nDS, 1);
    HashOK         = false(nDS, 1);
    ObservedShape  = repmat("", nDS, 1);
    ObservedSHA256 = repmat("", nDS, 1);
    Status         = repmat("", nDS, 1);

    for i = 1:nDS
        expHash = lower(strtrim(M.sha256(i)));
        if isempty(regexp(char(expHash), '^[0-9a-f]{64}$', 'once'))
            error('FOSCA:InvalidManifestHash', ...
                'Invalid SHA-256 entry in manifest row %d (%s).', i, DatasetName(i));
        end

        fpath = fullfile(dataDir, char(FileName(i)));
        if ~isfile(fpath)
            Status(i) = "missing";
            continue;
        end
        Exists(i) = true;

        try
            obsHash = computeFileSHA256(fpath);
            ObservedSHA256(i) = obsHash;
            HashOK(i) = strcmpi(obsHash, expHash);

            T = readtable(fpath);
            if width(T) < 2
                Status(i) = "invalid_table_columns";
                continue;
            end
            X = T{:, 1:end-1};
            Y = T{:, end};
            Ycat = Y;
            if iscell(Ycat) || isstring(Ycat) || ischar(Ycat)
                Ycat = categorical(Ycat);
            end

            nS = size(X, 1);
            nF = size(X, 2);
            nC = numel(unique(Ycat));
            ObservedShape(i) = sprintf('%dx%d (%d cls)', nS, nF, nC);

            FiniteOK(i) = isnumeric(X) && isreal(X) && all(isfinite(X(:)));
            DimsOK(i)   = (nS == M.samples(i)) && (nF == M.features(i)) && (nC == M.classes(i));

            if ~FiniteOK(i)
                Status(i) = "nonfinite_features";
            elseif ~DimsOK(i)
                Status(i) = sprintf('dim_mismatch(exp %dx%d/%d)', M.samples(i), M.features(i), M.classes(i));
            elseif checkHash && ~HashOK(i)
                Status(i) = "sha256_mismatch";
            elseif ~checkHash && ~HashOK(i)
                Status(i) = "schema_ok_hash_unchecked";
            else
                Status(i) = "ok";
            end
        catch ME
            Status(i) = "read_error: " + string(ME.message);
        end
    end

    summaryTable = table(DatasetID, DatasetName, FileName, Exists, DimsOK, FiniteOK, HashOK, ...
        ObservedShape, ObservedSHA256, Status);

    if checkHash
        allValid = (nDS > 0) && all(Exists & DimsOK & FiniteOK & HashOK);
    else
        allValid = (nDS > 0) && all(Exists & DimsOK & FiniteOK);
    end

    report = struct( ...
        'dataDir', dataDir, ...
        'manifestPath', manifestPath, ...
        'checkHash', checkHash, ...
        'summary', summaryTable, ...
        'numExpected', nDS, ...
        'numFound', sum(Exists), ...
        'numSchemaValid', sum(Exists & DimsOK & FiniteOK), ...
        'numHashMatched', sum(Exists & HashOK), ...
        'allValid', allValid);
end


function h = computeFileSHA256(filePath)
    md = java.security.MessageDigest.getInstance('SHA-256');
    fid = fopen(filePath, 'rb');
    if fid < 0
        error('FOSCA:FileReadError', 'Cannot open file for SHA-256: %s', filePath);
    end
    c = onCleanup(@() fclose(fid));
    while ~feof(fid)
        buf = fread(fid, 1048576, '*uint8');
        if ~isempty(buf)
            md.update(buf);
        end
    end
    digest = typecast(md.digest(), 'uint8');
    h = string(lower(reshape(dec2hex(digest, 2).', 1, [])));
end
