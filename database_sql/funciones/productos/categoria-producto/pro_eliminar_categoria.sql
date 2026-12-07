DROP FUNCTION IF EXISTS pro_eliminar_categoria(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);
-- subida a produccion: 2026-12-03

CREATE OR REPLACE FUNCTION pro_eliminar_categoria(
    p_id BIGINT,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
BEGIN
    SET TIME ZONE 'America/Lima';

    IF EXISTS (
        SELECT 1 FROM pro_subcategoria
        WHERE id_categoria = p_id AND estado = 1
          AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa)
    ) THEN
        RETURN json_build_object(
            'eliminado', FALSE,
            'id', p_id,
            'error', 'No se puede desactivar la categoría porque tiene subcategorías activas asociadas'
        );
    END IF;

    -- Los productos sin subcategoría cuelgan directamente de la categoría.
    IF EXISTS (
        SELECT 1 FROM pro_producto
        WHERE id_categoria = p_id AND estado = 1
          AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa)
    ) THEN
        RETURN json_build_object(
            'eliminado', FALSE,
            'id', p_id,
            'error', 'No se puede desactivar la categoría porque tiene productos activos asociados'
        );
    END IF;

    UPDATE pro_categoria
    SET estado = 0,
        id_usuario_modificacion = p_id_usuario_auditoria,
        fecha_modificacion = NOW()
    WHERE id = p_id AND estado = 1
      AND (p_id_empresa IS NULL OR id_empresa = p_id_empresa);

    IF NOT FOUND THEN
        RETURN json_build_object('eliminado', FALSE, 'id', p_id);
    END IF;

    RETURN json_build_object('eliminado', TRUE, 'id', p_id);
END;
$function$;