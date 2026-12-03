-- Elimina un tipo de producto de la empresa si ningún producto activo lo usa.
-- Sin productos: borrado físico. Solo con productos dados de baja: baja lógica
-- (estado 0), porque la FK de pro_producto impide borrarlo; el nombre queda libre.

--SIN SUBIR A PRODUCCION


DROP FUNCTION IF EXISTS pro_eliminar_tipo_producto(p_id BIGINT, p_usuario BIGINT, p_id_empresa BIGINT);
CREATE OR REPLACE FUNCTION pro_eliminar_tipo_producto(
  p_id BIGINT, p_usuario BIGINT DEFAULT NULL, p_id_empresa BIGINT DEFAULT NULL
) RETURNS JSON LANGUAGE plpgsql AS $$
DECLARE
  v_tipo pro_tipo_producto%ROWTYPE;
  v_empresa BIGINT;
  v_activos INT;
  v_baja INT;
BEGIN
  v_empresa := COALESCE(p_id_empresa, (SELECT t.id_empresa FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador WHERE u.id = p_usuario));

  SELECT * INTO v_tipo
  FROM pro_tipo_producto
  WHERE id = p_id AND estado = 1
    AND (v_empresa IS NULL OR id_empresa = v_empresa)
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN json_build_object('error', 'Tipo de producto no encontrado', 'registro', NULL);
  END IF;

  SELECT COUNT(*) FILTER (WHERE estado = 1), COUNT(*) FILTER (WHERE estado <> 1)
  INTO v_activos, v_baja
  FROM pro_producto
  WHERE tipo_producto = p_id;

  IF v_activos > 0 THEN
    RETURN json_build_object(
      'error',
      'No se puede eliminar "' || v_tipo.nombre || '": ' || v_activos
        || ' producto(s) activo(s) lo usan. Cámbialos a otro tipo o dalos de baja primero.',
      'registro', NULL
    );
  END IF;

  -- Solo lo usan productos dados de baja: la FK impide borrarlo, se da de baja.
  -- Su nombre queda libre (ux_pro_tipo_producto_nombre es solo para activos).
  IF v_baja > 0 THEN
    UPDATE pro_tipo_producto
    SET estado = 0,
        id_usuario_modificacion = p_usuario,
        fecha_modificacion = CURRENT_TIMESTAMP
    WHERE id = p_id;
    RETURN json_build_object('registro', json_build_object(
      'id', v_tipo.id, 'nombre', v_tipo.nombre, 'dado_de_baja', TRUE));
  END IF;

  DELETE FROM pro_tipo_producto WHERE id = p_id;
  RETURN json_build_object('registro', json_build_object(
    'id', v_tipo.id, 'nombre', v_tipo.nombre, 'dado_de_baja', FALSE));
END $$;
