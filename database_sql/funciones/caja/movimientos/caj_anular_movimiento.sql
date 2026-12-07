-- Anulo un movimiento de caja (baja lógica, estado = 0).
DROP FUNCTION IF EXISTS caj_anular_movimiento(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS caj_anular_movimiento(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION caj_anular_movimiento(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id_turno BIGINT;
    v_estado_turno SMALLINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT m.id_turno, t.estado_turno
    INTO v_id_turno, v_estado_turno
    FROM caj_movimiento m
    INNER JOIN caj_turno t ON m.id_turno = t.id
    WHERE m.id = p_id AND m.estado = 1
      AND caj_turno_de_sucursal(t.id, p_id_sucursal);

    IF NOT FOUND THEN
        RETURN json_build_object('eliminado', FALSE, 'id', p_id);
    END IF;

    IF v_estado_turno IN (2, 3) THEN -- 3 = en corrección: solo admite compras diarias y arqueo
        RETURN json_build_object(
            'eliminado', FALSE,
            'id', p_id,
            'error', 'No se puede anular un movimiento de un turno ya cerrado'
        );
    END IF;

    UPDATE caj_movimiento
    SET estado = 0,
        id_usuario_modificacion = p_id_usuario_auditoria
    WHERE id = p_id AND estado = 1;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id);
END;
$function$;
