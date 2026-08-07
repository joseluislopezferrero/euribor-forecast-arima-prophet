# euribor-forecast-arima-prophet
Forecast del Euríbor 12M con ARIMA y Prophet. Análisis de impacto en compraventa de vivienda residencial en España.
# Forecast del Euríbor 12M y su impacto en la compraventa de vivienda residencial en España

![R](https://img.shields.io/badge/Language-R-276DC3?style=flat&logo=r)
![License](https://img.shields.io/badge/License-MIT-green?style=flat)
![Status](https://img.shields.io/badge/Status-Completed-brightgreen?style=flat)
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

### Forecast a 12 meses (mayo 2026 – abril 2027)

| Escenario | Euríbor previsto | Compraventas estimadas |
|-----------|:----------------:|:---------------------:|
| **Neutral** (predicción central) | ~3,27% | 55.000–65.000 op./mes |
| **Optimista** (IC 95% inferior) | ~1,0% | >70.000 op./mes |
| **Pesimista** (IC 95% superior) | ~5,6% | <40.000 op./mes |

La predicción central (~3,28% a 12 meses) converge con las proyecciones del BCE de marzo de 2026 (rango implícito Euríbor 12M: 2,6–3,3%), lo que constituye una **validación institucional externa** del modelo.

---

## Estructura del repositorio

```
euribor-forecast-arima-prophet/
│
├── README.md
│
├── codigo_R/
│   └── proyecto_euribor.R        # Script R completo (todas las fases)
│
├── datos/
│   ├── EURIBOR_12M.xlsx          # Serie Euríbor 12M (BCE, ene 1999 – abr 2026, n=328)
│   └── COMPRAVENTA.xlsx          # Compraventas vivienda (INE, ene 2007 – mar 2026, n=231)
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
│   └── g9_forecast_24meses.png   # Forecast a 24 meses (justificación horizonte)
│
├── memoria/
│   └── MEMORIA_PROYECTO_JLLF.pdf # Documento completo (40 páginas)
│
└── presentacion/
    └── PRESENTACION_JLLF.pptx    # Presentación ejecutiva (defensa oral)
```

---

## Datos utilizados

| Serie | Fuente | Período | Observaciones |
|-------|--------|---------|:-------------:|
| Euríbor 12M (media mensual) | [Portal de Datos BCE](https://data.ecb.europa.eu/data/datasets/FM/FM.M.U2.EUR.RT.MM.EURIBOR1YD_.HSTA) | Ene 1999 – Abr 2026 | 328 |
| Compraventas vivienda residencial | [INE – Tabla 6150](https://www.ine.es/jaxiT3/Tabla.htm?t=6150) | Ene 2007 – Mar 2026 | 231 |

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
- Modelo óptimo: **ARIMA(3,1,2)**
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

*Proyecto desarrollado como Trabajo de Análisis de Series Temporales · Julio 2026*
