-- =================================================================================
-- SCRIPT: 04_create_datamart.sql
-- DESCRIPCIÓN: Creación del Data Mart Dimensional (DATAMART_BRISELLI) y su proceso
--             automatizado de Extracción, Transformación y Carga (ETL) desde la
--             Base de Datos Madre BD_Pasteleria_Briselli.
-- =================================================================================

USE master;
GO

IF DB_ID('DATAMART_BRISELLI') IS NOT NULL
BEGIN
    ALTER DATABASE DATAMART_BRISELLI SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE DATAMART_BRISELLI;
END
GO

CREATE DATABASE DATAMART_BRISELLI;
GO

USE DATAMART_BRISELLI;
GO

/* =================================================================================
   SECCIÓN 1: CREACIÓN DE TABLAS DE DIMENSIONES (CONTEXTO DEL NEGOCIO)
   Comentario: Diseñadas bajo la metodología de Ralph Kimball vista en clase.
================================================================================= */

-- 1.1 Dimensión Tiempo (Para analizar por año, trimestre, mes, día de semana y campañas)
CREATE TABLE dbo.Dim_Tiempo (
    id_tiempo INT PRIMARY KEY,              -- Formato YYYYMMDD (Ej: 20261021)
    fecha DATE NOT NULL,
    anio INT NOT NULL,
    trimestre VARCHAR(15) NOT NULL,
    mes INT NOT NULL,
    nombre_mes VARCHAR(20) NOT NULL,
    dia_semana VARCHAR(20) NOT NULL,
    es_fin_de_semana VARCHAR(15) NOT NULL,  -- 'Fin de Semana' / 'Día de Semana'
    tipo_jornada VARCHAR(30) NOT NULL       -- 'Campaña Festiva' / 'Jornada Normal'
);

-- 1.2 Dimensión Producto (Catálogo de tortas, porciones de vitrina y bocaditos)
CREATE TABLE dbo.Dim_Producto (
    id_producto INT PRIMARY KEY,
    codigo_sku VARCHAR(15) NOT NULL,
    nombre_producto VARCHAR(100) NOT NULL,
    nombre_categoria VARCHAR(60) NOT NULL,
    cadena_frio VARCHAR(25) NOT NULL,       -- 'Requiere Refrigeración' / 'Ambiente'
    tiempo_vida_util_horas INT NOT NULL,
    costo_unitario DECIMAL(10,2) NOT NULL,
    precio_venta DECIMAL(10,2) NOT NULL
);

-- 1.3 Dimensión Cliente (Con DNI Anonimizado cumpliendo Gobierno y Ética de Datos)
CREATE TABLE dbo.Dim_Cliente (
    id_cliente INT PRIMARY KEY,
    dni_anonimizado VARCHAR(8) NOT NULL,    -- Ejemplo: '43****21'
    nombre_completo VARCHAR(150) NOT NULL,
    genero VARCHAR(15) NOT NULL,
    rango_edad VARCHAR(30) NOT NULL,        -- '18-25 años', '26-40 años', '41+ años'
    distrito VARCHAR(50) NOT NULL,
    tipo_cliente VARCHAR(30) NOT NULL
);

-- 1.4 Dimensión Empleado (Maestros Pasteleros y Cajeros)
CREATE TABLE dbo.Dim_Empleado (
    id_empleado INT PRIMARY KEY,
    nombres_apellidos VARCHAR(100) NOT NULL,
    cargo VARCHAR(50) NOT NULL,
    turno VARCHAR(20) NOT NULL
);
GO

/* =================================================================================
   SECCIÓN 2: CREACIÓN DE TABLAS DE HECHOS E ÍNDICES COLUMNSTORE
   Comentario: Centralizan las métricas cuantitativas de mermas, producción y ventas,
   optimizadas con índices Columnstore para que Power BI responda en < 3 segundos.
================================================================================= */

-- 2.1 Tabla de Hechos 1: Producción Diaria, Ventas y Mermas de Pastelería
CREATE TABLE dbo.Fact_Produccion_Merma (
    id_fact_produccion BIGINT IDENTITY(1,1) PRIMARY KEY,
    id_tiempo INT NOT NULL REFERENCES dbo.Dim_Tiempo(id_tiempo),
    id_producto INT NOT NULL REFERENCES dbo.Dim_Producto(id_producto),
    id_maestro_pastelero INT NOT NULL REFERENCES dbo.Dim_Empleado(id_empleado),
    temperatura_dia_c DECIMAL(4,1) NOT NULL,
    unidades_producidas INT NOT NULL,
    unidades_vendidas INT NOT NULL,
    unidades_mermadas INT NOT NULL,
    costo_produccion_soles DECIMAL(10,2) NOT NULL,
    ingreso_venta_soles DECIMAL(10,2) NOT NULL,
    costo_merma_soles DECIMAL(10,2) NOT NULL,
    porcentaje_merma DECIMAL(5,2) NOT NULL,
    nivel_alerta_merma VARCHAR(35) NOT NULL,
    motivo_merma VARCHAR(80) NOT NULL
);

-- 2.2 Tabla de Hechos 2: Ventas Detalladas por Cliente (Tickets / Boletas)
CREATE TABLE dbo.Fact_Ventas_Cliente (
    id_fact_venta BIGINT IDENTITY(1,1) PRIMARY KEY,
    id_tiempo INT NOT NULL REFERENCES dbo.Dim_Tiempo(id_tiempo),
    id_cliente INT NOT NULL REFERENCES dbo.Dim_Cliente(id_cliente),
    id_producto INT NOT NULL REFERENCES dbo.Dim_Producto(id_producto),
    id_cajero INT NOT NULL REFERENCES dbo.Dim_Empleado(id_empleado),
    metodo_pago VARCHAR(30) NOT NULL,
    canal_venta VARCHAR(30) NOT NULL,
    cantidad_comprada INT NOT NULL,
    monto_subtotal_soles DECIMAL(10,2) NOT NULL
);

-- Índices Columnstore para acelerar consultas OLAP en Power BI (Cumple RNF-01 < 3s)
CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_Fact_Produccion_Merma
ON dbo.Fact_Produccion_Merma (
    id_tiempo, id_producto, id_maestro_pastelero, unidades_producidas, 
    unidades_vendidas, unidades_mermadas, costo_produccion_soles, ingreso_venta_soles, costo_merma_soles
);

CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_Fact_Ventas_Cliente
ON dbo.Fact_Ventas_Cliente (
    id_tiempo, id_cliente, id_producto, cantidad_comprada, monto_subtotal_soles
);
GO

/* =================================================================================
   SECCIÓN 3: PROCEDIMIENTO ALMACENADO ETL (EXTRACCIÓN, TRANSFORMACIÓN Y CARGA)
   Comentario: Extrae los datos de BD_Pasteleria_Briselli, aplica reglas de calidad,
   transforma textos, anonimiza los DNI de los 4,000 clientes y carga el Data Mart.
================================================================================= */
CREATE OR ALTER PROCEDURE dbo.usp_Ejecutar_ETL_Briselli
AS
BEGIN
    SET NOCOUNT ON;
    SET LANGUAGE Spanish;

    -- 1. Limpiar tablas antes de la recarga completa
    DELETE FROM dbo.Fact_Ventas_Cliente;
    DELETE FROM dbo.Fact_Produccion_Merma;
    DELETE FROM dbo.Dim_Empleado;
    DELETE FROM dbo.Dim_Cliente;
    DELETE FROM dbo.Dim_Producto;
    DELETE FROM dbo.Dim_Tiempo;

    -- 2. Cargar Dim_Tiempo
    INSERT INTO dbo.Dim_Tiempo (id_tiempo, fecha, anio, trimestre, mes, nombre_mes, dia_semana, es_fin_de_semana, tipo_jornada)
    SELECT DISTINCT
        CAST(CONVERT(VARCHAR(8), fecha_produccion, 112) AS INT) AS id_tiempo,
        fecha_produccion,
        YEAR(fecha_produccion) AS anio,
        CONCAT('Trimestre ', DATEPART(QUARTER, fecha_produccion)) AS trimestre,
        MONTH(fecha_produccion) AS mes,
        UPPER(LEFT(DATENAME(MONTH, fecha_produccion), 1)) + LOWER(SUBSTRING(DATENAME(MONTH, fecha_produccion), 2, 20)) AS nombre_mes,
        UPPER(LEFT(DATENAME(WEEKDAY, fecha_produccion), 1)) + LOWER(SUBSTRING(DATENAME(WEEKDAY, fecha_produccion), 2, 20)) AS dia_semana,
        CASE WHEN DATEPART(WEEKDAY, fecha_produccion) IN (6, 7) THEN 'Fin de Semana' ELSE 'Día de Semana' END,
        CASE WHEN MAX(CAST(es_dia_festivo AS INT)) = 1 THEN 'Campaña Festiva' ELSE 'Jornada Normal' END
    FROM BD_Pasteleria_Briselli.dbo.Lote_Produccion_Diaria
    GROUP BY fecha_produccion;

    -- 3. Cargar Dim_Producto
    INSERT INTO dbo.Dim_Producto (id_producto, codigo_sku, nombre_producto, nombre_categoria, cadena_frio, tiempo_vida_util_horas, costo_unitario, precio_venta)
    SELECT 
        p.id_producto,
        p.codigo_sku,
        p.nombre_producto,
        c.nombre_categoria,
        CASE WHEN c.requiere_cadena_frio = 1 THEN 'Requiere Refrigeración' ELSE 'Ambiente' END,
        p.tiempo_vida_util_horas,
        p.costo_produccion_unit,
        p.precio_venta_unit
    FROM BD_Pasteleria_Briselli.dbo.Producto p
    INNER JOIN BD_Pasteleria_Briselli.dbo.Categoria c ON p.id_categoria = c.id_categoria;

    -- 4. Cargar Dim_Cliente (Aplicando la función de Anonimización de DNI y segmentación de edad)
    INSERT INTO dbo.Dim_Cliente (id_cliente, dni_anonimizado, nombre_completo, genero, rango_edad, distrito, tipo_cliente)
    SELECT 
        id_cliente,
        BD_Pasteleria_Briselli.dbo.fn_AnonimizarDNI(dni) AS dni_anonimizado,
        CONCAT(nombres, ' ', apellidos) AS nombre_completo,
        CASE WHEN genero = 'M' THEN 'Masculino' ELSE 'Femenino' END,
        CASE 
            WHEN DATEDIFF(YEAR, fecha_nacimiento, GETDATE()) <= 25 THEN '18 a 25 años (Jóvenes)'
            WHEN DATEDIFF(YEAR, fecha_nacimiento, GETDATE()) <= 45 THEN '26 a 45 años (Adultos)'
            ELSE 'Mayor de 45 años'
        END AS rango_edad,
        distrito,
        tipo_cliente
    FROM BD_Pasteleria_Briselli.dbo.Cliente;

    -- 5. Cargar Dim_Empleado
    INSERT INTO dbo.Dim_Empleado (id_empleado, nombres_apellidos, cargo, turno)
    SELECT id_empleado, nombres_apellidos, cargo, turno
    FROM BD_Pasteleria_Briselli.dbo.Empleado;

    -- 6. Cargar Fact_Produccion_Merma
    INSERT INTO dbo.Fact_Produccion_Merma (
        id_tiempo, id_producto, id_maestro_pastelero, temperatura_dia_c,
        unidades_producidas, unidades_vendidas, unidades_mermadas,
        costo_produccion_soles, ingreso_venta_soles, costo_merma_soles,
        porcentaje_merma, nivel_alerta_merma, motivo_merma
    )
    SELECT 
        CAST(CONVERT(VARCHAR(8), l.fecha_produccion, 112) AS INT) AS id_tiempo,
        l.id_producto,
        l.id_maestro_pastelero,
        l.temperatura_dia_c,
        l.unidades_producidas,
        l.unidades_vendidas,
        l.unidades_mermadas,
        CAST(l.unidades_producidas * p.costo_produccion_unit AS DECIMAL(10,2)),
        CAST(l.unidades_vendidas * p.precio_venta_unit AS DECIMAL(10,2)),
        BD_Pasteleria_Briselli.dbo.fn_CalcularCostoMermaSoles(l.id_producto, l.unidades_mermadas),
        CAST((l.unidades_mermadas * 100.0) / NULLIF(l.unidades_producidas, 0) AS DECIMAL(5,2)),
        BD_Pasteleria_Briselli.dbo.fn_ClasificarEstadoMerma(l.unidades_producidas, l.unidades_mermadas),
        ISNULL(l.motivo_merma, 'Sin merma')
    FROM BD_Pasteleria_Briselli.dbo.Lote_Produccion_Diaria l
    INNER JOIN BD_Pasteleria_Briselli.dbo.Producto p ON l.id_producto = p.id_producto;

    -- 7. Cargar Fact_Ventas_Cliente
    INSERT INTO dbo.Fact_Ventas_Cliente (
        id_tiempo, id_cliente, id_producto, id_cajero,
        metodo_pago, canal_venta, cantidad_comprada, monto_subtotal_soles
    )
    SELECT 
        CAST(CONVERT(VARCHAR(8), vc.fecha_hora_venta, 112) AS INT) AS id_tiempo,
        vc.id_cliente,
        vd.id_producto,
        vc.id_cajero,
        vc.metodo_pago,
        vc.canal_venta,
        vd.cantidad,
		vd.cantidad * vd.precio_unitario
    FROM BD_Pasteleria_Briselli.dbo.Venta_Cabecera vc
    INNER JOIN BD_Pasteleria_Briselli.dbo.Venta_Detalle vd ON vc.id_venta = vd.id_venta
    WHERE EXISTS (
        SELECT 1 FROM dbo.Dim_Tiempo dt 
        WHERE dt.id_tiempo = CAST(CONVERT(VARCHAR(8), vc.fecha_hora_venta, 112) AS INT)
    );
END;
GO

-- EJECUTAMOS EL PROCESO ETL PARA POBLAR EL DATA MART
EXEC dbo.usp_Ejecutar_ETL_Briselli;
GO

-- COMPROBACIÓN FINAL DEL DATA MART (--------- E-06 y E-07)
SELECT 'Dim_Tiempo' AS Tabla_DataMart, COUNT(*) AS Filas_Cargadas FROM dbo.Dim_Tiempo
UNION ALL
SELECT 'Dim_Producto', COUNT(*) FROM dbo.Dim_Producto
UNION ALL
SELECT 'Dim_Cliente (Anonimizados)', COUNT(*) FROM dbo.Dim_Cliente
UNION ALL
SELECT 'Dim_Empleado', COUNT(*) FROM dbo.Dim_Empleado
UNION ALL
SELECT 'Fact_Produccion_Merma', COUNT(*) FROM dbo.Fact_Produccion_Merma
UNION ALL
SELECT 'Fact_Ventas_Cliente', COUNT(*) FROM dbo.Fact_Ventas_Cliente;

-- Vista previa de los indicadores OLAP en el Data Mart por Categoría de Pastelería
SELECT 
    p.nombre_categoria,
    SUM(f.unidades_producidas) AS Total_Producido,
    SUM(f.unidades_vendidas) AS Total_Vendido,
    SUM(f.unidades_mermadas) AS Total_Mermado,
    CAST(SUM(f.unidades_mermadas) * 100.0 / SUM(f.unidades_producidas) AS DECIMAL(5,2)) AS Porcentaje_Merma_Global,
    SUM(f.ingreso_venta_soles) AS Ventas_Totales_Soles,
    SUM(f.costo_merma_soles) AS Perdida_Total_Merma_Soles
FROM dbo.Fact_Produccion_Merma f
INNER JOIN dbo.Dim_Producto p ON f.id_producto = p.id_producto
GROUP BY p.nombre_categoria
ORDER BY Perdida_Total_Merma_Soles DESC;
GO