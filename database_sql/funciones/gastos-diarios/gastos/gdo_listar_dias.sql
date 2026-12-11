-- Historial de compras agrupado por fecha: una fila por día con los totales por forma
-- de pago y la cantidad de compras. Cada compra es una fila de gdo_gasto_dia.
DROP FUNCTION IF EXISTS gdo_listar_dias(
    p_limite INTEGER,
    p_offset INTEGER,
    p_anio INTEGER,
    p_mes INTEGER,
    p_fecha_desde DATE,
    p_fecha_hasta DATE,
    p_id_empresa BIGINT
);
DROP FUNCTION IF EXISTS gdo_listar_dias(
    p_limite INTEGER,
    p_offset INTEGER,
    p_anio INTEGER,
    p_mes INTEGER,
    p_fecha_desde DATE,
    p_fecha_hasta DATE,
    p_id_empresa BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION gdo_listar_dias(
    p_limite INTEGER DEFAULT 10,
    p_offset INTEGER DEFAULT 0,
    p_anio INTEGER DEFAULT NULL,
    p_mes INTEGER DEFAULT NULL,
    p_fecha_desde DATE DEFAULT NULL,
    p_fecha_hasta DATE DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registros JSON;
    v_total BIGINT;
    v_efectivo NUMERIC(14,2);
    v_yape NUMERIC(14,2);
    v_transferencia NUMERIC(14,2);
    v_credito NUMERIC(14,2);
    v_general NUMERIC(14,2);
BEGIN
    SET TIME ZONE 'America/Lima';

    WITH dias AS (
    SELECT
        d.fecha_gasto,
        COALESCE(SUM(d.total_general) FILTER (WHERE d.forma_pago = 1), 0)::NUMERIC(14,2) AS total_efectivo,
        COALESCE(SUM(d.total_general) FILTER (WHERE d.forma_pago = 2), 0)::NUMERIC(14,2) AS total_yape,
        COALESCE(SUM(d.total_general) FILTER (WHERE d.forma_pago = 5), 0)::NUMERIC(14,2) AS total_transferencia,
        COALESCE(SUM(d.total_general) FILTER (WHERE d.forma_pago = 3), 0)::NUMERIC(14,2) AS total_credito,
        COALESCE(SUM(d.total_general), 0)::NUMERIC(14,2) AS total_general,
        COUNT(*)::INT AS cantidad_compras
    FROM gdo_gasto_dia d
    WHERE d.estado = 1
      AND (p_id_sucursal IS NULL OR d.id_sucursal = p_id_sucursal)
      AND (p_id_empresa IS NULL OR EXISTS (SELECT 1 FROM gen_sucursal se WHERE se.id = d.id_sucursal AND se.id_empresa = p_id_empresa))
      AND (p_anio IS NULL OR d.anio = p_anio)
      AND (p_mes IS NULL OR d.mes = p_mes)
      AND (p_fecha_desde IS NULL OR d.fecha_gasto >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR d.fecha_gasto <= p_fecha_hasta)
    GROUP BY d.fecha_gasto
    )
    SELECT COUNT(*),
           COALESCE(SUM(total_efectivo), 0), COALESCE(SUM(total_yape), 0),
           COALESCE(SUM(total_transferencia), 0), COALESCE(SUM(total_credito), 0), COALESCE(SUM(total_general), 0),
           (
               SELECT COALESCE(json_agg(row_to_json(x) ORDER BY x.fecha_gasto DESC), '[]'::JSON)
               FROM (
                   SELECT
                       fecha_gasto,
                       EXTRACT(YEAR FROM fecha_gasto)::INT AS anio,
                       EXTRACT(MONTH FROM fecha_gasto)::INT AS mes,
                       total_efectivo,
                       total_yape,
                       total_transferencia,
                       total_credito,
                       total_general,
                       cantidad_compras
                   FROM dias
                   ORDER BY fecha_gasto DESC
                   LIMIT p_limite
                   OFFSET p_offset
               ) x
           )
    INTO v_total, v_efectivo, v_yape, v_transferencia, v_credito, v_general, v_registros
    FROM dias;

    RETURN json_build_object(
        'registros', v_registros,
        'total', v_total,
        'resumen', json_build_object(
            'total_efectivo', v_efectivo,
            'total_yape', v_yape,
            'total_transferencia', v_transferencia,
            'total_credito', v_credito,
            'total_general', v_general,
            'dias', v_total
        )
    );
END;
$function$;
