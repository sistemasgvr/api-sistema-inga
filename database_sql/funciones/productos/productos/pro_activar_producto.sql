DROP FUNCTION IF EXISTS pro_activar_producto(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);

--SIN SUBIR A PRODUCCION

CREATE OR REPLACE FUNCTION pro_activar_producto(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
BEGIN
    SET TIME ZONE 'America/Lima';

    -- Su tipo pudo darse de baja mientras el producto estaba inactivo: se reactiva
    -- con él (un producto inactivo no se puede editar para cambiarle el tipo).
    BEGIN
        UPDATE pro_tipo_producto tp
        SET estado = 1,
            id_usuario_modificacion = p_id_usuario_auditoria,
            fecha_modificacion = NOW()
        FROM pro_producto p
        WHERE p.id = p_id AND p.estado = 0
          AND (p_id_empresa IS NULL OR p.id_empresa = p_id_empresa)
          AND tp.id = p.tipo_producto AND tp.estado <> 1;
    EXCEPTION WHEN unique_violation THEN
        RAISE EXCEPTION 'No se puede activar: su tipo de producto fue dado de baja y ya existe otro tipo activo con el mismo nombre.';
    END;

    UPDATE pro_producto
    SET estado = 1,
        id_usuario_modificacion = p_id_usuario_auditoria,
        fecha_modificacion = NOW()
    WHERE id = p_id AND estado = 0
      AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa);

    IF NOT FOUND THEN
        RETURN json_build_object('activado', FALSE, 'id', p_id);
    END IF;

    RETURN json_build_object('activado', TRUE, 'id', p_id);
END;
$function$;