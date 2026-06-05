/* ============================================================
   PROYECTO BI - TALLER DONALD GT
   Script 00: Revisar esquema real de DonaldV2 antes de cargar ETL
   Ejecuta esto si algun script marca error por nombre de columna.
   ============================================================ */

USE DonaldV2;
GO

/* Ver tablas importantes */
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
  AND TABLE_NAME IN (
    'Cliente','SocioNegocio','SocioNegocioDireccion','Departamento','Municipio',
    'Automovil','Marca','Linea','Cita','OrdeDeTrabajo','DocumentoFiscal',
    'DetallePago','DetalleManoDeObra','DetalleMaterial','Sucursal','Taller',
    'SucursalDireccion','Empleado','ContratroTrabajo','PuestoTrabajo','DepartamentoTrabajo',
    'TipoDocumentoFiscal'
  )
ORDER BY TABLE_NAME;
GO

/* Ver columnas de las tablas principales */
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH, IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME IN (
    'Cliente','SocioNegocio','SocioNegocioDireccion','Departamento','Municipio',
    'Automovil','Marca','Linea','Cita','OrdeDeTrabajo','DocumentoFiscal',
    'DetallePago','DetalleManoDeObra','DetalleMaterial','Sucursal','Taller',
    'SucursalDireccion','Empleado','ContratroTrabajo','PuestoTrabajo','DepartamentoTrabajo',
    'TipoDocumentoFiscal'
)
ORDER BY TABLE_NAME, ORDINAL_POSITION;
GO

/* Conteos rapidos */
SELECT 'Cliente' Tabla, COUNT(*) Total FROM dbo.Cliente
UNION ALL SELECT 'Automovil', COUNT(*) FROM dbo.Automovil
UNION ALL SELECT 'Cita', COUNT(*) FROM dbo.Cita
UNION ALL SELECT 'OrdeDeTrabajo', COUNT(*) FROM dbo.OrdeDeTrabajo
UNION ALL SELECT 'DocumentoFiscal', COUNT(*) FROM dbo.DocumentoFiscal
UNION ALL SELECT 'DetallePago', COUNT(*) FROM dbo.DetallePago;
GO
