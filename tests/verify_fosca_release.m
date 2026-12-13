function report = verify_fosca_release()
% VERIFY_FOSCA_RELEASE Master synthetic verification suite for FOSCA_GitHub.
%
% Runs all three public test suites in sequence using strictly synthetic data:
%   1) tests/verify_core.m
%   2) tests/verify_driver_and_deps.m
%   3) tests/verify_analysis.m
%
% Usage from repository root (interactive MATLAB):
%   addpath(fullfile(pwd,'tests')), verify_fosca_release

    tStart = tic;
    repoRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(repoRoot);
    addpath(fullfile(repoRoot, 'tests'));
    setup();

    hasStats = exist('fitcknn', 'file') && exist('cvpartition', 'file');
    hasPar   = license('test', 'Distrib_Computing_Toolbox') && ~isempty(which('parfor'));

    fprintf('=================================================================\n');
    fprintf('FOSCA Public Repository Release Verification\n');
    fprintf('MATLAB   : %s (%s)\n', version, computer);
    fprintf('Toolboxes: StatsML=%d | Parallel=%d\n', hasStats, hasPar);
    fprintf('RepoRoot : %s\n', repoRoot);
    fprintf('=================================================================\n\n');

    rCore   = verify_core();
    fprintf('\n');
    rDriver = verify_driver_and_deps();
    fprintf('\n');
    rAnal   = verify_analysis();

    elapsed = toc(tStart);
    totPass = rCore.nPass + rDriver.nPass + rAnal.nPass;
    totAll  = rCore.nTotal + rDriver.nTotal + rAnal.nTotal;
    allPass = rCore.passed && rDriver.passed && rAnal.passed;

    fprintf('\n=================================================================\n');
    fprintf('Consolidated Verification Summary\n');
    fprintf('  1. verify_core            : %2d / %2d PASSED\n', rCore.nPass,   rCore.nTotal);
    fprintf('  2. verify_driver_and_deps : %2d / %2d PASSED\n', rDriver.nPass, rDriver.nTotal);
    fprintf('  3. verify_analysis        : %2d / %2d PASSED\n', rAnal.nPass,   rAnal.nTotal);
    fprintf('  TOTAL                     : %2d / %2d PASSED (%.2f s)\n', totPass, totAll, elapsed);
    fprintf('=================================================================\n');

    report = struct( ...
        'passed', allPass, ...
        'matlabVersion', string(version), ...
        'computer', string(computer), ...
        'hasStatsToolbox', hasStats, ...
        'hasParallelToolbox', hasPar, ...
        'totalPassed', totPass, ...
        'totalChecks', totAll, ...
        'elapsedSec', elapsed, ...
        'core', rCore, ...
        'driverAndDeps', rDriver, ...
        'analysis', rAnal);

    if ~allPass
        error('FOSCA:ReleaseVerificationFailed', ...
            'Release verification failed (%d/%d checks passed).', totPass, totAll);
    end
end
