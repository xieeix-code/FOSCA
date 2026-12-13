function report = verify_analysis()
% VERIFY_ANALYSIS End-to-end synthetic verification of pure-CSV analysis tools:
%   - analysis/summarize_results.m
%   - analysis/friedman_from_csv.m
%   - analysis/plot_convergence.m
%
% Uses strictly synthetic data (zero dependency on local archive or historical results).
% Covers:
%   1) A_main -> CSV -> summarize_results (exact double-precision mean & sample std)
%   2) Missing run_id and duplicate run_id rejection in summarize_results
%   3) Single-algorithm (FOSCA-only) graceful Friedman skip
%   4) Insufficient common datasets graceful Friedman skip
%   5) Multi-algorithm Friedman with exact ties (both maximize & minimize metrics)
%      and exclusion of incomplete datasets
%   6) plot_convergence exact unsmoothed per-FE mean curves + headless PNG export
%   7) Re-exporting missing CSVs from validated MAT and re-running pure-CSV analysis
%
% Usage from repository root:
%   run(fullfile('tests', 'verify_analysis.m'))

    repoRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(repoRoot);
    setup();

    checks = struct('name', {}, 'passed', {}, 'detail', {});
    fprintf('=== Running tests/verify_analysis.m ===\n');

    workDir = fullfile(tempdir, ['fosca_test_c3_' char(java.util.UUID.randomUUID().toString())]);
    dataDir = fullfile(workDir, 'data');
    outDir  = fullfile(workDir, 'outputs');
    figDir  = fullfile(workDir, 'figures');
    extDir  = fullfile(workDir, 'ext_mock');
    synDir  = fullfile(workDir, 'syn_csv');
    mkdir(dataDir); mkdir(outDir); mkdir(figDir); mkdir(extDir); mkdir(synDir);

    savedPath = path;
    cleanupObj = onCleanup(@() cleanupWorkspace(workDir, savedPath)); %#ok<NASGU>

    %% 1. Synthetic multi-algorithm Friedman test with exact ties (pure CSV, zero toolbox required)
    % 4 datasets x 3 algorithms (AlgA, AlgB, AlgC) with exact ties on DS1 & DS2
    tieCsv = fullfile(synDir, 'summary_ties.csv');
    fidT = fopen(tieCsv, 'w');
    fprintf(fidT, 'dataset_id,dataset_name,algorithm,alpha,valid_runs,Fitness_mean,Fitness_std,Accuracy_mean,Accuracy_std,MCE_mean,MCE_std,Precision_mean,Precision_std,Recall_mean,Recall_std,F1_mean,F1_std,NumFeat_mean,NumFeat_std\n');
    % DS1: AlgA & AlgB tied best (Acc=0.90, Fit=0.10), AlgC worst (Acc=0.70, Fit=0.30) -> ranks [1.5, 1.5, 3.0]
    writeSummaryRow(fidT, 'DS1', 'Syn1', 'FOSCA', 0.82, 5, 0.10, 0.01, 0.90, 0.01, 0.10, 0.01, 0.90, 0.01, 0.90, 0.01, 0.90, 0.01, 3.0, 0.5);
    writeSummaryRow(fidT, 'DS1', 'Syn1', 'SCA',   NaN,  5, 0.10, 0.02, 0.90, 0.02, 0.10, 0.02, 0.90, 0.02, 0.90, 0.02, 0.90, 0.02, 4.0, 0.5);
    writeSummaryRow(fidT, 'DS1', 'Syn1', 'PSO',   NaN,  5, 0.30, 0.02, 0.70, 0.02, 0.30, 0.02, 0.70, 0.02, 0.70, 0.02, 0.70, 0.02, 5.0, 0.5);
    % DS2: FOSCA best (0.95/0.05), SCA & PSO tied (0.80/0.20) -> ranks [1.0, 2.5, 2.5]
    writeSummaryRow(fidT, 'DS2', 'Syn2', 'FOSCA', 0.82, 5, 0.05, 0.01, 0.95, 0.01, 0.05, 0.01, 0.95, 0.01, 0.95, 0.01, 0.95, 0.01, 2.0, 0.5);
    writeSummaryRow(fidT, 'DS2', 'Syn2', 'SCA',   NaN,  5, 0.20, 0.02, 0.80, 0.02, 0.20, 0.02, 0.80, 0.02, 0.80, 0.02, 0.80, 0.02, 4.0, 0.5);
    writeSummaryRow(fidT, 'DS2', 'Syn2', 'PSO',   NaN,  5, 0.20, 0.02, 0.80, 0.02, 0.20, 0.02, 0.80, 0.02, 0.80, 0.02, 0.80, 0.02, 4.0, 0.5);
    % DS3: FOSCA (1), SCA (2), PSO (3)
    writeSummaryRow(fidT, 'DS3', 'Syn3', 'FOSCA', 0.82, 5, 0.08, 0.01, 0.92, 0.01, 0.08, 0.01, 0.92, 0.01, 0.92, 0.01, 0.92, 0.01, 3.0, 0.5);
    writeSummaryRow(fidT, 'DS3', 'Syn3', 'SCA',   NaN,  5, 0.15, 0.02, 0.85, 0.02, 0.15, 0.02, 0.85, 0.02, 0.85, 0.02, 0.85, 0.02, 4.0, 0.5);
    writeSummaryRow(fidT, 'DS3', 'Syn3', 'PSO',   NaN,  5, 0.25, 0.02, 0.75, 0.02, 0.25, 0.02, 0.75, 0.02, 0.75, 0.02, 0.75, 0.02, 5.0, 0.5);
    % DS4: FOSCA (1), SCA (2), PSO (3)
    writeSummaryRow(fidT, 'DS4', 'Syn4', 'FOSCA', 0.82, 5, 0.06, 0.01, 0.94, 0.01, 0.06, 0.01, 0.94, 0.01, 0.94, 0.01, 0.94, 0.01, 2.5, 0.5);
    writeSummaryRow(fidT, 'DS4', 'Syn4', 'SCA',   NaN,  5, 0.14, 0.02, 0.86, 0.02, 0.14, 0.02, 0.86, 0.02, 0.86, 0.02, 0.86, 0.02, 3.5, 0.5);
    writeSummaryRow(fidT, 'DS4', 'Syn4', 'PSO',   NaN,  5, 0.22, 0.02, 0.78, 0.02, 0.22, 0.02, 0.78, 0.02, 0.78, 0.02, 0.78, 0.02, 4.5, 0.5);
    % DS5: incomplete dataset (missing PSO -> must be excluded cleanly)
    writeSummaryRow(fidT, 'DS5', 'Syn5', 'FOSCA', 0.82, 5, 0.09, 0.01, 0.91, 0.01, 0.09, 0.01, 0.91, 0.01, 0.91, 0.01, 0.91, 0.01, 3.0, 0.5);
    writeSummaryRow(fidT, 'DS5', 'Syn5', 'SCA',   NaN,  5, 0.19, 0.02, 0.81, 0.02, 0.19, 0.02, 0.81, 0.02, 0.81, 0.02, 0.81, 0.02, 4.0, 0.5);
    fclose(fidT);

    fTie = friedman_from_csv(tieCsv, {'Accuracy', 'Fitness'}, struct('sigLevel', 0.05, 'saveCsv', true));
    expAvgRanks = [1.125, 2.0, 2.875]; % mean of [1.5,1,1,1], [1.5,2.5,2,2], [3,2.5,3,3]
    % Exact tie-corrected chi2: N=4, k=3, R=[4.5, 8.0, 11.5], sum((R-8)^2)=24.5,
    % tieTerm = (2^3-2) + (2^3-2) = 12, denom = 4*3*4 - 12/2 = 42, chi2 = 12*24.5/42 = 7.0
    expChi2 = 7.0;
    okTie = (~fTie.skipped) && isequal(fTie.commonDatasets, ["DS1";"DS2";"DS3";"DS4"]) && ...
            isequal(fTie.excludedIncompleteDatasets, "DS5") && ...
            max(abs(fTie.results.Accuracy.avgRanks - expAvgRanks)) < 1e-12 && ...
            max(abs(fTie.results.Fitness.avgRanks - expAvgRanks)) < 1e-12 && ...
            abs(fTie.results.Accuracy.chi2 - expChi2) < 1e-12 && ...
            abs(fTie.results.Fitness.chi2 - expChi2) < 1e-12 && ...
            isfinite(fTie.results.Accuracy.pValue) && isfile(char(fTie.outCsvPath));
    checks(end+1) = makeCheck('friedman_from_csv exact tie ranks, metric directions & incomplete DS filter', okTie, ...
        sprintf('avgRanks=%s, chi2=%.4f, p=%.4f, excl=%s', ...
        mat2str(fTie.results.Accuracy.avgRanks), fTie.results.Accuracy.chi2, ...
        fTie.results.Accuracy.pValue, strjoin(fTie.excludedIncompleteDatasets, ',')));

    %% 2. Insufficient datasets (<2) graceful skip
    oneDsCsv = fullfile(synDir, 'summary_one_ds.csv');
    fid1 = fopen(oneDsCsv, 'w');
    fprintf(fid1, 'dataset_id,dataset_name,algorithm,alpha,valid_runs,Fitness_mean,Fitness_std,Accuracy_mean,Accuracy_std,MCE_mean,MCE_std,Precision_mean,Precision_std,Recall_mean,Recall_std,F1_mean,F1_std,NumFeat_mean,NumFeat_std\n');
    writeSummaryRow(fid1, 'DS1', 'Syn1', 'FOSCA', 0.82, 5, 0.10, 0.01, 0.90, 0.01, 0.10, 0.01, 0.90, 0.01, 0.90, 0.01, 0.90, 0.01, 3.0, 0.5);
    writeSummaryRow(fid1, 'DS1', 'Syn1', 'SCA',   NaN,  5, 0.20, 0.02, 0.80, 0.02, 0.20, 0.02, 0.80, 0.02, 0.80, 0.02, 0.80, 0.02, 4.0, 0.5);
    fclose(fid1);
    fOne = friedman_from_csv(oneDsCsv, {'Accuracy'});
    okOneSkip = fOne.skipped && contains(fOne.skipReason, "complete common dataset");
    checks(end+1) = makeCheck('friedman_from_csv skips gracefully with <2 common datasets', okOneSkip, fOne.skipReason);

    %% 3. Missing-run & duplicate-run rejection in summarize_results.m
    badRunDir1 = fullfile(synDir, 'missing_run'); mkdir(badRunDir1);
    fidMR = fopen(fullfile(badRunDir1, 'Syn1_runs.csv'), 'w');
    fprintf(fidMR, 'dataset_id,dataset_name,algorithm,alpha,run_id,Fitness,Accuracy,MCE,Precision,Recall,F1,NumFeat,TimeSec\n');
    fprintf(fidMR, 'DS1,Syn1,FOSCA,0.82,1,0.1,0.9,0.1,0.9,0.9,0.9,3,0.1\n');
    fprintf(fidMR, 'DS1,Syn1,FOSCA,0.82,3,0.12,0.88,0.12,0.88,0.88,0.88,4,0.1\n'); % missing run 2
    fclose(fidMR);
    okMissRun = expectErrorId(@() summarize_results(badRunDir1), 'FOSCA:MissingRunId');

    badRunDir2 = fullfile(synDir, 'dup_run'); mkdir(badRunDir2);
    fidDR = fopen(fullfile(badRunDir2, 'Syn1_runs.csv'), 'w');
    fprintf(fidDR, 'dataset_id,dataset_name,algorithm,alpha,run_id,Fitness,Accuracy,MCE,Precision,Recall,F1,NumFeat,TimeSec\n');
    fprintf(fidDR, 'DS1,Syn1,FOSCA,0.82,1,0.1,0.9,0.1,0.9,0.9,0.9,3,0.1\n');
    fprintf(fidDR, 'DS1,Syn1,FOSCA,0.82,1,0.12,0.88,0.12,0.88,0.88,0.88,4,0.1\n'); % duplicate run 1
    fclose(fidDR);
    okDupRun = expectErrorId(@() summarize_results(badRunDir2), 'FOSCA:DuplicateRunId');
    checks(end+1) = makeCheck('summarize_results rejects missing and duplicate run_id', okMissRun && okDupRun, ...
        sprintf('missingErr=%d, duplicateErr=%d', okMissRun, okDupRun));

    %% 4. Full A_main -> pure-CSV pipeline (single-alg skip, multi-alg Friedman, unsmoothed curves, MAT->CSV re-export)
    if exist('fitcknn', 'file') && exist('cvpartition', 'file')
        writeSyntheticDataset(fullfile(dataDir, 'SynOne.xlsx'), 40, 6, 301);
        writeSyntheticDataset(fullfile(dataDir, 'SynTwo.xlsx'), 44, 8, 302);

        % 4a. Single-algorithm (FOSCA only) run -> summarize -> Friedman skip
        cfgSingle = struct( ...
            'algNames', {{'FOSCA'}}, 'numRun', 3, 'PopSize', 6, 'MaxFE', 12, ...
            'kFold', 3, 'kKNN', 3, 'alpha', 0.82, 'holdoutRatio', 0.30, 'splitSeed', 2026, ...
            'batchId', 'c3_single', 'skipExisting', true, 'useParallel', false, ...
            'dataDir', dataDir, 'outputRoot', outDir);
        repS = A_main(cfgSingle);
        sumS = summarize_results(char(repS.csvOutDir));
        friS = friedman_from_csv(char(sumS.summaryPath));

        % Verify exact mean & sample std against MAT
        S1 = load(char(repS.datasets(1).matPath));
        row1 = sumS.summary(sumS.summary.dataset_name == "SynOne", :);
        errMeanStd = max([ ...
            abs(row1.Fitness_mean  - mean(S1.Results(1).Fitness)), ...
            abs(row1.Fitness_std   - std(S1.Results(1).Fitness, 0)), ...
            abs(row1.Accuracy_mean - mean(S1.Results(1).Accuracy)), ...
            abs(row1.Accuracy_std  - std(S1.Results(1).Accuracy, 0)), ...
            abs(row1.F1_mean       - mean(S1.Results(1).F1)), ...
            abs(row1.F1_std        - std(S1.Results(1).F1, 0)) ...
        ]);
        okSinglePipe = (sumS.numGroups == 2) && (row1.valid_runs == 3) && ...
                       (errMeanStd <= 1e-14) && friS.skipped && ...
                       contains(friS.skipReason, "only 1 algorithm");
        checks(end+1) = makeCheck('A_main (FOSCA only) -> summarize_results exact stats -> Friedman skip', okSinglePipe, ...
            sprintf('maxMeanStdErr=%.2e, friedmanSkipped=%d', errMeanStd, friS.skipped));

        % 4b. Multi-algorithm (FOSCA + synthetic mock SCA) -> summarize -> Friedman -> plot_convergence
        writeMockBaseline(fullfile(extDir, 'FS_SCA_wrapper.m'), 'FS_SCA_wrapper');
        register_baselines({'SCA'}, extDir);

        cfgMulti = cfgSingle;
        cfgMulti.algNames = {'FOSCA', 'SCA'};
        cfgMulti.batchId  = 'c3_multi';
        repM = A_main(cfgMulti);
        sumM = summarize_results(char(repM.csvOutDir));
        friM = friedman_from_csv(char(sumM.summaryPath), {'Accuracy', 'F1', 'Fitness'});
        pltM = plot_convergence(char(repM.csvOutDir), struct('outDir', figDir, 'formats', {{'png'}}, 'visible', false));

        % Verify unsmoothed mean curve matches MAT mean curve exactly for BOTH FOSCA and SCA
        Sm1 = load(char(repM.datasets(1).matPath));
        foscaMatMean = mean(vertcat(Sm1.Results(1).cg{:}), 1);
        scaMatMean   = mean(vertcat(Sm1.Results(2).cg{:}), 1);
        maxCurveErr  = max([ ...
            max(abs(pltM.datasets(1).curves(1).meanCurve - foscaMatMean)), ...
            max(abs(pltM.datasets(1).curves(2).meanCurve - scaMatMean)) ...
        ]);
        figFile1 = char(pltM.datasets(1).figurePaths(1));
        figFile2 = char(pltM.datasets(2).figurePaths(1));
        okMultiPipe = (sumM.numGroups == 4) && (~friM.skipped) && ...
                      isfinite(friM.results.Accuracy.chi2) && isfinite(friM.results.Accuracy.pValue) && ...
                      (maxCurveErr <= 1e-14) && isfile(figFile1) && isfile(figFile2);
        checks(end+1) = makeCheck('Multi-alg A_main -> summarize -> Friedman -> unsmoothed plot_convergence PNG', okMultiPipe, ...
            sprintf('maxCurveErr=%.2e, pngsExist=%d, chi2=%.3f', maxCurveErr, isfile(figFile1) && isfile(figFile2), friM.results.Accuracy.chi2));

        % 4c. Delete CSVs, re-export from validated MAT via A_main, verify identical summary & curves
        origSumText = fileread(char(sumM.summaryPath));
        delete(char(repM.datasets(1).runsCsvPath));
        delete(char(repM.datasets(1).curvesCsvPath));
        delete(char(sumM.summaryPath));

        repRe = A_main(cfgMulti);
        sumRe = summarize_results(char(repRe.csvOutDir));
        reSumText = fileread(char(sumRe.summaryPath));
        pltRe = plot_convergence(char(repRe.datasets(1).curvesCsvPath), struct('visible', false));
        reCurveErr = max(abs(pltRe.datasets(1).curves(1).meanCurve - foscaMatMean));
        okReexpPipe = (repRe.datasets(1).action == "skipped_reexported_csv") && ...
                      strcmp(origSumText, reSumText) && (reCurveErr <= 1e-14);
        checks(end+1) = makeCheck('MAT->CSV re-export reproduces byte-identical summary & curves', okReexpPipe, ...
            sprintf('action=%s, summaryIdentical=%d, curveErr=%.2e', ...
            repRe.datasets(1).action, strcmp(origSumText, reSumText), reCurveErr));
    else
        checks(end+1) = makeCheck('A_main->CSV pipeline checks (SKIPPED: no Stats Toolbox)', true, ...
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
    fprintf('=== verify_analysis result: %d / %d PASSED ===\n', nPass, nTot);

    report = struct('passed', nPass == nTot, 'nPass', nPass, 'nTotal', nTot, 'checks', checks);
    if nPass ~= nTot
        error('FOSCA:VerifyAnalysisFailed', 'verify_analysis failed (%d/%d passed).', nPass, nTot);
    end
end


function writeSummaryRow(fid, dsId, dsNm, alg, alphaVal, nRuns, ...
    fitM, fitS, accM, accS, mceM, mceS, preM, preS, recM, recS, f1M, f1S, nfM, nfS)
    if isnan(alphaVal); aTxt = 'NaN'; else; aTxt = sprintf('%.17g', alphaVal); end
    fprintf(fid, '%s,%s,%s,%s,%d,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g\n', ...
        dsId, dsNm, alg, aTxt, nRuns, ...
        fitM, fitS, accM, accS, mceM, mceS, preM, preS, recM, recS, f1M, f1S, nfM, nfS);
end


function writeSyntheticDataset(xlsxPath, nSamples, nFeat, seed)
    rng(seed, 'twister');
    nHalf = floor(nSamples / 2);
    nRem  = nSamples - nHalf;
    X1 = randn(nHalf, nFeat); X1(:, 1:2) = X1(:, 1:2) + 1.3;
    X2 = randn(nRem,  nFeat); X2(:, 1:2) = X2(:, 1:2) - 1.3;
    X  = [X1; X2];
    Y  = [ones(nHalf, 1); 2 * ones(nRem, 1)];
    fNames = arrayfun(@(j) sprintf('F%d', j), 1:nFeat, 'UniformOutput', false);
    T = array2table([X, Y], 'VariableNames', [fNames, {'label'}]);
    writetable(T, xlsxPath);
end


function writeMockBaseline(filePath, fnName)
    fid = fopen(filePath, 'w');
    fprintf(fid, 'function [bestFitness, bestSubset, curve] = %s(X_train, ~, ~, MaxFE, ~, ~)\n', fnName);
    fprintf(fid, '    dim = size(X_train, 2);\n');
    fprintf(fid, '    bestSubset = zeros(1, dim); bestSubset(end) = 1;\n');
    fprintf(fid, '    noise = 0.02 * rand();\n');
    fprintf(fid, '    curve = linspace(0.45 + noise, 0.25 + noise, MaxFE);\n');
    fprintf(fid, '    bestFitness = curve(end);\n');
    fprintf(fid, 'end\n');
    fclose(fid);
end


function ok = expectErrorId(fn, expectedId)
    ok = false;
    try
        fn();
    catch ME
        ok = strcmp(ME.identifier, expectedId);
    end
end


function c = makeCheck(name, ok, detail)
    c = struct('name', name, 'passed', logical(ok), 'detail', string(detail));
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
