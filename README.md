# BriselliDashboard — Inteligencia de Negocios para Pastelería Briselli

**Objetivo del proyecto:** Implementación de soluciones de Inteligencia de Negocios y Big Data para la
**optimización de la producción diaria de postres y tortas perecederas** en la Pastelería Briselli
(sede Los Olivos, Lima – Perú).

El proyecto tiene **dos etapas**:

- **Etapa BI:** una base de datos operativa (OLTP), la limpieza y transformación de
  datos, un **Data Mart dimensional tipo estrella** (Kimball) y un dashboard en **Power BI** con
  indicadores que responden al problema de negocio (reducir mermas por sobreproducción y caducidad
  de productos frescos).
- **Etapa Big Data:** procesamiento distribuido con **Databricks / Apache Spark** del mismo
  dataset (escalado hasta ~2M de registros), con arquitectura **Medallion (Bronze → Silver → Gold)**,
  EDA, limpieza de DataFrames, persistencia en Unity Catalog e indicadores.

---

## Alcance del problema de negocio

Los postres y tortas de Briselli son **perecederos** (vida útil entre 24h y 48h para la cadena de frío).
El reto principal es **decidir cuánto producir cada día**: producir de más genera mermas por
caducidad/resecamiento (pérdida económica), y producir de menos pierde ventas. La solución BI
cuantifica la merma, identifica sus causas y recomienda órdenes de producción diarias.

---

## Estructura del repositorio

```
BriselliDashboard/
├── README.md                          ← Este documento
├── diagrama.png                       ← Modelo dimensional (constelación de hechos)
├── data/
│   └── raw/                           ← Datos de origen (CSV, UTF-8)
│       ├── 01_categorias.csv          (4 categorías)
│       ├── 02_productos.csv           (20 productos / SKUs)
│       ├── 03_insumos.csv             (9 insumos y stock)
│       ├── 04_empleados.csv           (5 empleados)
│       ├── 05_clientes.csv            (4,000 clientes)
│       ├── 06_compras_insumos.csv     (compras de insumos)
│       ├── 07_lotes_produccion.csv    (20,400 lotes de producción y mermas)
│       ├── 08_ventas_cabecera.csv     (40,000 boletas — cabecera)
│       ├── 09_ventas_detalle.csv      (40,000 líneas de venta)
│       └── Ficha_Procedencia.md       ← Procedencia/volumen/autorización del dataset
│   └── processed/
│       ├── build_dataset_consolidado.py               ← Genera el dataset procesado desde data/raw/
│       └── dataset_consolidado_produccion_merma.csv  ← Entrada de la etapa Big Data (23 cols, 20,400 lotes)
├── sql/
│   ├── 01_create_schema.sql           ← Esquema OLTP: BD_Pasteleria_Briselli (9 tablas)
│   ├── 02_load_data.sql               ← Carga batch de los 9 CSV (BULK INSERT)
│   ├── 03_create_utils.sql            ← Funciones, vista, trigger y SP de automatización
│   ├── 04_create_datamart.sql         ← Data Mart + modelo estrella + ETL almacenado
│   └── 05_etl.sql                     ← Demo de alertas, recomendación y funciones
├── bi/
│   └── Briselli.pbix                  ← Reporte Power BI (modelo + dashboard)
└── bigdata/                           ← Etapa Big Data (Databricks / Spark)
    ├── README.MD                      ← Documento sobre la solución Big Data
    ├── ARQUITECTURA.MD                ← Documento sobre arquitectura
    ├── arquitectura.png               ← Gráfico de arquitectura Medallion
    ├── 01_pipeline_medallion.ipynb    ← Notebook canónico (Bronze→Silver→Gold, persistencia, ETL, visualizaciones)
    ├── KP1-Visualisation.png          ← Gráfico renderizado por la visualización en KP1.
    ├── KP4-Visualisation.png          ← Gráfico renderizado por la visualización en KP4.
└── experimentos/                      ← Experimentos
    ├── experimentos.docx              ← Documentación sobre experimentos realizados
```

---

## Arquitectura de la solución

```
┌───────────────────────┐      ┌───────────────────────────────────────┐
│  FUENTES (CSV)        │      │   BD_Pasteleria_Briselli (OLTP)      │
│  data/raw/*.csv       │ ───▶ │   Categoria, Producto, Insumo,       │
│  (UTF-8, batch)       │      │   Empleado, Cliente, Compra_Insumo,  │
└───────────────────────┘      │   Lote_Produccion_Diaria,            │
         │ 02_load_data.sql    │   Venta_Cabecera, Venta_Detalle      │
         ▼                      └───────────────────────────────────────┘
                                              │
                             04_create_datamart.sql  (usp_Ejecutar_ETL_Briselli)
                                              ▼
                              ┌───────────────────────────┐
                              │  DATAMART_BRISELLI        │
                              │  Datos anonimizados       │
                              └───────────────────────────┘
                                              │
                                              ▼
                              ┌───────────────────────────┐
                              │      Power BI (pbix)      │
                              └───────────────────────────┘
```

---

## Indicadores principales (KPIs del problema de negocio)

- **% de merma global por categoría y producto** (target: ≤ 5% óptimo; >10% crítico).
- **Pérdida económica por merma (S/)** por producto, categoría, día y maestro pastelero.
- **Unidades producidas vs. vendidas vs. mermadas** por día y jornada (normal/festiva).
- **Cantidad óptima a hornear** (recomendación del SP `usp_RecomendarProduccionDiaria`).
- **Ventas y método de pago / canal** (tienda física vitrina) por cliente y periodo.
- **Motivos de merma** (caducidad de crema/fruta, resecamiento en vitrina, sobreproducción).

---

## Resultados verificados (dataset)

Verificación ejecutada sobre los archivos en `data/raw/` (2024-01-01 → 2026-10-16, 1,020 jornadas):

| Métrica | Valor verificado | Coherencia |
|---|---|---|
| Lotes de producción | 20,400 (1,020 días × 20 productos) | ✅ coincide con Ficha_Procedencia |
| Unidades producidas | 592,600 | |
| Unidades vendidas | 550,251 | |
| Unidades mermadas | 42,349 | |
| **% de merma global** | **7.15 %** | ⚠️ por encima del óptimo (5%) → justifica el proyecto |
| Boletas de venta | 40,000 | ✅ coincide |
| Total ventas (detalle, S/) | 1,459,912 | |
| Precios detalle vs. catálogo | 0 discrepancias (40,000/40,000) | ✅ |
| Clientes | 4,000 (nombres 1955–2008) | ✅ |
| Productos / categorías | 20 productos, 4 categorías | |

---

## Cómo ejecutar el proyecto BI

> Se requieren **SQL Server** (SSMS) y **Power BI Desktop**.

1. **Crear la base OLTP y cargar datos:**
   ```sql
   -- En SSMS, en orden:
   -- 1. Ajustar @BasePath en 02_load_data.sql a la ruta real de data/raw/
   -- 2. Ejecutar
   sql/01_create_schema.sql
   sql/02_load_data.sql        -- carga los 9 CSV
   sql/03_create_utils.sql     -- funciones, vista, trigger y SP
   ```
2. **Crear y poblar el Data Mart (extrae de la OLTP, aplica ETL y anonimiza):**
   ```sql
   sql/04_create_datamart.sql  -- crea DATAMART_BRISELLI y ejecuta usp_Ejecutar_ETL_Briselli
   ```
3. **Demo de automatización (trigger, recomendación y funciones):**
   ```sql
   sql/05_etl.sql
   ```
4. **Abrir el dashboard:**
   Abrir `bi/Briselli.pbix` en Power BI Desktop (conexión a `DATAMART_BRISELLI`) y
   refrescar los datos.

---

## Contexto académico

Dataset operativo modelado con autorización para fines exclusivos de investigación académica en el
curso **Base de Datos Avanzadas y Big Data (NRC 26043)** — Universidad Privada del Norte (UPN).
Detalles de procedencia, volumen y periodo en [`data/raw/Ficha_Procedencia.md`](data/raw/Ficha_Procedencia.md).