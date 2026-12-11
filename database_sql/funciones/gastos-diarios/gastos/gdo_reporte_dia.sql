-- Reporte del día (hoy por defecto): totales por forma de pago (desde la cabecera de
-- cada compra), desglose por categoría (por ítem) y compras a crédito por proveedor.
DROP FUNCTION IF EXISTS gdo_reporte_dia(
    p_fecha_gasto DATE,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION gdo_reporte_dia(
    p_fecha_gasto DATE DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha DATE;
    v_efectivo NUMERIC(14,2);
    v_yape NUMERIC(14,2);
    v_transferencia NUMERIC(14,2);
    v_credito NUMERIC(14,2);
    v_compras BIGINT;
    v_items BIGINT;
    v_por_categoria JSON;
    v_por_proveedor JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_fecha := COALESCE(p_fecha_gasto, CURRENT_DATE);

    SELECT
        COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 1), 0),
        COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 2), 0),
        COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 3), 0),
        COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 5), 0),
        COUNT(*)
    INTO v_efectivo, v_yape, v_credito, v_transferencia, v_compras
    FROM gdo_gasto_dia g
    WHERE g.fecha_gasto = v_fecha
      AND COALESCE(g.id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
      AND g.estado = 1;

    SELECT COUNT(*) INTO v_items
    FROM gdo_gasto_detalle det
    JOIN gdo_gasto_dia g ON g.id = det.id_gasto_dia
    WHERE g.fecha_gasto = v_fecha
      AND COALESCE(g.id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
      AND g.estado = 1 AND det.estado = 1;

    SELECT COALESCE(json_agg(row_to_json(x) ORDER BY x.monto DESC), '[]'::JSON)
    INTO v_por_categoria
    FROM (
        SELECT
            -- Las compras de inventario van juntas como "Inventario" (id 0).
            COALESCE(cat.id, 0) AS id_categoria,
            COALESCE(cat.nombre, 'Inventario') AS nombre_categoria,
            SUM(det.subtotal) AS monto,
            COUNT(*) AS cantidad
        FROM gdo_gasto_detalle det
        JOIN gdo_gasto_dia g ON g.id = det.id_gasto_dia
        LEFT JOIN gdo_insumo i ON det.id_insumo = i.id
        LEFT JOIN gdo_categoria cat ON i.id_categoria = cat.id
        WHERE g.fecha_gasto = v_fecha
          AND COALESCE(g.id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
          AND g.estado = 1 AND det.estado = 1
        GROUP BY COALESCE(cat.id, 0), COALESCE(cat.nombre, 'Inventario')
    ) x;

    SELECT COALESCE(json_agg(row_to_json(y) ORDER BY y.monto DESC), '[]'::JSON)
    INTO v_por_proveedor
    FROM (
        SELECT
            p.id AS id_persona,
            COALESCE(
                NULLIF(TRIM(COALESCE(p.nombres, '') || ' ' || COALESCE(p.apellido_paterno, '')), ''),
                p.razon_social
            ) AS nombre_proveedor,
            SUM(g.total_general) AS monto,
            COUNT(*) AS cantidad
        FROM gdo_gasto_dia g
        INNER JOIN cli_persona p ON g.id_proveedor = p.id
        WHERE g.fecha_gasto = v_fecha
          AND COALESCE(g.id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
          AND g.estado = 1
          AND g.forma_pago = 3
        GROUP BY p.id, p.nombres, p.apellido_paterno, p.razon_social
    ) y;

    RETURN json_build_object(
        'registro', json_build_object(
            'fecha_gasto', v_fecha,
            'total_efectivo', v_efectivo,
            'total_yape', v_yape,
            'total_transferencia', v_transferencia,
            'total_credito', v_credito,
            'total_general', v_efectivo + v_yape + v_transferencia + v_credito,
            'cantidad_compras', v_compras,
            'cantidad_items', v_items,
            'por_categoria', v_por_categoria,
            'por_proveedor', v_por_proveedor
        )
    );
END;
$function$;
