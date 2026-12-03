import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsBoolean,
  IsEmail,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';
import { PIN_MENSAJE, PIN_REGEX } from '../../../common/helpers/pin.helper';

export class LoginDto {
  @ApiPropertyOptional({
    example: 'geraldine@gmail.com',
    description: 'Correo electrónico. Obligatorio si no se envía el PIN.',
  })
  @ValidateIf((o: LoginDto) => !o.pin)
  @IsEmail({}, { message: 'El correo electrónico no es válido' })
  @IsNotEmpty()
  @MaxLength(150)
  email?: string;

  @ApiPropertyOptional({
    example: '123456',
    description: 'Contraseña. Obligatoria si no se envía el PIN.',
  })
  @ValidateIf((o: LoginDto) => !o.pin)
  @IsString()
  @IsNotEmpty({ message: 'Ingresa la contraseña o el PIN' })
  password?: string;

  @ApiPropertyOptional({
    example: '1234',
    description:
      'PIN del usuario (único). Basta por sí solo: si se envía, se ignoran correo y contraseña.',
  })
  @IsOptional()
  @IsString()
  @Matches(PIN_REGEX, { message: PIN_MENSAJE })
  pin?: string;

  @ApiPropertyOptional({
    example: true,
    description:
      'Mantiene la sesión abierta por más tiempo (JWT_REMEMBER_EXPIRES_IN)',
  })
  @IsOptional()
  @IsBoolean()
  rememberMe?: boolean;

  @ApiPropertyOptional({ example: '192.168.1.1' })
  @IsOptional()
  @IsString()
  @MaxLength(45)
  ip?: string;

  @ApiPropertyOptional({ example: 'Mozilla/5.0...' })
  @IsOptional()
  @IsString()
  @MaxLength(512)
  userAgent?: string;
}

export class CambiarSucursalDto {
  @ApiProperty({
    example: 2,
    description: 'Sucursal asignada al usuario en la que va a trabajar',
  })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  idSucursal!: number;
}
