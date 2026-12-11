-- Cuentas bancarias: transferencia como medio de pago, cuentas y movimientos.
-- Ejecutar con psql desde esta carpeta, después de instalar_turno_correccion.sql.
-- Todo en una transacción. Se puede volver a ejecutar. 
\set ON_ERROR_STOP on
BEGIN;
\ir migraciones/20261210_cuentas_bancarias.sql

-- Transferencia (5) en los módulos que usan medio de pago.
\ir funciones/ventas/ven_cambiar_medio_pago.sql
\ir funciones/cuentas-por-cobrar/cxc_registrar_abono.sql
\ir funciones/cuentas-por-cobrar/cxc_anular_movimiento.sql
\ir funciones/cuentas-por-cobrar/cxc_obtener_movimiento.sql
\ir funciones/cuentas-por-cobrar/cxc_obtener_estado_cuenta.sql
\ir funciones/cuentas-por-pagar/cxp_registrar_abono.sql
\ir funciones/gastos-administrativos/gastos/gad_registrar_gasto.sql
\ir funciones/gastos-administrativos/gastos/gad_actualizar_gasto.sql
\ir funciones/gastos-administrativos/gastos/gad_listar_gastos.sql
\ir funciones/gastos-administrativos/gastos/gad_reporte_mensual.sql
\ir funciones/planilla/pagos/pla_registrar_pago.sql
\ir funciones/planilla/pagos/pla_listar_pagos.sql
\ir funciones/planilla/pagos/pla_reporte_periodo.sql
\ir funciones/gastos-diarios/compras/gdo_registrar_compra.sql
\ir funciones/gastos-diarios/compras/gdo_obtener_compra.sql
\ir funciones/gastos-diarios/compras/gdo_listar_compras.sql
\ir funciones/gastos-diarios/gastos/gdo_listar_dias.sql
\ir funciones/gastos-diarios/gastos/gdo_reporte_dia.sql
\ir funciones/reportes/rep_gastos_diarios_por_dia.sql
\ir funciones/caja/turnos/caj_movimientos_externos.sql
\ir funciones/caja/turnos/caj_calcular_totales_turno.sql
\ir funciones/caja/turnos/caj_resumen_turno.sql

-- Cuentas bancarias.
\ir funciones/cuentas-bancarias/ban_calcular_saldo.sql
\ir funciones/cuentas-bancarias/ban_cuenta_de_medio.sql
\ir funciones/cuentas-bancarias/ban_obtener_cuenta.sql
\ir funciones/cuentas-bancarias/ban_listar_cuentas.sql
\ir funciones/cuentas-bancarias/ban_guardar_cuenta.sql
\ir funciones/cuentas-bancarias/ban_desactivar_cuenta.sql
\ir funciones/cuentas-bancarias/ban_listar_movimientos.sql
\ir funciones/cuentas-bancarias/ban_registrar_movimiento_manual.sql
\ir funciones/cuentas-bancarias/ban_anular_movimiento_manual.sql
\ir funciones/cuentas-bancarias/ban_sincronizar_movimiento.sql
\ir funciones/cuentas-bancarias/ban_triggers.sql
\ir seeds/permisos/15_cuentas_bancarias.sql
COMMIT;
