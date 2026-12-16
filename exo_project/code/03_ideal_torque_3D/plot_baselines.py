# plot_baselines.py - PDF and CSV comparing the 3 baselines.
import os, glob
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
import scipy.io as sio

# ================= CONFIGURACION =================
res_root  = r'C:\PredSim\exo_project\PredSimResults\test_sebastian_k'
base_root = os.path.join(res_root, 'baselines')
out_dir   = os.path.join(res_root, 'Plots') # O donde prefieras guardarlo

out_pdf = os.path.join(out_dir, 'baselines_resultados.pdf')
out_csv = os.path.join(out_dir, 'baselines_resumen.csv')

# Ajustar masas (kg) de tu modelo para Coste Absoluto (J/m)
mass_noexo = 62.0 
mass_exo   = 68.0 

muscles = ['soleus_r', 'med_gas_r', 'lat_gas_r', 'tib_ant_r', 'vas_med_r', 'rect_fem_r', 'bifemlh_r', 'glut_max1_r']
joints  = ['ankle_angle_r', 'knee_angle_r']

# Definicion de los 3 baselines
BL = [
    {'key': 'without_exo',  'label': 'Sin exo',        'color': 'black', 'style': ':',  'width': 2.4, 'mass': mass_noexo, 'R': None},
    {'key': 'with_exo_off', 'label': 'Exo OFF',        'color': 'gray',  'style': '-',  'width': 2.8, 'mass': mass_exo,   'R': None},
    {'key': 'with_exo_on',  'label': 'Exo ON (Zhang)', 'color': (0.85, 0.1, 0.6), 'style': '--', 'width': 2.4, 'mass': mass_exo,   'R': None}
]

# ================= FUNCIONES LOCALES =================
def load_R(folder):
    if not os.path.isdir(folder): return None
    m = [f for f in glob.glob(os.path.join(folder, '*.mat')) if not f.endswith('exo_diag.mat')]
    if not m: return None
    m_latest = max(m, key=os.path.getmtime)
    try:
        mat = sio.loadmat(m_latest, simplify_cells=True)
        return mat.get('R', None)
    except:
        return None

def get_cot(R):
    try:
        val = R['metabolics']['Bhargava2004']['COT']
        return val[0] if isinstance(val, (list, np.ndarray)) else float(val)
    except:
        return np.nan

def coord_col(R, coord):
    try:
        headers = R['colheaders']
        for k, v in headers.items():
            if isinstance(v, (list, np.ndarray)) and coord in v:
                idx = list(v).index(coord)
                return np.array(R['kinematics']['Qs'])[:, idx]
    except: pass
    return np.array([])

def muscle_a(R, name):
    try:
        idx = list(R['colheaders']['muscles']).index(name)
        return np.array(R['muscles']['a'])[:, idx]
    except: return np.array([])

def rng(q):
    if len(q) == 0: return [np.nan, np.nan]
    return [np.min(q), np.max(q)]

# ================= PRINCIPAL =================
if __name__ == '__main__':
    print("Iniciando script de Python (plot_baselines.py)...")
    os.makedirs(out_dir, exist_ok=True)
    
    # 1. Cargar datos
    for b in BL:
        folder = os.path.join(base_root, b['key'])
        b['R'] = load_R(folder)
        if b['R'] is None:
            print(f"AVISO: No se encontraron resultados para {b['key']} en {folder}")
            
    # 2. Extraer COT Absoluto (J/m)
    cots = []
    for b in BL:
        if b['R'] is not None:
            cots.append(get_cot(b['R']) * b['mass'])
        else:
            cots.append(np.nan)
            
    cot_none, cot_off, cot_on = cots
    
    # Calcular reducciones
    red_none_vs_off = np.nan
    red_on_vs_off   = np.nan
    if not np.isnan(cot_off):
        if not np.isnan(cot_none): red_none_vs_off = 100 * (cot_off - cot_none) / cot_off
        if not np.isnan(cot_on):   red_on_vs_off   = 100 * (cot_off - cot_on) / cot_off

    # 3. Consola y CSV
    print(f"\n{'Baseline':<16} {'COT (J/m)':>12} | {'Reducc vs Exo OFF':>18}")
    print("-" * 50)
    for b, cot_val in zip(BL, cots):
        if not np.isnan(cot_val):
            red_str = "---"
            if b['key'] == 'without_exo' and not np.isnan(red_none_vs_off): red_str = f"{red_none_vs_off:+.2f}%"
            elif b['key'] == 'with_exo_on' and not np.isnan(red_on_vs_off): red_str = f"{red_on_vs_off:+.2f}%"
            elif b['key'] == 'with_exo_off': red_str = "REF"
            print(f"{b['label']:<16} {cot_val:12.4f} | {red_str:>18}")
            
    # Exportar CSV simple
    df = pd.DataFrame({
        'Baseline': [b['label'] for b in BL],
        'COT_Absoluto_Jm': cots,
        'Reduccion_vs_ExoOFF_pct': [red_none_vs_off, 0.0, red_on_vs_off]
    })
    df.to_csv(out_csv, index=False)

    # 4. Generar PDF
    with PdfPages(out_pdf) as pdf:
        # --- PAGINA 1: Coste Metabolico ---
        fig1, ax1 = plt.subplots(figsize=(14/2.54, 12/2.54))
        
        valid_idx = [i for i, c in enumerate(cots) if not np.isnan(c)]
        v_cots = [cots[i] for i in valid_idx]
        v_labs = [BL[i]['label'] for i in valid_idx]
        v_cols = [BL[i]['color'] for i in valid_idx]
        
        if v_cots:
            bars = ax1.bar(range(len(v_cots)), v_cots, color=v_cols, width=0.6)
            for i, idx in enumerate(valid_idx):
                if BL[idx]['key'] == 'without_exo' and not np.isnan(red_none_vs_off):
                    ax1.text(i, v_cots[i], f"{red_none_vs_off:+.1f}%", ha='center', va='bottom', fontweight='bold')
                elif BL[idx]['key'] == 'with_exo_on' and not np.isnan(red_on_vs_off):
                    ax1.text(i, v_cots[i], f"{red_on_vs_off:+.1f}%", ha='center', va='bottom', fontweight='bold')
                    
            ax1.set_xticks(range(len(v_cots)))
            ax1.set_xticklabels(v_labs)
            ax1.set_ylabel('Coste metabolico absoluto [J/m]')
            ax1.set_ylim(0, max(v_cots)*1.2)
            ax1.grid(True, linestyle='--', alpha=0.5, axis='y')
            ax1.set_title('Coste Metabolico: Comparacion de Baselines')
            
        plt.tight_layout()
        pdf.savefig(fig1)
        plt.close(fig1)

        # --- PAGINA 2: Curvas de Activacion Muscular ---
        fig2, axes2 = plt.subplots(2, 4, figsize=(32/2.54, 16/2.54))
        for ax, m_name in zip(axes2.flatten(), muscles):
            for b in BL:
                if b['R'] is None: continue
                a = muscle_a(b['R'], m_name)
                if len(a) > 0:
                    ax.plot(np.linspace(0, 100, len(a)), a, color=b['color'], linestyle=b['style'], linewidth=b['width'], label=b['label'])
            ax.set_title(m_name)
            ax.set_xlabel('Ciclo [%]')
            ax.set_ylabel('Activacion')
            ax.grid(True, ls='--', alpha=0.5)
            if m_name == muscles[0]: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig2)
        plt.close(fig2)

        # --- PAGINA 3: Cinematica ---
        fig3, axes3 = plt.subplots(1, 2, figsize=(24/2.54, 10/2.54))
        for ax, j_name in zip(axes3, joints):
            for b in BL:
                if b['R'] is None: continue
                q = coord_col(b['R'], j_name)
                if len(q) > 0:
                    ax.plot(np.linspace(0, 100, len(q)), q, color=b['color'], linestyle=b['style'], linewidth=b['width'], label=b['label'])
            ax.set_title(j_name)
            ax.set_xlabel('Ciclo [%]')
            ax.set_ylabel('Angulo [deg]')
            ax.grid(True, ls='--', alpha=0.5)
            if j_name == joints[0]: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig3)
        plt.close(fig3)

    print(f"\nPDF guardado exitosamente: {out_pdf}")
    print(f"CSV guardado exitosamente: {out_csv}")