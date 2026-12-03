DROP FUNCTION IF EXISTS pro_crear_producto(
    p_id_subcategoria BIGINT,
    p_id_unidad_medida BIGINT,
    p_nombre VARCHAR,
    p_tipo_producto SMALLINT,
    p_id_estacion BIGINT,
    p_id_almacen_stock BIGINT,
    p_descripcion TEXT,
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

DROP FUNCTION IF EXISTS pro_crear_producto(
    p_id_subcategoria BIGINT,
    p_id_unidad_medida BIGINT,
    p_nombre VARCHAR,
    p_tipo_producto SMALLINT,
    p_id_estacion BIGINT,
    p_id_almacen_stock BIGINT,
    p_descripcion TEXT,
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
-- La subcategoría es opcional; la categoría es obligatoria (o se deduce de la subcategoría).
CREATE OR REPLACE FUNCTION pro_crear_producto(
    p_id_subcategoria BIGINT,
    p_id_unidad_medida BIGINT,
    p_nombre VARCHAR,
    p_tipo_producto SMALLINT,
    p_id_estacion BIGINT DEFAULT NULL,
    p_id_almacen_stock BIGINT DEFAULT NULL,
    p_descripcion TEXT DEFAULT NULL,
    p_precio_venta NUMERIC DEFAULT 0,
    p_afecto_igv BOOLEAN DEFAULT TRUE,
    p_controla_stock BOOLEAN DEFAULT FALSE,
    p_disponible_venta BOOLEAN DEFAULT TRUE,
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
    v_id BIGINT;
    v_categoria BIGINT;
    v_controla_stock BOOLEAN;
    v_tipo pro_tipo_producto%ROWTYPE;
    v_empresa BIGINT;
BEGIN
    SET TIME ZONE 'America/Lima';

    v_empresa := COALESCE(p_id_empresa, (SELECT t.id_empresa FROM auth_usuario u JOIN pla_trabajador t ON t.id = u.id_trabajador WHERE u.id = p_id_usuario_auditoria), (SELECT sc.id_empresa FROM pro_subcategoria sc WHERE sc.id = p_id_subcategoria), (SELECT c.id_empresa FROM pro_categoria c WHERE c.id = p_id_categoria));

    IF p_nombre IS NULL OR TRIM(p_nombre) = '' THEN
        RETURN json_build_object('error', 'El nombre del producto es obligatorio', 'registro', NULL);
    END IF;

    IF p_tipo_producto IS NULL THEN
        RETURN json_build_object('error', 'El tipo de producto es obligatorio', 'registro', NULL);
    END IF;

    SELECT * INTO v_tipo FROM pro_tipo_producto WHERE id = p_tipo_producto AND estado = 1
      AND (v_empresa IS NULL OR id_empresa = v_empresa);
    IF NOT FOUND THEN
        RETURN json_build_object('error', 'Tipo de producto inexistente o inactivo', 'registro', NULL);
    END IF;
    v_controla_stock := COALESCE(p_controla_stock, FALSE);
    IF NOT v_tipo.permite_venta THEN
        p_precio_venta := 0;
        p_disponible_venta := FALSE;
    END IF;
    IF NOT v_tipo.requiere_estacion THEN p_id_estacion := NULL; END IF;
    IF NOT v_tipo.requiere_receta THEN p_tiempo_prep_min := NULL; END IF;
    IF NOT v_controla_stock THEN p_id_almacen_stock := NULL; END IF;


    IF p_id_subcategoria IS NOT NULL THEN
        SELECT id_categoria INTO v_categoria FROM pro_subcategoria WHERE id = p_id_subcategoria AND estado = 1
          AND (v_empresa IS NULL OR id_empresa = v_empresa);
        IF NOT FOUND THEN
            RETURN json_build_object('error', 'La subcategoría indicada no existe o está inactiva', 'registro', NULL);
        END IF;
        IF p_id_categoria IS NOT NULL AND p_id_categoria <> v_categoria THEN
            RETURN json_build_object('error', 'La subcategoría no pertenece a la categoría indicada', 'registro', NULL);
        END IF;
    ELSE
        v_categoria := p_id_categoria;
    END IF;

    IF v_categoria IS NULL THEN
        RETURN json_build_object('error', 'La categoría es obligatoria', 'registro', NULL);
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM pro_categoria WHERE id = v_categoria AND estado = 1
          AND (v_empresa IS NULL OR id_empresa = v_empresa)
    ) THEN
        RETURN json_build_object('error', 'La categoría indicada no existe o está inactiva', 'registro', NULL);
    END IF;

    IF NOT EXISTS (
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

    IF v_tipo.requiere_estacion AND p_id_estacion IS NULL THEN
        RETURN json_build_object('error', 'Debe asignar una estación de impresión para platos, tragos o bebidas', 'registro', NULL);
    END IF;

    IF v_controla_stock = TRUE AND p_id_almacen_stock IS NULL THEN
        RETURN json_build_object('error', 'Debe seleccionar un almacén si el producto controla stock directamente', 'registro', NULL);
    END IF;

    INSERT INTO pro_producto (
        id_empresa,
        id_categoria,
        id_subcategoria,
        id_unidad_medida,
        id_estacion,
        id_almacen_stock,
        nombre,
        descripcion,
        tipo_producto,
        precio_venta,
        afecto_igv,
        controla_stock,
        disponible_venta,
        tiempo_prep_min,
        imagen_url,
        id_usuario_creacion,
        id_usuario_modificacion
    )
    VALUES (
        v_empresa,
        v_categoria,
        p_id_subcategoria,
        p_id_unidad_medida,
        p_id_estacion,
        p_id_almacen_stock,
        TRIM(p_nombre),
        p_descripcion,
        p_tipo_producto,
        COALESCE(p_precio_venta, 0),
        COALESCE(p_afecto_igv, TRUE),
        v_controla_stock,
        COALESCE(p_disponible_venta, TRUE),
        p_tiempo_prep_min,
        p_imagen_url,
        p_id_usuario_auditoria,
        p_id_usuario_auditoria
    )
    RETURNING id INTO v_id;

    -- INICIALIZACIÓN DE ENTRADA EN ALMACÉN EN 0
    IF v_controla_stock = TRUE AND p_id_almacen_stock IS NOT NULL THEN
        INSERT INTO alm_producto_stock (
            id_almacen,
            id_producto,
            stock_actual,
            stock_minimo,
            stock_reservado,
            costo_promedio,
            id_usuario_creacion,
            id_usuario_modificacion
        )
        VALUES (
            p_id_almacen_stock,
            v_id,
            0,
            0,
            0,
            0,
            COALESCE(p_id_usuario_auditoria, 1),
            COALESCE(p_id_usuario_auditoria, 1) 
        )
        ON CONFLICT (id_almacen, id_producto) DO NOTHING;
    END IF;

    RETURN pro_obtener_producto(v_id, v_empresa);
END;
$function$;