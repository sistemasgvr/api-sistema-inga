// Compras por comprobante: registrar, turnos candidatos y anular.
const assert = require('node:assert/strict');
const { crearBase, sembrar, abrirTurno, cerrarTurno, fechasLima, registrar } = require('./base-datos.cjs');

let checks = 0;
const eq = (a, b) => { assert.deepEqual(a, b); checks++; };
const match = (v, re) => { assert.match(String(v), re); checks++; };

(async () => {
  const db = await crearBase('compras');
  try {
    // Las funciones viejas solo aportan las dependencias de caja y CxP.
    await db.instalar('test/gastos-diarios/fixtures/gdo-anterior.sql');
    const s = await sembrar(db);
    await db.instalar('database_sql/instalar_compras_diarias.sql');
    const { hoy, ayer, manana } = await fechasLima(db);
    const reg = (cab, items, usuario) => registrar(db, s, cab, items, usuario);
    const stock = async (p = s.producto, a = s.almacen) =>
      Number((await db.q('SELECT stock_actual FROM alm_producto_stock WHERE id_producto = $1 AND id_almacen = $2', [p, a]))[0]?.stock_actual ?? 0);
    const cuenta = async (tabla, where = 'TRUE') => (await db.q(`SELECT count(*)::int n FROM ${tabla} WHERE ${where}`))[0].n;
    const ddmm = (f) => `${f.slice(8, 10)}/${f.slice(5, 7)}`;
    const ddmmyyyy = (f) => `${f.slice(8, 10)}/${f.slice(5, 7)}/${f.slice(0, 4)}`;
    const item = [{ id_insumo: s.insumo, cantidad: 1, importe: 5 }];
    const sinComp = (extra = {}) => ({ fecha_compra: hoy, tipo_comprobante: 3, forma_pago: 2, ...extra });

    // Turno de ayer cerrado; turno de hoy abierto.
    const tAyer = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: ayer });
    await cerrarTurno(db, tAyer, 100);
    const tHoy = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: hoy });

    // Efectivo con turno abierto hoy, boleta, 2 ítems mezclados.
    const r = await reg({ fecha_compra: hoy, tipo_comprobante: 1, serie: ' b001 ', numero: ' 123 ', forma_pago: 1, observacion: ' mercado ' },
      [{ id_producto: s.producto, id_almacen: s.almacen, cantidad: 25, importe: 87.5 },
        { id_insumo: s.insumo, id_unidad_medida: s.kg, cantidad: 1, importe: 52 }]);
    eq(r.error, null);
    eq(r.registro.comprobante, 'B001-123');
    eq([r.registro.serie, r.registro.numero, r.registro.tipo_comprobante, r.registro.tipo_comprobante_nombre], ['B001', '123', 1, 'Boleta']);
    eq([r.registro.forma_pago, r.registro.forma_pago_nombre, r.registro.observacion], [1, 'Efectivo', 'mercado']);
    eq(Number(r.registro.total), 139.5);
    eq(r.registro.fecha_compra, hoy);
    eq([r.registro.id_turno, r.registro.nombre_caja, r.registro.estado_turno], [tHoy, 'Caja 1', 1]);
    eq(r.registro.cantidad_items, 2);
    eq(r.registro.items.map((i) => i.tipo_item), ['inventario', 'insumo']);
    eq(r.registro.items.map((i) => i.nombre_item), ['Pollo', 'Tomate']);
    eq(Number(r.registro.items[0].costo_unitario), 3.5);
    eq(Number(r.registro.items[0].importe), 87.5);
    eq(r.registro.items[1].simbolo_unidad, 'kg');
    eq(r.registro.nombre_usuario_creacion, 'Ana Cajera');
    eq(await stock(), 25);
    eq((await db.q(`SELECT documento_id::bigint id FROM alm_movimiento WHERE documento_tipo = 'gdo_gasto_dia'`)).map((m) => Number(m.id)),
      [r.registro.id]);
    eq((await db.q('SELECT id_alm_movimiento IS NOT NULL m FROM gdo_gasto_detalle WHERE id_gasto_dia = $1 ORDER BY id', [r.registro.id]))
      .map((x) => x.m), [true, false]);
    eq(Number((await db.q('SELECT precio_referencial FROM gdo_insumo WHERE id = $1', [s.insumo]))[0].precio_referencial), 52);

    // Lectura con filtro de empresa y sucursal.
    eq((await db.call('gdo_obtener_compra', [r.registro.id, s.empresa, s.sucursal])).registro.id, r.registro.id);
    eq((await db.call('gdo_obtener_compra', [r.registro.id, s.otraEmpresa, null])).registro, null);
    eq((await db.call('gdo_obtener_compra', [r.registro.id, null, s.otraSucursal])).registro, null);

    // Importe no divisible: el total es el importe; el costo unitario va con 4 decimales.
    // Sin almacén: usa el habitual del producto. Yape hoy con turno: queda en el turno.
    const r2 = await reg(sinComp(), [{ id_producto: s.producto, cantidad: 3, importe: 10 }]);
    eq(r2.error, null);
    eq([Number(r2.registro.total), Number(r2.registro.items[0].costo_unitario)], [10, 3.3333]);
    eq([r2.registro.comprobante, r2.registro.id_turno, r2.registro.items[0].id_almacen], ['Sin comprobante', tHoy, s.almacen]);
    eq((await db.q(`SELECT d.costo_unitario::text c FROM alm_movimiento_detalle d JOIN alm_movimiento m ON m.id = d.id_movimiento
         WHERE m.documento_tipo = 'gdo_gasto_dia' AND m.documento_id = $1`, [r2.registro.id])).map((x) => x.c), ['3.3333']);

    // Insumo: el precio referencial es el costo unitario redondeado a 2.
    eq((await reg(sinComp(), [{ id_insumo: s.insumo, cantidad: 3, importe: 10 }])).error, null);
    eq((await db.q('SELECT precio_referencial::text p FROM gdo_insumo WHERE id = $1', [s.insumo]))[0].p, '3.33');

    // Producto repetido: dos filas del mismo producto en un solo movimiento.
    const st0 = await stock();
    const r3 = await reg(sinComp({ forma_pago: 1 }), [{ id_producto: s.producto, cantidad: 2, importe: 7 }, { id_producto: s.producto, cantidad: 3, importe: 10.5 }]);
    eq(r3.error, null);
    eq(await stock(), st0 + 5);
    eq(await cuenta('alm_movimiento', `documento_tipo = 'gdo_gasto_dia' AND documento_id = ${r3.registro.id}`), 1);

    // Duplicado normalizado por proveedor.
    const cabProv = { fecha_compra: hoy, tipo_comprobante: 1, serie: ' b002 ', numero: '123', forma_pago: 2, id_proveedor: s.proveedor };
    eq((await reg(cabProv, item)).error, null);
    const dup = await reg({ ...cabProv, serie: 'B 002' }, item);
    match(dup.error, /ya está registrado para este proveedor/);
    match(dup.error, new RegExp(`compra del ${ddmmyyyy(hoy)}`));
    eq((await reg({ ...cabProv, tipo_comprobante: 2 }, item)).error, null); // factura con la misma numeración
    eq((await reg({ ...cabProv, id_proveedor: s.otroProveedor }, item)).error, null);
    // Sin proveedor: duplicado solo dentro de la misma sucursal.
    match((await reg({ fecha_compra: hoy, tipo_comprobante: 1, serie: 'B001', numero: '123', forma_pago: 2 }, item)).error,
      /ya está registrado para esta sucursal/);
    const otraSuc = await db.call('gdo_registrar_compra', [
      JSON.stringify({ fecha_compra: hoy, tipo_comprobante: 1, serie: 'B001', numero: '123', forma_pago: 2 }), JSON.stringify(item), s.usuario, s.otraSucursal]);
    eq([otraSuc.error, otraSuc.registro.id_turno], [null, null]);
    // Sin comprobante no se valida duplicado.
    eq((await reg(sinComp({ serie: 'X1', numero: '1' }), item)).error, null);
    eq((await reg(sinComp({ serie: 'X1', numero: '1' }), item)).error, null);

    // Crédito.
    match((await reg({ fecha_compra: hoy, tipo_comprobante: 2, serie: 'F001', numero: '9', forma_pago: 3 }, item)).error, /proveedor/);
    const saldo0 = Number(await db.call('cxp_calcular_saldo_proveedor', [s.proveedor]));
    const rc = await reg({ fecha_compra: ayer, tipo_comprobante: 2, serie: 'f001', numero: '9', forma_pago: 3, id_proveedor: s.proveedor, id_turno: tHoy },
      [{ id_insumo: s.insumo, cantidad: 2, importe: 30 }, { id_producto: s.producto, cantidad: 1, importe: 20 }]);
    eq(rc.error, null);
    eq([rc.registro.id_turno, rc.registro.nombre_proveedor, rc.registro.forma_pago_nombre], [null, 'Mercado Mayorista', 'Crédito']);
    const cx = await db.q(`SELECT id, tipo_movimiento, monto::text, num_comprobante, fecha_movimiento::text f, id_gasto_diario, observacion
                           FROM cxp_movimiento WHERE id_gasto_diario = $1`, [rc.registro.id]);
    eq(cx.map((m) => [m.tipo_movimiento, m.monto, m.num_comprobante, m.f, Number(m.id_gasto_diario), m.observacion]),
      [[1, '50.00', 'F001-9', ayer, rc.registro.id, 'Compra: Mercado Mayorista (2 ítems)']]);
    eq(rc.registro.id_cxp_movimiento, Number(cx[0].id));
    eq(Number(await db.call('cxp_calcular_saldo_proveedor', [s.proveedor])), saldo0 + 50);
    // Proveedor de otra empresa o que no es proveedor.
    match((await reg({ ...sinComp({ forma_pago: 3 }), id_proveedor: s.proveedorOtraEmpresa }, item)).error, /proveedor/);
    match((await reg(sinComp({ id_proveedor: s.noProveedor }), item)).error, /proveedor/);

    // Yape sin turno que cubra la fecha: se registra sin turno.
    const ry = await reg(sinComp({ fecha_compra: ayer }), item);
    eq([ry.error, ry.registro.id_turno], [null, null]);
    // Efectivo con fecha de ayer y el turno de ayer cerrado.
    eq((await reg(sinComp({ fecha_compra: ayer, forma_pago: 1 }), item)).error,
      `No hay un turno abierto que cubra el ${ddmm(ayer)}. Reabre ese turno en corrección o registra la compra con Yape o a crédito.`);

    // Validaciones de cabecera e ítems.
    match((await reg(sinComp({ fecha_compra: manana }), item)).error, /futur/);
    match((await reg({ tipo_comprobante: 3, forma_pago: 2 }, item)).error, /fecha/);
    match((await reg(sinComp({ fecha_compra: 'ayer' }), item)).error, /fecha/);
    match((await reg({ fecha_compra: hoy, tipo_comprobante: 1, serie: 'B003', forma_pago: 2 }, item)).error, /serie y el número/);
    match((await reg({ fecha_compra: hoy, tipo_comprobante: 2, serie: ' ', numero: '1', forma_pago: 2 }, item)).error, /serie y el número/);
    match((await reg(sinComp({ tipo_comprobante: 4 }), item)).error, /comprobante/);
    match((await reg(sinComp({ forma_pago: 6 }), item)).error, /forma de pago/);
    match((await reg(sinComp(), [])).error, /al menos un ítem/);
    match((await reg(sinComp(), [{ id_insumo: s.insumo, cantidad: 1, importe: 0 }])).error, /Ítem 1: .*importe/);
    match((await reg(sinComp(), [item[0], { id_insumo: s.insumo, cantidad: 0, importe: 5 }])).error, /Ítem 2: .*cantidad/);
    match((await reg(sinComp(), [{ id_insumo: s.insumo, cantidad: 'x', importe: 5 }])).error, /cantidad/);
    match((await reg(sinComp(), [{ id_producto: s.productoSinStock, cantidad: 1, importe: 5 }])).error, /no controla stock/);
    match((await reg(sinComp(), [{ id_insumo: s.insumo, id_producto: s.producto, cantidad: 1, importe: 1 }])).error, /no ambos/);
    match((await reg(sinComp(), [{ cantidad: 1, importe: 1 }])).error, /no ambos/);
    const inactivo = await db.insert('gdo_insumo', { id_categoria: s.categoria, nombre: 'Viejo', id_empresa: s.empresa, estado: 0 });
    match((await reg(sinComp(), [{ id_insumo: inactivo, cantidad: 1, importe: 5 }])).error, /insumo .*inactivo/);
    const almacenOtra = await db.insert('gen_almacen', { id_sucursal: s.otraSucursal, nombre: 'Crudos S2', tipo_almacen: 1 });
    match((await reg(sinComp(), [{ id_producto: s.producto, id_almacen: almacenOtra, cantidad: 1, importe: 5 }])).error, /almacén/);
    match((await reg(sinComp(), [{ id_insumo: s.insumo, id_unidad_medida: 999999, cantidad: 1, importe: 5 }])).error, /unidad/);

    // Turno enviado que no es candidato.
    match((await reg(sinComp({ forma_pago: 1, id_turno: tAyer }), item)).error, /turno/);
    const cajaS2 = await db.insert('caj_caja', { id_sucursal: s.otraSucursal, nombre: 'Caja S2' });
    const tS2 = await abrirTurno(db, { caja: cajaS2, cajero: s.usuario, desde: hoy });
    match((await reg(sinComp({ forma_pago: 1, id_turno: tS2 }), item)).error, /turno/);

    // Candidatos: dos turnos abiertos (dos cajas, usuarios distintos).
    const tOtro = await abrirTurno(db, { caja: s.otraCaja, cajero: s.otroUsuario, desde: hoy });
    const cand = (await db.call('gdo_turnos_candidatos', [hoy, s.sucursal, s.usuario])).registros;
    eq(cand.map((c) => c.id_turno).sort(), [tHoy, tOtro].sort());
    eq(cand.filter((c) => c.preseleccionado).map((c) => c.id_turno), [tHoy]);
    eq(cand.find((c) => c.id_turno === tOtro).nombre_cajero, 'Beto Cajero');
    eq(cand.find((c) => c.id_turno === tOtro).nombre_caja, 'Caja 2');
    eq((await db.call('gdo_turnos_candidatos', [hoy, s.sucursal, s.otroUsuario])).registros
      .filter((c) => c.preseleccionado).map((c) => c.id_turno), [tOtro]);
    eq((await db.call('gdo_turnos_candidatos', [ayer, s.sucursal, s.usuario])).registros, []);
    eq((await reg(sinComp({ forma_pago: 1 }), item, s.otroUsuario)).registro.id_turno, tOtro);
    const cTurnoOtro = (await reg(sinComp({ forma_pago: 1, id_turno: tOtro }), item)).registro;
    eq(cTurnoOtro.id_turno, tOtro);

    // Atomicidad: si la deuda falla al escribir, no queda compra, ni ítems, ni stock, ni movimiento.
    const antes = [await cuenta('gdo_gasto_dia'), await cuenta('gdo_gasto_detalle'), await cuenta('alm_movimiento'), await cuenta('cxp_movimiento'), await stock()];
    await db.q(`CREATE FUNCTION test_falla_cxp() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'falla simulada'; END $$;
                CREATE TRIGGER test_falla_cxp BEFORE INSERT ON cxp_movimiento FOR EACH ROW EXECUTE FUNCTION test_falla_cxp();`);
    const bad = await reg({ fecha_compra: hoy, tipo_comprobante: 3, forma_pago: 3, id_proveedor: s.proveedor },
      [{ id_producto: s.producto, cantidad: 4, importe: 14 }, { id_insumo: s.insumo, cantidad: 1, importe: 5 }]);
    match(bad.error, /^No se pudo registrar la compra: .*falla simulada/);
    eq(bad.registro, null);
    await db.q('DROP TRIGGER test_falla_cxp ON cxp_movimiento; DROP FUNCTION test_falla_cxp();');
    eq([await cuenta('gdo_gasto_dia'), await cuenta('gdo_gasto_detalle'), await cuenta('alm_movimiento'), await cuenta('cxp_movimiento'), await stock()], antes);

    // ---------------- Anular ----------------
    const anular = (id, motivo = 'error', sucursal = s.sucursal) => db.call('gdo_anular_compra', [id, motivo, s.usuario, sucursal]);
    const saldo = async (p) => Number(await db.call('cxp_calcular_saldo_proveedor', [p]));
    const motivos = async (idCompra) => (await db.q(
      `SELECT o.codigo FROM alm_movimiento m JOIN gen_lista_opcion o ON o.id = m.id_motivo_movimiento
       WHERE m.documento_tipo = 'gdo_gasto_dia' AND m.documento_id = $1 ORDER BY m.id`, [idCompra])).map((x) => x.codigo);

    // Efectivo en turno abierto con producto: todo vuelve.
    const stA = await stock();
    const ca = (await reg(sinComp({ forma_pago: 1, observacion: 'compra a anular' }),
      [{ id_producto: s.producto, cantidad: 4, importe: 14 }, { id_insumo: s.insumo, cantidad: 1, importe: 5 }])).registro;
    eq(await stock(), stA + 4);
    const an = await anular(ca.id, ' se duplicó ');
    eq(an.error, null);
    eq([an.registro.estado, an.registro.items.map((i) => i.estado), Number(an.registro.total)], [0, [0, 0], 19]);
    eq(an.registro.observacion, 'compra a anular | ANULADA: se duplicó');
    eq(await stock(), stA);
    eq(await motivos(ca.id), ['COMPRA', 'ANULACION_COMPRA']);
    // Sin motivo; ya anulada; de otra sucursal.
    const cb = (await reg(sinComp(), item)).registro;
    eq((await anular(cb.id, '  ')).registro.observacion, 'ANULADA: sin motivo indicado');
    match((await anular(cb.id)).error, /no existe o ya fue anulada/);
    match((await anular(otraSuc.registro.id)).error, /no existe o ya fue anulada/);

    // Efectivo con su turno cerrado: bloqueado y nada cambia.
    await cerrarTurno(db, tOtro, 0);
    const bloq = await anular(cTurnoOtro.id);
    match(bloq.error, /turno de caja ya está cerrado/);
    match(bloq.error, /Reabre el turno en corrección/);
    eq((await db.call('gdo_obtener_compra', [cTurnoOtro.id])).registro.estado, 1);

    // Crédito: el cargo se revierte y el saldo vuelve.
    const saldoOtro = await saldo(s.otroProveedor);
    const cc = (await reg({ fecha_compra: hoy, tipo_comprobante: 3, forma_pago: 3, id_proveedor: s.otroProveedor }, item)).registro;
    eq(await saldo(s.otroProveedor), saldoOtro + 5);
    eq((await anular(cc.id)).error, null);
    eq(await saldo(s.otroProveedor), saldoOtro);
    eq((await db.q('SELECT estado FROM cxp_movimiento WHERE id = $1', [cc.id_cxp_movimiento]))[0].estado, 0);

    // Anulación atómica: crédito con producto y un abono posterior del proveedor.
    const cd = (await reg({ fecha_compra: hoy, tipo_comprobante: 3, forma_pago: 3, id_proveedor: s.otroProveedor },
      [{ id_producto: s.producto, cantidad: 2, importe: 8 }])).registro;
    await db.q(`INSERT INTO cxp_movimiento (id_persona, tipo_movimiento, monto, saldo_resultante, medio_pago, fecha_movimiento, anio, mes, semana)
                VALUES ($1, 2, 3, $2, 2, $3::date, EXTRACT(YEAR FROM $3::date), EXTRACT(MONTH FROM $3::date), EXTRACT(WEEK FROM $3::date))`,
    [s.otroProveedor, (await saldo(s.otroProveedor)) - 3, hoy]);
    const antesD = [await stock(), await saldo(s.otroProveedor), await cuenta('alm_movimiento')];
    const ed = await anular(cd.id);
    match(ed.error, /último movimiento del proveedor/);
    eq([await stock(), await saldo(s.otroProveedor), await cuenta('alm_movimiento')], antesD);
    eq((await db.q('SELECT array_agg(estado ORDER BY id) e FROM gdo_gasto_detalle WHERE id_gasto_dia = $1', [cd.id]))[0].e, [1]);
    eq((await db.call('gdo_obtener_compra', [cd.id])).registro.estado, 1);

    // Stock ya consumido: no se puede anular.
    const ce = (await reg(sinComp(), [{ id_producto: s.producto, cantidad: 2, importe: 8 }])).registro;
    await db.q(`SELECT alm_aplicar('TEST-SAL-1', 'SALIDA', 'CONSUMO_COCINA', NULL, NULL, $1::jsonb, $2)`,
      [JSON.stringify([{ id_producto: s.producto, id_almacen: s.almacen, id_unidad_medida: s.kg, cantidad: await stock(), signo: -1 }]), s.usuario]);
    const ec = await anular(ce.id);
    match(ec.error, /ya se usó/);
    eq((await db.call('gdo_obtener_compra', [ce.id])).registro.estado, 1);

    // ---------------- Lecturas, reportes y arqueo desde la cabecera ----------------
    const { anteayer } = await fechasLima(db);
    const externos = async (t) => (await db.q(
      `SELECT id, tipo_movimiento, medio_pago, monto::text, motivo FROM caj_movimientos_externos($1) WHERE origen = 'COMPRA_DIA' ORDER BY id`, [t]))
      .map((x) => [Number(x.id), x.tipo_movimiento, x.medio_pago, x.monto, x.motivo]);
    const totalesTurno = async (t) => db.call('caj_calcular_totales_turno', [t]);

    // Arqueo del turno de hoy: un egreso por compra al contado vigente; la anulada ya no sale.
    const contadoHoy = await db.q(`SELECT id, forma_pago, total_general::text t FROM gdo_gasto_dia
                                   WHERE id_turno = $1 AND estado = 1 ORDER BY id`, [tHoy]);
    eq((await externos(tHoy)).map((x) => [x[0], x[2], x[3]]), contadoHoy.map((x) => [Number(x.id), x.forma_pago, x.t]));
    eq((await externos(tHoy)).some((x) => x[0] === ca.id), false);
    eq((await externos(tHoy)).find((x) => x[0] === r.registro.id), [r.registro.id, 2, 1, '139.50', 'Compra B001-123']);
    eq(Number((await totalesTurno(tHoy)).pagos_efectivo),
      contadoHoy.filter((x) => x.forma_pago === 1).reduce((a, x) => a + Number(x.t), 0));

    // Día limpio (anteayer) en un turno abierto desde ese día.
    const tAnte = await abrirTurno(db, { caja: s.otraCaja, cajero: s.otroUsuario, desde: anteayer, apertura: 200 });
    const cA = (await reg({ fecha_compra: anteayer, tipo_comprobante: 1, serie: 'B001', numero: '777', forma_pago: 1, id_proveedor: s.proveedor },
      [{ id_producto: s.producto, cantidad: 25, importe: 87.5 }, { id_insumo: s.insumo, cantidad: 1, importe: 52 }])).registro;
    eq(cA.id_turno, tAnte);
    const cB = (await reg({ fecha_compra: anteayer, tipo_comprobante: 2, serie: 'F001', numero: '55', forma_pago: 3, id_proveedor: s.proveedor },
      [{ id_insumo: s.insumo, cantidad: 2, importe: 80 }])).registro;
    const cC = (await reg({ fecha_compra: anteayer, tipo_comprobante: 3, forma_pago: 2 }, item)).registro;
    eq(await externos(tAnte), [
      [cA.id, 2, 1, '139.50', 'Compra B001-777 · Mercado Mayorista'],
      [cC.id, 2, 2, '5.00', 'Compra sin comprobante'],
    ]);
    eq(Number((await totalesTurno(tAnte)).pagos_yape), 5);
    eq((await anular(cC.id)).error, null);
    eq((await externos(tAnte)).map((x) => x[0]), [cA.id]);
    eq([Number((await totalesTurno(tAnte)).pagos_efectivo), Number((await totalesTurno(tAnte)).pagos_yape),
      Number((await totalesTurno(tAnte)).efectivo_esperado)], [139.5, 0, 60.5]);

    // gdo_listar_compras: vigentes, con ítems, más recientes primero, y totales del día.
    const lc = (await db.call('gdo_listar_compras', [anteayer, s.sucursal, s.empresa])).registro;
    eq(lc.fecha, anteayer);
    eq(lc.compras.map((c) => c.id), [cB.id, cA.id]);
    eq(lc.compras[1].items.length, 2);
    eq(Object.fromEntries(Object.entries(lc.totales).map(([k, v]) => [k, Number(v)])),
      { total_efectivo: 139.5, total_yape: 0, total_transferencia: 0, total_credito: 80, total_general: 219.5, cantidad_compras: 2 });
    eq((await db.call('gdo_listar_compras', [anteayer, s.sucursal, s.otraEmpresa])).registro.compras, []);
    eq((await db.call('gdo_listar_compras', [anteayer, s.otraSucursal, s.empresa])).registro.totales.cantidad_compras, 0);

    // gdo_listar_dias: una fila por fecha.
    const ld = await db.call('gdo_listar_dias', [10, 0, null, null, anteayer, anteayer, s.empresa, s.sucursal]);
    eq(ld.total, 1);
    eq(ld.registros.map((d) => [d.fecha_gasto, Number(d.total_efectivo), Number(d.total_yape), Number(d.total_credito), Number(d.total_general), d.cantidad_compras]),
      [[anteayer, 139.5, 0, 80, 219.5, 2]]);
    eq([Number(ld.resumen.total_general), ld.resumen.dias], [219.5, 1]);
    const ldHoy = await db.call('gdo_listar_dias', [10, 0, null, null, hoy, hoy, s.empresa, s.sucursal]);
    eq(ldHoy.registros.length, 1);
    eq(ldHoy.registros[0].cantidad_compras, await cuenta('gdo_gasto_dia', `estado = 1 AND id_sucursal = ${s.sucursal} AND fecha_gasto = '${hoy}'`));

    // gdo_reporte_dia: totales por cabecera, categorías por ítem, proveedores por cabecera.
    const rd = (await db.call('gdo_reporte_dia', [anteayer, s.sucursal])).registro;
    eq([Number(rd.total_efectivo), Number(rd.total_yape), Number(rd.total_credito), Number(rd.total_general), rd.cantidad_compras, rd.cantidad_items],
      [139.5, 0, 80, 219.5, 2, 3]);
    eq(rd.id_gasto_dia, undefined);
    eq(rd.por_categoria.map((c) => [c.nombre_categoria, Number(c.monto), c.cantidad]), [['Verduras', 132, 2], ['Inventario', 87.5, 1]]);
    eq(rd.por_proveedor.map((p) => [p.id_persona, p.nombre_proveedor, Number(p.monto), p.cantidad]), [[s.proveedor, 'Mercado Mayorista', 80, 1]]);
    eq((await db.call('gdo_reporte_dia', [anteayer, s.otraSucursal])).registro.cantidad_compras, 0);

    // Reportes del módulo de reportes cuadran con gdo_listar_compras.
    eq(await db.call('rep_gastos_diarios_por_dia', [anteayer, anteayer, s.empresa, s.sucursal]),
      [{ fecha: anteayer, efectivo: 139.5, yape: 0, transferencia: 0, credito: 80, total: 219.5 }]);
    eq((await db.call('rep_gastos_diarios_por_item', [anteayer, anteayer, s.empresa, s.sucursal])).map((x) => [x.item, x.categoria, x.compras, x.total, x.credito]),
      [['Tomate', 'Verduras', 2, 132, 80], ['Pollo', 'Compra a inventario', 1, 87.5, 0]]);

    // Las funciones de línea ya no existen.
    eq((await db.q(`SELECT count(*)::int n FROM pg_proc WHERE proname IN
         ('gdo_abrir_dia', 'gdo_agregar_linea', 'gdo_anular_linea', 'gdo_obtener_dia', 'gdo_recalcular_totales_dia')`))[0].n, 0);

    console.log(`compras: ${checks} comprobaciones`);
  } finally {
    await db.cerrar();
  }
})().catch((e) => { console.error(e); process.exit(1); });
