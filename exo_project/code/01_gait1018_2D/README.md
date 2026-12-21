# 2D model (gait1018) with the exo

**Weeks 1-3.** Baseline gait1018 (SO1), the four conditions SO1-SO4, and the exo of Patrick (CAD mass and inertia) added to the 2D model.
Models: `exo_project/Subjects/gait1018_exo` (in git; `crear_gait1018_exo.m` rebuilds it). Results are written to `exo_project/PredSimResults/` (SO1 baseline: `PredSimResults/gait1018/`).

| File | What it does |
|---|---|
| `SO1_noexo.m` | SO1: baseline gait1018 without exo (quasi-random initial guess). |
| `run_condition.m` | Runs SO1-SO4 by changing one variable (model with/without exo mass, with/without torque). |
| `run_exo_patrick.m` | SO4 with the exo of Patrick (CAD mass) and the Zhang 2017 torque. |
| `run_exo_patrick_batch.m` | SO4 for several peak torques (Mp = 0, 0.17, 0.34, 0.68 Nm/kg). |
| `agregar_exo.m` | Adds the exo (shank + foot parts) to gait1018 with the CAD mass. |
| `agregar_exo_v2.m` | Version 2 of agregar_exo (geometry adjustments). |
| `agregar_exo_masa_inerciaFull.m` | Same as agregar_exo but with the full CAD inertia tensor. |
| `crear_gait1018_exo.m` | Builds gait1018_exo.osim using the STL meshes of the exo. |
| `Joints_compare.m` | Joint kinematics: SO1 vs SO3 vs SO4. |
| `Joints_patrick_compare.m` | Joint kinematics: baseline vs exo of Patrick. |
| `plot_patrick_vs_baseline.py` | PDF/SVG of the main joint angles: baseline vs exo of Patrick. |
| `plot_all_joints_patrick_vs_baseline.py` | Multi-page PDF with all coordinates: baseline vs exo of Patrick. |
| `plot_all_joints_batch.py` | Multi-page PDF with all coordinates: baseline vs the Mp batch. |
