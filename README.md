<div align="center">

# Verificación funcional de una BIU 8088

Modelo en Verilog de una interfaz de bus inspirada en el Intel 8088 y testbench autochecking en SystemVerilog.

![Verilog](https://img.shields.io/badge/RTL-Verilog-1f6feb)
![SystemVerilog](https://img.shields.io/badge/testbench-SystemVerilog-654ff0)
![Icarus](https://img.shields.io/badge/simulaci%C3%B3n-Icarus%20Verilog-2ea44f)
![Tests](https://img.shields.io/badge/regresi%C3%B3n-PASS-2ea44f)

[Artículo (PDF)](paper/BIU_8088.pdf) · [Hoja de datos del 8088](docs/reference/8088.PDF) · [Enunciado del proyecto](docs/reference/Proyecto_2.pdf)

<img src="docs/images/biu_8088_overview.svg" width="900" alt="Arquitectura y ciclo de bus de la BIU 8088">

</div>

## Descripción

El DUT implementa una **Bus Interface Unit** mínima a nivel de ciclo. Una solicitud interna inicia la secuencia `T1 → T2 → T3 → T4`; si `READY` permanece bajo, la máquina inserta estados `Tw` antes de finalizar la transferencia.

El diseño modela:

- bus `AD[7:0]` multiplexado entre dirección baja y datos;
- direcciones `A_high[7:0]` y `A_upper[3:0]`;
- señales `ALE`, `RD_n`, `WR_n`, `DEN_n`, `DT_R` e `IO_M`;
- ciclos de lectura y escritura para memoria o I/O;
- captura de datos y pulso de finalización `done`;
- arbitraje `HOLD/HLDA` sin interrumpir un ciclo activo.

No se modela una CPU completa, decodificación de instrucciones ni *prefetch* autónomo. Las señales `req`, `write_en`, `address` y `write_data` representan la comunicación interna entre una unidad de ejecución y la BIU.

## Estados del ciclo

| Estado | Función |
|:---:|---|
| `IDLE` | Espera una solicitud o concede el bus. |
| `T1` | Emite la dirección y activa `ALE`. |
| `T2` | Multiplexa `AD` como datos y activa el *strobe*. |
| `T3` | Ejecuta la transferencia y evalúa `READY`. |
| `Tw` | Mantiene el ciclo mientras `READY=0`. |
| `T4` | Cierra el ciclo y activa `done`. |
| `HOLD` | Libera `AD` y mantiene `HLDA=1`. |

## Simulación

El flujo activo utiliza Icarus Verilog y un testbench autochecking:

```bash
make sim
```

La regresión verifica:

- escritura de memoria entre `T1` y `T4`;
- lectura y captura de datos desde `AD`;
- inserción y salida del estado `Tw`;
- ciclo de I/O con `A_upper=0` durante `T1`;
- concesión `HOLD/HLDA` desde `IDLE` y después de un ciclo activo.

El resultado esperado es:

```text
PASS: todos los tests del BIU 8088 pasaron
```

## Artículo

[`paper/`](paper/BIU_8088.pdf) contiene un artículo en formato IEEE sobre el diseño y su verificación. Añade a la
regresión un ensayo aleatorio con modelo de referencia y una campaña de mutantes:

| | Regresión (`make sim`) | Ensayo aleatorio |
|---|:---:|:---:|
| Ciclos de bus | 5 | 80 015 |
| Combinaciones de ciclo cubiertas | 4 de 256 | 256 de 256 |
| Mutantes detectados | 47 de 86 | 86 de 86 |

También compara el módulo con la hoja de datos. La diferencia principal es que, durante `HLDA`, solo `AD` queda en
alta impedancia; en el 8088 también se liberan las otras 17 líneas de dirección y control.

```bash
python3 paper/datos/generar.py   # ensayos y datos de las figuras; requiere Icarus Verilog
paper/compilar.sh                # genera el PDF
paper/figuras/exportar.sh        # actualiza docs/images con las figuras del artículo
```

## Pendiente

- [ ] Poner en alta impedancia durante `HLDA` las 17 líneas que hoy siguen activas (`rtl/DUT.v`).
- [ ] Atender una solicitud en `T4` para quitar el reloj extra entre transferencias seguidas (`rtl/DUT.v`).
- [ ] Agregar a `tb/autocheck/tb_top.sv` las comprobaciones que faltan: detecta 47 de 86 mutantes.
- [ ] Actualizar el artículo con la comparación antes y después de esos cambios.
- [ ] Sintetizar el módulo para conocer su área y su frecuencia máxima.
- [ ] Decidir si se adapta el ambiente UVM a los puertos actuales.

El ambiente UVM heredado se conserva como referencia histórica, pero no corresponde al flujo activo ni a los puertos actuales del DUT.
