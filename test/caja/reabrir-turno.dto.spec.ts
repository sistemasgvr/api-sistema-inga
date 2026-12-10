import { ValidationPipe } from '@nestjs/common';
import {
  FiltroTurnosDto,
  ReabrirTurnoDto,
} from '../../src/modules/turnos/dto/turnos.dto';

describe('Validación de la reapertura de un turno en corrección', () => {
  const pipe = new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
  });
  const parse = (metatype: new () => object, value: object) =>
    pipe.transform(value, { type: 'body', metatype });

  it('acepta un motivo y lo guarda sin espacios sobrantes', async () => {
    const dto = (await parse(ReabrirTurnoDto, {
      motivo: '  Compra olvidada ',
    })) as ReabrirTurnoDto;
    expect(dto.motivo).toBe('Compra olvidada');
  });

  it('exige el motivo', async () => {
    await expect(parse(ReabrirTurnoDto, {})).rejects.toBeDefined();
    await expect(
      parse(ReabrirTurnoDto, { motivo: '   ' }),
    ).rejects.toBeDefined();
  });

  it('rechaza un motivo de más de 255 caracteres', async () => {
    await expect(
      parse(ReabrirTurnoDto, { motivo: 'x'.repeat(256) }),
    ).rejects.toBeDefined();
    await expect(
      parse(ReabrirTurnoDto, { motivo: 'x'.repeat(255) }),
    ).resolves.toBeDefined();
  });

  it('rechaza propiedades extra', async () => {
    await expect(
      parse(ReabrirTurnoDto, { motivo: 'Compra olvidada', estado_turno: 3 }),
    ).rejects.toBeDefined();
  });

  it('permite filtrar el listado por turnos en corrección', async () => {
    const dto = (await parse(FiltroTurnosDto, {
      estado_turno: '3',
    })) as FiltroTurnosDto;
    expect(dto.estado_turno).toBe(3);
    await expect(
      parse(FiltroTurnosDto, { estado_turno: '4' }),
    ).rejects.toBeDefined();
  });
});
