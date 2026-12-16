# Timoshenko interface inside PredSim

**Week 11.** Soft tissue as a Timoshenko beam, coupled inside the optimal control problem. Cases D (aligned) and E (misaligned 20 mm / 10 mm).

| File | What it does |
|---|---|
| `exoInterfaceParams.m` | Tissue and geometry parameters. |
| `timoshenkoInterface.m` | Tissue forces (Timoshenko beam) between leg and exo. |
| `buildExoInterfaceFunction.m` | CasADi function: solves the exo equilibrium and returns the loads on the person. |
| `ankleExoTimoshenko.m` | PredSim exo: applies the cuff and foot-plate loads. |
| `test_exoInterface.m` | 9 tests of the model. Run before PredSim. |
| `run_SO2_timoshenko.m` | Runs cases D (aligned) and E (misaligned). |
| `compare_SO2_timoshenko.m` | Compares D and E with SO2 (cost and cuff loads). |
| `reporte_SO2_timoshenko.m` | Figures of the Timoshenko vs SO2 report. |
| `figuras_horizontal.m` | Landscape PDF with figures only (free-body diagram and forces). |
| `DCL_exo_tobillo.png` | Free-body diagram of the exo (also as .svg). |

Run `test_exoInterface.m` first (9 checks), then `run_SO2_timoshenko.m`, then `compare_SO2_timoshenko.m`.
