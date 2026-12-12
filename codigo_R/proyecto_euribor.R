# ============================================================
# PROYECTO FIN DE CURSO — SERIES TEMPORALES
# Euríbor 12M y Compraventa de Vivienda en España
# Autor: José Luis López Ferrero
#
# Versión reproducible del script del trabajo (diciembre de 2026).
# Diferencias con el script original (Anexo I de la memoria):
#   - Lee los datos de la carpeta datos/ del repositorio, con rutas
#     relativas, en lugar de la carpeta local de OneDrive.
#   - El Euríbor se lee del CSV descargado del BCE y no del Excel
#     «EURIBOR 12M.xlsm», que tenía ocho meses mal (dic-2021 a jul-2022,
#     valores divididos por 10^7). Por eso los resultados coinciden con
#     la columna «Datos corregidos» de la nota de corrección del README,
#     no con las cifras del trabajo entregado.
#   - Se estima el ARIMA(3,1,2) del trabajo y, aparte, se muestra qué
#     modelo elige auto.arima con los datos corregidos.
#   - Las fechas de la proyección se calculan a partir del último dato
#     de la muestra (en el original estaban fijadas a mano).
#   - Se han quitado las pruebas de carga de ficheros intermedios.
#   - Los gráficos se guardan en salidas_reproduccion/ para no
#     sobrescribir los del trabajo entregado (carpeta graficos/).
#
# Uso: abrir el proyecto en RStudio con el directorio de trabajo en la
# raíz del repositorio, o desde una terminal en esa carpeta:
#   Rscript codigo_R/proyecto_euribor.R
# ============================================================

# PASO 1: PAQUETES (instalar solo la primera vez)
# install.packages(c("dplyr","readr","readxl","forecast","tseries","zoo",
#                    "lubridate","ggplot2","patchwork","prophet"))

# PASO 2: CARGAR LIBRERÍAS
suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(readxl)
  library(forecast)
  library(tseries)
  library(zoo)
  library(lubridate)
  library(ggplot2)
  library(patchwork)
})

# PASO 3: RUTAS (relativas a la raíz del repositorio)
f_euribor  <- "datos/ECB Data Portal_20260519105141.csv"
f_compra   <- "datos/COMPRAVENTA VIVIENDAS.xlsm"
salida     <- "salidas_reproduccion/"
dir.create(salida, showWarnings = FALSE)

# PASO 4: CARGAR Y LIMPIAR EL EURÍBOR (media mensual, BCE)
euribor_raw <- read_csv(f_euribor, show_col_types = FALSE)
euribor <- euribor_raw %>%
  transmute(fecha   = floor_date(as.Date(DATE), "month"),
            euribor = as.numeric(.[[3]])) %>%
  filter(!is.na(euribor), fecha >= as.Date("1999-01-01")) %>%
  arrange(fecha)

# CARGAR Y LIMPIAR COMPRAVENTAS (INE, tabla 6150, total nacional)
# La hoja NACIONAL tiene al final un bloque de cinco meses de 2007 que no
# corresponde al total nacional; se conserva la primera aparición de cada mes.
compra_raw <- read_excel(f_compra, sheet = "NACIONAL")
compra <- compra_raw %>%
  filter(!is.na(Periodo), !is.na(Total)) %>%
  distinct(Periodo, .keep_all = TRUE) %>%
  mutate(fecha = as.Date(paste0(substr(Periodo, 1, 4), "-",
                                substr(Periodo, 6, 7), "-01")),
         compraventas = as.numeric(Total)) %>%
  select(fecha, compraventas) %>%
  filter(!is.na(compraventas), !is.na(fecha)) %>%
  arrange(fecha)

# UNIR LOS DOS DATASETS
datos <- euribor %>% inner_join(compra, by = "fecha")

cat("✓ Euríbor:", nrow(euribor), "observaciones (",
    format(min(euribor$fecha), "%m/%Y"), "-", format(max(euribor$fecha), "%m/%Y"), ")\n")
cat("✓ Compraventas:", nrow(compra), "observaciones\n")
cat("✓ Dataset conjunto:", nrow(datos), "observaciones (",
    format(min(datos$fecha), "%m/%Y"), "-", format(max(datos$fecha), "%m/%Y"), ")\n")

inicio_ts <- c(year(min(datos$fecha)), month(min(datos$fecha)))

# ============================================================
# FASE 2 — ANÁLISIS DESCRIPTIVO
# ============================================================

# Gráfico 1: Evolución del Euríbor 12M y de las compraventas
g1 <- ggplot(euribor, aes(x = fecha, y = euribor)) +
  geom_line(color = "#2C5F8A", linewidth = 0.7) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "red", alpha = 0.5) +
  labs(title = "Euríbor 12 meses: evolución histórica (1999–2026)",
       subtitle = "Media mensual. Fuente: BCE",
       x = NULL, y = "Tipo de interés (%)") +
  theme_minimal(base_size = 12)

g2 <- ggplot(compra, aes(x = fecha, y = compraventas)) +
  geom_line(color = "#8A2C2C", linewidth = 0.7) +
  labs(title = "Compraventa de viviendas en España (2007–2026)",
       subtitle = "Número mensual de operaciones. Fuente: INE",
       x = NULL, y = "Nº compraventas") +
  theme_minimal(base_size = 12)

# Estadísticos descriptivos
cat("\n=== EURÍBOR 12M ===\n")
print(summary(euribor$euribor))
cat("Desv. típica:", round(sd(euribor$euribor), 3), "\n")
cat("\n=== COMPRAVENTAS ===\n")
print(summary(datos$compraventas))
cat("Desv. típica:", round(sd(datos$compraventas), 0), "\n")

# Correlación entre ambas variables
cor_val <- cor(datos$euribor, datos$compraventas, method = "pearson")
cat("\n=== CORRELACIÓN EURÍBOR - COMPRAVENTAS ===\n")
cat("Correlación de Pearson:", round(cor_val, 3), "\n")

# Gráfico de dispersión con línea de tendencia
g3 <- ggplot(datos, aes(x = euribor, y = compraventas)) +
  geom_point(alpha = 0.4, color = "#2C5F8A") +
  geom_smooth(method = "lm", formula = y ~ x, color = "#8A2C2C", se = TRUE) +
  labs(title = "Relación entre Euríbor 12M y compraventa de viviendas",
       subtitle = paste0("Correlación de Pearson: ", round(cor_val, 3)),
       x = "Euríbor 12M (%)", y = "Nº compraventas mensuales") +
  theme_minimal(base_size = 12)

# Outliers en compraventas
compra_ts <- ts(datos$compraventas, start = inicio_ts, frequency = 12)
cat("\n=== OUTLIERS COMPRAVENTAS (tsoutliers) ===\n")
print(tsoutliers(compra_ts))

# Compraventas con eventos históricos
g4 <- ggplot(datos, aes(x = fecha, y = compraventas)) +
  geom_line(color = "#8A2C2C", linewidth = 0.7) +
  geom_vline(xintercept = as.Date(c("2008-09-01", "2020-03-01", "2022-06-01")),
             linetype = "dashed", color = "gray40") +
  annotate("text", x = as.Date("2008-09-01"), y = 78000, label = "Crisis\nfinanciera", size = 3, hjust = -0.1) +
  annotate("text", x = as.Date("2020-03-01"), y = 78000, label = "COVID-19", size = 3, hjust = -0.1) +
  annotate("text", x = as.Date("2022-06-01"), y = 78000, label = "Subida\nEuríbor", size = 3, hjust = -0.1) +
  labs(title = "Compraventa de viviendas: eventos históricos relevantes",
       x = NULL, y = "Nº compraventas mensuales") +
  theme_minimal(base_size = 12)

# Euríbor con eventos históricos
g5 <- ggplot(euribor, aes(x = fecha, y = euribor)) +
  geom_line(color = "#2C5F8A", linewidth = 0.7) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "red", alpha = 0.5) +
  geom_vline(xintercept = as.Date(c("2008-09-01", "2016-02-01", "2022-06-01")),
             linetype = "dashed", color = "gray40") +
  annotate("text", x = as.Date("2008-09-01"), y = 5.1, label = "Crisis\nfinanciera", size = 3, hjust = -0.1) +
  annotate("text", x = as.Date("2016-02-01"), y = 5.1, label = "Tipos\nnegativos", size = 3, hjust = -0.1) +
  annotate("text", x = as.Date("2022-06-01"), y = 5.1, label = "BCE sube\ntipos", size = 3, hjust = -0.1) +
  labs(title = "Euríbor 12M: eventos históricos relevantes (1999–2026)",
       subtitle = "Línea roja discontinua = umbral del 0%",
       x = NULL, y = "Tipo de interés (%)") +
  theme_minimal(base_size = 12)

# ============================================================
# FASE 3 — ESTACIONARIEDAD Y MODELO ARIMA
# ============================================================

# Serie del Euríbor en el periodo común con las compraventas
euribor_ts <- ts(datos$euribor, start = inicio_ts, frequency = 12)
descomp <- decompose(euribor_ts, type = "additive")

cat("\n=== TEST ADF — EURÍBOR ===\n");      print(adf.test(euribor_ts))
cat("\n=== TEST ADF — COMPRAVENTAS ===\n"); print(adf.test(compra_ts))
euribor_diff <- diff(euribor_ts, differences = 1)
cat("\n=== TEST ADF — EURÍBOR DIFERENCIADO ===\n"); print(adf.test(euribor_diff))

# Modelo del trabajo: ARIMA(3,1,2)
modelo_arima <- Arima(euribor_ts, order = c(3, 1, 2))
cat("\n=== MODELO DEL TRABAJO: ARIMA(3,1,2) ===\n")
print(summary(modelo_arima))
checkresiduals(modelo_arima, plot = FALSE)

# Selección automática con los datos corregidos (solo informativo)
cat("\n=== auto.arima CON LOS DATOS CORREGIDOS ===\n")
modelo_auto <- auto.arima(euribor_ts, seasonal = TRUE, stepwise = FALSE,
                          approximation = FALSE)
print(modelo_auto)
cat("AICc ARIMA(3,1,2):", round(modelo_arima$aicc, 2),
    "· AICc", as.character(modelo_auto), ":", round(modelo_auto$aicc, 2), "\n")

# Forecast a 12 meses
forecast_arima <- forecast(modelo_arima, h = 12, level = c(80, 95))
fechas_forecast <- seq(max(datos$fecha), by = "month", length.out = 13)[-1]
periodo_txt <- paste(format(fechas_forecast[1], "%m/%Y"), "a", format(fechas_forecast[12], "%m/%Y"))
cat("\n=== PREDICCIONES ARIMA(3,1,2) (", periodo_txt, ") ===\n")
print(forecast_arima)

# ============================================================
# FASE 4 — MODELO PROPHET
# ============================================================
usar_prophet <- requireNamespace("prophet", quietly = TRUE)
if (usar_prophet) {
  df_prophet <- euribor %>% rename(ds = fecha, y = euribor)
  modelo_prophet <- prophet::prophet(df_prophet, seasonality.mode = "additive",
                                     yearly.seasonality = TRUE,
                                     weekly.seasonality = FALSE,
                                     daily.seasonality = FALSE)
  futuro <- prophet::make_future_dataframe(modelo_prophet, periods = 12, freq = "month")
  forecast_prophet <- predict(modelo_prophet, futuro)
} else {
  cat("\nPaquete prophet no instalado: se omite la fase 4.\n")
}

# ============================================================
# FASE 5 — COMPARACIÓN DE MODELOS
# ============================================================
smape <- function(real, pred) mean(2 * abs(real - pred) / (abs(real) + abs(pred))) * 100

metricas <- tibble(
  modelo = "ARIMA(3,1,2)",
  MAE    = accuracy(modelo_arima)[, "MAE"],
  RMSE   = accuracy(modelo_arima)[, "RMSE"],
  SMAPE  = smape(datos$euribor, fitted(modelo_arima))
)
if (usar_prophet) {
  prophet_pred <- forecast_prophet$yhat[1:nrow(df_prophet)]
  prophet_real <- df_prophet$y
  metricas <- bind_rows(metricas, tibble(
    modelo = "Prophet",
    MAE    = mean(abs(prophet_real - prophet_pred)),
    RMSE   = sqrt(mean((prophet_real - prophet_pred)^2)),
    SMAPE  = smape(prophet_real, prophet_pred)))
}
cat("\n=== COMPARACIÓN DE MODELOS ===\n")
print(metricas %>% mutate(across(c(MAE, RMSE, SMAPE), ~ round(.x, 4))))

df_comparacion <- data.frame(fecha = fechas_forecast,
                             arima = as.numeric(forecast_arima$mean))
if (usar_prophet) df_comparacion$prophet <- tail(forecast_prophet$yhat, 12)

df_escenarios <- data.frame(
  fecha     = fechas_forecast,
  neutral   = as.numeric(forecast_arima$mean),
  optimista = as.numeric(forecast_arima$lower[, 2]),   # límite inferior 95%
  pesimista = as.numeric(forecast_arima$upper[, 2])    # límite superior 95%
)
datos_recientes <- euribor %>% filter(fecha >= as.Date("2024-01-01"))

g7 <- ggplot() +
  geom_line(data = datos_recientes, aes(x = fecha, y = euribor), color = "black", linewidth = 0.8) +
  geom_line(data = df_comparacion, aes(x = fecha, y = arima, color = "ARIMA(3,1,2)"), linewidth = 1)
if (usar_prophet) {
  g7 <- g7 + geom_line(data = df_comparacion, aes(x = fecha, y = prophet, color = "Prophet"),
                       linewidth = 1, linetype = "dashed")
}
g7 <- g7 +
  scale_color_manual(values = c("ARIMA(3,1,2)" = "#2C5F8A", "Prophet" = "#8A2C2C")) +
  labs(title = "Comparación de forecasts: ARIMA vs Prophet",
       subtitle = paste("Euríbor 12M — Predicción", periodo_txt),
       x = NULL, y = "Tipo de interés (%)", color = "Modelo") +
  theme_minimal(base_size = 12)

g8 <- ggplot(df_escenarios, aes(x = fecha)) +
  geom_ribbon(aes(ymin = optimista, ymax = pesimista), fill = "#2C5F8A", alpha = 0.15) +
  geom_line(aes(y = pesimista, color = "Pesimista"), linewidth = 1, linetype = "dashed") +
  geom_line(aes(y = neutral,   color = "Neutral"),   linewidth = 1.2) +
  geom_line(aes(y = optimista, color = "Optimista"), linewidth = 1, linetype = "dashed") +
  geom_line(data = datos_recientes, aes(x = fecha, y = euribor), color = "black", linewidth = 0.8) +
  scale_color_manual(values = c("Pesimista" = "#8A2C2C", "Neutral" = "#2C5F8A", "Optimista" = "#2C8A4F")) +
  labs(title = "Escenarios de evolución del Euríbor 12M",
       subtitle = paste("Pesimista · Neutral · Optimista —", periodo_txt),
       x = NULL, y = "Tipo de interés (%)", color = "Escenario") +
  theme_minimal(base_size = 12)

# FORECAST A 24 MESES (justificación del horizonte de 12 meses)
forecast_arima_24 <- forecast(modelo_arima, h = 24, level = c(80, 95))
amplitud <- as.numeric(forecast_arima_24$upper[, 2]) - as.numeric(forecast_arima_24$lower[, 2])
cat("\n=== AMPLITUD DEL IC 95% (puntos porcentuales) ===\n")
for (h in c(6, 12, 18, 24)) cat("Mes", h, ":", round(amplitud[h], 3), "\n")
limite_12 <- time(forecast_arima_24$mean)[12]

# ============================================================
# GUARDAR GRÁFICOS Y RESULTADOS
# ============================================================
guardar <- function(nombre, ancho, alto, expr) {
  png(paste0(salida, nombre), width = ancho, height = alto, res = 120)
  print(expr)
  dev.off()
}
guardar("g1_evolucion.png", 1400, 900, g1 / g2)
guardar("g2_euribor_eventos.png", 1400, 600, g5)
guardar("g3_compra_eventos.png", 1400, 600, g4)
guardar("g4_correlacion.png", 1000, 800, g3)

png(paste0(salida, "g5_descomposicion.png"), width = 1200, height = 900, res = 120)
par(mfrow = c(4, 1), mar = c(2, 4, 1.5, 1))
plot(descomp$x,        col = "#2C5F8A", lwd = 1.5, ylab = "Observada", main = "Descomposición aditiva — Euríbor 12M")
plot(descomp$trend,    col = "#8A2C2C", lwd = 1.5, ylab = "Tendencia")
plot(descomp$seasonal, col = "#2C8A4F", lwd = 1.5, ylab = "Estacionalidad")
plot(descomp$random,   col = "#8A6D2C", lwd = 1.5, ylab = "Residuo")
dev.off()

guardar("g6_forecast_arima.png", 1400, 700,
        autoplot(forecast_arima) +
          labs(title = "Forecast Euríbor 12M — ARIMA(3,1,2)",
               subtitle = "Predicción 12 meses con intervalos de confianza al 80% y 95%",
               x = NULL, y = "Tipo de interés (%)") + theme_minimal(base_size = 12))
guardar("g7_comparacion.png", 1400, 700, g7)
guardar("g8_escenarios.png", 1400, 700, g8)
guardar("g9_forecast_24meses.png", 1400, 700,
        autoplot(forecast_arima_24) +
          geom_vline(xintercept = limite_12, linetype = "dashed", color = "red", linewidth = 0.8) +
          annotate("text", x = limite_12, y = max(forecast_arima_24$upper[, 2]),
                   label = "Límite 12 meses", color = "red", size = 3.5, hjust = 1.1) +
          labs(title = "Forecast ARIMA(3,1,2) a 24 meses",
               subtitle = "La línea roja marca el horizonte de 12 meses",
               x = NULL, y = "Tipo de interés (%)") + theme_minimal(base_size = 12))

# Cifras clave, para el control en Python (codigo_R/control_proyecto_euribor.py)
resumen <- tibble(
  concepto = c("n_euribor", "n_datos", "media_euribor", "sd_euribor", "pearson",
               "aicc_arima312", paste0("forecast_h", 1:12)),
  valor = c(nrow(euribor), nrow(datos), mean(euribor$euribor), sd(euribor$euribor), cor_val,
            modelo_arima$aicc, as.numeric(forecast_arima$mean))
)
write_csv(resumen, paste0(salida, "resumen_r.csv"))
save(euribor, compra, datos, modelo_arima, modelo_auto, forecast_arima,
     df_comparacion, df_escenarios, file = paste0(salida, "resultados_proyecto.RData"))

cat("\n✓ Gráficos y resultados guardados en", salida, "\n")
