/* ============================================================
   PROYECTO BI - TALLER DONALD GT
   Script 01: Crear Data Warehouse DonaldDW
   Modelo: Multidimensional tipo estrella
   Hecho seleccionado: Ordenes de trabajo y cobros
   Autor: Proyecto académico Base de Datos II
   ============================================================ */

IF DB_ID('DonaldDW') IS NULL
BEGIN
    CREATE DATABASE DonaldDW;
END;
GO

USE DonaldDW;
GO

/* Limpieza para poder volver a ejecutar durante pruebas */
IF OBJECT_ID('dbo.FactOrdenCobro', 'U') IS NOT NULL DROP TABLE dbo.FactOrdenCobro;
IF OBJECT_ID('dbo.DimTipoDocumento', 'U') IS NOT NULL DROP TABLE dbo.DimTipoDocumento;
IF OBJECT_ID('dbo.DimEmpleado', 'U') IS NOT NULL DROP TABLE dbo.DimEmpleado;
IF OBJECT_ID('dbo.DimSucursal', 'U') IS NOT NULL DROP TABLE dbo.DimSucursal;
IF OBJECT_ID('dbo.DimAutomovil', 'U') IS NOT NULL DROP TABLE dbo.DimAutomovil;
IF OBJECT_ID('dbo.DimCliente', 'U') IS NOT NULL DROP TABLE dbo.DimCliente;
IF OBJECT_ID('dbo.DimTiempo', 'U') IS NOT NULL DROP TABLE dbo.DimTiempo;
GO

/* Dimension de tiempo: jerarquia Anio > Semestre > Trimestre > Mes > Dia */
CREATE TABLE dbo.DimTiempo (
    TiempoKey           INT             NOT NULL PRIMARY KEY, -- formato YYYYMMDD
    Fecha               DATE            NOT NULL UNIQUE,
    Anio                INT             NOT NULL,
    Semestre            INT             NOT NULL,
    Trimestre           INT             NOT NULL,
    MesNumero           INT             NOT NULL,
    MesNombre           NVARCHAR(20)    NOT NULL,
    DiaMes              INT             NOT NULL,
    DiaSemanaNumero     INT             NOT NULL,
    DiaSemanaNombre     NVARCHAR(20)    NOT NULL,
    EsFinDeSemana       BIT             NOT NULL
);
GO

CREATE TABLE dbo.DimCliente (
    ClienteKey          INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoCliente       INT               NOT NULL,
    CodigoSocioNegocio  INT               NULL,
    NombreCliente       NVARCHAR(250)     NULL,
    TipoCliente         NVARCHAR(100)     NULL,
    Departamento        NVARCHAR(100)     NULL,
    Municipio           NVARCHAR(100)     NULL,
    FechaCarga          DATETIME2         NOT NULL DEFAULT SYSDATETIME()
);
GO
CREATE INDEX IX_DimCliente_CodigoCliente ON dbo.DimCliente(CodigoCliente);
GO

/* Jerarquia sugerida: Marca > Linea > Modelo > Placa */
CREATE TABLE dbo.DimAutomovil (
    AutomovilKey        INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoAutomovil     INT               NOT NULL,
    Placa               NVARCHAR(50)      NULL,
    Modelo              NVARCHAR(100)     NULL,
    Marca               NVARCHAR(100)     NULL,
    Linea               NVARCHAR(100)     NULL,
    FechaCarga          DATETIME2         NOT NULL DEFAULT SYSDATETIME()
);
GO
CREATE INDEX IX_DimAutomovil_CodigoAutomovil ON dbo.DimAutomovil(CodigoAutomovil);
GO

/* Jerarquia sugerida: Departamento > Municipio > Taller > Sucursal */
CREATE TABLE dbo.DimSucursal (
    SucursalKey         INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoSucursal      INT               NOT NULL,
    NombreSucursal      NVARCHAR(150)     NULL,
    NombreTaller        NVARCHAR(150)     NULL,
    Departamento        NVARCHAR(100)     NULL,
    Municipio           NVARCHAR(100)     NULL,
    FechaCarga          DATETIME2         NOT NULL DEFAULT SYSDATETIME()
);
GO
CREATE INDEX IX_DimSucursal_CodigoSucursal ON dbo.DimSucursal(CodigoSucursal);
GO

CREATE TABLE dbo.DimEmpleado (
    EmpleadoKey         INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoEmpleado      INT               NOT NULL,
    CodigoSocioNegocio  INT               NULL,
    NombreEmpleado      NVARCHAR(250)     NULL,
    PuestoTrabajo       NVARCHAR(150)     NULL,
    DepartamentoTrabajo NVARCHAR(150)     NULL,
    FechaCarga          DATETIME2         NOT NULL DEFAULT SYSDATETIME()
);
GO
CREATE INDEX IX_DimEmpleado_CodigoEmpleado ON dbo.DimEmpleado(CodigoEmpleado);
GO

CREATE TABLE dbo.DimTipoDocumento (
    TipoDocumentoKey        INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CodigoTipoDocumento     INT               NOT NULL,
    TipoDocumento           NVARCHAR(150)     NULL,
    FechaCarga              DATETIME2         NOT NULL DEFAULT SYSDATETIME()
);
GO
CREATE INDEX IX_DimTipoDocumento_CodigoTipoDocumento ON dbo.DimTipoDocumento(CodigoTipoDocumento);
GO

CREATE TABLE dbo.FactOrdenCobro (
    FactOrdenCobroKey   BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    TiempoKey           INT                   NOT NULL,
    ClienteKey          INT                   NOT NULL,
    AutomovilKey        INT                   NOT NULL,
    SucursalKey         INT                   NOT NULL,
    EmpleadoKey         INT                   NULL,
    TipoDocumentoKey    INT                   NULL,
    NumeroOrden         BIGINT                NULL,
    NumeroCita          BIGINT                NULL,
    DocumentoFiscalID   BIGINT                NULL,
    CantidadOrdenes     INT                   NOT NULL DEFAULT 1,
    TotalFacturado      DECIMAL(18,2)         NOT NULL DEFAULT 0,
    TotalPagado         DECIMAL(18,2)         NOT NULL DEFAULT 0,
    TotalManoObra       DECIMAL(18,2)         NOT NULL DEFAULT 0,
    TotalMateriales     DECIMAL(18,2)         NOT NULL DEFAULT 0,
    CantidadMateriales  DECIMAL(18,2)         NOT NULL DEFAULT 0,
    EstadoOrden         NVARCHAR(50)          NULL,
    FechaCarga          DATETIME2             NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT FK_FactOrdenCobro_DimTiempo FOREIGN KEY (TiempoKey) REFERENCES dbo.DimTiempo(TiempoKey),
    CONSTRAINT FK_FactOrdenCobro_DimCliente FOREIGN KEY (ClienteKey) REFERENCES dbo.DimCliente(ClienteKey),
    CONSTRAINT FK_FactOrdenCobro_DimAutomovil FOREIGN KEY (AutomovilKey) REFERENCES dbo.DimAutomovil(AutomovilKey),
    CONSTRAINT FK_FactOrdenCobro_DimSucursal FOREIGN KEY (SucursalKey) REFERENCES dbo.DimSucursal(SucursalKey),
    CONSTRAINT FK_FactOrdenCobro_DimEmpleado FOREIGN KEY (EmpleadoKey) REFERENCES dbo.DimEmpleado(EmpleadoKey),
    CONSTRAINT FK_FactOrdenCobro_DimTipoDocumento FOREIGN KEY (TipoDocumentoKey) REFERENCES dbo.DimTipoDocumento(TipoDocumentoKey)
);
GO

CREATE INDEX IX_FactOrdenCobro_Tiempo ON dbo.FactOrdenCobro(TiempoKey);
CREATE INDEX IX_FactOrdenCobro_Cliente ON dbo.FactOrdenCobro(ClienteKey);
CREATE INDEX IX_FactOrdenCobro_Automovil ON dbo.FactOrdenCobro(AutomovilKey);
CREATE INDEX IX_FactOrdenCobro_Sucursal ON dbo.FactOrdenCobro(SucursalKey);
GO

PRINT 'Data Warehouse DonaldDW creado correctamente.';
GO
