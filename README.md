- **Proyecto:** PROYECTO FINAL (CAPSTONE) - SQL / PostgreSQL - Multirubro
- **Archivo:** `README.md`
- **Base:** `capstone_project` (Multirubro)
- **Autora:** Dora Alegre — Comisión: N°93630

---

# Análisis de Ventas E-Commerce con SQL (PostgreSQL)

Proyecto integral de modelado de datos, limpieza y análisis de negocio sobre una base de datos relacional de comercio electrónico desarrollada en **PostgreSQL**. El objetivo es transformar registros transaccionales en indicadores accionables para la toma de decisiones comerciales, financieras y de catálogo.

---

## Estructura del Repositorio

- `estructura.sql`: Creación de la base de datos, definición de tablas, claves primarias/foráneas, restricciones de integridad y carga inicial de datos (incluyendo valores `NULL` controlados para auditoría).
- `Analisis.sql`: Bloque de auditoría de calidad de datos y 5 consultas analíticas con `JOIN`, `COALESCE`, CTEs (`WITH`), `CASE WHEN` y Window Functions (`RANK()`, `SUM() OVER ()`).
- `README.md`: Documentación técnica, criterios de negocio, hallazgos y recomendaciones.

---

## Modelo de Datos

La base está normalizada en **5 tablas relacionales**:

1. `categorias`: Rubros del catálogo (`Electrónica`, `Hogar`, `Deportes`, `Indumentaria`, `Libros`).
2. `productos`: Catálogo con precio de lista, stock, categoría y estado de publicación (`activo`).
3. `clientes`: Datos maestros de los compradores.
4. `pedidos`: Cabecera de cada orden con fecha, estado (`entregado`, `enviado`, `pendiente`, `cancelado`), método de pago y costo de envío.
5. `detalle_pedidos`: Líneas de producto por pedido (cantidad, precio unitario y descuento aplicado).

---

## Auditoría y Reglas de Limpieza de Datos

Antes de calcular métricas financieras se auditaron valores faltantes (`NULL`) y estados de pedido:

| Tabla / Campo | Nulos detectados | Criterio de negocio aplicado |
| :--- | :---: | :--- |
| `productos.precio` | 2 | Se mantienen en catálogo (*Teclado Mecánico* y *Mancuernas 5kg*) para evidenciar impacto en facturación. |
| `pedidos.fecha_pedido` | 0 | Serie temporal completa; se mantiene `IS NOT NULL` como buena práctica defensiva. |
| `pedidos.costo_envio` | 14 | Imputable a `0` mediante `COALESCE` en caso de incluir envíos. |
| `detalle_pedidos.precio_unitario` | 52 | Rescatado con el precio de lista del catálogo: `COALESCE(dp.precio_unitario, pr.precio, 0)`. |
| `detalle_pedidos.descuento` | 34 | Imputado como sin descuento (`0%`): `COALESCE(dp.descuento, 0)`. |

**Regla de facturación efectiva:** En todas las consultas comerciales se excluyen los pedidos con `estado = 'cancelado'`, aplicando la fórmula:

```sql
dp.cantidad * COALESCE(dp.precio_unitario, pr.precio, 0) * (1 - COALESCE(dp.descuento, 0) / 100.0)
```

---

## Principales Hallazgos del Análisis

### 1. Top 5 Clientes por Gasto Total
- **Ezequiel Castro** lidera en facturación (**$1.618.939,60**) con solo **7 pedidos**, destacándose por un ticket promedio muy alto.
- **Santiago Romero** ocupa el segundo lugar (**$1.394.206,52**) pero lidera en **frecuencia de compra (13 pedidos)**, casi duplicando al resto del Top 5.
- Completan el podio **Lucas Benítez** ($1.358.710,35 en 9 pedidos), **Juan López** ($1.335.281,19 en 7 pedidos) y **Carolina Acosta** ($1.146.834,37 en 7 pedidos).

### 2. Evolución Mensual de Ventas
- **Picos de facturación:** **Mayo 2025** ($1.876.927,83 con 8 pedidos) y **Octubre 2025** ($1.656.461,60 con 8 pedidos). En 2026 se destacaron marzo ($1.170.584,24), julio ($1.124.159,20) y mayo ($1.037.287,36).
- **Meses más bajos:** **Enero 2025** ($125.076,60 con 2 pedidos) y **Junio 2026** ($359.991,10 con 3 pedidos).
- **Volumen vs. Ticket:** **Junio 2025** registró el máximo de pedidos (13), pero facturó $629.878,94 —un tercio de mayo 2025— confirmando que los picos de ingresos dependen más del mix de productos de alto valor que de la cantidad de órdenes.

### 3. Los 3 Productos Menos Vendidos (`CTE` + `LEFT JOIN`)
- **Bicicleta Fija (`activo = TRUE`)**: **0 unidades vendidas**. Producto de alto valor que inmoviliza capital.
- **Manual de SQL para Principiantes (`activo = FALSE`)**: **0 unidades vendidas** por encontrarse inactivo en el catálogo (causa operativa, no de demanda).
- **Set de Cuchillos x6 (`activo = TRUE`)**: **5 unidades vendidas**, baja rotación dentro de Hogar.

### 4. Ranking de Productos por Categoría (`CTE` + `RANK()`)
Líderes en facturación de cada rubro:
- **Electrónica:** *Smartwatch Deportivo* — **$3.752.096,14** (30 u.), producto N°1 de toda la tienda.
- **Indumentaria:** *Zapatillas Running* — **$2.906.975,78** (26 u.).
- **Hogar:** *Pava Eléctrica* — **$1.229.112,50** (34 u.).
- **Deportes:** *Pelota de Fútbol Nro 5* — **$1.190.228,49** (36 u.).
- **Libros:** *Hábitos Atómicos* — **$743.969,35** (27 u.).

> **Alerta de calidad de datos:** *Teclado Mecánico* (24 u.) y *Mancuernas 5kg (par)* (16 u.) registran rotación real pero figuran con **$0** de facturación al no tener precio ni en catálogo ni en el detalle. La facturación real del negocio está subestimada hasta corregir estos maestros.

### 5. Ventas y Ticket Promedio por Método de Pago (`CTE` + `CASE WHEN`)

| Método de pago | Tipo | Pedidos | Facturación | Ticket promedio | Participación |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `mercado_pago` | Digital / Transferencia | 48 | $5.548.413,36 | $115.591,95 | 33,44% |
| `tarjeta_credito` | Tarjetas | 43 | $5.432.017,28 | $126.325,98 | 32,74% |
| `transferencia` | Digital / Transferencia | 23 | $2.364.594,28 | $102.808,45 | 14,25% |
| `efectivo` | Efectivo | 11 | $1.637.750,05 | $148.886,37 | 9,87% |
| `tarjeta_debito` | Tarjetas | 24 | $1.608.972,78 | $67.040,53 | 9,70% |

- **Mercado Pago** y **Tarjeta de crédito** concentran el **66,18%** de la facturación total.
- **Efectivo** presenta el ticket promedio más alto ($148.886,37), aunque sobre un volumen reducido (11 pedidos), mientras que **Tarjeta de débito** registra el ticket más bajo ($67.040,53).

---

## Recomendaciones Accionables

1. **Corrección urgente de precios maestros:** Cargar el precio de lista de *Teclado Mecánico* y *Mancuernas 5kg (par)* y agregar una restricción `NOT NULL` / validación en el checkout para evitar ventas sin importe.
2. **Fidelización diferenciada:** Ofrecer beneficios por monto mínimo a clientes de ticket alto (como Ezequiel Castro) y un programa de puntos o envíos bonificados a compradores recurrentes (como Santiago Romero).
3. **Alianzas financieras:** Priorizar acuerdos de cuotas sin interés con bancos para **tarjeta de crédito** (clave también para destrabar productos de ticket alto como la *Bicicleta Fija*) y reintegros con **Mercado Pago**.
4. **Impulso de ticket en débito y transferencia:** Implementar promociones (por ejemplo, envío gratis superando un monto mínimo) para elevar el ticket promedio en `tarjeta_debito` y `transferencia`.

---

## Cómo Ejecutar el Proyecto

1. Abrir **DBeaver** conectado a una instancia de **PostgreSQL**.
2. Ejecutar el script `estructura.sql` para crear la base, las tablas y poblar los datos.
3. Ejecutar `Analisis.sql` (completo o por bloques) para reproducir la auditoría de
