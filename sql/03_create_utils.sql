-- =================================================================================
-- SCRIPT: 03_create_utils.sql
-- =================================================================================

USE BD_Pasteleria_Briselli;
GO

/* =================================================================================
   SECCIÓN 4: FUNCIONES DEFINIDAS POR EL USUARIO (UDF ESCALARES Y DE TABLA)
   Comentario: Funciones propias creadas para calcular la pérdida monetaria en Soles,
   clasificar el semáforo de merma, anonimizar el DNI del cliente (privacidad) y 
   obtener el resumen mensual por periodo.
================================================================================= */

-- 4.1 FUNCIÓN ESCALAR 1: Calcula el dinero perdido en Soles (S/) por las unidades mermadas
CREATE OR ALTER FUNCTION dbo.fn_CalcularCostoMermaSoles (
    @id_producto INT,
    @unidades_mermadas INT
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @costo_unitario DECIMAL(10,2);
    SELECT @costo_unitario = costo_produccion_unit FROM Producto WHERE id_producto = @id_producto;
    RETURN ISNULL(@costo_unitario * @unidades_mermadas, 0.00);
END;
GO

-- 4.2 FUNCIÓN ESCALAR 2: Clasifica el porcentaje de merma de un lote (Semáforo de control)
CREATE OR ALTER FUNCTION dbo.fn_ClasificarEstadoMerma (
    @unidades_producidas INT,
    @unidades_mermadas INT
)
RETURNS VARCHAR(35)
AS
BEGIN
    IF @unidades_producidas = 0 RETURN 'SIN PRODUCCIÓN';
    DECLARE @porcentaje DECIMAL(5,2) = (@unidades_mermadas * 100.0) / @unidades_producidas;
    
    RETURN CASE 
        WHEN @porcentaje = 0 THEN 'EXCELENTE (0% MERMA)'
        WHEN @porcentaje <= 5.00 THEN 'ÓPTIMO (<= 5%)'
        WHEN @porcentaje <= 10.00 THEN 'ALERTA MODERADA (5% - 10%)'
        ELSE 'CRÍTICO - SOBREPRODUCCIÓN (> 10%)'
    END;
END;
GO

-- 4.3 FUNCIÓN ESCALAR 3: Anonimiza el DNI del cliente ocultando los 4 dígitos centrales
-- Comentario: Cumple con la sección 1.6 del informe (Privacidad y anonimización de clientes).
CREATE OR ALTER FUNCTION dbo.fn_AnonimizarDNI (@dni CHAR(8))
RETURNS VARCHAR(8)
AS
BEGIN
    RETURN CONCAT(LEFT(@dni, 2), '****', RIGHT(@dni, 2));
END;
GO

-- 4.4 FUNCIÓN DE TABLA EN LÍNEA: Devuelve el ranking de mermas de un año y mes específico
CREATE OR ALTER FUNCTION dbo.fn_ResumenMermaPorPeriodo (
    @Anio INT,
    @Mes INT
)
RETURNS TABLE
AS
RETURN (
    SELECT 
        p.codigo_sku,
        p.nombre_producto,
        c.nombre_categoria,
        SUM(l.unidades_producidas) AS Total_Producido,
        SUM(l.unidades_vendidas) AS Total_Vendido,
        SUM(l.unidades_mermadas) AS Total_Mermado,
        CAST(SUM(l.unidades_mermadas) * 100.0 / NULLIF(SUM(l.unidades_producidas), 0) AS DECIMAL(5,2)) AS Porcentaje_Merma,
        SUM(dbo.fn_CalcularCostoMermaSoles(l.id_producto, l.unidades_mermadas)) AS Perdida_Total_Soles
    FROM Lote_Produccion_Diaria l
    INNER JOIN Producto p ON l.id_producto = p.id_producto
    INNER JOIN Categoria c ON p.id_categoria = c.id_categoria
    WHERE YEAR(l.fecha_produccion) = @Anio AND MONTH(l.fecha_produccion) = @Mes
    GROUP BY p.codigo_sku, p.nombre_producto, c.nombre_categoria
);
GO

-- COMPROBACIÓN 3: Probar las funciones de anonimización de clientes y cálculo de mermas
SELECT TOP 10 
    c.id_cliente,
    c.dni AS DNI_Real_OLTP,
    dbo.fn_AnonimizarDNI(c.dni) AS DNI_Anonimizado_BI,
    CONCAT(c.nombres, ' ', c.apellidos) AS Cliente,
    c.distrito,
    c.tipo_cliente,
    COUNT(v.id_venta) AS Compras_Realizadas,
    SUM(v.monto_total_venta) AS Total_Gastado_Soles
FROM Cliente c
INNER JOIN Venta_Cabecera v ON c.id_cliente = v.id_cliente
GROUP BY c.id_cliente, c.dni, c.nombres, c.apellidos, c.distrito, c.tipo_cliente
ORDER BY Total_Gastado_Soles DESC;

SELECT * FROM dbo.fn_ResumenMermaPorPeriodo(2026, 10) ORDER BY Perdida_Total_Soles DESC;
GO

/* =================================================================================
   SECCIÓN 5: VISTAS ANALÍTICAS (LISTAS PARA EL PAQUETE ETL EN SSIS Y POWER BI)
   Comentario: Consolidan la información de producción, mermas y ventas de clientes.
================================================================================= */

CREATE OR ALTER VIEW dbo.vw_Consolidado_Produccion_Ventas_Mermas
AS
SELECT 
    l.id_lote,
    CAST(CONVERT(VARCHAR(8), l.fecha_produccion, 112) AS INT) AS id_tiempo,
    l.fecha_produccion,
    YEAR(l.fecha_produccion) AS anio,
    MONTH(l.fecha_produccion) AS mes,
    DATENAME(MONTH, l.fecha_produccion) AS nombre_mes,
    DATENAME(WEEKDAY, l.fecha_produccion) AS dia_semana,
    p.id_producto,
    p.codigo_sku,
    p.nombre_producto,
    c.nombre_categoria,
    p.tiempo_vida_util_horas,
    e.nombres_apellidos AS maestro_pastelero,
    l.temperatura_dia_c,
    l.es_dia_festivo,
    l.unidades_producidas,
    l.unidades_vendidas,
    l.unidades_mermadas,
    CAST(l.unidades_producidas * p.costo_produccion_unit AS DECIMAL(10,2)) AS costo_produccion_total,
    CAST(l.unidades_vendidas * p.precio_venta_unit AS DECIMAL(10,2)) AS ingreso_venta_bruta,
    dbo.fn_CalcularCostoMermaSoles(l.id_producto, l.unidades_mermadas) AS costo_merma_soles,
    dbo.fn_ClasificarEstadoMerma(l.unidades_producidas, l.unidades_mermadas) AS nivel_alerta,
    l.motivo_merma
FROM Lote_Produccion_Diaria l
INNER JOIN Producto p ON l.id_producto = p.id_producto
INNER JOIN Categoria c ON p.id_categoria = c.id_categoria
INNER JOIN Empleado e ON l.id_maestro_pastelero = e.id_empleado;
GO

-- COMPROBACIÓN 4: Consultar la vista consolidada
SELECT TOP 10 * FROM dbo.vw_Consolidado_Produccion_Ventas_Mermas ORDER BY fecha_produccion DESC;
GO

/* =================================================================================
   SECCIÓN 6: TRIGGER Y PROCEDIMIENTO ALMACENADO (AUTOMATIZACIÓN OBLIGATORIA)
   Comentario: Cumple con la exigencia del Capítulo III de evidenciar automatización
   de procesos en la base de datos mediante un Trigger de auditoría de mermas y un
   Procedimiento Almacenado de recomendación de horneado diario.
================================================================================= */

-- 6.1 TRIGGER DE AUTOMATIZACIÓN: Alerta automática cuando un lote supera S/ 50.00 de pérdida
CREATE OR ALTER TRIGGER dbo.trg_AuditarMermaCritica
ON dbo.Lote_Produccion_Diaria
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.Auditoria_Alerta_Merma (id_lote, id_producto, unidades_perdidas, perdida_economica_soles, mensaje_alerta)
    SELECT 
        i.id_lote,
        i.id_producto,
        i.unidades_mermadas,
        dbo.fn_CalcularCostoMermaSoles(i.id_producto, i.unidades_mermadas),
        CONCAT('ALERTA AUTOMÁTICA: El producto ID ', i.id_producto, ' registró ', i.unidades_mermadas, 
               ' unidades vencidas el ', i.fecha_produccion, '. Ajustar orden de producción.')
    FROM inserted i
    WHERE dbo.fn_CalcularCostoMermaSoles(i.id_producto, i.unidades_mermadas) >= 50.00;
END;
GO

-- 6.2 PROCEDIMIENTO ALMACENADO: Recomienda la cantidad óptima a producir mañana
CREATE OR ALTER PROCEDURE dbo.usp_RecomendarProduccionDiaria
    @FechaObjetivo DATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @DiaSemana INT = DATEPART(WEEKDAY, @FechaObjetivo);

    SELECT 
        p.codigo_sku,
        p.nombre_producto,
        c.nombre_categoria,
        p.tiempo_vida_util_horas,
        AVG(l.unidades_producidas) AS Promedio_Producido_Empirico,
        AVG(l.unidades_vendidas) AS Demanda_Promedio_Real,
        CEILING(AVG(l.unidades_vendidas * 1.0)) + 1 AS Cantidad_Optima_A_Hornear,
        CAST(AVG(dbo.fn_CalcularCostoMermaSoles(l.id_producto, l.unidades_mermadas)) AS DECIMAL(10,2)) AS Ahorro_Potencial_Diario_Soles
    FROM Lote_Produccion_Diaria l
    INNER JOIN Producto p ON l.id_producto = p.id_producto
    INNER JOIN Categoria c ON p.id_categoria = c.id_categoria
    WHERE DATEPART(WEEKDAY, l.fecha_produccion) = @DiaSemana
      AND l.fecha_produccion >= DATEADD(MONTH, -3, @FechaObjetivo)
    GROUP BY p.codigo_sku, p.nombre_producto, c.nombre_categoria, p.tiempo_vida_util_horas
    ORDER BY Ahorro_Potencial_Diario_Soles DESC;
END;
GO