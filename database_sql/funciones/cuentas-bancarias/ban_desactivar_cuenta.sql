-- Baja de una cuenta. Conserva sus movimientos; exige que ya no reciba ningún medio de pago.
DROP FUNCTION IF EXISTS ban_desactivar_cuenta(BIGINT, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION ban_desactivar_cuenta(
    p_id BIGINT,
    p_id_usuario BIGINT,
    p_id_empresa BIGINT
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_cuenta gen_cuenta_bancaria%ROWTYPE;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT * INTO v_cuenta
    FROM gen_cuenta_bancaria
    WHERE id = p_id AND id_empresa = p_id_empresa AND estado = 1
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La cuenta bancaria no existe o ya está inactiva', 'eliminado', FALSE);
    END IF;

    IF v_cuenta.recibe_yape OR v_cuenta.recibe_tarjeta OR v_cuenta.recibe_transferencia THEN
        RETURN json_build_object('error', 'Quita los medios de pago vinculados antes de desactivar la cuenta', 'eliminado', FALSE);
    END IF;

    UPDATE gen_cuenta_bancaria SET estado = 0, id_usuario_modificacion = p_id_usuario WHERE id = p_id;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id);
END;
$function$;
