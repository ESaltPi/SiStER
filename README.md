# SiStER: Simple Stokes Solver with Exotic Rheologies

**SiStER** is a 2D thermo-mechanical finite-difference / marker-in-cell geodynamic modeling code written in MATLAB (originally developed by Jean-Arthur Olive, Eunseo Choi, Divya Hasik, Garrett Ito, B.Z. Klein, E. Mittelstaedt, M. Behn, S. Howell, and Roger Buck).

This repository extends the standard SiStER codebase with custom workflows for **Oceanic Transform Fault (OTF)** and **Mid-Ocean Ridge (MOR)** cross-sections, flexible external bathymetry profile loading, variable Moho depth (scalar or 1D), static topography locking, fixed timestepping, checkpoint resuming, automated run-folder organization, and parallelized post-processing and visualization tools.

## 1. Requirements & Setup

* **MATLAB:** R2019b or newer recommended (uses `exportgraphics`, `inputParser`, `parfor`, and `movmean`).

* **Toolboxes:**

  * *Parallel Computing Toolbox* (Optional, recommended): Used by `SiStER_Plot_ScatterFrames` and `SiStER_Plot_DikeStressTest` (`'useParallel', true` by default) to accelerate multi-frame rendering. Falls back automatically to sequential rendering if unavailable.

* **Setup:**

  1. Clone or unzip the repository into a local working directory (e.g., `SiStER/`).

  2. Open MATLAB and set your Current Folder to the root `SiStER/` directory (all solver scripts, input files, and utilities reside in the root directory).

## 2. Directory Structure & Data Storage

Unlike multi-subfolder forks, this codebase uses a **flat root architecture** for all `.m` scripts and creates self-contained output folders per simulation run:

```
SiStER/
├── SiStER_MAIN.m                       # Main time-stepping driver script
├── SiStER_RESUME.m                     # [NEW] Checkpoint resume driver script
├── SiStER_Initialize.m                 # [UPDATED] Grid, marker, thermal, bathymetry & Moho setup
├── SiStER_Input.m                      # [UPDATED] Interactive input-file selector with natural numeric sorting
│
├── SiStER_Input_File_OTF1.m .. OTF14.m # Oceanic Transform Fault input configurations
├── SiStER_Input_File_MOR1.m .. MOR2.m  # Mid-Ocean Ridge input configurations
├── SiStER_Input_File_continental_rift.m
├── SiStER_Input_File_delamination.m
├── SiStER_Input_File_run_check.m
├── SiStER_Input_File_wedge.m
│
├── SiStER_Load_TopoProfile.m           # [NEW] Loads & centers external 2-column bathymetry files
├── SiStER_set_timestep.m               # [UPDATED] Supports PARAMS.dt_fixed ceiling/override
├── SiStER_update_topography_markers.m  # [UPDATED] Supports PARAMS.FixTopography = 1 lock
│
├── SiStER_MoveFiles2Folder.m           # [NEW] Moves .mat outputs & copies input .m to run folder
├── SiStER_Plot_Grid.m                  # [NEW] Headless staggered-grid, bathymetry & Moho plotter
├── SiStER_Plot_ScatterFrames.m         # [NEW] Parallelized, calibrated marker scatter renderer
├── SiStER_Plot_DikeStressTest.m        # [NEW] Principal stress (sigma_1 / sigma_3) trajectory plotter
├── SiStER_FramesToVideo.m              # [NEW] Compiles rendered PNG frame sequences into video
├── SiStER_ExportCodebase.m             # [NEW] Bundles directory tree & code into a single .txt file
│
├── SiStER_*.m                          # Core Stokes, VEP rheology, thermal & marker advection solvers
├── ProfilePlots/Data/Profiles/         # External bathymetry text files (e.g., profile_01a_Chain.txt)
└── <quickPlot>/                        # Auto-created run directory (e.g., OTF11/, OTF12/, MOR1/)
    ├── 1.mat, 2.mat, ...               # Saved workspace snapshots (timestep index)
    ├── SiStER_Input_File_<Run>.m       # Copy of the exact input script used for the run
    ├── grid_layout.png                 # Full-domain and/or zoomed grid & geometry verification plots
    ├── im_plots/                       # Rendered phase frames (frame_0001.png, ...)
    └── sxxm_plots_zoom_.../            # Rendered zoomed stress/variable frames
```

### Where Simulation Data Gets Stored

1. **During the Time Loop:** `SiStER_MAIN.m` (and `SiStER_RESUME.m`) saves snapshots as `<t>.mat` (e.g., `1.mat`, `2.mat`, ..., `20.mat`) in the root directory every `dt_out` iterations. Each `.mat` file stores:
   `X`, `Y`, `vx`, `vy`, `p`, `time`, `xm`, `ym`, `etam`, `rhom`, `BC`, `etan`, `Tm`, `im`, `idm`, `epsIIm`, `sxxm`, `sxym`, `ep`, `epNH`, `icn`, `jcn`, `qd`, `topo_x`, `topo_y`, and `InpFil`.

2. **Post-Run Archiving:** At the end of `SiStER_MAIN.m` (and `SiStER_RESUME.m`), `SiStER_MoveFiles2Folder` creates or targets the run folder (e.g., `quickPlot` or the folder from which a checkpoint was resumed), moves all `<t>.mat` files into it, and copies `InpFil.m` into that folder for reproducibility.

3. **Rendered Plots:** Visualization functions save PNG frames and grid diagnostics directly into subdirectories inside `<quickPlot>/` (e.g., `OTF12/sxxm_plots_zoom_x40to60_y0to12/frame_0001.png`).

## 3. Running Simulations

### Interactive Run

Run `SiStER_MAIN` in the MATLAB Command Window and press **Enter** to list available input files in natural numeric order, or enter the file number/name directly:

```matlab
SiStER_MAIN
% Input file (or press Enter to list): 12
```

### Resuming from a Checkpoint

Run `SiStER_RESUME` to select an input file, list matching `.mat` checkpoints (filtered automatically by saved `InpFil` or grid/BC signature), and continue time-stepping from `t_start + 1` to `Nt`:

```matlab
SiStER_RESUME
```

### Headless / Batch Execution from Terminal

Because `SiStER_MAIN` checks `exist('running_from_SiStER_RUN','var')`, you can launch runs non-interactively via `matlab -batch`:

```bash
matlab -batch "running_from_SiStER_RUN=1; InpFil='SiStER_Input_File_OTF12'; SiStER_MAIN"
```

*(Note: If running multiple instances simultaneously, execute each in a separate working directory using `addpath('/path/to/SiStER')` and pass `'useParallel', false` to plotting functions to avoid `.mat` filename collisions and `parpool` contention.)*

## 4. New Functions & Updates vs. Original SiStER

### A. New Functions

#### 1. `SiStER_RESUME.m`

* **Purpose:** Resumes an interrupted or extended simulation from any saved `<t>.mat` checkpoint file.
* **Key Features:**
  * Uses the same interactive `SiStER_Input` numbered menu as `SiStER_MAIN.m`.
  * When pressing **Enter** at the checkpoint prompt, scans subdirectories for `.mat` files matching the selected `InpFil` (or matching `[Ny, Nx]` grid dimensions and `BC` signature for older checkpoints) and lists them sorted by folder and iteration number.
  * Reconstructs unsaved shear-node viscosity (`etas`, `etas_new`), recalculates `dt_m` via `SiStER_set_timestep`, runs the time loop from `t_start + 1` to `Nt`, and archives new `.mat` outputs back into the checkpoint folder.

#### 2. `SiStER_Load_TopoProfile.m`

* **Purpose:** Reads an external 2-column ASCII bathymetry file (`[distance_m, elevation_m]`, where negative elevation is depth below sea level), converts elevation to positive-downward SiStER $y$-coordinates, deduplicates $x$-points, centers the profile inside $[0, x_{\text{size}}]$, and pads/crops edges cleanly.
* **Usage:** Triggered automatically inside `SiStER_Initialize.m` whenever `PARAMS.profile_data` is set to a non-empty file path.

  ```matlab
  PARAMS.profile_data = 'ProfilePlots/Data/Profiles/profile_01a_Chain.txt';
  ```

#### 3. `SiStER_Plot_ScatterFrames.m`

* **Purpose:** Headless, high-speed marker scatter plotter with single-pass `.mat` loading, sub-pixel marker deduplication, multi-frame pixel-dimension calibration (`calibrateFromTestFrames`), and automatic consistency repair (`stillBad`).
* **Supported Variables (`zVar`):** `'epsIIm'` (`1`), `'etam'` (`2`), `'Tm'` (`3`), `'rhom'` (`4`), `'im'` (`5`), `'ep'` (`6`), `'sxxm'` (`7`), `'sxym'` (`8`), `'idm'` (`9`), or `'all'` (`10`).
* **Examples:**

  ```matlab
  % Plot deviatoric normal stress (sxxm) zoomed into the central 40-60 km fault zone (0-12 km depth)
  SiStER_Plot_ScatterFrames('OTF12', 'sxxm', 'filterAir', false, ...
      'zoomx', [40 60], 'zoomy', [0 12], 'markerSize', 12, 'plotTopo', true);

  % Plot temperature with both seafloor topography and Moho overlaid, locking colorbar from frame 6 onward
  SiStER_Plot_ScatterFrames('MOR1', 'Tm', 'plotTopo', true, 'plotMoho', true, ...
      'zoomx', [30 70], 'zoomy', [0 15], 'cLimitStartFrame', 6, 'dpi', 300);

  % Re-render specific frames only and inspect any dimension mismatches
  stillBad = SiStER_Plot_ScatterFrames('OTF12', 'Tm', 'frames', [10 20]);
  ```

#### 4. `SiStER_Plot_DikeStressTest.m`

* **Purpose:** Extends the scatter-plotting engine to compute principal stresses ($\sigma_1, \sigma_3$) and maximum compressive stress ($\sigma_1$) orientation trajectories from `sxxm`, `sxym`, and interpolated cell-centered pressure `p`.
* **Supported Stress Modes:** `'dike_traj'`, `'sigma3'`, `'sxym_traj'`.
* **Example:**

  ```matlab
  SiStER_Plot_DikeStressTest('OTF12', 'sigma3', 'zoomx', [40 60], 'zoomy', [0 15], ...
      'quiverStep', 45, 'quiverScale', 0.45, 'quiverColor', 'k', 'showTraj', true);
  ```

#### 5. `SiStER_Plot_Grid.m`

* **Purpose:** Generates headless diagnostic plots (`grid_layout.png` or `grid_layout_zoom_....png`) showing Eulerian grid spacing (`dx`, `dy`), seafloor bathymetry, and scalar or 1D Moho depth inside the target run folder.
* **Examples:**

  ```matlab
  SiStER_Plot_Grid('OTF12');
  SiStER_Plot_Grid('OTF12', 'zoomx', [40 60], 'zoomy', [0 15]);
  ```

#### 6. `SiStER_MoveFiles2Folder.m`, `SiStER_FramesToVideo.m`, & `SiStER_ExportCodebase.m`

* **`SiStER_MoveFiles2Folder(folderName, inpFil)`:** Creates `folderName` if needed, moves all `.mat` outputs from the working directory into `folderName`, and copies `inpFil.m` alongside them.
* **`SiStER_FramesToVideo(targetDir, zVar, ...)`:** Compiles saved `frame_XXXX.png` sequences into video files.
* **`SiStER_ExportCodebase(outputFile, rootDir)`:** Writes the repository directory tree and all `.m`/text files into a single plain-text bundle (default `'sister_codebase.txt'`).

### B. Updates to Core SiStER Files

1. **`SiStER_Initialize.m`:**
   * **External Profile & Marker Sync:** If `PARAMS.profile_data` is set, calls `SiStER_Load_TopoProfile` to populate `PARAMS.x_data` and `PARAMS.y_data`, and automatically interpolates `PARAMS.custom_topo_x` and `PARAMS.custom_topo_y` onto `PARAMS.Ntopo_markers`.
   * **Custom Temperature Function (`PARAMS.custom_T_func`):** Allows analytical/function-handle initial geotherms `T = PARAMS.custom_T_func(X, Y)` (used in `MOR1`/`MOR2`) in addition to polynomial `a0..a3` profiles.
   * **Flexible Bathymetry & Moho Override:** Reassigns marker phases at $t=0$ using `PARAMS.x_data`/`PARAMS.y_data` for the seafloor (`im = 1` water above, `im = 2` crust below) and `PARAMS.moho_depth` (supporting both a scalar depth and a 1D profile `PARAMS.moho_x`, `PARAMS.moho_depth`) for the crust–mantle boundary (`im = 3`). If `PARAMS.x_data` is omitted, falls back cleanly to standard `GEOM` layer initialization.

2. **`SiStER_update_topography_markers.m`:**
   * Added `PARAMS.FixTopography == 1` check at the top of the routine to bypass marker-chain advection (`SiStER_advect_markers`) and topographic diffusion, enforcing a stationary seafloor phase interface (`im = 1` above `topomarkers`, `im = 2` below).

3. **`SiStER_set_timestep.m`:**
   * Added `PARAMS.dt_fixed` support so simulations can lock or cap the timestep (`dt_m`) rather than letting low velocities in closed-box runs cause large CFL timestep jumps between frames.

4. **`SiStER_Input.m`:**
   * Added natural numeric sorting (`OTF1`, `OTF2`, ..., `OTF10` in sequential order) and validation re-prompting when selecting input files interactively.

5. **`SiStER_MAIN.m`:**
   * Saves `'InpFil'` inside every `<t>.mat` checkpoint, archives outputs via `SiStER_MoveFiles2Folder(quickPlot, InpFil)`, and triggers automated post-run plotting (`SiStER_Plot_Grid` and `SiStER_Plot_ScatterFrames`).

## 5. Parameter Comparison: New vs. Original SiStER

| Parameter | Type / Default | Units | Description (New / Updated Behavior) |
| :--- | :--- | :--- | :--- |
| **`quickPlot`** | `'OTF12'` (string) | — | **New:** Target folder name used by `SiStER_MoveFiles2Folder` and post-run plotting scripts in `SiStER_MAIN.m`. |
| **`PARAMS.profile_data`** | `''` or file path | — | **New:** Path to a 2-column `[x, elevation]` bathymetry `.txt` file loaded by `SiStER_Load_TopoProfile.m`. Overrides `x_data`/`y_data` when non-empty. |
| **`PARAMS.x_data`** | 1D vector | $\text{m}$ | **New:** Horizontal distance coordinates defining custom seafloor bathymetry (used when `profile_data` is empty). |
| **`PARAMS.y_data`** | 1D vector | $\text{m}$ | **New:** Positive-downward seafloor depth coordinates corresponding to `PARAMS.x_data`. |
| **`PARAMS.moho_depth`** | Scalar or 1D vector | $\text{m}$ | **New:** Depth of the crust–mantle boundary (`im = 2` to `im = 3`). Accepts a constant depth (e.g., `12e3`) or a 1D vector paired with `PARAMS.moho_x`. |
| **`PARAMS.moho_x`** | 1D vector | $\text{m}$ | **New:** Horizontal coordinates for 1D `PARAMS.moho_depth` profiles (defaults to `PARAMS.x_data` if omitted). |
| **`PARAMS.custom_topo_x`** | 1D vector | $\text{m}$ | **New:** Horizontal coordinates of the `Ntopo_markers` seafloor marker chain (auto-synced in `SiStER_Initialize.m`). |
| **`PARAMS.custom_topo_y`** | 1D vector | $\text{m}$ | **New:** Initial depth coordinates of the `Ntopo_markers` seafloor marker chain. |
| **`PARAMS.FixTopography`** | `0` or `1` | — | **New:** When `1`, locks `topo_x`/`topo_y` in place inside `SiStER_update_topography_markers.m` without advection or diffusion. |
| **`PARAMS.dt_fixed`** | Scalar (e.g., `1e10`) | $\text{s}$ | **New:** Prescribes a fixed/maximum timestep in `SiStER_set_timestep.m` to prevent frame-to-frame $\Delta t$ oscillations. |
| **`PARAMS.custom_T_func`** | Function handle | $^{\circ}\text{C}$ | **New:** Optional `@(X, Y)` function handle used in `SiStER_Initialize.m` to prescribe 2D initial temperature fields (e.g., half-space cooling). |
| **`GEOM(k).left` / `.right`** | Scalar (`0` to `xsize`) | $\text{m}$ | **Standard (Documented):** Horizontal bounds supported alongside `.top`/`.bot` when `GEOM(k).type = 1`. |

## 6. Example Input Snippet (Static Bathymetry & Fixed $\Delta t$)

Below is the configuration pattern used in `SiStER_Input_File_OTF11.m`–`OTF14.m`:

```matlab
quickPlot = 'OTF12';

% Bathymetry & Moho Definition
PARAMS.profile_data = 'ProfilePlots/Data/Profiles/profile_01b_Chain.txt';
PARAMS.moho_depth   = 12e3;   % 12 km Moho depth (m)

% Topography Control (Stationary Bathymetric Load)
PARAMS.Ntopo_markers      = 2000;
PARAMS.YNSurfaceProcesses = 0;
PARAMS.FixTopography      = 1;
PARAMS.topo_kappa         = 0;

% Fixed Timestep Control
PARAMS.fracCFL  = 0.5;
PARAMS.dt_fixed = 1e10;       % Fixed 1e10 s (~317 yr) timestep after t = 1
```

## 7. Complete Options Reference for `SiStER_Plot_ScatterFrames`

`stillBad = SiStER_Plot_ScatterFrames(targetDir, zVar, Name, Value, ...)` accepts all 32 optional Name-Value parameters below:

### Data, Coordinates & Filtering
| Option | Default | Description |
| :--- | :--- | :--- |
| `'xVar'` | `'xm'` | Marker $x$-coordinate variable name (automatically converted from $\text{m}$ to $\text{km}$ if `'xm'`). |
| `'yVar'` | `'ym'` | Marker $y$-coordinate variable name (automatically converted from $\text{m}$ to $\text{km}$ if `'ym'`). |
| `'logZ'` | `[]` (auto) | Plot $\log_{10}(Z)$. Defaults to `true` for `'epsIIm'` and `'etam'`, `false` otherwise. |
| `'filterAir'` | `true` | Exclude air/water markers (`im == 1`) from scatter rendering and color-limit calculation. |
| `'deduplicate'` | `true` | Deduplicate overlapping markers at sub-pixel resolution to speed up rendering without visual loss. |

### Domain Zoom & Colorbar Scaling
| Option | Default | Description |
| :--- | :--- | :--- |
| `'zoomx'` | `[]` (full) | 2-element vector `[xmin xmax]` in $\text{km}$; creates a separate `_zoom_x...` output subfolder. |
| `'zoomy'` | `[]` (full) | 2-element vector `[ymin ymax]` in $\text{km}$; creates a separate `_zoom_y...` output subfolder. |
| `'cLimit'` | `[]` (auto) | 2-element vector `[cmin cmax]` locking colorbar limits manually (skips scanning unused `.mat` files). |
| `'cLimitStartFrame'` | `1` | First `.mat` file index used when auto-computing global colorbar limits `[zMin, zMax]`. |

### Markers, Colormap & Styling
| Option | Default | Description |
| :--- | :--- | :--- |
| `'markerSize'` | `10` | Marker area in $\text{points}^2$ passed to `scatter`. |
| `'colormap'` | `'parula'` | Any valid MATLAB colormap name or function (e.g., `'parula'`, `'turbo'`, `'vik'`, `'jet'`). |
| `'bgColor'` | `'w'` | Figure and axes background color (automatically switches text/axes to white on black backgrounds). |
| `'grid'` | `false` | Overlay major coordinate grid lines (`true` / `false`). |
| `'fontName'` | `''` (auto) | Font family for titles, axes, and colorbar (auto-resolves cross-OS font if empty). |
| `'fontSize'` | `12` | Font size in points for axis labels, ticks, and colorbar. |
| `'titleFontSize'` | `14` | Font size in points for the frame title. |

### Seafloor Topography & Moho Overlays
| Option | Default | Description |
| :--- | :--- | :--- |
| `'plotTopo'` | `false` | Overlay the seafloor topography chain (`topo_x`, `topo_y`) as a solid line. |
| `'topoColor'` | `[]` (auto) | Color of the topography line (defaults to contrasting black or white based on `'bgColor'`). |
| `'topoWidth'` | `1.5` | Line width in points for the topography overlay. |
| `'plotMoho'` | `false` | Overlay the crust–mantle boundary (from `PARAMS.moho_depth` or `im == 3` interface). |
| `'mohoColor'` | `[0.85 0.15 0.15]` | RGB triplet or color string for the Moho overlay line. |
| `'mohoWidth'` | `1.5` | Line width in points for the Moho overlay. |
| `'mohoStyle'` | `'--'` | MATLAB line style for the Moho overlay (e.g., `'--'`, `'-'`, `':'`). |

### Figure Canvas, Export & Frame Verification
| Option | Default | Description |
| :--- | :--- | :--- |
| `'figWidth'` | `1000` | Figure window width in pixels. |
| `'figHeight'` | `600` | Figure window height in pixels. |
| `'imgFormat'` | `'png'` | Output image file extension passed to `exportgraphics`. |
| `'dpi'` | `300` | Export resolution in dots per inch (DPI). |
| `'frames'` | `[]` (all) | Scalar or vector of specific frame indices to render (e.g., `42` or `[10 25 42]`). |
| `'verifyFrames'` | `true` | Check all exported frames against calibrated pixel dimensions and auto-repair outliers sequentially. |
| `'numTestFrames'` | `8` | Number of initial `.mat` files used in the calibration pass to lock baseline output pixel dimensions. |

### Display & Parallel Execution
| Option | Default | Description |
| :--- | :--- | :--- |
| `'showFigure'` | `false` | Keep figure window visible on screen during sequential rendering (`false` runs headless). |
| `'useParallel'` | `true` | Enable `parfor` parallel loading and frame rendering via the Parallel Computing Toolbox. |
| `'closePool'` | `true` | Automatically shut down the parallel worker pool when plotting completes. |
| `'maxWorkers'` | `8` | Maximum number of parallel workers to launch in the `Processes` pool. |


<!-- Original README.md -->

# SiStER
SImple STokes solver with Exotic Rhologies

An easy-to-use MATLAB code to simulate long-term lithosphere and mantle deformation.

J.-A. Olive, B.Z. Klein, E. Mittelstaedt, M. Behn, G. Ito, S. Howell
jaolive <at> ldeo.columbia.edu

Run SiStER_MAIN.m, then enter SiStER_Input_File_continental_rift when prompted to run the default case (a continental rifting example).
See overview of code / structure of the input file in SiStER_Overview.pdf


## New Additions
New additions for final project by Evan Saltman
* SiStER_Plot_ScatterFrames.m - Plots image frames at each time step for the selected variable.
* SiStER_FramesToVideo.m - Converts image frames to a video
* SiStER_RESUME.m - Resumes a stopped calculation
* SiStER_MoveFiles2Folder.m - moves recently created ##.mat files to a new directory
* SiStER_Input.m - Better SiStER file input handler
* SiStER_Plot_Grid - makes a plot of the grid