# PrimerJuego2D

## Descripción general

Prototipo 2D de exploración de un laberinto. Actualmente contiene un nivel: el jugador debe recoger una llave para abrir la puerta y llegar a la zona `Meta` para mostrar el cartel de victoria.

## Estructura del proyecto

- `project.godot`: configuración del proyecto; declara Godot 4.7 y el renderizador GL Compatibility.
- `levels/nivel_1.tscn`: nivel del laberinto, con jugador, llave, salida, muros y antorchas.
- `scenes/torch_wall.tscn`: escena reutilizable de una antorcha de pared.
- `scripts/`: scripts de efectos visuales del laberinto (`dungeon_visuals.gd`), lógica de salida y victoria (`salida_nivel.gd`) y antorchas (`torch_wall.gd`).
- `assets/player_adventurer.svg`: sprite del personaje aventurero.
- `player.tscn` y `player.gd`: escena y lógica del jugador, incluido su HUD.
- `llave.tscn` y `llave.gd`: escena y lógica de recogida de la llave.
- `shaders/`: sombreadores para el piso de losas y los muros de piedra.

## Mecánicas y elementos actuales

- El jugador se mueve con las acciones `ui_left`, `ui_right`, `ui_up` y `ui_down`, a una velocidad configurada de 200.
- Al tocar `Llave`, la recoge, desaparece y aparece un mensaje en pantalla.
- `Puerta` bloquea el paso al inicio. Recoger la llave la abre; intentar salir sin ella muestra un aviso.
- La victoria solo se activa al llegar a `Meta` con la llave. Entonces se muestra un cartel de victoria en el HUD.
- El personaje usa el sprite `player_adventurer.svg`. Las antorchas de `torch_wall.tscn` combinan luz, partículas y una llama dibujada por script.
- El nivel también incluye un piso y muros con sombreadores para sus detalles visuales.

## Abrir y ejecutar

1. Abre Godot 4.7.2 y selecciona **Importar/Abrir proyecto**.
2. Selecciona la carpeta del proyecto o su archivo `project.godot`.
3. En el panel **Sistema de archivos**, abre `levels/nivel_1.tscn`.
4. Ejecuta la escena actual con **F6**.
