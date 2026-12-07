-- Anula una compra completa (baja lógica). Todo o nada:
--   - efectivo con su turno Cerrado → bloqueado (Abierto o En corrección sí se puede);
--   - crédito → revierte el cargo en CxP (debe ser el último movimiento del proveedor);
--   - productos → saca el stock que ingresó, si sigue disponible.
-- Los ítems migrados tienen una entrada por línea (documento gdo_gasto_detalle); los
-- nuevos comparten una por compra (documento gdo_gasto_dia). Cada salida de anulación
-- usa el mismo documento que su entrada. El total se conserva para el historial.
DROP FUNCTION IF EXISTS gdo_anular_compra(BIGINT, VARCHAR, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION gdo_anular_compra(
    p_id BIGINT,
    p_motivo VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_compra RECORD;
    v_estado_turno SMALLINT;
    v_falta RECORD;
    v_motivo TEXT;
    v_sufijo TEXT;
    v_reverso JSONB;
    v_error TEXT;
    v_entrada RECORD;
    v_id_tipo_salida BIGINT;
    v_id_motivo_anulacion BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT g.id, g.forma_pago, g.id_turno, g.id_cxp_movimiento, g.observacion,
           CASE WHEN g.serie IS NOT NULL AND g.numero IS NOT NULL
                THEN g.serie || '-' || g.numero ELSE 'sin comprobante' END AS comprobante
    INTO v_compra
    FROM gdo_gasto_dia g
    WHERE g.id = p_id AND g.estado = 1
      AND (p_id_sucursal IS NULL OR g.id_sucursal = p_id_sucursal)
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La compra no existe o ya fue anulada', 'registro', NULL);
    END IF;

    IF v_compra.forma_pago = 1 AND v_compra.id_turno IS NOT NULL THEN
        SELECT estado_turno INTO v_estado_turno FROM caj_turno WHERE id = v_compra.id_turno;

        IF v_estado_turno = 2 THEN
            RETURN json_build_object(
                'error', 'No se puede anular: la compra fue en efectivo y su turno de caja ya está cerrado. '
                         || 'Reabre el turno en corrección para anularla.',
                'registro', NULL
            );
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1 FROM gdo_gasto_detalle
        WHERE id_gasto_dia = p_id AND estado = 1 AND id_alm_movimiento IS NOT NULL
    ) THEN
        IF p_id_usuario_auditoria IS NULL THEN
            RETURN json_build_object('error', 'No se identificó al usuario que anula la compra', 'registro', NULL);
        END IF;

        -- El stock que ingresó la compra debe seguir disponible (por producto y almacén).
        SELECT pr.nombre, x.requerido, COALESCE(st.stock_actual - st.stock_reservado, 0) AS disponible
        INTO v_falta
        FROM (
            SELECT id_producto, id_almacen, SUM(cantidad) AS requerido
            FROM gdo_gasto_detalle
            WHERE id_gasto_dia = p_id AND estado = 1 AND id_alm_movimiento IS NOT NULL
            GROUP BY id_producto, id_almacen
        ) x
        JOIN pro_producto pr ON pr.id = x.id_producto
        LEFT JOIN alm_producto_stock st ON st.id_producto = x.id_producto AND st.id_almacen = x.id_almacen
        WHERE COALESCE(st.stock_actual - st.stock_reservado, 0) < x.requerido
        ORDER BY pr.nombre
        LIMIT 1;

        IF FOUND THEN
            RETURN json_build_object(
                'error', 'No se puede anular: el stock que ingresó esta compra ya se usó (' || v_falta.nombre
                         || ': disponible ' || TRIM(TO_CHAR(v_falta.disponible, 'FM999999990.####'))
                         || '). Corrige el inventario con un ajuste.',
                'registro', NULL
            );
        END IF;
    END IF;

    v_motivo := COALESCE(NULLIF(TRIM(p_motivo), ''), 'sin motivo indicado');

    SELECT o.id INTO v_id_tipo_salida
    FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
    WHERE l.codigo = 'ALM_TIPO_MOVIMIENTO' AND o.codigo = 'SALIDA';

    SELECT o.id INTO v_id_motivo_anulacion
    FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
    WHERE l.codigo = 'ALM_MOTIVO_MOVIMIENTO' AND o.codigo = 'ANULACION_COMPRA';

    -- Reversos y baja en un bloque: si cualquiera falla, la compra queda como estaba.
    BEGIN
        IF v_compra.id_cxp_movimiento IS NOT NULL THEN
            v_reverso := cxp_anular_movimiento(
                v_compra.id_cxp_movimiento,
                'Anulación de compra ' || v_compra.comprobante,
                p_id_usuario_auditoria
            )::JSONB;

            IF (v_reverso->>'eliminado')::BOOLEAN IS DISTINCT FROM TRUE THEN
                v_error := COALESCE(v_reverso->>'error', 'No se pudo revertir la deuda generada en cuentas por pagar.');
                RAISE EXCEPTION '%', v_error;
            END IF;
        END IF;

        FOR v_entrada IN
            SELECT m.id, m.documento_tipo, m.documento_id
            FROM alm_movimiento m
            WHERE m.id IN (
                SELECT DISTINCT id_alm_movimiento FROM gdo_gasto_detalle
                WHERE id_gasto_dia = p_id AND estado = 1 AND id_alm_movimiento IS NOT NULL
            )
            ORDER BY m.id
        LOOP
            PERFORM alm_registrar(jsonb_build_object(
                'codigo', CASE WHEN v_entrada.documento_tipo = 'gdo_gasto_dia'
                               THEN 'GDO-ANU-C-' || v_entrada.documento_id
                               ELSE 'GDO-ANU-' || v_entrada.documento_id END,
                'id_tipo_movimiento', v_id_tipo_salida,
                'id_motivo_movimiento', v_id_motivo_anulacion,
                'documento_tipo', v_entrada.documento_tipo,
                'documento_id', v_entrada.documento_id,
                'id_movimiento_referencia', v_entrada.id,
                'observacion', 'Anulación de compra ' || v_compra.comprobante || ': ' || v_motivo,
                'confirmar', TRUE,
                'detalles', (
                    SELECT jsonb_agg(jsonb_build_object(
                        'id_producto', d.id_producto,
                        'id_almacen', d.id_almacen,
                        'id_unidad_medida', d.id_unidad_medida,
                        'cantidad', d.cantidad,
                        'signo', -1
                    ) ORDER BY d.id)
                    FROM gdo_gasto_detalle d
                    WHERE d.id_gasto_dia = p_id AND d.estado = 1 AND d.id_alm_movimiento = v_entrada.id
                )
            ), p_id_usuario_auditoria);
        END LOOP;

        UPDATE gdo_gasto_detalle
        SET estado = 0,
            id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, id_usuario_modificacion)
        WHERE id_gasto_dia = p_id AND estado = 1;

        -- El motivo siempre queda al final; si no entra, se acorta la observación anterior.
        v_sufijo := 'ANULADA: ' || LEFT(v_motivo, 200);
        UPDATE gdo_gasto_dia
        SET estado = 0,
            observacion = COALESCE(
                LEFT(v_compra.observacion || ' | ', 255 - length(v_sufijo)), ''
            ) || v_sufijo,
            id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, id_usuario_modificacion)
        WHERE id = p_id;
    EXCEPTION WHEN OTHERS THEN
        RETURN json_build_object(
            'error', COALESCE(v_error, 'No se pudo anular la compra: ' || SQLERRM),
            'registro', NULL
        );
    END;

    RETURN json_build_object('error', NULL, 'registro', (gdo_obtener_compra(p_id)::JSONB) -> 'registro');
END;
$function$;
