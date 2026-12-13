function varargout = SiStER_Plot_ScatterFrames(targetDir, zVar, varargin)
% SiStER_Plot_ScatterFrames Animates and saves scatter plots of SiStER output.
%
% Usage:
%   SiStER_Plot_ScatterFrames('Wedge_default') % Will prompt for variable
%   SiStER_Plot_ScatterFrames('Wedge_default', 'all') % Plots all 9 variables
%   SiStER_Plot_ScatterFrames('Wedge_default', 10)    % Plots all 9 variables
%   SiStER_Plot_ScatterFrames('Wedge_default', 'Tm', 'markerSize', 15, 'dpi', 150)
%   SiStER_Plot_ScatterFrames('OTF6', 'sxxm', 'zoomx', [40 60], 'zoomy', [0 12], 'plotTopo', true, 'plotMoho', true)
%   SiStER_Plot_ScatterFrames('OTF6', 'Tm', 'cLimitStartFrame', 6) % Compute colorbar limits from file 6 onward
%   SiStER_Plot_ScatterFrames('OTF6', 'Tm', 'frames', 42)          % Re-plot only frame 42
%   stillBad = SiStER_Plot_ScatterFrames('OTF6', 'Tm', 'frames', [10 25 42])  % Returns any remaining mismatched frames

stillBad = [];

% Clear any stale DefaultFigureCreateFcn and suppress accessibility warning
try set(0, 'DefaultFigureCreateFcn', 'remove'); catch, end
warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');

    % 1. Enforce required directory input
    if nargin < 1 || isempty(targetDir)
        error('A target directory must be provided. Example: SiStER_Plot_ScatterFrames(''Wedge_default'')');
    end
    if ~isfolder(targetDir)
        error('Directory "%s" does not exist.', targetDir);
    end
    
    % 2. Handle zVar input or Interactive prompt
    knownOpts = {'filterAir','xVar','yVar','markerSize','figWidth','figHeight','cLimit', ...
                 'cLimitStartFrame','imgFormat','showFigure','useParallel','closePool', ...
                 'maxWorkers','colormap','bgColor','logZ','zoomx','zoomy','grid', ...
                 'plotTopo','topoColor','topoWidth','plotMoho','mohoColor','mohoWidth', ...
                 'mohoStyle','frames','verifyFrames','numTestFrames','fontName','fontSize','titleFontSize','dpi','deduplicate'};
    if nargin >= 2 && ischar(zVar) && any(strcmpi(zVar, knownOpts))
        varargin = [{zVar}, varargin];
        zVar = [];
    end

    if nargin >= 2 && isnumeric(zVar)
        zVar = num2str(zVar);
    end
    
    if nargin < 2 || isempty(zVar)
        fprintf('\n--- Available Marker Variables ---\n');
        fprintf('  1) epsIIm - 2nd invariant of strain rate (1/s)\n');
        fprintf('  2) etam   - Viscosity (Pa.s)\n');
        fprintf('  3) Tm     - Temperature\n');
        fprintf('  4) rhom   - Density (kg/m^3)\n');
        fprintf('  5) im     - Material Phase (rock type index)\n');
        fprintf('  6) ep     - Accumulated Plastic Strain\n');
        fprintf('  7) sxxm   - Normal Deviatoric Stress (Pa)\n');
        fprintf('  8) sxym   - Shear Deviatoric Stress (Pa)\n');
        fprintf('  9) idm    - Unique marker ID numbers\n');
        fprintf(' 10) all    - Plot all 9 standard variables\n');
        
        zVar = input('\nEnter a number (1-10), an exact variable name, or "all": ', 's');
    end
    
    switch strtrim(zVar)
        case '1', zVar = 'epsIIm';
        case '2', zVar = 'etam';
        case '3', zVar = 'Tm';
        case '4', zVar = 'rhom';
        case '5', zVar = 'im';
        case '6', zVar = 'ep';
        case '7', zVar = 'sxxm';
        case '8', zVar = 'sxym';
        case '9', zVar = 'idm';
        case '10', zVar = 'all';
        otherwise
            zVar = strtrim(zVar); 
            validVars = {'epsIIm', 'etam', 'Tm', 'rhom', 'im', 'ep', 'sxxm', 'sxym', 'idm', 'all'};
            if ~any(strcmpi(zVar, validVars))
                error('Invalid variable requested: "%s". Must be a valid variable name or number (1-10).', zVar);
            end
            matchIdx = find(strcmpi(zVar, validVars));
            zVar = validVars{matchIdx};
    end
    
    % === BATCH PROCESSING LOGIC FOR "ALL" ===
    if strcmp(zVar, 'all')
        pBatch = inputParser;
        pBatch.KeepUnmatched = true;
        addParameter(pBatch, 'useParallel', true, @islogical);
        addParameter(pBatch, 'closePool', true, @islogical);
        parse(pBatch, varargin{:});
        
        if pBatch.Results.useParallel && pBatch.Results.closePool
            batchPoolCleanup = onCleanup(@() delete(gcp('nocreate')));
        end
        
        allVars = {'epsIIm', 'etam', 'Tm', 'rhom', 'im', 'ep', 'sxxm', 'sxym', 'idm'};
        fprintf('\n======================================================\n');
        fprintf('Batch plotting ALL 9 variables in: %s\n', targetDir);
        fprintf('======================================================\n');
        
        allStillBad = [];
        for v = 1:length(allVars)
            fprintf('\n>>> Plotting variable %d/9: %s <<<\n', v, allVars{v});
            varBad = SiStER_Plot_ScatterFrames(targetDir, allVars{v}, varargin{:}, 'closePool', false);
            allStillBad = unique([allStillBad, varBad]);
        end
        stillBad = allStillBad;
        assignin('base', 'stillBad', stillBad);
        if nargout > 0
            varargout{1} = stillBad;
        end
        fprintf('\n=== Finished batch plotting all variables ===\n');
        return;
    end
    % ==============================================
    
    % 3. Parse optional arguments
    p = inputParser;
    addParameter(p, 'xVar', 'xm', @ischar);
    addParameter(p, 'yVar', 'ym', @ischar);
    addParameter(p, 'logZ', [], @(x) islogical(x) || isempty(x)); 
    addParameter(p, 'filterAir', true, @islogical);
    addParameter(p, 'markerSize', 10, @isnumeric);
    addParameter(p, 'figWidth', 1000, @isnumeric);
    addParameter(p, 'figHeight', 600, @isnumeric);
    addParameter(p, 'cLimit', [], @isnumeric);
    addParameter(p, 'cLimitStartFrame', 1, @(x) isnumeric(x) && isscalar(x) && x >= 1 && mod(x,1) == 0);
    addParameter(p, 'imgFormat', 'png', @ischar); 
    addParameter(p, 'dpi', 300, @isnumeric);
    addParameter(p, 'deduplicate', true, @islogical);
    addParameter(p, 'showFigure', false, @islogical); 
    addParameter(p, 'useParallel', true, @islogical); 
    addParameter(p, 'closePool', true, @islogical);
    addParameter(p, 'maxWorkers', 8, @isnumeric);
    addParameter(p, 'colormap', 'parula'); 
    addParameter(p, 'bgColor', 'w');
    addParameter(p, 'zoomx', [], @(x) isempty(x) || (isnumeric(x) && numel(x) == 2 && x(1) < x(2)));
    addParameter(p, 'zoomy', [], @(x) isempty(x) || (isnumeric(x) && numel(x) == 2 && x(1) < x(2)));
    addParameter(p, 'grid', false, @islogical);
    addParameter(p, 'plotTopo', false, @islogical);
    addParameter(p, 'topoColor', []);
    addParameter(p, 'topoWidth', 1.5, @isnumeric);
    addParameter(p, 'plotMoho', false, @islogical);
    addParameter(p, 'mohoColor', [0.85 0.15 0.15]);
    addParameter(p, 'mohoWidth', 1.5, @isnumeric);
    addParameter(p, 'mohoStyle', '--', @ischar);
    addParameter(p, 'frames', [], @(x) isempty(x) || (isnumeric(x) && all(x >= 1) && all(mod(x,1) == 0)));
    addParameter(p, 'verifyFrames', true, @islogical);
    addParameter(p, 'numTestFrames', 8, @(x) isnumeric(x) && isscalar(x) && x >= 1);
    addParameter(p, 'fontName', '', @ischar);
    addParameter(p, 'fontSize', 12, @isnumeric);
    addParameter(p, 'titleFontSize', 14, @isnumeric);
    % ---------------------------------------
    
    parse(p, varargin{:});
    opts = p.Results;
    
    % Resolve a consistent cross-OS font if not explicitly specified
    if isempty(opts.fontName)
        opts.fontName = resolveCrossPlatformFont();
    end
    
    if isempty(opts.logZ)
        opts.logZ = any(strcmp(zVar, {'epsIIm', 'etam'}));
    end
    
    if opts.logZ
        plotTitleVar = ['log_{10}(' strrep(zVar, '_', '\_') ')'];
    else
        plotTitleVar = strrep(zVar, '_', '\_');
    end
    
    % 4. Locate and sort .mat files
    matFiles = dir(fullfile(targetDir, '*.mat'));
    if isempty(matFiles)
        error('No .mat files found in directory: %s', targetDir);
    end
    
    fileNums = zeros(length(matFiles), 1);
    for k = 1:length(matFiles)
        [~, name, ~] = fileparts(matFiles(k).name);
        fileNums(k) = str2double(name);
    end
    [~, sortIdx] = sort(fileNums);
    matFiles = matFiles(sortIdx);
    numFiles = length(matFiles);
    
    % Validate requested target frames
    if isempty(opts.frames)
        targetFrames = 1:numFiles;
    else
        targetFrames = unique(opts.frames(:))';
        if any(targetFrames > numFiles)
            error('Requested frame %d exceeds total available .mat files (%d).', max(targetFrames), numFiles);
        end
    end
    numTarget = length(targetFrames);
    
    % 5. Create the output image directory (append zoom suffix to prevent overwriting)
    folderName = sprintf('%s_plots', zVar);
    if ~isempty(opts.zoomx) || ~isempty(opts.zoomy)
        folderName = [folderName '_zoom'];
        if ~isempty(opts.zoomx)
            folderName = sprintf('%s_x%gto%g', folderName, opts.zoomx(1), opts.zoomx(2));
        end
        if ~isempty(opts.zoomy)
            folderName = sprintf('%s_y%gto%g', folderName, opts.zoomy(1), opts.zoomy(2));
        end
    end
    
    outDir = fullfile(targetDir, folderName);
    if ~isfolder(outDir)
        mkdir(outDir);
    end
    fprintf('Plots will be saved as .%s (%d DPI, font: %s %g/%gpt) in: %s\n', ...
            opts.imgFormat, opts.dpi, opts.fontName, opts.fontSize, opts.titleFontSize, outDir);
    
    varsToLoad = {opts.xVar, opts.yVar, zVar, 'time', 'im'};
    if opts.plotTopo
        varsToLoad = [varsToLoad, {'topo_x', 'topo_y'}];
    end
    if opts.plotMoho
        varsToLoad = [varsToLoad, {'xm', 'ym'}];
    end
    varsToLoad = unique(varsToLoad);
    
    % Determine test frames (first min(8, numFiles) .mat files)
    nTest = min(opts.numTestFrames, numFiles);
    testFrames = 1:nTest;
    
    % Decide which files need to be loaded
    hasZoomX = ~isempty(opts.zoomx);
    hasZoomY = ~isempty(opts.zoomy);
    if ~isempty(opts.cLimit)
        filesToLoadIdx = unique([testFrames, targetFrames]);
    elseif opts.cLimitStartFrame > 1 && opts.cLimitStartFrame <= numFiles
        filesToLoadIdx = unique([testFrames, targetFrames, opts.cLimitStartFrame:numFiles]);
    else
        filesToLoadIdx = 1:numFiles;
    end
    numToLoad = length(filesToLoadIdx);
    
    % Start capped parallel pool only if loading/rendering multiple files
    runParallel = opts.useParallel && (numToLoad > 1 || numTarget > 1);
    if runParallel
        pool = gcp('nocreate');
        if isempty(pool)
            c = parcluster('Processes');
            % Clear any orphaned/queued jobs from previous interrupted runs
            try
                staleJobs = findJob(c);
                if ~isempty(staleJobs)
                    delete(staleJobs);
                end
            catch
            end
            targetWorkers = min([max(numToLoad, numTarget), opts.maxWorkers, c.NumWorkers]);
            if targetWorkers > 1
                parpool(c, targetWorkers);
            end
        end
        try
            pctRunOnAll set(0, 'DefaultFigureCreateFcn', 'remove');
            pctRunOnAll warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');
        catch
        end
        if opts.closePool
            poolCleanup = onCleanup(@() delete(gcp('nocreate')));
        end
    end
    
    % 6. SINGLE-PASS LOAD & LIMIT SCAN
    fprintf('Loading %d file(s) (rendering %d frame(s))...\n', numToLoad, numTarget);
    frames(numFiles) = struct('X', [], 'Y', [], 'Z', [], 'time', NaN, 'hasTime', false, ...
                              'topo_x', [], 'topo_y', [], 'moho_x', [], 'moho_y', [], ...
                              'fileName', '', 'valid', false);
    
    xMinArr = inf(numToLoad, 1); xMaxArr = -inf(numToLoad, 1);
    yMinArr = inf(numToLoad, 1); yMaxArr = -inf(numToLoad, 1);
    zMinArr = inf(numToLoad, 1); zMaxArr = -inf(numToLoad, 1);
    
    if hasZoomX
        xPad = 0.02 * (opts.zoomx(2) - opts.zoomx(1));
        xCrop = [opts.zoomx(1) - xPad, opts.zoomx(2) + xPad];
    else
        xCrop = [-inf, inf];
    end
    if hasZoomY
        yPad = 0.02 * (opts.zoomy(2) - opts.zoomy(1));
        yCrop = [opts.zoomy(1) - yPad, opts.zoomy(2) + yPad];
    else
        yCrop = [-inf, inf];
    end
    
    loadedFrames(numToLoad) = frames(1);
    if runParallel
        parfor i = 1:numToLoad
            idx = filesToLoadIdx(i);
            [loadedFrames(i), xMinArr(i), xMaxArr(i), yMinArr(i), yMaxArr(i), zMinArr(i), zMaxArr(i)] = ...
                loadSingleFrame(targetDir, matFiles(idx).name, varsToLoad, opts, zVar, hasZoomX, hasZoomY, xCrop, yCrop);
        end
    else
        for i = 1:numToLoad
            idx = filesToLoadIdx(i);
            [loadedFrames(i), xMinArr(i), xMaxArr(i), yMinArr(i), yMaxArr(i), zMinArr(i), zMaxArr(i)] = ...
                loadSingleFrame(targetDir, matFiles(idx).name, varsToLoad, opts, zVar, hasZoomX, hasZoomY, xCrop, yCrop);
        end
    end
    for i = 1:numToLoad
        frames(filesToLoadIdx(i)) = loadedFrames(i);
    end
    
    xMin = min(xMinArr); xMax = max(xMaxArr);
    yMin = min(yMinArr); yMax = max(yMaxArr);
    
    % Filter Z-limits to files >= cLimitStartFrame (fallback to all if none qualify)
    cLimMask = filesToLoadIdx(:) >= opts.cLimitStartFrame;
    if any(cLimMask) && any(isfinite(zMinArr(cLimMask)))
        zMin = min(zMinArr(cLimMask));
        zMax = max(zMaxArr(cLimMask));
    else
        if opts.cLimitStartFrame > 1
            warning('cLimitStartFrame (%d) yielded no valid files (total files: %d); falling back to all loaded files.', ...
                    opts.cLimitStartFrame, numFiles);
        end
        zMin = min(zMinArr);
        zMax = max(zMaxArr);
    end
    
    if hasZoomX, xLims = opts.zoomx; else, xLims = [xMin, xMax]; end
    if hasZoomY, yLims = opts.zoomy; else, yLims = [yMin, yMax]; end
    if ~isempty(opts.cLimit)
        cLims = opts.cLimit;
    else
        cLims = [zMin, zMax];
        if opts.cLimitStartFrame > 1
            fprintf('Colorbar limits computed from file %d onward: [%.4g, %.4g]\n', ...
                    opts.cLimitStartFrame, cLims(1), cLims(2));
        end
    end
    
    % --- Fix for uniform variables or flat spatial dimensions ---
    if cLims(1) >= cLims(2)
        if cLims(1) == 0, cLims = [-0.1, 0.1]; 
        else, cLims = [cLims(1) - abs(cLims(1))*0.01, cLims(1) + abs(cLims(1))*0.01]; end
    end
    if xLims(1) >= xLims(2)
        if xLims(1) == 0, xLims = [-0.1, 0.1]; 
        else, xLims = [xLims(1) - abs(xLims(1))*0.01, xLims(1) + abs(xLims(1))*0.01]; end
    end
    if yLims(1) >= yLims(2)
        if yLims(1) == 0, yLims = [-0.1, 0.1]; 
        else, yLims = [yLims(1) - abs(yLims(1))*0.01, yLims(1) + abs(yLims(1))*0.01]; end
    end
    % ------------------------------------------------------------
    
    % 7. SUB-PIXEL MARKER DEDUPLICATION (on both testFrames and targetFrames)
    framesToDeduplicate = unique([testFrames, targetFrames]);
    if opts.deduplicate
        nPixX = max(200, round(opts.figWidth));
        nPixY = max(200, round(opts.figHeight));
        
        maxCells = 600000;
        if (nPixX * nPixY) > maxCells
            scale = sqrt(maxCells / (nPixX * nPixY));
            nPixX = max(200, round(nPixX * scale));
            nPixY = max(200, round(nPixY * scale));
        end
        
        dxPix = (xLims(2) - xLims(1)) / nPixX;
        dyPix = (yLims(2) - yLims(1)) / nPixY;
        
        rawCount = 0;
        keptCount = 0;
        for k = framesToDeduplicate
            if ~frames(k).valid || isempty(frames(k).X), continue; end
            if ismember(k, targetFrames)
                rawCount = rawCount + numel(frames(k).X);
            end
            
            ix = floor((frames(k).X - xLims(1)) / dxPix);
            iy = floor((frames(k).Y - yLims(1)) / dyPix);
            pixKey = int64(ix) * int64(nPixY + 10) + int64(iy);
            [~, keepIdx] = unique(pixKey, 'last');
            keepIdx = sort(keepIdx);
            
            frames(k).X = frames(k).X(keepIdx);
            frames(k).Y = frames(k).Y(keepIdx);
            frames(k).Z = frames(k).Z(keepIdx);
            if ismember(k, targetFrames)
                keptCount = keptCount + numel(keepIdx);
            end
        end
        if rawCount > 0
            fprintf('Deduplicated markers at sub-pixel resolution: %d -> %d (%.1f%% reduction).\n', ...
                    round(rawCount/numTarget), round(keptCount/numTarget), 100*(1 - keptCount/rawCount));
        end
    end
    
    % 8. CALIBRATION TEST PASS ON FIRST 8 .MAT FILES
    [targetW, targetH] = calibrateFromTestFrames(frames, testFrames, opts, zVar, plotTitleVar, xLims, yLims, cLims, runParallel);
    fprintf('Calibrated baseline from first %d .mat file(s): %d x %d px (canvas %dx%d at %d DPI).\n', ...
            nTest, targetW, targetH, opts.figWidth, opts.figHeight, opts.dpi);
    
    fprintf('Limits locked (X: [%.2f, %.2f] km, Y: [%.2f, %.2f] km). Rendering...\n', xLims(1), xLims(2), yLims(1), yLims(2));
    
    % 9. PLOTTING LOOP
    if runParallel && numTarget > 1
        parfor i = 1:numTarget
            k = targetFrames(i);
            if ~frames(k).valid, continue; end
            fig = createLockedFigure('off', opts);
            [hScat, hTopo, hMoho, hTitle] = initFrameGraphics(fig, frames(k), opts, zVar, plotTitleVar, xLims, yLims, cLims);
            updateAndExportFrame(fig, hScat, hTopo, hMoho, hTitle, frames(k), opts, plotTitleVar, outDir, k);
            close(fig);
        end
    else
        renderFramesSequential(frames, targetFrames, opts, zVar, plotTitleVar, xLims, yLims, cLims, outDir, opts.showFigure);
    end
    
    % 10. VERIFY OUTPUT CONSISTENCY & AUTO-REPAIR MISMATCHED FRAMES
    if opts.verifyFrames
        mismatchedFrames = checkFrameConsistency(outDir, opts.imgFormat, targetW, targetH);
        if ~isempty(mismatchedFrames)
            missingDataFrames = mismatchedFrames(~[frames(mismatchedFrames).valid]);
            for idx = missingDataFrames
                [frames(idx), ~, ~, ~, ~, ~, ~] = loadSingleFrame( ...
                    targetDir, matFiles(idx).name, varsToLoad, opts, zVar, hasZoomX, hasZoomY, xCrop, yCrop);
                if opts.deduplicate && frames(idx).valid && ~isempty(frames(idx).X)
                    ix = floor((frames(idx).X - xLims(1)) / dxPix);
                    iy = floor((frames(idx).Y - yLims(1)) / dyPix);
                    pixKey = int64(ix) * int64(nPixY + 10) + int64(iy);
                    [~, keepIdx] = unique(pixKey, 'last');
                    keepIdx = sort(keepIdx);
                    frames(idx).X = frames(idx).X(keepIdx);
                    frames(idx).Y = frames(idx).Y(keepIdx);
                    frames(idx).Z = frames(idx).Z(keepIdx);
                end
            end
            
            fprintf('Auto-repairing %d inconsistent frame(s) sequentially to match %d x %d px...\n', ...
                    numel(mismatchedFrames), targetW, targetH);
            renderFramesSequential(frames, mismatchedFrames, opts, zVar, plotTitleVar, xLims, yLims, cLims, outDir, false);
            
            stillBad = checkFrameConsistency(outDir, opts.imgFormat, targetW, targetH);
            if isempty(stillBad)
                fprintf('Verification passed: all frames in %s now match (%d x %d px).\n', outDir, targetW, targetH);
            else
                warning('Frames %s still differ from baseline %d x %d px.', mat2str(stillBad), targetW, targetH);
            end
        end
    end
    
    assignin('base', 'stillBad', stillBad);
    if nargout > 0
        varargout{1} = stillBad;
    end
    fprintf('Finished saving %d frame(s) to %s\n', numTarget, outDir);
end

% =========================================================================
% LOCAL HELPER 0: Select best cross-platform sans-serif font installed on OS
% =========================================================================
function fName = resolveCrossPlatformFont()
    preferred = {'DejaVu Sans', 'Liberation Sans', 'Arial', 'Helvetica'};
    try
        installed = listfonts;
        for i = 1:numel(preferred)
            if any(strcmpi(installed, preferred{i}))
                fName = preferred{i};
                return;
            end
        end
    catch
    end
    fName = 'SansSerif';
end

% =========================================================================
% LOCAL HELPER 1: Render test plots for first 8 .mat files & lock dimensions
% =========================================================================
function [targetW, targetH] = calibrateFromTestFrames(frames, testFrames, opts, zVar, plotTitleVar, xLims, yLims, cLims, runParallel)
    tmpDir = tempname;
    mkdir(tmpDir);
    cleanupTmp = onCleanup(@() rmdirSafe(tmpDir));
    
    validTest = testFrames([frames(testFrames).valid]);
    if isempty(validTest)
        error('None of the first %d .mat files contained valid marker fields.', numel(testFrames));
    end
    
    if runParallel && numel(validTest) > 1
        parfor i = 1:numel(validTest)
            k = validTest(i);
            fig = createLockedFigure('off', opts);
            [hScat, hTopo, hMoho, hTitle] = initFrameGraphics(fig, frames(k), opts, zVar, plotTitleVar, xLims, yLims, cLims);
            updateAndExportFrame(fig, hScat, hTopo, hMoho, hTitle, frames(k), opts, plotTitleVar, tmpDir, k);
            close(fig);
        end
    else
        renderFramesSequential(frames, validTest, opts, zVar, plotTitleVar, xLims, yLims, cLims, tmpDir, false);
    end
    
    nTest = numel(validTest);
    dims = zeros(nTest, 2);
    for i = 1:nTest
        k = validTest(i);
        imgPath = fullfile(tmpDir, sprintf('frame_%04d.%s', k, opts.imgFormat));
        info = imfinfo(imgPath);
        dims(i, :) = [info.Width, info.Height];
    end
    
    [uniqueDims, ~, ic] = unique(dims, 'rows');
    counts = accumarray(ic, 1);
    [~, modeIdx] = max(counts);
    targetW = uniqueDims(modeIdx, 1);
    targetH = uniqueDims(modeIdx, 2);
    
    badTest = validTest((dims(:,1) ~= targetW) | (dims(:,2) ~= targetH));
    if ~isempty(badTest)
        fprintf('Test calibration detected %d outlier(s) in first %d frames; re-testing sequentially...\n', numel(badTest), nTest);
        renderFramesSequential(frames, badTest, opts, zVar, plotTitleVar, xLims, yLims, cLims, tmpDir, false);
        for k = badTest
            imgPath = fullfile(tmpDir, sprintf('frame_%04d.%s', k, opts.imgFormat));
            info = imfinfo(imgPath);
            if info.Width ~= targetW || info.Height ~= targetH
                warning('Test frame %d rendered at %d x %d px (baseline %d x %d px).', k, info.Width, info.Height, targetW, targetH);
            end
        end
    end
end

function rmdirSafe(dPath)
    if isfolder(dPath)
        try rmdir(dPath, 's'); catch, end
    end
end

% =========================================================================
% LOCAL HELPER 2: Single-pass .mat load, crop, and limit extraction
% =========================================================================
function [fData, xMin, xMax, yMin, yMax, zMin, zMax] = loadSingleFrame(targetDir, fileName, varsToLoad, opts, zVar, hasZoomX, hasZoomY, xCrop, yCrop)
    warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');
    fData = struct('X', [], 'Y', [], 'Z', [], 'time', NaN, 'hasTime', false, ...
                   'topo_x', [], 'topo_y', [], 'moho_x', [], 'moho_y', [], ...
                   'fileName', fileName, 'valid', false);
    xMin = inf; xMax = -inf; yMin = inf; yMax = -inf; zMin = inf; zMax = -inf;
    
    fullPath = fullfile(targetDir, fileName);
    try
        data = load(fullPath, varsToLoad{:});
    catch
        warning('Could not load %s. Skipping.', fileName);
        return;
    end
    
    if ~isfield(data, opts.xVar) || ~isfield(data, opts.yVar) || ~isfield(data, zVar)
        return;
    end
    
    X = data.(opts.xVar)(:);
    Y = data.(opts.yVar)(:);
    Z = data.(zVar)(:);
    if strcmp(opts.xVar, 'xm'), X = X / 1e3; end
    if strcmp(opts.yVar, 'ym'), Y = Y / 1e3; end
    
    mask = true(size(X));
    if opts.filterAir && isfield(data, 'im')
        mask = mask & (data.im(:) > 1);
    end
    
    if hasZoomX
        mask = mask & (X >= xCrop(1)) & (X <= xCrop(2));
    end
    if hasZoomY
        mask = mask & (Y >= yCrop(1)) & (Y <= yCrop(2));
    end
    
    X = X(mask); Y = Y(mask); Z = Z(mask);
    if opts.logZ, Z = log10(Z); end
    
    if ~isempty(X)
        limMask = true(size(X));
        if hasZoomX
            limMask = limMask & (X >= opts.zoomx(1)) & (X <= opts.zoomx(2));
        end
        if hasZoomY
            limMask = limMask & (Y >= opts.zoomy(1)) & (Y <= opts.zoomy(2));
        end
        if any(limMask)
            xMin = min(X(limMask)); xMax = max(X(limMask));
            yMin = min(Y(limMask)); yMax = max(Y(limMask));
            zMin = min(Z(limMask)); zMax = max(Z(limMask));
        end
    end
    
    fData.X = X;
    fData.Y = Y;
    fData.Z = Z;
    if isfield(data, 'time')
        fData.time = data.time;
        fData.hasTime = true;
    end
    if opts.plotTopo && isfield(data, 'topo_x') && isfield(data, 'topo_y')
        fData.topo_x = data.topo_x / 1e3;
        fData.topo_y = data.topo_y / 1e3;
    end
    if opts.plotMoho && isfield(data, 'im') && isfield(data, 'xm') && isfield(data, 'ym')
        xm_km = data.xm(:) / 1e3;
        ym_km = data.ym(:) / 1e3;
        im_all = data.im(:);
        edges = linspace(min(xm_km), max(xm_km), 400);
        mx = 0.5 * (edges(1:end-1) + edges(2:end));
        my = nan(size(mx));
        for b = 1:numel(mx)
            inBin = (xm_km >= edges(b)) & (xm_km < edges(b+1)) & (im_all == 3);
            if any(inBin)
                my(b) = min(ym_km(inBin));
            end
        end
        fData.moho_x = mx;
        fData.moho_y = my;
    end
    fData.valid = true;
end

% =========================================================================
% LOCAL HELPER 3: Create figure with locked pixel geometry & suppress warning
% =========================================================================
function fig = createLockedFigure(vis, opts)
    try set(0, 'DefaultFigureCreateFcn', 'remove'); catch, end
    warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');
    [~, fig] = evalc(sprintf('figure(''Visible'', ''%s'', ''Units'', ''pixels'', ''Position'', [100, 100, %g, %g], ''PaperPositionMode'', ''auto'')', ...
        vis, opts.figWidth, opts.figHeight));
    fig.Color = opts.bgColor;
end

% =========================================================================
% LOCAL HELPER 4: Sequential rendering helper
% =========================================================================
function renderFramesSequential(frames, frameList, opts, zVar, plotTitleVar, xLims, yLims, cLims, outDir, keepOpen)
    if keepOpen, vis = 'on'; else, vis = 'off'; end
    fig = createLockedFigure(vis, opts);
    
    validTargets = frameList([frames(frameList).valid]);
    if ~isempty(validTargets)
        firstValid = validTargets(1);
        [hScat, hTopo, hMoho, hTitle] = initFrameGraphics(fig, frames(firstValid), opts, zVar, plotTitleVar, xLims, yLims, cLims);
        for k = validTargets
            updateAndExportFrame(fig, hScat, hTopo, hMoho, hTitle, frames(k), opts, plotTitleVar, outDir, k);
        end
    end
    if ~keepOpen
        close(fig);
    end
end

% =========================================================================
% LOCAL HELPER 5: Initialize persistent axes, scatter, topo, moho, and colorbar
% =========================================================================
function [hScat, hTopo, hMoho, hTitle] = initFrameGraphics(fig, fData, opts, zVar, plotTitleVar, xLims, yLims, cLims)
    if isequal(opts.bgColor, 'k') || isequal(opts.bgColor, [0 0 0]) || isequal(opts.bgColor, 'black')
        txtColor = 'w';
    else
        txtColor = 'k';
    end
    
    clf(fig);
    ax = axes(fig);
    hScat = scatter(ax, fData.X, fData.Y, opts.markerSize, fData.Z, 'filled');
    
    hTopo = [];
    if opts.plotTopo
        if isempty(opts.topoColor)
            tColor = txtColor;
        else
            tColor = opts.topoColor;
        end
        hold(ax, 'on');
        hTopo = plot(ax, NaN, NaN, '-', 'Color', tColor, 'LineWidth', opts.topoWidth);
        hold(ax, 'off');
    end
    
    hMoho = [];
    if opts.plotMoho
        hold(ax, 'on');
        hMoho = plot(ax, NaN, NaN, opts.mohoStyle, 'Color', opts.mohoColor, 'LineWidth', opts.mohoWidth);
        hold(ax, 'off');
    end
    
    hTitle = title(ax, '', 'FontName', opts.fontName, 'FontUnits', 'points', 'FontSize', opts.titleFontSize, 'Color', txtColor);
    xlabel(ax, [strrep(opts.xVar, '_', '\_') ' (km)'], 'FontName', opts.fontName, 'FontUnits', 'points', 'FontSize', opts.fontSize, 'Color', txtColor);
    ylabel(ax, [strrep(opts.yVar, '_', '\_') ' (km)'], 'FontName', opts.fontName, 'FontUnits', 'points', 'FontSize', opts.fontSize, 'Color', txtColor);
    
    axis(ax, 'equal');
    xlim(ax, xLims);
    ylim(ax, yLims);
    box(ax, 'on');
    set(ax, 'YDir', 'reverse', 'FontName', opts.fontName, 'FontUnits', 'points', 'FontSize', opts.fontSize, ...
        'Color', opts.bgColor, 'XColor', txtColor, 'YColor', txtColor, ...
        'Clipping', 'on', 'ClippingStyle', 'rectangle');
    
    if opts.grid
        grid(ax, 'on');
        set(ax, 'Layer', 'top');
    else
        grid(ax, 'off');
    end
    
    if strcmp(zVar, 'im')
        minP = round(cLims(1));
        maxP = round(cLims(2));
        numP = max(1, maxP - minP + 1);
        
        baseCmap = feval(opts.colormap, numP);
        colormap(ax, baseCmap);
        clim(ax, [minP - 0.5, maxP + 0.5]);
        
        cb = colorbar(ax, 'Color', txtColor);
        cb.Ticks = minP:maxP;
    else
        colormap(ax, opts.colormap);
        cb = colorbar(ax, 'Color', txtColor);
        clim(ax, cLims);
    end
    set(cb, 'FontName', opts.fontName, 'FontSize', opts.fontSize);
    ylabel(cb, plotTitleVar, 'FontName', opts.fontName, 'FontUnits', 'points', 'FontSize', opts.fontSize, 'Color', txtColor);
end

% =========================================================================
% LOCAL HELPER 6: Update data handles in-place and export cropped frame
% =========================================================================
function updateAndExportFrame(fig, hScat, hTopo, hMoho, hTitle, fData, opts, plotTitleVar, outDir, k)
    set(hScat, 'XData', fData.X, 'YData', fData.Y, 'CData', fData.Z);
    
    if ~isempty(hTopo)
        if ~isempty(fData.topo_x)
            set(hTopo, 'XData', fData.topo_x, 'YData', fData.topo_y);
        else
            set(hTopo, 'XData', NaN, 'YData', NaN);
        end
    end
    
    if ~isempty(hMoho)
        if ~isempty(fData.moho_x)
            set(hMoho, 'XData', fData.moho_x, 'YData', fData.moho_y);
        else
            set(hMoho, 'XData', NaN, 'YData', NaN);
        end
    end
    
    if fData.hasTime
        secPerYr = 365.25 * 24 * 3600;
        timeYrs = fData.time / secPerYr;
        
        if timeYrs < 1e3
            set(hTitle, 'String', sprintf('%s | Time: %.2f yrs (File: %s)', plotTitleVar, timeYrs, fData.fileName));
        elseif timeYrs < 1e5
            timeKyrs = timeYrs / 1e3;
            set(hTitle, 'String', sprintf('%s | Time: %.4f kyrs (File: %s)', plotTitleVar, timeKyrs, fData.fileName));
        else
            timeMyrs = timeYrs / 1e6;
            set(hTitle, 'String', sprintf('%s | Time: %.4f Myrs (File: %s)', plotTitleVar, timeMyrs, fData.fileName));
        end
    else
        set(hTitle, 'String', sprintf('%s | File: %s', plotTitleVar, fData.fileName));
    end
    
    drawnow;
    if ~isfolder(outDir)
        mkdir(outDir);
    end
    imgName = fullfile(outDir, sprintf('frame_%04d.%s', k, opts.imgFormat));
    
    exported = false;
    for attempt = 1:5
        try
            exportgraphics(fig, imgName, 'Resolution', opts.dpi, 'BackgroundColor', opts.bgColor);
            exported = true;
            break;
        catch
            pause(0.3 * attempt);
            drawnow;
        end
    end
    if ~exported
        error('exportgraphics failed after 5 attempts on frame %d (%s).', k, imgName);
    end
end

% =========================================================================
% LOCAL HELPER 7: Check all output frames against calibrated dimensions
% =========================================================================
function mismatchedFrames = checkFrameConsistency(outDir, imgFormat, targetW, targetH)
    mismatchedFrames = [];
    imgFiles = dir(fullfile(outDir, sprintf('frame_*.%s', imgFormat)));
    nImgs = numel(imgFiles);
    if nImgs <= 1
        return;
    end
    
    dims = zeros(nImgs, 2);
    frameIdx = zeros(nImgs, 1);
    for i = 1:nImgs
        info = imfinfo(fullfile(imgFiles(i).folder, imgFiles(i).name));
        dims(i, :) = [info.Width, info.Height];
        tok = regexp(imgFiles(i).name, 'frame_(\d+)', 'tokens', 'once');
        if ~isempty(tok)
            frameIdx(i) = str2double(tok{1});
        else
            frameIdx(i) = i;
        end
    end
    
    badMask = (dims(:,1) ~= targetW) | (dims(:,2) ~= targetH);
    mismatchedFrames = sort(frameIdx(badMask))';
    
    if isempty(mismatchedFrames)
        fprintf('Frame check passed: all %d frames are %d x %d px.\n', nImgs, targetW, targetH);
    else
        fprintf('Frame check detected %d frame(s) differing from calibrated size (%d x %d px): %s\n', ...
                numel(mismatchedFrames), targetW, targetH, mat2str(mismatchedFrames));
    end
end