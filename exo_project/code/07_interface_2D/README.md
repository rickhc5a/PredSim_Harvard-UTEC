# 2D exo-leg interface model

**Week 10.** From ideal joint torque to cuff forces (normal and shear) with hinge misalignment (dx, dz) and tissue stiffness/damping (k, b). Gait is still 3D in PredSim; the interface is solved in the local sagittal plane of the tibia.

| File | What it does |
|---|---|
| `params_interfaz.m` | Interface parameters (geometry, k, b). Edit here. |
| `interfaz_exo_2d.m` | Core: solves the interface over the gait cycle (forces, effective torque, power). |
| `main_casos.m` | Runs cases A-E and saves figures and a summary. |
| `cargar_trayectorias.m` | Loads ankle angle and torque (demo, CSV or PredSim result). |
| `equilibrio_cuasiestatico.m` | Solves one (angle, torque) point of the interface. |
| `barrido_surrogate.m` | Sweeps the model and fits a degree-4 polynomial surrogate. |
| `evaluar_surrogate.m` | Evaluates the polynomial surrogate. |
| `evaluar_grilla.m` | Helper: evaluates the model on each row of a grid. |
| `exponentes.m` | Helper: monomial exponents of the polynomial. |
| `monomios.m` | Helper: regression matrix of the polynomial. |
| `normalizar.m` | Helper: scales each column to [-1, 1]. |
| `fila.m` | Helper: formats one row of the summary. |
| `dibujar_esquema.m` | Draws tibia, foot, exo, cuff and forces at one instant. |
| `analisis_presentacion.m` | Stiffness x misalignment maps and smoothness check. |
| `figura_abstract.m` | Abstract figure 1 (sketch + shear force with zero torque). |
| `ver_geometria_stl.m` | Shows the exo STL files to pick hinge and cuff points with clicks. |
| `fuerzas_interfaz_predsim.m` | Interface forces in CasADi-compatible form (level 3b). |
| `residuo_3b.m` | Generalized forces on the interface coordinates (level 3b). |
| `validar_3b_vs_nivel2.m` | Checks that the 3b formulation reproduces the 2D model. |
| `modelo_osim/crear_modelo_interfaz.py` | Builds the .osim with 3 interface DOFs per leg. |
| `predsim/run_interfaz_fuerzas.m` | Runs PredSim with the torque that reaches the ankle through the cuff (dx = 0 and 2 cm). |
| `predsim/preparar_perfil_Mef.m` | Computes the effective cuff torque and prepares the PredSim initial guess. |
| `predsim/ankleExoPerfilMef.m` | PredSim exo that applies the effective torque computed with the interface. |
| `predsim/figuras_casos_predsim.m` | Runs cases A-E with the real PredSim gait. |
| `predsim/figuras_comparativas.m` | Figures and table: no exo / exo off / ideal exo / exo with interface. |
| `predsim/analisis_reunion.m` | Meeting analysis: Gil parameters, quasi-static validity, dx sweep. |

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
