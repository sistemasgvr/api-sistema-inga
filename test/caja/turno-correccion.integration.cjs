// Turno "En corrección": reabrir un turno cerrado, sus límites, compras, arqueo y recierre.
const assert = require('node:assert/strict');
const { crearBase, sembrar, abrirTurno, cerrarTurno, fechasLima } = require('../gastos-diarios/base-datos.cjs');

let checks = 0;
const eq = (a, b) => { assert.deepEqual(a, b); checks++; };
const match = (v, re) => { assert.match(String(v), re); checks++; };

(async () => {
  const db = await crearBase('correccion');
  try {
    // Las funciones viejas solo aportan las dependencias de caja y CxP.
    await db.instalar('test/gastos-diarios/fixtures/gdo-anterior.sql');
    const s = await sembrar(db);
    await db.instalar('database_sql/instalar_compras_diarias.sql');
    // El fixture no trae el arqueo ni el resumen; instalo las versiones vigentes.
    await db.instalar('database_sql/funciones/caja/turnos/caj_resumen_turno.sql');
    await db.instalar('database_sql/funciones/caja/arqueo/caj_guardar_arqueo.sql');
    for (const fn of ['caja/turnos/caj_abrir_turno', 'caja/turnos/caj_obtener_turno_abierto', 'caja/turnos/caj_obtener_turno_vigente',
      'pedidos/ven_turno_vigente_pedido', 'notificaciones/not_crear']) {
      await db.instalar(`database_sql/funciones/${fn}.sql`);
    }
    // El instalador se puede volver a ejecutar.
    await db.instalar('database_sql/instalar_turno_correccion.sql');
    await db.instalar('database_sql/instalar_turno_correccion.sql');
    const { ayer, anteayer } = await fechasLima(db);
    const reabrir = (id, motivo = 'Compra de gas olvidada', sucursal = s.sucursal) =>
      db.call('caj_reabrir_turno', [id, motivo, s.usuario, sucursal]);
    const historial = async (id) => (await db.call('caj_listar_reaperturas_turno', [id, s.sucursal])).registros;

    /* ---------------------- Task 1: reabrir con historial ---------------------- */

    // Turno de ayer: arqueo de 5 billetes de 100 y cierre declarado 500.
    const t = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: ayer });
    eq((await db.call('caj_guardar_arqueo', [t, JSON.stringify([{ denominacion: 100, cantidad: 5 }]), s.usuario])).error ?? null, null);
    await cerrarTurno(db, t, 500);
    const [cerrado] = await db.q('SELECT fecha_cierre, monto_cierre_sistema, monto_diferencia FROM caj_turno WHERE id = $1', [t]);

    // Un turno abierto no se reabre.
    const tAbierto = await abrirTurno(db, { caja: s.otraCaja, cajero: s.otroUsuario, desde: anteayer });
    eq((await reabrir(tAbierto)).error, 'Solo se puede reabrir un turno cerrado');
    // Motivo obligatorio.
    eq((await reabrir(t, '   ')).error, 'Indica el motivo de la reapertura');
    eq((await reabrir(t, null)).error, 'Indica el motivo de la reapertura');
    // Otra sucursal no lo ve; un id inexistente tampoco.
    eq((await reabrir(t, 'x', s.otraSucursal)).error, 'El turno no existe o fue anulado');
    eq((await reabrir(999999)).error, 'El turno no existe o fue anulado');

    const r = await reabrir(t);
    eq(r.error ?? null, null);
    eq([r.registro.id, r.registro.estado_turno, r.registro.estado_turno_nombre], [t, 3, 'En corrección']);
    match(r.registro.observacion, /Reabierto: Compra de gas olvidada$/);
    // Reabrir no toca el cierre: fecha y montos siguen hasta el recierre.
    const [reabierto] = await db.q('SELECT fecha_cierre, monto_cierre_sistema, monto_diferencia FROM caj_turno WHERE id = $1', [t]);
    eq(reabierto, cerrado);

    const h = await historial(t);
    eq(h.length, 1);
    eq(h[0].motivo, 'Compra de gas olvidada');
    eq(Number(h[0].monto_cierre_declarado_anterior), 500);
    eq(Number(h[0].monto_cierre_sistema_anterior), Number(cerrado.monto_cierre_sistema));
    eq(Number(h[0].monto_diferencia_anterior), Number(cerrado.monto_diferencia));
    eq(new Date(h[0].fecha_cierre_anterior).getTime(), new Date(cerrado.fecha_cierre).getTime());
    eq(h[0].nombre_usuario_reapertura, 'Ana Cajera');
    eq(h[0].arqueo_anterior.map((a) => [Number(a.denominacion), a.cantidad, Number(a.monto_subtotal)]), [[100, 5, 500]]);
    eq([h[0].fecha_recierre, h[0].monto_cierre_declarado_nuevo, h[0].nombre_usuario_recierre], [null, null, null]);
    // Ya está en corrección: no se reabre dos veces.
    eq((await reabrir(t)).error, 'Solo se puede reabrir un turno cerrado');

    // Un solo turno en corrección por caja.
    const t2 = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: anteayer });
    await cerrarTurno(db, t2, 0);
    eq((await reabrir(t2)).error, `La caja Caja 1 ya tiene el turno #${t} en corrección. Ciérralo antes de reabrir otro.`);
    eq((await db.q('SELECT estado_turno FROM caj_turno WHERE id = $1', [t2]))[0].estado_turno, 2);
    // El historial de otra sucursal no se ve.
    eq((await db.call('caj_listar_reaperturas_turno', [t, s.otraSucursal])).registros, []);

    // Catálogo y permiso.
    eq((await db.q(`SELECT o.codigo, o.nombre FROM gen_lista_opcion o JOIN gen_lista l ON l.id = o.id_lista
      WHERE l.codigo = 'TURNO_ESTADO' AND o.valor_entero = 3`)), [{ codigo: 'EN_CORRECCION', nombre: 'En corrección' }]);
    eq((await db.q(`SELECT r.codigo FROM auth_rol_permiso rp JOIN auth_rol r ON r.id = rp.id_rol
      JOIN auth_permiso p ON p.id = rp.id_permiso WHERE p.codigo = 'turnos.reabrir' AND rp.estado = 1`)).map((x) => x.codigo), ['ADMIN']);

    /* --------------- Task 2: el estado 3 no acepta nada más --------------- */

    // Hoy se abre un turno en la misma caja y con el mismo cajero que t:
    // el turno en corrección no ocupa ni la caja ni al cajero.
    const abierto = await db.call('caj_abrir_turno', [s.caja, s.usuario, 50, null, s.usuario, s.sucursal]);
    eq(abierto.error ?? null, null);
    const tHoy = Number(abierto.registro.id);
    eq(abierto.registro.estado_turno, 1);

    // Rechazos en estado 3: ventas, cobros, abonos, gastos, planilla y movimientos van al turno abierto.
    await db.call('cxp_registrar_cargo', [s.proveedor, 80, null, null, null, 'Deuda previa', s.usuario, s.empresa]);
    const gadCategoria = await db.insert('gad_categoria', { nombre: 'Servicios', id_empresa: s.empresa });
    const [{ id: trabajador }] = await db.q("SELECT id FROM pla_trabajador WHERE nombres = 'Ana'");
    const cuenta = async () => (await db.q(`SELECT
      (SELECT count(*) FROM caj_movimiento)::int AS mov, (SELECT count(*) FROM cxp_movimiento)::int AS cxp,
      (SELECT count(*) FROM gad_gasto)::int AS gad, (SELECT count(*) FROM pla_pago)::int AS pla`))[0];
    const antes = await cuenta();
    eq((await db.call('caj_registrar_movimiento', [t, 1, 10, 'Vuelto', null, s.usuario, s.sucursal])).error,
      'No se pueden registrar movimientos en un turno cerrado');
    eq((await db.call('cxp_registrar_abono', [s.proveedor, 10, 1, t, null, null, null, s.usuario, s.empresa])).error,
      'No se puede registrar el abono: el turno de caja ya está cerrado');
    eq((await db.call('gad_registrar_gasto', [gadCategoria, 'Luz', 10, null, 1, t, null, null, null, null, s.usuario, s.empresa])).error,
      'No se puede registrar el gasto: el turno de caja ya está cerrado');
    eq((await db.call('pla_registrar_pago', [trabajador, 10, null, 1, t, null, null, null, null, s.usuario, s.empresa])).error,
      'No se puede registrar el pago: el turno de caja ya está cerrado');
    eq(await cuenta(), antes);

    // Las ventas y la caja vigente siguen en el turno abierto, aunque se pida el turno en corrección.
    eq(Number(await db.call('ven_turno_vigente_pedido', [s.sucursal, t, s.usuario])), tHoy);
    eq(Number((await db.call('caj_obtener_turno_vigente', [s.usuario, s.sucursal])).registro.id), tHoy);
    eq(Number((await db.call('caj_obtener_turno_abierto', [s.usuario, s.sucursal])).registro.id), tHoy);

    // Listado: contador propio y filtro por estado 3; cuántas veces se reabrió.
    const lista = await db.call('caj_listar_turnos', [10, 0, null, null, null, null, null, s.sucursal]);
    eq(lista.resumen.en_correccion, 1);
    const soloCorreccion = await db.call('caj_listar_turnos', [10, 0, null, null, 3, null, null, s.sucursal]);
    eq(soloCorreccion.registros.map((x) => [Number(x.id), x.estado_turno_nombre, x.cantidad_reaperturas]), [[t, 'En corrección', 1]]);
    // Abiertos y en corrección van antes que los cerrados.
    eq(lista.registros.map((x) => x.estado_turno).filter((e, i, arr) => arr.indexOf(e) === i), [1, 3, 2]);
    eq((await db.call('caj_obtener_turno', [t, s.sucursal])).registro.cantidad_reaperturas, 1);
    eq((await db.call('caj_obtener_turno', [tHoy, s.sucursal])).registro.cantidad_reaperturas, 0);

    // Recordatorio diario del turno en corrección, una sola vez por día.
    await db.call('not_generar_recordatorios');
    await db.call('not_generar_recordatorios');
    eq((await db.q("SELECT mensaje, ruta FROM notificaciones WHERE canal = 'caja' AND id_referencia = $1", [t])),
      [{ mensaje: `Turno #${t} de Caja 1 sigue en corrección: ciérralo con su arqueo.`, ruta: `/caja/turnos?turno=${t}` }]);

    console.log(`turno en corrección: ${checks} comprobaciones`);
  } finally {
    await db.cerrar();
  }
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
