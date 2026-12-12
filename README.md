# Forecast del Euríbor 12M y su impacto en la compraventa de vivienda residencial en España

![R](https://img.shields.io/badge/Language-R-276DC3?style=flat&logo=r)
![License](https://img.shields.io/badge/License-MIT-green?style=flat)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen?style=flat)
[![Actualización mensual](https://github.com/joseluislopezferrero/euribor-forecast-arima-prophet/actions/workflows/actualizar_forecast.yml/badge.svg)](https://github.com/joseluislopezferrero/euribor-forecast-arima-prophet/actions/workflows/actualizar_forecast.yml)
![University](https://img.shields.io/badge/URJC-Máster%20Ciencias%20Actuariales%20y%20Financieras-C8102E?style=flat)

> **Proyecto Series Temporales** 
> Autor: José Luis López Ferrero

---

## Descripción

Este proyecto aplica técnicas de **análisis y predicción de series temporales** al mercado hipotecario e inmobiliario español. Se desarrolla un modelo predictivo del Euríbor a 12 meses con un horizonte de predicción de 12 meses, comparando dos metodologías de forecasting:

- **ARIMA/SARIMA** — metodología clásica Box-Jenkins
- **Prophet (Meta)** — modelo de descomposición aditiva moderno

Los resultados se aplican para estimar el impacto de distintos escenarios de tipos de interés sobre el volumen mensual de compraventas de vivienda residencial en España.

### Pregunta de investigación

> *¿Es posible construir un modelo predictivo del Euríbor a 12 meses con suficiente precisión y horizonte temporal como para anticipar su impacto en el volumen de compraventa de vivienda en España, de modo que las entidades financieras, aseguradoras e inversores inmobiliarios puedan tomar decisiones estratégicas fundamentadas?*

---

## Resultados principales

### Comparación de modelos

| Métrica | ARIMA(3,1,2) | Prophet |
|---------|:------------:|:-------:|
| MAE     | **0,0656**   | 0,8187  |
| RMSE    | **0,1290**   | 1,0392  |
| SMAPE   | **17,08%**   | 77,64%  |

> El MAPE clásico no es aplicable debido a los valores cercanos a cero y negativos del Euríbor durante 2016–2022. Se utilizó SMAPE como métrica porcentual alternativa.

**Modelo seleccionado: ARIMA(3,1,2)**
- AIC = –274,94 · AICc = –274,56
- Test Ljung-Box: Q* = 14,30 · p-valor = 0,766 (residuos ruido blanco ✓)
- Evaluado sobre 150+ especificaciones alternativas con búsqueda exhaustiva

### Forecast a 12 meses (abril 2026 – marzo 2027)

El modelo se estimó con la muestra enero 2007 – marzo 2026 (231 observaciones), que es el periodo común con la serie de compraventas del INE. Por eso el primer mes proyectado es abril de 2026.

| Escenario | Euríbor previsto | Compraventas estimadas |
|-----------|:----------------:|:---------------------:|
| **Neutral** (predicción central) | ~3,27% | 55.000–65.000 op./mes |
| **Optimista** (IC 95% inferior) | ~1,0% | >70.000 op./mes |
| **Pesimista** (IC 95% superior) | ~5,6% | <40.000 op./mes |

La predicción central (~3,28% a 12 meses) converge con las proyecciones del BCE de marzo de 2026 (rango implícito Euríbor 12M: 2,6–3,3%), lo que constituye una **validación institucional externa** del modelo.

### Nota de corrección (diciembre de 2026)

Al preparar la actualización mensual automática detecté un error en el fichero Excel con el que se cargó el Euríbor en el trabajo. En ocho meses, de diciembre de 2021 a julio de 2022, los valores estaban divididos por diez millones (por ejemplo, julio de 2022 figuraba como 0,0000000992 en lugar de 0,9915). Como la celda tenía formato de tres decimales, Excel mostraba 0,000 y el fallo no se veía. Probablemente se produjo al pasar a Excel el CSV descargado del BCE, que tiene los valores correctos y es el que está en la carpeta `datos/`.

El efecto es que la serie de estimación tenía una meseta artificial en cero durante esos ocho meses. Las cifras de este README, de la memoria y de la presentación son las del trabajo tal como se entregó. En la tabla siguiente se comparan con las que se obtienen al reestimar el mismo modelo con los datos correctos y la misma muestra (enero 2007 – marzo 2026):

| | Trabajo entregado | Datos corregidos |
|---|:---:|:---:|
| AICc del ARIMA(3,1,2) | –274,56 | –326,58 |
| MAE | 0,0656 | 0,0610 |
| RMSE | 0,1290 | 0,1153 |
| SMAPE | 17,08% | 9,87% |
| Ljung-Box (p-valor, 24 retardos) | 0,766 | 0,146 |
| Previsión central a 12 meses (marzo 2027) | 3,28% | 3,43% |
| IC 95% a 12 meses | 0,99% – 5,57% | 1,09% – 5,76% |

Con los datos corregidos el ARIMA(3,1,2) se ajusta mejor y sus residuos siguen siendo ruido blanco, pero ya no es el modelo que elige `auto.arima()`: el criterio AICc se queda con un ARIMA(4,1,0)(1,0,0)[12] (AICc = –329,17), con una previsión a 12 meses del 3,47%. La previsión central del ARIMA(3,1,2) queda algo por encima del rango implícito en las proyecciones del BCE de marzo de 2026 (2,6–3,3%), de modo que la convergencia con el BCE señalada en el trabajo es más débil de lo que se indicaba.

No cambian de forma apreciable los estadísticos descriptivos (la media pasa de 1,914% a 1,915%), la correlación de Pearson con las compraventas (de 0,454 a 0,457) ni la conclusión de que el ARIMA se ajusta mucho mejor que Prophet. La actualización mensual automática no se ve afectada, porque descarga los datos directamente del BCE.

---

## Estructura del repositorio

```
euribor-forecast-arima-prophet/
│
├── README.md
│
├── .github/workflows/
│   └── actualizar_forecast.yml   # GitHub Actions: actualización mensual automática
│
├── automatizacion/
│   ├── actualizar_forecast.R     # Script R de la actualización mensual
│   └── actualizar_forecast.py    # Control en Python (mismo ARIMA, mismos datos)
│
├── codigo_R/
│   ├── proyecto_euribor.R               # Script R reproducible del trabajo (datos de datos/)
│   ├── control_proyecto_euribor.py      # Control en Python de las cifras clave
│   └── Anexo_I_Codigo_R_Formateado.pdf  # Código R tal como se entregó (Anexo I)
│
├── datos/
│   ├── ECB Data Portal_20260519105141.csv  # Euríbor 12M, descarga del BCE (ene 1994 – abr 2026)
│   └── COMPRAVENTA VIVIENDAS.xlsm          # Compraventas vivienda (INE, ene 2007 – mar 2026)
│
├── resultados/                   # Generado cada mes por la actualización automática
│   ├── RESUMEN.md                # Última proyección y evaluación fuera de muestra
│   ├── proyecciones_historico.csv
│   ├── evaluacion.csv / evaluacion_resumen.csv
│   ├── control_r_python.csv
│   └── euribor_12m_bce.csv       # Serie descargada en la última actualización
│
├── graficos/
│   ├── g1_evolucion.png          # Evolución histórica Euríbor + Compraventas
│   ├── g2_euribor_eventos.png    # Euríbor con hitos estructurales
│   ├── g3_compra_eventos.png     # Compraventas con eventos históricos
│   ├── g4_correlacion.png        # Diagrama dispersión Euríbor vs Compraventas
│   ├── g5_descomposicion.png     # Descomposición aditiva Euríbor
│   ├── g6_forecast_arima.png     # Forecast ARIMA 12 meses con IC
│   ├── g7_comparacion.png        # Comparación ARIMA vs Prophet
│   ├── g8_escenarios.png         # Tres escenarios de evolución
│   ├── g9_forecast_24meses.png   # Forecast a 24 meses (justificación horizonte)
│   ├── forecast_mensual.png      # Última proyección mensual (actualización automática)
│   └── evolucion_proyecciones.png # Proyecciones de cada mes frente al dato real
│
├── memoria/
│   └── MEMORIA SERIES TEMPORALES EURIBOR-VIVIENDA.pdf  # Memoria completa
│
└── presentacion/
    └── Presentacion Series temporales_JLLF.pptx         # Presentación (defensa oral)
```

---

## Datos utilizados

| Serie | Fuente | Período | Observaciones |
|-------|--------|---------|:-------------:|
| Euríbor 12M (media mensual) · análisis descriptivo | [Portal de Datos BCE](https://data.ecb.europa.eu/data/datasets/FM/FM.M.U2.EUR.RT.MM.EURIBOR1YD_.HSTA) | Ene 1999 – Abr 2026 | 328 |
| Euríbor 12M · muestra de estimación de ARIMA y descomposición | Portal de Datos BCE | Ene 2007 – Mar 2026 | 231 |
| Compraventas vivienda residencial | [INE – Tabla 6150](https://www.ine.es/jaxiT3/Tabla.htm?t=6150) | Ene 2007 – Mar 2026 | 231 |

La muestra de estimación coincide con el periodo común de las dos series, porque el modelo se ajustó sobre el conjunto de datos unido. El CSV de la carpeta `datos/` es la descarga completa del BCE, que empieza en enero de 1994.

### Estadísticos descriptivos

| Estadístico | Euríbor 12M (%) | Compraventas (op.) |
|-------------|:---------------:|:------------------:|
| Mínimo      | –0,50% (ene 2021) | 21.276 (abr 2012) |
| Máximo      | 5,39% (jul 2008)  | 83.713 (ene 2007) |
| Mediana     | 2,10%             | 39.920            |
| Media       | 1,91%             | 41.108            |
| Desv. típica | 1,72 pp          | 12.566            |

---

## Metodología

### Fase 1 · Análisis descriptivo
- Estadísticos descriptivos de ambas series
- Descomposición aditiva (tendencia, estacionalidad, residuo)
- Test ADF de estacionariedad (Euríbor: no estacionario en niveles, d=1; Compraventas: estacionaria)
- Análisis de correlación Pearson (+0,454, correlación estructuralmente espuria por contexto temporal)
- Detección automática de outliers con `tsoutliers()`

### Fase 2 · ARIMA
- Metodología Box-Jenkins: ACF/PACF → identificación → estimación
- Selección automática con `auto.arima()` (stepwise=FALSE, approximation=FALSE)
- Evaluación de 150+ especificaciones por AICc
- Modelo óptimo: **ARIMA(3,1,2)**, estimado sobre enero 2007 – marzo 2026
- Validación: test Ljung-Box, análisis de residuos, `checkresiduals()`
- Forecast a 12 y 24 meses con IC al 80% y 95%

### Fase 3 · Prophet
- Modo estacional aditivo
- Estacionalidad anual activada; semanal y diaria desactivadas (datos mensuales)
- Detección automática de changepoints de tendencia
- Forecast a 12 meses

### Fase 4 · Comparación y escenarios
- Métricas: MAE, RMSE, SMAPE (MAPE descartado por valores ≤0 en 2016–2022)
- Construcción de tres escenarios a partir de los intervalos de confianza al 95% de ARIMA
- Validación externa con proyecciones macroeconómicas del BCE (marzo 2026)

---

## Cómo reproducir el trabajo

El script `codigo_R/proyecto_euribor.R` reproduce todas las fases del trabajo (análisis descriptivo, estacionariedad, ARIMA, Prophet, comparación, escenarios y horizonte de 24 meses) con los ficheros de la carpeta `datos/`. Se ejecuta desde la raíz del repositorio:

```bash
Rscript codigo_R/proyecto_euribor.R
python codigo_R/control_proyecto_euribor.py   # opcional: comprueba las cifras clave en Python
```

Los gráficos y resultados se guardan en `salidas_reproduccion/`, sin tocar los del trabajo entregado. Como el Euríbor se lee del CSV del BCE, los resultados coinciden con la columna «Datos corregidos» de la nota de corrección, no con las cifras originales. El código tal como se entregó está en `codigo_R/Anexo_I_Codigo_R_Formateado.pdf`.

---

## Actualización mensual automática

Desde diciembre de 2026 la proyección a 12 meses se rehace cada mes de forma automática con GitHub Actions. El día 3 de cada mes (con un segundo intento el día 6, por si el BCE aún no ha publicado) el script `automatizacion/actualizar_forecast.R`:

1. Descarga del BCE la media mensual del Euríbor 12M desde enero de 1994 hasta el último mes publicado.
2. Reestima el ARIMA(3,1,2) del trabajo, que se mantiene fijo como modelo principal para que las proyecciones de cada mes sean comparables.
3. Estima en paralelo un `auto.arima()` por AICc como modelo de control. Con la serie completa puede elegir una especificación distinta, que queda registrada cada mes.
4. Proyecta 12 meses con intervalos al 80% y 95% y añade el resultado a `resultados/proyecciones_historico.csv`.
5. Compara las proyecciones ya vencidas con el dato real publicado (MAE, RMSE, SMAPE y cobertura del IC 95% por horizonte), lo que da una evaluación fuera de muestra real.

Un script en Python reestima el mismo ARIMA(3,1,2) con `statsmodels` sobre los mismos datos y comprueba que la proyección coincide con la de R.

La última proyección y la evaluación acumulada están en **[resultados/RESUMEN.md](resultados/RESUMEN.md)**.

Nota: la actualización mensual usa toda la serie desde 1994, mientras que el trabajo original se estimó con la muestra 2007–2026. Por eso sus cifras no coinciden exactamente con las de las tablas anteriores, que corresponden al trabajo entregado.

---

## Paquetes R utilizados

```r
library(tidyverse)    # Manipulación de datos
library(readxl)       # Lectura de Excel
library(forecast)     # ARIMA, auto.arima, forecast
library(tseries)      # Test ADF (adf.test)
library(zoo)          # Series temporales irregulares
library(lubridate)    # Manejo de fechas
library(ggplot2)      # Visualización
library(patchwork)    # Composición de gráficos
library(prophet)      # Modelo Prophet (Meta)
```

Versión de R utilizada: **R 4.x** · Entorno: **RStudio**

La actualización mensual usa `forecast`, `dplyr`, `readr` y `ggplot2` en R, y `pandas` y `statsmodels` en Python.

---

## Hallazgos clave

1. **ARIMA supera ampliamente a Prophet** en esta serie: MAE 12 veces inferior, SMAPE 60 puntos porcentuales menor. La estructura autorregresiva de corto plazo del Euríbor favorece los modelos clásicos frente a la descomposición aditiva de Prophet.

2. **El horizonte óptimo de predicción es 12 meses**: más allá, el IC 95% supera los 6,9 pp de amplitud (cubre casi todo el rango histórico del índice) y la predicción central se estabiliza sin aportar información adicional.

3. **La correlación Pearson (+0,454) entre Euríbor y compraventas es estructuralmente espuria**: refleja la coincidencia temporal entre el boom inmobiliario de 2007–2008 y los máximos del Euríbor, no una relación causal directa.

4. **Validación institucional**: la predicción central del modelo (~3,28% a 12 meses) converge con las proyecciones del BCE de marzo de 2026 (rango implícito 2,6–3,3%), lo que refuerza la idoneidad del enfoque univariante.

5. **La diferencia entre escenario optimista y pesimista** podría suponer más de 30.000 operaciones mensuales de diferencia en el volumen de compraventas.

---

## Limitaciones

- Modelos univariantes: no incorporan variables exógenas (inflación, tipos BCE, expectativas de mercado)
- La relación Euríbor–compraventas se analiza de forma descriptiva, sin modelizar el retardo dinámico (enfoque VAR o modelo de transferencia sería más riguroso)
- Los intervalos de predicción asumen estabilidad estructural del modelo, lo que puede no sostenerse en entornos de alta incertidumbre geopolítica y monetaria
- El análisis histórico 2007–2026 se realizó en un período de predominio hipotecario variable; el giro al tipo fijo desde 2022 modifica parcialmente el mecanismo de transmisión

---

## Referencias

- Banco Central Europeo. (s.f.). *FM.M.U2.EUR.RT.MM.EURIBOR1YD_.HSTA*. Portal de Datos del BCE. https://data.ecb.europa.eu
- Banco Central Europeo. (2026, marzo). *Proyecciones macroeconómicas para la zona del euro*. https://www.ecb.europa.eu/pub/projections/html/ecb.projections202603_ecbstaff~0f1fce70e1.es.html
- Banco de España. (2025a). *Informe de Estabilidad Financiera. Primavera 2025. Capítulo 4*. https://www.bde.es
- Banco de España. (2025b). *Informe de Estabilidad Financiera. Otoño 2025*. https://www.bde.es
- Gavilán, Á. (2024, 18 de noviembre). *El mercado de la vivienda en España: evolución reciente, riesgos y problemas de accesibilidad* [Testimonio ante la Comisión de Vivienda y Agenda Urbana]. Banco de España. https://www.bde.es/f/webbe/GAP/Secciones/SalaPrensa/IntervencionesPublicas/DirectoresGenerales/economia/Arc/IIPP-2024-11-18-gavilan-es-or.pdf
- Instituto Nacional de Estadística. (s.f.). *Estadística de Transmisiones de Derechos de la Propiedad. Tabla 6150*. https://www.ine.es/jaxiT3/Tabla.htm?t=6150

---

## Licencia

Este proyecto se distribuye bajo licencia [MIT](LICENSE). Los datos utilizados proceden de fuentes institucionales de acceso público (BCE e INE) y se utilizan exclusivamente con fines académicos.

---

*Proyecto desarrollado como Trabajo de Análisis de Series Temporales · Julio 2026 · Actualización mensual automática desde diciembre de 2026*
