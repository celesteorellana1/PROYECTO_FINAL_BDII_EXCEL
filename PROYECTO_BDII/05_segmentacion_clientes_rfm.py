# ============================================================
# PROYECTO BDII - TALLER DONALD GT
# Segmentacion de clientes con modelo RFM y K-Means
# Ejecutar en Jupyter Notebook, VS Code o PowerShell
# ============================================================

# Instalar librerias si hace falta:
# pip install pandas pyodbc scikit-learn matplotlib openpyxl

import pandas as pd
import pyodbc
import matplotlib

# Se usa Agg para guardar la grafica como imagen y evitar que el programa se quede esperando una ventana.
matplotlib.use("Agg")
import matplotlib.pyplot as plt

from sklearn.preprocessing import StandardScaler
from sklearn.cluster import KMeans


# ============================================================
# 1. CONEXION A SQL SERVER
# ============================================================

# Si usas otra instancia, cambia SERVER.
# En tu caso funciona con punto porque ya usaste sqlcmd -S .
SERVER = r'.'
DATABASE = 'DonaldV2'
DRIVER = '{ODBC Driver 17 for SQL Server}'

print("Conectando a SQL Server...")

conn = pyodbc.connect(
    f'DRIVER={DRIVER};'
    f'SERVER={SERVER};'
    f'DATABASE={DATABASE};'
    f'Trusted_Connection=yes;'
    f'TrustServerCertificate=yes;'
)

print("Conexion exitosa.")


# ============================================================
# 2. CONSULTA RFM
# Recencia: dias desde la ultima visita
# Frecuencia: cantidad de visitas del cliente
# Valor monetario: total facturado por cliente
# ============================================================

query = r"""
WITH VisitasCliente AS (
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
WHERE V.FrecuenciaVisitas IS NOT NULL;
"""

print("Extrayendo datos RFM desde DonaldV2...")

rfm = pd.read_sql(query, conn)

print("Datos extraidos correctamente.")
print(rfm.head())
print(rfm.info())


# ============================================================
# 3. LIMPIEZA DE DATOS
# ============================================================

print("Limpiando datos...")

rfm['ValorMonetario'] = rfm['ValorMonetario'].fillna(0)
rfm['RecenciaDias'] = rfm['RecenciaDias'].fillna(rfm['RecenciaDias'].max())

rfm = rfm[
    (rfm['FrecuenciaVisitas'] > 0) &
    (rfm['RecenciaDias'] >= 0)
]

# Limitar valores extremos para que clientes atipicos no dominen el modelo.
for col in ['FrecuenciaVisitas', 'ValorMonetario']:
    limite_superior = rfm[col].quantile(0.99)
    rfm[col] = rfm[col].clip(upper=limite_superior)

print("Datos limpios.")
print("Total de clientes procesados:", len(rfm))


# ============================================================
# 4. VARIABLES DEL MODELO
# ============================================================

features = rfm[['FrecuenciaVisitas', 'RecenciaDias', 'ValorMonetario']].copy()

scaler = StandardScaler()
X_scaled = scaler.fit_transform(features)

print("Variables RFM escaladas correctamente.")


# ============================================================
# 5. METODO DEL CODO
# Se usa una muestra porque la base tiene muchos registros.
# No se usa silhouette_score porque con 350,000 clientes tarda demasiado.
# ============================================================

print("Calculando metodo del codo...")

inercias = []
ks = range(2, 9)

if len(rfm) > 50000:
    muestra = rfm.sample(n=50000, random_state=42)
    muestra_features = muestra[['FrecuenciaVisitas', 'RecenciaDias', 'ValorMonetario']].copy()
    muestra_scaled = scaler.transform(muestra_features)
else:
    muestra_scaled = X_scaled

for k in ks:
    print(f"Probando K={k}...")
    km = KMeans(n_clusters=k, random_state=42, n_init=10)
    km.fit(muestra_scaled)
    inercias.append(km.inertia_)

plt.figure(figsize=(8, 5))
plt.plot(list(ks), inercias, marker='o')
plt.xlabel('Numero de clusters K')
plt.ylabel('Inercia')
plt.title('Metodo del codo para K-Means')
plt.grid(True)
plt.savefig('metodo_codo_kmeans.png', dpi=150, bbox_inches='tight')
plt.close()

print("Grafica generada: metodo_codo_kmeans.png")


# ============================================================
# 6. MODELO FINAL K-MEANS
# ============================================================

print("Entrenando modelo K-Means final...")

k_final = 4
kmeans = KMeans(n_clusters=k_final, random_state=42, n_init=10)

rfm['Cluster'] = kmeans.fit_predict(X_scaled)

print("Modelo K-Means aplicado correctamente.")


# ============================================================
# 7. RESUMEN DE CLUSTERS
# ============================================================

resumen = rfm.groupby('Cluster').agg(
    Clientes=('CodigoCliente', 'count'),
    FrecuenciaPromedio=('FrecuenciaVisitas', 'mean'),
    RecenciaPromedioDias=('RecenciaDias', 'mean'),
    ValorPromedio=('ValorMonetario', 'mean')
).reset_index()

print("Resumen de clusters:")
print(resumen.sort_values('ValorPromedio', ascending=False))


# ============================================================
# 8. ASIGNACION DE ETIQUETAS COMERCIALES
# ============================================================

stats = resumen.copy()

stats['RankFrecuencia'] = stats['FrecuenciaPromedio'].rank(ascending=True)
stats['RankValor'] = stats['ValorPromedio'].rank(ascending=True)
stats['RankRecencia'] = stats['RecenciaPromedioDias'].rank(ascending=False)

stats['Score'] = (
    stats['RankFrecuencia'] +
    stats['RankValor'] +
    stats['RankRecencia']
)

cluster_vip = stats.sort_values('Score', ascending=False).iloc[0]['Cluster']
cluster_riesgo = stats.sort_values('RecenciaPromedioDias', ascending=False).iloc[0]['Cluster']
cluster_bajo = stats.sort_values(['ValorPromedio', 'FrecuenciaPromedio'], ascending=True).iloc[0]['Cluster']

nombres = {}

for cluster in stats['Cluster']:
    if cluster == cluster_vip:
        nombres[cluster] = 'Clientes VIP'
    elif cluster == cluster_riesgo:
        nombres[cluster] = 'Clientes en riesgo de abandono'
    elif cluster == cluster_bajo:
        nombres[cluster] = 'Clientes esporadicos de bajo ticket'
    else:
        nombres[cluster] = 'Clientes frecuentes o potenciales'

rfm['Segmento'] = rfm['Cluster'].map(nombres)

print("Primeros clientes segmentados:")
print(
    rfm[
        [
            'CodigoCliente',
            'NombreCliente',
            'FrecuenciaVisitas',
            'RecenciaDias',
            'ValorMonetario',
            'Cluster',
            'Segmento'
        ]
    ].head(20)
)


# ============================================================
# 9. ESTRATEGIAS DE MARKETING
# ============================================================

estrategias = {
    'Clientes VIP': 'Beneficios exclusivos, prioridad de atencion y promociones para mantenimiento preventivo.',
    'Clientes en riesgo de abandono': 'Cupones de regreso, recordatorios personalizados y seguimiento por telefono o correo.',
    'Clientes esporadicos de bajo ticket': 'Promociones de servicios basicos, combos economicos y campanias por temporada.',
    'Clientes frecuentes o potenciales': 'Programa de fidelizacion, paquetes de mantenimiento y venta cruzada de servicios.'
}

rfm['EstrategiaMarketing'] = rfm['Segmento'].map(estrategias)


# ============================================================
# 10. EXPORTACION DE RESULTADOS
# ============================================================

print("Exportando resultados. Esto puede tardar unos minutos...")

rfm.to_excel('segmentacion_clientes_rfm_donald.xlsx', index=False)
rfm.to_csv('segmentacion_clientes_rfm_donald.csv', index=False, encoding='utf-8-sig')

resumen.to_excel('resumen_clusters_rfm_donald.xlsx', index=False)

print("Proceso finalizado correctamente.")
print("Archivos generados:")
print("- segmentacion_clientes_rfm_donald.xlsx")
print("- segmentacion_clientes_rfm_donald.csv")
print("- resumen_clusters_rfm_donald.xlsx")
print("- metodo_codo_kmeans.png")