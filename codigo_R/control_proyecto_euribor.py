"""
Control en Python del script codigo_R/proyecto_euribor.R.

Recalcula con los mismos datos las cifras clave (observaciones, media y
desviación típica del Euríbor, correlación de Pearson, ARIMA(3,1,2) y su
proyección a 12 meses) y las compara con las que guardó el script de R en
salidas_reproduccion/resumen_r.csv.

Uso, desde la raíz del repositorio y después de ejecutar el script de R:
    python codigo_R/control_proyecto_euribor.py
"""

import warnings

import pandas as pd
from statsmodels.tsa.arima.model import ARIMA

warnings.filterwarnings("ignore")

# Euríbor 12M (BCE) desde enero de 1999
eur = pd.read_csv("datos/ECB Data Portal_20260519105141.csv")
eur["fecha"] = pd.to_datetime(eur["DATE"]).dt.to_period("M")
eur = eur.rename(columns={eur.columns[2]: "euribor"})[["fecha", "euribor"]]
eur = eur[eur["fecha"] >= pd.Period("1999-01", "M")].dropna()

# Compraventas (INE), hoja NACIONAL
com = pd.read_excel("datos/COMPRAVENTA VIVIENDAS.xlsm", sheet_name="NACIONAL")
com = com.dropna(subset=["Periodo", "Total"]).drop_duplicates("Periodo", keep="first")
com["fecha"] = pd.PeriodIndex(com["Periodo"].str[:4] + "-" + com["Periodo"].str[5:7], freq="M")
com["compraventas"] = pd.to_numeric(com["Total"])

datos = eur.merge(com[["fecha", "compraventas"]], on="fecha").sort_values("fecha")
y = pd.Series(datos["euribor"].values, index=datos["fecha"])

modelo = ARIMA(y, order=(3, 1, 2), trend="n").fit()
fc = modelo.get_forecast(12).predicted_mean.values

py = {
    "n_euribor": len(eur),
    "n_datos": len(datos),
    "media_euribor": eur["euribor"].mean(),
    "sd_euribor": eur["euribor"].std(),
    "pearson": datos["euribor"].corr(datos["compraventas"]),
    **{f"forecast_h{h}": fc[h - 1] for h in range(1, 13)},
}

r = pd.read_csv("salidas_reproduccion/resumen_r.csv").set_index("concepto")["valor"]
comp = pd.DataFrame({"R": r.reindex(py.keys()), "Python": pd.Series(py)})
comp["diferencia"] = comp["Python"] - comp["R"]
print(comp.round(4).to_string())

# Los datos y estadísticos deben coincidir exactamente; la proyección del
# ARIMA puede diferir algo porque R y statsmodels usan optimizadores distintos.
datos_ok = comp.loc[["n_euribor", "n_datos", "media_euribor", "sd_euribor", "pearson"],
                    "diferencia"].abs().max() < 1e-6
fc_dif = comp.loc[[f"forecast_h{h}" for h in range(1, 13)], "diferencia"].abs().max()
print(f"\nDatos y estadísticos: {'COINCIDEN' if datos_ok else 'NO COINCIDEN'}")
print(f"Proyección ARIMA(3,1,2): diferencia máxima R-Python = {fc_dif:.4f} p.p.")
