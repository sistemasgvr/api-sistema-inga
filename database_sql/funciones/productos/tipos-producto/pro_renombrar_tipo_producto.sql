-- Cambia el nombre de un tipo de producto activo de la empresa. El nombre debe
-- ser único entre los tipos activos (ux_pro_tipo_producto_nombre).

--SIN SUBIR A PRODUCCION

DROP FUNCTION IF EXISTS pro_renombrar_tipo_producto(p_id BIGINT, p_nombre VARCHAR, p_usuario BIGINT, p_id_empresa BIGINT);
CREATE OR REPLACE FUNCTION pro_renombrar_tipo_producto(
  p_id BIGINT, p_nombre VARCHAR, p_usuario BIGINT DEFAULT NULL, p_id_empresa BIGINT DEFAULT NULL
) RETURNS JSON LANGUAGE plpgsql AS $$
DECLARE
  v_tipo pro_tipo_producto%ROWTYPE;
  v_empresa BIGINT;
BEGIN
  v_empresa := COALESCE(p_id_empresa, (SELECT t.id_empresa FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador WHERE u.id = p_usuario));
  IF NULLIF(trim(p_nombre), '') IS NULL THEN
    RETURN json_build_object('error', 'El nombre es obligatorio', 'registro', NULL);
  END IF;

  UPDATE pro_tipo_producto
  SET nombre = trim(p_nombre),
      id_usuario_modificacion = p_usuario,
      fecha_modificacion = CURRENT_TIMESTAMP
  WHERE id = p_id AND estado = 1
    AND (v_empresa IS NULL OR id_empresa = v_empresa)
  RETURNING * INTO v_tipo;
  IF NOT FOUND THEN
    RETURN json_build_object('error', 'Tipo de producto no encontrado', 'registro', NULL);
  END IF;
  RETURN json_build_object('registro', to_json(v_tipo));
EXCEPTION WHEN unique_violation THEN
  RETURN json_build_object('error', 'Ya existe un tipo de producto con ese nombre', 'registro', NULL);
END $$;
