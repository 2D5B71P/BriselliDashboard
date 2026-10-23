USE BD_Pasteleria_Briselli;
GO

-- 1. Insertamos un lote con merma alta (4 Tortas Selva Negra = S/ 130.00) para que el Trigger se dispare solo:
INSERT INTO dbo.Lote_Produccion_Diaria (
    fecha_produccion, id_producto, id_maestro_pastelero, temperatura_dia_c, 
    es_dia_festivo, unidades_producidas, unidades_vendidas, unidades_mermadas, motivo_merma
)
VALUES ('2026-10-22', 3, 1, 20.5, 0, 18, 14, 4, 'Caducidad de crema chantilly / fruta fresca');
GO

-- 2. LLAMADA AL TRIGGER AUTOMÁTICO (Muestra la tabla con las alertas generadas solas):
SELECT * FROM dbo.Auditoria_Alerta_Merma;

-- 3. LLAMADA AL PROCEDIMIENTO ALMACENADO DE RECOMENDACIÓN (Muestra cuánto hornear mañana):
EXEC dbo.usp_RecomendarProduccionDiaria @FechaObjetivo = '2026-10-23';

-- 4. LLAMADA A LAS 3 FUNCIONES ESCALARES (Costo Merma, Semáforo y DNI Anonimizado):
SELECT TOP 5
    c.dni AS DNI_Real,
    dbo.fn_AnonimizarDNI(c.dni) AS DNI_Anonimizado,
    p.nombre_producto,
    l.unidades_producidas,
    l.unidades_mermadas,
    dbo.fn_CalcularCostoMermaSoles(l.id_producto, l.unidades_mermadas) AS Costo_Merma_Soles,
    dbo.fn_ClasificarEstadoMerma(l.unidades_producidas, l.unidades_mermadas) AS Semaforo_Alerta
FROM dbo.Lote_Produccion_Diaria l
INNER JOIN dbo.Producto p ON l.id_producto = p.id_producto
CROSS JOIN (SELECT TOP 1 dni FROM dbo.Cliente) c
WHERE l.unidades_mermadas > 0
ORDER BY l.id_lote DESC;
GO
