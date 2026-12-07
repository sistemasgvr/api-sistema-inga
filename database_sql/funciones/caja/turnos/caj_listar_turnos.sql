-- Listo el historial de turnos, con filtros por caja, cajero, estado y fechas.
DROP FUNCTION IF EXISTS caj_listar_turnos(
    p_limite INTEGER,
    p_offset INTEGER,
    p_id_caja BIGINT,
    p_id_cajero BIGINT,
    p_estado_turno INT,
    p_fecha_desde DATE,
    p_fecha_hasta DATE
);
DROP FUNCTION IF EXISTS caj_listar_turnos(
    p_limite INTEGER,
    p_offset INTEGER,
    p_id_caja BIGINT,
    p_id_cajero BIGINT,
    p_estado_turno INT,
    p_fecha_desde DATE,
    p_fecha_hasta DATE,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION caj_listar_turnos(
    p_limite INTEGER DEFAULT 10,
    p_offset INTEGER DEFAULT 0,
    p_id_caja BIGINT DEFAULT NULL,
    p_id_cajero BIGINT DEFAULT NULL,
    p_estado_turno INT DEFAULT NULL,
    p_fecha_desde DATE DEFAULT NULL,
    p_fecha_hasta DATE DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registros JSON;
    v_total BIGINT;
    v_cant_abiertos BIGINT;
    v_cant_cerrados BIGINT;
    v_descuadres BIGINT;
    v_en_correccion BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT
        COUNT(*) FILTER (WHERE t.estado_turno = 1),
        COUNT(*) FILTER (WHERE t.estado_turno = 2),
        -- Turnos cerrados que no cuadraron. Es el número que el administrador
        -- mira primero cuando entra a revisar caja.
        COUNT(*) FILTER (WHERE t.estado_turno = 2 AND COALESCE(t.monto_diferencia, 0) <> 0),
        -- Reabiertos para corregir una compra olvidada: hay que volver a cerrarlos.
        COUNT(*) FILTER (WHERE t.estado_turno = 3)
    INTO v_cant_abiertos, v_cant_cerrados, v_descuadres, v_en_correccion
    FROM caj_turno t
    WHERE t.estado = 1
      AND caj_turno_de_sucursal(t.id, p_id_sucursal)
      AND (p_id_caja IS NULL OR t.id_caja = p_id_caja);

    SELECT COUNT(*) INTO v_total
    FROM caj_turno t
    WHERE t.estado = 1
      AND caj_turno_de_sucursal(t.id, p_id_sucursal)
      AND (p_id_caja IS NULL OR t.id_caja = p_id_caja)
      AND (p_id_cajero IS NULL OR t.id_cajero = p_id_cajero)
      AND (p_estado_turno IS NULL OR t.estado_turno = p_estado_turno)
      AND (p_fecha_desde IS NULL OR t.fecha_apertura >= p_fecha_desde)
      -- Sumo un día al "hasta" para que incluya todo ese día: si filtro
      -- hasta el 15, un turno abierto el 15 a las 20:00 tiene que entrar.
      AND (p_fecha_hasta IS NULL OR t.fecha_apertura < (p_fecha_hasta + 1));

    SELECT COALESCE(json_agg(row_to_json(t)), '[]'::JSON) INTO v_registros
    FROM (
        SELECT
            tu.id,
            tu.id_caja,
            c.nombre AS nombre_caja,
            tu.id_cajero,
            TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, '')) AS nombre_cajero,
            tu.monto_apertura,
            tu.fecha_apertura,
            tu.monto_cierre_sistema,
            tu.monto_cierre_declarado,
            tu.monto_diferencia,
            tu.fecha_cierre,
            tu.estado_turno,
            lo.nombre AS estado_turno_nombre,
            tu.observacion,
            tu.estado,
            (SELECT COUNT(*)::INT FROM caj_turno_reapertura r
              WHERE r.id_turno = tu.id AND r.estado = 1) AS cantidad_reaperturas
        FROM caj_turno tu
        INNER JOIN caj_caja c ON tu.id_caja = c.id
        INNER JOIN auth_usuario_datos u ON tu.id_cajero = u.id
        LEFT JOIN gen_lista_opcion lo ON lo.valor_entero = tu.estado_turno
            AND lo.id_lista = (SELECT id FROM gen_lista WHERE codigo = 'TURNO_ESTADO')
        WHERE tu.estado = 1
          AND (p_id_sucursal IS NULL OR c.id_sucursal = p_id_sucursal)
          AND (p_id_caja IS NULL OR tu.id_caja = p_id_caja)
          AND (p_id_cajero IS NULL OR tu.id_cajero = p_id_cajero)
          AND (p_estado_turno IS NULL OR tu.estado_turno = p_estado_turno)
          AND (p_fecha_desde IS NULL OR tu.fecha_apertura >= p_fecha_desde)
          AND (p_fecha_hasta IS NULL OR tu.fecha_apertura < (p_fecha_hasta + 1))
        -- Los abiertos primero, luego los que están en corrección (ambos piden
        -- atención) y al final los cerrados; dentro de cada grupo, el más reciente.
        ORDER BY CASE tu.estado_turno WHEN 1 THEN 0 WHEN 3 THEN 1 ELSE 2 END, tu.fecha_apertura DESC
        LIMIT p_limite
        OFFSET p_offset
    ) t;

    RETURN json_build_object(
        'registros', v_registros,
        'total', v_total,
        'resumen', json_build_object(
            'abiertos', v_cant_abiertos,
            'cerrados', v_cant_cerrados,
            'con_descuadre', v_descuadres,
            'en_correccion', v_en_correccion
        )
    );
END;
$function$;
