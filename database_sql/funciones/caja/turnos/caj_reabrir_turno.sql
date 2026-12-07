-- Reabro un turno cerrado en "En corrección" (TURNO_ESTADO 3).
--
-- Sirve para registrar o anular una compra diaria de su fecha que se olvidó,
-- ajustar el arqueo y volver a cerrarlo con caj_cerrar_turno. Mientras está en
-- corrección no recibe ventas, cobros, abonos, gastos ni movimientos.
--
-- No toco fecha_cierre ni los montos del cierre: siguen valiendo hasta el
-- recierre. Los guardo en caj_turno_reapertura junto con una copia del conteo
-- por denominaciones, porque el arqueo de recierre lo reemplaza.
DROP FUNCTION IF EXISTS caj_reabrir_turno(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_sucursal BIGINT
);
CREATE OR REPLACE FUNCTION caj_reabrir_turno(
    p_id BIGINT,
    p_motivo VARCHAR,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_sucursal BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_turno caj_turno%ROWTYPE;
    v_motivo TEXT := NULLIF(TRIM(p_motivo), '');
    v_otro BIGINT;
    v_nombre_caja VARCHAR;
    v_reapertura BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT * INTO v_turno
    FROM caj_turno
    WHERE id = p_id AND estado = 1
      AND caj_turno_de_sucursal(id, p_id_sucursal)
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN json_build_object('error', 'El turno no existe o fue anulado', 'registro', NULL);
    END IF;

    IF v_turno.estado_turno <> 2 THEN -- TURNO_ESTADO: 2 = CERRADO
        RETURN json_build_object('error', 'Solo se puede reabrir un turno cerrado', 'registro', NULL);
    END IF;

    IF v_motivo IS NULL THEN
        RETURN json_build_object('error', 'Indica el motivo de la reapertura', 'registro', NULL);
    END IF;

    IF length(v_motivo) > 255 THEN
        RETURN json_build_object('error', 'El motivo no puede superar los 255 caracteres', 'registro', NULL);
    END IF;

    -- Uno en corrección por caja. Bloqueo la caja para que dos reaperturas
    -- simultáneas de la misma caja no pasen las dos esta validación.
    SELECT c.nombre INTO v_nombre_caja FROM caj_caja c WHERE c.id = v_turno.id_caja FOR UPDATE;

    SELECT t.id INTO v_otro
    FROM caj_turno t
    WHERE t.id_caja = v_turno.id_caja
      AND t.estado_turno = 3
      AND t.estado = 1
      AND t.id <> p_id
    LIMIT 1;

    IF v_otro IS NOT NULL THEN
        RETURN json_build_object(
            'error', format(
                'La caja %s ya tiene el turno #%s en corrección. Ciérralo antes de reabrir otro.',
                v_nombre_caja, v_otro
            ),
            'registro', NULL
        );
    END IF;

    INSERT INTO caj_turno_reapertura (
        id_turno, motivo,
        monto_cierre_sistema_anterior, monto_cierre_declarado_anterior,
        monto_diferencia_anterior, fecha_cierre_anterior,
        id_usuario_reapertura, fecha_reapertura,
        id_usuario_creacion, id_usuario_modificacion
    )
    VALUES (
        p_id, v_motivo,
        v_turno.monto_cierre_sistema, v_turno.monto_cierre_declarado,
        v_turno.monto_diferencia, v_turno.fecha_cierre,
        p_id_usuario_auditoria, NOW(),
        p_id_usuario_auditoria, p_id_usuario_auditoria
    )
    RETURNING id INTO v_reapertura;

    INSERT INTO caj_arqueo_detalle_reapertura (
        id_reapertura, denominacion, cantidad, monto_subtotal,
        id_usuario_creacion, id_usuario_modificacion
    )
    SELECT v_reapertura, d.denominacion, d.cantidad, d.monto_subtotal,
           p_id_usuario_auditoria, p_id_usuario_auditoria
    FROM caj_arqueo_detalle d
    WHERE d.id_turno = p_id AND d.estado = 1
    ORDER BY d.id;

    UPDATE caj_turno
    SET
        estado_turno = 3, -- TURNO_ESTADO: 3 = EN_CORRECCION
        -- La columna admite 255 caracteres: si no entra todo, se conserva lo más reciente.
        observacion = right(TRIM(BOTH ' ' FROM
            COALESCE(NULLIF(TRIM(observacion), '') || ' | ', '') || 'Reabierto: ' || v_motivo), 255),
        id_usuario_modificacion = p_id_usuario_auditoria,
        fecha_modificacion = CURRENT_TIMESTAMP
    WHERE id = p_id;

    RETURN caj_obtener_turno(p_id);
END;
$function$;
