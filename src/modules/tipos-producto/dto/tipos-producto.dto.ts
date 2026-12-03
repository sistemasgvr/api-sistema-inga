import { ApiProperty, OmitType } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsBoolean, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { AuditoriaDto } from '../../../common/dto/auditoria.dto';

export class CreateTipoProductoDto extends AuditoriaDto {
  @ApiProperty()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  nombre!: string;

  @ApiProperty({ default: false })
  @IsBoolean()
  permite_venta!: boolean;
  @ApiProperty({ default: false })
  @IsBoolean()
  requiere_receta!: boolean;
  @ApiProperty({ default: false })
  @IsBoolean()
  requiere_estacion!: boolean;
  @ApiProperty({ default: true })
  @IsBoolean()
  permite_stock_inicial!: boolean;
}

export class UpdatePermisosTipoProductoDto extends OmitType(
  CreateTipoProductoDto,
  ['nombre'] as const,
) {}

export class RenombrarTipoProductoDto extends AuditoriaDto {
  @ApiProperty()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  nombre!: string;
}

export interface TipoProducto {
  id: number;
  nombre: string;
  permite_venta: boolean;
  requiere_receta: boolean;
  requiere_estacion: boolean;
  permite_stock_inicial: boolean;
  /** Productos que usan el tipo, activos y dados de baja. */
  total_productos?: number;
  productos_activos?: number;
}

export interface TipoProductoEliminado {
  id: number;
  nombre: string;
  /** true: lo usaban productos dados de baja y quedó inactivo en vez de borrarse. */
  dado_de_baja?: boolean;
}

export interface ImpactoTipoProducto {
  total: number;
  sin_receta: number;
  sin_estacion: number;
  en_venta: number;
}
