# describe_files.py - Single source for the one-line description of every file.
# Writes that line at the top of each .m/.py file and builds the README.md of each folder.
# Usage: python describe_files.py   (run from exo_project/code)
import pathlib

FOLDERS = {
 '01_gait1018_2D': ('2D model (gait1018) with the exo', 'Weeks 1-3',
   'Baseline gait1018 (SO1), the four conditions SO1-SO4, and the exo of Patrick (CAD mass and inertia) '
   'added to the 2D model.\nModels: `exo_project/Subjects/gait1018_exo` (in git; `crear_gait1018_exo.m` rebuilds it). '
   'Results are written to `exo_project/PredSimResults/` (SO1 baseline: `PredSimResults/gait1018/`).'),
 '02_browning2007_loads': ('Browning et al. (2007) mass loads', 'Week 3',
   'Adds masses (hollow cylinders at the segment COM) to foot, shank, thigh and waist and runs the '
   '10 conditions of the paper.'),
 '03_ideal_torque_3D': ('Ideal exo torque (3D model)', 'Weeks 6-7',
   'Falisse_et_al_2022_exo model with the Zhang 2017 torque profile applied as an ideal ankle moment. '
   'Baselines, homotopy and sweeps of peak torque and peak time.'),
 '04_spring_damper_interface': ('Interface as a spring-damper (K, B)', 'Weeks 6-7',
   'Soft tissue between exo and leg as a torsional spring-damper. K sweeps and the 3 x 3 K-B matrix (open loop).'),
 '05_closed_loop_passivity': ('Closed loop and passivity', 'Week 8',
   'Torque correction from the ankle state, and a constraint so the interface cannot generate energy.\n'
   'Requires patching `C:\\PredSim\\OCP\\OCP_formulation.m` with `patch_predsim_exo_cl.m`.'),
 '06_cuff_forces': ('Cuff forces (first attempt)', 'Week 9',
   'The exo is attached to the leg only through the cuff (forces). The simulation did not converge.\n'
   'Uses `C:\\PredSim\\WearableDevices\\exoCuffSpringDamper.m`. Figures go to `results_by_week/week_09_cuff_forces/`.'),
 '07_interface_2D': ('2D exo-leg interface model', 'Week 10',
   'From ideal joint torque to cuff forces (normal and shear) with hinge misalignment (dx, dz) and tissue '
   'stiffness/damping (k, b). Gait is still 3D in PredSim; the interface is solved in the local sagittal '
   'plane of the tibia.'),
 '08_timoshenko_interface': ('Timoshenko interface inside PredSim', 'Week 11',
   'Soft tissue as a Timoshenko beam, coupled inside the optimal control problem. '
   'Cases D (aligned) and E (misaligned 20 mm / 10 mm).'),
 '_archive': ('Old versions', '-', 'Not used. Kept only for reference.'),
}

D = {
 # 01
 '01_gait1018_2D/SO1_noexo.m': 'SO1: baseline gait1018 without exo (quasi-random initial guess).',
 '01_gait1018_2D/run_condition.m': 'Runs SO1-SO4 by changing one variable (model with/without exo mass, with/without torque).',
 '01_gait1018_2D/run_exo_patrick.m': 'SO4 with the exo of Patrick (CAD mass) and the Zhang 2017 torque.',
 '01_gait1018_2D/run_exo_patrick_batch.m': 'SO4 for several peak torques (Mp = 0, 0.17, 0.34, 0.68 Nm/kg).',
 '01_gait1018_2D/agregar_exo.m': 'Adds the exo (shank + foot parts) to gait1018 with the CAD mass.',
 '01_gait1018_2D/agregar_exo_v2.m': 'Version 2 of agregar_exo (geometry adjustments).',
 '01_gait1018_2D/agregar_exo_masa_inerciaFull.m': 'Same as agregar_exo but with the full CAD inertia tensor.',
 '01_gait1018_2D/crear_gait1018_exo.m': 'Builds gait1018_exo.osim using the STL meshes of the exo.',
 '01_gait1018_2D/Joints_compare.m': 'Joint kinematics: SO1 vs SO3 vs SO4.',
 '01_gait1018_2D/Joints_patrick_compare.m': 'Joint kinematics: baseline vs exo of Patrick.',
 '01_gait1018_2D/plot_patrick_vs_baseline.py': 'PDF/SVG of the main joint angles: baseline vs exo of Patrick.',
 '01_gait1018_2D/plot_all_joints_patrick_vs_baseline.py': 'Multi-page PDF with all coordinates: baseline vs exo of Patrick.',
 '01_gait1018_2D/plot_all_joints_batch.py': 'Multi-page PDF with all coordinates: baseline vs the Mp batch.',
 # 02
 '02_browning2007_loads/add_mass_load.py': 'Adds a hollow-cylinder mass at the COM of a segment and writes its mesh.',
 '02_browning2007_loads/make_all_conditions.py': 'Builds the 10 Browning 2007 models, one folder each.',
 '02_browning2007_loads/check_model.py': 'Loads an .osim file to check that OpenSim accepts it.',
 '02_browning2007_loads/run_browning2007_batch.m': 'Runs PredSim for all Browning 2007 conditions.',
 '02_browning2007_loads/plot_joints_browning2007.py': 'Kinematics PDFs per loaded segment (foot, shank, thigh, waist).',
 # 03
 '03_ideal_torque_3D/run_baselines.m': 'Runs the 3 baselines: no exo, exo off (mass only) and exo on (Zhang).',
 '03_ideal_torque_3D/homotopy.m': 'Raises the exo torque in steps (Mp 0.15 -> 0.35 -> 0.55) so it converges.',
 '03_ideal_torque_3D/run_exo_direct.m': 'Exo run without homotopy, starting from the no-exo solution.',
 '03_ideal_torque_3D/run_exo_controls.m': 'Control cases: separates the effect of exo mass from the effect of torque.',
 '03_ideal_torque_3D/run_exo_PC.m': 'Runs with the Poggensee & Collins parameters (Mp = 0.68 Nm/kg).',
 '03_ideal_torque_3D/run_exo_sweep.m': 'Sweep of peak torque (Mp) and peak time.',
 '03_ideal_torque_3D/run_exo_continue.m': 'Continues the Mp sweep up to 1.00 and 1.15.',
 '03_ideal_torque_3D/ankleExoZhang2017_shift.m': 'PredSim exo: Zhang 2017 torque profile with corrected phase.',
 '03_ideal_torque_3D/figuras_master.m': 'A4 PDF with controls, PC parameters, sweep and continuation.',
 '03_ideal_torque_3D/plot_baselines.py': 'PDF and CSV comparing the 3 baselines.',
 '03_ideal_torque_3D/plot_master.py': 'Builds Reporte_1..4 (controls, PC, sweep, continuation).',
 '03_ideal_torque_3D/revisar_grf.py': 'Plots the ground reaction forces of the no-exo baseline.',
 # 04
 '04_spring_damper_interface/ankleExoRotSpring.m': 'PredSim exo with a torsional-spring interface (ankle angle from a reference run).',
 '04_spring_damper_interface/ankleExoSoftTissue.m': 'PredSim exo with a spring-damper interface coupled inside the optimization.',
 '04_spring_damper_interface/ankleExoCustom.m': 'PredSim exo that applies a torque profile from a .mat file (or Zhang).',
 '04_spring_damper_interface/check_exo_function.m': 'Quick test of ankleExoSoftTissue without simulating.',
 '04_spring_damper_interface/run_rot_spring_simple.m': 'Runs no-exo and one case per K (torsional spring). Results only.',
 '04_spring_damper_interface/run_rot_spring_sweep.m': 'Sensitivity to the torsional stiffness K, with plots.',
 '04_spring_damper_interface/run_single_K.m': 'Runs one (K, C) case and compares it with no-exo.',
 '04_spring_damper_interface/run_sweep_K.m': 'Sweep of K (k1..k5) with C = 0.',
 '04_spring_damper_interface/run_matrix_KB.m': '3 x 3 matrix of K and B (9 simulations).',
 '04_spring_damper_interface/run_noexo_and_K.m': 'Runs no-exo and one exo case with the same settings.',
 '04_spring_damper_interface/generar_perfiles_torque_KB.m': 'Builds the 9 filtered torque profiles (K, B) from the Zhang profile.',
 '04_spring_damper_interface/run_varios_torques.m': 'Batch of 9 simulations, one per filtered profile (batch_KB, open loop).',
 '04_spring_damper_interface/plot_compare.m': 'Plots no-exo vs exo (COT and activations).',
 '04_spring_damper_interface/plot_resultados.m': 'PDF of the 9 K x B simulations against the baselines.',
 '04_spring_damper_interface/plot_matrixKB.m': 'Plots of the K x B matrix against the baselines.',
 '04_spring_damper_interface/plot_matrixKB_new.m': 'New version of plot_matrixKB (6-page PDF).',
 '04_spring_damper_interface/plot_matrixKB_new.py': 'Python version of plot_matrixKB_new.',
 '04_spring_damper_interface/plot_sweepK.m': 'Plots of the K sweep against the baselines.',
 '04_spring_damper_interface/plot_sweepK.py': 'Python version of plot_sweepK.',
 '04_spring_damper_interface/Zhang2017_KB_results.csv': 'Data: results of the K-B profiles.',
 '04_spring_damper_interface/Zhang2017_KB_comparison.mat': 'Data: K-B profiles compared with Zhang.',
 # 05
 '05_closed_loop_passivity/patch_predsim_exo_cl.m': 'Adds (or removes) the closed-loop correction in OCP_formulation.m.',
 '05_closed_loop_passivity/run_exo_cl_batch.m': '9 closed-loop simulations with the same K-B profiles, plus a control.',
 '05_closed_loop_passivity/run_exo_cl_cond1.m': 'One condition with two spring-dampers (device + human).',
 '05_closed_loop_passivity/run_exo_cl_pasividad.m': 'Two conditions with the passivity constraint (interface cannot generate energy).',
 '05_closed_loop_passivity/plot_exo_cl_vs_ol.m': 'PDFs: closed loop vs open loop vs baselines.',
 '05_closed_loop_passivity/plot_exo_report.m': 'PDFs: with control law vs without control law.',
 '05_closed_loop_passivity/plot_torque_components.m': 'PDF with the torque components for each (K, B).',
 '05_closed_loop_passivity/plot_pasividad_report.m': 'PDFs: passivity vs open loop and vs baselines.',
 # 06
 '06_cuff_forces/add_exo_ankle_hinge.m': 'Builds the hinge model: the exo is attached to the leg only through the cuff.',
 '06_cuff_forces/make_IG_with_exo.m': 'Builds the initial guess (.mot) including the exo hinge coordinates.',
 '06_cuff_forces/run_exo_cuff_test.m': 'Simulation with the cuff force (exoCuffSpringDamper). Final version.',
 '06_cuff_forces/exo_shank_resorte_amortiguador.m': 'Torque transmitted by a spring-damper with the leg moving (frequency response).',
 # 07
 '07_interface_2D/params_interfaz.m': 'Interface parameters (geometry, k, b). Edit here.',
 '07_interface_2D/interfaz_exo_2d.m': 'Core: solves the interface over the gait cycle (forces, effective torque, power).',
 '07_interface_2D/main_casos.m': 'Runs cases A-E and saves figures and a summary.',
 '07_interface_2D/cargar_trayectorias.m': 'Loads ankle angle and torque (demo, CSV or PredSim result).',
 '07_interface_2D/equilibrio_cuasiestatico.m': 'Solves one (angle, torque) point of the interface.',
 '07_interface_2D/barrido_surrogate.m': 'Sweeps the model and fits a degree-4 polynomial surrogate.',
 '07_interface_2D/evaluar_surrogate.m': 'Evaluates the polynomial surrogate.',
 '07_interface_2D/evaluar_grilla.m': 'Helper: evaluates the model on each row of a grid.',
 '07_interface_2D/exponentes.m': 'Helper: monomial exponents of the polynomial.',
 '07_interface_2D/monomios.m': 'Helper: regression matrix of the polynomial.',
 '07_interface_2D/normalizar.m': 'Helper: scales each column to [-1, 1].',
 '07_interface_2D/fila.m': 'Helper: formats one row of the summary.',
 '07_interface_2D/dibujar_esquema.m': 'Draws tibia, foot, exo, cuff and forces at one instant.',
 '07_interface_2D/analisis_presentacion.m': 'Stiffness x misalignment maps and smoothness check.',
 '07_interface_2D/figura_abstract.m': 'Abstract figure 1 (sketch + shear force with zero torque).',
 '07_interface_2D/ver_geometria_stl.m': 'Shows the exo STL files to pick hinge and cuff points with clicks.',
 '07_interface_2D/fuerzas_interfaz_predsim.m': 'Interface forces in CasADi-compatible form (level 3b).',
 '07_interface_2D/residuo_3b.m': 'Generalized forces on the interface coordinates (level 3b).',
 '07_interface_2D/validar_3b_vs_nivel2.m': 'Checks that the 3b formulation reproduces the 2D model.',
 '07_interface_2D/modelo_osim/crear_modelo_interfaz.py': 'Builds the .osim with 3 interface DOFs per leg.',
 '07_interface_2D/predsim/run_interfaz_fuerzas.m': 'Runs PredSim with the torque that reaches the ankle through the cuff (dx = 0 and 2 cm).',
 '07_interface_2D/predsim/preparar_perfil_Mef.m': 'Computes the effective cuff torque and prepares the PredSim initial guess.',
 '07_interface_2D/predsim/ankleExoPerfilMef.m': 'PredSim exo that applies the effective torque computed with the interface.',
 '07_interface_2D/predsim/figuras_casos_predsim.m': 'Runs cases A-E with the real PredSim gait.',
 '07_interface_2D/predsim/figuras_comparativas.m': 'Figures and table: no exo / exo off / ideal exo / exo with interface.',
 '07_interface_2D/predsim/analisis_reunion.m': 'Meeting analysis: Gil parameters, quasi-static validity, dx sweep.',
 # 08
 '08_timoshenko_interface/exoInterfaceParams.m': 'Tissue and geometry parameters.',
 '08_timoshenko_interface/timoshenkoInterface.m': 'Tissue forces (Timoshenko beam) between leg and exo.',
 '08_timoshenko_interface/buildExoInterfaceFunction.m': 'CasADi function: solves the exo equilibrium and returns the loads on the person.',
 '08_timoshenko_interface/ankleExoTimoshenko.m': 'PredSim exo: applies the cuff and foot-plate loads.',
 '08_timoshenko_interface/test_exoInterface.m': '9 tests of the model. Run before PredSim.',
 '08_timoshenko_interface/run_SO2_timoshenko.m': 'Runs cases D (aligned) and E (misaligned).',
 '08_timoshenko_interface/compare_SO2_timoshenko.m': 'Compares D and E with SO2 (cost and cuff loads).',
 '08_timoshenko_interface/reporte_SO2_timoshenko.m': 'Figures of the Timoshenko vs SO2 report.',
 '08_timoshenko_interface/figuras_horizontal.m': 'Landscape PDF with figures only (free-body diagram and forces).',
 # archive
 '_archive/SO2_ideal_exo_predsim_example.m': 'Copy of the PredSim ankle-exo example (reference for SO2).',
 '_archive/run_exo_cuff_test_v1.m': 'Version 1 of run_exo_cuff_test (exo welded to the leg).',
 '_archive/run_exo_cuff_test_v2a.m': 'Intermediate version of run_exo_cuff_test.',
 '_archive/run_exo_cuff_test_v2b.m': 'Intermediate version of run_exo_cuff_test.',
 '_archive/plot_baselines_v0.py': 'Older version of plot_baselines.py.',
 '_archive/borrador_ankleExoCustom.m': 'Unfinished draft of ankleExoCustom (do not run).',
 '_archive/ankleExoZhang2017_shift_v0.txt': 'Old copy of ankleExoZhang2017_shift.',
}

# Extra README text after the file table (folders with more to explain).
EXTRA = {
 '07_interface_2D': r'''
Folders: `modelo_osim/` (model with interface DOFs), `predsim/` (PredSim runs with the cuff-corrected torque).

Outputs go to `results_by_week/week_10_interface_2D/`: `figuras_modelo_2D/` (scripts in this folder; change
`fig_dir` before running to write elsewhere), `figuras/` (scripts in `predsim/`) and `presentacion/` (December 4 slides).

## How to run

```matlab
% 1) Real geometry (with the STL files in the folder)
ver_geometria_stl          % copy P.d and P.c into params_interfaz.m

% 2) Cases with your trajectories
fuente = 'C:\PredSim\exo_project\PredSimResults\...\result.mat';
opciones_carga = {'tau', tau_exo_vector};   % exo torque from the ideal run (same length)
main_casos

% 3) Surrogate
barrido_surrogate
```

With `fuente = 'demo'` it runs with typical approximate profiles (**not results**, only a pipeline test).

## Model

Tibia frame, origin at the ankle A: x = anterior (normal), y = along the shank (shear).
Dorsiflexion +, exo torque + = plantarflexion.

```
O(θ)  = R(θ)·d                         exo hinge (footplate welded to the foot), d = [dx; dz]
Ce    = O + R(φ)·(c − d)               cuff point on the exo shank bar (massless)
Δ     = Ce − c = [u_n; u_t]            tissue deformation (u_t = migration along the shank)
F_e   = −K·Δ − B·Δ̇,  M_e = −kφ·φ − bφ·φ̇
0     = τ + (Ce − O) × F_e + M_e        exo shank equilibrium  → φ(t)
M_ef  = τ − O × F_e                    effective plantarflexion moment at the human ankle
F_h   = −F_e                           force on the tibia (normal and shear)
```

Checks: with d = 0 and k → ∞, M_ef = τ (validated, zero error). With damping, motor work =
ankle work + dissipated work (validated).

## What the cases show (DEMO data)

- **A. Validation:** aligned → M_ef = τ exactly, for any k.
- **B. τ = 0 with misalignment:** parasitic forces appear. **dx (AP) produces shear/migration**; dz barely does,
  because the exo absorbs it by rotating.
- **C. Torque + estimated misalignment:** M_ef differs from τ by ±8 N·m depending on gait phase.
- **D. Passive exo (spring):** interface compliance **reduces the delivered torque and work** (−25 % with k×0.25).
- **E. Damping:** part of the motor work is dissipated in the tissue.
- **F. Surrogate:** degree-4 polynomial, R² ≈ 0.997 on points outside the grid.

**Note for the metabolic hypothesis:** with ideal torque control, a massless exo and an aligned hinge, the human
receives exactly τ even with a soft interface; the motor pays for the compliance, not the human. The human is
affected through (1) misalignment, (2) exo mass on a soft interface (dynamics) and (3) angle-dependent control
(spring/position). The model must include at least one of these for "the interface raises metabolic cost" to be testable.

## Assumptions and open items

- **Hinge:** uses the common origin of the STL files (dx ≈ 4.5 cm, dz ≈ 4.1 cm), which may only be the CAD origin. **Measure with `ver_geometria_stl.m`.**
- **Cuff:** Lc = 30 cm assumed. **Measure.**
- **k, b:** placeholders. **Replace** with Serrancolí et al. 2019 or other literature values.
- Massless exo shank (quasi-static); footplate rigid to the foot; no friction or permanent strap slip.
- 2D in the sagittal plane of the tibia: the model's `ankle_angle_r` axis is tilted ~11.8° from the exo's mediolateral axis (cos ≈ 0.98); out-of-plane effects are left for a 3D extension.
- Quasi-static surrogate: with b > 0, θ̇ must be added as an input.
''',
 '08_timoshenko_interface': '''
Run `test_exoInterface.m` first (9 checks), then `run_SO2_timoshenko.m`, then `compare_SO2_timoshenko.m`.
`reporte_SO2_timoshenko.m` and `figuras_horizontal.m` write their PDFs to `results_by_week/week_11_timoshenko/`,
where the report source (`reporte_Timoshenko_vs_SO2.tex`) and the free-body diagram (`DCL_exo_tobillo.svg/.png`) also live.
''',
}


def put_intro(path, desc):
    raw = path.read_bytes()
    nl = b'\r\n' if b'\r\n' in raw else b'\n'
    lines = raw.split(nl)
    name = path.name.encode()
    d = desc.encode()
    if path.suffix == '.py':
        intro = b'# ' + name + b' - ' + d
        hit = [k for k in range(min(4, len(lines))) if lines[k].startswith(b'# ' + name + b' - ')]
        if hit:
            lines[hit[0]] = intro
        else:
            k = 0                         # keep shebang / coding lines first
            while k < len(lines) and (lines[k].startswith(b'#!') or b'coding' in lines[k][:25]):
                k += 1
            lines.insert(k, intro)
    else:  # .m
        i = 0
        while i < len(lines) and lines[i].strip() == b'':
            i += 1
        stem = name[:-2]
        if i < len(lines) and lines[i].lstrip().startswith(b'function'):
            intro = b'% ' + stem.upper() + b' - ' + d
            sig = lines[i + 1] if i + 1 < len(lines) else b''
            if sig.startswith(b'% ' + stem.upper() + b' - '):
                lines[i + 1] = intro
            elif sig.upper().startswith(b'% ' + stem.upper()):
                pass                      # already has its own MATLAB help line
            else:
                lines.insert(i + 1, intro)
        else:
            intro = b'%% ' + name + b' - ' + d
            first = lines[i] if i < len(lines) else b''
            is_title = first.startswith(b'%%') and (b'.m' in first or stem.lower() in first.lower())
            if is_title:
                lines[i] = intro          # fixes titles with the wrong name
            else:
                lines.insert(i, intro)
    path.write_bytes(nl.join(lines))


def readme(folder):
    title, weeks, text = FOLDERS[folder]
    rows = [(k.split('/', 1)[1], v) for k, v in D.items() if k.split('/')[0] == folder]
    out = [f'# {title}', '', f'**{weeks}.** {text}', '', '| File | What it does |', '|---|---|']
    out += [f'| `{a}` | {b} |' for a, b in rows]
    return '\n'.join(out) + '\n' + EXTRA.get(folder, '')


if __name__ == '__main__':
    base = pathlib.Path(__file__).parent
    missing = [str(p.relative_to(base)).replace('\\', '/') for p in base.rglob('*')
               if p.suffix in ('.m', '.py') and p.name != 'describe_files.py'
               and str(p.relative_to(base)).replace('\\', '/') not in D]
    if missing:
        print('NO DESCRIPTION:', missing)
    for k, v in D.items():
        p = base / k
        if not p.exists():
            print('MISSING FILE:', k); continue
        if p.suffix in ('.m', '.py'):
            put_intro(p, v)
    for f in FOLDERS:
        (base / f / 'README.md').write_text(readme(f), encoding='utf-8')
    print('done')
