-- Ficha de cada jinete. La usan el anfitrion y los demas PC, asi que debe ser igual en todos.

---------------------------------------------------------------------------
-- Ajustes (se pueden cambiar; hay que reiniciar el juego)
---------------------------------------------------------------------------
-- vida, velocidad y dano multiplican los valores normales del Horseman.
-- angulo: grados respecto a donde miras. distancia: 100 = 1 metro.
-- luz: color de la luz, el aura y los ojos.
-- brillo: fuerza de ese color (el rojo se ve mas apagado y necesita mas). aura: tamano del halo.
-- sombrero: modelo (o lista, por si falta alguno); opcionales subir, giro (grados) y escala.
-- montura: animal que sustituye al caballo; opcionales vuela, subir, giro, escala
--   luz (fuerza de las luces que iluminan su cuerpo), cuerpo y ojos (materiales nuevos).
return {
    { nombre = "Peste",  vida = 7.0, tamano = 1.25, velocidad = 0.7, dano = 1.0,
      angulo = -45, distancia = 1800, luz = { R = 0.1, G = 1.0, B = 0.1, A = 1.0 },
      sombrero = { modelo = "/Game/Meshes/Gameplay/SM_Hat_Witch" },
      efecto = "/Game/FX/NS_Skeletal_Acid",
      montura = {
          modelo = "/Game/Enemies/Assets/Cryptic/CrypticRaven/SKM_Cryptic_Raven",
          animaciones = {
              quieto = "/Game/Enemies/Assets/Cryptic/CrypticRaven/A_Cryptic_Raven_Idle",
              andar = "/Game/Enemies/Assets/Cryptic/CrypticRaven/A_Cryptic_Raven_Run",
              correr = "/Game/Enemies/Assets/Cryptic/CrypticRaven/A_Cryptic_Raven_Run",
              gesto = "/Game/Enemies/Assets/Cryptic/CrypticRaven/A_Cryptic_Raven_Attack",
          },
          mezcla = "/Game/Enemies/Assets/Cryptic/CrypticRaven/BS_Cryptic_Raven",
          vuela = true, escala = 1.1,
      } },
    { nombre = "Guerra", vida = 5.0, tamano = 1.0,  velocidad = 1.4, dano = 1.3,
      angulo = -15, distancia = 1800, luz = { R = 1.0, G = 0.05, B = 0.05, A = 1.0 },
      brillo = 2.5, aura = 1.5,
      sombrero = { modelo = "/Game/Meshes/Gameplay/SM_Hat_Bull", escala = 1.2 },
      efecto = "/Game/FX/NS_Skeletal_Fire",
      montura = {
          modelo = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/SKM_Cryptic_Buffalo",
          animaciones = {
              quieto = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/A_Cryptic_Buffalo_Idle",
              andar = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/A_Cryptic_Buffalo_Walk",
              correr = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/A_Cryptic_Buffalo_Run",
              gesto = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/A_Cryptic_Buffalo_Rear_Anim",
          },
          mezcla = "/Game/Enemies/Assets/Cryptic/CrypticBuffalo/BS_Cryptic_Buffalo",
          luz = 1.5,
      } },
    { nombre = "Hambre", vida = 3.5, tamano = 0.85, velocidad = 1.2, dano = 0.9,
      angulo = 15, distancia = 1800, luz = { R = 1.0, G = 0.6, B = 0.0, A = 1.0 },
      sombrero = { modelo = "/Game/Progress/Hats/Farmer/SM_Hat_Farmer", escala = 1.2 },
      efecto = "/Game/FX/VFX_Enviro/NS_Flies" },
    { nombre = "Muerte", vida = 7.0, tamano = 1.4,  velocidad = 1.0, dano = 1.2,
      angulo = 45, distancia = 1800, luz = { R = 0.5, G = 0.0, B = 1.0, A = 1.0 },
      sombrero = { modelo = { "/Game/Progress/Hats/Graveskeeper/SM_Hat_Graveskeeper",
                              "/Game/Meshes/Gameplay/SM_Hat_Aristo" } },
      efecto = "/Game/FX/NS_Skeletal_Voodoo",
      montura = {
          modelo = "/Game/Characters/Characters/Goat/SKM_GoatRobot",
          animaciones = {
              quieto = "/Game/Characters/Characters/Goat/A_GoatRobot_Idle",
              andar = "/Game/Characters/Characters/Goat/A_GoatRobot_Walk",
              correr = "/Game/Characters/Characters/Goat/A_GoatRobot_Run",
          },
          mezcla = "/Game/Characters/Characters/Goat/BS_GoatRobot",
          cuerpo = "/Game/Enemies/Assets/Cryptic/CrypticGrunt/M_Cryptic_Grunt_Dark",
          ojos = "/Game/Materials/MI_Emit_Cryptic",
          luz = 1.5,
      },
      invencible = true },
}
