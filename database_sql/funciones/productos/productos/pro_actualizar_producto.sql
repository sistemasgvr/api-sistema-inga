DROP FUNCTION IF EXISTS pro_actualizar_producto(
    p_id BIGINT,
    p_id_subcategoria BIGINT,
    p_id_unidad_medida BIGINT,
    p_id_estacion BIGINT,
    p_id_almacen_stock BIGINT,
    p_nombre VARCHAR,
    p_descripcion TEXT,
    p_tipo_producto SMALLINT,
    p_precio_venta NUMERIC,
    p_afecto_igv BOOLEAN,
    p_controla_stock BOOLEAN,
    p_disponible_venta BOOLEAN,
    p_tiempo_prep_min INTEGER,
    p_imagen_url VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT
);

--SIN SUBIR A PRODUCCION

DROP FUNCTION IF EXISTS pro_actualizar_producto(
    p_id BIGINT,
    p_id_subcategoria BIGINT,
    p_id_unidad_medida BIGINT,
    p_id_estacion BIGINT,
    p_id_almacen_stock BIGINT,
    p_nombre VARCHAR,
    p_descripcion TEXT,
    p_tipo_producto SMALLINT,
    p_precio_venta NUMERIC,
    p_afecto_igv BOOLEAN,
    p_controla_stock BOOLEAN,
    p_disponible_venta BOOLEAN,
    p_tiempo_prep_min INTEGER,
    p_imagen_url VARCHAR,
    p_id_usuario_auditoria BIGINT,
    p_id_empresa BIGINT,
    p_id_categoria BIGINT
);
CREATE OR REPLACE FUNCTION pro_actualizar_producto(
    p_id BIGINT,
    p_id_subcategoria BIGINT DEFAULT NULL,
    p_id_unidad_medida BIGINT DEFAULT NULL,
    p_id_estacion BIGINT DEFAULT NULL,
    p_id_almacen_stock BIGINT DEFAULT NULL,
    p_nombre VARCHAR DEFAULT NULL,
    p_descripcion TEXT DEFAULT NULL,
    p_tipo_producto SMALLINT DEFAULT NULL,
    p_precio_venta NUMERIC DEFAULT NULL,
    p_afecto_igv BOOLEAN DEFAULT NULL,
    p_controla_stock BOOLEAN DEFAULT NULL,
    p_disponible_venta BOOLEAN DEFAULT NULL,
    p_tiempo_prep_min INTEGER DEFAULT NULL,
    p_imagen_url VARCHAR DEFAULT NULL,
    p_id_usuario_auditoria BIGINT DEFAULT NULL,
    p_id_empresa BIGINT DEFAULT NULL,
    p_id_categoria BIGINT DEFAULT NULL
)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_nombre VARCHAR;
    v_controla_stock BOOLEAN;
    v_id_almacen BIGINT;
    v_tipo pro_tipo_producto%ROWTYPE;
    v_producto pro_producto%ROWTYPE;
    v_estacion BIGINT;
    v_empresa BIGINT;
    v_categoria BIGINT;
    v_subcategoria BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_empresa := COALESCE(p_id_empresa, (SELECT p.id_empresa FROM pro_producto p WHERE p.id = p_id));

    IF NOT EXISTS (SELECT 1 FROM pro_producto WHERE id = p_id AND estado = 1 AND (v_empresa IS NULL OR id_empresa = v_empresa)) THEN
        RETURN json_build_object('error', 'El producto no existe o está inactivo', 'registro', NULL);
    END IF;

    SELECT * INTO v_producto FROM pro_producto WHERE id = p_id AND (v_empresa IS NULL OR id_empresa = v_empresa);
    SELECT * INTO v_tipo FROM pro_tipo_producto WHERE id = COALESCE(p_tipo_producto, v_producto.tipo_producto) AND estado = 1
      AND (v_empresa IS NULL OR id_empresa = v_empresa);
    IF NOT FOUND THEN
        RETURN json_build_object('error', 'Tipo de producto inexistente o inactivo', 'registro', NULL);
    END IF;
    v_estacion := CASE WHEN v_tipo.requiere_estacion THEN COALESCE(p_id_estacion, v_producto.id_estacion) ELSE NULL END;
    IF v_tipo.requiere_estacion AND v_estacion IS NULL THEN
        RETURN json_build_object('error', 'Debe asignar una estación para este tipo de producto', 'registro', NULL);
    END IF;

    v_nombre := NULLIF(TRIM(p_nombre), '');


    -- Con p_id_categoria se reemplaza la clasificación completa: la subcategoría
    -- enviada (puede ser NULL = sin subcategoría). Sin ella, se conserva lo anterior
    -- salvo que llegue una subcategoría nueva, de la que se toma la categoría.
    v_categoria := v_producto.id_categoria;
    v_subcategoria := v_producto.id_subcategoria;
    IF p_id_categoria IS NOT NULL THEN
        v_categoria := p_id_categoria;
        v_subcategoria := p_id_subcategoria;
    ELSIF p_id_subcategoria IS NOT NULL THEN
        v_subcategoria := p_id_subcategoria;
        SELECT id_categoria INTO v_categoria FROM pro_subcategoria WHERE id = p_id_subcategoria;
    END IF;

    IF v_subcategoria IS DISTINCT FROM v_producto.id_subcategoria AND v_subcategoria IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pro_subcategoria WHERE id = v_subcategoria AND estado = 1
          AND (v_empresa IS NULL OR id_empresa = v_empresa)
    ) THEN
        RETURN json_build_object('error', 'La subcategoría indicada no existe o está inactiva', 'registro', NULL);
    END IF;
    IF v_subcategoria IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pro_subcategoria WHERE id = v_subcategoria AND id_categoria = v_categoria
    ) THEN
        RETURN json_build_object('error', 'La subcategoría no pertenece a la categoría indicada', 'registro', NULL);
    END IF;
    IF v_categoria IS DISTINCT FROM v_producto.id_categoria AND NOT EXISTS (
        SELECT 1 FROM pro_categoria WHERE id = v_categoria AND estado = 1
          AND (v_empresa IS NULL OR id_empresa = v_empresa)
    ) THEN
        RETURN json_build_object('error', 'La categoría indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    IF p_id_unidad_medida IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pro_unidad_medida WHERE id = p_id_unidad_medida AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La unidad de medida indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    IF p_id_estacion IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM gen_estacion WHERE id = p_id_estacion AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'La estación de impresión indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    IF p_id_almacen_stock IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM gen_almacen WHERE id = p_id_almacen_stock AND estado = 1
    ) THEN
        RETURN json_build_object('error', 'El almacén de stock indicado no existe o está inactivo', 'registro', NULL);
    END IF;

    SELECT COALESCE(p_controla_stock, controla_stock), COALESCE(p_id_almacen_stock, id_almacen_stock)
    INTO v_controla_stock, v_id_almacen
    FROM pro_producto WHERE id = p_id AND (v_empresa IS NULL OR id_empresa = v_empresa);

    IF v_controla_stock = TRUE AND v_id_almacen IS NULL THEN
        RETURN json_build_object('error', 'El producto controla stock pero no tiene un almacén asignado', 'registro', NULL);
    END IF;

    UPDATE pro_producto
    SET
        id_categoria = v_categoria,
        id_subcategoria = v_subcategoria,
        id_unidad_medida = COALESCE(p_id_unidad_medida, id_unidad_medida),
        id_estacion = v_estacion,
        id_almacen_stock = CASE WHEN v_controla_stock THEN v_id_almacen ELSE NULL END,
        nombre = COALESCE(v_nombre, nombre),
        descripcion = CASE WHEN p_descripcion = '' THEN NULL ELSE COALESCE(p_descripcion, descripcion) END,
        tipo_producto = COALESCE(p_tipo_producto, tipo_producto),
        precio_venta = CASE WHEN v_tipo.permite_venta THEN COALESCE(p_precio_venta, precio_venta) ELSE 0 END,
        afecto_igv = COALESCE(p_afecto_igv, afecto_igv),
        controla_stock = COALESCE(p_controla_stock, controla_stock),
        disponible_venta = v_tipo.permite_venta AND COALESCE(p_disponible_venta, disponible_venta),
        tiempo_prep_min = CASE WHEN v_tipo.requiere_receta THEN COALESCE(p_tiempo_prep_min, tiempo_prep_min) ELSE NULL END,
        imagen_url = CASE WHEN p_imagen_url = '' THEN NULL ELSE COALESCE(p_imagen_url, imagen_url) END,
        id_usuario_modificacion = p_id_usuario_auditoria,
        fecha_modificacion = NOW()
    WHERE id = p_id AND estado = 1
      AND (v_empresa IS NULL OR id_empresa = v_empresa);

    RETURN pro_obtener_producto(p_id, v_empresa);
END;
$function$;