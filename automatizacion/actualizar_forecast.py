"""
Control en Python de la actualización mensual del forecast del Euríbor 12M.

Reestima el ARIMA(3,1,2) fijo con statsmodels sobre los mismos datos que ha
usado el script de R (resultados/euribor_12m_bce.csv) y compara la proyección
a 12 meses con la del último origen del histórico de R.

Uso, desde la raíz del repositorio y después de ejecutar el script de R:
    python automatizacion/actualizar_forecast.py
"""

import warnings
from pathlib import Path

import pandas as pd
from statsmodels.tsa.arima.model import ARIMA

warnings.filterwarnings("ignore")

HORIZONTE = 12
ORDEN_FIJO = (3, 1, 2)
TOLERANCIA = 0.05          # diferencia máxima admitida, en puntos porcentuales

RES = Path("resultados")
datos = pd.read_csv(RES / "euribor_12m_bce.csv")
hist = pd.read_csv(RES / "proyecciones_historico.csv", dtype={"origen": str, "mes_objetivo": str})

datos["fecha"] = pd.PeriodIndex(datos["fecha"], freq="M")
y = pd.Series(datos["euribor"].values, index=datos["fecha"])
origen = str(y.index[-1])

r_fijo = hist[(hist["origen"] == origen) & (hist["modelo"] == "ARIMA(3,1,2) fijo")]
if r_fijo.empty:
    raise SystemExit(f"No hay proyección de R con origen {origen}; ejecuta antes el script de R.")

modelo = ARIMA(y, order=ORDEN_FIJO, trend="n").fit()
fc = modelo.get_forecast(steps=HORIZONTE)
ic95 = fc.conf_int(alpha=0.05)

py = pd.DataFrame({
    "origen": origen,
    "h": range(1, HORIZONTE + 1),
    "mes_objetivo": [str(p) for p in fc.predicted_mean.index],
    "media_python": fc.predicted_mean.values.round(4),
    "li95_python": ic95.iloc[:, 0].values.round(4),
    "ls95_python": ic95.iloc[:, 1].values.round(4),
})
comp = py.merge(r_fijo[["mes_objetivo", "media", "li95", "ls95"]]
                .rename(columns={"media": "media_r", "li95": "li95_r", "ls95": "ls95_r"}),
                on="mes_objetivo")
comp["dif_media"] = (comp["media_python"] - comp["media_r"]).round(4)
max_dif = comp["dif_media"].abs().max()
comp["coinciden"] = max_dif <= TOLERANCIA

# Se guarda un control por mes de origen
f_control = RES / "control_r_python.csv"
previo = pd.read_csv(f_control, dtype={"origen": str}) if f_control.exists() else pd.DataFrame()
if not previo.empty:
    previo = previo[previo["origen"] != origen]
pd.concat([previo, comp], ignore_index=True).to_csv(f_control, index=False)

print(comp[["mes_objetivo", "media_r", "media_python", "dif_media"]].to_string(index=False))
estado = "COINCIDEN" if max_dif <= TOLERANCIA else "NO COINCIDEN"
print(f"\nR y Python {estado}: diferencia máxima en la media = {max_dif:.4f} p.p. "
      f"(tolerancia {TOLERANCIA} p.p.)")
