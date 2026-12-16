# Interface as a spring-damper (K, B)

**Weeks 6-7.** Soft tissue between exo and leg as a torsional spring-damper. K sweeps and the 3 x 3 K-B matrix (open loop).

| File | What it does |
|---|---|
| `ankleExoRotSpring.m` | PredSim exo with a torsional-spring interface (ankle angle from a reference run). |
| `ankleExoSoftTissue.m` | PredSim exo with a spring-damper interface coupled inside the optimization. |
| `ankleExoCustom.m` | PredSim exo that applies a torque profile from a .mat file (or Zhang). |
| `check_exo_function.m` | Quick test of ankleExoSoftTissue without simulating. |
| `run_rot_spring_simple.m` | Runs no-exo and one case per K (torsional spring). Results only. |
| `run_rot_spring_sweep.m` | Sensitivity to the torsional stiffness K, with plots. |
| `run_single_K.m` | Runs one (K, C) case and compares it with no-exo. |
| `run_sweep_K.m` | Sweep of K (k1..k5) with C = 0. |
| `run_matrix_KB.m` | 3 x 3 matrix of K and B (9 simulations). |
| `run_noexo_and_K.m` | Runs no-exo and one exo case with the same settings. |
| `generar_perfiles_torque_KB.m` | Builds the 9 filtered torque profiles (K, B) from the Zhang profile. |
| `run_varios_torques.m` | Batch of 9 simulations, one per filtered profile (batch_KB, open loop). |
| `plot_compare.m` | Plots no-exo vs exo (COT and activations). |
| `plot_resultados.m` | PDF of the 9 K x B simulations against the baselines. |
| `plot_matrixKB.m` | Plots of the K x B matrix against the baselines. |
| `plot_matrixKB_new.m` | New version of plot_matrixKB (6-page PDF). |
| `plot_matrixKB_new.py` | Python version of plot_matrixKB_new. |
| `plot_sweepK.m` | Plots of the K sweep against the baselines. |
| `plot_sweepK.py` | Python version of plot_sweepK. |
| `Zhang2017_KB_results.csv` | Data: results of the K-B profiles. |
| `Zhang2017_KB_comparison.mat` | Data: K-B profiles compared with Zhang. |
