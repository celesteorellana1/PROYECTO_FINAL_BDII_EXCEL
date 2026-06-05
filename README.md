# PROYECTO BDII - Taller Donald GT

## Inteligencia de Negocios y Segmentación de Clientes

Este proyecto utiliza la base de datos `DonaldV2` del taller Donald GT para construir un sistema de Inteligencia de Negocios.
Se creó un Data Warehouse llamado `DonaldDW`, se realizó un dashboard en Power BI y se aplicó minería de datos con Python usando RFM y K-Means.

---

# Requisitos previos

Antes de ejecutar el proyecto se debe tener instalado:

* SQL Server
* SQL Server Management Studio
* SQLCMD
* Power BI Desktop
* Python 3.11 o superior
* Driver ODBC 17 para SQL Server

---

# Verificar conexión con SQL Server

Abrir PowerShell y ejecutar:

```powershell
sqlcmd -S . -E -Q "SELECT @@SERVERNAME AS Servidor;"
```

Si funciona, se puede usar el servidor:

```text
.
```

También se puede probar con:

```powershell
sqlcmd -S ".\SQLEXPRESS" -E -Q "SELECT @@SERVERNAME AS Servidor;"
```

En este proyecto se utilizó:

```text
CELESTE\SQLEXPRESS
```

---

# Verificar que existe la base DonaldV2

Ejecutar:

```powershell
sqlcmd -S . -E -Q "SELECT name FROM sys.databases WHERE name = 'DonaldV2';"
```

Debe aparecer:

```text
DonaldV2
```


# Revisar esquema de la base DonaldV2

Este script permite revisar tablas y columnas principales de la base original.

```powershell
sqlcmd -S . -E -i ".\00_revision_esquema.sql" -o ".\salida_00_revision.txt"
```

Abrir resultado:

```powershell
notepad ".\salida_00_revision.txt"
```

---

# Crear el Data Warehouse

Este comando crea la base de datos `DonaldDW` y sus tablas de dimensiones y hechos.

```powershell
sqlcmd -S . -E -i ".\01_crear_datawarehouse.sql" -o ".\salida_01_crear_dw.txt"
```

Abrir resultado:

```powershell
notepad ".\salida_01_crear_dw.txt"
```

---

# Cargar datos al Data Warehouse

Este comando ejecuta el proceso ETL.

El proceso ETL extrae datos de `DonaldV2`, los transforma y los carga en `DonaldDW`.

```powershell
sqlcmd -S . -E -i ".\02_cargar_datawarehouse_etl.sql" -o ".\salida_02_etl.txt"
```

Abrir resultado:

```powershell
notepad ".\salida_02_etl.txt"
```

---

# Verificar que se creó DonaldDW

Ejecutar:

```powershell
sqlcmd -S . -E -Q "SELECT name FROM sys.databases WHERE name IN ('DonaldV2','DonaldDW');"
```

Debe aparecer:

```text
DonaldV2
DonaldDW
```

# Ejecutar consultas de validación para Power BI

```powershell
sqlcmd -S . -E -d DonaldDW -i ".\03_consultas_validacion_powerbi.sql" -o ".\salida_03_validacion.txt"
```

Abrir resultado:

```powershell
notepad ".\salida_03_validacion.txt"
```

---

# Conectar Power BI a SQL Server

Abrir Power BI Desktop.

Seleccionar:

```text
Obtener datos → SQL Server
```

Configurar:

```text
Servidor: CELESTE\SQLEXPRESS
Base de datos: DonaldDW
Modo de conectividad: Importar
```

Autenticación:

```text
Windows → Usar mis credenciales actuales
```

Seleccionar las tablas:

```text
DimTiempo
DimCliente
DimAutomovil
DimSucursal
DimEmpleado
DimTipoDocumento
FactOrdenCobro
```

Presionar:

```text
Cargar
```

---

# Relaciones del modelo en Power BI

El modelo debe quedar como modelo estrella.

Relaciones principales:

```text
FactOrdenCobro[TiempoKey]        → DimTiempo[TiempoKey]
FactOrdenCobro[ClienteKey]       → DimCliente[ClienteKey]
FactOrdenCobro[AutomovilKey]     → DimAutomovil[AutomovilKey]
FactOrdenCobro[SucursalKey]      → DimSucursal[SucursalKey]
FactOrdenCobro[EmpleadoKey]      → DimEmpleado[EmpleadoKey]
FactOrdenCobro[TipoDocumentoKey] → DimTipoDocumento[TipoDocumentoKey]
```

---

# Medidas DAX en Power BI

Crear estas medidas en la tabla `FactOrdenCobro`.

```DAX
Total Facturado = SUM(FactOrdenCobro[TotalFacturado])
```

```DAX
Total Pagado = SUM(FactOrdenCobro[TotalPagado])
```

```DAX
Cantidad Ordenes = SUM(FactOrdenCobro[CantidadOrdenes])
```

```DAX
Ticket Promedio = DIVIDE([Total Facturado], [Cantidad Ordenes])
```

```DAX
Porcentaje Cobrado = DIVIDE([Total Pagado], [Total Facturado])
```

```DAX
Total Mano Obra = SUM(FactOrdenCobro[TotalManoObra])
```

```DAX
Total Materiales = SUM(FactOrdenCobro[TotalMateriales])
```

---

# Visualizaciones creadas en Power BI

El dashboard contiene:

* Total facturado
* Total pagado
* Cantidad de órdenes
* Ticket promedio
* Total facturado por año y mes
* Total facturado por sucursal
* Total facturado por marca
* Top clientes por facturación
* Filtros por año, sucursal y marca

---

# Jerarquías en Power BI

Se crearon las siguientes jerarquías:

## Jerarquía de tiempo

```text
Año → Trimestre → Mes → Fecha
```

## Jerarquía de ubicación

```text
Departamento → Municipio → Taller → Sucursal
```

## Jerarquía de vehículo

```text
Marca → Línea → Modelo → Placa
```

---

# Instalación de librerías de Python

Para ejecutar la segmentación de clientes se deben instalar las librerías necesarias.

Ejecutar:

```powershell
py -m pip install pandas pyodbc scikit-learn matplotlib openpyxl
```

También puede usarse:

```powershell
pip install pandas pyodbc scikit-learn matplotlib openpyxl
```

---

# Ejecutar segmentación RFM con K-Means

Entrar a la carpeta del proyecto:

```powershell
cd "$env:USERPROFILE\ESCRITORIO\PROYECTO_BDII\PROYECTO_BDII"
```

Ejecutar el archivo Python:

```powershell
py .\05_segmentacion_clientes_rfm.py
```

El script realiza:

* Conexión a SQL Server
* Extracción de datos desde `DonaldV2`
* Cálculo de Recencia
* Cálculo de Frecuencia
* Cálculo de Valor Monetario
* Escalado de variables
* Aplicación de K-Means
* Segmentación de clientes
* Exportación de resultados

---

# Archivos generados por Python

Después de ejecutar el script se generan estos archivos:

```text
segmentacion_clientes_rfm_donald.xlsx
segmentacion_clientes_rfm_donald.csv
resumen_clusters_rfm_donald.xlsx
metodo_codo_kmeans.png
```

---

#  Abrir archivos generados

Abrir archivo principal de clientes segmentados:

```powershell
start .\segmentacion_clientes_rfm_donald.xlsx
```

Abrir resumen de clusters:

```powershell
start .\resumen_clusters_rfm_donald.xlsx
```

Abrir gráfica del método del codo:

```powershell
start .\metodo_codo_kmeans.png
```


# Comandos principales resumidos

```powershell
cd "$env:USERPROFILE\ESCRITORIO\PROYECTO_BDII\PROYECTO_BDII"
```

```powershell
sqlcmd -S . -E -i ".\00_revision_esquema.sql" -o ".\salida_00_revision.txt"
```

```powershell
sqlcmd -S . -E -i ".\01_crear_datawarehouse.sql" -o ".\salida_01_crear_dw.txt"
```

```powershell
sqlcmd -S . -E -i ".\02_cargar_datawarehouse_etl.sql" -o ".\salida_02_etl.txt"
```

```powershell
sqlcmd -S . -E -d DonaldDW -i ".\03_consultas_validacion_powerbi.sql" -o ".\salida_03_validacion.txt"
```

```powershell
py -m pip install pandas pyodbc scikit-learn matplotlib openpyxl
```

```powershell
py .\05_segmentacion_clientes_rfm.py
```