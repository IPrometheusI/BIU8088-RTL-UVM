#!/usr/bin/env python3
"""Genera los datos del artículo a partir de rtl/DUT.v. Uso: python3 generar.py

Ejecuta la regresión del repositorio (tb/autocheck), el ensayo aleatorio con modelo de referencia
(ensayo.sv), las mediciones (mediciones.sv) y una campaña de mutantes que mide qué errores detecta
cada testbench. Requiere Icarus Verilog 12 o posterior; tarda menos de un minuto. No modifica rtl/ ni tb/.
"""
import json, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, '..', '..')
DUT, TB = os.path.join(RAIZ, 'rtl', 'DUT.v'), os.path.join(RAIZ, 'tb', 'autocheck', 'tb_top.sv')
SEMILLAS, RELOJES, RELOJES_MUT = (1, 2, 3, 4), 200000, 20000
R = {}
hilos = ThreadPoolExecutor(max(2, min(6, (os.cpu_count() or 2) // 2)))


def compila(salida, raices, fuentes, *extra):
    p = subprocess.run(['iverilog', '-g2012', *extra, *sum((['-s', r] for r in raices), []), '-o', salida, *fuentes], capture_output=True, text=True)
    if p.returncode: raise SystemExit(p.stderr)


def corre(vvp, *args, cwd, t=300):
    p = subprocess.run(['vvp', vvp, *args], cwd=cwd, capture_output=True, text=True, timeout=t)
    return p.returncode, p.stdout


def campos(txt, clave):
    m = re.search(rf'^{clave} (.*)$', txt, re.M); return {k: int(v) for k, v in (x.split('=') for x in m[1].split())}


def guarda(n, cab, filas):
    with open(f'{AQUI}/{n}.dat', 'w') as f:
        f.write(' '.join(cab) + '\n'); f.writelines(' '.join(str(v) for v in x) + '\n' for x in filas)


# ---------------- mutantes ----------------
def mutantes():
    """Cambios de un solo punto en la lógica del DUT, generados por reglas y no elegidos a mano."""
    src = open(DUT).read(); ini = src.index('    assign AD '); fin = src.index('endmodule'); M = []
    linea = lambda pos: src.count('\n', 0, pos) + 1
    def pon(clase, a, b, nuevo): M.append(dict(clase=clase, linea=linea(a), antes=src[a:b], despues=nuevo, src=src[:a] + nuevo + src[b:]))
    def cada(clase, patron, f):
        for m in re.finditer(patron, src[ini:fin]): pon(clase, ini + m.start(), ini + m.end(), f(m) if callable(f) else f)
    cte = {"1'b0": "1'b1", "1'b1": "1'b0", "8'h00": "8'hFF", "4'h0": "4'hF", "20'h00000": "20'hFFFFF", "2'b10": "2'b01", "8'hZZ": "8'h00"}
    cada('constante', '|'.join(map(re.escape, cte)), lambda m: cte[m[0]])
    cada('condición', r'(?<=if )\((?!!reset_n)[^\n]*\)(?= begin)', lambda m: f'(!({m[0]}))')
    cada('condición', r'\b(HOLD|READY|ad_oe|m_io_q) (?=\?)', lambda m: f'!{m[1]} ')
    cada('condición', r'&&|\|\|', lambda m: {'&&': '||', '||': '&&'}[m[0]])
    cada('condición', r'(?<= )(==|!=)(?= ST_)', lambda m: {'==': '!=', '!=': '=='}[m[0]])
    est = ['ST_IDLE', 'ST_T1', 'ST_T2', 'ST_T3', 'ST_TW', 'ST_T4', 'ST_HOLD']
    for m in re.finditer(r'state_next = [^;]*;', src[ini:fin]):               # estado siguiente equivocado
        for e in re.finditer(r'ST_\w+', m[0]):
            a = ini + m.start() + e.start(); pon('estado siguiente', a, a + len(e[0]), est[(est.index(e[0]) + 1) % 7])
    cada('captura', r'(?<=\n)                (address_q|write_data_q|write_en_q|m_io_q|segment_status_q|interrupt_enable_q|read_data) +<= [^;]*;', '                ;')
    cada('fuente', r"\{1'b0, interrupt_enable_q, segment_status_q\}", "{segment_status_q, interrupt_enable_q, 1'b0}")
    cada('fuente', r'address_q\[(7:0|15:8|19:16)\]', lambda m: 'address_q[%s]' % {'7:0': '15:8', '15:8': '7:0', '19:16': '3:0'}[m[1]])
    cada('fuente', r'(?<== )(write_en_q|write_data_q|m_io_q)(?=;)', lambda m: {'write_en_q': 'm_io_q', 'm_io_q': 'write_en_q', 'write_data_q': 'address_q[7:0]'}[m[1]])
    return M


def prueba(k, m, d):
    c = f'{d}/m{k}'; os.mkdir(c); open(f'{c}/DUT.v', 'w').write(m['src'])
    compila(f'{c}/dir.vvp', ['tb_top'], [f'{c}/DUT.v', TB]); compila(f'{c}/ale.vvp', ['ensayo'], [f'{c}/DUT.v', f'{AQUI}/ensayo.sv'])
    cod, s = corre('dir.vvp', cwd=c); m['dirigido'] = cod != 0 or 'PASS' not in s
    _, s = corre('ale.vvp', '+corto', f'+relojes={RELOJES_MUT}', cwd=c); m['aleatorio'] = 'DETECTADO' in s
    assert m['aleatorio'] or 'errores=0 ' in s, s[-500:]
    os.remove(f'{c}/dir.vvp'); os.remove(f'{c}/ale.vvp'); return m


# ---------------- formas de onda para TikZ ----------------
def ondas(txt):
    """Convierte las muestras por reloj en listas que dibuja figuras/ondas.tex. Tramo: inicio/fin/tipo/valor."""
    nom = ['AD', 'Ah', 'Au', 'ALE', 'RD', 'WR', 'DEN', 'DTR', 'IOM', 'READY', 'HOLD', 'HLDA', 'done', 'req']
    est = ['IDLE', 'T1', 'T2', 'T3', 'Tw', 'T4', 'HOLD']; pre = {1: 'Ciclos', 2: 'Cesion'}; out = ['% generado por generar.py: no editar']
    for esc in pre:
        F = [l.split()[2:] for l in re.findall(rf'^ONDA {esc} .*$', txt, re.M)]
        F = F[:12] if esc == 1 else F[:8]
        out.append(r'\expandafter\def\csname onda%s-n\endcsname{%d}' % (pre[esc], len(F)))
        out.append(r'\expandafter\def\csname onda%s-estado\endcsname{%s}' % (pre[esc], ','.join(f'{k}/{est[int(f[0])]}' for k, f in enumerate(F))))
        for j, n in enumerate(nom, 1):
            col, tr = [f[j] for f in F], []
            for k, v in enumerate(col):
                if tr and tr[-1][2] == v: tr[-1][1] = k + 1
                else: tr.append([k, k + 1, v])
            bus = n in ('AD', 'Ah', 'Au')
            tipo = lambda v: ('z' if 'z' in v else 'b') if bus else v
            out.append(r'\expandafter\def\csname onda%s-%s\endcsname{%s}' % (pre[esc], n, ','.join(f'{a}/{b}/{tipo(v)}/{v.upper()}' for a, b, v in tr)))
    open(f'{AQUI}/ondas.tex', 'w').write('\n'.join(out) + '\n')


with tempfile.TemporaryDirectory() as d:
    # regresión del repositorio, con cobertura y el número de comprobaciones que ejecuta
    cob = f'{AQUI}/cobertura.sv'
    compila(f'{d}/dir.vvp', ['tb_top', 'cobertura'], [DUT, TB, cob], '-DRUTA=tb_top.dut_i')
    cod, s = corre('dir.vvp', cwd=d); assert cod == 0 and 'PASS' in s, s
    src = open(TB).read(); marca = 'if (!condition) begin'; assert src.count(marca) == 1
    open(f'{d}/tb_cuenta.sv', 'w').write(src.replace(marca, '$display("COMPROBACION"); ' + marca))
    compila(f'{d}/cta.vvp', ['tb_top'], [DUT, f'{d}/tb_cuenta.sv']); _, c = corre('cta.vvp', cwd=d)
    R['dirigido'] = dict(pruebas=s.count('TEST:'), comprobaciones=c.count('COMPROBACION'), **campos(s, 'COBERTURA'))
    # ensayo aleatorio
    compila(f'{d}/ale.vvp', ['ensayo', 'cobertura'], [DUT, f'{AQUI}/ensayo.sv', cob], '-DRUTA=ensayo.dut_i')
    corridas = [x.result()[1] for x in [hilos.submit(corre, 'ale.vvp', f'+semilla={k}', f'+relojes={RELOJES}', cwd=d) for k in SEMILLAS]]
    A = [campos(x, 'RESUMEN') for x in corridas]; C = [campos(x, 'COBERTURA') for x in corridas]
    R['aleatorio'] = {k: sum(a[k] for a in A) for k in A[0]} | dict(semillas=len(A), cobertura_minima={k: min(x[k] for x in C) for k in C[0]})
    assert R['aleatorio']['errores'] == 0, corridas
    # mediciones
    compila(f'{d}/med.vvp', ['mediciones'], [DUT, f'{AQUI}/mediciones.sv']); _, s = corre('med.vvp', cwd=d)
    ritmo = [tuple(map(int, x)) for x in re.findall(r'^RITMO (\d+) (\d+)$', s, re.M)]; assert len(ritmo) == 8
    # MB/s con reloj de 5 MHz y un byte por transferencia; el 8088 encadena ciclos de 4+n relojes
    guarda('ritmo', ['n', 'relojes', 'biu', 'i8088'], [(n, r / 1000, round(5000 / r, 4), round(5 / (4 + n), 4)) for n, r in ritmo])
    hold = [tuple(map(int, x)) for x in re.findall(r'^HOLD (\d+) (\d+) (\d+)$', s, re.M)]; assert len(hold) == 26
    assert all(e == (1 if f == 0 else 5 + n - f) for n, f, e in hold)
    lib = re.search(r'^LIBRES (\d+) ([01]+)$', s, re.M)
    R['mediciones'] = dict(relojes_por_transferencia={n: r / 1000 for n, r in ritmo}, espera_hold={f'n={n}': [e for m, _, e in hold if m == n] for n in range(4)},
        lineas_libres_en_HLDA=int(lib[1]), lineas_que_deben_flotar=len(lib[2]), retencion_ALE_ps=int(re.search(r'RETENCION_PS (\d+)', s)[1]),
        solicitud_en_ciclo_activo_se_pierde='SOLICITUD_PERDIDA 1' in s)
    ondas(s)
    # mutantes
    M = [x.result() for x in [hilos.submit(prueba, k, m, d) for k, m in enumerate(mutantes())]]

assert not [m for m in M if m['dirigido'] and not m['aleatorio']], 'el dirigido detecta algo que el aleatorio no'
clases = sorted({m['clase'] for m in M}, key=[m['clase'] for m in M].index)
R['mutantes'] = dict(total=len(M), dirigido=sum(m['dirigido'] for m in M), aleatorio=sum(m['aleatorio'] for m in M),
    por_clase={c: dict(total=sum(m['clase'] == c for m in M), dirigido=sum(m['dirigido'] for m in M if m['clase'] == c),
        aleatorio=sum(m['aleatorio'] for m in M if m['clase'] == c)) for c in clases},
    sin_detectar_por_ninguno=[f"{m['linea']}: {m['antes'].strip()} -> {m['despues'].strip()}" for m in M if not m['aleatorio']],
    solo_aleatorio=[f"{m['linea']}: {m['antes'].strip()} -> {m['despues'].strip()}" for m in M if m['aleatorio'] and not m['dirigido']])
orden = ['condición', 'constante', 'fuente', 'estado siguiente', 'captura']; assert sorted(orden) == sorted(clases)
guarda('mutantes', ['k', 'dirigido', 'solo'], [(k, p['dirigido'], p['aleatorio'] - p['dirigido']) for k, p in enumerate((R['mutantes']['por_clase'][c] for c in orden), 1)])
with open(f'{AQUI}/resumen.json', 'w') as f: json.dump(R, f, indent=1, ensure_ascii=False)
print(json.dumps(R, indent=1, ensure_ascii=False)); sys.exit(0)
