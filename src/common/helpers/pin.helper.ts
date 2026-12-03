import { createHmac } from 'crypto';
export const PIN_REGEX = /^\d{4,6}$/;
export const PIN_MENSAJE = 'El PIN debe tener de 4 a 6 dígitos numéricos';

export function huellaPin(pin: string): string {
  const secreto = process.env.PIN_SECRET || process.env.JWT_SECRET;
  if (!secreto) throw new Error('Falta PIN_SECRET o JWT_SECRET');
  return createHmac('sha256', secreto).update(pin).digest('hex');
}
