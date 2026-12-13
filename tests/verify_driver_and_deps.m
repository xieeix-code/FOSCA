function report = verify_driver_and_deps()
% VERIFY_DRIVER_AND_DEPS Verification suite for A_main.m, helpers, dataset
% validation, and external baseline registration/validation using strictly
% synthetic inputs (zero dependency on local archive or third-party data).
%
% Usage from repository root:
%   run(fullfile('tests', 'verify_driver_and_deps.m'))

    repoRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(repoRoot);
    setup();

    checks = struct('name', {}, 'passed', {}, 'detail', {});
    fprintf('=== Running tests/verify_driver_and_deps.m ===\n');

    % Isolated temporary workspace under tempdir
    workDir = fullfile(tempdir, ['fosca_test_c2_' char(java.util.UUID.randomUUID().toString())]);
    dataDir = fullfile(workDir, 'data');
    outDir  = fullfile(workDir, 'outputs');
    extDir  = fullfile(workDir, 'ext_baselines');
    mkdir(dataDir);
    mkdir(outDir);
    mkdir(extDir);
    savedPath = path;
    cleanupObj = onCleanup(@() cleanupWorkspace(workDir, savedPath));

    %% 1. Official dataset_manifest.csv schema & empty local dir validation
    manifestPath = fullfile(repoRoot, 'datasets', 'dataset_manifest.csv');
    M = readtable(manifestPath, 'TextType', 'string');
    okMan = (height(M) == 14) && isequal(M.dataset_id, ("DS" + (1:14))') && ...
            all(cellfun(@(s) ~isempty(regexp(char(s), '^[0-9a-f]{64}$', 'once')), cellstr(M.sha256)));
    checks(end+1) = makeCheck('dataset_manifest.csv 14-row schema & SHA-256 format', okMan, ...
        sprintf('rows=%d, IDs=%s..%s', height(M), M.dataset_id(1), M.dataset_id(end)));

    emptyDsRep = validate_datasets(fullfile(workDir, 'nonexistent_local'), manifestPath, true);
    okEmptyDs = (~emptyDsRep.allValid) && (emptyDsRep.numExpected == 14) && (emptyDsRep.numFound == 0);
    checks(end+1) = makeCheck('validate_datasets reports missing local datasets honestly', okEmptyDs, ...
        sprintf('found=%d/%d, allValid=%d', emptyDsRep.numFound, emptyDsRep.numExpected, emptyDsRep.allValid));

    %% 2. Synthetic XLSX creation + custom manifest schema & hash validation
    dsA = fullfile(dataDir, 'SynAlpha.xlsx');
    dsB = fullfile(dataDir, 'SynBeta.xlsx');
    writeSyntheticDataset(dsA, 40, 6, 101);
    writeSyntheticDataset(dsB, 44, 8, 202);
    hashA = sha256File(dsA);
    hashB = sha256File(dsB);

    synManifest = fullfile(workDir, 'syn_manifest.csv');
    fidM = fopen(synManifest, 'w');
    fprintf(fidM, 'dataset_id,dataset_name,file_name,features,samples,classes,file_bytes,sha256,source_family,source_note\n');
    fprintf(fidM, 'SYN1,SynAlpha,SynAlpha.xlsx,6,40,2,0,%s,Synthetic,test\n', hashA);
    fprintf(fidM, 'SYN2,SynBeta,SynBeta.xlsx,8,44,2,0,%s,Synthetic,test\n', hashB);
    fclose(fidM);

    synDsRep = validate_datasets(dataDir, synManifest, true);
    okSynDs = synDsRep.allValid && (synDsRep.numHashMatched == 2) && (synDsRep.numSchemaValid == 2);
    checks(end+1) = makeCheck('validate_datasets passes matching synthetic XLSX + SHA-256', okSynDs, ...
        sprintf('schema=%d/2, hash=%d/2', synDsRep.numSchemaValid, synDsRep.numHashMatched));

    % Hash mismatch detection
    badManifest = fullfile(workDir, 'bad_manifest.csv');
    fidB = fopen(badManifest, 'w');
    fprintf(fidB, 'dataset_id,dataset_name,file_name,features,samples,classes,file_bytes,sha256\n');
    fprintf(fidB, 'SYN1,SynAlpha,SynAlpha.xlsx,6,40,2,0,%s\n', repmat('0', 1, 64));
    fclose(fidB);
    badDsRep = validate_datasets(dataDir, badManifest, true);
    schemaOnlyRep = validate_datasets(dataDir, badManifest, false);
    okHashCheck = (~badDsRep.allValid) && (badDsRep.summary.Status(1) == "sha256_mismatch") && ...
                  schemaOnlyRep.allValid;
    checks(end+1) = makeCheck('validate_datasets detects SHA-256 mismatch & supports checkHash=false', okHashCheck, ...
        sprintf('strict=%d (%s), schemaOnly=%d', badDsRep.allValid, badDsRep.summary.Status(1), schemaOnlyRep.allValid));

    %% 3. Baseline registration & validation (empty external/ + synthetic mock)
    regEmpty = register_baselines({}, fullfile(workDir, 'no_external'));
    okRegEmpty = strcmp(regEmpty.modeRecommendation, 'standalone') && ...
                 numel(regEmpty.missing) == 15 && isempty(regEmpty.available);
    checks(end+1) = makeCheck('register_baselines standalone mode when external/ absent', okRegEmpty, ...
        sprintf('mode=%s, missing=%d/15', regEmpty.modeRecommendation, numel(regEmpty.missing)));

    % Create one valid mock baseline (FS_SCA_wrapper) and one broken mock (FS_GA_wrapper)
    writeMockBaseline(fullfile(extDir, 'FS_SCA_wrapper.m'), 'FS_SCA_wrapper', false);
    writeMockBaseline(fullfile(extDir, 'FS_GA_wrapper.m'),  'FS_GA_wrapper',  true);

    valMock = validate_baselines({'SCA', 'GA', 'MPA'}, extDir);
    rowSCA = valMock.summary(valMock.summary.Algorithm == "SCA", :);
    rowGA  = valMock.summary(valMock.summary.Algorithm == "GA",  :);
    rowMPA = valMock.summary(valMock.summary.Algorithm == "MPA", :);
    okValMock = valMock.coreUnshadowed && ...
                rowSCA.Present && rowSCA.HeaderOK && rowSCA.ContractOK && ...
                rowGA.Present && (~rowGA.ContractOK) && ...
                (~rowMPA.Present) && (~rowMPA.ContractOK) && ...
                (~valMock.allPresentValid);
    checks(end+1) = makeCheck('validate_baselines verifies valid mock, rejects broken mock, flags missing', okValMock, ...
        sprintf('SCA=%d, GA=%d, MPA_present=%d, unshadowed=%d', ...
        rowSCA.ContractOK, rowGA.ContractOK, rowMPA.Present, valMock.coreUnshadowed));

    % Restore clean path (no mock wrappers on path)
    path(savedPath);
    addpath(repoRoot);
    setup();

    %% 4. Toolbox-dependent checks: evaluateSubsetKNN, runFSAlgorithm, A_main, skipExisting
    if exist('fitcknn', 'file') && exist('cvpartition', 'file')
        % 4a. evaluateSubsetKNN direct check + empty-subset fallback
        rng(7, 'twister');
        Xtr = [randn(20, 5) + 1.5; randn(20, 5) - 1.5];
        Ytr = [ones(20, 1); 2 * ones(20, 1)];
        Xte = [randn(10, 5) + 1.5; randn(10, 5) - 1.5];
        Yte = [ones(10, 1); 2 * ones(10, 1)];
        [cm, mce, pre, acc, rec, f1, rocInfo] = evaluateSubsetKNN([1 1 0 0 0], Xtr, Ytr, Xte, Yte, 5);
        [~, mceEmpty, ~, accEmpty] = evaluateSubsetKNN([0 0 0 0 0], Xtr, Ytr, Xte, Yte, 5);
        okEval = isequal(size(cm), [2 2]) && abs((acc + mce) - 1) < 1e-15 && ...
                 all(isfinite([pre acc rec f1])) && numel(rocInfo.AUC) == 2 && ...
                 abs((accEmpty + mceEmpty) - 1) < 1e-15;
        checks(end+1) = makeCheck('evaluateSubsetKNN metrics, ROC & empty-subset fallback', okEval, ...
            sprintf('acc=%.3f, f1=%.3f, auc=%.3f', acc, f1, rocInfo.AUC(1)));

        % 4b. runFSAlgorithm dispatch, opts.alpha forwarding, missing baseline & unknown errors
        rng(33, 'twister');
        [f7, s7, c7] = runFSAlgorithm('FOSCA', Xtr, Ytr, 6, 12, 3, 3);
        rng(33, 'twister');
        [f8, s8, c8] = runFSAlgorithm('FOSCA', Xtr, Ytr, 6, 12, 3, 3, struct('alpha', 0.82));
        errMissing = expectErrorId(@() runFSAlgorithm('SCA', Xtr, Ytr, 6, 12, 3, 3), 'FOSCA:BaselineNotInstalled');
        errUnknown = expectErrorId(@() runFSAlgorithm('NONEXISTENT_ALG', Xtr, Ytr, 6, 12, 3, 3), 'FOSCA:UnknownAlgorithm');
        okDispatch = isequal(f7, f8) && isequal(s7, s8) && isequal(c7, c8) && errMissing && errUnknown;
        checks(end+1) = makeCheck('runFSAlgorithm FOSCA parity, missing-baseline & unknown-alg guards', okDispatch, ...
            sprintf('parity=%d, missingErr=%d, unknownErr=%d', isequal(f7, f8), errMissing, errUnknown));

        % 4c. A_main fresh run on 2 synthetic datasets + MAT vs 17-sig-fig CSV exact parity
        baseCfg = struct( ...
            'algNames', {{'FOSCA'}}, ...
            'numRun', 2, ...
            'PopSize', 6, ...
            'MaxFE', 14, ...
            'kFold', 3, ...
            'kKNN', 3, ...
            'alpha', 0.82, ...
            'holdoutRatio', 0.30, ...
            'splitSeed', 2026, ...
            'batchId', 'syn_c2_batch', ...
            'skipExisting', true, ...
            'useParallel', false, ...
            'dataDir', dataDir, ...
            'outputRoot', outDir);

        rep1 = A_main(baseCfg);
        matA   = char(rep1.datasets(1).matPath);
        runsA  = char(rep1.datasets(1).runsCsvPath);
        curvA  = char(rep1.datasets(1).curvesCsvPath);

        Sa = load(matA);
        Tr = readtable(runsA, 'TextType', 'string');
        Tc = readtable(curvA, 'TextType', 'string');
        maxRunDiff = max([ ...
            max(abs(Tr.Fitness - Sa.Results(1).Fitness(:))), ...
            max(abs(Tr.Accuracy - Sa.Results(1).Accuracy(:))), ...
            max(abs(Tr.MCE - Sa.Results(1).MCE(:))), ...
            max(abs(Tr.Precision - Sa.Results(1).Precision(:))), ...
            max(abs(Tr.Recall - Sa.Results(1).Recall(:))), ...
            max(abs(Tr.F1 - Sa.Results(1).F1(:))), ...
            max(abs(Tr.NumFeat - Sa.Results(1).NumFeat(:))) ...
        ]);
        c1FromCsv = Tc.best_fitness(Tc.run_id == 1);
        maxCurveDiff = max(abs(c1FromCsv(:) - Sa.Results(1).cg{1}(:)));
        okFresh = all([rep1.datasets.completed]) && all([rep1.datasets.action] == "computed") && ...
                  (height(Tr) == 2) && (height(Tc) == 28) && ...
                  (maxRunDiff <= 1e-15) && (maxCurveDiff <= 1e-15);
        checks(end+1) = makeCheck('A_main fresh run + MAT/CSV 17-sig-fig exact parity', okFresh, ...
            sprintf('maxRunDiff=%.2e, maxCurveDiff=%.2e', maxRunDiff, maxCurveDiff));

        % 4d. Same-config rerun skips & preserves MAT bytes verbatim
        origMatHashA = sha256File(matA);
        origRunsHashA = sha256File(runsA);
        rep2 = A_main(baseCfg);
        okSkip = all([rep2.datasets.action] == "skipped") && ...
                 strcmp(sha256File(matA), origMatHashA);
        checks(end+1) = makeCheck('A_main skipExisting reuses valid MAT & splitIdx verbatim', okSkip, ...
            sprintf('actions=[%s], hashUnchanged=%d', strjoin(cellstr([rep2.datasets.action]), ','), strcmp(sha256File(matA), origMatHashA)));

        % 4e. Missing CSV re-exported directly from validated MAT without rerunning
        delete(runsA);
        delete(curvA);
        rep3 = A_main(baseCfg);
        okReexp = (rep3.datasets(1).action == "skipped_reexported_csv") && ...
                  isfile(runsA) && isfile(curvA) && ...
                  strcmp(sha256File(runsA), origRunsHashA) && ...
                  strcmp(sha256File(matA), origMatHashA);
        checks(end+1) = makeCheck('A_main re-exports missing CSVs from validated MAT', okReexp, ...
            sprintf('action=%s, csvByteExact=%d', rep3.datasets(1).action, strcmp(sha256File(runsA), origRunsHashA)));

        % 4f. Negative skipExisting / anti-overwrite checks (6 distinct failure modes)
        negCfgBase = baseCfg;
        negCfgBase.targetDatasets = {'SynAlpha'};

        % (i) Changed numRun
        cfgNumRun = negCfgBase; cfgNumRun.numRun = 3;
        okNeg1 = expectConflictWithoutOverwrite(@() A_main(cfgNumRun), matA, origMatHashA);

        % (ii) Changed alpha
        cfgAlpha = negCfgBase; cfgAlpha.alpha = 0.50;
        okNeg2 = expectConflictWithoutOverwrite(@() A_main(cfgAlpha), matA, origMatHashA);

        % (iii) Modified input XLSX file (SHA-256 mismatch)
        dsABackup = fullfile(workDir, 'SynAlpha_backup.xlsx');
        copyfile(dsA, dsABackup);
        writeSyntheticDataset(dsA, 40, 6, 999);
        okNeg3 = expectConflictWithoutOverwrite(@() A_main(negCfgBase), matA, origMatHashA);
        copyfile(dsABackup, dsA, 'f');

        % (iv) Corrupted MAT file
        corruptCfg = negCfgBase; corruptCfg.batchId = 'neg_corrupt';
        corruptMatDir = fullfile(outDir, 'mat', 'neg_corrupt');
        mkdir(corruptMatDir);
        corruptMat = fullfile(corruptMatDir, 'SynAlpha.mat');
        fidBad = fopen(corruptMat, 'wb'); fwrite(fidBad, uint8('NOT_A_VALID_MAT_FILE')); fclose(fidBad);
        corruptHash = sha256File(corruptMat);
        okNeg4 = expectConflictWithoutOverwrite(@() A_main(corruptCfg), corruptMat, corruptHash);

        % (v) Incomplete run / truncated curve
        truncCfg = negCfgBase; truncCfg.batchId = 'neg_trunc';
        truncMatDir = fullfile(outDir, 'mat', 'neg_trunc');
        mkdir(truncMatDir);
        truncMat = fullfile(truncMatDir, 'SynAlpha.mat');
        St = load(matA);
        St.Results(1).cg{2} = St.Results(1).cg{2}(1:5); % truncated curve
        save(truncMat, '-struct', 'St', '-v7.3');
        truncHash = sha256File(truncMat);
        okNeg5 = expectConflictWithoutOverwrite(@() A_main(truncCfg), truncMat, truncHash);

        % (vi) Invalid overlapping splitIdx
        splitCfg = negCfgBase; splitCfg.batchId = 'neg_split';
        splitMatDir = fullfile(outDir, 'mat', 'neg_split');
        mkdir(splitMatDir);
        splitMat = fullfile(splitMatDir, 'SynAlpha.mat');
        Ss = load(matA);
        Ss.splitIdx.test(1) = Ss.splitIdx.train(1); % overlap
        save(splitMat, '-struct', 'Ss', '-v7.3');
        splitHash = sha256File(splitMat);
        okNeg6 = expectConflictWithoutOverwrite(@() A_main(splitCfg), splitMat, splitHash);

        negFlags = [okNeg1, okNeg2, okNeg3, okNeg4, okNeg5, okNeg6];
        checks(end+1) = makeCheck('A_main anti-overwrite & 6 mismatch/corruption guards', all(negFlags), ...
            sprintf('%d/6 conflict modes blocked without overwrite', sum(negFlags)));
    else
        checks(end+1) = makeCheck('A_main & KNN checks (SKIPPED: no Stats Toolbox)', true, ...
            'Statistics and Machine Learning Toolbox not installed');
    end

    %% Summary
    nPass = sum([checks.passed]);
    nTot  = numel(checks);
    for k = 1:nTot
        st = 'PASS';
        if ~checks(k).passed; st = 'FAIL'; end
        fprintf('  [%s] %s -- %s\n', st, checks(k).name, checks(k).detail);
    end
    fprintf('=== verify_driver_and_deps result: %d / %d PASSED ===\n', nPass, nTot);

    report = struct('passed', nPass == nTot, 'nPass', nPass, 'nTotal', nTot, 'checks', checks);
    if nPass ~= nTot
        error('FOSCA:VerifyDriverFailed', 'verify_driver_and_deps failed (%d/%d passed).', nPass, nTot);
    end
end


function ok = expectConflictWithoutOverwrite(fn, matPath, expectedHash)
    gotConflict = false;
    try
        fn();
    catch ME
        gotConflict = strcmp(ME.identifier, 'FOSCA:ExistingOutputConflict');
    end
    ok = gotConflict && isfile(matPath) && strcmp(sha256File(matPath), expectedHash);
end


function ok = expectErrorId(fn, expectedId)
    ok = false;
    try
        fn();
    catch ME
        ok = strcmp(ME.identifier, expectedId);
    end
end


function writeSyntheticDataset(xlsxPath, nSamples, nFeat, seed)
    rng(seed, 'twister');
    nHalf = floor(nSamples / 2);
    nRem  = nSamples - nHalf;
    X1 = randn(nHalf, nFeat); X1(:, 1:2) = X1(:, 1:2) + 1.4;
    X2 = randn(nRem,  nFeat); X2(:, 1:2) = X2(:, 1:2) - 1.4;
    X  = [X1; X2];
    Y  = [ones(nHalf, 1); 2 * ones(nRem, 1)];
    fNames = arrayfun(@(j) sprintf('F%d', j), 1:nFeat, 'UniformOutput', false);
    T = array2table([X, Y], 'VariableNames', [fNames, {'label'}]);
    writetable(T, xlsxPath);
end


function writeMockBaseline(filePath, fnName, makeBroken)
    fid = fopen(filePath, 'w');
    if makeBroken
        fprintf(fid, 'function [bestFitness, bestSubset, curve] = %s(X_train, ~, ~, MaxFE, ~, ~)\n', fnName);
        fprintf(fid, '    bestFitness = 0.25;\n');
        fprintf(fid, '    bestSubset = zeros(1, size(X_train, 2)); %% invalid empty subset\n');
        fprintf(fid, '    curve = ones(1, max(1, MaxFE - 1)); %% invalid length\n');
        fprintf(fid, 'end\n');
    else
        fprintf(fid, 'function [bestFitness, bestSubset, curve] = %s(X_train, ~, ~, MaxFE, ~, ~)\n', fnName);
        fprintf(fid, '    dim = size(X_train, 2);\n');
        fprintf(fid, '    bestSubset = zeros(1, dim); bestSubset(1) = 1;\n');
        fprintf(fid, '    curve = linspace(0.30, 0.10, MaxFE);\n');
        fprintf(fid, '    bestFitness = curve(end);\n');
        fprintf(fid, 'end\n');
    end
    fclose(fid);
end


function c = makeCheck(name, ok, detail)
    c = struct('name', name, 'passed', logical(ok), 'detail', string(detail));
end


function h = sha256File(filePath)
    md = java.security.MessageDigest.getInstance('SHA-256');
    fid = fopen(filePath, 'rb');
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


function cleanupWorkspace(workDir, savedPath)
    path(savedPath);
    if isfolder(workDir)
        try
            rmdir(workDir, 's');
        catch
        end
    end
end
