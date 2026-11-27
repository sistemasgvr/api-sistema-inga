-- Tipos de producto de la empresa con la cantidad de productos que los usan.
-- total_productos cuenta todos los productos asociados (activos y dados de baja),
-- que es lo que impide eliminar el tipo; productos_activos es lo que ve el usuario.
  DROP FUNCTION IF EXISTS pro_listar_tipos_producto(BIGINT);
  CREATE OR REPLACE FUNCTION pro_listar_tipos_producto(p_id_empresa BIGINT DEFAULT NULL) RETURNS JSON LANGUAGE sql STABLE AS $$
    SELECT COALESCE(json_agg(t ORDER BY t.nombre, t.id), '[]'::json)
    FROM (
      SELECT tp.id, tp.nombre, tp.permite_venta, tp.requiere_receta, tp.requiere_estacion, tp.permite_stock_inicial,
            COUNT(p.id)::INT AS total_productos,
            (COUNT(p.id) FILTER (WHERE p.estado = 1))::INT AS productos_activos
      FROM pro_tipo_producto tp
      LEFT JOIN pro_producto p ON p.tipo_producto = tp.id
      WHERE tp.estado = 1
        AND (p_id_empresa IS NULL OR tp.id_empresa = p_id_empresa)
      GROUP BY tp.id
    ) t;
  $$;
