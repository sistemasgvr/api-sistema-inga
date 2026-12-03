import { HttpException, HttpStatus } from '@nestjs/common';

/**
 * Bloqueo temporal por clave (IP) tras varios fallos seguidos. En memoria: basta
 * para una sola instancia de la API y se reinicia con ella.
 */
export class LimiteIntentos {
  private readonly fallos = new Map<
    string,
    { cantidad: number; hasta: number }
  >();

  constructor(
    private readonly maximo: number,
    private readonly ventanaMs: number,
    private readonly ahora: () => number = Date.now,
  ) {}

  /** Lanza 429 si la clave está bloqueada. */
  verificar(clave: string) {
    const registro = this.fallos.get(clave);
    if (!registro) return;
    if (registro.hasta <= this.ahora()) {
      this.fallos.delete(clave);
      return;
    }
    if (registro.cantidad >= this.maximo) {
      const minutos = Math.ceil((registro.hasta - this.ahora()) / 60_000);
      throw new HttpException(
        `Demasiados intentos fallidos. Intente de nuevo en ${minutos} minuto(s).`,
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  }

  registrarFallo(clave: string) {
    const ahora = this.ahora();
    const previo = this.fallos.get(clave);
    const vigente = previo && previo.hasta > ahora;
    this.fallos.set(clave, {
      cantidad: vigente ? previo.cantidad + 1 : 1,
      hasta: ahora + this.ventanaMs,
    });
    // Evita que el mapa crezca sin fin con IPs que ya no vuelven.
    if (this.fallos.size > 10_000) {
      for (const [k, v] of this.fallos)
        if (v.hasta <= ahora) this.fallos.delete(k);
    }
  }

  limpiar(clave: string) {
    this.fallos.delete(clave);
  }
}
