# Decisiones pendientes de aprobar

Dudas surgidas mientras se desarrollaba sin supervisión en `nightwork`. **Lo que dice «Respuesta sugerida» es lo que ya está hecho en esa rama**, salvo que se indique otra cosa. Si prefieres otra opción, dime el número.

| # | Pregunta | Respuesta sugerida | Rama |
|---|---|---|---|
| 1 | ¿Se suben a GitHub `nightwork` y sus subramas? | Sí, cuando las hayas visto. De momento están solo en este PC, porque no pediste subirlas | `nightwork` |
| 2 | Las subramas se llaman `nightwork-fase-x` y no `nightwork/fase-x`. ¿Vale? | Sí. Git no permite que una rama y una carpeta de ramas se llamen igual | `nightwork` |
| 3 | La prueba `test_c04_cutting_keeps_length_and_mass` falla desde antes. ¿La arreglo? | Sí, en un cambio aparte. No la he tocado porque dijiste «Ahora no» | `nightwork-fase-d6` |
| 4 | Dibujar un frame está justo en el límite (4,49 de 4,5 ms). ¿Se baja la hierba? | No todavía: medir antes en un PC modesto | `nightwork-fase-d6` |
| 5 | ¿Con qué herramientas se empieza una partida nueva? | Pala, motosierra y manos. La motosierra hace falta para el tronco del camino. Las demás se compran | `nightwork-fase-e` |
| 6 | ¿Qué pasa con las herramientas de las partidas que ya existen? | Conservan las siete que tenían. Solo tienen que comprar el cabrestante y las planchas | `nightwork-fase-e` |
| 7 | ¿Son buenos los precios (de 80 a 600 €)? | Sí para empezar: con los dos primeros encargos ya se compran dos o tres. Se ajustan después de jugar | `nightwork-fase-e` |
| 8 | ¿El rescate con R se paga? | Sí: 80 €, con confirmación y nunca más de lo que se tenga. En la fase D se dijo que R desaparecería, pero sin él una partida podría quedar bloqueada | `nightwork-fase-e` |
| 9 | ¿El taller va en un banco de trabajo al aire libre junto a la cabaña? | Sí. Un garaje con interior sería mucho más trabajo y no cambia lo que se hace en él | `nightwork-fase-e` |
| 10 | ¿Los kits se gastan y hay que comprarlos (40 y 80 €)? | Sí. Se empieza con uno de neumáticos para que el primer pinchazo no arruine el viaje | `nightwork-fase-f` |
| 11 | ¿Alguna avería debe dejar el vehículo inmóvil? | No. Siempre vuelve a casa sin carga, más despacio. Lo contrario solo obligaría a pagar el rescate | `nightwork-fase-f` |
| 12 | ¿Se ve el daño en la carrocería? | No de momento: hacen falta modelos abollados. El GDD ya lo deja para más adelante | `nightwork-fase-f` |
| 13 | ¿Entran combustible, gato y compresor en esta versión? | No. Añaden gestión sin mejorar todavía lo que hace especial al juego, que es el terreno | `nightwork-fase-f` |
| 14 | Los sonidos están generados por cálculo y no son grabaciones reales, como se aprobó. ¿Valen? | Sí como primera versión, hasta que los escuches. Si alguno no convence (lo más probable es el motor), dime cuál y busco una grabación libre; necesito tu permiso para descargarla | `nightwork-fase-g-sonido` |
| 15 | La música también es generada: una guitarra sencilla al llegar al refugio y al cobrar. ¿Se queda? | Sí, y si no gusta se quita: son dos líneas en `interface_audio.gd` | `nightwork-fase-g-sonido` |
| 16 | ¿Las vallas y señales rotas se pueden reparar o cuestan dinero? | Se reparan con madera: se arrastra un tronco de 18 kg o más hasta lo roto y se pulsa E. No cuesta dinero | `nightwork-fase-g-vallas` |
| 17 | El encargo de arreglar el primer barro paga 500 € y pide el 70 % del tramo firme para un vehículo vacío. Son unos 800 kg de grava, dos viajes. ¿Es lo justo? | Sí. Exigirlo para uno cargado pedía más de 1.200 kg y se hacía largo. Las dos cifras se cambian en `resources/contracts/road.tres` | `nightwork-fase-g-vallas` |
| 18 | ¿Son justos los precios de venta? | Sí para empezar: la mitad del precio por herramientas y repuestos, y 3, 12 y 15 € cada 100 kg de tierra, grava y madera. Un encargo debe pagar siempre más que vender | `nightwork-fase-h` |
| 19 | ¿Se pueden vender la pala, la motosierra y las manos? | No. Sin ellas una partida podría quedarse sin forma de seguir | `nightwork-fase-h` |
| 20 | La música y el ambiente nuevos también están generados por cálculo y no los he podido escuchar. ¿Valen? | Sí hasta que los oigas. Si no convencen, busco grabaciones libres; necesito tu permiso para descargarlas | `nightwork-fase-h` |
| 21 | ¿Las marcas de los encargos se ven siempre? | Sí mientras el encargo está en curso. Si molestan al trabajar, se pueden enseñar solo de cerca | `nightwork-fase-h` |
| 22 | ¿Qué animaciones bloquean al jugador? | Subir, bajar, cargar, descargar, volcar y agarrar un tronco. Reparar y soltar un tronco, no: conviene poder dejarlos | `nightwork-fase-h` |
| 23 | ¿La conducción es una simulación accesible? | Sí: el suelo, el peso y los neumáticos importan de verdad, pero el cambio es automático y siempre se puede pedir un rescate | `nightwork` |
| 24 | ¿El mundo son regiones separadas o un mapa continuo? | Regiones separadas, con su clima y sus encargos. Se viaja desde el mapa con el vehículo aparcado. Un mapa continuo obligaría a leer del disco al conducir | `nightwork` |
| 25 | ¿Los vehículos son ficticios? | Sí, los cinco. No hace falta ninguna licencia | `nightwork` |
| 26 | ¿Se queda Godot 4.8 para el juego completo (DEC-008)? | Sí. El terreno, cinco regiones y el guardado caben con margen | `nightwork` |
| 27 | ¿Cuál es el PC mínimo? | Sin respuesta todavía: hay que medir en uno modesto. La calidad Baja es la que menos exige | `nightwork` |
| 28 | ¿El dinero compra y la reputación abre? | Sí. Hay cinco niveles; el valle es el primero y el territorio perdido pide el último | `nightwork` |
| 29 | ¿Las mejoras y la pintura valen para todos los vehículos? | Sí: se compran una vez y pasan al que cojas. Las averías, los golpes y el combustible son de cada uno | `nightwork` |
| 30 | ¿Son buenos los precios de los vehículos (1.600, 3.200, 4.800 y 6.500 €)? | Sí para empezar. Se cambian en `resources/vehicles/` | `nightwork` |
| 31 | Los vehículos grandes comparten cabina con el compacto. ¿Vale? | Sí: así sirven todas las animaciones. Al subir a los más altos, el personaje da un pequeño salto. Cabinas propias serían trabajo de modelado aparte | `nightwork` |
| 32 | ¿Quedarse sin combustible debe dejarte parado? | Sí, con aviso antes y el rescate de siempre. Es lo contrario de lo decidido en la 13, porque el documento de pendientes lo pedía | `nightwork` |
| 33 | ¿Un día dura unos 33 minutos? | Sí: 26 de día y 7 de noche | `nightwork` |
| 34 | ¿Descargo las plantillas de exportación de Godot para generar el `.exe`? | Sí, el 31-12-2026. El paquete completo pesa 1.351 MB; se bajaron solo las de Windows de 64 bits | `nightwork` |
| 35 | ¿El mapa enseña desde el principio el trazado del camino? | Sí, a trazos: sin él no se sabría ni hacia dónde salir. Las partidas anteriores conservan el mapa entero | `nightwork` |
| 36 | ¿Se quedan el mapa con M y el minimapa? | Sí. El minimapa enseña lo mismo que el mapa de papel, así que también empieza en blanco, y se puede quitar en Opciones | `nightwork` |
| 37 | ¿La previsión del tiempo puede fallar? | No. Una previsión que falla convertiría en suerte lo que debe ser una decisión | `nightwork` |
| 38 | ¿Un camino de troncos vale como arreglo definitivo? | Sí. Cuesta más trabajo que la grava, porque hay que talar, cortar y arrastrar unos 20 trozos para el primer barro | `nightwork` |
| 39 | Si la furgoneta se atasca, ¿se devuelve lo cobrado o baja la reputación? | No: solo se pierde parte del extra. Si nadie la ayuda en unos minutos, vienen a por ella | `nightwork` |
| 40 | ¿La furgoneta solo tiene tracción trasera? | Sí. Con las cuatro ruedas pasaba también por el barro sin arreglar y no probaba nada | `nightwork` |
| 41 | ¿Niveles y pagos de los encargos del refugio (420, 650 y 780 €)? | Sí para empezar. Se cambian en `resources/contracts/refuge_*.tres` | `nightwork` |
| 42 | ¿La furgoneta necesita un modelo propio? | Más adelante. Ahora es el todoterreno de trabajo pintado de blanco y con cajas | `nightwork` |
| 43 | ¿«Depositar» deja de ser una herramienta? | Sí, lo pediste: es solo el clic derecho. En las partidas anteriores, quien no había cambiado los huecos recibe el orden nuevo; quien sí, se queda con ese hueco libre | `nightwork` |
| 44 | ¿Qué época representa cada región? | Valle, verano; bosque salvaje, otoño; altos de roca, ocre y ralo; paso helado, invierno, con hojas secas; territorio perdido, seco. Se cambia en el apartado Aspecto del bosque de cada escena | `nightwork` |
| 45 | ¿Las partidas anteriores reciben el suelo irregular? | No: guardan su propio suelo. Sale al empezar una partida o al entrar por primera vez en una región | `nightwork` |
| 46 | ¿Cuántas piedras se quitan del camino? | Un 30 % en todas las regiones | `nightwork` |
