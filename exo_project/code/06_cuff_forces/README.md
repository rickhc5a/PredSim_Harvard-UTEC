# Cuff forces (first attempt)

**Week 9.** The exo is attached to the leg only through the cuff (forces). The simulation did not converge.
Uses `C:\PredSim\WearableDevices\exoCuffSpringDamper.m`. Figures go to `results_by_week/week_09_cuff_forces/`.

| File | What it does |
|---|---|
| `add_exo_ankle_hinge.m` | Builds the hinge model: the exo is attached to the leg only through the cuff. |
| `make_IG_with_exo.m` | Builds the initial guess (.mot) including the exo hinge coordinates. |
| `run_exo_cuff_test.m` | Simulation with the cuff force (exoCuffSpringDamper). Final version. |
| `exo_shank_resorte_amortiguador.m` | Torque transmitted by a spring-damper with the leg moving (frequency response). |
