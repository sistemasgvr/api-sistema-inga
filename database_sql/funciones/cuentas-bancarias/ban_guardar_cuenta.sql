-- Crea (p_id NULL) o edita una cuenta bancaria con sus medios vinculados.
--   p_datos = { nombre, banco, tipo_cuenta, numero_cuenta, cci?, titular?, saldo_inicial, fecha_inicio,
--               recibe_yape, recibe_tarjeta, recibe_transferencia, comision_tarjeta, mover_medios? }
-- Un medio que ya tiene otra cuenta solo se mueve con mover_medios = true. Los movimientos
-- ya registrados no cambian de cuenta ni de comisión.
DROP FUNCTION IF EXISTS ban_guardar_cuenta(BIGINT, JSONB, BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION ban_guardar_cuenta(
    p_id BIGINT,
    p_datos JSONB,
    p_id_usuario BIGINT,
    p_id_empresa BIGINT
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_id BIGINT;
    v_nombre VARCHAR := NULLIF(TRIM(p_datos->>'nombre'), '');
    v_numero VARCHAR := NULLIF(TRIM(p_datos->>'numero_cuenta'), '');
    v_banco SMALLINT := (p_datos->>'banco')::SMALLINT;
    v_tipo SMALLINT := (p_datos->>'tipo_cuenta')::SMALLINT;
    v_inicio DATE := (p_datos->>'fecha_inicio')::DATE;
    v_saldo NUMERIC := COALESCE((p_datos->>'saldo_inicial')::NUMERIC, 0);
    v_yape BOOLEAN := COALESCE((p_datos->>'recibe_yape')::BOOLEAN, FALSE);
    v_tarjeta BOOLEAN := COALESCE((p_datos->>'recibe_tarjeta')::BOOLEAN, FALSE);
    v_transferencia BOOLEAN := COALESCE((p_datos->>'recibe_transferencia')::BOOLEAN, FALSE);
    v_comision NUMERIC := COALESCE((p_datos->>'comision_tarjeta')::NUMERIC, 0);
    v_otra RECORD;
BEGIN
    SET TIME ZONE 'America/Lima';

    IF p_id_empresa IS NULL THEN
        RETURN json_build_object('error', 'Elige una empresa', 'registro', NULL);
    END IF;

    IF p_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM gen_cuenta_bancaria WHERE id = p_id AND id_empresa = p_id_empresa AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La cuenta bancaria no existe o está inactiva', 'registro', NULL);
    END IF;

    IF v_nombre IS NULL THEN
        RETURN json_build_object('error', 'Indica el nombre de la cuenta', 'registro', NULL);
    END IF;

    IF v_banco IS NULL OR NOT EXISTS (
        SELECT 1 FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
        WHERE l.codigo = 'BANCO' AND o.valor_entero = v_banco
    ) THEN
        RETURN json_build_object('error', 'Selecciona el banco', 'registro', NULL);
    END IF;

    IF v_tipo IS NULL OR NOT EXISTS (
        SELECT 1 FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
        WHERE l.codigo = 'CUENTA_BANCARIA_TIPO' AND o.valor_entero = v_tipo
    ) THEN
        RETURN json_build_object('error', 'Selecciona el tipo de cuenta', 'registro', NULL);
    END IF;

    IF v_numero IS NULL THEN
        RETURN json_build_object('error', 'Indica el número de cuenta', 'registro', NULL);
    END IF;

    IF v_inicio IS NULL THEN
        RETURN json_build_object('error', 'Indica la fecha de inicio', 'registro', NULL);
    END IF;

    IF v_inicio > CURRENT_DATE THEN
        RETURN json_build_object('error', 'La fecha de inicio no puede ser futura', 'registro', NULL);
    END IF;

    IF NOT v_tarjeta THEN
        v_comision := 0;
    ELSIF v_comision < 0 OR v_comision > 100 THEN
        RETURN json_build_object('error', 'La comisión debe estar entre 0 y 100', 'registro', NULL);
    END IF;

    IF COALESCE((p_datos->>'mover_medios')::BOOLEAN, FALSE) THEN
        UPDATE gen_cuenta_bancaria
        SET recibe_yape = recibe_yape AND NOT v_yape,
            recibe_tarjeta = recibe_tarjeta AND NOT v_tarjeta,
            recibe_transferencia = recibe_transferencia AND NOT v_transferencia,
            comision_tarjeta = CASE WHEN v_tarjeta THEN 0 ELSE comision_tarjeta END,
            id_usuario_modificacion = p_id_usuario
        WHERE id_empresa = p_id_empresa
          AND estado = 1
          AND id IS DISTINCT FROM p_id
          AND ((recibe_yape AND v_yape) OR (recibe_tarjeta AND v_tarjeta)
               OR (recibe_transferencia AND v_transferencia));
    ELSE
        SELECT c.nombre,
               CASE WHEN c.recibe_yape AND v_yape THEN 'Yape'
                    WHEN c.recibe_tarjeta AND v_tarjeta THEN 'Tarjeta'
                    ELSE 'Transferencia' END AS medio
        INTO v_otra
        FROM gen_cuenta_bancaria c
        WHERE c.id_empresa = p_id_empresa
          AND c.estado = 1
          AND c.id IS DISTINCT FROM p_id
          AND ((c.recibe_yape AND v_yape) OR (c.recibe_tarjeta AND v_tarjeta)
               OR (c.recibe_transferencia AND v_transferencia))
        LIMIT 1;

        IF FOUND THEN
            RETURN json_build_object(
                'error', v_otra.medio || ' ya está vinculado a ' || v_otra.nombre,
                'registro', NULL
            );
        END IF;
    END IF;

    IF p_id IS NULL THEN
        INSERT INTO gen_cuenta_bancaria (
            id_empresa, nombre, banco, tipo_cuenta, numero_cuenta, cci, titular,
            saldo_inicial, fecha_inicio, recibe_yape, recibe_tarjeta, recibe_transferencia,
            comision_tarjeta, id_usuario_creacion, id_usuario_modificacion
        )
        VALUES (
            p_id_empresa, v_nombre, v_banco, v_tipo, v_numero,
            NULLIF(TRIM(p_datos->>'cci'), ''), NULLIF(TRIM(p_datos->>'titular'), ''),
            v_saldo, v_inicio, v_yape, v_tarjeta, v_transferencia,
            v_comision, p_id_usuario, p_id_usuario
        )
        RETURNING id INTO v_id;
    ELSE
        v_id := p_id;
        UPDATE gen_cuenta_bancaria
        SET nombre = v_nombre,
            banco = v_banco,
            tipo_cuenta = v_tipo,
            numero_cuenta = v_numero,
            cci = NULLIF(TRIM(p_datos->>'cci'), ''),
            titular = NULLIF(TRIM(p_datos->>'titular'), ''),
            saldo_inicial = v_saldo,
            fecha_inicio = v_inicio,
            recibe_yape = v_yape,
            recibe_tarjeta = v_tarjeta,
            recibe_transferencia = v_transferencia,
            comision_tarjeta = v_comision,
            id_usuario_modificacion = p_id_usuario
        WHERE id = p_id;
    END IF;

    RETURN ban_obtener_cuenta(v_id, p_id_empresa);
EXCEPTION WHEN unique_violation THEN
    -- Dos personas vincularon el mismo medio a la vez.
    RETURN json_build_object('error', 'Otro usuario acaba de vincular ese medio de pago. Vuelve a intentarlo.', 'registro', NULL);
END;
$function$;
