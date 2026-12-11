-- Anula un abono o retiro manual. Los movimientos de otros módulos se corrigen en su módulo.
DROP FUNCTION IF EXISTS ban_anular_movimiento_manual(BIGINT, BIGINT, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION ban_anular_movimiento_manual(
    p_id_cuenta BIGINT,
    p_id_movimiento BIGINT,
    p_id_usuario BIGINT,
    p_id_empresa BIGINT
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_mov gen_cuenta_bancaria_movimiento%ROWTYPE;
BEGIN
    SELECT m.* INTO v_mov
    FROM gen_cuenta_bancaria_movimiento m
    JOIN gen_cuenta_bancaria c ON c.id = m.id_cuenta_bancaria
    WHERE m.id = p_id_movimiento
      AND m.id_cuenta_bancaria = p_id_cuenta
      AND c.id_empresa = p_id_empresa
      AND c.estado = 1
    FOR UPDATE OF m;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'El movimiento no existe', 'eliminado', FALSE);
    END IF;

    IF v_mov.origen <> 'MANUAL' THEN
        RETURN json_build_object('error', 'Este movimiento viene de otra operación y se corrige en su módulo', 'eliminado', FALSE);
    END IF;

    IF v_mov.estado = 0 THEN
        RETURN json_build_object('error', 'El movimiento ya estaba anulado', 'eliminado', FALSE);
    END IF;

    UPDATE gen_cuenta_bancaria_movimiento
    SET estado = 0, id_usuario_modificacion = p_id_usuario
    WHERE id = p_id_movimiento;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id_movimiento);
END;
$function$;
