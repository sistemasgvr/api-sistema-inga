-- Turnos de caja que pueden recibir una compra con fecha p_fecha en la sucursal.
--   - Abiertos (estado_turno 1) que se abrieron ese día o antes.
--   - En corrección (estado_turno 3) cuya ventana original cubre la fecha.
-- Marca exactamente uno como preseleccionado (si hay alguno):
--   fecha de hoy  → el abierto del usuario; si no, el abierto más reciente.
--   fecha pasada  → el en corrección más reciente; si no, el abierto más reciente.
DROP FUNCTION IF EXISTS gdo_turnos_candidatos(DATE, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION gdo_turnos_candidatos(
    p_fecha DATE,
    p_id_sucursal BIGINT,
    p_id_usuario BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registros JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    WITH candidatos AS (
        SELECT t.id AS id_turno, t.id_caja, c.nombre AS nombre_caja,
               TRIM(COALESCE(u.nombres, '') || ' ' || COALESCE(u.apellidos, '')) AS nombre_cajero,
               t.estado_turno, t.fecha_apertura, t.id_cajero
        FROM caj_turno t
        JOIN caj_caja c ON c.id = t.id_caja
        LEFT JOIN auth_usuario_datos u ON u.id = t.id_cajero
        WHERE t.estado = 1 AND c.estado = 1
          AND (p_id_sucursal IS NULL OR c.id_sucursal = p_id_sucursal)
          AND p_fecha IS NOT NULL
          AND (
              (t.estado_turno = 1 AND t.fecha_apertura::DATE <= p_fecha)
              OR (t.estado_turno = 3 AND t.fecha_apertura::DATE <= p_fecha
                  AND p_fecha <= t.fecha_cierre::DATE)
          )
    ),
    elegido AS (
        SELECT id_turno
        FROM candidatos
        ORDER BY
            CASE
                WHEN p_fecha = CURRENT_DATE THEN
                    CASE WHEN estado_turno = 1 AND id_cajero = p_id_usuario THEN 0
                         WHEN estado_turno = 1 THEN 1 ELSE 2 END
                ELSE
                    CASE WHEN estado_turno = 3 THEN 0
                         WHEN estado_turno = 1 THEN 1 ELSE 2 END
            END,
            fecha_apertura DESC, id_turno DESC
        LIMIT 1
    )
    SELECT COALESCE(json_agg(json_build_object(
               'id_turno', c.id_turno,
               'id_caja', c.id_caja,
               'nombre_caja', c.nombre_caja,
               'nombre_cajero', c.nombre_cajero,
               'estado_turno', c.estado_turno,
               'fecha_apertura', c.fecha_apertura,
               'preseleccionado', c.id_turno = e.id_turno
           ) ORDER BY (c.id_turno = e.id_turno) DESC, c.fecha_apertura DESC, c.id_turno DESC), '[]'::JSON)
    INTO v_registros
    FROM candidatos c
    LEFT JOIN elegido e ON TRUE;

    RETURN json_build_object('registros', v_registros);
END;
$function$;
