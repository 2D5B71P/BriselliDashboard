-- =================================================================================
-- SCRIPT: 01_create_schema.sql
-- SCRIPT DE CREACIÓN DE ESQUEMA: BASE DE DATOS MADRE (OLTP)
-- =================================================================================

USE master;
GO

IF DB_ID('BD_Pasteleria_Briselli') IS NOT NULL
BEGIN
    ALTER DATABASE BD_Pasteleria_Briselli SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BD_Pasteleria_Briselli;
END
GO

CREATE DATABASE BD_Pasteleria_Briselli;
GO

USE BD_Pasteleria_Briselli;
GO

-- 1.1 Tabla de Categorías
CREATE TABLE Categoria (
    id_categoria INT IDENTITY(1,1) PRIMARY KEY,
    nombre_categoria VARCHAR(60) NOT NULL,
    descripcion VARCHAR(150) NOT NULL,
    requiere_cadena_frio BIT NOT NULL
);

-- 1.2 Tabla de Productos
CREATE TABLE Producto (
    id_producto INT IDENTITY(1,1) PRIMARY KEY,
    codigo_sku VARCHAR(15) NOT NULL UNIQUE,
    nombre_producto VARCHAR(100) NOT NULL,
    id_categoria INT NOT NULL REFERENCES Categoria(id_categoria),
    tiempo_vida_util_horas INT NOT NULL,
    costo_produccion_unit DECIMAL(10,2) NOT NULL,
    precio_venta_unit DECIMAL(10,2) NOT NULL
);

-- 1.3 Tabla de Insumos
CREATE TABLE Insumo (
    id_insumo INT IDENTITY(1,1) PRIMARY KEY,
    nombre_insumo VARCHAR(80) NOT NULL,
    unidad_medida VARCHAR(20) NOT NULL,
    frecuencia_compra VARCHAR(20) NOT NULL,
    costo_promedio_unidad DECIMAL(10,2) NOT NULL,
    stock_actual DECIMAL(10,2) NOT NULL,
    stock_minimo_alerta DECIMAL(10,2) NOT NULL
);

-- 1.4 Tabla de Empleados
CREATE TABLE Empleado (
    id_empleado INT IDENTITY(1,1) PRIMARY KEY,
    dni CHAR(8) NOT NULL UNIQUE,
    nombres_apellidos VARCHAR(100) NOT NULL,
    cargo VARCHAR(50) NOT NULL,
    turno VARCHAR(20) NOT NULL
);

-- 1.5 Tabla de Clientes
CREATE TABLE Cliente (
    id_cliente INT IDENTITY(1,1) PRIMARY KEY,
    dni CHAR(8) NOT NULL UNIQUE,
    nombres VARCHAR(60) NOT NULL,
    apellidos VARCHAR(80) NOT NULL,
    genero CHAR(1) NOT NULL,
    fecha_nacimiento DATE NOT NULL,
    distrito VARCHAR(50) NOT NULL,
    telefono CHAR(9) NOT NULL,
    correo VARCHAR(100) NOT NULL,
    tipo_cliente VARCHAR(30) NOT NULL,
    fecha_registro DATE NOT NULL
);

-- 1.6 Tabla de Compra de Insumos
CREATE TABLE Compra_Insumo (
    id_compra INT IDENTITY(1,1) PRIMARY KEY,
    fecha_compra DATE NOT NULL,
    id_insumo INT NOT NULL REFERENCES Insumo(id_insumo),
    cantidad_comprada DECIMAL(10,2) NOT NULL,
    costo_total_compra DECIMAL(10,2) NOT NULL,
    proveedor VARCHAR(80) NOT NULL
);

-- 1.7 Tabla Central: Lotes de Producción Diaria y Mermas
CREATE TABLE Lote_Produccion_Diaria (
    id_lote INT IDENTITY(1,1) PRIMARY KEY,
    fecha_produccion DATE NOT NULL,
    id_producto INT NOT NULL REFERENCES Producto(id_producto),
    id_maestro_pastelero INT NOT NULL REFERENCES Empleado(id_empleado),
    temperatura_dia_c DECIMAL(4,1) NOT NULL,
    es_dia_festivo BIT NOT NULL,
    unidades_producidas INT NOT NULL,
    unidades_vendidas INT NOT NULL,
    unidades_mermadas INT NOT NULL,
    motivo_merma VARCHAR(80) NULL,
    CONSTRAINT CHK_Produccion_Logica CHECK (unidades_producidas >= unidades_vendidas)
);

-- 1.8 Tabla Cabecera de Venta
CREATE TABLE Venta_Cabecera (
    id_venta INT IDENTITY(1,1) PRIMARY KEY,
    numero_comprobante VARCHAR(20) NOT NULL,
    fecha_hora_venta DATETIME NOT NULL,
    id_cliente INT NOT NULL REFERENCES Cliente(id_cliente),
    id_cajero INT NOT NULL REFERENCES Empleado(id_empleado),
    metodo_pago VARCHAR(30) NOT NULL,
    canal_venta VARCHAR(30) NOT NULL,
    monto_total_venta DECIMAL(10,2) NOT NULL
);

-- 1.9 Tabla Detalle de Venta
CREATE TABLE Venta_Detalle (
    id_detalle INT IDENTITY(1,1) PRIMARY KEY,
    id_venta INT NOT NULL REFERENCES Venta_Cabecera(id_venta),
    id_producto INT NOT NULL REFERENCES Producto(id_producto),
    cantidad INT NOT NULL,
    precio_unitario DECIMAL(10,2) NOT NULL
);

-- 1.10 Tabla de Auditoría para el Trigger
CREATE TABLE Auditoria_Alerta_Merma (
    id_alerta INT IDENTITY(1,1) PRIMARY KEY,
    fecha_registro DATETIME DEFAULT GETDATE(),
    id_lote INT NOT NULL,
    id_producto INT NOT NULL,
    unidades_perdidas INT NOT NULL,
    perdida_economica_soles DECIMAL(10,2) NOT NULL,
    mensaje_alerta VARCHAR(200) NOT NULL
);
GO

PRINT 'Esquema de BD_Pasteleria_Briselli creado exitosamente. Las tablas están vacías.';