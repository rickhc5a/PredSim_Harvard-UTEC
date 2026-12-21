# revisar_grf.py - Plots the ground reaction forces of the no-exo baseline.
import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import os

# ==========================================
# 1. RUTA DE TU ARCHIVO
# ==========================================
# Ruta del baseline (Sin exo)
FILE_PATH = r"C:\PredSim\exo_project\PredSimResults\test_sebastian_k\baselines\without_exo\Falisse_et_al_2022_v1.mot"

# Cuando quieras probar el Exo ON, solo cambia la ruta aquí arriba, por ejemplo:
# FILE_PATH = r"C:\PredSim\exo_project\PredSimResults\test_sebastian_k\baselines\with_exo_on\Falisse_et_al_2022_exo_v1.mot"

def load_predsim_data(filepath):
    """Lee archivos .mot o .sto de OpenSim/PredSim saltando el encabezado."""
    if not os.path.exists(filepath):
        raise FileNotFoundError(f"No se encontró el archivo: {filepath}")
    
    skip_lines = 0
    with open(filepath, 'r') as f:
        for line in f:
            skip_lines += 1
            if line.strip() == 'endheader':
                break
    return pd.read_csv(filepath, sep='\t', skiprows=skip_lines)

def find_column(df, possible_names):
    """Busca la columna correcta basada en variaciones comunes de nombres en PredSim."""
    for col in possible_names:
        if col in df.columns:
            return col
    # Búsqueda parcial si no encuentra coincidencia exacta
    for col in df.columns:
        for name in possible_names:
            if name.lower() in col.lower():
                return col
    return None

# Cargar datos
print(f"Cargando archivo: {os.path.basename(FILE_PATH)}...")
df = load_predsim_data(FILE_PATH)

# ==========================================
# 2. IDENTIFICACIÓN DE COLUMNAS
# ==========================================
col_time = find_column(df, ['time'])
col_grf = find_column(df, ['GRF_y_r', 'ground_force_vy_r', 'Fy_r', 'calcn_r_Y'])
col_soleus = find_column(df, ['a_soleus_r', 'soleus_r'])
col_tibant = find_column(df, ['a_tib_ant_r', 'tib_ant_r'])
col_exo = find_column(df, ['exo_torque_r', 'T_exo_r', 'exo_r'])

if not col_grf or not col_soleus:
    print("Columnas disponibles:", df.columns.tolist())
    raise ValueError("No se pudieron encontrar las columnas de GRF o Sóleo. Revisa la lista de arriba.")

# ==========================================
# 3. PROCESAMIENTO Y NORMALIZACIÓN (0-100%)
# ==========================================
time = df[col_time].values
gait_cycle_percent = ((time - time[0]) / (time[-1] - time[0])) * 100

grf = df[col_grf].values
soleus = df[col_soleus].values
tibant = df[col_tibant].values if col_tibant else np.zeros_like(time)
exo_tq = df[col_exo].values if col_exo else np.zeros_like(time)

# Identificar Toe-Off (Umbral de 20 N para considerar despegue del pie)
threshold_grf = 20.0
stance_phase_idx = np.where(grf > threshold_grf)[0]
if len(stance_phase_idx) > 0:
    toe_off_idx = stance_phase_idx[-1]
    toe_off_percent = gait_cycle_percent[toe_off_idx]
else:
    toe_off_percent = 60.0

idx_peak_soleus = np.argmax(soleus)
has_exo = col_exo is not None and np.max(np.abs(exo_tq)) > 0.1

# ==========================================
# 4. IMPRESIÓN DE RESULTADOS
# ==========================================
print("\n=== ANÁLISIS DEL CICLO DE MARCHA ===")
print(f"Toe-Off (Fin de apoyo):     {toe_off_percent:.1f}% del ciclo")
print(f"Pico del Sóleo (Biológico): {gait_cycle_percent[idx_peak_soleus]:.1f}% del ciclo (Activación: {soleus[idx_peak_soleus]:.2f})")

if has_exo:
    idx_peak_exo = np.argmax(exo_tq)
    print("-" * 40)
    print(f"Pico del Exoesqueleto:      {gait_cycle_percent[idx_peak_exo]:.1f}% del ciclo (Torque: {exo_tq[idx_peak_exo]:.2f} Nm)")
    
    if gait_cycle_percent[idx_peak_exo] > toe_off_percent:
        print("⚠️ ALERTA: El exoesqueleto empuja DESPUÉS del despegue (en balanceo).")
    elif abs(gait_cycle_percent[idx_peak_exo] - gait_cycle_percent[idx_peak_soleus]) > 10:
        print("⚠️ ALERTA: Desfase mayor al 10% entre el pico biológico y el exoesqueleto.")
    else:
        print("✅ TIMING: El exoesqueleto está bien sincronizado con la biomecánica.")
else:
    print("-" * 40)
    print("Modo Baseline: No se detectó torque de exoesqueleto en este archivo.")

# ==========================================
# 5. GRAFICACIÓN
# ==========================================
fig, ax1 = plt.subplots(figsize=(10, 6))

# GRF de fondo
ax2 = ax1.twinx()
ax2.fill_between(gait_cycle_percent, 0, grf, color='lightgray', alpha=0.5, label='Fuerza Vertical Suelo')
ax2.set_ylabel('Fuerza de Reacción (N)', color='gray')
ax2.set_ylim(bottom=0)

# Músculos
ln1 = ax1.plot(gait_cycle_percent, soleus, color='red', linewidth=2, label='Sóleo (Activación)')
ln2 = ax1.plot(gait_cycle_percent, tibant, color='blue', linewidth=2, label='Tibial Anterior')

# Exoesqueleto (si existe)
lines = ln1 + ln2
if has_exo:
    exo_tq_norm = exo_tq / np.max(np.abs(exo_tq)) 
    ln3 = ax1.plot(gait_cycle_percent, exo_tq_norm, color='green', linestyle='--', linewidth=3, label='Exo Torque (Normalizado)')
    lines += ln3

ax1.axvline(x=toe_off_percent, color='black', linestyle=':', label='Toe-Off')

ax1.set_xlabel('Ciclo de marcha (%)')
ax1.set_ylabel('Activación Muscular (0-1)')
ax1.set_xlim(0, 100)
ax1.set_ylim(0, 1.1)
ax1.set_title(f'Cinética de Marcha - {os.path.basename(os.path.dirname(FILE_PATH))}')

labels = [l.get_label() for l in lines] + ['Toe-Off']
ax1.legend(lines + [ax1.lines[-1]], labels, loc='upper left')

plt.grid(True, alpha=0.3)
plt.tight_layout()
plt.show()