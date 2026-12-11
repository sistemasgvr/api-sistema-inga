import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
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
} from 'class-validator';
import { MontoMaximo } from '../../../common/decorators/limites.decorator';
import { FiltroPaginacionDto } from '../../../common/dto/filtro-paginacion.dto';

export class CreateCuentaBancariaDto {
  @ApiProperty({ example: 'BCP principal' })
  @IsString()
  @IsNotEmpty({ message: 'Indica el nombre de la cuenta' })
  @MaxLength(100)
  nombre!: string;

  @ApiProperty({ description: 'Lista BANCO' })
  @IsInt()
  banco!: number;

  @ApiProperty({ description: 'Lista CUENTA_BANCARIA_TIPO' })
  @IsInt()
  tipo_cuenta!: number;

  @ApiProperty()
  @IsString()
  @IsNotEmpty({ message: 'Indica el número de cuenta' })
  @MaxLength(50)
  numero_cuenta!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(50)
  cci?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(255)
  titular?: string;

  @ApiProperty({ description: 'Saldo del banco al crear la cuenta' })
  @IsNumber({ maxDecimalPlaces: 2 })
  @MontoMaximo()
  saldo_inicial!: number;

  @ApiProperty({ example: '2026-12-10' })
  @IsDateString()
  fecha_inicio!: string;

  @ApiProperty()
  @IsBoolean()
  recibe_yape!: boolean;

  @ApiProperty()
  @IsBoolean()
  recibe_tarjeta!: boolean;

  @ApiProperty()
  @IsBoolean()
  recibe_transferencia!: boolean;

  @ApiProperty({ description: 'Porcentaje que descuenta el banco por venta' })
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0, { message: 'La comisión debe estar entre 0 y 100' })
  @Max(100, { message: 'La comisión debe estar entre 0 y 100' })
  comision_tarjeta!: number;

  @ApiPropertyOptional({
    description: 'Quita el medio a la cuenta que lo tenía y lo pasa a esta',
  })
  @IsOptional()
  @IsBoolean()
  mover_medios?: boolean;
}

/** La edición envía la cuenta completa. */
export class UpdateCuentaBancariaDto extends CreateCuentaBancariaDto {}

export class CreateMovimientoBancarioDto {
  @ApiProperty({ enum: [1, 2], description: '1 abono, 2 retiro' })
  @IsInt()
  @IsIn([1, 2])
  tipo_movimiento!: number;

  @ApiProperty()
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01, { message: 'El monto debe ser mayor a cero' })
  @MontoMaximo()
  monto!: number;

  @ApiProperty({ example: '2026-12-10' })
  @IsDateString()
  fecha_movimiento!: string;

  @ApiProperty()
  @IsString()
  @IsNotEmpty({ message: 'Indica el motivo' })
  @MaxLength(255)
  motivo!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(50)
  num_operacion?: string;
}

export class FiltroMovimientosBancariosDto extends FiltroPaginacionDto {
  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  fecha_desde?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsDateString()
  fecha_hasta?: string;

  @ApiPropertyOptional({ enum: [1, 2], description: '1 ingreso, 2 salida' })
  @IsOptional()
  @Type(() => Number)
  @IsIn([1, 2])
  tipo_movimiento?: number;

  @ApiPropertyOptional({
    enum: [2, 3, 5],
    description: '2 Yape, 3 tarjeta, 5 transferencia',
  })
  @IsOptional()
  @Type(() => Number)
  @IsIn([2, 3, 5])
  medio_pago?: number;
}
