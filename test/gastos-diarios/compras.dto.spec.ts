import { ValidationPipe } from '@nestjs/common';
import {
  AnularCompraDto,
  FiltroComprasDto,
  FiltroTurnosCandidatosDto,
  RegistrarCompraDto,
  TIPO_COMPROBANTE,
} from '../../src/modules/gastos-diarios/dto/gastos-diarios.dto';

describe('Validación de solicitudes de compras por comprobante', () => {
  const pipe = new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
  });
  const parse = (metatype: new () => object, value: object) =>
    pipe.transform(value, { type: 'body', metatype });

  const compra = (cambios: Record<string, unknown> = {}) => ({
    fecha_compra: '2026-12-07',
    tipo_comprobante: TIPO_COMPROBANTE.BOLETA,
    serie: 'B001',
    numero: '123',
    forma_pago: 1,
    items: [
      { id_producto: 4, id_almacen: 2, cantidad: 25, importe: 87.5 },
      { id_insumo: 7, id_unidad_medida: 1, cantidad: 1, importe: 52 },
    ],
    ...cambios,
  });
  const conItem = (cambios: Record<string, unknown>) =>
    compra({ items: [{ id_insumo: 7, cantidad: 1, importe: 5, ...cambios }] });

  it('acepta una compra válida con dos ítems', async () => {
    const dto = (await parse(
      RegistrarCompraDto,
      compra(),
    )) as RegistrarCompraDto;
    expect(dto.items).toHaveLength(2);
    expect(dto.items[0].importe).toBe(87.5);
  });

  it('acepta sin comprobante, Yape, sin serie ni proveedor', async () => {
    await expect(
      parse(
        RegistrarCompraDto,
        compra({
          tipo_comprobante: 3,
          serie: undefined,
          numero: undefined,
          forma_pago: 2,
        }),
      ),
    ).resolves.toBeDefined();
  });

  it.each([0, -1, 0.001])('rechaza importe %p', async (importe) => {
    await expect(
      parse(RegistrarCompraDto, conItem({ importe })),
    ).rejects.toThrow();
  });

  it.each([0, -1, 0.00001])('rechaza cantidad %p', async (cantidad) => {
    await expect(
      parse(RegistrarCompraDto, conItem({ cantidad })),
    ).rejects.toThrow();
  });

  it('rechaza items vacío', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ items: [] })),
    ).rejects.toThrow();
  });

  it('rechaza sin items', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ items: undefined })),
    ).rejects.toThrow();
  });

  it('acepta una compra pagada por transferencia', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ forma_pago: 5 })),
    ).resolves.toMatchObject({ forma_pago: 5 });
  });

  it('rechaza tipo_comprobante 4 y forma_pago 4', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ tipo_comprobante: 4 })),
    ).rejects.toThrow();
    await expect(
      parse(RegistrarCompraDto, compra({ forma_pago: 4 })),
    ).rejects.toThrow();
  });

  it('rechaza serie de 11 caracteres y número de 21', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ serie: 'B0000000001' })),
    ).rejects.toThrow();
    await expect(
      parse(RegistrarCompraDto, compra({ numero: '1'.repeat(21) })),
    ).rejects.toThrow();
  });

  it('rechaza fecha de compra ausente o inválida', async () => {
    await expect(
      parse(RegistrarCompraDto, compra({ fecha_compra: undefined })),
    ).rejects.toThrow();
    await expect(
      parse(RegistrarCompraDto, compra({ fecha_compra: 'ayer' })),
    ).rejects.toThrow();
  });

  it('rechaza propiedades no declaradas en ítems', async () => {
    await expect(
      parse(RegistrarCompraDto, conItem({ precio_unitario: 5 })),
    ).rejects.toThrow();
  });

  it('rechaza más de 100 ítems', async () => {
    const items = Array.from({ length: 101 }, () => ({
      id_insumo: 7,
      cantidad: 1,
      importe: 1,
    }));
    await expect(
      parse(RegistrarCompraDto, compra({ items })),
    ).rejects.toThrow();
  });

  it('valida motivo de anulación y filtros por fecha', async () => {
    await expect(
      parse(AnularCompraDto, { motivo: 'x'.repeat(256) }),
    ).rejects.toThrow();
    await expect(
      parse(AnularCompraDto, { motivo: 'duplicada' }),
    ).resolves.toBeDefined();
    await expect(
      parse(FiltroComprasDto, { fecha: '2026-12-07' }),
    ).resolves.toBeDefined();
    await expect(parse(FiltroComprasDto, {})).rejects.toThrow();
    await expect(
      parse(FiltroTurnosCandidatosDto, { fecha: 'hoy' }),
    ).rejects.toThrow();
  });
});
