# Closed loop and passivity

**Week 8.** Torque correction from the ankle state, and a constraint so the interface cannot generate energy.
Requires patching `C:\PredSim\OCP\OCP_formulation.m` with `patch_predsim_exo_cl.m`.

| File | What it does |
|---|---|
| `patch_predsim_exo_cl.m` | Adds (or removes) the closed-loop correction in OCP_formulation.m. |
| `run_exo_cl_batch.m` | 9 closed-loop simulations with the same K-B profiles, plus a control. |
| `run_exo_cl_cond1.m` | One condition with two spring-dampers (device + human). |
| `run_exo_cl_pasividad.m` | Two conditions with the passivity constraint (interface cannot generate energy). |
| `plot_exo_cl_vs_ol.m` | PDFs: closed loop vs open loop vs baselines. |
| `plot_exo_report.m` | PDFs: with control law vs without control law. |
| `plot_torque_components.m` | PDF with the torque components for each (K, B). |
| `plot_pasividad_report.m` | PDFs: passivity vs open loop and vs baselines. |
