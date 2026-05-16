# Verificacion funcional: BIU 8088

Este proyecto implementa y verifica un modulo de interfaz de bus inspirado en el Intel 8088. La referencia principal usada para el comportamiento del bus es `docs/reference/8088.PDF`, especialmente las secciones de descripcion de pines, organizacion de memoria y temporizacion de bus en modo minimo.

## Alcance actual

El `rtl/DUT.v` activo modela un BIU minimo a nivel de ciclo:

- Bus AD7..AD0 multiplexado como direccion baja en T1 y datos en T2/T3/Tw/T4.
- `A_high` para A15..A8 durante el ciclo.
- `A_upper` para A19..A16 en T1 y S6..S3 en T2/T3/Tw/T4.
- `ALE` activo durante T1.
- `RD_n` y `WR_n` activos bajos durante T2/T3/Tw.
- Insercion de estados `Tw` mientras `READY` esta bajo.
- `HOLD/HLDA` con cesion del bus desde IDLE o despues de completar T4.
- Ciclos de memoria e I/O mediante `IO_M`.

El diseno no implementa aun una CPU completa, decodificacion de instrucciones ni prefetch autonomo. La interfaz interna `req/write_en/address/write_data` representa solicitudes desde la unidad de ejecucion hacia el BIU.

## Diagramas

### Vista general

![Diagrama de bloques del BIU 8088](docs/images/biu_8088_block.svg)

### Maquina de estados

![FSM del ciclo de bus del BIU 8088](docs/images/biu_8088_fsm.svg)

### Temporizacion de bus

![Temporizacion simplificada del bus 8088](docs/images/biu_8088_timing.svg)

## Puertos principales del DUT

| Senal | Direccion | Descripcion |
|:------|:----------|:------------|
| `clk` | entrada | Reloj del sistema. |
| `reset_n` | entrada | Reset activo bajo. |
| `req` | entrada | Solicita iniciar un ciclo de bus desde IDLE. |
| `write_en` | entrada | `1` escritura, `0` lectura. |
| `m_io` | entrada | `0` memoria, `1` I/O, equivalente a IO/M de modo minimo. |
| `segment_status` | entrada | Codificacion S4/S3 para el segmento usado. |
| `interrupt_enable` | entrada | Valor reportado como S5. |
| `address[19:0]` | entrada | Direccion fisica del ciclo. |
| `write_data[7:0]` | entrada | Dato emitido en ciclos de escritura. |
| `read_data[7:0]` | salida | Dato capturado en ciclos de lectura. |
| `busy` | salida | Indica que el BIU esta dentro de un ciclo de bus. |
| `done` | salida | Pulso de finalizacion durante T4. |
| `AD[7:0]` | bidireccional | Bus multiplexado direccion/datos. |
| `A_high[7:0]` | salida | A15..A8. |
| `A_upper[3:0]` | salida | A19..A16 en T1; S6..S3 despues de T1. |
| `ALE` | salida | Habilita latch externo de direccion. |
| `RD_n` | salida | Strobe de lectura activo bajo. |
| `WR_n` | salida | Strobe de escritura activo bajo. |
| `READY` | entrada | Activo alto; si esta bajo inserta Tw. |
| `HOLD` | entrada | Solicitud de cesion de bus. |
| `HLDA` | salida | Reconocimiento de cesion de bus. |
| `IO_M` | salida | Estado memoria/I/O. |
| `DT_R` | salida | Direccion de transceiver: transmitir en escritura, recibir en lectura. |
| `DEN_n` | salida | Habilitacion activa baja del transceiver. |
| `state[2:0]` | salida | Estado observable para verificacion. |

## Estados

| Estado | Funcion |
|:-------|:--------|
| `IDLE` | Espera `req` o atiende `HOLD`. |
| `T1` | Emite direccion y activa `ALE`. |
| `T2` | Cambia AD a datos y activa `RD_n` o `WR_n`. |
| `T3` | Ventana de transferencia; evalua `READY`. |
| `Tw` | Espera mientras `READY` permanece bajo. |
| `T4` | Desactiva strobes y emite `done`. |
| `HOLD` | Libera bus y mantiene `HLDA` activo. |

## Simulacion

El flujo activo no usa UVM; es un testbench autochecking en `tb/autocheck/tb_top.sv`.

Con Icarus Verilog:

```sh
make sim
```

Comando equivalente:

```sh
iverilog -g2012 -Wall -o build/biu_8088_tb.vvp rtl/DUT.v tb/autocheck/tb_top.sv
vvp build/biu_8088_tb.vvp
```

El testbench cubre:

- Escritura de memoria T1-T4.
- Lectura de memoria.
- Insercion de `Tw` por `READY=0`.
- Ciclo de I/O con `A_upper=0` durante T1.
- `HOLD/HLDA` desde IDLE y durante un ciclo activo.

## Estructura del repositorio

- `rtl/DUT.v`: BIU activo y punto de entrada del diseno.
- `tb/autocheck/tb_top.sv`: banco autochecking activo.
- `Makefile`: flujo de simulacion local.
- `docs/images/`: diagramas SVG generados para documentar arquitectura, FSM y temporizacion.
- `rtl/legacy/GEN_DIR/`, `rtl/legacy/SEG_Bank/`, `rtl/legacy/buffer/`, `rtl/legacy/queue/`: bloques heredados corregidos parcialmente y conservados como referencia para futuras integraciones.
- `tb/legacy_uvm/`: ambiente UVM heredado; no coincide con los puertos actuales del DUT.
- `archive/rtl_concat/` y `archive/tb_concat/`: snapshots historicos concatenados; no son el flujo activo actual.
- `archive/interface/`: interfaz SystemVerilog historica.
- `docs/reference/8088.PDF`: hoja de datos base del Intel 8088.

## Limitaciones pendientes

- Integrar el generador de direcciones, banco de segmentos y cola heredados con la nueva FSM de bus.
- Rehacer el ambiente UVM sobre los puertos reales del BIU si el entregable requiere UVM.
- Agregar modelado mas detallado de prefetch de 4 bytes y de la cola QS1/QS0.
- Refinar temporizacion subciclo de `DEN`, `DT/R`, `RD` y `WR` si se requiere compatibilidad mas cercana a una implementacion fisica.
