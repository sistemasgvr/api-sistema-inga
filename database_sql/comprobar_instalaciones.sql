-- Qué instaladores faltan en la base, en el orden en que se ejecutan.
-- Solo lectura: no cambia nada. Ejecutar con psql desde esta carpeta.
\set ON_ERROR_STOP on
\pset footer off
BEGIN READ ONLY;
SELECT instalador, CASE WHEN listo THEN 'ya está' ELSE 'FALTA' END AS estado
FROM (VALUES
    (1, 'instalar_personal.sql (ingreso con PIN)',
        to_regproc('auth_obtener_usuario_por_pin') IS NOT NULL),
    (2, 'instalar_tipos_producto.sql',
        to_regproc('pro_eliminar_tipo_producto') IS NOT NULL),
    (3, 'instalar_subcategoria_opcional.sql',
        EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema()
                AND table_name = 'pro_producto' AND column_name = 'id_categoria')),
    (4, 'instalar_compras_diarias.sql',
        EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = current_schema()
                AND table_name = 'gdo_gasto_dia' AND column_name = 'forma_pago')
        AND to_regproc('gdo_registrar_compra') IS NOT NULL),
    (5, 'instalar_turno_correccion.sql',
        to_regclass('caj_turno_reapertura') IS NOT NULL AND to_regproc('caj_reabrir_turno') IS NOT NULL),
    (6, 'instalar_cuentas_bancarias.sql',
        EXISTS (SELECT 1 FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
                WHERE l.codigo = 'MEDIO_PAGO' AND o.valor_entero = 5)
        AND to_regclass('gen_cuenta_bancaria_movimiento') IS NOT NULL)
) v(orden, instalador, listo)
ORDER BY orden;
COMMIT;
