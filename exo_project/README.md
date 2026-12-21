# Ankle exoskeleton in PredSim

Predictive gait simulations (PredSim, OpenSim + CasADi) with an ankle exoskeleton. We study how the
exo's mass, its assistance torque and the soft-tissue interface between exo and leg change
metabolic cost and joint loading.

Week-by-week progress report (in Spanish): [`docs/informe_avance_semanal.pdf`](docs/informe_avance_semanal.pdf).

## Folders

| Folder | Contents | Weeks |
|---|---|---|
| [`code/01_gait1018_2D/`](code/01_gait1018_2D) | 2D baseline (SO1), conditions SO1-SO4, exo of Patrick on gait1018 | 1-3 |
| [`code/02_browning2007_loads/`](code/02_browning2007_loads) | Replication of the Browning et al. (2007) mass loads | 3 |
| [`code/03_ideal_torque_3D/`](code/03_ideal_torque_3D) | 3D model, Zhang 2017 ideal torque: baselines, homotopy, sweeps | 6-7 |
| [`code/04_spring_damper_interface/`](code/04_spring_damper_interface) | Interface as a torsional spring-damper, K x B matrix | 6-7 |
| [`code/05_closed_loop_passivity/`](code/05_closed_loop_passivity) | Closed-loop correction and passivity constraint | 8 |
| [`code/06_cuff_forces/`](code/06_cuff_forces) | First attempt: exo attached only through cuff forces | 9 |
| [`code/07_interface_2D/`](code/07_interface_2D) | 2D exo-leg interface: normal/shear cuff forces with misalignment | 10 |
| [`code/08_timoshenko_interface/`](code/08_timoshenko_interface) | Timoshenko-beam soft tissue coupled inside PredSim | 11 |
| [`code/_archive/`](code/_archive) | Old versions, not used | - |
| [`results_by_week/`](results_by_week) | PDFs, tables and figures of each week (the only copy kept in git) | - |
| [`docs/`](docs) | Progress report (PDF + LaTeX) and the log of file moves | - |
| [`Subjects/`](Subjects) | OpenSim models used by the scripts (see its README) | - |
| `PredSimResults/` | Raw simulation outputs (`.mat`, `.mot`, logs). Not in git (too large) | - |

Rule: `code/` holds only code (and small inputs), `results_by_week/` holds the figures and reports,
`PredSimResults/` holds raw simulation output.

Each `code/` folder has a `README.md` with one line per file, and each file starts with that
same line. To change a description, edit `code/describe_files.py` and run it
(`python describe_files.py` from `code/`).

## Main results

| Stage | Result |
|---|---|
| Baselines (3D) | No exo 261.6 J/m; exo off +4.4 %; exo on (Zhang) -2.2 % |
| Peak-torque sweep | COT -8.6 % (Mp 0.40) to -16.4 % (Mp 1.00); Mp 1.15 fails (+26 %) |
| K-B matrix, open loop | -2.9 % to -11.6 %; stiffer, less damped interface helps more |
| Closed loop + passivity | COT 3.68 J/kg/m, -12.7 % vs baseline |
| 2D interface, 2 cm misalignment | COT unchanged, but 45 N of shear on the shank (113 N at 5 cm) |
| Timoshenko interface | Aligned case matches ideal (-0.07 %); misaligned 20/10 mm triples shear (6.6 -> 19.8 N) |

## Requirements and notes

- PredSim (this repository), OpenSim 4.x with its MATLAB and Python bindings, CasADi, MATLAB.
  Python scripts use `numpy`, `pandas`, `matplotlib`.
- Scripts use absolute paths `C:\PredSim\...` and `addpath(genpath(...\exo_project))`. Change
  `pathRepo` at the top of a script if the repository is somewhere else.
- PredSim files modified for this project (outside this folder): `OCP/OCP_formulation.m`,
  `OCP/exo_assist_profile_mesh.m`, `WearableDevices/Orthosis.m`, `WearableDevices/exoCuffSpringDamper.m`.
- The models `gait1018_exo` and the 10 Browning 2007 models (`Subjects/gait1018_pesas_2007/`) are in git.
  To rebuild them: `code/01_gait1018_2D/crear_gait1018_exo.m` and `code/02_browning2007_loads/make_all_conditions.py`.
- `Falisse_et_al_2022_exo_hinge` (week 9) is created by `code/06_cuff_forces/add_exo_ankle_hinge.m` in
  `C:\PredSim\Subjects` (not in git).
- PredSim writes compiled CasADi files (`F_*.dll`, `*.casadi`) next to each model; they are not in git.
