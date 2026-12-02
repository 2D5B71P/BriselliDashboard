/* 
=================================================================================
   EXPERIMENTO: EXP-BI-02 (Solución BI - Optimización OLAP con Columnstore NCCI)
================================================================================= 
*/

USE DATAMART_BRISELLI;
GO
SET NOCOUNT ON;

DECLARE @Resultados_OLAP TABLE (
    Escenario VARCHAR(40),
    Corrida INT,
    Filas_Analizadas INT,
    Latencia_ms DECIMAL(10,2),
    Throughput_filas_s DECIMAL(12,2)
);

DECLARE @j INT = 1, @t0 DATETIME2(7), @t1 DATETIME2(7), @ms DECIMAL(10,2);
DECLARE @dummy DECIMAL(18,2);

-- Calentamiento inicial (1 ejecución previa para estabilizar caché de páginas)
SELECT @dummy = SUM(f.costo_merma_soles)
FROM dbo.Fact_Produccion_Merma f
INNER JOIN dbo.Dim_Producto p ON f.id_producto = p.id_producto
INNER JOIN dbo.Dim_Tiempo t ON f.id_tiempo = t.id_tiempo
GROUP BY t.anio, p.nombre_categoria;

WHILE @j <= 5
BEGIN
    -- EXP-BI-02A: Misma consulta forzando exclusión del índice Columnstore
    SET @t0 = SYSDATETIME();
    SELECT @dummy = SUM(f.costo_merma_soles)
    FROM dbo.Fact_Produccion_Merma f
    INNER JOIN dbo.Dim_Producto p ON f.id_producto = p.id_producto
    INNER JOIN dbo.Dim_Tiempo t ON f.id_tiempo = t.id_tiempo
    GROUP BY t.anio, p.nombre_categoria
    OPTION (IGNORE_NONCLUSTERED_COLUMNSTORE_INDEX, MAXDOP 1);
    SET @t1 = SYSDATETIME();
    SET @ms = DATEDIFF(MICROSECOND, @t0, @t1) / 1000.0;
    INSERT INTO @Resultados_OLAP VALUES ('EXP-BI-02A (Sin NCCI)', @j, 20401, @ms, 20401.0 / NULLIF(@ms / 1000.0, 0));

    -- EXP-BI-02B: Misma consulta permitiendo el índice Columnstore (NCCI)
    SET @t0 = SYSDATETIME();
    SELECT @dummy = SUM(f.costo_merma_soles)
    FROM dbo.Fact_Produccion_Merma f
    INNER JOIN dbo.Dim_Producto p ON f.id_producto = p.id_producto
    INNER JOIN dbo.Dim_Tiempo t ON f.id_tiempo = t.id_tiempo
    GROUP BY t.anio, p.nombre_categoria
    OPTION (MAXDOP 1);
    SET @t1 = SYSDATETIME();
    SET @ms = DATEDIFF(MICROSECOND, @t0, @t1) / 1000.0;
    INSERT INTO @Resultados_OLAP VALUES ('EXP-BI-02B (Con NCCI)', @j, 20401, @ms, 20401.0 / NULLIF(@ms / 1000.0, 0));

    SET @j += 1;
END

-- 1. Detalle de las 5 repeticiones por escenario
SELECT 
    Escenario,
    Corrida,
    Filas_Analizadas,
    Latencia_ms,
    CAST(Throughput_filas_s AS DECIMAL(12,0)) AS Throughput_filas_s
FROM @Resultados_OLAP
ORDER BY Escenario, Corrida;

-- 2. Resumen comparativo y porcentaje de mejora
;WITH Resumen AS (
    SELECT 
        Escenario,
        CAST(AVG(Latencia_ms) AS DECIMAL(10,2)) AS Media_ms,
        CAST(MIN(Latencia_ms) AS DECIMAL(10,2)) AS Min_ms,
        CAST(MAX(Latencia_ms) AS DECIMAL(10,2)) AS Max_ms,
        CAST(STDEV(Latencia_ms) AS DECIMAL(10,2)) AS DesvEst_ms,
        CAST(AVG(Throughput_filas_s) AS DECIMAL(12,0)) AS Throughput_Promedio_filas_s
    FROM @Resultados_OLAP
    GROUP BY Escenario
)
SELECT 
    r.*,
    CAST(
        (SELECT Media_ms FROM Resumen WHERE Escenario = 'EXP-BI-02A (Sin NCCI)') -
        (SELECT Media_ms FROM Resumen WHERE Escenario = 'EXP-BI-02B (Con NCCI)')
    AS DECIMAL(10,2)) AS Reduccion_ms,
    CAST(
        (1.0 - ((SELECT Media_ms FROM Resumen WHERE Escenario = 'EXP-BI-02B (Con NCCI)') /
                NULLIF((SELECT Media_ms FROM Resumen WHERE Escenario = 'EXP-BI-02A (Sin NCCI)'), 0))) * 100.0
    AS DECIMAL(5,2)) AS Mejora_Pct
FROM Resumen r
ORDER BY r.Escenario;
GO