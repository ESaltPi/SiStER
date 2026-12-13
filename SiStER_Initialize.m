% SiStER Initialize

PARAMS.Nphase = Nphase; % for convenience

% Load external bathymetry profile if specified (overrides PARAMS.x_data / PARAMS.y_data)
if isfield(PARAMS, 'profile_data') && ~isempty(PARAMS.profile_data)
    [PARAMS.x_data, PARAMS.y_data] = SiStER_Load_TopoProfile(PARAMS.profile_data, xsize);
    topo_source = PARAMS.profile_data;
else
    topo_source = 'inline x_data/y_data';
end

% Keep custom_topo_x / custom_topo_y in sync whether PARAMS.x_data came from file or input script
if isfield(PARAMS, 'x_data') && isfield(PARAMS, 'y_data') && ~isempty(PARAMS.x_data)
    if isfield(PARAMS, 'Ntopo_markers') && ~isempty(PARAMS.Ntopo_markers)
        PARAMS.custom_topo_x = linspace(0, xsize, PARAMS.Ntopo_markers);
        PARAMS.custom_topo_y = interp1(PARAMS.x_data, PARAMS.y_data, PARAMS.custom_topo_x, 'linear', 'extrap');
    end
    fprintf('Loaded bathymetry profile: %s (depth range: %.1f to %.1f m)\n', ...
            topo_source, min(PARAMS.y_data), max(PARAMS.y_data));
end

% construct staggered grids
[X,Y,x,y,xc,yc,dx,dy,Nx,Ny] = SiStER_initialize_grid(xsize,ysize,GRID);

% initialize marker arrays and positions
[xm, ym] = SiStER_initialize_marker_positions(xsize,ysize,dx,dy,Mquad);

% locate markers with respect to grid
[qd,icn,jcn] = SiStER_locate_markers_in_grid(xm,ym,x,y,dx,dy);

% assign marker phases
[im] = SiStER_initialize_marker_phases(Nphase,GEOM,xm,ym);

% initialize marker plastic strain (to zero) and strain rate (to one)
ep=zeros(size(xm));
epNH=ep;
epsIIm=ones(size(xm));

% initialize marker stresses
sxxm=zeros(size(xm));
sxym=sxxm;

% initialize marker index (a unique number to identify and track each marker)
idm=1:length(xm);

% initialize temperature structure on nodes
if isfield(PARAMS, 'custom_T_func') && ~isempty(PARAMS.custom_T_func)
    T = PARAMS.custom_T_func(X, Y);
else
    T = PARAMS.a0 + PARAMS.a1*Y + PARAMS.a2*Y.^2 + PARAMS.a3*Y.^3;
    T = T + PARAMS.amp*sin(2*pi*X/PARAMS.lam);
end
if PARAMS.ynTreset==1 % reset T=T0 in top layer
    T(T<PARAMS.T0)=PARAMS.T0;
end

% pass initial nodal T to markers
[Tm]=SiStER_interp_shear_nodes_to_markers(T,x,y,xm,ym,icn,jcn);
Tm0=Tm;

% initialize nodal strain rate and other useful arrays
EXX=zeros(size(X));
EXY=zeros(size(X));
vx=zeros(size(X));
vy=zeros(size(X));
v=vx;
p=1e12*ones(size(EXX)); % initialize to be high so plasticity doesnt activate at t=1, pit=1;
etan_new=zeros(Ny,Nx);

%-------------------------------------------------------------------------
% initialize dt_m small to keep things elastic & no plasticity at t=1, G.Ito
%-------------------------------------------------------------------------
if (exist('dt_m','var')==0); dt_m=1e2; end

% initialize marker chain to track base of layer 1 (sticky layer)
Ntopo = PARAMS.Ntopo_markers;
topo_x = linspace(0, xsize, Ntopo);
if isfield(PARAMS, 'custom_topo_y') && ~isempty(PARAMS.custom_topo_y)
    topo_y = PARAMS.custom_topo_y;
else
    topo_y = GEOM(1).bot * ones(size(topo_x));
end
topo_marker_spacing = mean(diff(topo_x));

% CUSTOM MARKER PHASE OVERRIDE (Flexible Bathymetry + Flexible Scalar or 1D Moho Depth)
if isfield(PARAMS, 'x_data') && isfield(PARAMS, 'y_data') && ~isempty(PARAMS.x_data)
    y_seafloor_at_xm = interp1(PARAMS.x_data, PARAMS.y_data, xm, 'linear', 'extrap');
    
    if isfield(PARAMS, 'moho_depth') && ~isempty(PARAMS.moho_depth)
        if isscalar(PARAMS.moho_depth)
            moho_y = PARAMS.moho_depth;
        else
            moho_x_vec = PARAMS.x_data;
            if isfield(PARAMS, 'moho_x') && ~isempty(PARAMS.moho_x)
                moho_x_vec = PARAMS.moho_x;
            end
            moho_y = interp1(moho_x_vec, PARAMS.moho_depth, xm, 'linear', 'extrap');
        end
    else
        moho_y = GEOM(2).bot;
    end
    
    im(ym <= y_seafloor_at_xm) = 1;
    im(ym > y_seafloor_at_xm & ym <= moho_y) = 2;
    im(ym > moho_y) = 3;
end