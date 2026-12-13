% SiStER_MAIN.m
%
% Simple Stokes solver with Exotic Rheologies
%
% Main routine doing initialization, time loop and outputs
%
%
% J.-A. Olive, B.Z. Klein, E. Mittelstaedt, M. Behn, G. Ito, S. Howell
% jaolive <at> ldeo.columbia.edu
% March 2011 - April 2017

close all

% INITIALIZATION

% Input File: loads parameter values, model geometry, boundary conditions
if exist('running_from_SiStER_RUN','var') == 0
    clear 
    % Call SiStER_Input with Tab completion and menu auto-list support
    InpFil = SiStER_Input(input('Input file (or press Enter to list): ', 's'));
end
run(InpFil)

% construct grid and initialize marker / node arrays
SiStER_Initialize

% BEGIN TIME LOOP %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
time=0;

for t=1:Nt % time loop
    
    disp(['STARTING ITERATION: ' num2str(t) ' out of ' num2str(Nt)])
    
    % update time
    time=time+dt_m;
    
    % Here we prepare nodal arrays to feed the Stokes solver 
    SiStER_material_props_on_nodes

    %%% SOLVE STOKES WITH NON-LINEAR RHEOLOGY HERE 
    SiStER_flow_solve
    
    % GET STRAIN RATE FROM CURRENT SOLUTION
    epsIIm=SiStER_interp_shear_nodes_to_markers(epsII_s,x,y,xm,ym,icn,jcn);
    
    % USE STRAIN RATE TO UPDATE STRESSES ON MARKERS
    SiStER_update_marker_stresses;
    
    % BUILD UP PLASTIC STRAIN IN YIELDING AREAS IF PLASTICITY IS ACTIVATED
    if (PARAMS.YNPlas==1) 
        SiStER_update_ep;
    end
  
    % OUTPUT VARIABLES OF INTEREST (prior to rotation & advection)
    if (mod(t,dt_out)==0 && dt_out>0) || t==1 || t==Nt % SAVING SELECTED OUTPUT
        disp('SAVING SELECTED VARIABLES TO OUTPUT FILE') 
        filename=num2str(t);
        [etam]=SiStER_interp_shear_nodes_to_markers(etas,x,y,xm,ym,icn,jcn); % to visualize viscosity on markers
        %save(filename,'X','Y','vx','vy','p','time','xm','ym','etam','rhom','BC','etan','Tm','im','idm','epsIIm','sxxm','sxym','ep','epNH','icn','jcn','qd','topo_x','topo_y')
        save(filename,'X','Y','vx','vy','p','time','xm','ym','etam','rhom','BC','etan','Tm','im','idm','epsIIm','sxxm','sxym','ep','epNH','icn','jcn','qd','topo_x','topo_y','InpFil')
    end
    
    % SET ADVECTION TIME STEP BASED ON CURRENT FLOW SOLUTION
    [dt_m]=SiStER_set_timestep(dx,dy,vx,vy,PARAMS);

    % ROTATE ELASTIC STRESSES IN CURRENT FLOW FIELD
    if (PARAMS.YNElast==1) 
        SiStER_rotate_stresses;
    end
    
    % EVOLVE TEMPERATURE FIELD THROUGH DIFFUSION
    if PARAMS.Tsolve==1
        SiStER_thermal_update;
    end

    % MARKER ADVECTION, REMOVAL, AND ADDITION %%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    SiStER_move_remove_and_reseed_markers;
    % advect markers in current flow field
    % remove markers if necessary
    % add markers if necessary
    if (isfield(PARAMS, 'hasTopo') && PARAMS.hasTopo) || (isfield(PARAMS, 'YNTopo') && PARAMS.YNTopo == 1)
        SiStER_update_topography_markers
    end
    % here we do the same for the marker chain that keeps track of topography
    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    disp('---------------')
    disp(['END OF ITERATION: ' num2str(t) ' out of ' num2str(Nt) ' - SIMULATION TIME: ' num2str(time/365.25/24/3600/1000) ' kyrs.'])
    disp('--------------------------------')
    disp('--------------------------------')
    

end

disp('FIN')


%% Move files
SiStER_MoveFiles2Folder(quickPlot)
return
SiStER_Plot_Grid(quickPlot)

SiStER_Plot_ScatterFrames(quickPlot, 'im', 'filterAir', false, 'closePool', false);
SiStER_Plot_ScatterFrames(quickPlot, 'sxxm', 'filterAir', true, 'zoomx', [30 70], 'zoomy', [0 15],'cLimitStartFrame', 6,'plotTopo', true,'markerSize', 5);
%SiStER_Plot_ScatterFrames(quickPlot, 'sxxm', 'filterAir', false, 'cLimitStartFrame', 6, 'plotTopo', true, 'closePool', false);
%SiStER_Plot_ScatterFrames(quickPlot, 'im', 'filterAir', false, 'zoomx', [30 70], 'zoomy', [0 15]);
%SiStER_Plot_ScatterFrames(quickPlot, 'im', 'filterAir', false, 'zoomx', [40 60], 'zoomy', [0 12], 'markerSize', 10, 'plotTopo', true, 'closePool', false);
%SiStER_Plot_ScatterFrames(quickPlot, 'sxxm', 'filterAir', false, 'zoomx', [40 60], 'zoomy', [0 12], 'markerSize', 10, 'plotTopo', true, 'closePool', true);
%SiStER_Plot_Grid(quickPlot)

%% testing plotting
return 


SiStER_Plot_ScatterFrames(quickPlot, 'im', 'filterAir', false, 'closePool', true, 'frames', 40)
SiStER_FramesToVideo(quickPlot, 'im')


figure(1)
fastscatter(xm(im>1)/1e3,ym(im>1) /1e3,log10(epsIIm(im>1)),'markersize',2);
axis ij
axis equal
%grid oﬀ
colorbar
%caxis([-18 -13])

figure(2)
plot(topo_x,topo_y, 'k')
set(gca,'YDir','reverse')

%% to do:
% Sister resume: SiStER_RESUME.m
% auto send outputs to a folder: SiStER_MoveFiles2Folder.m
% Auto plot outputs SiStER_Plot_ScatterFrames.m
return
% Resume cancelled operation:
SiStER_RESUME.m

% Move Outputs:
SiStER_MoveFiles2Folder.m

% Plot each timestep, save as jpg/png/pdf
SiStER_Plot_ScatterFrames.m

%Make video from frames:
SiStER_FramesToVideo.m

%Better sister file input
SiStER_Input.m
