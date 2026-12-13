% SiStER_Input_File_MOR2.m
% Mid-Ocean Ridge Cross-Section: Zero Crustal Thickness at Ridge Axis,
% Half-Space Cooling Bathymetry + Axial Ridge Topography, Crustal Thickening,
% and Half-Space Cooling Thermal Structure

quickPlot = 'MOR2';

% DURATION OF SIMULATION AND FREQUENCY OF OUTPUT %%%%%%%%%%%%%%%%%%%%%%%%%%
Nt = 10;              % number of time iterations
dt_out = 1;          % save output every iteration

% DOMAIN SIZE AND GRIDDING %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
xsize = 100e3;       % 100 km wide domain (ridge centered at 50 km)
ysize = 50e3;        % 50 km deep domain

% Horizontal Gridding: Refined around the ridge axis (38 to 62 km)
GRID.dx(1) = 2000;   GRID.x(1) = 38e3;
GRID.dx(2) = 250;    GRID.x(2) = 45e3;
GRID.dx(3) = 100;    GRID.x(3) = 55e3;
GRID.dx(4) = 250;    GRID.x(4) = 62e3;
GRID.dx(5) = 2000;

% Vertical Gridding: High resolution across ridge crest, crust & Moho (1.5 to 14 km)
GRID.dy(1) = 500;    GRID.y(1) = 2e3;
GRID.dy(2) = 250;    GRID.y(2) = 18e3;   % 250 m resolution across seafloor, crust & Moho
GRID.dy(3) = 2000;

% LAGRANGIAN MARKERS %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
Mquad = 8;           % markers in smallest quadrant
Mquad_crit = 4;      % minimum markers allowed for reseeding

% MID-OCEAN RIDGE GEOMETRY (HALF-SPACE COOLING + AXIAL TOPOGRAPHY) %%%%%%%%
x_ridge     = 50e3;      % Ridge axis x-position (m)
v_half      = 20e-3;     % Half-spreading rate (m/yr) -> 20 mm/yr = 20 km/Myr
y_ridge     = 2500;      % Baseline seafloor depth at the ridge axis (m)
h_crust_max = 6500;      % Maximum off-axis oceanic crustal thickness (m)

% Build high-resolution x-profile across domain
x_prof  = linspace(0, xsize, 2001);
age_Myr = abs(x_prof - x_ridge) / (v_half * 1e6);   % Plate age in Myr (0 at ridge, 2.5 Myr at +/-50 km)

% 1. Half-space cooling bathymetry (water-crust boundary):
% Deepens as sqrt(age) away from the axial high (~2.5 km at axis -> ~3.84 km at +/-50 km)
c_sub = 850;                                        % Subsidence coefficient (m / Myr^0.5)

% Optional axial median valley (set valley_depth = 0 for a pure fast-spreading axial high,
% or e.g. 600 for a slow-spreading rift valley inside the axial high)
valley_depth = 500;                                 % Axial rift valley depth (m); 0 = smooth ridge crest
valley_halfw = 3500;                                % Axial rift valley half-width (m)
axial_valley = valley_depth * exp(-((x_prof - x_ridge) / valley_halfw).^2);

y_seafloor = y_ridge + c_sub * sqrt(age_Myr) + axial_valley;

% 2. Crustal thickness: 0 m at ridge axis, thickens as sqrt(age) up to h_crust_max
c_crust = 5300;                                     % Crustal growth coeff (m / Myr^0.5)
h_crust = min(h_crust_max, c_crust * sqrt(age_Myr));
y_moho  = y_seafloor + h_crust;                     % Moho coincides with seafloor at x = x_ridge

% Pass profiles to SiStER_Initialize
PARAMS.profile_data = '';
PARAMS.x_data       = x_prof;
PARAMS.y_data       = y_seafloor;
PARAMS.moho_x       = x_prof;
PARAMS.moho_depth   = y_moho;                       % Vector Moho depth (m); 0 crustal thickness at axis

% GEOMETRY %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
Nphase = 3;          % 1: Sticky Water, 2: Oceanic Crust, 3: Mantle

% Baseline horizontal layers (overridden by x_data/y_data/moho_depth in SiStER_Initialize)
GEOM(1).type = 1; GEOM(1).top = 0;                     GEOM(1).bot = y_ridge;
GEOM(2).type = 1; GEOM(2).top = y_ridge;               GEOM(2).bot = y_ridge + h_crust_max;
GEOM(3).type = 1; GEOM(3).top = y_ridge + h_crust_max; GEOM(3).bot = ysize;

% MATERIAL PROPERTIES %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% --- Phase 1: Sticky Water ---
MAT(1).phase = 1;
MAT(1).rho0 = 1000;
MAT(1).alpha = 0;
MAT(1).k = 3;
MAT(1).cp = 1000;
MAT(1).G = 1e18;
MAT(1).pre_diff = .5/1e18;
MAT(1).Ediff = 0;
MAT(1).ndiff = 1;
MAT(1).pre_disc = .5/1e18;
MAT(1).Edisc = 0;
MAT(1).ndisc = 1;
MAT(1).mu = 0.6;
MAT(1).mumin = 0.3;
MAT(1).Cmax = 40e6;
MAT(1).Cmin = 0.01e6;
MAT(1).ecrit = 0.1;

% --- Phase 2: Oceanic Crust (Basalt/Gabbro) ---
MAT(2).phase = 2;
MAT(2).rho0 = 2900;
MAT(2).alpha = 3e-5;
MAT(2).k = 3;
MAT(2).cp = 1000;
MAT(2).G = 30e9;
MAT(2).pre_diff = .5/1e40;
MAT(2).Ediff = 0;
MAT(2).ndiff = 1;
MAT(2).pre_disc = 1.0e-3;
MAT(2).Edisc = 167000*2.25;
MAT(2).ndisc = 2;
MAT(2).mu = 0.6;
MAT(2).mumin = 0.3;
MAT(2).Cmax = 40e6;
MAT(2).Cmin = 0.01e6;
MAT(2).ecrit = 0.1;

% --- Phase 3: Asthenospheric / Lithospheric Mantle (Olivine) ---
MAT(3).phase = 3;
MAT(3).rho0 = 3300;
MAT(3).alpha = 3e-5;
MAT(3).k = 3.3;
MAT(3).cp = 1000;
MAT(3).G = 30e9;
MAT(3).pre_diff = .5/1e40;
MAT(3).Ediff = 0;
MAT(3).ndiff = 1;
MAT(3).pre_disc = 1.0e-3;
MAT(3).Edisc = 167000*2.25;
MAT(3).ndisc = 2;
MAT(3).mu = 0.6;
MAT(3).mumin = 0.3;
MAT(3).Cmax = 40e6;
MAT(3).Cmin = 0.01e6;
MAT(3).ecrit = 0.1;

% ADDITIONAL PARAMETERS %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
PARAMS.YNElast = 1;
PARAMS.YNPlas = 1;
PARAMS.tau_heal = 1e12;
PARAMS.gx = 0;
PARAMS.gy = 9.81;
PARAMS.fracCFL = 0.5;
PARAMS.dt_fixed = 1e10;
PARAMS.R = 8.314;
PARAMS.etamax = 1e25;
PARAMS.etamin = 1e18;
PARAMS.Tsolve = 1;

% Placeholder polynomial coefficients (overridden by custom_T_func below)
PARAMS.a0 = 0; PARAMS.a1 = 0; PARAMS.a2 = 0; PARAMS.a3 = 0;
PARAMS.amp = 0; PARAMS.lam = 1;
PARAMS.ynTreset = 1;
PARAMS.T0 = 0;

PARAMS.rhoref = MAT(3).rho0;
PARAMS.kref = 3.3;
PARAMS.cpref = 1000;

% Custom 2D Half-Space Cooling Temperature Field: T(X, Y)
Tm_mantle = 1300;        % Mantle potential temperature (deg C)
kappa     = PARAMS.kref / (PARAMS.rhoref * PARAMS.cpref);
PARAMS.custom_T_func = @(Xgrid, Ygrid) computeMORTemp(Xgrid, Ygrid, x_ridge, v_half, y_ridge, c_sub, valley_depth, valley_halfw, Tm_mantle, kappa);

% TOPOGRAPHY CONTROL %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
PARAMS.Ntopo_markers = 2000;
PARAMS.YNSurfaceProcesses = 0;
PARAMS.FixTopography = 1;
PARAMS.topo_kappa = 0;

% Explicitly populate custom_topo_x and custom_topo_y so topography marker chain
% matches y_seafloor immediately
PARAMS.custom_topo_x = linspace(0, xsize, PARAMS.Ntopo_markers);
PARAMS.custom_topo_y = interp1(PARAMS.x_data, PARAMS.y_data, PARAMS.custom_topo_x, 'linear', 'extrap');

% SOLVER ITERATIONS %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
PARAMS.Npicard_min = 10;
PARAMS.Npicard_max = 100;
PARAMS.conv_crit_ResL2 = 1e-9;
PARAMS.pitswitch = 0;

% BOUNDARY CONDITIONS %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
PARAMS.p0cell = 0;

BC.top   = [1 0 0];
BC.bot   = [1 0 0];
BC.left  = [1 0 0];
BC.right = [1 0 0];
PARAMS.BalanceStickyLayer = 0;

% Thermal Boundary Conditions
BCtherm.top   = [1 0];          % T = 0 deg C at top
BCtherm.bot   = [1 Tm_mantle];  % T = 1300 deg C asthenospheric base
BCtherm.left  = [2 0];          % Insulating side walls
BCtherm.right = [2 0];

% Local helper for 2D half-space cooling temperature initialization
function T_out = computeMORTemp(Xgrid, Ygrid, x_ridge, v_half, y_ridge, c_sub, valley_depth, valley_halfw, Tm_mantle, kappa)
    secPerYr  = 365.25 * 24 * 3600;
    age_Myr   = abs(Xgrid - x_ridge) / (v_half * 1e6);
    age_sec   = max(age_Myr * 1e6 * secPerYr, 1e6);
    y_sf      = y_ridge + c_sub * sqrt(age_Myr) + valley_depth * exp(-((Xgrid - x_ridge) / valley_halfw).^2);
    z_sub     = max(0, Ygrid - y_sf);
    T_out     = Tm_mantle * erf(z_sub ./ (2 * sqrt(kappa * age_sec)));
    T_out(Ygrid <= y_sf) = 0;
end