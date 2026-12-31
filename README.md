# Los Cuatro Jinetes

![Los Cuatro Jinetes](docs/jinetes.png)

Mod para [Far Far West](https://store.steampowered.com/app/3124540/) que añade un jefe nuevo: **Peste, Guerra, Hambre y Muerte**, cuatro versiones del Horseman que luchan a la vez.

- Cada jinete tiene su color, sombrero, montura, ataques y poderes.
- Uno de los contratos del mapa de misiones lleva su cartel de SE BUSCA. En esa misión son el jefe final.
- También puedes llamarlos con una tecla en cualquier misión.
- De 1 a 4 jugadores.
- Un acceso directo busca versiones nuevas, las descarga y te avisa antes de abrir el juego.

> **Versión 0.12.1, en pruebas.** Hecha para Far Far West 0.4.0.2. En cooperativo, **todos deben tener el mod y la misma versión**.

**Contenido:** [Instalación](#instalación) · [El paso del Hotfix](#el-paso-del-hotfix) · [Cómo se juega](#cómo-se-juega) · [Cooperativo](#cooperativo) · [Los jinetes](#los-jinetes) · [Actualizaciones](#actualizaciones) · [Desinstalar](#desinstalar) · [Problemas](#problemas) · [Ajustes](#ajustes) · [Créditos](#créditos)

## Instalación

Hacen falta Windows, el juego en Steam y dos paquetes de otros autores:

| Paquete | Para qué sirve | Dónde está |
|---|---|---|
| **UE4SS for FarFarWest**, de anro | Permite que el juego cargue mods | [Nexus Mods, n.º 2](https://www.nexusmods.com/farfarwest/mods/2?tab=files) |
| **UE4SS Fishmas Hotfix**, de BattleBradley | Hace que UE4SS arranque con la versión actual del juego | [Nexus Mods, n.º 133](https://www.nexusmods.com/farfarwest/mods/133?tab=files) |

1. Descarga los dos `.zip` de Nexus Mods con **Manual download**. Hace falta una cuenta gratuita. Déjalos en Descargas, **sin descomprimir**.
2. [Descarga este repositorio](https://github.com/SirJavs/Far-Far-West-Mods/archive/refs/heads/main.zip) y descomprímelo.
3. Cierra Far Far West.
4. Abre la carpeta `instalador` y haz doble clic en `Instalar.bat`. Si Windows no lo reconoce, pulsa «Más información» y «Ejecutar de todas formas».
5. Cuando ponga **LISTO**, abre el juego con **«Far Far West con jinetes»**, en el escritorio.

El instalador busca el juego, copia tus partidas, coloca los dos paquetes, descarga el mod y crea el acceso directo.

### El paso del Hotfix

UE4SS dejó de arrancar con el parche del 3 de diciembre de 2026. El Hotfix lo arregla y es **imprescindible**: sin él no funciona ningún mod.

**Con el instalador**, basta con tener el `.zip` del Hotfix en Descargas, en el escritorio o junto a `Instalar.bat`. Si no lo encuentra, abre su página y espera a que lo descargues.

**A mano**, después de instalar UE4SS:

1. Abre el `.zip` del Hotfix y copia su carpeta `FarFarWest` dentro de la carpeta del juego (`steamapps\common\FarFarWest`). Acepta reemplazar los archivos.
2. Comprueba que los `.lua` han quedado en `FarFarWest\Binaries\Win64\ue4ss\UE4SS_Signatures`.
3. Abre `FarFarWest\Binaries\Win64\ue4ss\UE4SS-settings.ini` con el Bloc de notas y deja estas dos líneas así:

   ```ini
   HookProcessInternal = 0
   HookProcessLocalScriptFunction = 1
   ```

Este repositorio no incluye el Hotfix porque su autor no permite subirlo a otros sitios.

<details>
<summary><b>Instalar todo a mano, sin el instalador</b></summary>

1. Cierra el juego y haz una copia de `%LOCALAPPDATA%\FarFarWest\Saved\SaveGames`.
2. Extrae UE4SS en `FarFarWest\Binaries\Win64`. Deben quedar ahí `dwmapi.dll` y la carpeta `ue4ss`.
3. Haz [el paso del Hotfix](#el-paso-del-hotfix).
4. Copia `mods\CuatroJinetes` en `FarFarWest\Binaries\Win64\ue4ss\Mods`.
5. Abre el juego. En `ue4ss\UE4SS.log` debe aparecer `[CuatroJinetes] Cargado`.

Así el mod no se actualiza solo.

</details>

## Cómo se juega

| Tecla | Qué hace |
|---|---|
| `F5` | Llama a los cuatro jinetes delante de ti, dentro de una misión (solo el anfitrión) |
| `F6` | Los retira |
| `F3` | Adelanta el siguiente poder (para probar) |
| `F4` | Te lleva al jefe de la misión (para probar; la misión puede no cerrarse bien) |

**Como jefe final:** busca en el mapa de misiones el cartel de Los Cuatro Jinetes, completa el objetivo principal y activa el altar. El resto de misiones conserva su jefe. Al caer, Muerte suelta la recompensa de cualquier jefe: un plano de arma, dinero y una carta. Los jinetes llamados con `F5` no la dan.

**Reglas del combate:**

- Muerte es invencible hasta que caen los otros tres. Entonces su aura se vuelve blanca.
- Cada jinete que cae da a los demás un 15 % más de daño y un 10 % más de velocidad.
- Muerte hereda una versión débil del poder de cada jinete caído. Importa el orden en que los matas.
- Los jinetes no usan los ataques normales del Horseman: cada uno repite los suyos y, por turnos, lanza un poder más fuerte.
- Solo uno usa su poder a la vez, y antes brilla más durante un segundo.

## Cooperativo

De 2 a 4 jugadores, **todos con el mod y la misma versión**. Lo más fácil es que todos abran el juego con el acceso directo, que lo pone al día.

- El **anfitrión** lleva el combate: el cartel, `F5` y los poderes son cosa suya. Los demás ven a los jinetes con el mismo aspecto.
- El juego ya da más vida a los enemigos cuantos más seáis. Además, con más jugadores hay más charcos, cuervos, espectros y meteoritos, y menos pausa entre poderes.
- Los poderes van cambiando de objetivo. Los charcos, el fuego, la embestida y la hambruna afectan a todos los que pillen.
- El empujón de la embestida solo mueve al anfitrión; los demás reciben el daño, pero no el empujón.

Si entra alguien **sin el mod**, verá Horseman normales y puede que no le cargue la arena del jefe. Para jugar con gente que no lo tiene, el anfitrión puede poner `COOPERATIVO = false` en `Scripts\red.lua`: con más de un jugador, el mod se aparta.

### Barras de vida y munición

- Cada jinete tiene arriba la **barra de vida de los jefes del juego**. La de Muerte se ve apagada mientras es invencible.
- Hay **cajas de munición** al empezar, cuando un jinete pierde un tercio de su vida y cuando cae. Muerte las suelta más a menudo. Si pasa mucho rato sin cajas, o alguien se queda casi seco, llegan más.

## Los jinetes

| Jinete | Color | Montura | Papel |
|---|---|---|---|
| **Peste** | Verde | Cuervo gigante | Llena el suelo de ácido |
| **Guerra** | Rojo | Búfalo esquelético | Va a por ti; por debajo del 40 % de vida se enfurece y ataca más |
| **Hambre** | Ámbar | Caballo original | Te persigue de cerca y se cura con tu vida |
| **Muerte** | Morado | Macho cabrío negro | Rayos y espectros; es la última en caer |

**Ataques propios**, cada 5-8 segundos:

| Jinete | Ataque | Cómo se evita |
|---|---|---|
| Peste | **Reventón**: tres marcas de ácido que estallan en un segundo | Sal de las marcas |
| Peste | **Estela**: deja ácido por donde pasa | No la sigas |
| Guerra | **Embestida**: se encabrita, brilla y sale lanzado dejando fuego | Apártate a un lado |
| Guerra | **Pisotón**: seis estallidos de fuego a su alrededor, si estás cerca | Aléjate, o pégate a él |
| Hambre | **Acecho**: aparece a tu lado y muerde, y se cura | Aléjate en cuanto aparezca |
| Muerte | **Guadaña**: tres líneas de rayos que avanzan hacia ti | Colócate entre dos líneas |
| Muerte | **Tumba**: un anillo de rayos que se cierra | Sal del anillo |

**Poderes**, por turnos:

| Jinete | Poder | Cómo se evita |
|---|---|---|
| Peste | **Charcos** de ácido que te persiguen; otras veces, dos **cuervos** | No te pares |
| Guerra | **Lluvia de fuego** | Sal de las marcas |
| Hambre | **Hambruna**: a menos de 9 m vas lento, te quita vida y se cura | Aléjate |
| Muerte | **Espectros**; cuando se queda sola, la **Siega**: meteoritos y una onda | Sal de los círculos y salta la onda |

Valores respecto a un Horseman normal:

| Jinete | Vida | Tamaño | Velocidad | Daño |
|---|---|---|---|---|
| Peste | ×7 | ×1,25 | ×0,7 | ×1,0 |
| Guerra | ×5 | ×1,0 | ×1,4 | ×1,3 |
| Hambre | ×3,5 | ×0,85 | ×1,2 | ×0,9 |
| Muerte | ×7 | ×1,4 | ×1,0 | ×1,2 |

## Actualizaciones

Abre el juego con **«Far Far West con jinetes»**. Si hay una versión nueva, la descarga, te enseña las novedades y abre el juego. Sin conexión, juegas con la versión que tengas. Si lo abres desde Steam, el mod funciona, pero no se actualiza.

Antes de instalar nada, comprueba la huella SHA-256 de cada archivo. Aun así, quien pueda escribir en este repositorio puede cambiar lo que se ejecuta en los PC que usan el instalador: úsalo solo si te fías de su dueño.

## Desinstalar

Haz doble clic en `Quitar.bat`, en la carpeta `instalador`. Retira el mod y te pregunta si también quieres desactivar UE4SS.

Quedan en tu PC `%LOCALAPPDATA%\CuatroJinetes`, con la copia de tus partidas, y la carpeta `ue4ss` del juego.

## Problemas

| Qué pasa | Qué hacer |
|---|---|
| Ningún mod funciona y `UE4SS.log` acaba en `PS scan timed out` | Falta [el Hotfix](#el-paso-del-hotfix), o una actualización del juego ha vuelto a romper UE4SS |
| `F5` no hace nada | Entra en una misión, y que lo pulse el anfitrión. En el lobby no aparecen |
| Aviso de que no se han podido buscar actualizaciones | Comprueba tu conexión. El juego se abre con la versión que tienes |
| Un amigo ve a los jinetes verdes y a caballo | No tiene el mod o tiene otra versión. Que abra el juego con el acceso directo |
| El juego no arranca tras una actualización | Cambia el nombre de `dwmapi.dll`, en `Binaries\Win64`, para jugar sin mods |

Registros: `FarFarWest\Binaries\Win64\ue4ss\UE4SS.log` (juego) y `%LOCALAPPDATA%\CuatroJinetes\registro.txt` (actualizador).

## Ajustes

Los archivos están en `ue4ss\Mods\CuatroJinetes\Scripts`. Los ajustes van al principio de cada uno y se aplican al reiniciar el juego. **Cada actualización los devuelve a su valor original.** En cooperativo mandan los del anfitrión, salvo el aspecto, que lo pone cada PC.

| Archivo | Ajustes principales |
|---|---|
| `main.lua` | `DIFICULTAD` (vida de los cuatro) y `EXTRA_JUGADORES` (vida extra según cuántos seáis) |
| `fichas.lua` | La ficha de cada jinete: vida, tamaño, velocidad, color, sombrero y montura |
| `red.lua` | `COOPERATIVO` |
| `poderes.lua` | `DANO`, `CADA` (cada cuánto ataca cada uno), `PAUSA` entre poderes y tamaños. Con `ATAQUES = false` vuelven los ataques del Horseman |
| `mando.lua` | Cómo se mueven |
| `barra.lua` | Quitar las barras de vida (`ACTIVADAS = false`) o cambiarlas de sitio y tamaño |
| `municion.lua` | Cuándo caen las cajas (`TRAMOS`, `RESERVA`, `POCA`) y cuántas puede haber (`MAXIMO`) |
| `cartel.lua` | `PROBABILIDAD` de que salga el cartel (`1.0` = siempre) |
| `mision.lua` | `SOLO_CON_CARTEL = false` para que sean el jefe de todas las misiones |
| `aspecto.lua` | Activar o quitar colores, sombreros, efectos y monturas |
| `montura.lua` | Ritmo, inclinación y rebote de las monturas |

Los dibujos están en `imagenes`. Son blancos porque el juego les da color, y hay que respetar su tamaño: 400×120 el cartel, 128×128 los otros dos.

## Para desarrollar

- `mods/JinetesEscaner`: con `F7` guarda en `jinetes_escaneo.txt` los personajes de la partida, con sus propiedades y funciones. Solo lee datos.
- `mods/JinetesPrueba`: con `F8` hace aparecer un Horseman normal y con `F6` lo retira.
- Publicar una versión: `python3 herramientas/publicar.py 1.2.0 "Novedad"` y `git push`. Los cambios en `main` no le llegan a nadie hasta entonces.

**Estado:**

- [x] Combate, colores, sombreros y búfalo de Guerra, probados en el juego
- [x] Cartel e icono en el mapa de misiones
- [ ] Cuervo de Peste y macho cabrío de Muerte, pendientes de confirmar
- [x] Jefe final de misión, probado en solitario
- [ ] Ataques propios y embestida nueva, hechos y sin probar en el juego
- [ ] Instalador y actualizaciones, hechos y sin probar en otro PC
- [x] Cooperativo, probado con 3 jugadores
- [ ] Barras de vida y cajas de munición, hechas y sin probar en el juego
- [ ] Plano de arma al vencerlos, hecho y sin probar en el juego

## Créditos

- **Los Cuatro Jinetes**: [SirJavs](https://github.com/SirJavs), con ayuda de Claude para el código.
- **[UE4SS](https://github.com/UE4SS-RE/RE-UE4SS)**: equipo de UE4SS-RE. Licencia MIT.
- **[UE4SS for FarFarWest](https://www.nexusmods.com/farfarwest/mods/2)**: anro (AnroG772).
- **[UE4SS Fishmas Hotfix](https://www.nexusmods.com/farfarwest/mods/133)**: BattleBradley. Sin su arreglo, este mod no arrancaría en la versión actual.
- **[Far Far West](https://store.steampowered.com/app/3124540/)**: Evil Raptor, publicado por Fireshine Games. Los modelos, sonidos y efectos son del juego. El mod los usa desde tu instalación y no los distribuye.

Mod no oficial, sin relación con Evil Raptor ni Fireshine Games. Una actualización del juego puede romper UE4SS o este mod.
