-- =================================================================================
-- SCRIPT: 02_load_data.sql
-- EVIDENCIA: E-01 (fixtures)
-- REQUIERE: 01_create_schema.sql ya ejecutado; los 9 CSVs en /data/raw/
-- =================================================================================

USE BD_Pasteleria_Briselli;
GO

-- IMPORTANTE! Cambiar path a raw dataset.
DECLARE @BasePath NVARCHAR(500) = N'C:\Users\hbarr\Desktop\BRISELLI\data\raw/';
DECLARE @SQL NVARCHAR(MAX);

-- 1. Categorias
SET @SQL = N'BULK INSERT Categoria FROM ''' + @BasePath + N'01_categorias.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 2. Productos
SET @SQL = N'BULK INSERT Producto FROM ''' + @BasePath + N'02_productos.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 3. Insumos
SET @SQL = N'BULK INSERT Insumo FROM ''' + @BasePath + N'03_insumos.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 4. Empleados
SET @SQL = N'BULK INSERT Empleado FROM ''' + @BasePath + N'04_empleados.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 5. Clientes (DNI sin enmascarar aquí; se enmascara en ETL)
SET @SQL = N'BULK INSERT Cliente FROM ''' + @BasePath + N'05_clientes.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 6. Compras
SET @SQL = N'BULK INSERT Compra_Insumo FROM ''' + @BasePath + N'06_compras_insumos.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 7. Lotes
SET @SQL = N'BULK INSERT Lote_Produccion_Diaria FROM ''' + @BasePath + N'07_lotes_produccion.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 8. Ventas cabecera
SET @SQL = N'BULK INSERT Venta_Cabecera FROM ''' + @BasePath + N'08_ventas_cabecera.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- 9. Ventas detalle
SET @SQL = N'BULK INSERT Venta_Detalle FROM ''' + @BasePath + N'09_ventas_detalle.csv''
WITH (FORMAT=''CSV'', FIRSTROW=2, FIELDTERMINATOR='','', ROWTERMINATOR=''\n'', CODEPAGE=''65001'', TABLOCK);';
EXEC sp_executesql @SQL;

-- Verificación
SELECT 'Categoria' AS Tabla, COUNT(*) AS Filas FROM Categoria
UNION ALL SELECT 'Producto', COUNT(*) FROM Producto
UNION ALL SELECT 'Insumo', COUNT(*) FROM Insumo
UNION ALL SELECT 'Empleado', COUNT(*) FROM Empleado
UNION ALL SELECT 'Cliente', COUNT(*) FROM Cliente
UNION ALL SELECT 'Compra_Insumo', COUNT(*) FROM Compra_Insumo
UNION ALL SELECT 'Lote_Produccion_Diaria', COUNT(*) FROM Lote_Produccion_Diaria
UNION ALL SELECT 'Venta_Cabecera', COUNT(*) FROM Venta_Cabecera
UNION ALL SELECT 'Venta_Detalle', COUNT(*) FROM Venta_Detalle;
GO