<img src="docs/media/icon-rounded.svg" width="72" height="72" alt="">

# My VPS Control

Panel nativo para administrar tus VPS por SSH desde un iPad con iOS 8 y jailbreak.

<img src="docs/media/flujo.svg" width="680" alt="Flujo de servidores, métricas y acciones en My VPS Control">

## Uso

1. Importa una llave SSH en **Ajustes → Llaves SSH**.
2. Añade un perfil en **Servidores** y verifica la huella del host antes de conectar.
3. Consulta CPU, memoria, disco, alertas y servicios. Las acciones de Docker y servicios solicitan confirmación.

El Llavero de iOS protege las llaves. La app guarda la última lectura para que puedas ver cuándo quedó desactualizada.

## Compilar

Con Theos y el SDK iOS 16.5 preparado para ARMv7, ejecuta `bash app/build.sh`. El paquete queda en `app/artifacts/`. El iPad necesita OpenSSH.

[Guía de conexión y seguridad](docs/guia.md) · [Versiones y cambios](https://github.com/TaisenDev/my-vps-control/releases)

Creado por [TaisenDev](https://github.com/TaisenDev).
