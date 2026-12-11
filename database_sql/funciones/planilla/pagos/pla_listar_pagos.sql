-- Listo los pagos de planilla con filtros por trabajador, período y medio de pago.
DROP FUNCTION IF EXISTS pla_listar_pagos(
    p_limite INTEGER,
    p_offset INTEGER,
    p_id_trabajador BIGINT,
    p_anio INTEGER,
    p_mes INTEGER,
    p_quincena INTEGER,
    p_medio_pago INTEGER,
    p_fecha_desde DATE,
    p_fecha_hasta DATE
);
DROP FUNCTION IF EXISTS pla_listar_pagos(
    p_limite INTEGER,
    p_offset INTEGER,
    p_id_trabajador BIGINT,
    p_anio INTEGER,
    p_mes INTEGER,
    p_quincena INTEGER,
    p_medio_pago INTEGER,
    p_fecha_desde DATE,
    p_fecha_hasta DATE,
    p_id_empresa BIGINT
);
CREATE OR REPLACE FUNCTION pla_listar_pagos(
    p_limite INTEGER DEFAULT 10,
    p_offset INTEGER DEFAULT 0,
    p_id_trabajador BIGINT DEFAULT NULL,
    p_anio INTEGER DEFAULT NULL,
    p_mes INTEGER DEFAULT NULL,
    p_quincena INTEGER DEFAULT NULL,
    p_medio_pago INTEGER DEFAULT NULL,
    p_fecha_desde DATE DEFAULT NULL,
    p_fecha_hasta DATE DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registros JSON;
    v_total BIGINT;
    v_monto_total NUMERIC(12,2);
    v_efectivo NUMERIC(12,2);
    v_yape NUMERIC(12,2);
    v_transferencia NUMERIC(12,2);
    v_trabajadores BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT
        COUNT(*),
        COALESCE(SUM(p.monto), 0),
        COALESCE(SUM(p.monto) FILTER (WHERE p.medio_pago = 1), 0),
        COALESCE(SUM(p.monto) FILTER (WHERE p.medio_pago = 2), 0),
        COALESCE(SUM(p.monto) FILTER (WHERE p.medio_pago = 5), 0),
        COUNT(DISTINCT p.id_trabajador)
    INTO v_total, v_monto_total, v_efectivo, v_yape, v_transferencia, v_trabajadores
    FROM pla_pago p
    WHERE p.estado = 1
      AND (p_id_empresa IS NULL OR p.id_trabajador IN (
          SELECT id FROM pla_trabajador WHERE id_empresa = p_id_empresa
      ))
      AND (p_id_trabajador IS NULL OR p.id_trabajador = p_id_trabajador)
      AND (p_anio IS NULL OR p.anio = p_anio)
      AND (p_mes IS NULL OR p.mes = p_mes)
      AND (p_quincena IS NULL OR p.quincena = p_quincena)
      AND (p_medio_pago IS NULL OR p.medio_pago = p_medio_pago)
      AND (p_fecha_desde IS NULL OR p.fecha_pago >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR p.fecha_pago <= p_fecha_hasta);

    SELECT COALESCE(json_agg(row_to_json(x)), '[]'::JSON) INTO v_registros
    FROM (
        SELECT
            p.id,
            p.id_trabajador,
            TRIM(t.nombres || ' ' || t.apellidos) AS nombre_trabajador,
            t.puesto,
            p.fecha_pago,
            p.anio,
            p.mes,
            p.quincena,
            p.monto,
            p.medio_pago,
            lo.nombre AS medio_pago_nombre,
            p.id_turno,
            p.observacion,
            p.estado,
            p.fecha_creacion
        FROM pla_pago p
        INNER JOIN pla_trabajador t ON p.id_trabajador = t.id
        LEFT JOIN gen_lista_opcion lo ON lo.valor_entero = p.medio_pago
            AND lo.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'MEDIO_PAGO')
        WHERE p.estado = 1
          AND (p_id_empresa IS NULL OR t.id_empresa = p_id_empresa)
          AND (p_id_trabajador IS NULL OR p.id_trabajador = p_id_trabajador)
          AND (p_anio IS NULL OR p.anio = p_anio)
          AND (p_mes IS NULL OR p.mes = p_mes)
          AND (p_quincena IS NULL OR p.quincena = p_quincena)
          AND (p_medio_pago IS NULL OR p.medio_pago = p_medio_pago)
          AND (p_fecha_desde IS NULL OR p.fecha_pago >= p_fecha_desde)
          AND (p_fecha_hasta IS NULL OR p.fecha_pago <= p_fecha_hasta)
        ORDER BY p.fecha_pago DESC, t.apellidos ASC
        LIMIT p_limite
        OFFSET p_offset
    ) x;

    RETURN json_build_object(
        'registros', v_registros,
        'total', v_total,
        'resumen', json_build_object(
            'monto_total', v_monto_total,
            'efectivo', v_efectivo,
            'yape', v_yape,
            'transferencia', v_transferencia,
            'trabajadores_pagados', v_trabajadores,
            'cantidad_pagos', v_total
        )
    );
END;
$function$;
