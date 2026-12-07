-- Historial de reaperturas de un turno: motivo, quién y cuándo, el cierre que
-- tenía (con su conteo por denominaciones) y el cierre nuevo si ya se recerró.
-- La más reciente primero.
DROP FUNCTION IF EXISTS caj_listar_reaperturas_turno(p_id_turno BIGINT, p_id_sucursal BIGINT);
CREATE OR REPLACE FUNCTION caj_listar_reaperturas_turno(
    p_id_turno BIGINT,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
BEGIN
    SET TIME ZONE 'America/Lima';

    IF NOT caj_turno_de_sucursal(p_id_turno, p_id_sucursal) THEN
        RETURN json_build_object('registros', '[]'::JSON);
    END IF;

    RETURN json_build_object('registros', COALESCE((
        SELECT json_agg(x ORDER BY x.fecha_reapertura DESC, x.id DESC)
        FROM (
            SELECT
                r.id,
                r.motivo,
                r.fecha_reapertura,
                NULLIF(TRIM(COALESCE(ua.nombres, '') || ' ' || COALESCE(ua.apellidos, '')), '')
                    AS nombre_usuario_reapertura,
                r.monto_cierre_sistema_anterior,
                r.monto_cierre_declarado_anterior,
                r.monto_diferencia_anterior,
                r.fecha_cierre_anterior,
                r.fecha_recierre,
                NULLIF(TRIM(COALESCE(ur.nombres, '') || ' ' || COALESCE(ur.apellidos, '')), '')
                    AS nombre_usuario_recierre,
                r.monto_cierre_sistema_nuevo,
                r.monto_cierre_declarado_nuevo,
                r.monto_diferencia_nuevo,
                COALESCE((
                    SELECT json_agg(json_build_object(
                        'denominacion', d.denominacion,
                        'cantidad', d.cantidad,
                        'monto_subtotal', d.monto_subtotal
                    ) ORDER BY d.denominacion DESC)
                    FROM caj_arqueo_detalle_reapertura d
                    WHERE d.id_reapertura = r.id AND d.estado = 1
                ), '[]'::JSON) AS arqueo_anterior
            FROM caj_turno_reapertura r
            LEFT JOIN auth_usuario_datos ua ON ua.id = r.id_usuario_reapertura
            LEFT JOIN auth_usuario_datos ur ON ur.id = r.id_usuario_recierre
            WHERE r.id_turno = p_id_turno AND r.estado = 1
        ) x
    ), '[]'::JSON));
END;
$function$;
