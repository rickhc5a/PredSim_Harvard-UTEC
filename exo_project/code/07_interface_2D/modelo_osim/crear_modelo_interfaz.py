# crear_modelo_interfaz.py - Builds the .osim with 3 interface DOFs per leg.
"""Crea una version del modelo con interfaz blanda exo-pierna (nivel 3b).

Reemplaza los WeldJoint weld_exo_shank_{r,l} por CustomJoint interface_exo_{r,l}
con 3 coordenadas (plano sagital local de la tibia), ubicadas en el punto del cuff:
  exo_tx_{s}: deformacion normal (anterior +)            [m]
  exo_ty_{s}: deformacion tangencial / shear (proximal +)  [m]
  exo_rz_{s}: rotacion del cuff respecto a la tibia        [rad]
Con las tres en cero el exo queda exactamente donde estaba con el weld.
El bushing del cuff es una fuerza generalizada sobre estas coordenadas:  Q = -K q - B qdot
(se aplica en el problema de PredSim; no se agrega al ForceSet del .osim).
Uso: python3 crear_modelo_interfaz.py entrada.osim salida.osim [Lc]
"""
import sys, re
import numpy as np
import xml.etree.ElementTree as ET

src, dst = sys.argv[1], sys.argv[2]
Lc = float(sys.argv[3]) if len(sys.argv) > 3 else 0.30   # altura del cuff sobre el tobillo [m]
txt = open(src, encoding='utf-8').read()

def bloque(nombre):
    m = re.search(r'(\t*)<WeldJoint name="%s">.*?</WeldJoint>\n' % nombre, txt, re.S)
    if not m: raise SystemExit('No encontre ' + nombre)
    return m

def vec(s): return np.array([float(v) for v in s.split()])

def custom_joint(lado, ind, t_off, ori, y_tobillo):
    # punto del cuff sobre el eje de la tibia, a Lc del centro del tobillo
    c_tib = np.array([0.0, y_tobillo + Lc, 0.0])
    # orientacion del offset del exo respecto a la tibia: xyz (-pi, 0, -pi) -> diag(-1, 1, -1)
    R = np.diag([-1.0, 1.0, -1.0])
    assert np.allclose(np.abs(ori), [np.pi, 0, np.pi], atol=1e-6), ori
    c_exo = R.T @ (c_tib - t_off)            # mismo punto en el frame de exo_shank
    f = lambda v: ' '.join('%.10g' % x for x in v)
    T = ind
    coord = lambda n, lo, hi: f'''{T}\t\t<Coordinate name="{n}">
{T}\t\t\t<default_value>0</default_value>
{T}\t\t\t<default_speed_value>0</default_speed_value>
{T}\t\t\t<range>{lo} {hi}</range>
{T}\t\t\t<clamped>false</clamped>
{T}\t\t\t<locked>false</locked>
{T}\t\t\t<prescribed_function />
{T}\t\t</Coordinate>
'''
    ax = lambda name, c, axis, lin: f'''{T}\t\t<TransformAxis name="{name}">
{T}\t\t\t<coordinates>{c}</coordinates>
{T}\t\t\t<axis>{axis}</axis>
''' + (f'''{T}\t\t\t<LinearFunction name="function">
{T}\t\t\t\t<coefficients> 1 0</coefficients>
{T}\t\t\t</LinearFunction>
''' if lin else f'''{T}\t\t\t<Constant name="function">
{T}\t\t\t\t<value>0</value>
{T}\t\t\t</Constant>
''') + f'''{T}\t\t</TransformAxis>
'''
    frame = lambda n, body, tr, orr: f'''{T}\t\t<PhysicalOffsetFrame name="{n}">
{T}\t\t\t<socket_parent>/bodyset/{body}</socket_parent>
{T}\t\t\t<translation>{tr}</translation>
{T}\t\t\t<orientation>{orr}</orientation>
{T}\t\t</PhysicalOffsetFrame>
'''
    s = lado
    return (f'''{T}<!--Interfaz blanda exo-pierna: cuff a Lc = {Lc:.3f} m sobre el tobillo. Bushing = -K q - B qdot sobre exo_tx/ty/rz (aplicado en PredSim).-->
{T}<CustomJoint name="interface_exo_{s}">
{T}\t<socket_parent_frame>tibia_{s}_cuff</socket_parent_frame>
{T}\t<socket_child_frame>exo_shank_{s}_cuff</socket_child_frame>
{T}\t<coordinates>
''' + coord(f'exo_tx_{s}', -0.05, 0.05) + coord(f'exo_ty_{s}', -0.05, 0.05) + coord(f'exo_rz_{s}', -0.5, 0.5) +
f'''{T}\t</coordinates>
{T}\t<frames>
''' + frame(f'tibia_{s}_cuff', f'tibia_{s}', f(c_tib), '0 0 0')
    + frame(f'exo_shank_{s}_cuff', f'exo_shank_{s}', f(c_exo), f(ori)) +
f'''{T}\t</frames>
{T}\t<SpatialTransform>
''' + ax('rotation1', f'exo_rz_{s}', '0 0 1', True) + ax('rotation2', '', '1 0 0', False)
    + ax('rotation3', '', '0 1 0', False) + ax('translation1', f'exo_tx_{s}', '1 0 0', True)
    + ax('translation2', f'exo_ty_{s}', '0 1 0', True) + ax('translation3', '', '0 0 1', False) +
f'''{T}\t</SpatialTransform>
{T}</CustomJoint>
'''), c_tib, c_exo

info = []
for s in ['r', 'l']:
    m = bloque(f'weld_exo_shank_{s}')
    blk = m.group(0)
    t_off = vec(re.search(r'<PhysicalOffsetFrame name="tibia_%s_offset">.*?<translation>(.*?)</translation>' % s, blk, re.S).group(1))
    ori = vec(re.search(r'<PhysicalOffsetFrame name="tibia_%s_offset">.*?<orientation>(.*?)</orientation>' % s, blk, re.S).group(1))
    # centro del tobillo en la tibia (ankle_s)
    ank = re.search(r'<CustomJoint name="ankle_%s">.*?<PhysicalOffsetFrame name="tibia_%s_offset">.*?<translation>(.*?)</translation>' % (s, s), txt, re.S)
    y_ank = vec(ank.group(1))[1]
    nuevo, c_tib, c_exo = custom_joint(s, m.group(1), t_off, ori, y_ank)
    txt = txt.replace(blk, nuevo)
    info.append((s, t_off, y_ank, c_tib, c_exo))

txt = txt.replace('<Model name="Falisse_et_al_2022_exo">', '<Model name="Falisse_et_al_2022_exo_interface">')
open(dst, 'w', encoding='utf-8').write(txt)
ET.parse(dst)  # verificacion: XML bien formado
for s, t, ya, ct, ce in info:
    print(f'[{s}] origen exo en tibia {t}, tobillo y = {ya:.5f}; cuff en tibia {ct}, en exo_shank {ce}')
print('OK ->', dst)
