-- Una compra con sus ítems. Ítems activos; si la compra está anulada, todos.
-- p_id_empresa / p_id_sucursal limitan la lectura a la empresa y sucursal de la sesión.
DROP FUNCTION IF EXISTS gdo_obtener_compra(BIGINT, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION gdo_obtener_compra(
    p_id BIGINT,
    p_id_empresa BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_compra JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT json_build_object(
        'id', g.id,
        'id_sucursal', g.id_sucursal,
        'fecha_compra', g.fecha_gasto,
        'tipo_comprobante', g.tipo_comprobante,
        'tipo_comprobante_nombre', CASE g.tipo_comprobante
            WHEN 1 THEN 'Boleta' WHEN 2 THEN 'Factura' ELSE 'Sin comprobante' END,
        'serie', g.serie,
        'numero', g.numero,
        'comprobante', CASE WHEN g.serie IS NOT NULL AND g.numero IS NOT NULL
            THEN g.serie || '-' || g.numero ELSE 'Sin comprobante' END,
        'id_proveedor', g.id_proveedor,
        'nombre_proveedor', COALESCE(
            NULLIF(TRIM(p.razon_social), ''),
            NULLIF(TRIM(CONCAT_WS(' ', p.nombres, p.apellido_paterno, p.apellido_materno)), '')
        ),
        'forma_pago', g.forma_pago,
        'forma_pago_nombre', CASE g.forma_pago WHEN 1 THEN 'Efectivo' WHEN 2 THEN 'Yape' WHEN 5 THEN 'Transferencia' ELSE 'Crédito' END,
        'id_turno', g.id_turno,
        'nombre_caja', c.nombre,
        'estado_turno', t.estado_turno,
        'id_cxp_movimiento', g.id_cxp_movimiento,
        'total', g.total_general,
        'cantidad_items', COALESCE(it.cantidad, 0),
        'observacion', g.observacion,
        'estado', g.estado,
        'fecha_creacion', g.fecha_creacion,
        'nombre_usuario_creacion', TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, '')),
        'items', COALESCE(it.items, '[]'::JSON)
    )
    INTO v_compra
    FROM gdo_gasto_dia g
    LEFT JOIN cli_persona p ON p.id = g.id_proveedor
    LEFT JOIN caj_turno t ON t.id = g.id_turno
    LEFT JOIN caj_caja c ON c.id = t.id_caja
    LEFT JOIN auth_usuario_datos u ON u.id = g.id_usuario_creacion
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS cantidad,
               json_agg(json_build_object(
                   'id', d.id,
                   'tipo_item', CASE WHEN d.id_producto IS NOT NULL THEN 'inventario' ELSE 'insumo' END,
                   'id_insumo', d.id_insumo,
                   'id_producto', d.id_producto,
                   'nombre_item', COALESCE(i.nombre, pr.nombre),
                   'id_categoria', COALESCE(i.id_categoria, pr.id_categoria),
                   'nombre_categoria', COALESCE(gc.nombre, pc.nombre),
                   'id_almacen', d.id_almacen,
                   'nombre_almacen', a.nombre,
                   'id_unidad_medida', d.id_unidad_medida,
                   'simbolo_unidad', um.simbolo,
                   'cantidad', d.cantidad,
                   'importe', d.subtotal,
                   'costo_unitario', d.precio_unitario,
                   'observacion', d.observacion,
                   'estado', d.estado
               ) ORDER BY d.id) AS items
        FROM gdo_gasto_detalle d
        LEFT JOIN gdo_insumo i ON i.id = d.id_insumo
        LEFT JOIN gdo_categoria gc ON gc.id = i.id_categoria
        LEFT JOIN pro_producto pr ON pr.id = d.id_producto
        LEFT JOIN pro_categoria pc ON pc.id = pr.id_categoria
        LEFT JOIN gen_almacen a ON a.id = d.id_almacen
        LEFT JOIN pro_unidad_medida um ON um.id = d.id_unidad_medida
        WHERE d.id_gasto_dia = g.id
          AND (d.estado = 1 OR g.estado = 0)
    ) it ON TRUE
    WHERE g.id = p_id
      AND (p_id_sucursal IS NULL OR g.id_sucursal = p_id_sucursal)
      AND (p_id_empresa IS NULL OR EXISTS (
          SELECT 1 FROM gen_sucursal se WHERE se.id = g.id_sucursal AND se.id_empresa = p_id_empresa
      ));

    RETURN json_build_object('registro', v_compra);
END;
$function$;
