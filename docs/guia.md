# My VPS Control

Panel nativo para administrar VPS propias desde un iPad con iOS 8.4.1 y jailbreak. Objective-C, UIKit, Theos y OpenSSH.

## Uso

1. Copia una llave privada PEM u OpenSSH sin frase de paso a `Documentos/Imports` mediante el intercambio de archivos por USB. En **Ajustes → Llaves SSH → Importar llave**, selecciónala para guardarla en el Llavero de iOS.
2. En **Servidores**, pulsa **+** para añadir el host, el usuario SSH y la llave. Asigna un grupo si te ayuda a organizar tus perfiles.
3. Abre la VPS y compara la huella que muestra el iPad con la de tu servidor antes de verificarla. **Consultar** actualiza de forma secuencial los perfiles verificados. **Detener** cancela las consultas pendientes.
4. Usa **Prioridad**, **Grupos** y **Favoritos** para revisar la flota. **Alertas** reúne fallos de conexión y avisos calculados a partir de las lecturas. Selecciona un aviso para abrir la VPS correspondiente.

El resumen indica la edad de la última lectura, incluyendo cuando una consulta posterior falla. El detalle separa recursos de inventario y permite desplegar Docker, servicios de aplicación y unidades base de systemd. Los contenedores y los servicios de aplicación tienen acciones de inicio, detención y reinicio con confirmación. Los logs de Docker se consultan a petición, con un máximo de 100 líneas de la última hora y 32 KiB de salida.

Los avisos se generan por uso de disco y memoria, estados problemáticos de contenedores, unidades systemd fallidas e inventario inaccesible. El disco avisa al 80 % de forma predeterminada y la memoria al 85 %. Ambos umbrales son configurables desde **Ajustes**. El nivel crítico se activa 10 puntos porcentuales por encima, con un máximo del 98 %. Un contenedor detenido o una unidad inactiva por sí sola no se considera una falla.

## Datos y conexión

- La actualización conserva el identificador Debian, el bundle, el acceso al Llavero y el formato de perfiles. Los favoritos se guardan en el perfil. Las lecturas se guardan en la caché protegida del contenedor de la app y se pueden borrar desde Ajustes. Al cambiar la identidad SSH de un perfil se descarta su lectura anterior.
- La conexión selecciona la clave pública del servidor que coincide con la huella aprobada. Si cambia la huella, confirma el cambio por otro medio antes de olvidarla en el editor de perfiles.
- Las llaves se guardan con `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. OpenSSH recibe una copia temporal protegida y con permisos `0600`. Una exportación explícita crea un archivo privado en `Documentos/Exports`. Recupéralo por USB y elimina esa copia del iPad.
- Las consultas se ejecutan bajo demanda mientras la app está activa. Los logs se muestran en memoria. Las acciones ejecutan operaciones predefinidas para recursos del inventario. Usan los permisos SSH existentes y `sudo -n` cuando corresponde.

## Compilación

Desde WSL, con Theos, un toolchain armv7 y un SDK iOS 16.5 parcheado para iOS 8. Sitúa la caché de WSL en su sistema de archivos Linux.

```sh
export THEOS=/ruta/a/theos
bash app/build.sh
```

El script prepara la compilación en el directorio de caché de WSL y copia el `.deb` a `app/artifacts/`. Allí queda listo para instalarlo manualmente en el dispositivo. El iPad necesita OpenSSH con `/usr/bin/ssh` y `/usr/bin/ssh-keyscan`.

`python3 tools/check_transport.py` comprueba el formato de las métricas y el límite de logs con comandos simulados, sin conectarse a un servidor.

## Código

| Directorio | Responsabilidad |
| --- | --- |
| `app/App` | Arranque, pestañas y navegación. |
| `app/Domain` | Identidad de perfiles, políticas de salud y formatos de métricas. |
| `app/Data` | Perfiles, caché, llaves e importación de archivos. |
| `app/Infrastructure/SSH` | Procesos, huellas, comandos acotados y análisis de lecturas. |
| `app/Design` | Colores semánticos, estilos y filas reutilizables. |
| `app/Features` | Servidores, alertas, resumen, acciones, perfiles y ajustes. |

Autoría de TaisenDev.

## Releases

Las versiones y los cambios de cada versión se publican en [GitHub Releases](https://github.com/TaisenDev/my-vps-control/releases).
