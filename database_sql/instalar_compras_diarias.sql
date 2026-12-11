-- Compras por comprobante: migración de gastos diarios y funciones nuevas.
-- Ejecutar con psql desde esta carpeta. Todo en una transacción: si la
-- verificación final encuentra una diferencia, no se aplica nada.
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/12_gdo_compras_inventario.sql
\ir migraciones/20261206_gdo_turno_por_linea.sql
\ir migraciones/20261207_gdo_compras_por_comprobante.sql
\ir funciones/gastos-diarios/compras/gdo_turnos_candidatos.sql
\ir funciones/gastos-diarios/compras/gdo_recalcular_total_compra.sql
\ir funciones/gastos-diarios/compras/gdo_obtener_compra.sql
\ir funciones/gastos-diarios/compras/gdo_registrar_compra.sql
\ir funciones/gastos-diarios/compras/gdo_anular_compra.sql
\ir funciones/gastos-diarios/compras/gdo_listar_compras.sql
\ir funciones/gastos-diarios/gastos/gdo_listar_dias.sql
\ir funciones/gastos-diarios/gastos/gdo_reporte_dia.sql
\ir funciones/reportes/rep_gastos_diarios_por_dia.sql
\ir funciones/reportes/rep_gastos_diarios_por_item.sql
\ir funciones/caja/turnos/caj_movimientos_externos.sql
\ir seeds/permisos/07_gastos_diarios.sql

-- Funciones por línea retiradas (todas sus firmas): las reemplazan
-- gdo_registrar_compra, gdo_anular_compra, gdo_listar_compras y gdo_recalcular_total_compra.
DO $mig$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::REGPROCEDURE AS firma
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = current_schema()
          AND p.proname IN ('gdo_abrir_dia', 'gdo_agregar_linea', 'gdo_anular_linea',
                            'gdo_obtener_dia', 'gdo_recalcular_totales_dia')
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.firma;
    END LOOP;
END $mig$;

\ir migraciones/20261207_gdo_compras_verificar.sql
COMMIT;
