# Models (OpenSim)

One folder per model: the `.osim` file, its `settings_*.m` and, when needed, a `Geometry/` folder.
PredSim also writes compiled CasADi files here (`F_*.dll`, `*.casadi`, `*_IO.mat`); those are not in git.

| Folder | Model | Used in |
|---|---|---|
| `gait1018/` | 2D model, no exo (source for the 2D models below) | weeks 1-3 |
| `gait1018_exo/` | `gait1018` + exo of Patrick (STL meshes of the exo in `Geometry/`) | weeks 1-3 (`code/01_gait1018_2D`) |
| `gait1018_pesas_2007/` | 10 Browning et al. (2007) load conditions, one subfolder each (`gait1018_none`, `_foot2`, ... `_waist16`) | week 3 (`code/02_browning2007_loads`) |
| `Falisse_et_al_2022/` | 3D model, no exo | weeks 6-11 (baselines) |
| `Falisse_et_al_2022_exo/` | 3D model with the exo bodies | weeks 6-11 |
| `DHondt_et_al_2024_3seg/`, `DHondt_et_al_2024_4seg/`, `gait1018_esmac/` | PredSim example models, not used by this project | - |

Rebuild `gait1018_exo` with `code/01_gait1018_2D/crear_gait1018_exo.m` and the Browning models with
`code/02_browning2007_loads/make_all_conditions.py`.
