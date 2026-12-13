function rootDir = setup()
% SETUP Add FOSCA repository code folders to the active MATLAB search path.
%
% Usage:
%   setup
%   rootDir = setup();

    rootDir = fileparts(mfilename('fullpath'));

    candidateDirs = { ...
        fullfile(rootDir, 'algorithms'), ...
        fullfile(rootDir, 'algorithms', 'baselines'), ...
        fullfile(rootDir, 'helpers'), ...
        fullfile(rootDir, 'datasets'), ...
        fullfile(rootDir, 'analysis') ...
    };

    for i = 1:numel(candidateDirs)
        if isfolder(candidateDirs{i})
            addpath(candidateDirs{i});
        end
    end

    if nargout == 0
        fprintf('FOSCA paths configured from: %s\n', rootDir);
        clear rootDir;
    end
end
