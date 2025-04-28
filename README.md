# Verificación Funcional: Módulo de Interfaz 8088

## Descripción
Este proyecto desarrolla una plataforma de verificación modular para un módulo de interfaz basado en la arquitectura x86 (8088), implementado en Verilog y verificado usando SystemVerilog. Se incorporan Cover Groups, Scoreboards, Testers y técnicas de verificación avanzadas.

## Objetivos
- Construir el módulo de Interfaz 8088 en Verilog.
- Crear un ambiente de verificación en SystemVerilog.
- Aplicar conceptos de cover groups, clases, métodos y modularización.

## Requerimientos
- Diseño completo en Verilog y SystemVerilog.
- Uso de interfaces, structs, clases y reportes en formato log.
- Cumplir guías de documentación, identación y buenas prácticas.
- Generación de documentación bajo formato IEEE.

## Entregables
- Circuito del módulo de Interfaz 8088.
- Ambiente de verificación funcional.
- Informe final con análisis de resultados.

# SPEC del Módulo de Interfaz 8088

## Objetivo
Implementar una unidad de interfaz de bus similar a la del microprocesador Intel 8088, capaz de realizar ciclos de lectura y escritura de memoria e I/O, respetando la secuenciación de estados T1-T4 y controlando el bus multiplexado de dirección/datos.

## Interfaces
| Señal | Dirección | Ancho | Descripción |
|:------|:----------|:------|:------------|
| clk | entrada | 1 | Reloj del sistema. |
| reset_n | entrada | 1 | Reset activo bajo. |
| AD | bidireccional | 8 | Bus multiplexado de dirección/datos. |
| A_high | salida | 8 | Parte alta de la dirección (A15-A8). |
| ALE | salida | 1 | Habilita latch de dirección. |
| RD_n | salida | 1 | Señal de lectura (activa baja). |
| WR_n | salida | 1 | Señal de escritura (activa baja). |
| READY | entrada | 1 | Indica si el dispositivo puede completar la transferencia. |
| HOLD | entrada | 1 | Solicita control del bus. |
| HLDA | salida | 1 | Acknowledgement de cesión de bus. |

## Modo de Operación
- **T1**: Emisión de dirección en AD y A_high. ALE en alto.
- **T2**: ALE a bajo. Dirección se mantiene en latch externo. Se activan RD_n o WR_n según operación.
- **T3**: Transferencia de datos. READY es evaluado.
- **Tw**: Estados de espera insertados si READY no está bajo.
- **T4**: Finalización del ciclo. Se desactivan RD_n/WR_n, el bus se libera.

## Estados Internos
- **IDLE**: Espera solicitud.
- **T1**: Presenta dirección.
- **T2**: Inicia transferencia.
- **T3**: Espera datos.
- **Tw**: Espera READY.
- **T4**: Finaliza transferencia.

## Simplificaciones
- No se implementa prefetch de instrucciones en la versión inicial.
- No se implementan señales LOCK ni RQ/GT en la versión inicial.
- Operaciones de memoria y I/O tratadas de forma similar, diferenciadas solo por la señal M_IO.



## Autores
- Maickol A. Fernandez Obando
- Yerbis Vargas Morales
- Ignacio Bolaños Jimenez
