# Far Far West Mods

Mods en Lua para [Far Far West](https://store.steampowered.com/app/3124540/), hechos con UE4SS.

El objetivo es **Los Cuatro Jinetes**: un combate contra cuatro versiones del Horseman (Peste, Guerra, Hambre y Muerte) a la vez.

## Mods

| Mod | Qué hace | Teclas | Estado |
|---|---|---|---|
| `JinetesEscaner` | Guarda en `jinetes_escaneo.txt` los personajes presentes en la partida, con sus propiedades y funciones. Solo lee datos. | `F7` escanear | Funciona en 0.4.0.2 |
| `JinetesPrueba` | Hace aparecer un Horseman delante del jugador, con un máximo de 4 a la vez. Solo en solitario. | `F8` aparecer, `F6` retirar | Funciona en 0.4.0.2 |
| `CuatroJinetes` | Combate contra los cuatro jinetes a la vez. Solo en solitario. | `F5` empezar, `F6` cancelar, `F4` probar el jefe de la misión | Combate y aspecto probados en 0.4.0.2; jefe de misión y macho cabrío, pendientes |

`JinetesEscaner` no muestra nada en pantalla: el archivo se crea en `Binaries/Win64`.

### Los cuatro jinetes

Valores respecto a un Horseman normal. Se cambian al principio de `mods/CuatroJinetes/Scripts/main.lua`.

| Jinete | Vida | Tamaño | Velocidad | Daño | Color | Sombrero | Efecto |
|---|---|---|---|---|---|---|---|
| Peste | x7 | x1,25 | x0,7 | x1,0 | Verde | Bruja | Ácido |
| Guerra | x5 | x1,0 | x1,4 | x1,3 | Rojo | Toro | Fuego |
| Hambre | x3,5 | x0,85 | x1,2 | x0,9 | Ámbar | Granjero | Moscas |
| Muerte | x7 | x1,4 | x1,0 | x1,2 | Morado | Sepulturero | Vudú |

- Muerte es invencible hasta que caen los otros tres; entonces su aura pasa a blanco.
- Por cada jinete que cae, los que quedan ganan un 15 % de daño y un 10 % de velocidad.
- Color, sombrero y efecto usan piezas que ya vienen en el juego. Cada parte se desactiva al principio de `Scripts/aspecto.lua`.
- Peste monta un cuervo gigante, Guerra un búfalo esquelético y Muerte un macho cabrío negro (`Scripts/montura.lua`). El caballo original se oculta, pero la zona donde reciben daño sigue siendo la suya. El ritmo, la inclinación y el rebote se ajustan al principio de ese archivo.
- `brillo` y `aura`, en la ficha de cada jinete, cambian la fuerza del color y el tamaño del halo. Guerra lleva más porque el rojo se ve más apagado.
- `DIFICULTAD`, en `Scripts/main.lua`, multiplica la vida de los cuatro.

### Poderes

Los poderes están en `Scripts/poderes.lua`. Solo un jinete usa el suyo a la vez, y antes brilla más durante un segundo.

| Jinete | Ataque favorito | Poder | Cómo se evita |
|---|---|---|---|
| Peste | Misiles | Charcos de ácido que te persiguen; dos cuervos | No pararse |
| Guerra | Golpes | Embestida que deja fuego; por debajo del 40 % de vida se enfurece | Apartarse a un lado |
| Hambre | Teletransporte | Hambruna: a menos de 9 m te ralentiza, te quita vida y se cura | Alejarse |
| Muerte | Invocación | Espectros; cuando se queda sola, la Siega: meteoritos y una onda | Salir de los círculos y saltar la onda |

- Cuando cae un jinete, Muerte hereda una versión débil de su poder.
- `F3` adelanta el siguiente poder, para probar.
- El daño, las pausas y los tamaños se ajustan al principio del archivo. `DANO` multiplica el daño de todos los poderes.

### Jefe final de misión

En solitario, uno de los contratos del mapa de misiones lleva el cartel de SE BUSCA de Los Cuatro Jinetes (`Scripts/cartel.lua`). En esa misión salen ellos como jefe final (`Scripts/mision.lua`); las demás conservan el suyo. Se completa el objetivo principal, se activa el altar y salen ellos en lugar del jefe original. Muerte es el jefe oficial: cuando muere, la misión sigue como siempre.

- Los dibujos son propios y están en `imagenes/`: el cartel, el icono del mapa y el marcador del jefe dentro de la misión. Van en blanco porque el juego les da color; se pueden cambiar si se respeta el tamaño (400×120 el cartel, 128×128 los otros dos).
- `PROBABILIDAD`, en `cartel.lua`, decide cada cuánto aparece el cartel al generarse contratos (`1.0` = siempre).
- `SOLO_CON_CARTEL = false`, en `mision.lua`, hace que salgan en todas las misiones.
- Si hay más jugadores, se queda el jefe original.
- `F4` lleva a la arena y activa al jefe sin hacer el objetivo principal. Es solo para probar: la misión puede no cerrarse bien.
- `F6` en este combate retira a los otros tres y permite matar a Muerte.

## Instalador y actualizaciones

`instalador/` contiene lo necesario para otra persona: `Instalar.bat` busca el juego, copia las partidas, coloca los dos paquetes de UE4SS descargados de Nexus, instala el mod y crea un acceso directo. Ese acceso directo comprueba `publicado.json` antes de abrir el juego y, si hay una versión nueva, la descarga, verifica la huella SHA-256 de cada archivo y avisa de las novedades.

- Los cambios en `main` no llegan a nadie hasta que se publican: `python3 herramientas/publicar.py 1.2.0 "Novedad"` y `git push`.
- El instalador necesita que el repositorio sea público.
- El zip que se reparte lleva además `UE4SS-FarFarWest.zip`, el paquete original de [anro](https://www.nexusmods.com/farfarwest/mods/2), que permite redistribuirlo citándolo. El Hotfix de BattleBradley no se incluye: hay que descargarlo de Nexus.
- Quien pueda escribir en este repositorio puede cambiar lo que se ejecuta en los PC que usan el instalador.

## Requisitos

Estos paquetes son de otros autores y no se incluyen aquí. Instálalos en este orden:

1. [UE4SS for FarFarWest](https://www.nexusmods.com/farfarwest/mods/2), versión 3.0.1.1183.
2. [UE4SS Fishmas Hotfix](https://www.nexusmods.com/farfarwest/mods/133), necesario desde el parche del 3 de diciembre de 2026. Hay que poner también `HookProcessInternal = 0` en `ue4ss/UE4SS-settings.ini`, como indica su README.

## Instalación

1. Cierra el juego y haz una copia de `%LOCALAPPDATA%\FarFarWest\Saved\SaveGames`.
2. Copia las carpetas de `mods/` en `FarFarWest/Binaries/Win64/ue4ss/Mods/`, dentro de la carpeta de instalación del juego.
3. Abre el juego. En `ue4ss/UE4SS.log` debe aparecer una línea `Cargado` por cada mod.

La estructura final de cada mod es:

```
ue4ss/Mods/JinetesPrueba/
  enabled.txt
  Scripts/main.lua
```

Para desactivar un mod, borra su `enabled.txt`. Para jugar sin ningún mod de UE4SS, quita `dwmapi.dll` de `Binaries/Win64`.

## Plan

- [x] Encontrar la clase del Horseman (`BP_Enemy_Cryptic_Horseman_C`)
- [x] Hacer aparecer un Horseman con una tecla
- [x] Sacar los cuatro con vida, tamaño y velocidad distintos
- [x] Dar a cada jinete su color, sombrero y efecto
- [ ] Cambiar las monturas (búfalo de Guerra listo; cuervo de Peste y macho cabrío de Muerte, pendientes de confirmar)
- [ ] Jefe final de misión (hecho, falta probarlo)
- [ ] Cartel en el mapa de misiones (hecho, falta probarlo)
- [ ] Poderes de cada jinete (hechos, falta probarlos)
- [ ] Cooperativo (de momento solo funciona en solitario)
- [ ] Añadir la recompensa

## Aviso

Mods no oficiales, sin relación con Evil Raptor ni Fireshine Games. Una actualización del juego puede romper UE4SS o estos mods.
