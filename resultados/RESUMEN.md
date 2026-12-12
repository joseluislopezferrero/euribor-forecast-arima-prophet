# Actualización mensual del forecast

Último dato del Euríbor 12M (media mensual, BCE): **2026-11 = 3,31%**. Actualizado el 12/12/2026.

Este fichero lo genera `automatizacion/actualizar_forecast.R` cada mes.

| Modelo | Especificación | Mes | Previsión | IC 95% |
|---|---|---|:---:|:---:|
| ARIMA(3,1,2) fijo | ARIMA(3,1,2) | 2026-12 | 3,41% | 3,14% – 3,67% |
| ARIMA(3,1,2) fijo | ARIMA(3,1,2) | 2027-02 | 3,46% | 2,78% – 4,13% |
| ARIMA(3,1,2) fijo | ARIMA(3,1,2) | 2027-05 | 3,52% | 2,25% – 4,78% |
| ARIMA(3,1,2) fijo | ARIMA(3,1,2) | 2027-11 | 3,55% | 1,35% – 5,74% |
| auto.arima | ARIMA(3,1,0)(2,0,0)[12] | 2026-12 | 3,42% | 3,15% – 3,68% |
| auto.arima | ARIMA(3,1,0)(2,0,0)[12] | 2027-02 | 3,52% | 2,84% – 4,20% |
| auto.arima | ARIMA(3,1,0)(2,0,0)[12] | 2027-05 | 3,61% | 2,34% – 4,89% |
| auto.arima | ARIMA(3,1,0)(2,0,0)[12] | 2027-11 | 3,74% | 1,44% – 6,04% |

![Forecast mensual](../graficos/forecast_mensual.png)

## Evaluación fuera de muestra

Todavía no hay proyecciones vencidas: la primera evaluación aparecerá el mes que viene.

![Evolución de las proyecciones](../graficos/evolucion_proyecciones.png)
