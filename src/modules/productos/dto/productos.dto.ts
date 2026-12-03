import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsBoolean, IsIn, IsInt, IsNotEmpty, IsNumber, IsOptional, IsString, MaxLength, Min, Max } from 'class-validator';
import { Transform, Type } from 'class-transformer';
import { AuditoriaDto } from '../../../common/dto/auditoria.dto';
import { FiltroPaginacionDto } from '../../../common/dto/filtro-paginacion.dto';
import { CantidadMaxima, MontoMaximo } from '../../../common/decorators/limites.decorator';

export type ProductoEstadoFiltro = 'todos' | 'activos' | 'inactivos';

export class FiltroProductosDto extends FiltroPaginacionDto {
  @ApiPropertyOptional({
    enum: ['todos', 'activos', 'inactivos'],
    default: 'activos',
  })
  @IsOptional()
  estado?: ProductoEstadoFiltro = 'activos';

  @ApiPropertyOptional({ description: 'Filtrar por ID del tipo de producto' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  tipo_producto?: number;

  @ApiPropertyOptional({ description: 'Filtrar por ID de subcategoría' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_subcategoria?: number;

  @ApiPropertyOptional({ description: 'Filtrar por ID de categoría' })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  id_categoria?: number;

  @ApiPropertyOptional({
    enum: ['asc', 'desc'],
    description:
      'Orden por nombre: asc (A-Z) o desc (Z-A). Sin valor: más recientes primero',
  })
  @IsOptional()
  @IsIn(['asc', 'desc'])
  orden?: 'asc' | 'desc';

  @ApiPropertyOptional({
    description: 'true: solo productos de categorías visibles en la carta del restaurante',
  })
  @IsOptional()
  @Transform(({ value }) => value === true || value === 'true')
  @IsBoolean()
  solo_carta?: boolean;
}

export class CreateProductoDto extends AuditoriaDto {
  @ApiPropertyOptional() @IsOptional() @IsNumber({ maxDecimalPlaces: 4 }) @Min(0) @CantidadMaxima() stock_inicial?: number;
  @ApiPropertyOptional() @IsOptional() @IsNumber({ maxDecimalPlaces: 4 }) @Min(0) @CantidadMaxima() stock_minimo?: number;
  @ApiPropertyOptional() @IsOptional() @IsNumber({ maxDecimalPlaces: 4 }) @Min(0) @MontoMaximo() costo_inicial?: number;

  @ApiProperty({ description: 'ID de la categoría', example: 1 })
  @IsInt()
  @IsNotEmpty()
  id_categoria!: number;

  @ApiPropertyOptional({
    description: 'ID de la subcategoría (opcional; debe ser de la categoría)',
    example: 1,
    nullable: true,
  })
  @IsOptional()
  @IsInt()
  id_subcategoria?: number | null;

  @ApiProperty({ description: 'ID de la unidad de medida', example: 1 })
  @IsInt()
  @IsNotEmpty()
  id_unidad_medida!: number;

  @ApiPropertyOptional({ description: 'ID de la estación de impresión (opcional)', example: 1 })
  @IsOptional()
  @IsInt()
  id_estacion?: number | null;

  @ApiPropertyOptional({ description: 'ID del almacén de stock (opcional)', example: 1 })
  @IsOptional()
  @IsInt()
  id_almacen_stock?: number | null;


  @ApiProperty({ description: 'Nombre del producto o plato', example: 'Lomo Saltado' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  nombre!: string;

  @ApiPropertyOptional({ description: 'Descripción detallada' })
  @IsOptional()
  @IsString()
  descripcion?: string | null;

  @ApiProperty({ description: 'ID del catálogo de tipos de producto', example: 3 })
  @IsInt()
  @IsNotEmpty()
  tipo_producto!: number;

  @ApiPropertyOptional({ description: 'Precio de venta', example: 35.00 })
  @IsOptional()
  @IsNumber()
  @MontoMaximo()
  precio_venta?: number;

  @ApiPropertyOptional({ description: 'Si está afecto a IGV', default: true })
  @IsOptional()
  @IsBoolean()
  afecto_igv?: boolean;

  @ApiPropertyOptional({ description: 'Si controla stock directamente', default: false })
  @IsOptional()
  @IsBoolean()
  controla_stock?: boolean;

  @ApiPropertyOptional({ description: 'Disponible para venta en carta', default: true })
  @IsOptional()
  @IsBoolean()
  disponible_venta?: boolean;

  @ApiPropertyOptional({ description: 'Tiempo estimado de preparación en minutos', example: 15 })
  @IsOptional()
  @IsInt()
  tiempo_prep_min?: number | null;

  @ApiPropertyOptional({ description: 'URL de la imagen del producto' })
  @IsOptional()
  @IsString()
  @MaxLength(255)
  imagen_url?: string | null;
}

export class UpdateProductoDto extends AuditoriaDto {
  @ApiPropertyOptional({
    description:
      'Con categoría se reemplaza la clasificación: id_subcategoria null deja el producto sin subcategoría',
  })
  @IsOptional()
  @IsInt()
  id_categoria?: number;

  @ApiPropertyOptional({ nullable: true })
  @IsOptional()
  @IsInt()
  id_subcategoria?: number | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  id_unidad_medida?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  id_estacion?: number | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  id_almacen_stock?: number | null;


  @ApiPropertyOptional({ maxLength: 150 })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  nombre?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  descripcion?: string | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  tipo_producto?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsNumber()
  @MontoMaximo()
  precio_venta?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  afecto_igv?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  controla_stock?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  disponible_venta?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsInt()
  tiempo_prep_min?: number | null;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(255)
  imagen_url?: string | null;
}
