"""
build_dataset_consolidado.py
Genera dataset_consolidado_produccion_merma.csv a partir de los CSV del repositorio (data/raw/), reproduciendo la salida del Data Mart BI (vw_Consolidado_Produccion_Ventas_Mermas
+ porcentaje_merma + nivel_alerta + id_tiempo). 
Es el dataset de entrada para la etapa Big Data (Databricks), self-contained en el repos.

Ejecucion (una vez):
    python data/processed/build_dataset_consolidado.py
Determinista.
"""

from __future__ import annotations

import csv
from pathlib import Path

RAW = Path(__file__).resolve().parents[1] / "raw"
OUT = Path(__file__).resolve().parent / "dataset_consolidado_produccion_merma.csv"

def read_dict(fname: str):
    with open(RAW / fname, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))

def as_i(v):
    return int(float(v))


# ---- Diccionarios de conferencia (catalogo) ----
categorias = {r["id_categoria"]: r["nombre_categoria"] for r in read_dict("01_categorias.csv")}
productos  = {r["id_producto"]:  r for r in read_dict("02_productos.csv")}
empleados  = {r["id_empleado"]:  r["nombres_apellidos"] for r in read_dict("04_empleados.csv")}

def clasificar_merma(prod, merm):
    if prod == 0:
        return "SIN PRODUCCION"
    pct = (merm * 100.0) / prod
    if pct == 0:
        return "EXCELENTE (0% MERMA)"
    if pct <= 5.00:
        return "OPTIMO (<= 5%)"
    if pct <= 10.00:
        return "ALERTA MODERADA (5% - 10%)"
    return "CRITICO - SOBREPRODUCCION (> 10%)"

lotes = read_dict("07_lotes_produccion.csv")

out_cols = [
    "id_lote", "id_tiempo", "fecha_produccion", "anio", "mes",
    "id_producto", "codigo_sku", "nombre_producto", "nombre_categoria",
    "tiempo_vida_util_horas", "id_maestro_pastelero", "maestro_pastelero",
    "temperatura_dia_c", "es_dia_festivo", "unidades_producidas",
    "unidades_vendidas", "unidades_mermadas", "costo_produccion_soles",
    "ingreso_venta_soles", "costo_merma_soles", "motivo_merma",
    "porcentaje_merma", "nivel_alerta_merma",
]

with open(OUT, "w", encoding="utf-8", newline="") as f:
    w = csv.DictWriter(f, fieldnames=out_cols)
    w.writeheader()
    for l in lotes:
        p       = productos[l["id_producto"]]
        prod    = as_i(l["unidades_producidas"])
        ven     = as_i(l["unidades_vendidas"])
        mer     = as_i(l["unidades_mermadas"])
        costo_unit  = float(p["costo_produccion_unit"])
        precio_unit = float(p["precio_venta_unit"])
        costo_merma = round(costo_unit * mer, 2)
        pct         = round((mer * 100.0) / prod, 2) if prod else 0.0
        id_tiempo   = int(l["fecha_produccion"].replace("-", ""))
        w.writerow({
            "id_lote": l["id_lote"],
            "id_tiempo": id_tiempo,
            "fecha_produccion": l["fecha_produccion"],
            "anio": l["fecha_produccion"][:4],
            "mes": int(l["fecha_produccion"][5:7]),
            "id_producto": l["id_producto"],
            "codigo_sku": p["codigo_sku"],
            "nombre_producto": p["nombre_producto"],
            "nombre_categoria": categorias[p["id_categoria"]],
            "tiempo_vida_util_horas": p["tiempo_vida_util_horas"],
            "id_maestro_pastelero": l["id_maestro_pastelero"],
            "maestro_pastelero": empleados[l["id_maestro_pastelero"]],
            "temperatura_dia_c": l["temperatura_dia_c"],
            "es_dia_festivo": l["es_dia_festivo"],
            "unidades_producidas": prod,
            "unidades_vendidas": ven,
            "unidades_mermadas": mer,
            "costo_produccion_soles": round(prod * costo_unit, 2),
            "ingreso_venta_soles": round(ven * precio_unit, 2),
            "costo_merma_soles": costo_merma,
            "motivo_merma": l["motivo_merma"].strip() or "Sin merma (Venta total)",
            "porcentaje_merma": pct,
            "nivel_alerta_merma": clasificar_merma(prod, mer),
        })

# ---- Resumen de verificacion ----
import collections
tot_prod    = tot_ven = tot_mer = 0
per_year    = collections.Counter()
per_alerta  = collections.Counter()

for l in lotes:
    p        =  int(l["unidades_producidas"])
    tot_prod += p
    tot_ven  += int(l["unidades_vendidas"])
    tot_mer  += int(l["unidades_mermadas"])
    per_year[l["fecha_produccion"][:4]] += 1
    per_alerta[clasificar_merma(p, int(l["unidades_mermadas"]))] += 1

n = len(lotes)
print(f"Filas escritas: {n}")
print(f"Producidas: {tot_prod:,} | Vendidas: {tot_ven:,} | Mermadas: {tot_mer:,}")
print(f"% merma global: {round(tot_mer*100.0/tot_prod, 2)}%")
print("Por año:", dict(per_year))
print("Nivel alerta:", dict(per_alerta))
print("Output:", OUT)