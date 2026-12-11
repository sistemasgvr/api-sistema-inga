-- Deja el movimiento bancario de una operación igual a como está la operación: lo crea,
-- lo actualiza, lo cambia de cuenta o lo retira. La llaman los triggers trg_ban_*.
--
-- Nunca falla por falta de configuración: sin cuenta vinculada al medio, no hace nada.
-- p_puede_crear = FALSE evita que tocar una operación antigua la sume hoy a la cuenta.
DROP FUNCTION IF EXISTS ban_sincronizar_movimiento(VARCHAR, BIGINT, BIGINT, SMALLINT, SMALLINT, NUMERIC, DATE, VARCHAR, BOOLEAN, BOOLEAN, BIGINT);
CREATE OR REPLACE FUNCTION ban_sincronizar_movimiento(
    p_origen VARCHAR,
    p_id_origen BIGINT,
    p_id_empresa BIGINT,
    p_medio SMALLINT,
    p_tipo SMALLINT,
    p_monto NUMERIC,
    p_fecha DATE,
    p_motivo VARCHAR,
    p_vigente BOOLEAN,
    p_puede_crear BOOLEAN,
    p_id_usuario BIGINT
)
RETURNS VOID
LANGUAGE plpgsql
AS $function$
DECLARE
    v_mov gen_cuenta_bancaria_movimiento%ROWTYPE;
    v_cuenta BIGINT;
    v_porcentaje NUMERIC;
    v_comision NUMERIC := 0;
BEGIN
    SELECT * INTO v_mov
    FROM gen_cuenta_bancaria_movimiento
    WHERE origen = p_origen AND id_origen = p_id_origen
    FOR UPDATE;

    IF p_vigente AND p_medio IN (2, 3, 5) AND p_monto > 0 THEN
        IF v_mov.estado = 1 AND v_mov.medio_pago = p_medio THEN
            -- Misma operación editada: sigue en su cuenta y con su comisión.
            v_cuenta := v_mov.id_cuenta_bancaria;
            v_porcentaje := v_mov.comision_porcentaje;
        ELSIF p_puede_crear THEN
            v_cuenta := ban_cuenta_de_medio(p_id_empresa, p_medio);
            IF p_origen = 'VENTA' AND p_medio = 3 THEN
                SELECT NULLIF(comision_tarjeta, 0) INTO v_porcentaje
                FROM gen_cuenta_bancaria WHERE id = v_cuenta;
            END IF;
        END IF;
    END IF;

    IF v_cuenta IS NULL THEN
        UPDATE gen_cuenta_bancaria_movimiento
        SET estado = 0, id_usuario_modificacion = p_id_usuario
        WHERE id_origen = p_id_origen
          AND estado = 1
          AND (origen = p_origen OR (p_origen = 'VENTA' AND origen = 'VENTA_COMISION'));
        RETURN;
    END IF;

    INSERT INTO gen_cuenta_bancaria_movimiento (
        id_cuenta_bancaria, tipo_movimiento, origen, id_origen, medio_pago, monto,
        comision_porcentaje, fecha_movimiento, motivo, id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        v_cuenta, p_tipo, p_origen, p_id_origen, p_medio, p_monto,
        v_porcentaje, p_fecha, LEFT(p_motivo, 255), p_id_usuario, p_id_usuario
    )
    ON CONFLICT (origen, id_origen) WHERE id_origen IS NOT NULL DO UPDATE
    SET id_cuenta_bancaria = EXCLUDED.id_cuenta_bancaria,
        medio_pago = EXCLUDED.medio_pago,
        monto = EXCLUDED.monto,
        comision_porcentaje = EXCLUDED.comision_porcentaje,
        fecha_movimiento = EXCLUDED.fecha_movimiento,
        motivo = EXCLUDED.motivo,
        estado = 1,
        id_usuario_modificacion = EXCLUDED.id_usuario_modificacion;

    IF p_origen <> 'VENTA' THEN
        RETURN;
    END IF;

    v_comision := ROUND(p_monto * COALESCE(v_porcentaje, 0) / 100, 2);

    IF v_comision <= 0 THEN
        UPDATE gen_cuenta_bancaria_movimiento
        SET estado = 0, id_usuario_modificacion = p_id_usuario
        WHERE origen = 'VENTA_COMISION' AND id_origen = p_id_origen AND estado = 1;
        RETURN;
    END IF;

    INSERT INTO gen_cuenta_bancaria_movimiento (
        id_cuenta_bancaria, tipo_movimiento, origen, id_origen, medio_pago, monto,
        comision_porcentaje, fecha_movimiento, motivo, id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        v_cuenta, 2, 'VENTA_COMISION', p_id_origen, p_medio, v_comision,
        v_porcentaje, p_fecha,
        LEFT('Comisión tarjeta ' || TRIM_SCALE(v_porcentaje) || ' % · ' || REPLACE(p_motivo, 'Venta ', ''), 255),
        p_id_usuario, p_id_usuario
    )
    ON CONFLICT (origen, id_origen) WHERE id_origen IS NOT NULL DO UPDATE
    SET id_cuenta_bancaria = EXCLUDED.id_cuenta_bancaria,
        monto = EXCLUDED.monto,
        comision_porcentaje = EXCLUDED.comision_porcentaje,
        fecha_movimiento = EXCLUDED.fecha_movimiento,
        motivo = EXCLUDED.motivo,
        estado = 1,
        id_usuario_modificacion = EXCLUDED.id_usuario_modificacion;
END;
$function$;
