CREATE DATABASE ElectroHouseDB;
GO

-- Tabla 1: Clientes (Entidad única)
CREATE TABLE Clientes (
    cliente_id INT PRIMARY KEY IDENTITY(1,1), -- Llave primaria e identidad
    nombre VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    telefono VARCHAR(15)
);

-- Tabla 2: Productos (Entidad única)
CREATE TABLE Productos (
    producto_id INT PRIMARY KEY IDENTITY(1,1),
    nombre VARCHAR(100) NOT NULL,
    precio DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL CHECK (stock >= 0) -- Restricción de stock
);

-- Tabla 3: Órdenes (Encabezado de la transacción)
CREATE TABLE Ordenes (
    orden_id INT PRIMARY KEY IDENTITY(1,1),
    cliente_id INT NOT NULL,
    fecha_orden DATE NOT NULL,
    total DECIMAL(10, 2) NOT NULL,
    -- Relación: Un cliente puede tener muchas órdenes
    FOREIGN KEY (cliente_id) REFERENCES Clientes(cliente_id)
);

-- Tabla 4: Detalle de Órdenes (Rompe la relación muchos-a-muchos)
CREATE TABLE Detalle_Orden (
    detalle_id INT PRIMARY KEY IDENTITY(1,1),
    orden_id INT NOT NULL,
    producto_id INT NOT NULL,
    cantidad INT NOT NULL,
    precio_unitario DECIMAL(10, 2) NOT NULL,
    -- Restricción de unicidad: Una orden no puede tener el mismo producto dos veces
    UNIQUE (orden_id, producto_id),
    -- Relaciones con FK
    FOREIGN KEY (orden_id) REFERENCES Ordenes(orden_id),
    FOREIGN KEY (producto_id) REFERENCES Productos(producto_id)
);


-- Insertar Clientes
INSERT INTO Clientes (nombre, email, telefono) VALUES
('Ana Pérez', 'ana.perez@example.com', '555-1001'),
('Luis Gómez', 'luis.gomez@example.com', '555-1002'),
('María Ruiz', 'maria.ruiz@example.com', '555-1003');

-- Insertar Productos
INSERT INTO Productos (nombre, precio, stock) VALUES
('Televisor 4K 55"', 750.00, 15),       -- ID 1
('Refrigeradora Inverter', 1200.00, 8), -- ID 2
('Aspiradora Robot', 350.00, 25),      -- ID 3
('Audífonos Inalámbricos', 99.99, 50); -- ID 4

-- Insertar Órdenes de Compra (Simuladas)
-- Orden 1: Cliente Ana Pérez (ID 1). Total: $750.00
INSERT INTO Ordenes (cliente_id, fecha_orden, total) VALUES (1, '2025-10-15', 750.00);
INSERT INTO Detalle_Orden (orden_id, producto_id, cantidad, precio_unitario) VALUES (1, 1, 1, 750.00);

-- Orden 2: Cliente Luis Gómez (ID 2). Total: $1299.99
INSERT INTO Ordenes (cliente_id, fecha_orden, total) VALUES (2, '2025-10-16', 1299.99);
INSERT INTO Detalle_Orden (orden_id, producto_id, cantidad, precio_unitario) VALUES (2, 2, 1, 1200.00);
INSERT INTO Detalle_Orden (orden_id, producto_id, cantidad, precio_unitario) VALUES (2, 4, 1, 99.99);


--Consultas
--Todos los productos con precio mayor a $500.00
SELECT nombre, precio, stock
FROM Productos
WHERE precio > 500.00;


--Los clientes con órdenes registradas (Usando DISTINCT para no repetir)
SELECT DISTINCT C.nombre, C.email
FROM Clientes C
INNER JOIN Ordenes O ON C.cliente_id = O.cliente_id;



--Uso de JOIN para combinar Clientes, Órdenes y Productos.
-- Muestra el detalle de qué compró cada cliente.
SELECT
    C.nombre AS Cliente,
    O.fecha_orden AS Fecha_Compra,
    P.nombre AS Producto,
    DO.cantidad AS Cantidad_Comprada,
    (DO.cantidad * DO.precio_unitario) AS Subtotal
FROM Clientes C
INNER JOIN Ordenes O ON C.cliente_id = O.cliente_id
INNER JOIN Detalle_Orden DO ON O.orden_id = DO.orden_id
INNER JOIN Productos P ON DO.producto_id = P.producto_id
ORDER BY C.nombre, O.fecha_orden;


-- =============================================
-- 6. EJECUTAR UNA TRANSACCIÓN PARA SIMULAR UNA VENTA
--    (El error 137 se resuelve ejecutando este bloque completo)
-- =============================================

-- Parámetros de la venta a simular (para la Cliente ID 3: María Ruiz)
DECLARE @ClienteID INT = 3;
DECLARE @ProductoID INT = 4; -- Audífonos Inalámbricos
DECLARE @Cantidad INT = 10; 

-- Declaración de variables auxiliares
DECLARE @Precio DECIMAL(10, 2);
DECLARE @StockActual INT;
DECLARE @NuevoStock INT;
DECLARE @TotalOrden DECIMAL(10, 2);
DECLARE @NuevaOrdenID INT;

-- 1. Obtener datos del producto antes de iniciar
SELECT 
    @Precio = precio, 
    @StockActual = stock
FROM Productos
WHERE producto_id = @ProductoID;

-- Calcular stock y total de la orden
SET @NuevoStock = @StockActual - @Cantidad;
SET @TotalOrden = @Cantidad * @Precio;

-- Iniciar la Transacción (Punto de Control)
BEGIN TRANSACTION;
    
    -- Verificar Stock y Disminuir el stock del producto
    IF @NuevoStock >= 0
    BEGIN
        -- 6.a: Disminuir el Stock del Producto
        UPDATE Productos
        SET stock = @NuevoStock
        WHERE producto_id = @ProductoID;
        
        -- 6.b: Registrar la Orden (Encabezado)
        INSERT INTO Ordenes (cliente_id, fecha_orden, total)
        VALUES (@ClienteID, GETDATE(), @TotalOrden);
        
        -- Obtener el ID de la orden recién insertada para usarlo en el detalle
        -- SCOPE_IDENTITY() es específico de SQL Server
        SET @NuevaOrdenID = SCOPE_IDENTITY(); 
        
        -- Registrar el Detalle de la Orden
        INSERT INTO Detalle_Orden (orden_id, producto_id, cantidad, precio_unitario)
        VALUES (@NuevaOrdenID, @ProductoID, @Cantidad, @Precio);
        
        -- 6.c: Confirmar los cambios: Si todo salió bien, guardamos la venta
        COMMIT TRANSACTION;
        SELECT '✅ Transacción Exitosa: Venta registrada y Stock actualizado.' AS Resultado, @NuevoStock AS Stock_Final;
    END
    ELSE
    BEGIN
        -- 6.c: Revertir los cambios: Si el stock es insuficiente, cancelamos todo
        ROLLBACK TRANSACTION;
        SELECT '❌ Transacción Fallida: Stock insuficiente (' + CAST(@StockActual AS VARCHAR) + ' disponibles). Venta no registrada.' AS Resultado;
    END