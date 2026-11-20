# Diseño de My VPS Control

La pantalla **Servidores** se abre en **Prioridad**. El orden pone incidentes actuales y fallos de conexión antes de los avisos guardados. **Grupos** mantiene la organización definida por el usuario. **Favoritos** muestra la misma información para los perfiles seleccionados. Cada fila combina nombre, estado, hora relativa y medidas disponibles.

El detalle abre con el resultado de la consulta y la identidad SSH. Los avisos preceden a los recursos. Las listas de inventario se abren bajo demanda. **Alertas** distingue fallos de conexión, señales de lecturas recientes y señales de lecturas guardadas. **Ajustes** agrupa salud, llaves, datos y conexión.

| Token | Valor | Aplicación |
| --- | --- | --- |
| Fondo | `#0D161B` | Agrupación y separación de secciones. |
| Superficie | `#18252C` | Filas de contenido. |
| Navegación | `#101C22` | Barras del sistema y selector de flota. |
| Acción | `#77E0CF` | Interacción y selección. |
| Texto | `#EFF7F7` | Información principal. |
| Texto secundario | `#AAC0C5` | Contexto, edad y medidas auxiliares. |
| Separador | `#384D56` | Límites de filas. |
| Salud | `#8BD9A1` | Medidas dentro del umbral y verificación. |
| Atención | `#FFCC72` | Avisos que requieren revisión. |
| Crítico | `#FFA49B` | Incidentes y medidas críticas. |

Las filas usan los estilos `Headline`, `Body` y `Footnote` de UIKit y permiten varias líneas. La composición se ajusta al ancho disponible con Auto Layout. Una barra de progreso complementa el valor numérico de disco y RAM. Las secciones usan navegación, selectores y alertas nativos.
