# Browning et al. (2007) mass loads

**Week 3.** Adds masses (hollow cylinders at the segment COM) to foot, shank, thigh and waist and runs the 10 conditions of the paper.

| File | What it does |
|---|---|
| `add_mass_load.py` | Adds a hollow-cylinder mass at the COM of a segment and writes its mesh. |
| `make_all_conditions.py` | Builds the 10 Browning 2007 models, one folder each. |
| `check_model.py` | Loads an .osim file to check that OpenSim accepts it. |
| `run_browning2007_batch.m` | Runs PredSim for all Browning 2007 conditions. |
| `plot_joints_browning2007.py` | Kinematics PDFs per loaded segment (foot, shank, thigh, waist). |
