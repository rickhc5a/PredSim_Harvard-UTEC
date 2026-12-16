# plot_sweepK.py - Python version of plot_sweepK.
import os, glob
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
import scipy.io as sio

# ================= CONFIGURACION =================
# PIP REQUIREMENTS: pip install numpy pandas matplotlib scipy

res_root  = r'C:\PredSim\exo_project\PredSimResults\test_sebastian_k'
base_root = os.path.join(res_root, 'baselines')
sweep_dir = os.path.join(res_root, 'sweepK')
K_list    = [10, 30, 150, 600, 2000]
names     = [f"k{i+1}" for i in range(len(K_list))]

muscles       = ['soleus_r','med_gas_r','lat_gas_r','tib_ant_r','vas_med_r','rect_fem_r','bifemlh_r','glut_max1_r']
curve_muscles = ['soleus_r','med_gas_r','tib_ant_r','vas_med_r']
ankle = 'ankle_angle_r'
knee  = 'knee_angle_r'

out_pdf = os.path.join(sweep_dir, 'sweepK_resultados.pdf')
out_csv = os.path.join(sweep_dir, 'sweepK_resumen.csv')

# Ajustar masas (kg)
mass_noexo = 62.0 
mass_exo   = 68.0 

# ================= FUNCIONES LOCALES =================
def load_R(folder):
    if not os.path.isdir(folder): return None
    m = [f for f in glob.glob(os.path.join(folder, '*.mat')) if not f.endswith('exo_diag.mat')]
    if not m:
        print(f"   (sin resultados en {folder})")
        return None
    m_latest = max(m, key=os.path.getmtime)
    try:
        mat = sio.loadmat(m_latest, simplify_cells=True)
        return mat.get('R', None)
    except Exception as e:
        print(f"Error cargando {m_latest}: {e}")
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

def act_change(ab, ae):
    if len(ab) == 0 or len(ae) == 0: return np.nan, np.nan
    mb, me = np.mean(ab), np.mean(ae)
    pb, pe = np.max(ab), np.max(ae)
    return 100*(me - mb)/mb, 100*(pe - pb)/pb

def draw_curves(ax, getf, BL, R_cases, ok, cols, labels):
    for b in BL:
        if b['R'] is None: continue
        y = getf(b['R'])
        if len(y) == 0: continue
        ax.plot(np.linspace(0, 100, len(y)), y, color=b['color'], linestyle=b['style'], linewidth=b['width'], label=b['label'])
    for idx in ok:
        y = getf(R_cases[idx])
        if len(y) == 0: continue
        ax.plot(np.linspace(0, 100, len(y)), y, color=cols[idx], linewidth=1.6, label=labels[idx])

# ================= PRINCIPAL =================
if __name__ == '__main__':
    print("Iniciando script de Python (plot_sweepK.py)...")
    
    BL = [
        {'key': 'without_exo', 'label': 'Sin exo', 'color': (0,0,0), 'style': ':', 'width': 2.4, 'R': None},
        {'key': 'with_exo_off', 'label': 'Exo OFF', 'color': (0.55,0.55,0.55), 'style': '-', 'width': 2.8, 'R': None},
        {'key': 'with_exo_on', 'label': 'Exo ON (Zhang)', 'color': (0.85,0.1,0.6), 'style': '--', 'width': 2.4, 'R': None}
    ]
    for b in BL: b['R'] = load_R(os.path.join(base_root, b['key']))
    
    if BL[1]['R'] is None:
        print(f"\nAVISO: No encontre el baseline with_exo_off en {base_root}, pero continuo.\n")
    
    iNone, iOff, iOn = 0, 1, 2
    
    R_cases = [load_R(os.path.join(sweep_dir, name)) for name in names]
    ok = [i for i, r in enumerate(R_cases) if r is not None]
    if not ok: raise RuntimeError(f"Ningun caso del barrido tiene resultados en {sweep_dir}")
    nOK = len(ok)
    
    cmap = plt.get_cmap('viridis')
    cols = [cmap(i/(len(K_list))) for i in range(len(K_list))]
    
    # COT absolutos (J/m)
    cot_bl = np.full(3, np.nan)
    if BL[0]['R'] is not None: cot_bl[0] = get_cot(BL[0]['R']) * mass_noexo
    if BL[1]['R'] is not None: cot_bl[1] = get_cot(BL[1]['R']) * mass_exo
    if BL[2]['R'] is not None: cot_bl[2] = get_cot(BL[2]['R']) * mass_exo
    
    cot = np.full(len(K_list), np.nan)
    # NUEVO: las reducciones principales ahora se calculan contra Sin exo (iNone)
    redNone, redOff, redOn = np.full(len(K_list), np.nan), np.full(len(K_list), np.nan), np.full(len(K_list), np.nan)
    
    for i in ok:
        cot[i] = get_cot(R_cases[i]) * mass_exo
        if not np.isnan(cot_bl[iNone]): redNone[i] = 100*(cot_bl[iNone] - cot[i])/cot_bl[iNone]
        if not np.isnan(cot_bl[iOff]):  redOff[i]  = 100*(cot_bl[iOff]  - cot[i])/cot_bl[iOff]
        if not np.isnan(cot_bl[iOn]):   redOn[i]   = 100*(cot_bl[iOn]   - cot[i])/cot_bl[iOn]
        
    # Lineas de referencia (contra Sin exo)
    refOff, refOn = np.nan, np.nan
    if not np.isnan(cot_bl[iNone]) and not np.isnan(cot_bl[iOff]): refOff = 100*(cot_bl[iNone] - cot_bl[iOff])/cot_bl[iNone]
    if not np.isnan(cot_bl[iNone]) and not np.isnan(cot_bl[iOn]):  refOn  = 100*(cot_bl[iNone] - cot_bl[iOn])/cot_bl[iNone]
    
    nM = len(muscles)
    dMean, dPeak = np.full((nM, len(K_list), 3), np.nan), np.full((nM, len(K_list), 3), np.nan)
    
    for m_idx, m_name in enumerate(muscles):
        for i in ok:
            ae = muscle_a(R_cases[i], m_name)
            for b in range(3):
                if BL[b]['R'] is not None:
                    dMean[m_idx, i, b], dPeak[m_idx, i, b] = act_change(muscle_a(BL[b]['R'], m_name), ae)
    
    aR, kR = np.full((len(K_list), 2), np.nan), np.full((len(K_list), 2), np.nan)
    for i in ok:
        aR[i, :] = rng(coord_col(R_cases[i], ankle))
        kR[i, :] = rng(coord_col(R_cases[i], knee))
        
    # ================= TABLA CSV =================
    import warnings
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        df = pd.DataFrame({
            'K': [K_list[i] for i in ok],
            'COT_Absoluto': [cot[i] for i in ok],
            'Red_vs_SinExo_pct': [redNone[i] for i in ok],
            'Red_vs_ExoOFF_pct': [redOff[i] for i in ok],
            'Red_vs_ExoON_pct': [redOn[i] for i in ok],
            'tobillo_min_deg': [aR[i,0] for i in ok],
            'tobillo_max_deg': [aR[i,1] for i in ok],
            'rodilla_min_deg': [kR[i,0] for i in ok],
            'rodilla_max_deg': [kR[i,1] for i in ok]
        })
        for m_idx, m_name in enumerate(muscles):
            df[f'dMediaSin_{m_name}'] = [dMean[m_idx, i, iNone] for i in ok]
            df[f'dMediaOFF_{m_name}'] = [dMean[m_idx, i, iOff] for i in ok]
        
        os.makedirs(sweep_dir, exist_ok=True)
        df.to_csv(out_csv, index=False)
        print(f"CSV guardado en: {out_csv}")
    
    # ================= PDF =================
    with PdfPages(out_pdf) as pdf:
        # PAGINA 1
        fig1, axes1 = plt.subplots(1, 2, figsize=(28/2.54, 12/2.54))
        ax1, ax2 = axes1
        
        vals, lab, cdat = [], [], []
        for b in range(3):
            if not np.isnan(cot_bl[b]):
                vals.append(cot_bl[b]); lab.append(BL[b]['label']); cdat.append(BL[b]['color'])
        nb = len(vals)
        for i in ok:
            vals.append(cot[i]); lab.append(f"K={K_list[i]}"); cdat.append(cols[i])
            
        if vals:
            bars = ax1.bar(range(len(vals)), vals, color=cdat)
            for j in range(nOK):
                val = vals[nb+j]
                ax1.text(nb+j, val, f"{redNone[ok[j]]:+.1f}%", ha='center', va='bottom', fontsize=9)
            ax1.set_xticks(range(len(vals)))
            ax1.set_xticklabels(lab, rotation=35, ha='right')
            ax1.set_ylabel('Coste metabolico absoluto [J/m]')
            ax1.set_ylim(0, max(vals)*1.15)
            ax1.grid(True, linestyle='--', alpha=0.6)
        ax1.set_title('COT por caso (% sobre barras = reduccion vs Sin exo)')
        
        ax2.plot([K_list[i] for i in ok], [redNone[i] for i in ok], 'ko-', lw=2, markerfacecolor='k')
        if not np.isnan(cot_bl[iNone]):
            ax2.axhline(0, color=BL[iNone]['color'], lw=1.5, ls=':', label='Sin exo (referencia)')
        if not np.isnan(refOff):
            ax2.axhline(refOff, color=BL[iOff]['color'], lw=1.5, ls='-', label='Exo OFF')
        if not np.isnan(refOn):
            ax2.axhline(refOn, color=BL[iOn]['color'], lw=1.5, ls='--', label='Exo ON (Zhang)')
        
        ax2.set_xscale('log')
        ax2.set_xlabel('Rigidez de la interfaz K [N m/rad]')
        ax2.set_ylabel('Reduccion del COT vs Sin exo [%]')
        ax2.set_title('Sensibilidad a K (lineas = baselines)')
        ax2.grid(True, linestyle='--', alpha=0.6)
        ax2.legend()
        
        plt.tight_layout()
        pdf.savefig(fig1)
        plt.close(fig1)
        
        # PAGINA 2
        fig2, axes2 = plt.subplots(2, 2, figsize=(30/2.54, 20/2.54))
        panels = [
            (dMean[:,:,iNone], 'Activacion MEDIA: cambio vs Sin exo [%]'),
            (dMean[:,:,iOff],  'Activacion MEDIA: cambio vs Exo OFF [%]'),
            (dPeak[:,:,iNone], 'Activacion PICO: cambio vs Sin exo [%]'),
            (dPeak[:,:,iOff],  'Activacion PICO: cambio vs Exo OFF [%]')
        ]
        mc = plt.get_cmap('tab10').colors
        for p, (ax, (data, title)) in enumerate(zip(axes2.flatten(), panels)):
            for m_idx in range(nM):
                ax.plot([K_list[i] for i in ok], [data[m_idx, i] for i in ok], 'o-', color=mc[m_idx%len(mc)], lw=1.8, label=muscles[m_idx])
            ax.set_xscale('log')
            ax.axhline(0, color='gray')
            ax.set_xlabel('Rigidez K')
            ax.set_ylabel('Cambio [%]')
            ax.set_title(title)
            ax.grid(True, linestyle='--', alpha=0.6)
            if p == 0: ax.legend(loc='center left', bbox_to_anchor=(1, 0.5), fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig2)
        plt.close(fig2)
        
        # PAGINA 3
        fig3, axes3 = plt.subplots(2, 2, figsize=(30/2.54, 20/2.54))
        for s, (ax, c_musc) in enumerate(zip(axes3.flatten(), curve_muscles)):
            getf = lambda Rr: muscle_a(Rr, c_musc)
            draw_curves(ax, getf, BL, R_cases, ok, cols, [f"K={k}" for k in K_list])
            ax.set_xlabel('Ciclo de marcha [%]')
            ax.set_ylabel('Activacion muscular [-]')
            ax.set_title(c_musc)
            ax.grid(True, linestyle='--', alpha=0.6)
            if s == 0: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig3)
        plt.close(fig3)
        
        # PAGINA 4
        fig4, axes4 = plt.subplots(1, 2, figsize=(32/2.54, 12/2.54))
        joints = [ankle, knee]
        j_titles = ['Tobillo (ankle_angle_r)', 'Rodilla (knee_angle_r)']
        for s, ax in enumerate(axes4):
            getf = lambda Rr: coord_col(Rr, joints[s])
            draw_curves(ax, getf, BL, R_cases, ok, cols, [f"K={k}" for k in K_list])
            ax.set_xlabel('Ciclo de marcha [%]')
            ax.set_ylabel(joints[s] + ' [deg]')
            ax.set_title(j_titles[s])
            ax.grid(True, linestyle='--', alpha=0.6)
            if s == 0: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig4)
        plt.close(fig4)
        
    print(f"PDF guardado en: {out_pdf}")
