/* ============================================================
   PROYECTO BI - TALLER DONALD GT
   Consulta RFM para DonaldV2
   Objetivo: Frecuencia, recencia y valor monetario por cliente
   ============================================================ */

USE DonaldV2;
GO

;WITH VisitasCliente AS (
    SELECT
        C.CodigoCliente,
        COUNT(DISTINCT CI.NumeroCita) AS FrecuenciaVisitas,
        MAX(COALESCE(CI.FechaRecepcion, CI.FechaCita)) AS UltimaVisita
    FROM dbo.Cliente C
    INNER JOIN dbo.Cita CI
        ON CI.CodigoCliente = C.CodigoCliente
    GROUP BY C.CodigoCliente
),
DocumentosCliente AS (
    SELECT DISTINCT
        CI.CodigoCliente,
        DF.CodigoTipoDocumentoFiscal,
        DF.Serie,
        DF.Numero,
        DF.ValorTotal
    FROM dbo.Cita CI
    INNER JOIN dbo.OrdeDeTrabajo OT
        ON OT.NumeroCita = CI.NumeroCita
    INNER JOIN dbo.DetalleManoDeObra DMO
        ON DMO.NumeroOrden = OT.NumeroOrden
    INNER JOIN dbo.DocumentoFiscal DF
        ON DF.CodigoTipoDocumentoFiscal = DMO.CodigoTipoDocumentoFiscal
       AND DF.Serie = DMO.Serie
       AND DF.Numero = DMO.Numero
),
ValorCliente AS (
    SELECT
        CodigoCliente,
        SUM(ISNULL(ValorTotal, 0)) AS ValorMonetario
    FROM DocumentosCliente
    GROUP BY CodigoCliente
)
SELECT
    C.CodigoCliente,
    C.CodigoSocio,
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
    ISNULL(V.FrecuenciaVisitas, 0) AS FrecuenciaVisitas,
    DATEDIFF(DAY, V.UltimaVisita, GETDATE()) AS RecenciaDias,
    ISNULL(VC.ValorMonetario, 0) AS ValorMonetario
FROM dbo.Cliente C
INNER JOIN dbo.SocioNegocio SN
    ON SN.CodigoSocio = C.CodigoSocio
LEFT JOIN VisitasCliente V
    ON V.CodigoCliente = C.CodigoCliente
LEFT JOIN ValorCliente VC
    ON VC.CodigoCliente = C.CodigoCliente
WHERE V.FrecuenciaVisitas IS NOT NULL
ORDER BY ValorMonetario DESC;
GO
