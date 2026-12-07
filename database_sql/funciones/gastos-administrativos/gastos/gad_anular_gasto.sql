-- Anulo un gasto administrativo (baja lógica). No si fue en efectivo y su turno ya se cerró.
DROP FUNCTION IF EXISTS gad_anular_gasto(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS gad_anular_gasto(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);
CREATE OR REPLACE FUNCTION gad_anular_gasto(
    p_id BIGINT,
    p_motivo VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_medio SMALLINT;
    v_id_turno BIGINT;
    v_estado_turno SMALLINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT g.medio_pago, g.id_turno
    INTO v_medio, v_id_turno
    FROM gad_gasto g
    WHERE g.id = p_id AND g.estado = 1
      AND (p_id_empresa IS NULL OR g.id_categoria IN (
          SELECT id FROM gad_categoria WHERE id_empresa = p_id_empresa
      ));

    IF NOT FOUND THEN
        RETURN json_build_object('eliminado', FALSE, 'id', p_id);
    END IF;

    IF v_medio = 1 AND v_id_turno IS NOT NULL THEN
        SELECT estado_turno INTO v_estado_turno
        FROM caj_turno WHERE id = v_id_turno;

        IF v_estado_turno IN (2, 3) THEN -- 3 = en corrección: solo admite compras diarias y arqueo
            RETURN json_build_object(
                'eliminado', FALSE,
                'id', p_id,
                'error', 'No se puede anular: el gasto fue en efectivo y su turno de caja ya está cerrado y arqueado.'
            );
        END IF;
    END IF;

    UPDATE gad_gasto
    SET estado = 0,
        observacion = TRIM(BOTH ' ' FROM
            COALESCE(observacion || ' | ', '') ||
            'ANULADO: ' || COALESCE(NULLIF(TRIM(p_motivo), ''), 'sin motivo indicado')
        ),
        id_usuario_modificacion = p_id_usuario_auditoria
    WHERE id = p_id AND estado = 1;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id);
END;
$function$;
