-- Turno "En corrección": reabrir un turno cerrado para registrar una compra
-- olvidada, ajustar el arqueo y volver a cerrarlo.
-- Ejecutar con psql desde esta carpeta, después de instalar_compras_diarias.sql.
-- Todo en una transacción. Se puede volver a ejecutar.
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/20261208_caj_turno_en_correccion.sql
\ir funciones/caja/turnos/caj_reabrir_turno.sql
\ir funciones/caja/turnos/caj_listar_reaperturas_turno.sql
\ir funciones/caja/turnos/caj_obtener_turno.sql
\ir funciones/caja/turnos/caj_listar_turnos.sql
\ir funciones/caja/turnos/caj_recalcular_cierre_turno.sql
\ir funciones/caja/turnos/caj_cerrar_turno.sql
\ir funciones/caja/arqueo/caj_guardar_arqueo.sql

-- El estado 3 no acepta ventas, cobros, abonos, gastos, planilla ni movimientos.
\ir funciones/caja/movimientos/caj_registrar_movimiento.sql
\ir funciones/caja/movimientos/caj_anular_movimiento.sql
\ir funciones/cuentas-por-cobrar/cxc_registrar_abono.sql
\ir funciones/cuentas-por-cobrar/cxc_anular_movimiento.sql
\ir funciones/cuentas-por-pagar/cxp_registrar_abono.sql
\ir funciones/cuentas-por-pagar/cxp_anular_movimiento.sql
\ir funciones/gastos-administrativos/gastos/gad_registrar_gasto.sql
\ir funciones/gastos-administrativos/gastos/gad_actualizar_gasto.sql
\ir funciones/gastos-administrativos/gastos/gad_anular_gasto.sql
\ir funciones/planilla/pagos/pla_registrar_pago.sql
\ir funciones/planilla/pagos/pla_anular_pago.sql
\ir funciones/ventas/ven_cambiar_medio_pago.sql
\ir funciones/ventas/ven_listar_ventas.sql
\ir funciones/notificaciones/not_generar_recordatorios.sql
COMMIT;
