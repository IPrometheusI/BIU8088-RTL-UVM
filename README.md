<div align="center">

# BIU 8088

Unidad de interfaz de bus en Verilog, inspirada en el Intel 8088 en modo mínimo, con un testbench
que comprueba sus resultados por sí solo.

![Verilog](https://img.shields.io/badge/RTL-Verilog-1f6feb)
![SystemVerilog](https://img.shields.io/badge/testbench-SystemVerilog-654ff0)
![Icarus](https://img.shields.io/badge/simulaci%C3%B3n-Icarus%20Verilog-2ea44f)
![Ensayo](https://img.shields.io/badge/ensayo%20aleatorio-80%20015%20transferencias-e16737)
![Estado](https://img.shields.io/badge/estado-simulada%2C%20sin%20sintetizar-yellow)
![Licencia](https://img.shields.io/badge/licencia-MIT-6E40C9)

<img src="docs/images/biu_8088_overview.svg" width="900" alt="Bloques de la BIU 8088 y formas de onda de una lectura y una escritura">

<sub>Arriba, los bloques de la BIU y el sistema con el que se conecta. Abajo, una lectura de memoria con una espera y una escritura en un puerto, trazadas desde la simulación.</sub>

**[Leer el paper](paper/BIU_8088.pdf)** ·
**[Ver el módulo](rtl/DUT.v)** ·
**[Ver el testbench](tb/autocheck/tb_top.sv)** ·
**[Hoja de datos del 8088](docs/reference/8088.PDF)** ·
**[Enunciado](docs/reference/Proyecto_2.pdf)**

</div>

## Principio de funcionamiento

1. La unidad de ejecución pide un ciclo con `req` y entrega la dirección de 20 bits, el dato y el
   tipo de ciclo. La BIU guarda todo en ese momento.
2. En `T1`, el bus `AD` lleva la parte baja de la dirección y `ALE` avisa que hay que retenerla.
3. Desde `T2`, el mismo bus lleva el dato, y `RD_n` o `WR_n` indica si se lee o se escribe.
4. Si la memoria no está lista (`READY = 0`), se insertan relojes de espera `Tw` después de `T3`.
5. En `T4` el ciclo termina y `done` vale 1. Si otro maestro pidió el bus con `HOLD`, la BIU se lo
   cede y responde con `HLDA`.

No se modela la CPU completa: quedan fuera la decodificación de instrucciones, los registros de
segmento y la cola de instrucciones.

## Características principales

- Bus `AD[7:0]` multiplexado entre dirección y dato, con alta impedancia.
- Lectura y escritura, en memoria o en puertos de entrada y salida.
- Estados de espera sin límite, según `READY`.
- Cesión del bus con `HOLD` y `HLDA`, sin interrumpir un ciclo en curso.
- Líneas de estado S6 a S3, con el segmento y la bandera de interrupciones.
- Un solo módulo de Verilog, sin dependencias.

## Máquina de estados

<p align="center">
  <img src="docs/images/biu_8088_fsm.svg" alt="Máquina de estados de la BIU, con siete estados" width="620"><br>
  <sub>Una barra indica que la señal vale 0. En azul, los relojes de todo ciclo; en naranja, la espera y la cesión del bus.</sub>
</p>

| Estado | Función |
| --- | --- |
| `IDLE` | Espera una solicitud o concede el bus |
| `T1` | Emite la dirección y activa `ALE` |
| `T2` | Pasa `AD` a datos y activa `RD_n` o `WR_n` |
| `T3` | Ejecuta la transferencia y evalúa `READY` |
| `Tw` | Mantiene el ciclo mientras `READY = 0` |
| `T4` | Cierra el ciclo y activa `done` |
| `HOLD` | Libera `AD` y mantiene `HLDA = 1` |

## Verificación

La regresión del proyecto aplica cinco pruebas: escritura y lectura de memoria, inserción de una
espera, escritura en un puerto y cesión del bus. Requiere Icarus Verilog:

```bash
make sim
```

```text
PASS: todos los tests del BIU 8088 pasaron
```

El [paper](paper/BIU_8088.pdf) añade un ensayo aleatorio con modelo de referencia. Para medir ambos,
se introdujeron 86 errores en el diseño, uno a la vez, y se contó cuántos detecta cada uno:

| | Regresión | Ensayo aleatorio |
| --- | --- | --- |
| Ciclos de bus | 5 | 80 015 |
| Combinaciones de ciclo cubiertas | 4 de 256 | **256 de 256** |
| Transiciones de estado cubiertas | 11 de 13 | **13 de 13** |
| Errores introducidos que detecta | 47 de 86 | **86 de 86** |

El ensayo aleatorio no encontró discrepancias con el comportamiento previsto. Son resultados de
simulación funcional: el módulo no se ha sintetizado.

## Diferencias con el 8088

| | 8088 | Esta BIU |
| --- | --- | --- |
| Secuencia `T1` a `T4`, con `Tw` tras `T3` | Sí | Igual |
| Transferencias seguidas, con *n* esperas | 4 + *n* relojes | 5 + *n* relojes |
| Líneas liberadas al ceder el bus | 25 | Solo las 8 de `AD` |
| Dirección después de bajar `ALE` | Se mantiene al menos 59 ns | Cambia en el mismo flanco |
| Reset | Activo en alto | Activo en bajo, asíncrono |

Por la tercera fila, otro maestro conectado directamente al bus entraría en conflicto con la BIU.
El paper detalla estas y otras diferencias.

## Pendiente

- [ ] Poner en alta impedancia durante `HLDA` las 17 líneas que hoy siguen activas (`rtl/DUT.v`).
- [ ] Atender una solicitud en `T4` para quitar el reloj extra entre transferencias seguidas (`rtl/DUT.v`).
- [ ] Agregar a `tb/autocheck/tb_top.sv` las comprobaciones que faltan: detecta 47 de 86 errores introducidos.
- [ ] Actualizar el paper con la comparación antes y después de esos cambios.
- [ ] Sintetizar el módulo para conocer su área y su frecuencia máxima.
- [ ] Decidir si se adapta el ambiente UVM a los puertos actuales.

## Paper

[Diseño y Verificación de una Interfaz de Bus Inspirada en el Intel 8088](paper/BIU_8088.pdf), en
formato IEEE. Los datos y las figuras se regeneran así:

```bash
python3 paper/datos/generar.py   # ensayos y datos de las figuras
paper/compilar.sh                # genera el PDF
paper/figuras/exportar.sh        # actualiza las figuras de docs/images
```

## Estructura del repositorio

| Ruta | Contenido |
| --- | --- |
| [`rtl/DUT.v`](rtl/DUT.v) | Módulo actual de la BIU |
| [`tb/autocheck/`](tb/autocheck/) | Testbench de la regresión |
| [`paper/`](paper/) | Paper, con su fuente en LaTeX, las figuras y los ensayos que generan sus datos |
| [`docs/images/`](docs/images/) | Figuras del paper en SVG, para este README |
| [`docs/reference/`](docs/reference/) | Hoja de datos del 8088, enunciado e imágenes de consulta |
| [`rtl/legacy/`](rtl/legacy/) | Primera versión: generador de direcciones, banco de segmentos, buffer y cola |
| [`tb/legacy_uvm/`](tb/legacy_uvm/) | Ambiente UVM de la primera versión; no corresponde a los puertos actuales |
| [`archive/`](archive/) | Versiones anteriores del RTL y de los testbenches |

## Autores

- Maickol A. Fernández Obando
- Yerbis Vargas Morales
- Ignacio Bolaños Jiménez

Tecnológico de Costa Rica. Proyecto del curso **Verificación Funcional de Circuitos Integrados**.

## Licencia

[MIT](LICENSE). No cubre `docs/reference/`: la hoja de datos, el enunciado y las imágenes de consulta
pertenecen a sus autores.
