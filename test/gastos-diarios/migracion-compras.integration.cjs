// Migración de gastos diarios (una línea por producto) a compras por comprobante.
// Parte de datos creados con las funciones que hoy están en producción y comprueba
// que caja, cuentas por pagar y sumas por día quedan iguales después de migrar.
const assert = require('node:assert/strict');
const { crearBase, sembrar, abrirTurno, cerrarTurno, fechasLima } = require('./base-datos.cjs');

let checks = 0;
const eq = (a, b) => { assert.deepEqual(a, b); checks++; };
const n2 = (v) => Number(v).toFixed(2);

// Foto independiente de la que guarda la migración: por turno, por proveedor y por día.
async function fotoManual(db, desde) {
  const foto = {};
  for (const t of await db.q('SELECT id FROM caj_turno ORDER BY id')) {
    const tot = await db.call('caj_calcular_totales_turno', [t.id]);
    for (const k of ['efectivo_esperado', 'pagos_efectivo', 'pagos_yape']) foto[`turno:${t.id}:${k}`] = n2(tot[k]);
  }
  for (const p of await db.q('SELECT id FROM cli_persona WHERE es_proveedor ORDER BY id')) {
    foto[`proveedor:${p.id}`] = n2(await db.call('cxp_calcular_saldo_proveedor', [p.id]));
  }
  const dias = desde === 'lineas'
    ? await db.q(`SELECT d.fecha_gasto::text f, COALESCE(d.id_sucursal, 0) s, det.forma_pago fp, SUM(det.subtotal) t
                  FROM gdo_gasto_detalle det JOIN gdo_gasto_dia d ON d.id = det.id_gasto_dia
                  WHERE det.estado = 1 AND d.estado = 1 GROUP BY 1, 2, 3`)
    : await db.q(`SELECT fecha_gasto::text f, COALESCE(id_sucursal, 0) s, forma_pago fp, SUM(total_general) t
                  FROM gdo_gasto_dia WHERE estado = 1 GROUP BY 1, 2, 3`);
  for (const d of dias) foto[`dia:${d.f}:${d.s}:${d.fp}`] = n2(d.t);
  return foto;
}

(async () => {
  const db = await crearBase('migracion_compras');
  try {
    // Estado viejo
    await db.instalar('test/gastos-diarios/fixtures/gdo-anterior.sql');
    const s = await sembrar(db);
    const { hoy, ayer } = await fechasLima(db);
    const tAyer = await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: ayer });
    const dia = (await db.call('gdo_abrir_dia', [ayer, s.sucursal, tAyer, s.usuario])).registro.dia.id;
    await db.q(`UPDATE gdo_gasto_dia SET observacion = 'Feriado' WHERE id = $1`, [dia]);

    const linea = async (o) => {
      const [{ r }] = await db.q(
        `SELECT gdo_agregar_linea(p_id_gasto_dia => $1, p_id_insumo => $2, p_cantidad => $3, p_precio_unitario => $4,
                p_forma_pago => $5::smallint, p_id_unidad_medida => $6, p_id_proveedor => $7, p_observacion => $8,
                p_id_usuario_auditoria => $9, p_id_producto => $10, p_id_almacen => $11, p_id_sucursal => $12) r`,
        [dia, o.insumo ?? null, o.cantidad, o.precio, o.forma, o.unidad ?? null, o.proveedor ?? null, o.obs ?? null,
          s.usuario, o.producto ?? null, o.almacen ?? null, s.sucursal],
      );
      if (r.error) throw new Error(r.error);
      return Number((await db.q('SELECT max(id) id FROM gdo_gasto_detalle'))[0].id);
    };

    // Día de ayer con su turno abierto: efectivo (insumo), Yape (producto), crédito (insumo) y una línea anulada.
    const lEfectivo = await linea({ insumo: s.insumo, unidad: s.kg, cantidad: 2, precio: 5, forma: 1, obs: 'mercado' });
    const lYape = await linea({ producto: s.producto, almacen: s.almacen, cantidad: 25, precio: 3.5, forma: 2 });
    const lCredito = await linea({ insumo: s.insumo, cantidad: 4, precio: 12.5, forma: 3, proveedor: s.proveedor });
    const lAnulada = await linea({ insumo: s.insumo, cantidad: 1, precio: 5, forma: 1 });
    const anul = await db.call('gdo_anular_linea', [lAnulada, 'error de digitación', s.usuario, s.sucursal]);
    if (anul.error) throw new Error(anul.error);

    // Se cierra el turno de ayer y hoy se registra un Yape con fecha de ayer: queda sin turno.
    await cerrarTurno(db, tAyer, 90);
    await abrirTurno(db, { caja: s.caja, cajero: s.usuario, desde: hoy });
    const lYapeTarde = await linea({ insumo: s.insumo, cantidad: 2, precio: 10, forma: 2 });
    eq((await db.q('SELECT id_turno FROM gdo_gasto_detalle WHERE id = $1', [lYapeTarde]))[0].id_turno, null);
    eq(Number((await db.q('SELECT id_turno FROM gdo_gasto_dia WHERE id = $1', [dia]))[0].id_turno), tAyer);

    const antes = await fotoManual(db, 'lineas');
    eq(antes[`turno:${tAyer}:efectivo_esperado`], '90.00');
    eq(antes[`proveedor:${s.proveedor}`], '50.00');

    await db.instalar('database_sql/instalar_compras_diarias.sql');
    await db.instalar('database_sql/instalar_compras_diarias.sql'); // re-ejecutable

    eq(await fotoManual(db, 'compras'), antes);
    eq((await db.q('SELECT count(*)::int n FROM gdo_gasto_dia WHERE forma_pago IS NULL'))[0].n, 0);
    eq((await db.q(`SELECT count(*)::int n FROM gdo_gasto_dia g WHERE NOT EXISTS
         (SELECT 1 FROM gdo_gasto_detalle d WHERE d.id_gasto_dia = g.id)`))[0].n, 0);
    eq((await db.q('SELECT count(DISTINCT id_gasto_dia)::int n FROM gdo_gasto_detalle'))[0].n, 5); // 1 compra por línea
    eq((await db.q('SELECT count(*)::int n FROM gdo_gasto_dia'))[0].n, 5);
    eq((await db.q('SELECT tipo_comprobante FROM gdo_gasto_dia GROUP BY 1')).map((r) => r.tipo_comprobante), [3]);

    const compraDe = async (idLinea) => (await db.q(
      `SELECT g.* FROM gdo_gasto_dia g JOIN gdo_gasto_detalle d ON d.id_gasto_dia = g.id WHERE d.id = $1`, [idLinea]))[0];

    // Efectivo: mismo turno, misma fecha, observación del día antepuesta.
    const cEf = await compraDe(lEfectivo);
    eq([Number(cEf.id_turno), cEf.forma_pago, n2(cEf.total_general), cEf.estado], [tAyer, 1, '10.00', 1]);
    eq([cEf.fecha_gasto.toISOString().slice(0, 10) === ayer || null, Number(cEf.id_sucursal)], [true, s.sucursal]);
    eq(cEf.observacion, 'Día: Feriado | mercado');
    eq(cEf.id_proveedor, null);

    // Yape dentro del turno: conserva el turno de la línea.
    const cYape = await compraDe(lYape);
    eq([Number(cYape.id_turno), cYape.forma_pago, n2(cYape.total_general)], [tAyer, 2, '87.50']);
    eq(cYape.observacion, 'Día: Feriado');

    // Crédito: turno NULL y CxP apunta a la compra.
    const cred = (await db.q('SELECT id, id_turno, id_cxp_movimiento, id_proveedor FROM gdo_gasto_dia WHERE forma_pago = 3'))[0];
    eq(cred.id_turno, null);
    eq(Number(cred.id_proveedor), s.proveedor);
    eq(Number(cred.id), Number((await compraDe(lCredito)).id));
    eq(Number((await db.q('SELECT id_gasto_diario FROM cxp_movimiento WHERE id = $1', [cred.id_cxp_movimiento]))[0].id_gasto_diario),
      Number(cred.id));

    // Yape del día cerrado: sigue sin turno (no se mueve a tAyer).
    eq((await compraDe(lYapeTarde)).id_turno, null);

    // Línea anulada => compra anulada.
    eq((await compraDe(lAnulada)).estado, 0);

    // El movimiento de inventario de la línea vieja sigue enlazado a la línea.
    eq((await db.q(`SELECT documento_tipo, documento_id::bigint id FROM alm_movimiento WHERE id =
         (SELECT id_alm_movimiento FROM gdo_gasto_detalle WHERE id = $1)`, [lYape])).map((r) => [r.documento_tipo, Number(r.id)]),
      [['gdo_gasto_detalle', lYape]]);

    // precio_unitario es NUMERIC(14,4); uq_gdo_gasto_dia ya no existe.
    eq((await db.q(`SELECT numeric_precision p, numeric_scale e FROM information_schema.columns
         WHERE table_name = 'gdo_gasto_detalle' AND column_name = 'precio_unitario'`))[0], { p: 14, e: 4 });
    eq((await db.q(`SELECT count(*)::int n FROM pg_indexes WHERE indexname = 'uq_gdo_gasto_dia'`))[0].n, 0);

    // Las reglas nuevas quedan activas en la cabecera.
    await assert.rejects(() => db.q('UPDATE gdo_gasto_dia SET id_proveedor = NULL WHERE id = $1', [cred.id]),
      /ck_gdo_dia_credito_proveedor/); checks++;
    await assert.rejects(() => db.q('UPDATE gdo_gasto_dia SET tipo_comprobante = 1 WHERE id = $1', [cEf.id]),
      /ck_gdo_dia_comprobante/); checks++;
    eq((await db.q('SELECT count(*)::int n FROM gdo_migracion_compras_foto'))[0].n > 0, true);

    // Anular una compra migrada con producto revierte con el documento de la línea vieja.
    const stockPollo = async () => Number((await db.q('SELECT stock_actual FROM alm_producto_stock WHERE id_producto = $1', [s.producto]))[0].stock_actual);
    eq(await stockPollo(), 25);
    const anYape = await db.call('gdo_anular_compra', [cYape.id, 'prueba', s.usuario, s.sucursal]);
    eq(anYape.error, null);
    eq(await stockPollo(), 0);
    eq((await db.q(`SELECT o.codigo, m.documento_tipo, m.documento_id::bigint id FROM alm_movimiento m
         JOIN gen_lista_opcion o ON o.id = m.id_motivo_movimiento ORDER BY m.id`)).map((x) => [x.codigo, x.documento_tipo, Number(x.id)]),
    [['COMPRA', 'gdo_gasto_detalle', lYape], ['ANULACION_COMPRA', 'gdo_gasto_detalle', lYape]]);
    // Una compra migrada en efectivo con su turno cerrado sigue bloqueada.
    assert.match((await db.call('gdo_anular_compra', [cEf.id, 'prueba', s.usuario, s.sucursal])).error, /cerrado/); checks++;

    console.log(`migracion-compras: ${checks} comprobaciones`);
  } finally {
    await db.cerrar();
  }
})().catch((e) => { console.error(e); process.exit(1); });
