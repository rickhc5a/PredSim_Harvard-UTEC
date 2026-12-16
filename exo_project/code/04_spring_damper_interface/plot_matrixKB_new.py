# plot_matrixKB_new.py - Python version of plot_matrixKB_new.
import os, glob
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages
import matplotlib.patches as patches
import scipy.io as sio

# ================= CONFIGURACION =================
# PIP REQUIREMENTS: pip install numpy pandas matplotlib scipy

res_root = r'C:\PredSim\exo_project\PredSimResults\test_sebastian_k'
base_dir = os.path.join(res_root, 'compare', 'no_exo')
mat_dir  = os.path.join(res_root, 'matrixKB')
K_list   = [30, 150, 2000]
B_list   = [1, 5, 20]
nK, nB   = len(K_list), len(B_list)

heat_muscles = ['soleus_r','med_gas_r','tib_ant_r','vas_med_r']
curve_rows   = ['soleus_r','tib_ant_r']
muscles_raw  = heat_muscles + ['lat_gas_r','rect_fem_r','bifemlh_r','glut_max1_r']
muscles      = list(dict.fromkeys(muscles_raw))
coord        = 'ankle_angle_r'

out_pdf = os.path.join(mat_dir, 'matrixKB_resultados.pdf')
out_csv = os.path.join(mat_dir, 'matrixKB_resumen.csv')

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
    except: return np.nan
    
def coord_col(R, coord):
    try:
        for k, v in R['colheaders'].items():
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

def draw_heat(ax, M, klabels, blabels, ttl, fmt):
    im = ax.imshow(M, cmap='viridis')
    plt.colorbar(im, ax=ax)
    ax.set_xticks(np.arange(len(blabels)))
    ax.set_yticks(np.arange(len(klabels)))
    ax.set_xticklabels(blabels)
    ax.set_yticklabels(klabels)
    ax.set_title(ttl)
    for i in range(M.shape[0]):
        for j in range(M.shape[1]):
            if not np.isnan(M[i,j]):
                ax.text(j, i, fmt.format(M[i,j]), ha="center", va="center", color="w", weight="bold", 
                        bbox=dict(facecolor='black', alpha=0.3, edgecolor='none', pad=1))

# ================= PRINCIPAL =================
if __name__ == '__main__':
    print("Iniciando script de Python (plot_matrixKB_new.py)...")
    Rb = load_R(base_dir)
    if Rb is None:
        print(f"\nAVISO: No encontre el caso base en {base_dir}, pero continuo generando los PDFs de la matriz.\n")
        
    R_cases = [[None]*nB for _ in range(nK)]
    okmask = np.zeros((nK, nB), dtype=bool)
    for i in range(nK):
        for j in range(nB):
            r = load_R(os.path.join(mat_dir, f"k{K_list[i]}_b{B_list[j]}")) # Update to match exactly your file scheme or if it's 1-indexed adapt here
            # Notice MATLAB used k{i}_b{j} 1-indexed. Let's match the loop indexes (1 to n)
            r = load_R(os.path.join(mat_dir, f"k{i+1}_b{j+1}"))
            R_cases[i][j] = r
            if r is not None: okmask[i,j] = True
            
    if not np.any(okmask):
        raise RuntimeError("Ningun caso de la matriz tiene resultados.")
        
    c_base = (0.45, 0.45, 0.45)
    cmap_B = plt.get_cmap('tab10')
    cB = [cmap_B(i) for i in range(nB)]
    
    cot_b, qb = np.nan, np.array([])
    if Rb is not None:
        cot_b = get_cot(Rb) * mass_noexo
        qb = coord_col(Rb, coord)
        
    cot, red, qmin, qmax = np.full((nK,nB), np.nan), np.full((nK,nB), np.nan), np.full((nK,nB), np.nan), np.full((nK,nB), np.nan)
    nM = len(muscles)
    dMean, dPeak = np.full((nM,nK,nB), np.nan), np.full((nM,nK,nB), np.nan)
    
    for i in range(nK):
        for j in range(nB):
            if not okmask[i,j]: continue
            cot[i,j] = get_cot(R_cases[i][j]) * mass_exo
            if not np.isnan(cot_b): red[i,j] = 100*(cot_b - cot[i,j])/cot_b
            q = coord_col(R_cases[i][j], coord)
            if len(q) > 0: qmin[i,j], qmax[i,j] = np.min(q), np.max(q)
            
            for m_idx, m_name in enumerate(muscles):
                if Rb is None: continue
                ab = muscle_a(Rb, m_name)
                ae = muscle_a(R_cases[i][j], m_name)
                if len(ab)==0 or len(ae)==0: continue
                dMean[m_idx, i, j] = 100*(np.mean(ae) - np.mean(ab))/np.mean(ab)
                dPeak[m_idx, i, j] = 100*(np.max(ae) - np.max(ab))/np.max(ab)

    # ================= TABLA CSV =================
    import warnings
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        rows_i, rows_j = np.where(okmask)
        df = pd.DataFrame({
            'K': [K_list[i] for i in rows_i],
            'B': [B_list[j] for j in rows_j],
            'COT_Absoluto': [cot[i,j] for i,j in zip(rows_i, rows_j)],
            'Reduccion_pct': [red[i,j] for i,j in zip(rows_i, rows_j)],
        })
        for m_idx, m_name in enumerate(muscles):
            df[f'dMedia_{m_name}'] = [dMean[m_idx, i, j] for i,j in zip(rows_i, rows_j)]
        
        os.makedirs(mat_dir, exist_ok=True)
        df.to_csv(out_csv, index=False)
        print(f"CSV guardado en: {out_csv}")
        
    klabels = [f"K={k}" for k in K_list]
    blabels = [f"B={b}" for b in B_list]
    
    # ================= PDF =================
    with PdfPages(out_pdf) as pdf:
        # PAGINA 1
        fig0 = plt.figure(figsize=(26/2.54, 14/2.54))
        ax0 = fig0.add_axes([0,0,1,1])
        ax0.axis('off')
        ax0.text(0.5, 0.92, 'CONTEXTO DE LA SIMULACION: INTERFAZ EXO-TOBILLO', 
                 fontsize=15, weight='bold', ha='center', color=(0.1, 0.2, 0.4))
                 
        ax0.add_patch(patches.Rectangle((0.03, 0.08), 0.42, 0.75, transform=ax0.transAxes, 
                      facecolor=(0.94, 0.97, 1), edgecolor=(0.6, 0.75, 0.9), linewidth=1.5, ls='solid'))
        ax0.text(0.06, 0.77, '1. MODELO Y EXOESQUELETO', fontsize=11, weight='bold', color=(0, 0.2, 0.5))
        str_mod = "- Base: Falisse_et_al_2022_exo (3D predictivo).\n\n- Masa e Inercia: Exo YA CARGADO en el modelo.\n    * exo_shank: 2.68 kg\n    * exo_foot: 0.31 kg\n\n- Actuacion: Torque ideal entre Tibia y Calcaneo.\n\n- Interfaz: Resorte (K) - Amortiguador (B) acoplado.\n\n- Asistencia: Perfil biologico de Zhang 2017."
        ax0.text(0.06, 0.42, str_mod, fontsize=9.5, va='center')
        
        ax0.add_patch(patches.Rectangle((0.48, 0.48), 0.48, 0.35, transform=ax0.transAxes, 
                      facecolor=(1, 0.96, 0.93), edgecolor=(0.9, 0.7, 0.4), linewidth=1.5))
        ax0.text(0.51, 0.76, '2. OBJETIVOS', fontsize=11, weight='bold', color=(0.6, 0.3, 0))
        str_obj = "- Analizar sensibilidad (K x B).\n- Cuantificar reduccion del Coste Metabolico.\n- Medir impacto en cinematica y musculos."
        ax0.text(0.51, 0.61, str_obj, fontsize=9.5, va='center')
        
        ax0.add_patch(patches.Rectangle((0.48, 0.08), 0.48, 0.35, transform=ax0.transAxes, 
                      facecolor=(0.93, 0.98, 0.93), edgecolor=(0.5, 0.8, 0.5), linewidth=1.5))
        ax0.text(0.51, 0.36, '3. TRABAJO FUTURO', fontsize=11, weight='bold', color=(0, 0.4, 0))
        str_fut = "- Identificar Sweet Spot.\n- Validar rigidez tolerable por el tejido.\n- Implementar modelo de rigidez no lineal."
        ax0.text(0.51, 0.20, str_fut, fontsize=9.5, va='center')
        pdf.savefig(fig0)
        plt.close(fig0)
        
        # PAGINA 2
        fig1, axes1 = plt.subplots(1, 2, figsize=(26/2.54, 11/2.54))
        draw_heat(axes1[0], red, klabels, blabels, 'Reduccion del COT vs base [%]', '{:+.1f}')
        
        vals = [cot_b] + cot.flatten().tolist()
        if not np.all(np.isnan(vals)):
            bars = axes1[1].bar(range(len(vals)), vals)
            if not np.isnan(cot_b): bars[0].set_color(c_base)
            lab = ['Base']
            cc = 1
            for i in range(nK):
                for j in range(nB):
                    bars[cc].set_color(cB[j])
                    lab.append(f"k{i+1}_b{j+1}")
                    cc += 1
            axes1[1].set_xticks(range(len(vals)))
            axes1[1].set_xticklabels(lab, rotation=45, ha='right')
            axes1[1].set_ylabel('Coste metabolico absoluto [J/m]')
            axes1[1].grid(True, ls='--', alpha=0.5)
        axes1[1].set_title('COT por caso (color = B)')
        plt.tight_layout()
        pdf.savefig(fig1)
        plt.close(fig1)
        
        # PAGINA 3
        fig2, ax2 = plt.subplots(figsize=(16/2.54, 11/2.54))
        for i in range(nK):
            ax2.plot(B_list, red[i,:], 'o-', color=plt.get_cmap('tab10')(i), lw=2, label=klabels[i])
        ax2.set_xscale('log')
        ax2.axhline(0, color='gray')
        ax2.set_xlabel('B [N m s/rad]')
        ax2.set_ylabel('Reduccion del COT [%]')
        ax2.set_title('Efecto del amortiguador')
        ax2.grid(True, ls='--', alpha=0.5)
        ax2.legend()
        plt.tight_layout()
        pdf.savefig(fig2)
        plt.close(fig2)
        
        # PAGINA 4
        fig3, axes3 = plt.subplots(2, 2, figsize=(26/2.54, 20/2.54))
        for s, ax in enumerate(axes3.flatten()):
            if s < len(heat_muscles):
                m_name = heat_muscles[s]
                m_idx = muscles.index(m_name)
                draw_heat(ax, dMean[m_idx, :, :], klabels, blabels, f"Delta act. media: {m_name} [%]", "{:+.1f}")
        plt.tight_layout()
        pdf.savefig(fig3)
        plt.close(fig3)
        
        # PAGINA 5
        fig4, axes4 = plt.subplots(len(curve_rows), nK, figsize=(32/2.54, 16/2.54))
        if len(curve_rows) == 1: axes4 = [axes4]
        for r, c_musc in enumerate(curve_rows):
            ab = muscle_a(Rb, c_musc) if Rb is not None else []
            for i in range(nK):
                ax = axes4[r][i] if len(curve_rows) > 1 else axes4[i]
                if len(ab) > 0: ax.plot(np.linspace(0,100,len(ab)), ab, color=c_base, lw=2.6, label='Base')
                for j in range(nB):
                    if not okmask[i,j]: continue
                    ae = muscle_a(R_cases[i][j], c_musc)
                    if len(ae) > 0: ax.plot(np.linspace(0,100,len(ae)), ae, color=cB[j], lw=1.6, label=blabels[j])
                ax.set_title(f"{c_musc}, {klabels[i]}")
                ax.set_xlabel('Ciclo [%]')
                ax.set_ylabel('Activacion [-]')
                ax.grid(True, ls='--', alpha=0.5)
                if r==0 and i==0: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig4)
        plt.close(fig4)
        
        # PAGINA 6
        fig5, axes5 = plt.subplots(1, nK, figsize=(32/2.54, 9/2.54))
        for i in range(nK):
            ax = axes5[i]
            if len(qb) > 0: ax.plot(np.linspace(0,100,len(qb)), qb, color=c_base, lw=2.6, label='Base')
            for j in range(nB):
                if not okmask[i,j]: continue
                q = coord_col(R_cases[i][j], coord)
                if len(q) > 0: ax.plot(np.linspace(0,100,len(q)), q, color=cB[j], lw=1.6, label=blabels[j])
            ax.set_title(klabels[i])
            ax.set_xlabel('Ciclo [%]')
            ax.set_ylabel('ankle_angle_r [deg]')
            ax.grid(True, ls='--', alpha=0.5)
            if i==0: ax.legend(fontsize=8)
        plt.tight_layout()
        pdf.savefig(fig5)
        plt.close(fig5)
        
    print(f"PDF guardado en: {out_pdf}")
