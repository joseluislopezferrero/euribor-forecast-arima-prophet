# ============================================================
# ACTUALIZACIÓN MENSUAL DEL FORECAST DEL EURÍBOR 12M
# Proyecto: euribor-forecast-arima-prophet
# Autor: José Luis López Ferrero
#
# Se ejecuta cada mes desde GitHub Actions (.github/workflows/
# actualizar_forecast.yml). También puede ejecutarse a mano desde
# la raíz del repositorio:
#   Rscript automatizacion/actualizar_forecast.R
#   Rscript automatizacion/actualizar_forecast.R --csv=ruta.csv   (datos locales)
#   Rscript automatizacion/actualizar_forecast.R --forzar         (rehace el mes)
# ============================================================

suppressPackageStartupMessages({
  library(forecast)
  library(dplyr)
  library(readr)
  library(ggplot2)
})

# ------------------------------------------------------------
# CONFIGURACIÓN (las decisiones del proyecto están aquí)
# ------------------------------------------------------------
INICIO_MUESTRA <- c(1994, 1)      # Decisión 1: toda la serie disponible del BCE
HORIZONTE      <- 12              # Proyección a 12 meses
ORDEN_FIJO     <- c(3, 1, 2)      # Decisión 2: ARIMA(3,1,2) fijo como modelo principal
USAR_AUTO      <- TRUE            # Decisión 2: auto.arima (AICc) como modelo de control
URL_BCE <- paste0("https://data-api.ecb.europa.eu/service/data/FM/",
                  "M.U2.EUR.RT.MM.EURIBOR1YD_.HSTA?format=csvdata")

DIR_RES  <- "resultados"
DIR_GRAF <- "graficos"
F_DATOS  <- file.path(DIR_RES, "euribor_12m_bce.csv")
F_HIST   <- file.path(DIR_RES, "proyecciones_historico.csv")
F_EVAL   <- file.path(DIR_RES, "evaluacion.csv")
F_EVALR  <- file.path(DIR_RES, "evaluacion_resumen.csv")
F_RESUM  <- file.path(DIR_RES, "RESUMEN.md")

dir.create(DIR_RES, showWarnings = FALSE)
dir.create(DIR_GRAF, showWarnings = FALSE)

args   <- commandArgs(trailingOnly = TRUE)
forzar <- "--forzar" %in% args
csv_local <- sub("^--csv=", "", args[grepl("^--csv=", args)])

# ------------------------------------------------------------
# 1. DATOS: descarga del BCE (o fichero local para pruebas)
# ------------------------------------------------------------
leer_datos <- function() {
  if (length(csv_local) == 1) {
    raw <- read_csv(csv_local, show_col_types = FALSE)
  } else {
    raw <- read_csv(URL_BCE, show_col_types = FALSE)
  }
  if (all(c("TIME_PERIOD", "OBS_VALUE") %in% names(raw))) {
    # Formato de la API del BCE (csvdata): TIME_PERIOD = "2026-11"
    df <- raw %>% transmute(fecha = as.Date(paste0(TIME_PERIOD, "-01")),
                            euribor = as.numeric(OBS_VALUE))
  } else {
    # Formato de la descarga manual del portal (el CSV de la carpeta datos/)
    df <- raw %>% transmute(fecha = as.Date(format(as.Date(DATE), "%Y-%m-01")),
                            euribor = as.numeric(.[[3]]))
  }
  df %>% filter(!is.na(euribor)) %>% arrange(fecha)
}

euribor <- leer_datos() %>%
  filter(fecha >= as.Date(sprintf("%d-%02d-01", INICIO_MUESTRA[1], INICIO_MUESTRA[2])))

origen <- max(euribor$fecha)               # último mes con dato publicado
origen_txt <- format(origen, "%Y-%m")
cat("Último dato disponible:", origen_txt, "=",
    round(tail(euribor$euribor, 1), 4), "% ·", nrow(euribor), "observaciones\n")

# ¿Ya se hizo la proyección con este último dato?
hist_prev <- if (file.exists(F_HIST)) read_csv(F_HIST, show_col_types = FALSE,
                                              col_types = cols(.default = "c")) else NULL
if (!forzar && !is.null(hist_prev) && origen_txt %in% hist_prev$origen) {
  cat("Sin dato nuevo: la proyección con origen", origen_txt,
      "ya está en el histórico. No se cambia nada.\n")
  quit(save = "no", status = 0)
}
if (!is.null(hist_prev)) hist_prev <- hist_prev %>% filter(origen != origen_txt)

write_csv(euribor %>% mutate(fecha = format(fecha, "%Y-%m")), F_DATOS)

y <- ts(euribor$euribor, start = c(as.integer(format(min(euribor$fecha), "%Y")),
                                   as.integer(format(min(euribor$fecha), "%m"))),
        frequency = 12)

# ------------------------------------------------------------
# 2. MODELOS
# ------------------------------------------------------------
modelos <- list()
modelos[["ARIMA(3,1,2) fijo"]] <- Arima(y, order = ORDEN_FIJO, include.constant = FALSE)
if (USAR_AUTO) {
  modelos[["auto.arima"]] <- auto.arima(y, seasonal = TRUE, stepwise = FALSE,
                                        approximation = FALSE)
}

meses_obj <- seq(origen, by = "month", length.out = HORIZONTE + 1)[-1]

filas <- lapply(names(modelos), function(nm) {
  m  <- modelos[[nm]]
  fc <- forecast(m, h = HORIZONTE, level = c(80, 95))
  lb <- Box.test(residuals(m), lag = 24, type = "Ljung-Box",
                 fitdf = length(coef(m)))$p.value
  tibble(
    fecha_ejecucion = format(Sys.Date(), "%Y-%m-%d"),
    origen          = origen_txt,
    ultimo_dato     = round(tail(euribor$euribor, 1), 4),
    modelo          = nm,
    especificacion  = as.character(m),
    aicc            = round(m$aicc, 2),
    ljungbox_p      = round(lb, 4),
    h               = seq_len(HORIZONTE),
    mes_objetivo    = format(meses_obj, "%Y-%m"),
    media           = round(as.numeric(fc$mean), 4),
    li80            = round(as.numeric(fc$lower[, 1]), 4),
    ls80            = round(as.numeric(fc$upper[, 1]), 4),
    li95            = round(as.numeric(fc$lower[, 2]), 4),
    ls95            = round(as.numeric(fc$upper[, 2]), 4)
  )
})
nuevas <- bind_rows(filas)

historico <- bind_rows(hist_prev, nuevas %>% mutate(across(everything(), as.character))) %>%
  arrange(origen, modelo, as.integer(h))
write_csv(historico, F_HIST)
cat("Proyección añadida al histórico (", nrow(nuevas), "filas )\n")
print(nuevas %>% filter(h %in% c(1, 3, 6, 12)) %>%
        select(modelo, especificacion, mes_objetivo, media, li95, ls95))

# ------------------------------------------------------------
# 3. EVALUACIÓN: proyecciones pasadas frente al dato real
# ------------------------------------------------------------
smape <- function(real, pred) mean(2 * abs(real - pred) / (abs(real) + abs(pred))) * 100

hist_num <- historico %>%
  mutate(across(c(h, media, li95, ls95), as.numeric))
evaluacion <- hist_num %>%
  inner_join(euribor %>% transmute(mes_objetivo = format(fecha, "%Y-%m"), real = euribor),
             by = "mes_objetivo") %>%
  mutate(error = round(real - media, 4),
         dentro_ic95 = real >= li95 & real <= ls95) %>%
  select(origen, modelo, especificacion, h, mes_objetivo, media, li95, ls95,
         real, error, dentro_ic95)
write_csv(evaluacion, F_EVAL)

resumen_eval <- evaluacion %>%
  group_by(modelo, h) %>%
  summarise(n = n(), MAE = mean(abs(error)), RMSE = sqrt(mean(error^2)),
            SMAPE = smape(real, media), cobertura_ic95 = mean(dentro_ic95),
            .groups = "drop") %>%
  mutate(across(c(MAE, RMSE, SMAPE, cobertura_ic95), ~ round(.x, 4)))
write_csv(resumen_eval, F_EVALR)

# ------------------------------------------------------------
# 4. GRÁFICOS
# ------------------------------------------------------------
recientes <- euribor %>% filter(fecha >= seq(origen, by = "-5 years", length.out = 2)[2])
fijo <- nuevas %>% filter(modelo == "ARIMA(3,1,2) fijo") %>%
  mutate(fecha = as.Date(paste0(mes_objetivo, "-01")))
g1 <- ggplot() +
  geom_ribbon(data = fijo, aes(x = fecha, ymin = li95, ymax = ls95), fill = "#2C5F8A", alpha = 0.15) +
  geom_ribbon(data = fijo, aes(x = fecha, ymin = li80, ymax = ls80), fill = "#2C5F8A", alpha = 0.25) +
  geom_line(data = recientes, aes(x = fecha, y = euribor), color = "black", linewidth = 0.8) +
  geom_line(data = fijo, aes(x = fecha, y = media, color = "ARIMA(3,1,2) fijo"), linewidth = 1.1) +
  geom_hline(yintercept = 0, linetype = "dashed", color = "red", alpha = 0.5) +
  labs(title = paste0("Forecast Euríbor 12M a 12 meses · último dato ", origen_txt),
       subtitle = "Intervalos de confianza al 80% y 95%. Fuente: BCE",
       x = NULL, y = "Tipo de interés (%)", color = "Modelo") +
  theme_minimal(base_size = 12) + theme(legend.position = "bottom")
if (USAR_AUTO) {
  auto <- nuevas %>% filter(modelo == "auto.arima") %>%
    mutate(fecha = as.Date(paste0(mes_objetivo, "-01")),
           serie = paste0("auto.arima: ", especificacion))
  g1 <- g1 + geom_line(data = auto, aes(x = fecha, y = media, color = serie),
                       linewidth = 1, linetype = "dashed")
}
g1 <- g1 + scale_color_manual(values = c("#2C5F8A", "#8A2C2C"))
ggsave(file.path(DIR_GRAF, "forecast_mensual.png"), g1, width = 11.7, height = 5.8, dpi = 120)

# Evolución de las proyecciones centrales del modelo fijo, una línea por mes de origen
trayectorias <- hist_num %>% filter(modelo == "ARIMA(3,1,2) fijo") %>%
  mutate(fecha = as.Date(paste0(mes_objetivo, "-01")))
g2 <- ggplot() +
  geom_line(data = recientes, aes(x = fecha, y = euribor), color = "black", linewidth = 0.9) +
  geom_line(data = trayectorias, aes(x = fecha, y = media, group = origen, color = origen),
            linewidth = 0.7, alpha = 0.85) +
  labs(title = "Cómo cambia la proyección a 12 meses de un mes a otro",
       subtitle = "ARIMA(3,1,2) fijo · cada línea es la proyección hecha con el dato de un mes",
       x = NULL, y = "Tipo de interés (%)", color = "Último dato") +
  theme_minimal(base_size = 12)
ggsave(file.path(DIR_GRAF, "evolucion_proyecciones.png"), g2, width = 11.7, height = 5.8, dpi = 120)

# ------------------------------------------------------------
# 5. RESUMEN EN MARKDOWN (se enlaza desde el README)
# ------------------------------------------------------------
fmt <- function(x) formatC(as.numeric(x), format = "f", digits = 2, decimal.mark = ",")
tabla_fc <- nuevas %>% filter(h %in% c(1, 3, 6, 12)) %>%
  transmute(linea = paste0("| ", modelo, " | ", especificacion, " | ", mes_objetivo, " | ",
                           fmt(media), "% | ", fmt(li95), "% – ", fmt(ls95), "% |"))
lineas <- c(
  "# Actualización mensual del forecast",
  "",
  paste0("Último dato del Euríbor 12M (media mensual, BCE): **", origen_txt, " = ",
         fmt(tail(euribor$euribor, 1)), "%**. Actualizado el ", format(Sys.Date(), "%d/%m/%Y"), "."),
  "",
  "Este fichero lo genera `automatizacion/actualizar_forecast.R` cada mes.",
  "",
  "| Modelo | Especificación | Mes | Previsión | IC 95% |",
  "|---|---|---|:---:|:---:|",
  tabla_fc$linea,
  "",
  "![Forecast mensual](../graficos/forecast_mensual.png)",
  ""
)
if (nrow(resumen_eval) > 0) {
  te <- resumen_eval %>% filter(h %in% c(1, 3, 6, 12)) %>%
    transmute(l = paste0("| ", modelo, " | ", h, " | ", n, " | ", fmt(MAE), " | ",
                         fmt(RMSE), " | ", fmt(SMAPE), "% | ", fmt(100 * cobertura_ic95), "% |"))
  lineas <- c(lineas,
    "## Evaluación fuera de muestra",
    "",
    "Errores de las proyecciones ya vencidas frente al dato real publicado.",
    "",
    "| Modelo | h | n | MAE | RMSE | SMAPE | Cobertura IC 95% |",
    "|---|:---:|:---:|:---:|:---:|:---:|:---:|",
    te$l, "")
} else {
  lineas <- c(lineas, "## Evaluación fuera de muestra", "",
              "Todavía no hay proyecciones vencidas: la primera evaluación aparecerá el mes que viene.", "")
}
lineas <- c(lineas, "![Evolución de las proyecciones](../graficos/evolucion_proyecciones.png)")
writeLines(lineas, F_RESUM)

cat("✓ Actualización terminada\n")
