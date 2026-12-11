// Cuentas bancarias: transferencia como medio de pago, cuentas, movimientos
// automáticos de cada módulo y movimientos manuales.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { crearBase, sembrar, abrirTurno, fechasLima, registrar } = require('../gastos-diarios/base-datos.cjs');

let checks = 0;
const eq = (a, b) => { assert.deepEqual(a, b); checks++; };
const match = (v, re) => { assert.match(String(v), re); checks++; };
const ok = (r) => { if (r?.error) throw new Error(r.error); return r; };

const funciones = path.resolve(__dirname, '../../database_sql/funciones');
function sqlDe(carpeta) {
  return fs.readdirSync(path.join(funciones, carpeta), { withFileTypes: true }).flatMap((e) =>
    e.isDirectory() ? sqlDe(`${carpeta}/${e.name}`) : e.name.endsWith('.sql') ? [`database_sql/funciones/${carpeta}/${e.name}`] : []);
}

(async () => {
  const db = await crearBase('bancos');
  try {
    await db.instalar('test/gastos-diarios/fixtures/gdo-anterior.sql');
    const s = await sembrar(db);
    await db.instalar('database_sql/instalar_compras_diarias.sql');
    await db.instalar('database_sql/instalar_turno_correccion.sql');
    for (const carpeta of ['caja', 'cuentas-por-cobrar', 'cuentas-por-pagar', 'gastos-administrativos', 'planilla', 'pedidos', 'ventas', 'personas/personas']) {
      for (const archivo of sqlDe(carpeta)) await db.instalar(archivo);
    }
    const { hoy, ayer, anteayer, manana } = await fechasLima(db);
    const cuenta = async (tabla, where = 'TRUE') => (await db.q(`SELECT count(*)::int n FROM ${tabla} WHERE ${where}`))[0].n;

    const categoria = await db.insert('gad_categoria', { nombre: 'Servicios', id_empresa: s.empresa });
    const trabajador = Number((await db.q('SELECT id FROM pla_trabajador ORDER BY id LIMIT 1'))[0].id);
    const turno = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: hoy });

    let correlativo = 0;
    async function venta({ medio, monto, fecha = hoy, sucursal = s.sucursal }) {
      correlativo += 1;
      const pedido = await db.insert('ven_pedido', { id_sucursal: sucursal, id_mozo: s.usuario, codigo: `PED-${correlativo}`, monto_total: monto, estado_pedido: 4 });
      await db.q("UPDATE ven_pedido SET fecha_cierre = ($2::date + TIME '22:30') AT TIME ZONE 'America/Lima' WHERE id = $1", [pedido, fecha]);
      const pago = await db.insert('ven_pago', { id_pedido: pedido, id_turno: turno, medio_pago: medio, monto, id_usuario_creacion: s.usuario });
      return { pedido, pago };
    }
    const gasto = (medio, monto, fecha = hoy) => db.q(
      `SELECT gad_registrar_gasto(p_id_categoria => $1, p_concepto => 'Luz', p_monto => $2, p_fecha_gasto => $3::date,
         p_medio_pago => $4::smallint, p_id_turno => $5, p_id_usuario_auditoria => $6, p_id_sucursal => $7, p_id_empresa => $8) r`,
      [categoria, monto, fecha, medio, medio === 1 ? turno : null, s.usuario, s.sucursal, s.empresa]).then((x) => x[0].r);
    const planilla = (medio, monto, quincena, mes = 1) => db.q(
      `SELECT pla_registrar_pago(p_id_trabajador => $1, p_monto => $2, p_fecha_pago => $3::date, p_medio_pago => $4::smallint,
         p_anio => 2026, p_mes => $6, p_quincena => $5, p_id_turno => $7, p_id_empresa => $8) r`,
      [trabajador, monto, hoy, medio, quincena, mes, turno, s.empresa]).then((x) => x[0].r);
    const abonoCxp = (medio, monto) => db.call('cxp_registrar_abono', [s.proveedor, monto, medio, turno, hoy, null, null, s.usuario, s.empresa]);
    const abonoCxc = (medio, monto) => db.call('cxc_registrar_abono', [s.noProveedor, monto, hoy, null, s.usuario, null, medio, turno, s.empresa]);
    const cargoCxp = (monto) => db.call('cxp_registrar_cargo', [s.proveedor, monto, hoy, null, null, null, s.usuario, s.empresa]).then(ok);
    const totales = (id = turno) => db.call('caj_calcular_totales_turno', [id]);

    // Registros anteriores a la instalación, con el 3 que hasta hoy era "tarjeta/transferencia".
    await cargoCxp(1000);
    await db.q(`INSERT INTO cxc_movimiento (id_persona, tipo_movimiento, monto, saldo_resultante, anio, mes, quincena)
                VALUES ($1, 1, 1000, 1000, 2026, 12, 1)`, [s.noProveedor]);
    const anio = Number(hoy.slice(0, 4));
    const mes = Number(hoy.slice(5, 7));
    await db.q(`INSERT INTO cxc_movimiento (id_persona, id_turno, tipo_movimiento, monto, saldo_resultante, medio_pago, anio, mes, quincena)
                VALUES ($1, $2, 2, 10, 990, 3, $3, $4, 1)`, [s.noProveedor, turno, anio, mes]);
    await db.q(`INSERT INTO cxp_movimiento (id_persona, id_turno, tipo_movimiento, monto, saldo_resultante, medio_pago, fecha_movimiento, anio, mes, semana)
                VALUES ($1, $2, 2, 10, 990, 3, $5::date, $3, $4, 50)`, [s.proveedor, turno, anio, mes, hoy]);
    const gastoViejo = await db.insert('gad_gasto', { id_categoria: categoria, concepto: 'Agua', monto: 25, fecha_gasto: anteayer, anio, mes, medio_pago: 3 });
    await db.insert('pla_pago', { id_trabajador: trabajador, fecha_pago: hoy, anio: 2025, mes: 1, quincena: 1, monto: 30, medio_pago: 3 });
    const ventaVieja = await venta({ medio: 3, monto: 70 });
    const efectivoAntes = (await totales()).efectivo_esperado;

    // Producción tiene la versión anterior de estas dos: el instalador debe actualizarlas.
    const anteriores = ['cxc_obtener_movimiento', 'cxc_obtener_estado_cuenta'];
    for (const nombre of anteriores) {
      const sql = fs.readFileSync(path.join(funciones, 'cuentas-por-cobrar', `${nombre}.sql`), 'utf8');
      assert.match(sql, /WHEN 5 THEN/);
      await db.q(sql.replaceAll('WHEN 5 THEN', 'WHEN 3 THEN'));
    }

    // El instalador se puede volver a ejecutar.
    await db.instalar('database_sql/instalar_cuentas_bancarias.sql');
    await db.instalar('database_sql/instalar_cuentas_bancarias.sql');

    /* ------------------ Task 1: transferencia aparte de tarjeta ------------------ */
    for (const tabla of ['cxc_movimiento', 'cxp_movimiento', 'gad_gasto', 'pla_pago']) {
      eq([await cuenta(tabla, 'medio_pago = 3'), await cuenta(tabla, 'medio_pago = 5')], [0, 1]);
    }
    eq(await cuenta('ven_pago', 'medio_pago = 3'), 1);
    eq((await totales()).efectivo_esperado, efectivoAntes);

    for (const registrarPago of [() => abonoCxp(3, 5), () => abonoCxc(3, 5), () => gasto(3, 5), () => planilla(3, 5, 1)]) {
      match((await registrarPago()).error, /efectivo, Yape o transferencia/);
    }
    for (const registrarPago of [() => abonoCxp(5, 5), () => abonoCxc(5, 5), () => gasto(5, 5), () => planilla(5, 5, 1)]) {
      const r = ok(await registrarPago());
      eq([r.registro.medio_pago, r.registro.medio_pago_nombre], [5, 'Transferencia']);
    }

    const item = [{ id_insumo: s.insumo, cantidad: 1, importe: 12 }];
    const comprar = (forma, extra = {}) => registrar(db, s, { fecha_compra: hoy, tipo_comprobante: 3, forma_pago: forma, ...extra }, item);
    const antesCompra = await totales();
    const compra5 = ok(await comprar(5)).registro;
    eq([compra5.forma_pago, compra5.forma_pago_nombre, Number(compra5.id_turno)], [5, 'Transferencia', turno]);
    match((await comprar(6)).error, /efectivo, Yape, transferencia o crédito/);
    const despuesCompra = await totales();
    eq(Number(despuesCompra.pagos_transferencia) - Number(antesCompra.pagos_transferencia), 12);
    eq(despuesCompra.efectivo_esperado, antesCompra.efectivo_esperado);
    const dia = (await db.call('gdo_listar_compras', [hoy, s.sucursal, s.empresa])).registro.totales;
    eq([Number(dia.total_transferencia), Number(dia.total_general)], [12, 12]);

    await venta({ medio: 5, monto: 50 });
    const conVenta = await totales();
    eq([Number(conVenta.ventas_transferencia), Number(conVenta.ventas_tarjeta)], [50, 70]);
    eq(Number(conVenta.total_ventas), 120);
    eq(conVenta.efectivo_esperado, antesCompra.efectivo_esperado);
    const listaGastos = await db.q(`SELECT gad_listar_gastos(p_id_empresa => $1) r`, [s.empresa]);
    eq(Number(listaGastos[0].r.resumen.transferencia), 30);

    /* ------------------ Task 2: cuentas, medios vinculados y saldo ------------------ */
    const guardar = (id, datos, empresa = s.empresa) => db.call('ban_guardar_cuenta', [id, JSON.stringify({
      banco: 1, tipo_cuenta: 1, numero_cuenta: '191-1', saldo_inicial: 0, fecha_inicio: hoy,
      recibe_yape: false, recibe_tarjeta: false, recibe_transferencia: false, comision_tarjeta: 0, ...datos }), s.usuario, empresa]);
    const obtener = async (id, empresa = s.empresa) => (await db.call('ban_obtener_cuenta', [id, empresa])).registro;
    const saldo = async (id) => Number(await db.call('ban_calcular_saldo', [id]));
    const sinCuenta = async () => (await db.call('ban_listar_cuentas', [s.empresa])).medios_sin_cuenta;

    eq(await sinCuenta(), [2, 3, 5]);
    const bcp = ok(await guardar(null, { nombre: ' BCP ', saldo_inicial: 1000, recibe_yape: true, recibe_tarjeta: true, comision_tarjeta: 3.5 })).registro;
    eq([bcp.nombre, Number(bcp.saldo), bcp.banco_nombre, bcp.tipo_cuenta_nombre, Number(bcp.comision_tarjeta)], ['BCP', 1000, 'BCP', 'Ahorros', 3.5]);
    eq(await sinCuenta(), [5]);

    // Un medio apunta a una sola cuenta: se pide confirmar para moverlo.
    match((await guardar(null, { nombre: 'IBK', recibe_yape: true })).error, /Yape ya está vinculado a BCP/);
    eq((await db.call('ban_listar_cuentas', [s.empresa])).total, 1);
    const ibk = ok(await guardar(null, { nombre: 'IBK', banco: 2, recibe_yape: true, recibe_transferencia: true, mover_medios: true })).registro;
    eq(Number(await db.call('ban_cuenta_de_medio', [s.empresa, 2])), ibk.id);
    eq((await obtener(bcp.id)).recibe_yape, false);
    eq(await sinCuenta(), []);
    eq(await db.call('ban_cuenta_de_medio', [s.empresa, 1]), null);

    // Editar sin cambiar medios; la comisión solo vale con tarjeta.
    const editada = ok(await guardar(ibk.id, { nombre: 'Interbank', banco: 2, recibe_yape: true, recibe_transferencia: true, comision_tarjeta: 5 })).registro;
    eq([editada.id, editada.nombre, Number(editada.comision_tarjeta)], [ibk.id, 'Interbank', 0]);
    match((await guardar(bcp.id, { nombre: 'BCP', recibe_tarjeta: true, comision_tarjeta: 101 })).error, /comisión debe estar entre 0 y 100/);
    match((await guardar(bcp.id, { nombre: 'BCP', recibe_tarjeta: true, comision_tarjeta: -1 })).error, /comisión debe estar entre 0 y 100/);
    for (const [cambio, re] of [[{ nombre: ' ' }, /nombre/], [{ banco: null }, /banco/], [{ banco: 50 }, /banco/], [{ tipo_cuenta: 9 }, /tipo de cuenta/],
      [{ numero_cuenta: '' }, /número de cuenta/], [{ fecha_inicio: manana }, /futura/], [{ fecha_inicio: null }, /fecha de inicio/]]) {
      match((await guardar(null, { nombre: 'X', ...cambio })).error, re);
    }

    // Otra empresa no la ve ni la edita, y sus medios no chocan.
    eq(await obtener(bcp.id, s.otraEmpresa), null);
    match((await guardar(bcp.id, { nombre: 'Robo' }, s.otraEmpresa)).error, /no existe/);
    const ajena = ok(await guardar(null, { nombre: 'Ajena', recibe_yape: true }, s.otraEmpresa)).registro;

    // Desactivar: solo sin medios vinculados.
    match((await db.call('ban_desactivar_cuenta', [ibk.id, s.usuario, s.empresa])).error, /Quita los medios de pago vinculados/);
    const temporal = ok(await guardar(null, { nombre: 'Temporal' })).registro;
    match((await db.call('ban_desactivar_cuenta', [temporal.id, s.usuario, s.otraEmpresa])).error, /no existe/);
    ok(await db.call('ban_desactivar_cuenta', [temporal.id, s.usuario, s.empresa]));
    eq((await db.call('ban_listar_cuentas', [s.empresa])).registros.map((c) => c.nombre), ['BCP', 'Interbank']);

    eq((await db.q(`SELECT p.codigo FROM auth_permiso p JOIN auth_rol_permiso rp ON rp.id_permiso = p.id AND rp.estado = 1
      JOIN auth_rol r ON r.id = rp.id_rol WHERE r.codigo = 'ADMIN' AND p.codigo LIKE 'bancos.%' ORDER BY 1`)).map((x) => x.codigo),
      ['bancos.administrar', 'bancos.listar', 'bancos.mover']);

    /* ------------------ Task 3: cada cobro y pago mueve su cuenta ------------------ */
    const A = bcp.id; // Yape + tarjeta al 3.5 %
    const T = ibk.id; // transferencia
    const datosA = { nombre: 'BCP', saldo_inicial: 1000, recibe_yape: true, recibe_tarjeta: true, comision_tarjeta: 3.5, mover_medios: true };
    ok(await guardar(A, datosA));
    const movs = (origen, id) => db.q(`SELECT id_cuenta_bancaria::int cuenta, tipo_movimiento tipo, monto::float monto, fecha_movimiento::text fecha, motivo
      FROM gen_cuenta_bancaria_movimiento WHERE origen = $1 AND id_origen = $2 AND estado = 1`, [origen, id]);
    const cambio = async (idCuenta, fn) => {
      const antes = await saldo(idCuenta);
      const r = await fn();
      if (r?.error) throw new Error(r.error);
      return Math.round((await saldo(idCuenta) - antes) * 100) / 100;
    };
    eq([await saldo(A), await saldo(T)], [1000, 0]); // lo registrado antes de vincular no cuenta

    // Ventas.
    eq(await cambio(A, () => venta({ medio: 2, monto: 80 })), 80);
    const tarjeta = await venta({ medio: 3, monto: 100 });
    eq((await movs('VENTA', tarjeta.pago)).map((m) => [m.cuenta, m.tipo, m.monto, m.fecha, m.motivo]), [[A, 1, 100, hoy, 'Venta ' + `PED-${correlativo}`]]);
    eq((await movs('VENTA_COMISION', tarjeta.pago)).map((m) => [m.cuenta, m.tipo, m.monto, m.motivo]), [[A, 2, 3.5, `Comisión tarjeta 3.5 % · PED-${correlativo}`]]);
    eq(await saldo(A), 1176.5);
    eq(await cambio(T, () => venta({ medio: 5, monto: 600 })), 600);
    eq(await cambio(A, () => venta({ medio: 1, monto: 40 })), 0);
    eq(await cambio(A, () => venta({ medio: 4, monto: 30 })), 0);
    eq((await movs('VENTA', (await venta({ medio: 2, monto: 1, fecha: ayer })).pago))[0].fecha, ayer); // 22:30 de Lima ya es otro día en UTC

    // La comisión queda fija por venta.
    const antesComision = await saldo(A);
    ok(await guardar(A, { ...datosA, comision_tarjeta: 5, fecha_inicio: anteayer }));
    eq(await saldo(A), antesComision + 1); // entra la venta de ayer, nada más
    eq(await cambio(A, () => venta({ medio: 3, monto: 100 })), 95);
    await db.q('UPDATE ven_pago SET monto = 200 WHERE id = $1', [tarjeta.pago]);
    eq((await movs('VENTA_COMISION', tarjeta.pago))[0].monto, 7);

    // Cambio de medio conserva fecha: anula el pago y crea otro.
    const vAyer = await venta({ medio: 2, monto: 50, fecha: ayer });
    const cambiarMedio = async (medio) => {
      const pago = (await db.q('SELECT id FROM ven_pago WHERE id_pedido = $1 AND estado = 1', [vAyer.pedido]))[0].id;
      ok(await db.call('ven_cambiar_medio_pago', [pago, medio, s.usuario, s.empresa]));
      return (await db.q(`SELECT m.origen, m.monto::float monto, m.fecha_movimiento::text fecha FROM gen_cuenta_bancaria_movimiento m
        JOIN ven_pago g ON g.id = m.id_origen WHERE m.origen LIKE 'VENTA%' AND m.estado = 1 AND g.id_pedido = $1 ORDER BY 1`, [vAyer.pedido]))
        .map((m) => [m.origen, m.monto, m.fecha]);
    };
    eq(await cambiarMedio(3), [['VENTA', 50, ayer], ['VENTA_COMISION', 2.5, ayer]]);
    eq(await cambiarMedio(1), []);
    eq(await cambiarMedio(5), [['VENTA', 50, ayer]]);
    eq(await cambiarMedio(2), [['VENTA', 50, ayer]]);

    // No retroactivo: tocar operaciones anteriores no las suma.
    ok((await db.q('SELECT gad_actualizar_gasto(p_id => $1, p_monto => 26, p_id_empresa => $2) r', [gastoViejo, s.empresa]))[0].r);
    await db.q('UPDATE ven_pago SET fecha_modificacion = now() WHERE id = $1', [ventaVieja.pago]);
    eq([(await movs('GASTO_ADM', gastoViejo)).length, (await movs('VENTA', ventaVieja.pago)).length], [0, 0]);

    // Anular tras mover el medio: se descuenta de la cuenta original.
    const vMover = await venta({ medio: 2, monto: 33 });
    ok(await guardar(T, { nombre: 'Interbank', banco: 2, recibe_yape: true, recibe_transferencia: true, mover_medios: true }));
    const saldoT = await saldo(T);
    eq(await cambio(A, () => db.q('UPDATE ven_pago SET estado = 0 WHERE id = $1', [vMover.pago])), -33);
    eq(await saldo(T), saldoT);
    ok(await guardar(A, { ...datosA, fecha_inicio: anteayer }));

    // Cobros y pagos de los demás módulos: registrar mueve, anular restituye.
    for (const [id, medio] of [[A, 2], [T, 5]]) {
      let r;
      eq(await cambio(id, async () => (r = await abonoCxc(medio, 20))), 20);
      eq(await cambio(id, () => db.call('cxc_anular_movimiento', [r.registro.id, 'error', s.usuario, s.empresa])), -20);
      eq(await cambio(id, async () => (r = await abonoCxp(medio, 21))), -21);
      eq(await cambio(id, () => db.call('cxp_anular_movimiento', [r.registro.id, 'error', s.usuario, s.empresa])), 21);
      eq(await cambio(id, async () => (r = await gasto(medio, 22))), -22);
      eq(await cambio(id, () => db.call('gad_anular_gasto', [r.registro.id, 'error', s.usuario, s.empresa])), 22);
      eq(await cambio(id, async () => (r = await planilla(medio, 23, 2, medio))), -23);
      eq(await cambio(id, () => db.call('pla_anular_pago', [r.registro.id, 'error', s.usuario, s.empresa])), 23);
      eq(await cambio(id, async () => (r = await comprar(medio))), -12);
      eq(await cambio(id, () => db.call('gdo_anular_compra', [r.registro.id, 'error', s.usuario, s.sucursal])), 12);
    }
    eq(await cambio(A, () => abonoCxc(1, 5)), 0); // efectivo
    eq(await cambio(T, () => comprar(3, { id_proveedor: s.proveedor })), 0); // a crédito
    eq(await cambio(T, () => cargoCxp(10)), 0);
    eq(await cambio(T, () => abonoCxp(5, 10)), -10); // recién al pagarlo
    const gAyer = ok(await gasto(2, 5, ayer)).registro;
    eq((await movs('GASTO_ADM', gAyer.id)).map((m) => [m.tipo, m.monto, m.fecha, m.motivo]), [[2, 5, ayer, 'Luz']]);

    // Editar un gasto: monto, a efectivo y de vuelta a otra cuenta.
    const gEdit = ok(await gasto(2, 20)).registro;
    const editarGasto = (datos) => db.q('SELECT gad_actualizar_gasto(p_id => $1, p_monto => $2, p_medio_pago => $3::smallint, p_id_empresa => $4) r',
      [gEdit.id, datos.monto ?? null, datos.medio ?? null, s.empresa]).then((x) => x[0].r);
    eq(await cambio(A, () => editarGasto({ monto: 35 })), -15);
    eq(await cambio(A, () => editarGasto({ medio: 1 })), 35);
    eq(await cambio(T, () => editarGasto({ medio: 5 })), -35);
    eq((await movs('GASTO_ADM', gEdit.id)).length, 1);

    // Sin cuenta vinculada la operación se registra igual.
    ok(await guardar(T, { nombre: 'Interbank', banco: 2 }));
    const vSin = await venta({ medio: 5, monto: 9 });
    eq([await cuenta('ven_pago', `id = ${vSin.pago}`), (await movs('VENTA', vSin.pago)).length], [1, 0]);
    ok(await guardar(T, { nombre: 'Interbank', banco: 2, recibe_transferencia: true }));

    // La venta de otra empresa va a su propia cuenta.
    const sucAjena = await db.insert('gen_sucursal', { id_empresa: s.otraEmpresa, codigo: 'X1', nombre: 'Ajena' });
    const saldoAjena = await saldo(ajena.id);
    eq(await cambio(A, () => venta({ medio: 2, monto: 15, sucursal: sucAjena })), 0);
    eq(await saldo(ajena.id), saldoAjena + 15);

    /* ------------------ Task 4: detalle y movimientos manuales ------------------ */
    const manual = (id, datos, empresa = s.empresa) => db.call('ban_registrar_movimiento_manual', [id, JSON.stringify({ fecha_movimiento: hoy, motivo: 'Depósito', ...datos }), s.usuario, empresa]);
    const anularManual = (idMov, id = A, empresa = s.empresa) => db.call('ban_anular_movimiento_manual', [id, idMov, s.usuario, empresa]);
    const detalle = (id, f = {}) => db.q('SELECT ban_listar_movimientos($1, $2, $3, $4, $5::date, $6::date, $7::smallint, $8::smallint) r',
      [id, f.empresa ?? s.empresa, f.limite ?? 100, f.offset ?? 0, f.desde ?? null, f.hasta ?? null, f.tipo ?? null, f.medio ?? null]).then((x) => x[0].r);

    let dep;
    eq(await cambio(A, async () => (dep = await manual(A, { tipo_movimiento: 1, monto: 300, num_operacion: ' 778 ' }))), 300);
    eq([dep.registro.tipo_movimiento, Number(dep.registro.monto), dep.registro.motivo, dep.registro.num_operacion], [1, 300, 'Depósito', '778']);
    for (const [datos, re] of [
      [{ tipo_movimiento: 2, monto: 5, motivo: ' ' }, /Indica el motivo/], [{ tipo_movimiento: 1, monto: 0 }, /mayor a cero/],
      [{ tipo_movimiento: 3, monto: 5 }, /abono o retiro/], [{ tipo_movimiento: 1, monto: 5, fecha_movimiento: manana }, /futura/],
      [{ tipo_movimiento: 1, monto: 5, fecha_movimiento: '2020-01-01' }, /anterior al inicio de la cuenta/], [{ tipo_movimiento: 1, monto: 5, fecha_movimiento: null }, /fecha/],
    ]) match((await manual(A, datos)).error, re);
    match((await manual(A, { tipo_movimiento: 1, monto: 5 }, s.otraEmpresa)).error, /no existe/);

    // Un retiro puede dejar la cuenta en negativo; anularlo la restituye.
    let ret;
    eq(await cambio(A, async () => (ret = await manual(A, { tipo_movimiento: 2, monto: 99999, motivo: 'Retiro' }))), -99999);
    match((await anularManual(ret.registro.id, A, s.otraEmpresa)).error, /no existe/);
    match((await anularManual(ret.registro.id, T)).error, /no existe/);
    eq(await cambio(A, () => anularManual(ret.registro.id)), 99999);
    match((await anularManual(ret.registro.id)).error, /ya estaba anulado/);

    // Detalle: saldo corrido, orden, totales y filtros.
    const todo = await detalle(A);
    eq([todo.total, todo.registros.length], [todo.registros.length, todo.total]);
    eq(Number(todo.registros[0].saldo), await saldo(A));
    eq(todo.registros.map((m) => m.fecha_movimiento), todo.registros.map((m) => m.fecha_movimiento).sort().reverse());
    const primero = todo.registros.at(-1);
    eq(Number(primero.saldo), 1000 + (primero.tipo_movimiento === 1 ? 1 : -1) * Number(primero.monto));
    const saldoPorId = new Map(todo.registros.map((m) => [m.id, m.saldo]));
    for (const filtro of [{ medio: 2 }, { tipo: 2 }, { desde: hoy }, { hasta: ayer }, { limite: 3, offset: 2 }]) {
      const r = await detalle(A, filtro);
      eq(r.registros.length > 0 && r.registros.every((m) => saldoPorId.get(m.id) === m.saldo), true);
    }
    eq((await detalle(A, { medio: 3 })).registros.every((m) => m.medio_pago === 3), true);
    eq((await detalle(A, { limite: 3 })).total, todo.total);
    const auto = todo.registros.find((m) => m.origen === 'VENTA');
    eq([auto.anulable, todo.registros.find((m) => m.id === dep.registro.id).anulable], [false, true]);
    match((await anularManual(auto.id)).error, /se corrige en su módulo/);

    const r = todo.resumen;
    eq(Number(r.abonos_manuales), 300);
    eq(Number(r.retiros_manuales), 0);
    eq(Math.round((1000 + Number(r.yape) + Number(r.tarjeta) + Number(r.transferencia) + Number(r.abonos_manuales)
      - Number(r.comisiones) - Number(r.salidas) - Number(r.retiros_manuales)) * 100) / 100, await saldo(A));
    eq(Number((await detalle(A, { tipo: 1 })).resumen.salidas), 0);

    // Lo anterior a la fecha de inicio no se lista ni suma.
    ok(await guardar(A, { ...datosA, fecha_inicio: hoy }));
    const desdeHoy = await detalle(A);
    eq(desdeHoy.registros.some((m) => m.fecha_movimiento < hoy), false);
    eq(Number(desdeHoy.registros[0].saldo), await saldo(A));
    match((await detalle(A, { empresa: s.otraEmpresa })).error, /no existe/);

    // Una venta cobrada por Yape que en realidad fue en efectivo, con el turno abierto y ya cerrado:
    // sale de la cuenta, entra al cajón esperado y no queda ningún movimiento vigente.
    const pagoVigente = async (pedido) => (await db.q('SELECT id FROM ven_pago WHERE id_pedido = $1 AND estado = 1', [pedido])).map((g) => g.id);
    const cambiarA = async (pedido, medio) => ok(await db.call('ven_cambiar_medio_pago', [(await pagoVigente(pedido))[0], medio, s.usuario, s.empresa]));
    const bancoDe = async (pedido) => (await db.q(`SELECT count(*)::int n FROM gen_cuenta_bancaria_movimiento m
      JOIN ven_pago g ON g.id = m.id_origen WHERE m.origen LIKE 'VENTA%' AND m.estado = 1 AND g.id_pedido = $1`, [pedido]))[0].n;
    const esperado = async () => Number((await totales()).efectivo_esperado);

    const yapeAbierto = await venta({ medio: 2, monto: 45 });
    const yapeCerrado = await venta({ medio: 2, monto: 60 });
    const tarjetaCerrada = await venta({ medio: 3, monto: 100 });
    let cajon = await esperado();
    eq(await cambio(A, () => cambiarA(yapeAbierto.pedido, 1)), -45);
    eq([await bancoDe(yapeAbierto.pedido), await esperado() - cajon, (await pagoVigente(yapeAbierto.pedido)).length], [0, 45, 1]);

    const abonos = {};
    for (const medio of [1, 2, 5]) abonos[medio] = ok(await abonoCxc(medio, 10)).registro.id;
    await db.q('UPDATE cxc_movimiento SET id_turno = $1 WHERE id = ANY($2)', [turno, Object.values(abonos)]);
    ok(await db.call('caj_cerrar_turno', [turno, await esperado()]));
    cajon = await esperado();
    eq(await cambio(A, () => cambiarA(yapeCerrado.pedido, 1)), -60);
    eq(await cambio(A, () => cambiarA(tarjetaCerrada.pedido, 1)), -96.5); // se va la venta y también su comisión
    eq([await bancoDe(yapeCerrado.pedido), await bancoDe(tarjetaCerrada.pedido), await esperado() - cajon], [0, 0, 160]);
    const [cierre] = await db.q('SELECT monto_cierre_sistema::float sistema, monto_diferencia::float diferencia FROM caj_turno WHERE id = $1', [turno]);
    eq([cierre.sistema, cierre.diferencia], [cajon + 160, 160]); // el arqueo señala que falta contar esos 160

    // Y al revés: era efectivo y se corrige a Yape.
    eq(await cambio(A, () => cambiarA(yapeCerrado.pedido, 2)), 60);
    eq([await bancoDe(yapeCerrado.pedido), await esperado() - cajon], [1, 100]);

    // Un abono de cliente mal registrado se anula aunque su turno ya cerró, salvo el efectivo, que ya se contó.
    const anularAbono = (id) => db.call('cxc_anular_movimiento', [id, 'error', s.usuario, s.empresa]);
    const cierreDe = async () => (await db.q('SELECT monto_cierre_sistema::float sistema, monto_diferencia::float diferencia FROM caj_turno WHERE id = $1', [turno]))[0];
    for (const estado of [2, 3]) { // cerrado y en corrección
      await db.q('UPDATE caj_turno SET estado_turno = $2 WHERE id = $1', [turno, estado]);
      match((await anularAbono(abonos[1])).error, /turno de caja que ya se cerró/);
      const medio = estado === 2 ? 2 : 5;
      const antes = await cierreDe();
      eq(await cambio(medio === 2 ? A : T, async () => ok(await anularAbono(abonos[medio]))), -10); // T recibe las transferencias
      eq(await cierreDe(), antes);
    }
    await db.q('UPDATE cxc_movimiento SET anio = anio - 1 WHERE id = $1', [abonos[5]]);
    await db.q('UPDATE cxc_movimiento SET estado = 1 WHERE id = $1', [abonos[5]]);
    match((await anularAbono(abonos[5])).error, /ya está cerrada/); // la quincena cerrada sigue bloqueada

    // @siguiente
    console.log(`cuentas bancarias: ${checks} comprobaciones`);
  } finally {
    await db.cerrar();
  }
})().catch((e) => { console.error(e); process.exit(1); });
