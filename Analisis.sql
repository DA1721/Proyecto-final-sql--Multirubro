--==========================================================================================================================
--AUDITORIA Y LIMPIEZA DE DATOS (DETECCION DE NULOS)
--==========================================================================================================================

--Identifico los productos que no tienen precio de lista para asegurarme de que todos los productos cuenten con un precio a fin
--de calcular la facturación. 

SELECT id_producto, nombre, precio
FROM productos
WHERE precio IS NULL;



-- Verifico fechas y costos de envío faltantes en pedidos para definir si hay registros que deban excluirse o 
--imputarlos utilizando COALESCE

SELECT
    COUNT(*) FILTER (WHERE fecha_pedido IS NULL) AS pedidos_sin_fecha,
    COUNT(*) FILTER (WHERE costo_envio IS NULL)  AS pedidos_sin_envio
FROM pedidos;

--Se detectaron precios unitarios y descuentos nulos en el detalle de ventas:
--Los precios faltantes se imputarán con el precio de lista del producto y
--los descuentos nulos se asumen como 0% mediante COALESCE


SELECT
    COUNT(*) FILTER (WHERE precio_unitario IS NULL) AS detalle_sin_precio,
    COUNT(*) FILTER (WHERE descuento IS NULL)       AS detalle_sin_descuento
FROM detalle_pedidos;


--==============================================================================
--CONSULTA 1: TOP 5 CLIENTES CON MAYOR VOLUMEN DE COMPRA (EXCLUYENDO LAS DEVOLUCIONES)
-- A FIN DE ESTABLECER ACCIONES DE FIDELIZACIÓN COMO POR EJEMPLO DESCUENTOS ESPECIALES 
--===================================================================================

SELECT
c.id_cliente,
    c.nombre ||' '|| c.apellido AS cliente,
    COUNT(DISTINCT p.id_pedido) AS cantidad_pedidos,
    ROUND(
        SUM(
            dp.cantidad
            * COALESCE(dp.precio_unitario, pr.precio, 0)
            * (1 - COALESCE(dp.descuento, 0) / 100.0)
        ), 2
    ) AS gasto_total
FROM clientes c
JOIN pedidos p          ON c.id_cliente = p.id_cliente
JOIN detalle_pedidos dp ON p.id_pedido = dp.id_pedido
JOIN productos pr       ON dp.id_producto = pr.id_producto
WHERE p.estado <> 'cancelado'
GROUP BY c.id_cliente, c.nombre, c.apellido
ORDER BY gasto_total DESC
LIMIT 5;


-- =====================================================================
-- CONSULTA 2: VENTAS TOTALES POR MES
-- Para analizar la evolución mensual de la facturación y el volumen de
-- pedidos efectivos (excluyendo cancelados y registros sin fecha) para
-- detectar estacionalidad, meses de mayor  demanda y meses flojos.
-- =====================================================================
SELECT
    DATE_TRUNC('month', p.fecha_pedido)::DATE AS mes,
    COUNT(DISTINCT p.id_pedido) AS cantidad_pedidos,
    ROUND(
    SUM(dp.cantidad      * COALESCE(dp.precio_unitario, pr.precio, 0)
      
            * (1 - COALESCE(dp.descuento, 0) / 100.0)
        ),2) AS ventas_totales
FROM pedidos p
JOIN detalle_pedidos dp ON p.id_pedido = dp.id_pedido
JOIN productos pr       ON dp.id_producto = pr.id_producto
WHERE p.fecha_pedido IS NOT NULL
  AND p.estado <> 'cancelado'
GROUP BY mes
ORDER BY mes;



-- =====================================================================
-- CONSULTA 3: LOS 3 PRODUCTOS MENOS VENDIDOS
-- Utilizo una CTE para determinar las unidades efectivamente vendidas
-- (excluyendo pedidos cancelados) y luego utilizo LEFT JOIN desde el
-- catálogo completo para detectar productos de baja rotación o sin ventas,
-- y así evaluar si conviene promocionarlos o discontinuarlos.
-- =====================================================================
WITH ventas_efectivas AS (
    SELECT
        dp.id_producto,
        SUM(dp.cantidad) AS total_vendido
    FROM detalle_pedidos dp
    JOIN pedidos p ON dp.id_pedido = p.id_pedido
    WHERE p.estado <> 'cancelado'
    GROUP BY dp.id_producto
)
SELECT
    pr.id_producto,
    pr.nombre AS producto,
    pr.activo,
    COALESCE(ve.total_vendido, 0) AS unidades_vendidas
FROM productos pr
LEFT JOIN ventas_efectivas ve ON pr.id_producto = ve.id_producto
ORDER BY unidades_vendidas ASC, pr.nombre ASC
LIMIT 3;


-- =====================================================================
-- CONSULTA 4: RANKING DE PRODUCTOS POR CATEGORÍA (WINDOW FUNCTION)
-- Calculo la facturación y unidades vendidas de cada producto dentro
-- de su rubro (excluyendo cancelados) y aplico RANK() 
-- por categoría para identificar el producto líder de cada segmento.
-- =====================================================================
WITH ventas_por_producto AS (
    SELECT
        cat.nombre AS categoria,
        pr.nombre  AS producto,
        SUM(dp.cantidad) AS unidades_vendidas,
        ROUND(
            SUM(
                dp.cantidad
                * COALESCE(dp.precio_unitario, pr.precio, 0)
                * (1 - COALESCE(dp.descuento, 0) / 100.0)
            ),
            2
        ) AS facturacion_total
    FROM categorias cat
    JOIN productos pr       ON cat.id_categoria = pr.id_categoria
    JOIN detalle_pedidos dp ON pr.id_producto = dp.id_producto
    JOIN pedidos p          ON dp.id_pedido = p.id_pedido
    WHERE p.estado <> 'cancelado'
    GROUP BY cat.nombre, pr.nombre
)
SELECT
    categoria,
    producto,
    unidades_vendidas,
    facturacion_total,
    RANK() OVER (
        PARTITION BY categoria
        ORDER BY facturacion_total DESC
    ) AS ranking_categoria
FROM ventas_por_producto
ORDER BY categoria, ranking_categoria;


-- ===================================================================================
-- CONSULTA 5: VENTAS Y TICKET PROMEDIO POR MÉTODO DE PAGO
-- Analizo qué medios de pago concentran mayor facturación, volumen
-- de pedidos y ticket promedio (excluyendo cancelados) para analizar incorporación de
-- alianzas bancarias, cuotas sin interés y promociones dirigidas.
-- ===================================================================================
WITH ventas_por_metodo AS (
    SELECT
        p.metodo_pago,
        COUNT(DISTINCT p.id_pedido) AS cantidad_pedidos,
        ROUND(
            SUM(
                dp.cantidad
                * COALESCE(dp.precio_unitario, pr.precio, 0)
                * (1 - COALESCE(dp.descuento, 0) / 100.0)
            ),
            2
        ) AS facturacion_total
    FROM pedidos p
    JOIN detalle_pedidos dp ON p.id_pedido = dp.id_pedido
    JOIN productos pr       ON dp.id_producto = pr.id_producto
    WHERE p.estado <> 'cancelado'
    GROUP BY p.metodo_pago
)
SELECT
    metodo_pago,
    CASE
        WHEN metodo_pago IN ('tarjeta_credito', 'tarjeta_debito') THEN 'Tarjetas'
        WHEN metodo_pago IN ('mercado_pago', 'transferencia')     THEN 'Digital / Transferencia'
        ELSE 'Efectivo'
    END AS tipo_medio,
    cantidad_pedidos,
    facturacion_total,
    ROUND(facturacion_total / cantidad_pedidos, 2) AS ticket_promedio,
    ROUND(100.0 * facturacion_total / SUM(facturacion_total) OVER (), 2) AS participacion_pct
FROM ventas_por_metodo
ORDER BY facturacion_total DESC;