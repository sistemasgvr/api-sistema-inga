import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { AuditoriaDto } from '../../../common/dto/auditoria.dto';
import { FiltroPaginacionDto } from '../../../common/dto/filtro-paginacion.dto';
import {
  CantidadMaxima,
  MontoMaximo,
} from '../../../common/decorators/limites.decorator';

/**
 * Forma de pago de la compra. No reutilizo el catálogo MEDIO_PAGO porque acá el
 * valor 3 es CRÉDITO (genera deuda), mientras que en MEDIO_PAGO el 3 es
 * tarjeta. Son dominios distintos y mezclarlos sería una trampa.
 */
export const FORMA_PAGO = {
  EFECTIVO: 1,
  YAPE: 2,
  CREDITO: 3,
  TRANSFERENCIA: 5,
} as const;

/** Tipo de comprobante de la compra (gdo_gasto_dia.tipo_comprobante). */
export const TIPO_COMPROBANTE = {
  BOLETA: 1,
  FACTURA: 2,
  SIN_COMPROBANTE: 3,
} as const;

export type InsumoEstadoFiltro = 'todos' | 'activos' | 'inactivos';

/* -------------------------------- Insumos -------------------------------- */

export class FiltroInsumosDto {
  @ApiPropertyOptional({ description: 'Busca por nombre del insumo' })
  @IsOptional()
  @IsString()
  buscar?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_categoria?: number;

  @ApiPropertyOptional({
    enum: ['todos', 'activos', 'inactivos'],
    default: 'activos',
  })
  @IsOptional()
  estado?: InsumoEstadoFiltro = 'activos';
}

export class CreateInsumoDto extends AuditoriaDto {
  @ApiProperty({ example: 2 })
  @IsInt()
  @IsNotEmpty()
  id_categoria!: number;

  @ApiProperty({ example: 'Sal', maxLength: 150 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  nombre!: string;

  @ApiPropertyOptional({
    example: 3.5,
    default: 0,
    description:
      'Solo sugiere el precio al comprar; se actualiza con cada compra.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @MontoMaximo()
  precio_referencial?: number;

  @ApiPropertyOptional({
    description:
      'A quién se le suele comprar. Se preselecciona al marcar crédito.',
  })
  @IsOptional()
  @IsInt()
  id_proveedor_habitual?: number;
}

export class UpdateInsumoDto extends AuditoriaDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  id_categoria?: number;

  @ApiPropertyOptional({ maxLength: 150 })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  nombre?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @MontoMaximo()
  precio_referencial?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  id_proveedor_habitual?: number;

  @ApiPropertyOptional({
    default: false,
    description:
      'Marcar en true para dejar el insumo SIN proveedor habitual. Hace falta ' +
      'porque mandar id_proveedor_habitual en null significa "no lo cambies".',
  })
  @IsOptional()
  @IsBoolean()
  quitar_proveedor?: boolean;
}

/* -------------------------------- Compras --------------------------------- */

export class FiltroProductosInventarioDto {
  @ApiPropertyOptional({
    description: 'Busca por nombre o código del producto',
  })
  @IsOptional()
  @IsString()
  buscar?: string;

  @ApiPropertyOptional({ description: 'Limita los almacenes a una sucursal' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_sucursal?: number;
}

/**
 * Un ítem de la compra es un insumo libre (solo gasto) o un producto del
 * inventario (gasto + entrada de stock). Exactamente uno de los dos: la regla
 * la valida gdo_registrar_compra, que es donde tiene que estar.
 * Se ingresa el importe del comprobante; el costo unitario lo calcula la BD.
 */
export class CompraItemDto {
  @ApiPropertyOptional({
    example: 15,
    description: 'Insumo de la lista libre. No mueve stock.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_insumo?: number;

  @ApiPropertyOptional({
    example: 23,
    description:
      'Producto del inventario. La compra ingresa stock en su unidad base.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_producto?: number;

  @ApiPropertyOptional({
    description:
      'Almacén donde entra el producto. Por defecto, el habitual del producto o el principal.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_almacen?: number;

  @ApiPropertyOptional({
    description: 'Unidad del insumo. Los productos usan su unidad base.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_unidad_medida?: number;

  @ApiProperty({ example: 25 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 4 })
  @Min(0.0001, { message: 'La cantidad debe ser mayor a cero' })
  @CantidadMaxima()
  cantidad!: number;

  @ApiProperty({
    example: 87.5,
    description: 'Importe del ítem tal como figura en el comprobante.',
  })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01, { message: 'El importe debe ser mayor a cero' })
  @MontoMaximo()
  importe!: number;

  @ApiPropertyOptional({ maxLength: 255 })
  @IsOptional()
  @IsString()
  @MaxLength(255)
  observacion?: string;
}

export class RegistrarCompraDto extends AuditoriaDto {
  @ApiProperty({
    example: '2026-12-07',
    description: 'Fecha del comprobante. No puede ser futura.',
  })
  @IsDateString()
  fecha_compra!: string;

  @ApiProperty({
    enum: [1, 2, 3],
    description: '1 boleta, 2 factura, 3 sin comprobante',
  })
  @Type(() => Number)
  @IsInt()
  @IsIn(Object.values(TIPO_COMPROBANTE))
  tipo_comprobante!: number;

  @ApiPropertyOptional({
    example: 'B001',
    maxLength: 10,
    description: 'Obligatoria en boleta y factura.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(10)
  serie?: string;

  @ApiPropertyOptional({
    example: '123',
    maxLength: 20,
    description: 'Obligatorio en boleta y factura.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(20)
  numero?: string;

  @ApiPropertyOptional({
    description: 'Opcional; obligatorio cuando forma_pago = 3 (crédito).',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_proveedor?: number;

  @ApiProperty({
    enum: [1, 2, 3],
    description:
      '1 efectivo (exige un turno que cubra la fecha), 2 Yape, 3 crédito (deuda en CxP)',
  })
  @Type(() => Number)
  @IsInt()
  @IsIn(Object.values(FORMA_PAGO))
  forma_pago!: number;

  @ApiPropertyOptional({
    description:
      'Turno de caja elegido entre los candidatos. Sin él se usa el preseleccionado.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_turno?: number;

  @ApiPropertyOptional({ maxLength: 255 })
  @IsOptional()
  @IsString()
  @MaxLength(255)
  observacion?: string;

  @ApiProperty({ type: () => [CompraItemDto] })
  @IsArray()
  @ArrayMinSize(1, { message: 'La compra debe tener al menos un ítem' })
  @ArrayMaxSize(100)
  @ValidateNested({ each: true })
  @Type(() => CompraItemDto)
  items!: CompraItemDto[];
}

export class AnularCompraDto extends AuditoriaDto {
  @ApiPropertyOptional({ maxLength: 255 })
  @IsOptional()
  @IsString()
  @MaxLength(255)
  motivo?: string;
}

export class FiltroComprasDto {
  @ApiProperty({ example: '2026-12-07' })
  @IsDateString()
  fecha!: string;
}

export class FiltroTurnosCandidatosDto {
  @ApiProperty({ example: '2026-12-07', description: 'Fecha de la compra' })
  @IsDateString()
  fecha!: string;
}

export class FiltroDiasDto extends FiltroPaginacionDto {
  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  anio?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(12)
  mes?: number;

  @ApiPropertyOptional({ example: '2026-09-01' })
  @IsOptional()
  @IsDateString()
  fecha_desde?: string;

  @ApiPropertyOptional({ example: '2026-09-30' })
  @IsOptional()
  @IsDateString()
  fecha_hasta?: string;
}

export class FiltroReporteDiaDto {
  @ApiPropertyOptional({ description: 'Por defecto, hoy' })
  @IsOptional()
  @IsDateString()
  fecha_gasto?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_sucursal?: number;
}
