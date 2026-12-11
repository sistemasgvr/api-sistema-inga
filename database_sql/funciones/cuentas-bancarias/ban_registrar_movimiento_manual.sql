-- Abono (1) o retiro (2) manual en una cuenta.
--   p_datos = { tipo_movimiento, monto, fecha_movimiento, motivo, num_operacion? }
-- Un retiro puede dejar el saldo en negativo: la pantalla avisa antes de guardar.
DROP FUNCTION IF EXISTS ban_registrar_movimiento_manual(BIGINT, JSONB, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION ban_registrar_movimiento_manual(
    p_id_cuenta BIGINT,
    p_datos JSONB,
    p_id_usuario BIGINT,
    p_id_empresa BIGINT
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_inicio DATE;
    v_tipo SMALLINT := (p_datos->>'tipo_movimiento')::SMALLINT;
    v_monto NUMERIC(12,2) := (p_datos->>'monto')::NUMERIC;
    v_fecha DATE := (p_datos->>'fecha_movimiento')::DATE;
    v_motivo VARCHAR := LEFT(NULLIF(TRIM(p_datos->>'motivo'), ''), 255);
    v_mov gen_cuenta_bancaria_movimiento%ROWTYPE;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT fecha_inicio INTO v_inicio
    FROM gen_cuenta_bancaria
    WHERE id = p_id_cuenta AND id_empresa = p_id_empresa AND estado = 1;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'La cuenta bancaria no existe o está inactiva', 'registro', NULL);
    END IF;

    IF v_tipo IS NULL OR v_tipo NOT IN (1, 2) THEN
        RETURN json_build_object('error', 'Elige abono o retiro', 'registro', NULL);
    END IF;

    IF v_monto IS NULL OR v_monto <= 0 THEN
        RETURN json_build_object('error', 'El monto debe ser mayor a cero', 'registro', NULL);
    END IF;

    IF v_fecha IS NULL THEN
        RETURN json_build_object('error', 'Indica la fecha del movimiento', 'registro', NULL);
    END IF;

    IF v_fecha > CURRENT_DATE THEN
        RETURN json_build_object('error', 'La fecha no puede ser futura', 'registro', NULL);
    END IF;

    IF v_fecha < v_inicio THEN
        RETURN json_build_object(
            'error', 'La fecha es anterior al inicio de la cuenta (' || TO_CHAR(v_inicio, 'DD/MM/YYYY') || ')',
            'registro', NULL
        );
    END IF;

    IF v_motivo IS NULL THEN
        RETURN json_build_object('error', 'Indica el motivo', 'registro', NULL);
    END IF;

    INSERT INTO gen_cuenta_bancaria_movimiento (
        id_cuenta_bancaria, tipo_movimiento, origen, monto, fecha_movimiento, motivo,
        num_operacion, id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        p_id_cuenta, v_tipo, 'MANUAL', v_monto, v_fecha, v_motivo,
        LEFT(NULLIF(TRIM(p_datos->>'num_operacion'), ''), 50), p_id_usuario, p_id_usuario
    )
    RETURNING * INTO v_mov;

    RETURN json_build_object('registro', row_to_json(v_mov));
END;
$function$;
