import { BadRequestException, ValidationPipe } from '@nestjs/common';
import {
  CreateCuentaBancariaDto,
  CreateMovimientoBancarioDto,
  FiltroMovimientosBancariosDto,
} from '../../src/modules/cuentas-bancarias/dto/cuentas-bancarias.dto';
import { CuentasBancariasLogic } from '../../src/modules/cuentas-bancarias/logic/cuentas-bancarias.logic';
import { CuentasBancariasModel } from '../../src/modules/cuentas-bancarias/models/cuentas-bancarias.model';
import { CreateAbonoCxcDto as AbonoCxcDto } from '../../src/modules/cuentas-por-cobrar/dto/cuentas-por-cobrar.dto';
import { CreateAbonoDto as AbonoCxpDto } from '../../src/modules/cuentas-por-pagar/dto/cuentas-por-pagar.dto';
import { CambiarMedioPagoDto } from '../../src/modules/ventas/dto/ventas.dto';

describe('Validación de solicitudes de cuentas bancarias', () => {
  const pipe = new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
  });
  const parse = (metatype: new () => object, value: object) =>
    pipe.transform(value, { type: 'body', metatype });
  const rechaza = (metatype: new () => object, value: object) =>
    expect(parse(metatype, value)).rejects.toThrow();

  const movimiento = (cambios: Record<string, unknown> = {}) => ({
    tipo_movimiento: 2,
    monto: 10.5,
    fecha_movimiento: '2026-12-10',
    motivo: 'Retiro',
    ...cambios,
  });
  const cuenta = (cambios: Record<string, unknown> = {}) => ({
    nombre: 'BCP principal',
    banco: 1,
    tipo_cuenta: 1,
    numero_cuenta: '191-1',
    saldo_inicial: -20,
    fecha_inicio: '2026-12-10',
    recibe_yape: true,
    recibe_tarjeta: true,
    recibe_transferencia: false,
    comision_tarjeta: 3.5,
    ...cambios,
  });

  it('acepta un retiro válido', async () => {
    await expect(
      parse(CreateMovimientoBancarioDto, movimiento()),
    ).resolves.toMatchObject({ tipo_movimiento: 2, monto: 10.5 });
  });

  it.each([
    { tipo_movimiento: 3 },
    { monto: 0 },
    { monto: 1.234 },
    { motivo: '' },
    { fecha_movimiento: 'ayer' },
  ])('rechaza el movimiento %j', async (cambio) => {
    await rechaza(CreateMovimientoBancarioDto, movimiento(cambio));
  });

  it('acepta una cuenta válida', async () => {
    await expect(
      parse(CreateCuentaBancariaDto, cuenta({ mover_medios: true })),
    ).resolves.toMatchObject({ comision_tarjeta: 3.5, recibe_yape: true });
  });

  it.each([
    { comision_tarjeta: -1 },
    { comision_tarjeta: 100.5 },
    { nombre: '' },
    { banco: undefined },
    { tipo_cuenta: undefined },
    { numero_cuenta: '' },
    { fecha_inicio: undefined },
  ])('rechaza la cuenta %j', async (cambio) => {
    await rechaza(CreateCuentaBancariaDto, cuenta(cambio));
  });

  it('el filtro del detalle convierte los números de la URL', async () => {
    const filtro = (await parse(FiltroMovimientosBancariosDto, {
      medio_pago: '5',
      tipo_movimiento: '1',
      pagina: '2',
    })) as FiltroMovimientosBancariosDto;
    expect([filtro.medio_pago, filtro.tipo_movimiento, filtro.offset]).toEqual([
      5, 1, 10,
    ]);
  });

  it('el cambio de medio de una venta admite transferencia y no crédito', async () => {
    await parse(CambiarMedioPagoDto, { medio_pago: 5 });
    await rechaza(CambiarMedioPagoDto, { medio_pago: 4 });
  });

  it('los abonos admiten transferencia (5) y ya no el 3', async () => {
    for (const dto of [AbonoCxcDto, AbonoCxpDto]) {
      await parse(dto, { id_persona: 1, monto: 5, medio_pago: 5 });
      await rechaza(dto, { id_persona: 1, monto: 5, medio_pago: 3 });
    }
  });

  it('sin empresa en la sesión no consulta la base', async () => {
    const callFunctionJson = jest.fn();
    const logic = new CuentasBancariasLogic(
      new CuentasBancariasModel({ callFunctionJson } as never),
    );
    await expect(logic.listar(null)).rejects.toThrow(BadRequestException);
    expect(callFunctionJson).not.toHaveBeenCalled();
  });
});
