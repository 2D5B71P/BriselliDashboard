# Arquitectura tecnológica — Solución Big Data Databricks

Gráfico de arquitectura: arquitectura.png

## Resumen del stack

| Componente | Tecnología | Rol |
| :--- | :--- | :--- |
| **Fuente** | `data/raw/*.csv` (origen) → `data/processed/dataset_consolidado_produccion_merma.csv` | Dataset operativo procesado, generado en el repo con `build_dataset_consolidado.py` |
| **Ingesta** | Databricks **Volume** | Almacenamiento en Unity Catalog (`/Volumes/…/briselli/`) |
| **Proceso** | Apache Spark (PySpark · DataFrame) | Carga, EDA, limpieza, transformación, agregación |
| **Compute** | Cluster **Serverless** Databricks | Ejecución distribuida de los notebooks |
| **Medallion** | Bronze → Silver → Gold | Pipeline en capas de calidad creciente |
| **Persistencia** | Parquet (Snappy) + `saveAsTable()` | Capa Silver en Parquet; capa Gold como **tabla administrada** en Unity Catalog |
| **Consumo** | `display()` / `spark.sql` en Databricks, Power BI | Dashboards e indicadores del negocio |

## Capas Medallion

### 🥉 Bronze — ingesta cruda
- `spark.read.csv` con `inferSchema`, sobre el dataset del Volumen.
- **Escalado de estrés** (volumen Big Data): `crossJoin` para generar réplicas 1× / 50× / 100×
  (20,400 → 1,020,050 → 2,040,100 filas) que ejercitan el motor.
- Inspección de esquema (`printSchema`) y auditoría de nulos / duplicados.

### 🥈 Silver — limpieza y transformación
- `na.fill({motivo_merma: 'Sin merma'})`, `na.drop(columnas críticas)`, `dropDuplicates([id_lote])`.
- `filter` de integridad: `producidas > 0` **y** `producidas = vendidas + mermadas`.
- `select` del subconjunto relevante, `withColumnRenamed` (`temperatura_dia_c → temperatura_c`).
- `withColumn` de métrica derivada: `tasa_absorcion_pct = vendidas*100/producidas`.
- Persistencia en **Parquet (compresión Snappy)** particionado por `anio` y `nombre_categoria`.

### 🥇 Gold — agregados analíticos
- `groupBy(nombre_categoria)` con `agg(sum, round)`:
  produce totales de producción/venta/merma, ingresos (S/), pérdida por merma (S/) y **% de merma**.
- **Persistencia definitiva** en tabla administrada de Unity Catalog vía `saveAsTable()`.

## Flujo de datos
```
data/raw/*.csv ─▶ dataset_consolidado_produccion_merma.csv ─▶ Databricks Volume ─▶ Apache Spark (DataFrames)
                                          │
                                   Bronze → Silver → Gold
                                          │
                              Unity Catalog (saveAsTable)
                                          │
                              Power BI · display · SQL Analytics
```