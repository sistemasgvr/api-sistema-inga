import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMinSize,
  IsArray,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
  MinLength,
  Min,
} from 'class-validator';
import { AuditoriaDto } from '../../../common/dto/auditoria.dto';
import { PIN_MENSAJE, PIN_REGEX } from '../../../common/helpers/pin.helper';

export class CreateUsuarioDto extends AuditoriaDto {
  @ApiProperty({ description: 'Trabajador titular de la cuenta' })
  @IsInt()
  @Min(1)
  idTrabajador!: number;

  @ApiProperty({ example: 'jperez', maxLength: 50 })
  @IsString()
  @IsNotEmpty()
  @MaxLength(50)
  username!: string;

  @ApiProperty({ example: 'MiClave123', minLength: 8 })
  @IsString()
  @IsNotEmpty()
  @MinLength(8)
  @MaxLength(100)
  password!: string;

  @ApiPropertyOptional({
    example: '1234',
    description: 'PIN de ingreso (4 a 6 dígitos), único entre usuarios',
  })
  @IsOptional()
  @IsString()
  @Matches(PIN_REGEX, { message: PIN_MENSAJE })
  pin?: string;

  @ApiPropertyOptional({
    example: [1, 2],
    description: 'IDs de roles asignados',
  })
  @IsOptional()
  @IsArray()
  @IsInt({ each: true })
  rolesIds?: number[];
  @ApiPropertyOptional({
    example: [1, 2],
    description:
      'Sucursales en las que trabaja (todas de la empresa del trabajador)',
  })
  @IsOptional()
  @IsArray()
  @ArrayMinSize(1, { message: 'Asigne al menos una sucursal' })
  @IsInt({ each: true })
  sucursalesIds?: number[];

  @ApiPropertyOptional({
    example: 1,
    description:
      'Sucursal predeterminada al iniciar sesión (una de sucursalesIds)',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  idSucursalPredeterminada?: number;
}

export class UpdateUsuarioDto extends AuditoriaDto {
  @ApiPropertyOptional({ maxLength: 50 })
  @IsOptional()
  @IsString()
  @MaxLength(50)
  username?: string;

  @ApiPropertyOptional({ minLength: 8, maxLength: 100 })
  @IsOptional()
  @IsString()
  @MinLength(8)
  @MaxLength(100)
  password?: string;

  @ApiPropertyOptional({
    example: '1234',
    description: 'PIN de ingreso (4 a 6 dígitos), único entre usuarios',
  })
  @IsOptional()
  @IsString()
  @Matches(PIN_REGEX, { message: PIN_MENSAJE })
  pin?: string;

  @ApiPropertyOptional({
    example: [1, 2],
    description: 'IDs de roles asignados',
  })
  @IsOptional()
  @IsArray()
  @IsInt({ each: true })
  rolesIds?: number[];
  @ApiPropertyOptional({
    example: [1, 2],
    description:
      'Sucursales en las que trabaja (todas de la empresa del trabajador)',
  })
  @IsOptional()
  @IsArray()
  @ArrayMinSize(1, { message: 'Asigne al menos una sucursal' })
  @IsInt({ each: true })
  sucursalesIds?: number[];

  @ApiPropertyOptional({
    example: 1,
    description:
      'Sucursal predeterminada al iniciar sesión (una de sucursalesIds)',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  idSucursalPredeterminada?: number;
}
