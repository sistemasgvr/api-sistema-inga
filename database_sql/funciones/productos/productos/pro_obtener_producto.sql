DROP FUNCTION IF EXISTS pro_obtener_producto(p_id BIGINT, p_id_empresa BIGINT);
--SIN SUBIR A PRODUCCION

CREATE OR REPLACE FUNCTION pro_obtener_producto(p_id BIGINT, p_id_empresa BIGINT DEFAULT NULL)
RETURNS JSON
LANGUAGE plpgsql
AS $function$
DECLARE
    v_registro JSON;
BEGIN
    SET TIME ZONE 'America/Lima';

    SELECT row_to_json(t) INTO v_registro
    FROM (
        SELECT
            p.id,
            p.id_subcategoria,
            sc.nombre AS nombre_subcategoria,
            p.id_categoria,
            c.nombre AS nombre_categoria,
            p.id_unidad_medida,
            um.simbolo AS simbolo,
            um.simbolo AS simbolo,
            p.id_estacion,
            e.nombre AS nombre_estacion,
            p.id_almacen_stock,
            a.nombre AS nombre_almacen,
            p.nombre,
            p.descripcion,
            p.tipo_producto,
            tp.nombre AS nombre_tipo_producto,
            tp.permite_venta,
            tp.requiere_receta,
            tp.requiere_estacion,
            tp.permite_stock_inicial,
            p.precio_venta,
            p.costo_receta_calculado,
            pro_costo_unitario_insumo(p.id) AS costo_unitario,
            p.afecto_igv,
            p.controla_stock,
            p.disponible_venta,
            p.tiempo_prep_min,
            p.imagen_url,
            p.estado,
            p.fecha_creacion,
            p.fecha_modificacion,
            p.id_usuario_creacion,
            uc.nombres AS nombre_usuario_creacion,
            p.id_usuario_modificacion,
            umod.nombres AS nombre_usuario_modificacion
        FROM pro_producto p
        LEFT JOIN pro_tipo_producto tp ON tp.id = p.tipo_producto
        LEFT JOIN pro_subcategoria sc ON p.id_subcategoria = sc.id
        LEFT JOIN pro_categoria c ON c.id = p.id_categoria
        LEFT JOIN pro_unidad_medida um ON p.id_unidad_medida = um.id
        LEFT JOIN gen_estacion e ON p.id_estacion = e.id
        LEFT JOIN gen_almacen a ON p.id_almacen_stock = a.id
        LEFT JOIN auth_usuario_datos uc ON p.id_usuario_creacion = uc.id
        LEFT JOIN auth_usuario_datos umod ON p.id_usuario_modificacion = umod.id
        WHERE p.id = p_id
          AND (p_id_empresa IS NULL OR p.id_empresa = p_id_empresa)
    ) t;

    RETURN json_build_object('registro', v_registro);
END;
$function$;
