-- Compras vigentes de una fecha en la sucursal, con sus ítems (más recientes primero),
-- y los totales del día por forma de pago. Reemplaza a gdo_abrir_dia / gdo_obtener_dia.
DROP FUNCTION IF EXISTS gdo_listar_compras(DATE, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION gdo_listar_compras(
    p_fecha DATE,
    p_id_sucursal BIGINT,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_fecha DATE;
    v_compras JSON;
    v_totales JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_fecha := COALESCE(p_fecha, CURRENT_DATE);

    SELECT
        COALESCE(json_agg(
            (gdo_obtener_compra(g.id, p_id_empresa, p_id_sucursal)::JSONB) -> 'registro'
            ORDER BY g.fecha_creacion DESC, g.id DESC
        ), '[]'::JSON),
        json_build_object(
            'total_efectivo', COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 1), 0),
            'total_yape', COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 2), 0),
            'total_transferencia', COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 5), 0),
            'total_credito', COALESCE(SUM(g.total_general) FILTER (WHERE g.forma_pago = 3), 0),
            'total_general', COALESCE(SUM(g.total_general), 0),
            'cantidad_compras', COUNT(*)
        )
    INTO v_compras, v_totales
    FROM gdo_gasto_dia g
    WHERE g.fecha_gasto = v_fecha
      AND g.estado = 1
      AND (p_id_sucursal IS NULL OR g.id_sucursal = p_id_sucursal)
      AND (p_id_empresa IS NULL OR EXISTS (
          SELECT 1 FROM gen_sucursal se WHERE se.id = g.id_sucursal AND se.id_empresa = p_id_empresa
      ));

    RETURN json_build_object(
        'registro', json_build_object('fecha', v_fecha, 'compras', v_compras, 'totales', v_totales)
    );
END;
$function$;
