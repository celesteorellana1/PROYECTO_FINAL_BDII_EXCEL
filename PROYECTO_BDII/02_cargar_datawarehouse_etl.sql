/* ============================================================
   PROYECTO BI - TALLER DONALD GT
   Script 02: Cargar dimensiones y tabla de hechos
   Base origen: DonaldV2
   Base destino: DonaldDW
     SegundoApellido y RazonSocial.
   - DocumentoFiscal usa ValorTotal, no TotalDocumento.
   - DetallePago usa Valor, no Monto.
   - DetalleMaterial usa Unidades y PrecioVenta.
   - DocumentoFiscal se relaciona por CodigoTipoDocumentoFiscal, Serie y Numero.
   ============================================================ */

SET NOCOUNT ON;

IF DB_ID('DonaldV2') IS NULL
BEGIN
    RAISERROR('No existe la base DonaldV2. Verifica que el backup este restaurado.', 16, 1);
    RETURN;
END;

IF DB_ID('DonaldDW') IS NULL
BEGIN
    RAISERROR('No existe la base DonaldDW. Ejecuta primero 01_crear_datawarehouse.sql.', 16, 1);
    RETURN;
END;
GO

USE DonaldDW;
GO

/* ============================================================
   0. LIMPIEZA PARA REEJECUTAR EL ETL
   ============================================================ */
DELETE FROM dbo.FactOrdenCobro;
DELETE FROM dbo.DimTipoDocumento;
DELETE FROM dbo.DimEmpleado;
DELETE FROM dbo.DimSucursal;
DELETE FROM dbo.DimAutomovil;
DELETE FROM dbo.DimCliente;
-- DimTiempo se conserva; se insertan fechas faltantes.
GO

/* ============================================================
   1. CARGA DIMENSION TIEMPO
   Se calcula desde las fechas reales de DonaldV2.
   ============================================================ */
DECLARE @FechaInicio DATE;
DECLARE @FechaFin DATE;

SELECT
    @FechaInicio = MIN(FechaBase),
    @FechaFin = MAX(FechaBase)
FROM (
    SELECT CAST(FechaCita AS DATE) AS FechaBase
    FROM DonaldV2.dbo.Cita
    WHERE FechaCita IS NOT NULL

    UNION ALL

    SELECT CAST(FechaRecepcion AS DATE)
    FROM DonaldV2.dbo.Cita
    WHERE FechaRecepcion IS NOT NULL

    UNION ALL

    SELECT CAST(FechaOrden AS DATE)
    FROM DonaldV2.dbo.OrdeDeTrabajo
    WHERE FechaOrden IS NOT NULL

    UNION ALL

    SELECT CAST(FechaEmision AS DATE)
    FROM DonaldV2.dbo.DocumentoFiscal
    WHERE FechaEmision IS NOT NULL
) F;

IF @FechaInicio IS NULL SET @FechaInicio = '2018-01-01';
IF @FechaFin IS NULL SET @FechaFin = CAST(GETDATE() AS DATE);
IF @FechaFin < CAST(GETDATE() AS DATE) SET @FechaFin = CAST(GETDATE() AS DATE);

;WITH Fechas AS (
    SELECT @FechaInicio AS Fecha
    UNION ALL
    SELECT DATEADD(DAY, 1, Fecha)
    FROM Fechas
    WHERE Fecha < @FechaFin
)
INSERT INTO dbo.DimTiempo (
    TiempoKey, Fecha, Anio, Semestre, Trimestre, MesNumero, MesNombre,
    DiaMes, DiaSemanaNumero, DiaSemanaNombre, EsFinDeSemana
)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), Fecha, 112)) AS TiempoKey,
    Fecha,
    YEAR(Fecha) AS Anio,
    CASE WHEN MONTH(Fecha) <= 6 THEN 1 ELSE 2 END AS Semestre,
    DATEPART(QUARTER, Fecha) AS Trimestre,
    MONTH(Fecha) AS MesNumero,
    DATENAME(MONTH, Fecha) AS MesNombre,
    DAY(Fecha) AS DiaMes,
    DATEPART(WEEKDAY, Fecha) AS DiaSemanaNumero,
    DATENAME(WEEKDAY, Fecha) AS DiaSemanaNombre,
    CASE WHEN DATEPART(WEEKDAY, Fecha) IN (1,7) THEN 1 ELSE 0 END AS EsFinDeSemana
FROM Fechas f
WHERE NOT EXISTS (SELECT 1 FROM dbo.DimTiempo dt WHERE dt.Fecha = f.Fecha)
OPTION (MAXRECURSION 0);
GO

/* ============================================================
   2. CARGA DIMENSION CLIENTE
   ============================================================ */
INSERT INTO dbo.DimCliente (
    CodigoCliente,
    CodigoSocioNegocio,
    NombreCliente,
    TipoCliente,
    Departamento,
    Municipio
)
SELECT DISTINCT
    C.CodigoCliente,
    C.CodigoSocio AS CodigoSocioNegocio,
    COALESCE(
        NULLIF(LTRIM(RTRIM(CONCAT(
            ISNULL(SN.PrimerNombre, ''), ' ',
            ISNULL(SN.SegundoNombre, ''), ' ',
            ISNULL(SN.PrimerApellido, ''), ' ',
            ISNULL(SN.SegundoApellido, '')
        ))), ''),
        SN.RazonSocial,
        'Cliente sin nombre'
    ) AS NombreCliente,
    'Cliente' AS TipoCliente,
    ISNULL(DP.Descripcion, 'No especificado') AS Departamento,
    ISNULL(MU.Descripcion, 'No especificado') AS Municipio
FROM DonaldV2.dbo.Cliente C
INNER JOIN DonaldV2.dbo.SocioNegocio SN
    ON SN.CodigoSocio = C.CodigoSocio
OUTER APPLY (
    SELECT TOP 1
        SND.CodigoMunicipio,
        SND.DepartamentoCodigo
    FROM DonaldV2.dbo.SocioNegocioDireccion SND
    WHERE SND.CodigoSocioNegocio = SN.CodigoSocio
    ORDER BY SND.CodigoSocioNegocioDireccion
) DIR
LEFT JOIN DonaldV2.dbo.Municipio MU
    ON MU.CodigoMunicipio = DIR.CodigoMunicipio
   AND MU.DepartamentoCodigo = DIR.DepartamentoCodigo
LEFT JOIN DonaldV2.dbo.Departamento DP
    ON DP.CodigoDepartamento = DIR.DepartamentoCodigo
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.DimCliente DC
    WHERE DC.CodigoCliente = C.CodigoCliente
);
GO

/* ============================================================
   3. CARGA DIMENSION AUTOMOVIL
   ============================================================ */
INSERT INTO dbo.DimAutomovil (
    CodigoAutomovil,
    Placa,
    Modelo,
    Marca,
    Linea
)
SELECT DISTINCT
    A.CodigoAutomovil,
    A.Placa,
    CONVERT(NVARCHAR(100), A.Modelo) AS Modelo,
    ISNULL(M.Descripcion, 'No especificado') AS Marca,
    ISNULL(L.Descripcion, 'No especificado') AS Linea
FROM DonaldV2.dbo.Automovil A
LEFT JOIN DonaldV2.dbo.Marca M
    ON M.CodigoMarca = A.CodigoMarca
LEFT JOIN DonaldV2.dbo.Linea L
    ON L.CodigoMarca = A.CodigoMarca
   AND L.CodigoLinea = A.CodigoLinea
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.DimAutomovil DA
    WHERE DA.CodigoAutomovil = A.CodigoAutomovil
);
GO

/* ============================================================
   4. CARGA DIMENSION SUCURSAL
   ============================================================ */
INSERT INTO dbo.DimSucursal (
    CodigoSucursal,
    NombreSucursal,
    NombreTaller,
    Departamento,
    Municipio
)
SELECT DISTINCT
    S.CodigoSucursal,
    S.NombreSucursal,
    COALESCE(T.NombreComercial, T.RazonSocial, 'No especificado') AS NombreTaller,
    ISNULL(DP.Descripcion, 'No especificado') AS Departamento,
    ISNULL(MU.Descripcion, 'No especificado') AS Municipio
FROM DonaldV2.dbo.Sucursal S
LEFT JOIN DonaldV2.dbo.Taller T
    ON T.CodigoTaller = S.CodigoTaller
OUTER APPLY (
    SELECT TOP 1
        SD.CodigoMunicipio,
        SD.DepartamentoCodigo
    FROM DonaldV2.dbo.SucursalDireccion SD
    WHERE SD.CodigoSucursal = S.CodigoSucursal
    ORDER BY SD.CodigoSucursalDireccion
) DIR
LEFT JOIN DonaldV2.dbo.Municipio MU
    ON MU.CodigoMunicipio = DIR.CodigoMunicipio
   AND MU.DepartamentoCodigo = DIR.DepartamentoCodigo
LEFT JOIN DonaldV2.dbo.Departamento DP
    ON DP.CodigoDepartamento = DIR.DepartamentoCodigo
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.DimSucursal DS
    WHERE DS.CodigoSucursal = S.CodigoSucursal
);
GO

/* ============================================================
   5. CARGA DIMENSION EMPLEADO
   Se deja PuestoTrabajo y DepartamentoTrabajo como No especificado
   para evitar depender de columnas de contrato que pueden variar.
   ============================================================ */
INSERT INTO dbo.DimEmpleado (
    CodigoEmpleado,
    CodigoSocioNegocio,
    NombreEmpleado,
    PuestoTrabajo,
    DepartamentoTrabajo
)
SELECT DISTINCT
    E.CodigoEmpleado,
    E.CodigoSocio AS CodigoSocioNegocio,
    COALESCE(
        NULLIF(LTRIM(RTRIM(CONCAT(
            ISNULL(SN.PrimerNombre, ''), ' ',
            ISNULL(SN.SegundoNombre, ''), ' ',
            ISNULL(SN.PrimerApellido, ''), ' ',
            ISNULL(SN.SegundoApellido, '')
        ))), ''),
        SN.RazonSocial,
        'Empleado sin nombre'
    ) AS NombreEmpleado,
    'No especificado' AS PuestoTrabajo,
    'No especificado' AS DepartamentoTrabajo
FROM DonaldV2.dbo.Empleado E
LEFT JOIN DonaldV2.dbo.SocioNegocio SN
    ON SN.CodigoSocio = E.CodigoSocio
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.DimEmpleado DE
    WHERE DE.CodigoEmpleado = E.CodigoEmpleado
);
GO

/* ============================================================
   6. CARGA DIMENSION TIPO DOCUMENTO
   Se toma desde DocumentoFiscal para no depender del nombre de la
   columna descriptiva de TipoDocumentoFiscal.
   ============================================================ */
INSERT INTO dbo.DimTipoDocumento (
    CodigoTipoDocumento,
    TipoDocumento
)
SELECT DISTINCT
    DF.CodigoTipoDocumentoFiscal,
    CONCAT('Tipo Documento ', DF.CodigoTipoDocumentoFiscal) AS TipoDocumento
FROM DonaldV2.dbo.DocumentoFiscal DF
WHERE DF.CodigoTipoDocumentoFiscal IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.DimTipoDocumento DTD
      WHERE DTD.CodigoTipoDocumento = DF.CodigoTipoDocumentoFiscal
  );
GO

/* ============================================================
   7. CARGA TABLA DE HECHOS
   Grano: una fila por orden de trabajo y documento fiscal asociado.
   Si no hay documento fiscal, usa el valor estimado de mano de obra
   y materiales de la orden.
   ============================================================ */
;WITH ManoObraOrden AS (
    SELECT
        DMO.NumeroOrden,
        DMO.CodigoTipoDocumentoFiscal,
        DMO.Serie,
        DMO.Numero,
        MIN(DMO.CodigoEmpleado) AS CodigoEmpleado,
        SUM(ISNULL(DMO.Unidades, 0) * ISNULL(MO.Precio, 0)) AS TotalManoObra
    FROM DonaldV2.dbo.DetalleManoDeObra DMO
    LEFT JOIN DonaldV2.dbo.ManoObra MO
        ON MO.CodigoManoObra = DMO.CodigoManoObra
    GROUP BY
        DMO.NumeroOrden,
        DMO.CodigoTipoDocumentoFiscal,
        DMO.Serie,
        DMO.Numero
),
MaterialOrden AS (
    SELECT
        DM.NumeroOrden,
        SUM(ISNULL(DM.Unidades, 0) * ISNULL(DM.PrecioVenta, 0)) AS TotalMateriales,
        SUM(ISNULL(DM.Unidades, 0)) AS CantidadMateriales
    FROM DonaldV2.dbo.DetalleMaterial DM
    GROUP BY DM.NumeroOrden
),
PagoDocumento AS (
    SELECT
        DP.CodigoTipoDocumentoFiscal,
        DP.Serie,
        DP.Numero,
        SUM(ISNULL(DP.Valor, 0)) AS TotalPagado
    FROM DonaldV2.dbo.DetallePago DP
    GROUP BY
        DP.CodigoTipoDocumentoFiscal,
        DP.Serie,
        DP.Numero
),
Fuente AS (
    SELECT
        OT.NumeroOrden,
        CI.NumeroCita,
        CI.CodigoCliente,
        CI.CodigoAutomovil,
        CI.CodigoSucursal,
        COALESCE(MO.CodigoEmpleado, CI.CodigoEmpleado) AS CodigoEmpleado,
        DF.CodigoTipoDocumentoFiscal,
        DF.Serie,
        DF.Numero,
        COALESCE(DF.FechaEmision, OT.FechaOrden, CI.FechaRecepcion, CI.FechaCita) AS FechaAnalisis,
        OT.Estado,
        ISNULL(DF.ValorTotal, ISNULL(MO.TotalManoObra, 0) + ISNULL(MAT.TotalMateriales, 0)) AS TotalFacturado,
        ISNULL(PAG.TotalPagado, 0) AS TotalPagado,
        ISNULL(MO.TotalManoObra, 0) AS TotalManoObra,
        ISNULL(MAT.TotalMateriales, 0) AS TotalMateriales,
        ISNULL(MAT.CantidadMateriales, 0) AS CantidadMateriales
    FROM DonaldV2.dbo.OrdeDeTrabajo OT
    INNER JOIN DonaldV2.dbo.Cita CI
        ON CI.NumeroCita = OT.NumeroCita
    LEFT JOIN ManoObraOrden MO
        ON MO.NumeroOrden = OT.NumeroOrden
    LEFT JOIN DonaldV2.dbo.DocumentoFiscal DF
        ON DF.CodigoTipoDocumentoFiscal = MO.CodigoTipoDocumentoFiscal
       AND DF.Serie = MO.Serie
       AND DF.Numero = MO.Numero
    LEFT JOIN MaterialOrden MAT
        ON MAT.NumeroOrden = OT.NumeroOrden
    LEFT JOIN PagoDocumento PAG
        ON PAG.CodigoTipoDocumentoFiscal = DF.CodigoTipoDocumentoFiscal
       AND PAG.Serie = DF.Serie
       AND PAG.Numero = DF.Numero
)
INSERT INTO dbo.FactOrdenCobro (
    TiempoKey,
    ClienteKey,
    AutomovilKey,
    SucursalKey,
    EmpleadoKey,
    TipoDocumentoKey,
    NumeroOrden,
    NumeroCita,
    DocumentoFiscalID,
    CantidadOrdenes,
    TotalFacturado,
    TotalPagado,
    TotalManoObra,
    TotalMateriales,
    CantidadMateriales,
    EstadoOrden
)
SELECT
    CONVERT(INT, CONVERT(CHAR(8), CAST(F.FechaAnalisis AS DATE), 112)) AS TiempoKey,
    DC.ClienteKey,
    DA.AutomovilKey,
    DS.SucursalKey,
    DE.EmpleadoKey,
    DTD.TipoDocumentoKey,
    F.NumeroOrden,
    F.NumeroCita,
    CASE
        WHEN F.CodigoTipoDocumentoFiscal IS NULL THEN NULL
        ELSE CONVERT(BIGINT, ABS(CHECKSUM(CONCAT(F.CodigoTipoDocumentoFiscal, '|', F.Serie, '|', F.Numero))))
    END AS DocumentoFiscalID,
    1 AS CantidadOrdenes,
    F.TotalFacturado,
    F.TotalPagado,
    F.TotalManoObra,
    F.TotalMateriales,
    F.CantidadMateriales,
    CONVERT(NVARCHAR(50), F.Estado) AS EstadoOrden
FROM Fuente F
INNER JOIN dbo.DimTiempo DT
    ON DT.Fecha = CAST(F.FechaAnalisis AS DATE)
INNER JOIN dbo.DimCliente DC
    ON DC.CodigoCliente = F.CodigoCliente
INNER JOIN dbo.DimAutomovil DA
    ON DA.CodigoAutomovil = F.CodigoAutomovil
INNER JOIN dbo.DimSucursal DS
    ON DS.CodigoSucursal = F.CodigoSucursal
LEFT JOIN dbo.DimEmpleado DE
    ON DE.CodigoEmpleado = F.CodigoEmpleado
LEFT JOIN dbo.DimTipoDocumento DTD
    ON DTD.CodigoTipoDocumento = F.CodigoTipoDocumentoFiscal
WHERE F.FechaAnalisis IS NOT NULL;
GO

PRINT 'Carga ETL finalizada correctamente.';
GO
