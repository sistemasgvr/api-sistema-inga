-- Instala estructura y funciones; no migra ni elimina los tipos existentes.
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/08_tipos_producto_estructura.sql
\ir funciones/productos/tipos-producto/pro_listar_tipos_producto.sql
\ir funciones/productos/tipos-producto/pro_crear_tipo_producto.sql
\ir funciones/productos/tipos-producto/pro_actualizar_tipo_producto.sql
\ir funciones/productos/tipos-producto/pro_impacto_tipo_producto.sql
\ir migraciones/20261204_tipos_producto_baja.sql
\ir funciones/productos/tipos-producto/pro_eliminar_tipo_producto.sql
\ir funciones/productos/tipos-producto/pro_renombrar_tipo_producto.sql
\ir funciones/productos/productos/pro_activar_producto.sql
\ir funciones/productos/productos-recetas-insumos/pro_costo_unitario_insumo.sql
\ir funciones/productos/productos/pro_obtener_producto.sql
\ir funciones/productos/productos/pro_listar_productos.sql
\ir funciones/productos/productos/pro_crear_producto.sql
\ir funciones/productos/productos/pro_actualizar_producto.sql
\ir funciones/productos/productos/pro_crear_producto_stock.sql
\ir funciones/productos/productos/pro_toggle_disponibilidad_producto.sql
\ir funciones/inventario/alm_confirmar.sql
\ir funciones/productos/productos-recetas-insumos/pro_receta_vigente.sql
\ir funciones/productos/productos-recetas-insumos/pro_explotar_receta.sql
\ir funciones/pedidos/ven_consumos_item.sql
COMMIT;
