function varargout = SiStER_Plot_DikeStressTest(targetDir, plotMode, varargin)
% SiStER_Plot_DikeStressTest Plots magma dike stress fields and principal stress
% trajectories (sigma_1) from SiStER output, matching SiStER_Plot_ScatterFrames options.
%
% Plot Modes (plotMode):
%   1) 'dike_traj'  - sxxm (MPa) with overlaid sigma_1 dike propagation trajectories
%   2) 'sigma3'     - Least compressive principal stress (p - tauII, MPa) + sigma_1 trajectories
%   3) 'tauII'      - Second invariant of deviatoric stress (sqrt(sxxm^2 + sxym^2), MPa)
%   4) 'sxym_traj'  - sxym (MPa) with overlaid sigma_1 dike trajectories (shows dike deflection)
%   5) 'all'        - Batch plot all 4 dike stress modes
%
% Example Usage:
%   SiStER_Plot_DikeStressTest(quickPlot, 'dike_traj', 'zoomx', [30 70], 'zoomy', [0 15], 'plotTopo', true)
%   SiStER_Plot_DikeStressTest(quickPlot, 'sigma3', 'zoomx', [30 70], 'zoomy', [0 15], 'quiverStep', 35, 'cLimit', [0 250])

stillBad = [];

try set(0, 'DefaultFigureCreateFcn', 'remove'); catch, end
warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');

    % 1. Enforce required directory input
    if nargin < 1 || isempty(targetDir)
        error('A target directory must be provided. Example: SiStER_Plot_DikeStressTest(''OTF12'')');
    end
    if ~isfolder(targetDir)
        error('Directory "%s" does not exist.', targetDir);
    end

    % 2. Handle plotMode input or Interactive prompt
    knownOpts = {'filterAir','xVar','yVar','markerSize','figWidth','figHeight','cLimit', ...
                 'cLimitStartFrame','imgFormat','showFigure','useParallel','closePool', ...
                 'maxWorkers','colormap','bgColor','logZ','zoomx','zoomy','grid', ...
                 'plotTopo','topoColor','topoWidth','dpi','deduplicate','frames', ...
                 'verifyFrames','numTestFrames','fontName','fontSize','titleFontSize', ...
                 'showTraj','quiverStep','quiverScale','quiverColor','quiverWidth','inMPa'};

    if nargin >= 2 && ischar(plotMode) && any(strcmpi(plotMode, knownOpts))
        varargin = [{plotMode}, varargin];
        plotMode = [];
    end

    if nargin >= 2 && isnumeric(plotMode)
        plotMode = num2str(plotMode);
    end

    if nargin < 2 || isempty(plotMode)
        fprintf('\n--- Available Dike Stress & Trajectory Modes ---\n');
        fprintf('  1) dike_traj  - sxxm (horizontal deviatoric stress) + sigma_1 dike paths\n');
        fprintf('  2) sigma3     - Least compressive principal stress (clamping stress) + sigma_1 paths\n');
        fprintf('  3) tauII      - Deviatoric stress invariant sqrt(sxxm^2 + sxym^2)\n');
        fprintf('  4) sxym_traj  - sxym (shear stress) + sigma_1 dike deflection paths\n');
        fprintf('  5) all        - Plot all 4 dike stress modes\n');
        plotMode = input('\nEnter a number (1-5), mode name, or "all": ', 's');
    end

    switch lower(strtrim(plotMode))
        case {'1', 'dike_traj'}, plotMode = 'dike_traj';
        case {'2', 'sigma3'},    plotMode = 'sigma3';
        case {'3', 'tauii'},     plotMode = 'tauII';
        case {'4', 'sxym_traj'}, plotMode = 'sxym_traj';
        case {'5', 'all'},       plotMode = 'all';
        otherwise
            error('Invalid plotMode: "%s". Choose dike_traj, sigma3, tauII, sxym_traj, or all.', plotMode);
    end

    % === BATCH PROCESSING FOR "ALL" ===
    if strcmp(plotMode, 'all')
        pBatch = inputParser;
        pBatch.KeepUnmatched = true;
        addParameter(pBatch, 'useParallel', true, @islogical);
        addParameter(pBatch, 'closePool', true, @islogical);
        parse(pBatch, varargin{:});

        if pBatch.Results.useParallel && pBatch.Results.closePool
            batchPoolCleanup = onCleanup(@() delete(gcp('nocreate')));
        end

        allModes = {'dike_traj', 'sigma3', 'tauII', 'sxym_traj'};
        allStillBad = [];
        for m = 1:numel(allModes)
            fprintf('\n>>> Plotting dike mode %d/%d: %s <<<\n', m, numel(allModes), allModes{m});
            modeBad = SiStER_Plot_DikeStressTest(targetDir, allModes{m}, varargin{:}, 'closePool', false);
            allStillBad = unique([allStillBad, modeBad]);
        end
        stillBad = allStillBad;
        assignin('base', 'stillBad', stillBad);
        if nargout > 0
            varargout{1} = stillBad;
        end
        return;
    end

    % 3. Parse optional arguments
    p = inputParser;
    addParameter(p, 'xVar', 'xm', @ischar);
    addParameter(p, 'yVar', 'ym', @ischar);
    addParameter(p, 'logZ', false, @islogical);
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
    addParameter(p, 'colormap', '', @(x) ischar(x) || isnumeric(x));
    addParameter(p, 'bgColor', 'w');
    addParameter(p, 'zoomx', [], @(x) isempty(x) || (isnumeric(x) && numel(x) == 2 && x(1) < x(2)));
    addParameter(p, 'zoomy', [], @(x) isempty(x) || (isnumeric(x) && numel(x) == 2 && x(1) < x(2)));
    addParameter(p, 'grid', false, @islogical);
    addParameter(p, 'plotTopo', true, @islogical);
    addParameter(p, 'topoColor', []);
    addParameter(p, 'topoWidth', 1.5, @isnumeric);
    addParameter(p, 'frames', [], @(x) isempty(x) || (isnumeric(x) && all(x >= 1) && all(mod(x,1) == 0)));
    addParameter(p, 'verifyFrames', true, @islogical);
    addParameter(p, 'numTestFrames', 8, @(x) isnumeric(x) && isscalar(x) && x >= 1);
    addParameter(p, 'fontName', '', @ischar);
    addParameter(p, 'fontSize', 12, @isnumeric);
    addParameter(p, 'titleFontSize', 14, @isnumeric);
    % Dike-specific parameters
    addParameter(p, 'inMPa', true, @islogical);
    addParameter(p, 'showTraj', [], @(x) islogical(x) || isempty(x));
    addParameter(p, 'quiverStep', 45, @(x) isnumeric(x) && isscalar(x) && x >= 1);
    addParameter(p, 'quiverScale', 0.45, @isnumeric);
    addParameter(p, 'quiverColor', 'k');
    addParameter(p, 'quiverWidth', 0.8, @isnumeric);

    parse(p, varargin{:});
    opts = p.Results;

    if isempty(opts.fontName)
        opts.fontName = resolveCrossPlatformFont();
    end
    if isempty(opts.showTraj)
        opts.showTraj = any(strcmp(plotMode, {'dike_traj', 'sigma3', 'sxym_traj'}));
    end
    if isempty(opts.colormap)
        if any(strcmp(plotMode, {'dike_traj', 'sxym_traj'}))
            opts.colormap = divergingRedBlue(256);
        else
            opts.colormap = 'parula';
        end
    end

    unitStr = ternary(opts.inMPa, 'MPa', 'Pa');
    switch plotMode
        case 'dike_traj', baseLabel = sprintf('s_{xx} (%s) & \\sigma_1 Dike Paths', unitStr);
        case 'sigma3',    baseLabel = sprintf('\\sigma_3 Clamping Stress (%s) & \\sigma_1 Paths', unitStr);
        case 'tauII',     baseLabel = sprintf('\\tau_{II} Deviatoric Stress (%s)', unitStr);
        case 'sxym_traj', baseLabel = sprintf('s_{xy} Shear Stress (%s) & \\sigma_1 Paths', unitStr);
    end
    plotTitleVar = ternary(opts.logZ, ['log_{10}(' baseLabel ')'], baseLabel);

    % 4. Locate and sort .mat files
    matFiles = dir(fullfile(targetDir, '*.mat'));
    if isempty(matFiles)
        error('No .mat files found in directory: %s', targetDir);
    end
    fileNums = arrayfun(@(f) str2double(erase(f.name, '.mat')), matFiles);
    [~, sortIdx] = sort(fileNums);
    matFiles = matFiles(sortIdx);
    numFiles = numel(matFiles);

    if isempty(opts.frames)
        targetFrames = 1:numFiles;
    else
        targetFrames = unique(opts.frames(:))';
        if any(targetFrames > numFiles)
            error('Requested frame %d exceeds total available .mat files (%d).', max(targetFrames), numFiles);
        end
    end
    numTarget = numel(targetFrames);

    % 5. Output folder setup
    folderName = sprintf('%s_plots', plotMode);
    if ~isempty(opts.zoomx) || ~isempty(opts.zoomy)
        folderName = [folderName '_zoom'];
        if ~isempty(opts.zoomx), folderName = sprintf('%s_x%gto%g', folderName, opts.zoomx(1), opts.zoomx(2)); end
        if ~isempty(opts.zoomy), folderName = sprintf('%s_y%gto%g', folderName, opts.zoomy(1), opts.zoomy(2)); end
    end
    outDir = fullfile(targetDir, folderName);
    if ~isfolder(outDir), mkdir(outDir); end
    fprintf('Saving %s plots (.%s, %d DPI) to: %s\n', plotMode, opts.imgFormat, opts.dpi, outDir);

    % Variables needed from .mat files
    varsToLoad = {opts.xVar, opts.yVar, 'sxxm', 'sxym', 'time', 'im'};
    if strcmp(plotMode, 'sigma3')
        varsToLoad = [varsToLoad, {'p', 'X', 'Y'}];
    end
    if opts.plotTopo
        varsToLoad = [varsToLoad, {'topo_x', 'topo_y'}];
    end
    varsToLoad = unique(varsToLoad);

    nTest = min(opts.numTestFrames, numFiles);
    testFrames = 1:nTest;
    hasZoomX = ~isempty(opts.zoomx);
    hasZoomY = ~isempty(opts.zoomy);

    if ~isempty(opts.cLimit)
        filesToLoadIdx = unique([testFrames, targetFrames]);
    elseif opts.cLimitStartFrame > 1 && opts.cLimitStartFrame <= numFiles
        filesToLoadIdx = unique([testFrames, targetFrames, opts.cLimitStartFrame:numFiles]);
    else
        filesToLoadIdx = 1:numFiles;
    end
    numToLoad = numel(filesToLoadIdx);

    % Parallel pool setup
    runParallel = opts.useParallel && (numToLoad > 1 || numTarget > 1);
    if runParallel
        pool = gcp('nocreate');
        if isempty(pool)
            c = parcluster('Processes');
            try delete(findJob(c)); catch, end
            targetWorkers = min([max(numToLoad, numTarget), opts.maxWorkers, c.NumWorkers]);
            if targetWorkers > 1, parpool(c, targetWorkers); end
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

    % 6. Single-pass load & stress calculation
    frames(numFiles) = struct('X', [], 'Y', [], 'Z', [], 'U1', [], 'V1', [], ...
                              'time', NaN, 'hasTime', false, 'topo_x', [], 'topo_y', [], ...
                              'fileName', '', 'valid', false);
    xMinArr = inf(numToLoad, 1); xMaxArr = -inf(numToLoad, 1);
    yMinArr = inf(numToLoad, 1); yMaxArr = -inf(numToLoad, 1);
    zMinArr = inf(numToLoad, 1); zMaxArr = -inf(numToLoad, 1);

    xCrop = ternary(hasZoomX, [opts.zoomx(1) - 0.02*diff(opts.zoomx), opts.zoomx(2) + 0.02*diff(opts.zoomx)], [-inf, inf]);
    yCrop = ternary(hasZoomY, [opts.zoomy(1) - 0.02*diff(opts.zoomy), opts.zoomy(2) + 0.02*diff(opts.zoomy)], [-inf, inf]);

    loadedFrames(numToLoad) = frames(1);
    if runParallel
        parfor i = 1:numToLoad
            idx = filesToLoadIdx(i);
            [loadedFrames(i), xMinArr(i), xMaxArr(i), yMinArr(i), yMaxArr(i), zMinArr(i), zMaxArr(i)] = ...
                loadDikeFrame(targetDir, matFiles(idx).name, varsToLoad, opts, plotMode, hasZoomX, hasZoomY, xCrop, yCrop);
        end
    else
        for i = 1:numToLoad
            idx = filesToLoadIdx(i);
            [loadedFrames(i), xMinArr(i), xMaxArr(i), yMinArr(i), yMaxArr(i), zMinArr(i), zMaxArr(i)] = ...
                loadDikeFrame(targetDir, matFiles(idx).name, varsToLoad, opts, plotMode, hasZoomX, hasZoomY, xCrop, yCrop);
        end
    end
    for i = 1:numToLoad
        frames(filesToLoadIdx(i)) = loadedFrames(i);
    end

    xLims = ternary(hasZoomX, opts.zoomx, [min(xMinArr), max(xMaxArr)]);
    yLims = ternary(hasZoomY, opts.zoomy, [min(yMinArr), max(yMaxArr)]);

    cLimMask = filesToLoadIdx(:) >= opts.cLimitStartFrame;
    if any(cLimMask) && any(isfinite(zMinArr(cLimMask)))
        zMin = min(zMinArr(cLimMask)); zMax = max(zMaxArr(cLimMask));
    else
        zMin = min(zMinArr); zMax = max(zMaxArr);
    end

    if ~isempty(opts.cLimit)
        cLims = opts.cLimit;
    elseif any(strcmp(plotMode, {'dike_traj', 'sxym_traj'})) && ~opts.logZ
        maxAbs = max(abs([zMin, zMax]));
        cLims = [-maxAbs, maxAbs];
    else
        cLims = [zMin, zMax];
    end
    if cLims(1) >= cLims(2), cLims = [cLims(1)-0.1, cLims(1)+0.1]; end

    % 7. Sub-pixel marker deduplication
    framesToDedup = unique([testFrames, targetFrames]);
    if opts.deduplicate
        nPixX = max(200, round(opts.figWidth));
        nPixY = max(200, round(opts.figHeight));
        dxPix = (xLims(2) - xLims(1)) / nPixX;
        dyPix = (yLims(2) - yLims(1)) / nPixY;

        for k = framesToDedup
            if ~frames(k).valid || isempty(frames(k).X), continue; end
            ix = floor((frames(k).X - xLims(1)) / dxPix);
            iy = floor((frames(k).Y - yLims(1)) / dyPix);
            pixKey = int64(ix) * int64(nPixY + 10) + int64(iy);
            [~, keepIdx] = unique(pixKey, 'last');
            keepIdx = sort(keepIdx);

            frames(k).X  = frames(k).X(keepIdx);
            frames(k).Y  = frames(k).Y(keepIdx);
            frames(k).Z  = frames(k).Z(keepIdx);
            frames(k).U1 = frames(k).U1(keepIdx);
            frames(k).V1 = frames(k).V1(keepIdx);
        end
    end

    % 8. Calibrate dimensions on test frames
    [targetW, targetH] = calibrateTestFrames(frames, testFrames, opts, plotTitleVar, xLims, yLims, cLims);

    % 9. Render frames
    if runParallel && numTarget > 1
        parfor i = 1:numTarget
            k = targetFrames(i);
            if ~frames(k).valid, continue; end
            fig = createLockedFigure('off', opts);
            [hScat, hQuiv, hTopo, hTitle] = initDikeGraphics(fig, frames(k), opts, plotTitleVar, xLims, yLims, cLims);
            updateAndExportDikeFrame(fig, hScat, hQuiv, hTopo, hTitle, frames(k), opts, plotTitleVar, outDir, k);
            close(fig);
        end
    else
        renderSequential(frames, targetFrames, opts, plotTitleVar, xLims, yLims, cLims, outDir, opts.showFigure);
    end

    % 10. Verify frame dimensions & auto-repair if needed
    if opts.verifyFrames
        mismatched = checkConsistency(outDir, opts.imgFormat, targetW, targetH);
        if ~isempty(mismatched)
            renderSequential(frames, mismatched, opts, plotTitleVar, xLims, yLims, cLims, outDir, false);
            stillBad = checkConsistency(outDir, opts.imgFormat, targetW, targetH);
        end
    end
    assignin('base', 'stillBad', stillBad);
    if nargout > 0
        varargout{1} = stillBad;
    end
    fprintf('Finished saving %d frame(s) to %s\n', numTarget, outDir);
end

% =========================================================================
% HELPER: Load frame and compute dike stress invariants & sigma_1 vectors
% =========================================================================
function [fData, xMin, xMax, yMin, yMax, zMin, zMax] = loadDikeFrame(targetDir, fileName, varsToLoad, opts, plotMode, hasZoomX, hasZoomY, xCrop, yCrop)
    fData = struct('X', [], 'Y', [], 'Z', [], 'U1', [], 'V1', [], ...
                   'time', NaN, 'hasTime', false, 'topo_x', [], 'topo_y', [], ...
                   'fileName', fileName, 'valid', false);
    xMin = inf; xMax = -inf; yMin = inf; yMax = -inf; zMin = inf; zMax = -inf;

    try
        data = load(fullfile(targetDir, fileName), varsToLoad{:});
    catch
        return;
    end
    if ~isfield(data, opts.xVar) || ~isfield(data, opts.yVar) || ~isfield(data, 'sxxm') || ~isfield(data, 'sxym')
        return;
    end

    X = data.(opts.xVar)(:);
    Y = data.(opts.yVar)(:);
    sxxm = data.sxxm(:);
    sxym = data.sxym(:);

    % Compute sigma_1 (most compressive principal stress) orientation
    theta_sigma1 = 0.5 * atan2(-2 * sxym, -2 * sxxm);
    U1 = cos(theta_sigma1);
    V1 = sin(theta_sigma1);

    % Compute target stress scalar Z
    scaleFactor = ternary(opts.inMPa, 1e-6, 1);
    switch plotMode
        case 'dike_traj'
            Z = sxxm * scaleFactor;
        case 'sxym_traj'
            Z = sxym * scaleFactor;
        case 'tauII'
            Z = sqrt(sxxm.^2 + sxym.^2) * scaleFactor;
        case 'sigma3'
            % Handle both SiStER's padded p (Ny x Nx, same as X,Y) and unpadded p ((Ny-1) x (Nx-1))
            [pRows, pCols] = size(data.p);
            [xRows, xCols] = size(data.X);
            if pRows == xRows && pCols == xCols
                % SiStER stores p on the Ny x Nx normal-node array (interior 2:end, 2:end are cell centers)
                xGrid = data.X(1, :);
                yGrid = data.Y(:, 1);
                xc = 0.5 * (xGrid(1:end-1) + xGrid(2:end));
                yc = 0.5 * (yGrid(1:end-1) + yGrid(2:end));
                pm = interp2(xc, yc, data.p(2:end, 2:end), X, Y, 'linear', NaN);
            else
                xGrid = data.X(1, :);
                yGrid = data.Y(:, 1);
                xc = 0.5 * (xGrid(1:end-1) + xGrid(2:end));
                yc = 0.5 * (yGrid(1:end-1) + yGrid(2:end));
                pm = interp2(xc, yc, data.p, X, Y, 'linear', NaN);
            end
            tauII = sqrt(sxxm.^2 + sxym.^2);
            Z = (pm - tauII) * scaleFactor;
    end

    if strcmp(opts.xVar, 'xm'), X = X / 1e3; end
    if strcmp(opts.yVar, 'ym'), Y = Y / 1e3; end

    mask = isfinite(Z);
    if opts.filterAir && isfield(data, 'im')
        mask = mask & (data.im(:) > 1);
    end
    if hasZoomX, mask = mask & (X >= xCrop(1)) & (X <= xCrop(2)); end
    if hasZoomY, mask = mask & (Y >= yCrop(1)) & (Y <= yCrop(2)); end

    X = X(mask); Y = Y(mask); Z = Z(mask); U1 = U1(mask); V1 = V1(mask);
    if opts.logZ, Z = log10(abs(Z)); end

    if ~isempty(X)
        limMask = true(size(X));
        if hasZoomX, limMask = limMask & (X >= opts.zoomx(1)) & (X <= opts.zoomx(2)); end
        if hasZoomY, limMask = limMask & (Y >= opts.zoomy(1)) & (Y <= opts.zoomy(2)); end
        if any(limMask)
            xMin = min(X(limMask)); xMax = max(X(limMask));
            yMin = min(Y(limMask)); yMax = max(Y(limMask));
            zMin = min(Z(limMask)); zMax = max(Z(limMask));
        end
    end

    fData.X = X; fData.Y = Y; fData.Z = Z; fData.U1 = U1; fData.V1 = V1;
    if isfield(data, 'time'), fData.time = data.time; fData.hasTime = true; end
    if opts.plotTopo && isfield(data, 'topo_x') && isfield(data, 'topo_y')
        fData.topo_x = data.topo_x / 1e3;
        fData.topo_y = data.topo_y / 1e3;
    end
    fData.valid = true;
end

% =========================================================================
% HELPER: Graphics initialization & frame export
% =========================================================================
function [hScat, hQuiv, hTopo, hTitle] = initDikeGraphics(fig, fData, opts, plotTitleVar, xLims, yLims, cLims)
    txtColor = ternary(isequal(opts.bgColor, 'k') || isequal(opts.bgColor, [0 0 0]), 'w', 'k');
    clf(fig);
    ax = axes(fig);
    hScat = scatter(ax, fData.X, fData.Y, opts.markerSize, fData.Z, 'filled');
    hold(ax, 'on');

    hQuiv = [];
    if opts.showTraj
        idx = 1:opts.quiverStep:numel(fData.X);
        hQuiv = quiver(ax, fData.X(idx), fData.Y(idx), fData.U1(idx), fData.V1(idx), ...
                       opts.quiverScale, 'Color', opts.quiverColor, 'LineWidth', opts.quiverWidth, ...
                       'ShowArrowHead', 'off');
    end

    hTopo = [];
    if opts.plotTopo
        tColor = ternary(isempty(opts.topoColor), txtColor, opts.topoColor);
        hTopo = plot(ax, NaN, NaN, '-', 'Color', tColor, 'LineWidth', opts.topoWidth);
    end
    hold(ax, 'off');

    hTitle = title(ax, '', 'FontName', opts.fontName, 'FontSize', opts.titleFontSize, 'Color', txtColor);
    xlabel(ax, [strrep(opts.xVar, '_', '\_') ' (km)'], 'FontName', opts.fontName, 'FontSize', opts.fontSize, 'Color', txtColor);
    ylabel(ax, [strrep(opts.yVar, '_', '\_') ' (km)'], 'FontName', opts.fontName, 'FontSize', opts.fontSize, 'Color', txtColor);

    axis(ax, 'equal'); xlim(ax, xLims); ylim(ax, yLims); box(ax, 'on');
    set(ax, 'YDir', 'reverse', 'FontName', opts.fontName, 'FontSize', opts.fontSize, ...
        'Color', opts.bgColor, 'XColor', txtColor, 'YColor', txtColor, 'Clipping', 'on');
    if opts.grid, grid(ax, 'on'); set(ax, 'Layer', 'top'); else, grid(ax, 'off'); end

    colormap(ax, opts.colormap);
    cb = colorbar(ax, 'Color', txtColor);
    clim(ax, cLims);
    set(cb, 'FontName', opts.fontName, 'FontSize', opts.fontSize);
    ylabel(cb, plotTitleVar, 'FontName', opts.fontName, 'FontSize', opts.fontSize, 'Color', txtColor);
end

function updateAndExportDikeFrame(fig, hScat, hQuiv, hTopo, hTitle, fData, opts, plotTitleVar, outDir, k)
    set(hScat, 'XData', fData.X, 'YData', fData.Y, 'CData', fData.Z);
    if ~isempty(hQuiv)
        idx = 1:opts.quiverStep:numel(fData.X);
        set(hQuiv, 'XData', fData.X(idx), 'YData', fData.Y(idx), 'UData', fData.U1(idx), 'VData', fData.V1(idx));
    end
    if ~isempty(hTopo) && ~isempty(fData.topo_x)
        set(hTopo, 'XData', fData.topo_x, 'YData', fData.topo_y);
    end

    if fData.hasTime
        timeYrs = fData.time / (365.25 * 24 * 3600);
        if timeYrs < 1e3, tStr = sprintf('%.2f yrs', timeYrs);
        elseif timeYrs < 1e5, tStr = sprintf('%.4f kyrs', timeYrs/1e3);
        else, tStr = sprintf('%.4f Myrs', timeYrs/1e6); end
        set(hTitle, 'String', sprintf('%s | Time: %s (File: %s)', plotTitleVar, tStr, fData.fileName));
    else
        set(hTitle, 'String', sprintf('%s | File: %s', plotTitleVar, fData.fileName));
    end

    drawnow;
    imgName = fullfile(outDir, sprintf('frame_%04d.%s', k, opts.imgFormat));
    exportgraphics(fig, imgName, 'Resolution', opts.dpi, 'BackgroundColor', opts.bgColor);
end

% =========================================================================
% UTILITY HELPERS
% =========================================================================
function [targetW, targetH] = calibrateTestFrames(frames, testFrames, opts, plotTitleVar, xLims, yLims, cLims)
    tmpDir = tempname; mkdir(tmpDir);
    cleanupTmp = onCleanup(@() rmdir(tmpDir, 's'));
    validTest = testFrames([frames(testFrames).valid]);
    renderSequential(frames, validTest, opts, plotTitleVar, xLims, yLims, cLims, tmpDir, false);
    dims = zeros(numel(validTest), 2);
    for i = 1:numel(validTest)
        info = imfinfo(fullfile(tmpDir, sprintf('frame_%04d.%s', validTest(i), opts.imgFormat)));
        dims(i, :) = [info.Width, info.Height];
    end
    targetW = mode(dims(:,1)); targetH = mode(dims(:,2));
end

function renderSequential(frames, frameList, opts, plotTitleVar, xLims, yLims, cLims, outDir, keepOpen)
    fig = createLockedFigure(ternary(keepOpen, 'on', 'off'), opts);
    validTargets = frameList([frames(frameList).valid]);
    if ~isempty(validTargets)
        [hScat, hQuiv, hTopo, hTitle] = initDikeGraphics(fig, frames(validTargets(1)), opts, plotTitleVar, xLims, yLims, cLims);
        for k = validTargets
            updateAndExportDikeFrame(fig, hScat, hQuiv, hTopo, hTitle, frames(k), opts, plotTitleVar, outDir, k);
        end
    end
    if ~keepOpen, close(fig); end
end

function fig = createLockedFigure(vis, opts)
    try set(0, 'DefaultFigureCreateFcn', 'remove'); catch, end
    warning('off', 'MATLAB:ui:figure:ScrollableAccessibilityTextSize');
    [~, fig] = evalc(sprintf('figure(''Visible'', ''%s'', ''Units'', ''pixels'', ''Position'', [100, 100, %g, %g], ''PaperPositionMode'', ''auto'')', ...
        vis, opts.figWidth, opts.figHeight));
    fig.Color = opts.bgColor;
end

function mismatched = checkConsistency(outDir, imgFormat, targetW, targetH)
    imgFiles = dir(fullfile(outDir, sprintf('frame_*.%s', imgFormat)));
    mismatched = [];
    for i = 1:numel(imgFiles)
        info = imfinfo(fullfile(imgFiles(i).folder, imgFiles(i).name));
        if info.Width ~= targetW || info.Height ~= targetH
            tok = regexp(imgFiles(i).name, 'frame_(\d+)', 'tokens', 'once');
            mismatched(end+1) = str2double(tok{1}); %#ok<AGROW>
        end
    end
end

function cmap = divergingRedBlue(n)
    half = floor(n/2);
    r = [linspace(0.1, 1, half), ones(1, n - half)]';
    g = [linspace(0.2, 1, half), linspace(1, 0.15, n - half)]';
    b = [ones(1, half), linspace(1, 0.1, n - half)]';
    cmap = [r, g, b];
end

function fName = resolveCrossPlatformFont()
    preferred = {'DejaVu Sans', 'Liberation Sans', 'Arial', 'Helvetica'};
    try
        installed = listfonts;
        for i = 1:numel(preferred)
            if any(strcmpi(installed, preferred{i})), fName = preferred{i}; return; end
        end
    catch
    end
    fName = 'SansSerif';
end

function out = ternary(cond, a, b)
    if cond, out = a; else, out = b; end
end