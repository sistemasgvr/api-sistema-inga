-- Cierro un turno de caja.
--
-- Acá se congela el resultado del turno. Guardo tres números:
--   monto_cierre_sistema    → lo que el sistema dice que debería haber
--   monto_cierre_declarado  → lo que el cajero contó de verdad
--   monto_diferencia        → sistema − declarado
--
-- También vuelve a cerrar un turno en corrección (estado 3): calcula igual,
-- pero conserva su fecha_cierre original (el turno sigue siendo de su día),
-- anota "Recierre" en la observación y completa la fila de historial que abrió
-- caj_reabrir_turno con el cierre nuevo.

DROP FUNCTION IF EXISTS caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT
);
DROP FUNCTION IF EXISTS caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION caj_cerrar_turno(
    p_id BIGINT,
    p_monto_cierre_declarado NUMERIC,
    p_observacion VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_estado_turno SMALLINT;
    v_totales JSONB;
    v_esperado NUMERIC(12,2);
    v_observacion TEXT := NULLIF(TRIM(p_observacion), '');
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT estado_turno INTO v_estado_turno
    FROM caj_turno WHERE id = p_id AND estado = 1
      AND caj_turno_de_sucursal(id, p_id_sucursal)
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'El turno no existe o fue anulado', 'registro', NULL);
    END IF;

    IF v_estado_turno NOT IN (1, 3) THEN -- 1 abierto, 3 en corrección
        RETURN json_build_object('error', 'Este turno ya fue cerrado', 'registro', NULL);
    END IF;

    IF p_monto_cierre_declarado IS NULL THEN
        RETURN json_build_object(
            'error', 'Debes indicar cuánto efectivo contaste al cerrar',
            'registro', NULL
        );
    END IF;

    IF p_monto_cierre_declarado < 0 THEN
        RETURN json_build_object('error', 'El monto declarado no puede ser negativo', 'registro', NULL);
    END IF;

    v_totales := caj_calcular_totales_turno(p_id)::JSONB;
    v_esperado := (v_totales->>'efectivo_esperado')::NUMERIC;

    UPDATE caj_turno
    SET
        monto_cierre_sistema = v_esperado,
        monto_cierre_declarado = p_monto_cierre_declarado,
        monto_diferencia = v_esperado - p_monto_cierre_declarado,
        -- El recierre no mueve la fecha: el turno sigue perteneciendo a su día.
        fecha_cierre = CASE WHEN v_estado_turno = 3 THEN fecha_cierre ELSE NOW() END,
        estado_turno = 2, -- TURNO_ESTADO: 2 = CERRADO
        -- Concateno la observación de cierre con la de apertura en vez de
        -- pisarla: las dos son parte de la historia del turno. La columna admite
        -- 255 caracteres: si no entra todo, se conserva lo más reciente.
        observacion = right(TRIM(BOTH ' ' FROM
            COALESCE(NULLIF(TRIM(observacion), '') || ' | ', '') ||
            CASE WHEN v_estado_turno = 3
                 THEN 'Recierre' || COALESCE(': ' || v_observacion, '')
                 ELSE COALESCE(v_observacion, '') END
        ), 255),
        id_usuario_modificacion = p_id_usuario_auditoria,
        fecha_modificacion = CURRENT_TIMESTAMP
    WHERE id = p_id;

    IF v_estado_turno = 3 THEN
        UPDATE caj_turno_reapertura
        SET
            monto_cierre_sistema_nuevo = v_esperado,
            monto_cierre_declarado_nuevo = p_monto_cierre_declarado,
            monto_diferencia_nuevo = v_esperado - p_monto_cierre_declarado,
            fecha_recierre = NOW(),
            id_usuario_recierre = p_id_usuario_auditoria,
            id_usuario_modificacion = p_id_usuario_auditoria,
            fecha_modificacion = CURRENT_TIMESTAMP
        WHERE id_turno = p_id AND fecha_recierre IS NULL AND estado = 1;
    END IF;

    RETURN caj_obtener_turno(p_id);
END;
$function$;
