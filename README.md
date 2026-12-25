# Far Far West Mods

Mods en Lua para [Far Far West](https://store.steampowered.com/app/3124540/), hechos con UE4SS.

El objetivo es **Los Cuatro Jinetes**: un combate contra cuatro versiones del Horseman (Peste, Guerra, Hambre y Muerte) a la vez.

## Mods

| Mod | Qué hace | Teclas | Estado |
|---|---|---|---|
| `JinetesEscaner` | Guarda en `jinetes_escaneo.txt` los personajes presentes en la partida, con sus propiedades y funciones. Solo lee datos. | `F7` escanear | Funciona en 0.4.0.2 |
| `JinetesPrueba` | Hace aparecer un Horseman delante del jugador, con un máximo de 4 a la vez. Solo en solitario. | `F8` aparecer, `F6` retirar | Pendiente de probar en el juego |

`JinetesEscaner` no muestra nada en pantalla: el archivo se crea en `Binaries/Win64`.

## Requisitos

Estos paquetes son de otros autores y no se incluyen aquí. Instálalos en este orden:

1. [UE4SS for FarFarWest](https://www.nexusmods.com/farfarwest/mods/2), versión 3.0.1.1183.
2. [UE4SS Fishmas Hotfix](https://www.nexusmods.com/farfarwest/mods/133), necesario desde el parche del 3 de diciembre de 2026. Hay que poner también `HookProcessInternal = 0` en `ue4ss/UE4SS-settings.ini`, como indica su README.

## Instalación

1. Cierra el juego y haz una copia de `%LOCALAPPDATA%\FarFarWest\Saved\SaveGames`.
2. Copia las carpetas de `mods/` en `FarFarWest/Binaries/Win64/ue4ss/Mods/`, dentro de la carpeta de instalación del juego.
3. Abre el juego. En `ue4ss/UE4SS.log` debe aparecer `[JinetesEscaner] Cargado` y `[JinetesPrueba] Cargado`.

La estructura final de cada mod es:

```
ue4ss/Mods/JinetesPrueba/
  enabled.txt
  Scripts/main.lua
```

Para desactivar un mod, borra su `enabled.txt`. Para jugar sin ningún mod de UE4SS, quita `dwmapi.dll` de `Binaries/Win64`.

## Plan

- [x] Encontrar la clase del Horseman (`BP_Enemy_Cryptic_Horseman_C`)
- [ ] Hacer aparecer un Horseman con una tecla
- [ ] Sacar los cuatro con vida, tamaño y velocidad distintos
- [ ] Añadir poderes, fases y recompensa

## Aviso

Mods no oficiales, sin relación con Evil Raptor ni Fireshine Games. Una actualización del juego puede romper UE4SS o estos mods.
