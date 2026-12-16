# plot_master.py - Builds Reporte_1..4 (controls, PC, sweep, continuation).
import os, glob
import numpy as np
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
import matplotlib.patches as patches
import scipy.io as sio

try:
    import mat73
    HAS_MAT73 = True
except ImportError:
    HAS_MAT73 = False

# ================= CONFIGURACION =================
res_root = r'C:\PredSim\exo_project\PredSimResults\test_sebastian_k'
out_dir = os.path.join(res_root, 'reportes_pdf')
os.makedirs(out_dir, exist_ok=True)

mass_bio = 62.0

# ================= FUNCIONES LOCALES =================
def load_R(folder):
    if not os.path.isdir(folder): return None
    m = [f for f in glob.glob(os.path.join(folder, '*.mat')) if not f.endswith('exo_diag.mat')]
    if not m: return None
    m_latest = max(m, key=os.path.getmtime)
    try:
        try:
            mat = sio.loadmat(m_latest, simplify_cells=True)
            return mat.get('R', None)
        except NotImplementedError:
            if HAS_MAT73:
                mat = mat73.loadmat(m_latest)
                return mat.get('R', None)
            return None
    except: return None

def get_metrics(R):
    res = {'cot': np.nan, 'ta_series': [], 'torque_series': [], 'pct': []}
    if R is None: return res
    try:
        cot_raw = R['metabolics']['Bhargava2004']['COT']
        cot_raw = cot_raw[0] if isinstance(cot_raw, (list, np.ndarray)) else float(cot_raw)
        b_mass = R['misc']['body_mass']
        res['cot'] = cot_raw * (b_mass / mass_bio)
        
        N = len(R['kinematics']['Qs'])
        res['pct'] = np.linspace(0, 100, N)
        
        headers = R['colheaders']['muscles']
        if isinstance(headers, np.ndarray): headers = headers.tolist()
        if 'tib_ant_r' in headers:
            idx = headers.index('tib_ant_r')
            res['ta_series'] = np.array(R['muscles']['a'])[:, idx]
            
        if 'orthosis' in R and 'combined' in R['orthosis']:
            coords = R['colheaders']['coordinates']
            if isinstance(coords, np.ndarray): coords = coords.tolist()
            if 'ankle_angle_r' in coords:
                idx = coords.index('ankle_angle_r')
                res['torque_series'] = -np.array(R['orthosis']['combined']['T_coord'])[:, idx]
    except: pass
    return res

def draw_cover(pdf, title, subtitle, desc1, desc2):
    fig = plt.figure(figsize=(29.7/2.54, 21/2.54))
    ax = fig.add_axes([0,0,1,1])
    ax.axis('off')
    ax.text(0.5, 0.92, title, fontsize=20, weight='bold', ha='center', color=(0.1, 0.2, 0.4))
    ax.text(0.5, 0.86, subtitle, fontsize=14, ha='center', color=(0.4, 0.4, 0.4))
    
    ax.add_patch(patches.Rectangle((0.05, 0.15), 0.42, 0.65, transform=ax.transAxes, 
                  facecolor=(0.94, 0.97, 1), edgecolor=(0.6, 0.75, 0.9), linewidth=1.5, ls='solid'))
    ax.text(0.08, 0.75, '1. CONTEXTO', fontsize=12, weight='bold', color=(0, 0.2, 0.5))
    ax.text(0.08, 0.68, desc1, fontsize=11, va='top')
    
    ax.add_patch(patches.Rectangle((0.53, 0.15), 0.42, 0.65, transform=ax.transAxes, 
                  facecolor=(1, 0.96, 0.93), edgecolor=(0.9, 0.7, 0.4), linewidth=1.5))
    ax.text(0.56, 0.75, '2. DETALLES', fontsize=12, weight='bold', color=(0.6, 0.3, 0))
    ax.text(0.56, 0.68, desc2, fontsize=11, va='top')
    
    pdf.savefig(fig)
    plt.close(fig)

def plot_case(pdf, labels, metrics_list, base_cot, title_main):
    fig, axes = plt.subplots(1, 3, figsize=(29.7/2.54, 12/2.54))
    fig.suptitle(title_main, fontsize=16, weight='bold')
    
    cots = [m['cot'] for m in metrics_list]
    cmap = plt.get_cmap('tab10')
    
    bars = axes[0].bar(labels, cots, color=[cmap(i) for i in range(len(labels))])
    if not np.isnan(base_cot) and base_cot > 0:
        axes[0].axhline(base_cot, color='r', ls='--', label=f'Baseline ({base_cot:.2f})')
    axes[0].set_ylabel('COT Normalizado (J/kg/m)')
    axes[0].tick_params(axis='x', rotation=15)
    for i, bar in enumerate(bars):
        if not np.isnan(cots[i]):
            pct = 100*(cots[i] - base_cot)/base_cot if not np.isnan(base_cot) and base_cot > 0 else 0
            axes[0].text(bar.get_x() + bar.get_width()/2, cots[i], f'{cots[i]:.3f}\n({pct:+.1f}%)', 
                         ha='center', va='bottom', weight='bold', fontsize=10)
    axes[0].legend()
    axes[0].grid(True, ls='--', alpha=0.5)
    
    for i, m in enumerate(metrics_list):
        if len(m['ta_series']) > 0:
            axes[1].plot(m['pct'], m['ta_series'], lw=2.5, color=cmap(i), label=labels[i])
    axes[1].set_title('Activacion Tibialis Ant. (r)')
    axes[1].set_xlabel('Ciclo [%]')
    axes[1].grid(True, ls='--', alpha=0.5)
    axes[1].legend(fontsize=9)
    
    for i, m in enumerate(metrics_list):
        if len(m['torque_series']) > 0:
            axes[2].plot(m['pct'], m['torque_series'], lw=2.5, color=cmap(i), label=labels[i])
    axes[2].set_title('Torque Exoesqueleto [Nm]')
    axes[2].set_xlabel('Ciclo [%]')
    axes[2].grid(True, ls='--', alpha=0.5)
    axes[2].legend(fontsize=9)
    
    plt.tight_layout(rect=[0, 0.03, 1, 0.95])
    pdf.savefig(fig)
    plt.close(fig)

# ================= EJECUCION PRINCIPAL =================
if __name__ == '__main__':
    print("Generando los 4 reportes A4 en formato PDF...")
    
    # 1. CONTROLES
    pdf1 = os.path.join(out_dir, 'Reporte_1_Controls.pdf')
    with PdfPages(pdf1) as pdf:
        desc1 = "- Archivo fuente: run_exo_controls.m\n\n- Analisis de los efectos aislados de la masa\n  y el torque.\n\n- Carpetas evaluadas:\n  * ctrl0_base_noExo\n  * ctrl1_exoModel_noExo\n  * ctrl2_base_withExo"
        desc2 = "- Baseline respectivo: ctrl0_base_noExo\n\n- Normalizacion del COT: 62.0 kg\n\n- Variables observadas:\n  * Coste metabolico (COT)\n  * Cinematica (ankle_angle_r)\n  * Activacion (tib_ant_r)"
        draw_cover(pdf, 'REPORTE 1: EXPERIMENTOS DE CONTROL', 'Aislamiento de la Masa vs. Torque del Exoesqueleto', desc1, desc2)
        
        d_base = os.path.join(res_root, 'controls', 'ctrl0_base_noExo')
        base_m = get_metrics(load_R(d_base))
        
        dirs = [d_base,
                os.path.join(res_root, 'controls', 'ctrl1_exoModel_noExo'),
                os.path.join(res_root, 'controls', 'ctrl2_base_withExo')]
        labels = ['Base (No Exo)', 'ExoModel (Off)', 'Base + Torque']
        plot_case(pdf, labels, [get_metrics(load_R(d)) for d in dirs], base_m['cot'], 'Efecto de Masa e Inercia vs Asistencia Absoluta')
    print(f"Guardado: {pdf1}")

    # 2. PC PARAMS
    pdf2 = os.path.join(out_dir, 'Reporte_2_PC_Params.pdf')
    with PdfPages(pdf2) as pdf:
        desc1 = "- Archivo fuente: run_exo_PC.m\n\n- Analisis del escalado de torque segun parametros\n  de Poggensee & Collins (PC).\n\n- Carpetas evaluadas:\n  * PC_base_half\n  * PC_base_full\n  * PC_exoModel"
        desc2 = "- Baseline respectivo: ctrl0_base_noExo\n\n- Casos intermedios para validar transiciones.\n\n- Comparacion del modelo base asistido vs.\n  modelo con exoesqueleto asistido."
        draw_cover(pdf, 'REPORTE 2: PARAMETROS PC', 'Escalado de Torque (Poggensee & Collins)', desc1, desc2)
        
        dirs = [d_base,
                os.path.join(res_root, 'PC_params', 'PC_base_half'),
                os.path.join(res_root, 'PC_params', 'PC_base_full'),
                os.path.join(res_root, 'PC_params', 'PC_exoModel')]
        labels = ['Base (Ref)', 'PC Half', 'PC Full', 'PC Full (Exo)']
        plot_case(pdf, labels, [get_metrics(load_R(d)) for d in dirs], base_m['cot'], 'Evolucion del COT y Torque con parametros PC')
    print(f"Guardado: {pdf2}")

    # 3. SWEEP
    pdf3 = os.path.join(out_dir, 'Reporte_3_Sweep.pdf')
    with PdfPages(pdf3) as pdf:
        desc1 = "- Archivo fuente: run_exo_sweep.m\n\n- Barrido (Sweep) de parametros del exoesqueleto\n  alrededor de la solucion optima (direct_fix2).\n\n- Sub-analisis:\n  * Sweep de Timing (peak_time)\n  * Sweep de Magnitud (Mp)"
        desc2 = "- Baseline respectivo: baselines/without_exo\n\n- Permite observar la sensibilidad del COT ante\n  cambios de tiempo (47.5% - 54.5%) y magnitud\n  (0.40 - 0.85 Nm/kg)."
        draw_cover(pdf, 'REPORTE 3: BARRIDO DE PARAMETROS (SWEEP)', 'Sensibilidad de Timing y Magnitud de Asistencia', desc1, desc2)
        
        b_dir = os.path.join(res_root, 'baselines', 'without_exo')
        base_s = get_metrics(load_R(b_dir))
        
        # Timing
        d_time = [os.path.join(res_root, 'sweep', 'pk47p5_Mp0p55'),
                  os.path.join(res_root, 'direct_fix2'),
                  os.path.join(res_root, 'sweep', 'pk52p0_Mp0p55'),
                  os.path.join(res_root, 'sweep', 'pk54p5_Mp0p55')]
        l_time = ['pk=47.5', 'pk=49.5 (Ref)', 'pk=52.0', 'pk=54.5']
        plot_case(pdf, l_time, [get_metrics(load_R(d)) for d in d_time], base_s['cot'], 'Sweep de Timing (Mp = 0.55 fijo)')
        
        # Magnitud
        d_mag = [os.path.join(res_root, 'sweep', 'pk49p5_Mp0p40'),
                 os.path.join(res_root, 'direct_fix2'),
                 os.path.join(res_root, 'sweep', 'pk49p5_Mp0p70'),
                 os.path.join(res_root, 'sweep', 'pk49p5_Mp0p85')]
        l_mag = ['Mp=0.40', 'Mp=0.55 (Ref)', 'Mp=0.70', 'Mp=0.85']
        plot_case(pdf, l_mag, [get_metrics(load_R(d)) for d in d_mag], base_s['cot'], 'Sweep de Magnitud (pk = 49.5 fijo)')
    print(f"Guardado: {pdf3}")

    # 4. CONTINUE
    pdf4 = os.path.join(out_dir, 'Reporte_4_Continue.pdf')
    with PdfPages(pdf4) as pdf:
        desc1 = "- Archivo fuente: run_exo_continue.m\n\n- Continuacion iterativa del barrido de Magnitud\n  a partir de Mp=0.85 hasta Mp=1.15.\n\n- Aprovechamiento de Hot Starts secuenciales."
        desc2 = "- Baseline respectivo: baselines/without_exo\n\n- Permite evaluar el limite de la asistencia\n  (saturacion del beneficio metabolico) al\n  incrementar excesivamente el torque pico."
        draw_cover(pdf, 'REPORTE 4: CONTINUACION (CONTINUE)', 'Saturacion del Beneficio Metabolico a Altas Magnitudes', desc1, desc2)
        
        d_cont = [b_dir,
                  os.path.join(res_root, 'sweep', 'pk49p5_Mp0p85'),
                  os.path.join(res_root, 'continue', 'Mp1p00'),
                  os.path.join(res_root, 'continue', 'Mp1p15')]
        l_cont = ['Base (No Exo)', 'Mp=0.85', 'Mp=1.00', 'Mp=1.15']
        plot_case(pdf, l_cont, [get_metrics(load_R(d)) for d in d_cont], base_s['cot'], 'Continuacion de Magnitud (Mp=0.85 hasta 1.15)')
    print(f"Guardado: {pdf4}")