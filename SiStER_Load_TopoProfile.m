function [x_data, y_data] = SiStER_Load_TopoProfile(profileFile, xsize)
% SiStER_Load_TopoProfile
% Reads a 2-column [distance (m), elevation (m, negative down)] bathymetry file,
% converts elevation to positive-downward SiStER depth, centers it in [0, xsize],
% and pads/crops edges cleanly to [0, xsize].

if ~isfile(profileFile)
    error('SiStER:ProfileNotFound', 'Bathymetry profile file not found: %s', profileFile);
end

rawProf = load(profileFile);
x_raw = rawProf(:, 1);
y_raw = -rawProf(:, 2);   % Convert negative elevation to positive depth (m)

% Remove duplicate x-coordinates while preserving order
[x_raw, uniqIdx] = unique(x_raw, 'stable');
y_raw = y_raw(uniqIdx);

% Center profile horizontally inside [0, xsize]
profWidth  = x_raw(end) - x_raw(1);
x_centered = (x_raw - x_raw(1)) + 0.5 * (xsize - profWidth);

% Pad flat shelves to [0, xsize] if narrower, or crop cleanly if wider
if profWidth < xsize
    x_data = [0; x_centered; xsize];
    y_data = [y_raw(1); y_raw; y_raw(end)];
else
    inDom  = (x_centered >= 0) & (x_centered <= xsize);
    x_data = x_centered(inDom);
    y_data = y_raw(inDom);
    if x_data(1) > 0
        x_data = [0; x_data];
        y_data = [y_data(1); y_data];
    end
    if x_data(end) < xsize
        x_data = [x_data; xsize];
        y_data = [y_data; y_data(end)];
    end
end

x_data = x_data(:)';
y_data = y_data(:)';
end