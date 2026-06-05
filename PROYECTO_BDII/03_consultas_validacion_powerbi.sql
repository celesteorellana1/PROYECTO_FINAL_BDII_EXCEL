/* ============================================================
   PROYECTO BI - TALLER DONALD GT
   Script 03: Validacion y consultas para Excel/Power BI
   ============================================================ */

USE DonaldDW;
GO

/* Conteo de registros cargados */
SELECT 'DimTiempo' Tabla, COUNT(*) Registros FROM dbo.DimTiempo
UNION ALL SELECT 'DimCliente', COUNT(*) FROM dbo.DimCliente
UNION ALL SELECT 'DimAutomovil', COUNT(*) FROM dbo.DimAutomovil
UNION ALL SELECT 'DimSucursal', COUNT(*) FROM dbo.DimSucursal
UNION ALL SELECT 'DimEmpleado', COUNT(*) FROM dbo.DimEmpleado
UNION ALL SELECT 'DimTipoDocumento', COUNT(*) FROM dbo.DimTipoDocumento
UNION ALL SELECT 'FactOrdenCobro', COUNT(*) FROM dbo.FactOrdenCobro;
GO

/* Ventas por anio, trimestre y mes */
SELECT
    t.Anio,
    t.Trimestre,
    t.MesNumero,
    t.MesNombre,
    COUNT(DISTINCT f.NumeroOrden) AS Ordenes,
    SUM(f.TotalFacturado) AS TotalFacturado,
    SUM(f.TotalPagado) AS TotalPagado,
    AVG(NULLIF(f.TotalFacturado,0)) AS TicketPromedio
FROM dbo.FactOrdenCobro f
INNER JOIN dbo.DimTiempo t ON t.TiempoKey = f.TiempoKey
GROUP BY t.Anio, t.Trimestre, t.MesNumero, t.MesNombre
ORDER BY t.Anio, t.MesNumero;
GO

/* Ventas por jerarquia geografica */
SELECT
    s.Departamento,
    s.Municipio,
    s.NombreTaller,
    s.NombreSucursal,
    COUNT(DISTINCT f.NumeroOrden) AS Ordenes,
    SUM(f.TotalFacturado) AS TotalFacturado,
    SUM(f.TotalPagado) AS TotalPagado
FROM dbo.FactOrdenCobro f
INNER JOIN dbo.DimSucursal s ON s.SucursalKey = f.SucursalKey
GROUP BY s.Departamento, s.Municipio, s.NombreTaller, s.NombreSucursal
ORDER BY TotalFacturado DESC;
GO

/* Ventas por marca y linea */
SELECT
    a.Marca,
    a.Linea,
    COUNT(DISTINCT f.NumeroOrden) AS Ordenes,
    SUM(f.TotalFacturado) AS TotalFacturado,
    SUM(f.TotalMateriales) AS TotalMateriales,
    SUM(f.TotalManoObra) AS TotalManoObra
FROM dbo.FactOrdenCobro f
INNER JOIN dbo.DimAutomovil a ON a.AutomovilKey = f.AutomovilKey
GROUP BY a.Marca, a.Linea
ORDER BY TotalFacturado DESC;
GO

/* Top clientes por valor facturado */
SELECT TOP 20
    c.CodigoCliente,
    c.NombreCliente,
    c.TipoCliente,
    COUNT(DISTINCT f.NumeroOrden) AS FrecuenciaOrdenes,
    SUM(f.TotalFacturado) AS TotalFacturado,
    SUM(f.TotalPagado) AS TotalPagado,
    AVG(NULLIF(f.TotalFacturado,0)) AS TicketPromedio
FROM dbo.FactOrdenCobro f
INNER JOIN dbo.DimCliente c ON c.ClienteKey = f.ClienteKey
GROUP BY c.CodigoCliente, c.NombreCliente, c.TipoCliente
ORDER BY TotalFacturado DESC;
GO

/* Medidas DAX sugeridas para Power BI:

Total Facturado = SUM(FactOrdenCobro[TotalFacturado])
Total Pagado = SUM(FactOrdenCobro[TotalPagado])
Ordenes = SUM(FactOrdenCobro[CantidadOrdenes])
Ticket Promedio = DIVIDE([Total Facturado], [Ordenes])
% Cobrado = DIVIDE([Total Pagado], [Total Facturado])
Total Mano Obra = SUM(FactOrdenCobro[TotalManoObra])
Total Materiales = SUM(FactOrdenCobro[TotalMateriales])

Jerarquia Tiempo:
DimTiempo[Anio] > DimTiempo[Trimestre] > DimTiempo[MesNombre] > DimTiempo[Fecha]

Jerarquia Sucursal:
DimSucursal[Departamento] > DimSucursal[Municipio] > DimSucursal[NombreTaller] > DimSucursal[NombreSucursal]

Jerarquia Automovil:
DimAutomovil[Marca] > DimAutomovil[Linea] > DimAutomovil[Modelo] > DimAutomovil[Placa]
*/
