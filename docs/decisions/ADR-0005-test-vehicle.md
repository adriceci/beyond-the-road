# ADR-0005 — Vehículo de prueba

**Estado:** Aceptada para el spike  
**Fecha:** 30-12-2026  
**Relacionado con:** apartado 12 de la [especificación](../technical-spike-01.md)

## Decisión

Un `RigidBody3D` con cuatro ruedas simuladas con rayos, en lugar de `VehicleBody3D`.

Para deformar el suelo hacen falta la carga y el deslizamiento de cada rueda, y `VehicleBody3D` no expone la carga. El modelo propio los calcula de forma explícita:

- **Suspensión:** muelle y amortiguador. Su fuerza es la carga sobre el suelo y se aplica según la normal del contacto, por lo que las paredes de un surco empujan la rueda hacia dentro.
- **Neumático:** la fuerza necesaria para no deslizar, limitada por la adherencia. Si el motor la supera, la rueda patina.
- **Dosificar:** en 4x4 y en reductora el motor solo da a cada rueda lo que agarra y 1 m/s de giro de más (`Drivetrain.SPARE_SPIN`). Si se insiste 1,5 s sin avanzar, las ruedas patinan libres. En tracción trasera patinan siempre que sobra fuerza.
- **Suelo:** la humedad reduce la adherencia, y un suelo que no aguanta la presión del neumático aumenta la resistencia a rodar.

## Limitaciones

- Cinco rayos por rueda siguen su perfil a lo largo, pero no a lo ancho: no detecta el roce lateral del neumático.
- Diferenciales, marchas y curva de deslizamiento quedan fuera del spike.
- No es una propuesta de conducción definitiva.

**Actualización (fase B):** la carrocería ya no choca como una caja, sino como un casco con los bajos biselados y poca fricción. Con la caja se clavaba en los montones de tierra.

## Cambio en la fase C

Las ruedas también pisan troncos y tocones ([ADR-0009](ADR-0009-clearing.md)). Sobre madera la adherencia es de 0,6 y el suelo de debajo no se deforma.
