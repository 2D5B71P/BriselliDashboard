/* 
=================================================================================
   EXPERIMENTO: EXP-BI-01 (Solución BI - ETL y Automatización)
================================================================================= 
*/

USE DATAMART_BRISELLI;
GO
SET NOCOUNT ON;

-- 1. Tabla temporal en memoria para registrar las 5 corridas del experimento
DECLARE @Resultados_ETL TABLE (
    Corrida INT,
    Filas_Cargadas INT,
    Latencia_ms DECIMAL(10,2),
    Throughput_filas_s DECIMAL(12,2)
);

DECLARE @i INT = 1, @t0 DATETIME2(7), @t1 DATETIME2(7), @ms DECIMAL(10,2), @total_filas INT;

WHILE @i <= 5
BEGIN
    SET @t0 = SYSDATETIME();
    EXEC dbo.usp_Ejecutar_ETL_Briselli;
    SET @t1 = SYSDATETIME();

    SET @ms = DATEDIFF(MICROSECOND, @t0, @t1) / 1000.0;

    SELECT @total_filas =
        (SELECT COUNT(*) FROM dbo.Dim_Tiempo) +
        (SELECT COUNT(*) FROM dbo.Dim_Producto) +
        (SELECT COUNT(*) FROM dbo.Dim_Cliente) +
        (SELECT COUNT(*) FROM dbo.Dim_Empleado) +
        (SELECT COUNT(*) FROM dbo.Fact_Produccion_Merma) +
        (SELECT COUNT(*) FROM dbo.Fact_Ventas_Cliente);

    INSERT INTO @Resultados_ETL (Corrida, Filas_Cargadas, Latencia_ms, Throughput_filas_s)
    VALUES (@i, @total_filas, @ms, @total_filas / NULLIF(@ms / 1000.0, 0));

    SET @i += 1;
END

-- 2. Resultado detallado por corrida (para tabla de evidencia)
SELECT 
    Corrida,
    Filas_Cargadas,
    Latencia_ms,
    CAST(Throughput_filas_s AS DECIMAL(12,0)) AS Throughput_filas_s
FROM @Resultados_ETL
ORDER BY Corrida;

-- 3. Resumen estadístico (Media, Mínimo, Máximo, Desviación Estándar)
SELECT 
    'EXP-BI-01 (ETL Completo)' AS Experimento,
    COUNT(*) AS Repeticiones,
    MIN(Filas_Cargadas) AS Filas_Verificadas,
    CAST(AVG(Latencia_ms) AS DECIMAL(10,2)) AS Media_ms,
    CAST(MIN(Latencia_ms) AS DECIMAL(10,2)) AS Min_ms,
    CAST(MAX(Latencia_ms) AS DECIMAL(10,2)) AS Max_ms,
    CAST(STDEV(Latencia_ms) AS DECIMAL(10,2)) AS DesvEst_ms,
    CAST(AVG(Throughput_filas_s) AS DECIMAL(12,0)) AS Throughput_Promedio_filas_s
FROM @Resultados_ETL;

-- 4. Validación de Privacidad (100% DNI enmascarado) y Trigger de Merma Crítica
SELECT 
    COUNT(*) AS Total_Clientes,
    SUM(CASE WHEN dni_anonimizado LIKE '__****__' THEN 1 ELSE 0 END) AS DNIs_Anonimizados_OK
FROM dbo.Dim_Cliente;

SELECT TOP 5
    id_alerta, fecha_registro, id_lote, id_producto,
    unidades_perdidas, perdida_economica_soles, mensaje_alerta
FROM BD_Pasteleria_Briselli.dbo.Auditoria_Alerta_Merma
ORDER BY id_alerta DESC;
GO