# Ideal exo torque (3D model)

**Weeks 6-7.** Falisse_et_al_2022_exo model with the Zhang 2017 torque profile applied as an ideal ankle moment. Baselines, homotopy and sweeps of peak torque and peak time.

| File | What it does |
|---|---|
| `run_baselines.m` | Runs the 3 baselines: no exo, exo off (mass only) and exo on (Zhang). |
| `homotopy.m` | Raises the exo torque in steps (Mp 0.15 -> 0.35 -> 0.55) so it converges. |
| `run_exo_direct.m` | Exo run without homotopy, starting from the no-exo solution. |
| `run_exo_controls.m` | Control cases: separates the effect of exo mass from the effect of torque. |
| `run_exo_PC.m` | Runs with the Poggensee & Collins parameters (Mp = 0.68 Nm/kg). |
| `run_exo_sweep.m` | Sweep of peak torque (Mp) and peak time. |
| `run_exo_continue.m` | Continues the Mp sweep up to 1.00 and 1.15. |
| `ankleExoZhang2017_shift.m` | PredSim exo: Zhang 2017 torque profile with corrected phase. |
| `figuras_master.m` | A4 PDF with controls, PC parameters, sweep and continuation. |
| `plot_baselines.py` | PDF and CSV comparing the 3 baselines. |
| `plot_master.py` | Builds Reporte_1..4 (controls, PC, sweep, continuation). |
| `revisar_grf.py` | Plots the ground reaction forces of the no-exo baseline. |
