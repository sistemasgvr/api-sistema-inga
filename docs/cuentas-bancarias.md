# Cuentas bancarias

Cada cobro o pago que no es en efectivo ni a crédito mueve la cuenta vinculada a su medio
(Yape, tarjeta o transferencia). El saldo se calcula siempre: saldo inicial + ingresos − salidas
desde la fecha de inicio de la cuenta.

## Instalación

Con respaldo previo y sin ventas en curso, en la misma ventana:

1. Base de datos, después de `instalar_compras_diarias.sql` e `instalar_turno_correccion.sql`:

   ```
   psql -d <base> -f database_sql/instalar_cuentas_bancarias.sql
   ```

   Va en una transacción y se puede repetir. Los abonos, gastos y pagos de planilla que tenían
   "tarjeta/transferencia" (3) pasan a transferencia (5); las ventas con tarjeta no cambian.
2. API.
3. Front. Los usuarios vuelven a iniciar sesión para recibir los permisos nuevos.

Las tres partes van juntas: el front anterior enviaría el 3 y el API nuevo lo rechaza.

## Primera cuenta

1. **Cuentas bancarias → Nueva cuenta.**
2. Saldo inicial: el que muestra el banco en ese momento. Fecha de inicio: hoy.
3. Marcar los medios que llegan a esa cuenta y, con Tarjeta, la comisión en %.

Solo se suma lo registrado desde que el medio queda vinculado. Un medio sin cuenta no bloquea
ninguna venta: la pantalla avisa que no se está sumando.

## Permisos

| Permiso | Permite |
|---|---|
| `bancos.listar` | Ver cuentas, saldos y movimientos |
| `bancos.administrar` | Crear, editar y desactivar cuentas, y cambiar la comisión |
| `bancos.mover` | Registrar y anular abonos y retiros manuales |

La instalación se los da al rol `ADMIN`.

## Pruebas

```
npm run test:bancos:sql
npx jest test/cuentas-bancarias
```
