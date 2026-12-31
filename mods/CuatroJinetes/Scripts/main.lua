-- CuatroJinetes: combate contra Peste, Guerra, Hambre y Muerte para Far Far West.
--
--   F5  empieza el combate (los cuatro aparecen delante de ti)
--   F4  prueba rapida del jefe de la mision (te lleva a su arena)
--   F6  lo cancela y retira a los jinetes creados por este mod
--   F3  adelanta el siguiente poder (para probar)
--
-- Los jinetes son tambien el jefe final de la mision que lleva su cartel (ver mision.lua).
-- Con varios jugadores, el combate lo lleva el anfitrion y cada PC viste a los jinetes (cliente.lua).
--
-- Reglas de esta version:
--   * Cada jinete tiene su vida, tamano, velocidad, color, sombrero, efecto y montura
--     (ver aspecto.lua y montura.lua).
--   * Muerte es invencible hasta que caen los otros tres; entonces su aura pasa a blanco.
--   * Cada jinete que cae hace mas fuertes a los que quedan, y Muerte hereda su poder.
--   * Cada uno tiene sus poderes (ver poderes.lua).
--
-- Todo queda anotado en ue4ss/UE4SS.log con la etiqueta [CuatroJinetes].

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local aspecto = require("aspecto")
local cargar = require("cargar")
local mision = require("mision")
local poderes = require("poderes")
local red = require("red")
local cliente = require("cliente")
local efectos = require("efectos")
local barra = require("barra")
local municion = require("municion")
local JINETES = require("fichas")

---------------------------------------------------------------------------
-- Ajustes (se pueden cambiar; hay que reiniciar el juego)
---------------------------------------------------------------------------
-- Los datos de cada jinete estan en fichas.lua.
local DIFICULTAD = 1.0          -- multiplica la vida de los cuatro: 0.5 = mitad, 2.0 = doble
-- El juego ya sube la vida segun la dificultad y cuantos seais; esto se suma por numero de jugadores
local EXTRA_JUGADORES = { 1.0, 1.0, 1.0, 1.0 }

local FURIA_DANO = 1.15         -- por cada jinete caido
local FURIA_VELOCIDAD = 1.10
local ALTURA = 250
local INTERVALO_MS = 250
local ESPERA_MAXIMA = 80        -- comprobaciones hasta dar la IA por no iniciada (20 s)

local PAQUETE = "/Game/Enemies/BP_Enemy_Cryptic_Horseman"

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local combate = nil             -- combate en curso, o nil
local ultima_victoria = false   -- si el ultimo combate termino con los cuatro muertos
local ocupado = false

local function log(texto)
    print("[CuatroJinetes] " .. texto .. "\n")
end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function posicion(actor)
    if not valido(actor) then return nil end
    local p = intenta(function() return actor:K2_GetActorLocation() end)
    local t = p and intenta(function() return { X = p.X, Y = p.Y, Z = p.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function nombre_mundo()
    local mundo = buscar_mundo()
    if not valido(mundo) then return nil end
    return intenta(function() return mundo:GetFullName() end)
end

local function numero(actor, propiedad)
    local valor = intenta(function() return actor[propiedad] end)
    if type(valor) == "number" then return valor end
    return nil
end

-- Cambia una propiedad y comprueba que el juego la ha aceptado
local function ajusta(jinete, propiedad, valor)
    intenta(function() jinete.actor[propiedad] = valor end)
    local leido = intenta(function() return jinete.actor[propiedad] end)
    local bien = leido == valor
        or (type(leido) == "number" and type(valor) == "number" and math.abs(leido - valor) < 0.01)
    if not bien then
        log(string.format("AVISO: %s.%s deberia ser %s y es %s",
            jinete.datos.nombre, propiedad, tostring(valor), tostring(leido)))
    end
    return bien
end

local function multiplica(jinete, propiedad, factor)
    local actual = numero(jinete.actor, propiedad)
    if actual then
        ajusta(jinete, propiedad, actual * factor)
    else
        log("AVISO: no puedo leer " .. jinete.datos.nombre .. "." .. propiedad)
    end
end

local pon_luz = aspecto.luz

local function resumen(jinete)
    local a = jinete.actor
    return string.format("%s: vida=%s, vida maxima=%s, correr=%s, andar=%s, dano=%s, invencible=%s",
        jinete.datos.nombre, tostring(numero(a, "health")), tostring(numero(a, "defaultHealRuntime")),
        tostring(numero(a, "runSpeed")), tostring(numero(a, "walkSpeed")),
        tostring(numero(a, "damageBoost")),
        tostring(intenta(function() return a.isInvincible end)))
end

---------------------------------------------------------------------------
-- Combate
---------------------------------------------------------------------------
-- Se llama cuando el juego ya ha iniciado la IA y ha fijado sus propios valores
local function preparar(jinete)
    local d = jinete.datos
    local vida = d.vida * DIFICULTAD * (EXTRA_JUGADORES[math.min(#red.personajes(), 4)] or 1.0)
    multiplica(jinete, "health", vida)
    multiplica(jinete, "defaultHealRuntime", vida)
    red.enviar(jinete.actor, "health")
    multiplica(jinete, "runSpeed", d.velocidad)
    multiplica(jinete, "walkSpeed", d.velocidad)
    multiplica(jinete, "damageBoost", d.dano)
    pon_luz(jinete, d.luz)
    jinete.vida_maxima = numero(jinete.actor, "health")
    jinete.listo = true
    log("Listo. " .. resumen(jinete))
    aspecto.vestir(jinete)
end

local function ha_caido(jinete)
    if not valido(jinete.actor) then return true end
    if intenta(function() return jinete.actor:IsActorBeingDestroyed() end) == true then return true end
    local vida = numero(jinete.actor, "health")
    return vida ~= nil and vida <= 0
end

local function vivos()
    local lista = {}
    for _, jinete in ipairs(combate.jinetes) do
        if not jinete.caido then table.insert(lista, jinete) end
    end
    return lista
end

local function enfurecer(quedan)
    for _, jinete in ipairs(quedan) do
        if jinete.listo then
            multiplica(jinete, "damageBoost", FURIA_DANO)
            multiplica(jinete, "runSpeed", FURIA_VELOCIDAD)
            multiplica(jinete, "walkSpeed", FURIA_VELOCIDAD)
            log("Mas fuerte. " .. resumen(jinete))
        end
    end
end

-- En una mision, Muerte solo se puede matar cuando caen los demas: si uno se pierde lejos
-- o cae al vacio, vuelve a su lado para que la mision no quede bloqueada.
local LEJOS = 9000
local function rescatar()
    local centro
    for _, jinete in ipairs(combate.jinetes) do
        if jinete.oficial and not jinete.caido then centro = posicion(jinete.actor) end
    end
    if not centro then return end
    for _, jinete in ipairs(combate.jinetes) do
        if not jinete.oficial and not jinete.caido then
            local p = posicion(jinete.actor)
            if p and math.sqrt((p.X - centro.X) ^ 2 + (p.Y - centro.Y) ^ 2 + (p.Z - centro.Z) ^ 2) > LEJOS then
                log(jinete.datos.nombre .. " estaba demasiado lejos; vuelve junto a Muerte")
                intenta(function()
                    jinete.actor:K2_TeleportTo({ X = centro.X + 500, Y = centro.Y, Z = centro.Z + ALTURA },
                        { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 })
                end)
            end
        end
    end
end

-- Una comprobacion del combate. Devuelve true cuando ha terminado.
local function revisar()
    if nombre_mundo() ~= combate.mundo then
        log("Has cambiado de mapa; combate terminado")
        return true
    end

    combate.pasos = combate.pasos + 1

    for _, jinete in ipairs(combate.jinetes) do
        if not jinete.caido and ha_caido(jinete) then
            jinete.caido = true
            poderes.ha_caido(jinete)
            barra.quitar(jinete)
            municion.ha_caido(jinete)
            jinete.actor = nil      -- el juego va a borrarlo: no se vuelve a tocar
            aspecto.desvestir(jinete)
            local quedan = vivos()
            log(jinete.datos.nombre .. " ha caido. Quedan " .. #quedan)
            enfurecer(quedan)
        end
    end

    if combate.oficial then rescatar() end

    local quedan = vivos()
    if #quedan == 0 then
        log("VICTORIA: los cuatro jinetes han caido")
        ultima_victoria = true
        return true
    end

    local solo_invencibles = true
    for _, jinete in ipairs(quedan) do
        if not jinete.datos.invencible then solo_invencibles = false end
    end

    for _, jinete in ipairs(quedan) do
        if not jinete.listo then
            local iniciada = intenta(function() return jinete.actor.isAiStarted end) == true
            if iniciada then
                preparar(jinete)
            elseif combate.pasos >= ESPERA_MAXIMA then
                log("AVISO: la IA de " .. jinete.datos.nombre .. " no ha arrancado; lo preparo igualmente")
                preparar(jinete)
            end
        end
        if jinete.listo then aspecto.actualizar(jinete) end
        if jinete.datos.invencible then
            if solo_invencibles and not jinete.liberado then
                jinete.liberado = true
                ajusta(jinete, "isInvincible", false)
                red.enviar(jinete.actor, "isInvincible")
                pon_luz(jinete, aspecto.LUZ_VULNERABLE)
                aspecto.cambiar_color(jinete, aspecto.LUZ_VULNERABLE)
                log(jinete.datos.nombre .. " ya puede recibir dano. " .. resumen(jinete))
            elseif not solo_invencibles
                and intenta(function() return jinete.actor.isInvincible end) ~= true then
                ajusta(jinete, "isInvincible", true)
                red.enviar(jinete.actor, "isInvincible")
            end
        end
    end
    poderes.paso()
    municion.paso(quedan)
    for _, jinete in ipairs(quedan) do
        if jinete.listo then
            barra.actualizar(jinete, numero(jinete.actor, "health"), jinete.vida_maxima,
                jinete.datos.invencible and not jinete.liberado)
        end
    end

    -- Los demas PC leen aqui quien es cada uno y que esta haciendo
    for _, jinete in ipairs(quedan) do
        if jinete.listo and not jinete.caido then
            local poder, senales = poderes.que_hace(jinete)
            if jinete.liberado then senales = senales + red.VULNERABLE end
            if jinete.furioso then senales = senales + red.FURIOSO end
            red.firmar(jinete, poder, senales)
        end
    end
    return false
end

local function vigilar(este)
    local id
    local function comprobar()
        if combate ~= este then
            if id then CancelDelayedAction(id) end
            return
        end
        local ok, resultado = pcall(revisar)
        if ok and resultado ~= true then return end
        pcall(poderes.terminar, nombre_mundo() == este.mundo)
        pcall(nombre_mundo() == este.mundo and barra.quitar_todas or barra.olvidar)
        pcall(municion.terminar, false)
        if not ok then
            log("ERROR: " .. tostring(resultado))
            -- Ante un error, nunca dejar a Muerte invencible
            local mismo_mapa = nombre_mundo() == este.mundo
            for _, jinete in ipairs(este.jinetes) do
                if mismo_mapa and jinete.actor and jinete.datos.invencible and valido(jinete.actor) then
                    intenta(function() jinete.actor.isInvincible = false end)
                end
                if mismo_mapa then aspecto.desvestir(jinete) end
            end
        end
        combate = nil
        if id then CancelDelayedAction(id) end
    end
    -- Siempre en el hilo del juego: con LoopAsync, dos hilos podrian usar Lua a la vez
    id = LoopInGameThreadWithDelay(INTERVALO_MS, comprobar)
end

local function crear(clase, mundo, pos, yaw, datos)
    local rumbo = math.rad(yaw + datos.angulo)
    local destino = {
        X = pos.X + math.cos(rumbo) * datos.distancia,
        Y = pos.Y + math.sin(rumbo) * datos.distancia,
        Z = pos.Z + ALTURA,
    }
    local giro = { Pitch = 0.0, Yaw = yaw + datos.angulo + 180.0, Roll = 0.0 }
    local actor = mundo:SpawnActor(clase, destino, giro)
    if not valido(actor) then return nil end

    local t = datos.tamano
    intenta(function() actor:SetActorScale3D({ X = t, Y = t, Z = t }) end)
    local jinete = { datos = datos, actor = actor }
    -- Que la muerte de uno no arrastre a los demas
    ajusta(jinete, "killNearbyEnemiesOnDeath", false)
    return jinete
end

local function retirar_actores(jinetes)
    local total = 0
    for _, jinete in ipairs(jinetes) do
        aspecto.desvestir(jinete)
        if jinete.oficial and valido(jinete.actor) then
            -- Es el jefe de la mision: se queda, pero ya se le puede matar
            intenta(function() jinete.actor.isInvincible = false end)
            red.enviar(jinete.actor, "isInvincible")
            red.borrar_firma(jinete)
        elseif jinete.actor and valido(jinete.actor) then
            intenta(function() jinete.actor:K2_DestroyActor() end)
            total = total + 1
        end
        jinete.actor = nil
    end
    return total
end

local function empezar()
    if combate then
        log("Ya hay un combate en marcha. Pulsa F6 para cancelarlo.")
        return
    end

    local jugador = red.jugador()
    if not jugador then
        log("No encuentro a tu personaje. Entra en una mision y vuelve a probar.")
        return
    end
    if not jugador:HasAuthority() then
        log("No eres el anfitrion de la partida; no hago nada.")
        efectos.aviso("Solo el anfitrion puede llamar a los jinetes")
        return
    end
    if not red.permitido() then
        log("Hay mas jugadores y el cooperativo esta desactivado en red.lua.")
        return
    end

    local clase = cargar(PAQUETE, "BP_Enemy_Cryptic_Horseman_C")
    if not valido(clase) then
        log("No he podido cargar el Horseman.")
        return
    end

    local mundo = jugador:GetWorld()
    local pos = jugador:K2_GetActorLocation()
    local yaw = jugador:K2_GetActorRotation().Yaw

    local jinetes = {}
    for id, datos in ipairs(JINETES) do
        local jinete = crear(clase, mundo, pos, yaw, datos)
        if not jinete then
            log("No ha cabido " .. datos.nombre .. "; retiro a los demas. Prueba en un sitio mas despejado.")
            retirar_actores(jinetes)
            return
        end
        jinete.id = id
        table.insert(jinetes, jinete)
    end

    combate = { jinetes = jinetes, mundo = nombre_mundo(), pasos = 0 }
    ultima_victoria = false
    log("Han aparecido los cuatro jinetes; jugadores: " .. #red.personajes())
    poderes.empezar(jinetes, multiplica)
    municion.empezar()
    vigilar(combate)
end

-- El juego ha sacado al jefe de la mision: pasa a ser Muerte y llegan los otros tres.
-- Devuelve true si el combate ha empezado.
local ALREDEDOR = { -90, 90, 180 }
local function empezar_mision(jefe)
    if combate or not valido(jefe) then return false end
    local pos = posicion(jefe)
    local clase = intenta(function() return jefe:GetClass() end)
    local mundo = intenta(function() return jefe:GetWorld() end)
    if not pos or not valido(clase) or not valido(mundo) then return false end
    local yaw = intenta(function() return jefe:K2_GetActorRotation().Yaw end) or 0

    local jinetes, puesto = {}, 0
    for id, datos in ipairs(JINETES) do
        if datos.invencible then
            local t = datos.tamano
            intenta(function() jefe:SetActorScale3D({ X = t, Y = t, Z = t }) end)
            table.insert(jinetes, { id = id, datos = datos, actor = jefe, oficial = true })
        else
            puesto = puesto + 1
            local sitio = setmetatable({ angulo = ALREDEDOR[puesto] or 0, distancia = 900 }, { __index = datos })
            local jinete = crear(clase, mundo, pos, yaw, sitio)
            if jinete then
                jinete.id, jinete.datos = id, datos
                table.insert(jinetes, jinete)
            else
                log("AVISO: no ha cabido " .. datos.nombre .. "; el combate sigue sin el")
            end
        end
    end

    combate = { jinetes = jinetes, mundo = nombre_mundo(), pasos = 0, oficial = true }
    ultima_victoria = false
    log("Los jinetes son el jefe de la mision (" .. #jinetes .. " en total); jugadores: " .. #red.personajes())
    poderes.empezar(jinetes, multiplica)
    municion.empezar()
    vigilar(combate)
    return true
end

local function cancelar()
    if not combate then return end
    local este = combate
    combate = nil
    pcall(poderes.terminar, nombre_mundo() == este.mundo)
    pcall(nombre_mundo() == este.mundo and barra.quitar_todas or barra.olvidar)
    pcall(municion.terminar, nombre_mundo() == este.mundo)
    -- Si ha cambiado el mapa, los jinetes ya no existen y no se tocan
    if nombre_mundo() == este.mundo then
        log("Combate cancelado; retirados " .. retirar_actores(este.jinetes) .. " jinetes")
    else
        log("Combate cancelado")
    end
end

---------------------------------------------------------------------------
-- Teclas
---------------------------------------------------------------------------
RegisterKeyBind(Key.F5, function()
    if ocupado then return end
    ocupado = true
    ExecuteInGameThread(function()
        local ok, fallo = pcall(empezar)
        if not ok then log("ERROR: " .. tostring(fallo)) end
        ocupado = false
    end)
end)

RegisterKeyBind(Key.F6, function()
    ExecuteInGameThread(function()
        local ok, fallo = pcall(cancelar)
        if not ok then log("ERROR: " .. tostring(fallo)) end
    end)
end)

RegisterKeyBind(Key.F3, function()
    ExecuteInGameThread(function() pcall(poderes.adelantar) end)
end)

mision.iniciar({
    empezar_mision = empezar_mision,
    en_marcha = function() return combate ~= nil end,
    victoria = function() return ultima_victoria end,
})

log("Cargado. F5 = empieza el combate, F6 = cancelar, F3 = adelantar un poder, F4 = probar el jefe de la mision.")
