# Solución Big Data — Databricks (Apache Spark) — Pastelería Briselli

Documentación del sistema **Big Data** de la Pastelería Briselli sobre **Databricks / Apache Spark**.

Forma la segunda etapa del proyecto
"Implementación de soluciones de BI y Big Data para la optimización de la producción diaria de
postres y tortas perecibles".

---

## Problema de negocio abordado

Los postres y tortas de Briselli son **perecibles** (vida útil 24h–96h). El reto es **decidir cuánto
producir cada día**: producir de más genera mermas (S/) por sobreproducción y caducidad; producir de
menos pierde ventas. La solución Big Data procesa los **20,400 lotes** de producción diaria
(distribuidos y escalados hasta ~2M de registros) para cuantificar la merma, identificar sus causas y
soportar la recomendación de producción.

---

## Estructura de la carpeta `bigdata/`

```
bigdata/
├── README.md                       ← este documento (sistema unificado)
├── ARQUITECTURA.md                 ← descripción textual de la arquitectura
├── arquitectura.png                ← gráfico de arquitectura (imagen)
├── 01_pipeline_medallion.ipynb     ← NOTEBOOK CANÓNICO del sistema (Bronze→Silver→Gold, persistencia) + VISTAS e indicadores
```

El **dataset de entrada** es `data/processed/dataset_consolidado_produccion_merma.csv`, generado desde los
CSV del propio repositorio (`data/raw/`) con el script `data/processed/build_dataset_consolidado.py`. 

---

## Cobertura de los requisitos de la etapa Big Data

| # | Requisito | Dónde se cumple |
| :-- | :--- | :--- |
| 1 | **Identificación de los datos** | Celda 1 del notebook: `data/raw/*.csv` (origen) → `data/processed/dataset_consolidado_produccion_merma.csv` (procesado, generado por `build_dataset_consolidado.py`) + definición de problema/volumen/periodo/granularidad |
| 2 | **Arquitectura** | `arquitectura.svg` / `.png` / `ARQUITECTURA.md` — gráfico del stack Databricks |
| 3 | **Procesamiento con Databricks** | Celdas 2–5: carga del dataset en **DataFrames Apache Spark** (PySpark) y EDA |
| 4 | **Análisis exploratorio (EDA)** | Celda 4: `describe`, auditoría de nulos/duplicados, `groupBy` por categoría/año/alerta |
| 5 | **Limpieza y preparación** | Celda 5 (Silver): `na.fill`, `na.drop`, `dropDuplicates`, `filter`, `select`, `withColumnRenamed`, `withColumn`, `groupBy`, métrica derivada |
| 6 | **Arquitectura Medallion** | Celdas 3 / 5 / 6: capas **Bronze → Silver → Gold** |
| 7 | **Persistencia** | Celda 6: **Parquet Snappy** (Silver) y **tabla administrada en Unity Catalog** vía `saveAsTable()` (Gold) |

---

## Cómo ejecutarlo en Databricks

> **Estado del entorno (verificado con el CLI de Databricks):** workspace AWS de la UPN, usuario
> `n00175451@upn.pe`, catálogo `workspace`, esquema `bd26043`. Ya se creó el **volumen `briselli`** y se
> subió `dataset_consolidado_produccion_merma.csv` a `/Volumes/workspace/bd26043/briselli/`. Los
> notebooks `01_pipeline_medallion` y `02_pipeline_views` ya están en
> `/Users/n00175451@upn.pe/Briselli/`.

Si necesitas recrear el entorno desde cero:

1. **Crear el Volumen** (Unity Catalog): en el UI de Databricks o con el CLI/API:
   ```
   POST /api/2.1/unity-catalog/volumes
   { "name":"briselli", "catalog_name":"workspace", "schema_name":"bd26043",
     "volume_type":"MANAGED" }
   ```
2. **Subir el dataset procesado** al volumen (Files API de UC):
   ```
   PUT /api/2.0/fs/files/Volumes/workspace/bd26043/briselli/dataset_consolidado_produccion_merma.csv
   ```
3. **Subir los notebooks** a `/Users/n00175451@upn.pe/Briselli/` (Workspace → Import).
4. En la **celda de entorno** de `01`, verifica `CATALOGO="workspace"`, `ESQUEMA="bd26043"`,
   `VOLUMEN="briselli"`.
5. Adjunta un clúster **Serverless** (Python) y ejecuta **Run All**; después corre `02` para las vistas.

> La tabla Gold se crea como `workspace.bd26043.gold_merma_categoria_briselli` y queda consultable
> desde SQL Analytics / Power BI. La celda 1 de `02_pipeline_views.ipynb` permite recargarla si se
> ejecuta el notebook de forma independiente.

---

## Datos verificados (basados en el dataset de la etapa BI)

Verificación ejecutada sobre `data/processed/dataset_consolidado_produccion_merma.csv` (20,400 lotes),
generado por `build_dataset_consolidado.py` desde los CSV del repo:

| Métrica | Valor verificado |
| :--- | :--- |
| Registros (lotes) | 20,400 (1,020 días × 20 productos) |
| Columnas | 23 (clave, calendario, producto, producción, costos, alertas) |
| Nulos | **0** (100% completitud) |
| Duplicados en `id_lote` | **0** |
| Consistencia `producidas = vendidas + mermadas` | 20,400 / 20,400 ✓ |
| Unidades producidas / vendidas / mermadas | 592,600 / 550,251 / 42,349 |
| **% de merma global** | **7.15 %** |
| Años | 2024 (7,320) · 2025 (7,300) · 2026 (5,780) |
| Jornadas festivas | 480 (vs. 19,920 normales) |
| Nivel de alerta dominante | CRÍTICO (>10%) — 6,930 lotes |

---

## Stack tecnológico

- **Plataforma:** Databricks Lakehouse (Unity Catalog) -> Apache Spark (PySpark DataFrames).
- **Almacenamiento:** Volumen `briselli` + Parquet (compresión Snappy) + tablas administradas.
- **Datos de origen:** `data/processed/dataset_consolidado_produccion_merma.csv` (100% calidad)