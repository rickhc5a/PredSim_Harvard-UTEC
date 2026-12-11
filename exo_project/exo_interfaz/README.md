# Interfaz blanda exo–pierna (ankle exo, 2D sagital local)

Modelo para pasar de **torque ideal en la articulación** a **fuerzas de interacción (normal y shear)** en el cuff, con desalineación (dx, dz) y rigidez/amortiguamiento (k, b). La marcha sigue siendo 3D en PredSim; la interfaz se resuelve en el plano sagital local de la tibia.

## Archivos

| Archivo | Qué hace |
|---|---|
| `params_interfaz.m` | Geometría (leída de `Falisse_et_al_2022_exo.osim`), k, b, modo de actuación. **Editar aquí.** |
| `interfaz_exo_2d.m` | Núcleo: resuelve el equilibrio del exo_shank en todo el ciclo → φ, deformación, F_n, F_t, M_ef, potencias. |
| `cargar_trayectorias.m` | Carga θ_tobillo(t) y τ_exo(t): `'demo'`, CSV, o el `.mat` de PredSim (`R.kinematics.Qs`). |
| `main_casos.m` | Casos A–E + esquema → `figuras/*.png` y `figuras/resumen.csv`. |
| `barrido_surrogate.m` | Barre (θ, τ, k, dx, dz), ajusta un polinomio de grado 4 y lo valida → `figuras/surrogate_interfaz.mat`. |
| `evaluar_surrogate.m` | Evalúa el surrogate (mismas operaciones que harías en CasADi). |
| `ver_geometria_stl.m` | (solo MATLAB) Carga las STL en el frame de la tibia y te deja hacer clic en la bisagra y el cuff. |
| `equilibrio_cuasiestatico.m`, `evaluar_grilla.m`, `fila.m`, `normalizar.m`, `exponentes.m`, `monomios.m` | Auxiliares. |

## Cómo correrlo

```matlab
% 1) Geometría real (MATLAB, con las STL en la carpeta)
ver_geometria_stl          % copia P.d y P.c a params_interfaz.m

% 2) Casos con tus trayectorias
fuente = 'C:\PredSim\Results\...\tu_resultado.mat';
opciones_carga = {'tau', tau_exo_vector};   % torque del exo de tu simulación ideal (mismo largo)
main_casos

% 3) Surrogate
barrido_surrogate
```

Con `fuente = 'demo'` corre con perfiles típicos aproximados (**no son resultados**, solo prueban el pipeline).
Si tu versión de PredSim guarda los campos con otros nombres, ajusta la sección PredSim de `cargar_trayectorias.m`.

## Modelo (resumen)

Frame de la tibia, origen en el tobillo A: x = anterior (normal), y = a lo largo del shank (shear). Dorsiflexión +, torque del exo + = plantarflexión.

```
O(θ)  = R(θ)·d                         bisagra del exo (plantilla soldada al pie), d = [dx; dz]
Ce    = O + R(φ)·(c − d)               punto del cuff en el exo_shank (sin masa)
Δ     = Ce − c = [u_n; u_t]            deformación del tejido (u_t = migración a lo largo del shank)
F_e   = −K·Δ − B·Δ̇,  M_e = −kφ·φ − bφ·φ̇
0     = τ + (Ce − O) × F_e + M_e        equilibrio del exo_shank  → φ(t)
M_ef  = τ − O × F_e                    momento efectivo de plantarflexión en el tobillo humano
F_h   = −F_e                           fuerza sobre la tibia (normal y shear)
```

Chequeos: con d = 0 y k → ∞ se obtiene M_ef = τ (validado, error 0); con amortiguamiento, trabajo del motor = trabajo al tobillo + disipado (validado).

## Qué muestran los casos (con datos DEMO; repetir con tus datos)

- **A. Validación:** alineado → M_ef = τ exacto, con cualquier k.
- **B. τ = 0 con desalineación:** aparecen fuerzas parásitas. **dx (AP) genera shear/migración**; dz (proximal–distal) casi no, porque el exo lo absorbe rotando.
- **C. Torque + desalineación estimada:** M_ef difiere de τ en ±8 N·m según la fase de la marcha.
- **D. Exo pasivo (resorte):** la compliance de la interfaz **reduce el torque y el trabajo entregados** (−25 % con k×0.25).
- **E. Amortiguamiento:** parte del trabajo del motor se disipa en el tejido.
- **F. Surrogate:** polinomio de grado 4, R² ≈ 0.997 en puntos fuera de la grilla.

**Lectura importante para la hipótesis metabólica:** con control de torque ideal, exo sin masa y bisagra alineada, el humano recibe exactamente τ aunque la interfaz sea blanda; la compliance la paga el motor, no el humano. El efecto en el humano aparece por (1) desalineación, (2) masa del exo sobre una interfaz blanda (dinámica) y (3) control dependiente del ángulo (resorte/posición). El modelo debe incluir al menos uno de estos tres mecanismos para que la hipótesis "la interfaz sube el costo metabólico" sea comprobable.

## Supuestos y pendientes

- **Bisagra:** se usa el origen común de las STL (dx ≈ 4.5 cm, dz ≈ 4.1 cm), que puede ser solo el origen del CAD. **Medir con `ver_geometria_stl.m`.**
- **Cuff:** Lc = 30 cm supuesto. **Medir.**
- **k, b:** placeholders. **Reemplazar** con los valores de Serrancolí et al. 2019 o de la literatura.
- exo_shank sin masa (cuasiestático); plantilla rígida al pie; sin fricción ni deslizamiento permanente del strap.
- 2D en el plano sagital de la tibia: el eje `ankle_angle_r` del modelo está inclinado ~11.8° respecto al eje mediolateral del exo (cos ≈ 0.98); fuera de plano queda como extensión 3D.
- Surrogate cuasiestático: con b > 0 hay que agregar θ̇ como entrada.
