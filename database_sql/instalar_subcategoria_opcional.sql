-- Subcategoría opcional en productos: el producto guarda su categoría.
-- psql: \i instalar_subcategoria_opcional.sql  (en otro editor, ejecutar en este orden).
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/20261205_producto_categoria.sql
\ir funciones/productos/productos/pro_obtener_producto.sql
\ir funciones/productos/productos/pro_listar_productos.sql
\ir funciones/productos/productos/pro_crear_producto.sql
\ir funciones/productos/productos/pro_crear_producto_stock.sql
\ir funciones/productos/productos/pro_actualizar_producto.sql
\ir funciones/productos/productos-recetas-insumos/pro_listar_insumos_procesados.sql
\ir funciones/productos/categoria-producto/pro_eliminar_categoria.sql
\ir funciones/reportes/rep_productos_vendidos.sql
COMMIT;
