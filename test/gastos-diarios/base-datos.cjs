// Base de datos temporal para las pruebas de compras diarias.
// Usa el clúster local de docs/pedidos.md (127.0.0.1:55439, usuario pedidos_test).
// Nunca lee .env: cada prueba crea su propia base y la borra al terminar.
const fs = require('node:fs');
const path = require('node:path');
const { Client } = require('pg');

const root = path.resolve(__dirname, '../..');
const config = { host: '127.0.0.1', port: 55439, user: 'pedidos_test', database: 'postgres', connectionTimeoutMillis: 5000 };

// Expande \ir recursivamente y quita los \set, igual que test/personal.integration.cjs.
function expand(file) {
  return fs.readFileSync(file, 'utf8')
    .replace(/^\\set.*$/gm, '')
    .replace(/^\\ir (.+)$/gm, (_, relative) => expand(path.resolve(path.dirname(file), relative.trim())));
}

async function crearBase(prefijo) {
  const name = `inga_${prefijo}_${Date.now()}`;
  const admin = new Client(config);
  await admin.connect();
  await admin.query(`CREATE DATABASE "${name}"`);
  const c = new Client({ ...config, database: name });
  try {
    await c.connect();
    await c.query("SET client_min_messages = warning");
    await c.query(fs.readFileSync(path.join(root, 'database_sql/esquema_completo_reejecutable.sql'), 'utf8'));
    await c.query('COMMIT');
    await c.query(expand(path.join(root, 'database_sql/instalar_inventario.sql')));
  } catch (e) {
    await c.end().catch(() => {});
    await admin.query(`DROP DATABASE IF EXISTS "${name}" WITH (FORCE)`).catch(() => {});
    await admin.end();
    throw e;
  }

  const q = async (sql, params = []) => (await c.query(sql, params)).rows;
  const call = async (fn, args = []) =>
    (await c.query(`SELECT ${fn}(${args.map((_, i) => '$' + (i + 1)).join(',')}) AS r`, args)).rows[0].r;
  const insert = async (tabla, datos) => {
    const cols = Object.keys(datos);
    const sql = `INSERT INTO ${tabla} (${cols.join(',')}) VALUES (${cols.map((_, i) => '$' + (i + 1)).join(',')}) RETURNING id`;
    return Number((await c.query(sql, cols.map((k) => datos[k]))).rows[0].id);
  };
  const instalar = async (rutaRelativa) => {
    await c.query(expand(path.join(root, rutaRelativa)));
  };
  const cerrar = async () => {
    await c.end().catch(() => {});
    await admin.query(`DROP DATABASE IF EXISTS "${name}" WITH (FORCE)`);
    await admin.end();
  };
  return { name, client: c, q, call, insert, instalar, cerrar };
}

async function sembrar(db) {
  const { insert } = db;
  const empresa = await insert('gen_empresa', { ruc: '20100000001', razon_social: 'Empresa Prueba' });
  const otraEmpresa = await insert('gen_empresa', { ruc: '20100000002', razon_social: 'Otra Empresa' });
  const sucursal = await insert('gen_sucursal', { id_empresa: empresa, codigo: 'S1', nombre: 'Sucursal 1', es_principal: true });
  const otraSucursal = await insert('gen_sucursal', { id_empresa: empresa, codigo: 'S2', nombre: 'Sucursal 2' });
  const trabajador = await insert('pla_trabajador', { id_empresa: empresa, id_sucursal: sucursal, nombres: 'Ana', apellidos: 'Cajera' });
  const otroTrabajador = await insert('pla_trabajador', { id_empresa: empresa, id_sucursal: sucursal, nombres: 'Beto', apellidos: 'Cajero' });
  const usuario = await insert('auth_usuario', { id_trabajador: trabajador, username: 'ana', password_hash: 'x' });
  const otroUsuario = await insert('auth_usuario', { id_trabajador: otroTrabajador, username: 'beto', password_hash: 'x' });
  const caja = await insert('caj_caja', { id_sucursal: sucursal, nombre: 'Caja 1' });
  const otraCaja = await insert('caj_caja', { id_sucursal: sucursal, nombre: 'Caja 2' });
  const proveedor = await insert('cli_persona', {
    tipo_persona: 2, tipo_documento: 6, num_documento: '20600000001', razon_social: 'Mercado Mayorista',
    es_proveedor: true, id_empresa: empresa,
  });
  const otroProveedor = await insert('cli_persona', {
    tipo_persona: 2, tipo_documento: 6, num_documento: '20600000003', razon_social: 'Distribuidora Norte',
    es_proveedor: true, id_empresa: empresa,
  });
  const proveedorOtraEmpresa = await insert('cli_persona', {
    tipo_persona: 2, tipo_documento: 6, num_documento: '20600000002', razon_social: 'Proveedor Ajeno',
    es_proveedor: true, id_empresa: otraEmpresa,
  });
  const noProveedor = await insert('cli_persona', {
    tipo_persona: 1, tipo_documento: 1, num_documento: '45678912', nombres: 'Cliente', apellido_paterno: 'Común',
    es_cliente: true, id_empresa: empresa,
  });
  const categoria = await insert('gdo_categoria', { codigo: 'VERDURAS', nombre: 'Verduras', id_empresa: empresa });
  const insumo = await insert('gdo_insumo', { id_categoria: categoria, nombre: 'Tomate', id_empresa: empresa });
  const kg = await insert('pro_unidad_medida', { codigo: 'KG_PRUEBA', nombre: 'Kilogramo', simbolo: 'kg' });
  const almacen = await insert('gen_almacen', { id_sucursal: sucursal, nombre: 'Almacén crudos', tipo_almacen: 1, es_principal: true });
  const proCategoria = await insert('pro_categoria', { nombre: 'Insumos', id_empresa: empresa });
  const tipo = await insert('pro_tipo_producto', { nombre: 'Insumo de prueba', requiere_receta: false, permite_stock_inicial: true });
  const producto = await insert('pro_producto', {
    id_categoria: proCategoria, id_unidad_medida: kg, nombre: 'Pollo', tipo_producto: tipo,
    controla_stock: true, id_almacen_stock: almacen, id_empresa: empresa,
  });
  const productoSinStock = await insert('pro_producto', {
    id_categoria: proCategoria, id_unidad_medida: kg, nombre: 'Servicio de gas', tipo_producto: tipo,
    controla_stock: false, id_empresa: empresa,
  });
  return {
    empresa, otraEmpresa, sucursal, otraSucursal, usuario, otroUsuario, caja, otraCaja,
    proveedor, otroProveedor, proveedorOtraEmpresa, noProveedor, insumo, categoria,
    producto, productoSinStock, almacen, kg,
  };
}

// Turno abierto con apertura en la fecha indicada a las 08:00 de Lima.
async function abrirTurno(db, { caja, cajero, desde, apertura = 100 }) {
  const rows = await db.q(
    `INSERT INTO caj_turno (id_caja, id_cajero, monto_apertura, fecha_apertura, estado_turno, id_usuario_creacion)
     VALUES ($1, $2, $3, ($4::date + TIME '08:00') AT TIME ZONE 'America/Lima', 1, $2) RETURNING id`,
    [caja, cajero, apertura, desde],
  );
  return Number(rows[0].id);
}

async function cerrarTurno(db, idTurno, declarado) {
  const r = await db.call('caj_cerrar_turno', [idTurno, declarado]);
  if (r && r.error) throw new Error(`caj_cerrar_turno(${idTurno}): ${r.error}`);
  return r;
}

async function fechasLima(db) {
  const [r] = await db.q(
    `SELECT to_char((now() AT TIME ZONE 'America/Lima')::date, 'YYYY-MM-DD') AS hoy,
            to_char((now() AT TIME ZONE 'America/Lima')::date - 1, 'YYYY-MM-DD') AS ayer,
            to_char((now() AT TIME ZONE 'America/Lima')::date - 2, 'YYYY-MM-DD') AS anteayer,
            to_char((now() AT TIME ZONE 'America/Lima')::date + 1, 'YYYY-MM-DD') AS manana`,
  );
  return r;
}

function registrar(db, s, cabecera, items, usuario = s.usuario) {
  return db.call('gdo_registrar_compra', [JSON.stringify(cabecera), JSON.stringify(items), usuario, s.sucursal]);
}

module.exports = { crearBase, sembrar, abrirTurno, cerrarTurno, fechasLima, registrar, expand };
