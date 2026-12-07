-- Abre o recupera (idempotente) el registro de gasto de un día. Uno por fecha y sucursal.
DROP FUNCTION IF EXISTS gdo_abrir_dia(
    p_fecha_gasto DATE,
    p_id_sucursal BIGINT,
    p_id_turno BIGINT,
    p_id_usuario_auditoria BIGINT
);
CREATE OR REPLACE FUNCTION gdo_abrir_dia(
    p_fecha_gasto DATE DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL,
    p_id_turno BIGINT DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id BIGINT;
    v_fecha DATE;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_fecha := COALESCE(p_fecha_gasto, CURRENT_DATE);

    IF v_fecha > CURRENT_DATE THEN
        RETURN json_build_object(
            'error', 'No se puede abrir el gasto de un día futuro',
            'registro', NULL
        );
    END IF;

    IF p_id_sucursal IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM gen_sucursal WHERE id = p_id_sucursal AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La sucursal indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    SELECT id INTO v_id
    FROM gdo_gasto_dia
    WHERE fecha_gasto = v_fecha
      AND COALESCE(id_sucursal, 0) = COALESCE(p_id_sucursal, 0)
      AND estado = 1;

    IF FOUND THEN
        -- Si el turno del día se cerró (o nunca tuvo uno) y ya hay otro abierto en la
        -- sucursal, el día pasa a ese turno. Las compras ya registradas conservan el
        -- suyo en gdo_gasto_detalle.id_turno, así que el arqueo cerrado no cambia.
        -- Solo el día en curso: un día pasado con su turno cerrado sigue cerrado.
        IF p_id_turno IS NOT NULL AND v_fecha = CURRENT_DATE THEN
            UPDATE gdo_gasto_dia d
            SET id_turno = p_id_turno,
                id_usuario_modificacion = COALESCE(p_id_usuario_auditoria, d.id_usuario_modificacion)
            WHERE d.id = v_id
              AND d.id_turno IS DISTINCT FROM p_id_turno
              AND NOT EXISTS (
                  SELECT 1 FROM caj_turno t
                  WHERE t.id = d.id_turno AND t.estado = 1 AND t.estado_turno = 1
              )
              AND EXISTS (
                  SELECT 1 FROM caj_turno t
                  WHERE t.id = p_id_turno AND t.estado = 1 AND t.estado_turno = 1
              )
              AND caj_turno_de_sucursal(p_id_turno, d.id_sucursal);
        END IF;

        RETURN gdo_obtener_dia(v_id);
    END IF;

    INSERT INTO gdo_gasto_dia (
        id_sucursal, id_turno, fecha_gasto, anio, mes,
        id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        p_id_sucursal, p_id_turno, v_fecha,
        EXTRACT(YEAR FROM v_fecha)::SMALLINT,
        EXTRACT(MONTH FROM v_fecha)::SMALLINT,
        p_id_usuario_auditoria, p_id_usuario_auditoria
    )
    RETURNING id INTO v_id;

    RETURN gdo_obtener_dia(v_id);
END;
$function$;
