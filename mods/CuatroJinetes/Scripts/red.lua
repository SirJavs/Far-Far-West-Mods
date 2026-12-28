-- Lo que hace falta para jugar varios: quien es el anfitrion, quienes juegan, y como contarles
-- a los demas PC que jinete es cada Horseman.
--
-- El anfitrion lleva el combate. Los demas solo ven Horseman normales, asi que se les pasa un
-- codigo escondido en los decimales de la vida maxima, un dato que el juego ya envia a todos:
--   entero + 0.77 + jinete/1000 + poder/10000 + senales/1000000
-- Los decimales no cambian nada en el juego.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")

local red = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
-- true = tambien con mas jugadores. TODOS deben tener el mod, y la misma version.
-- Para jugar con gente que no lo tiene, pon false: entonces solo funciona en solitario.
local COOPERATIVO = true

red.AVISA, red.ACTIVO, red.VULNERABLE, red.FURIOSO = 1, 2, 4, 8
red.PODERES = { "charcos", "cuervos", "embestida", "hambruna", "espectros", "siega", "lluvia" }

local BASE = 770000
-- Puesto de cada dato en la lista de envio del enemigo y del gestor de contratos (0.4.0.2)
local PUESTO = { health = 27, defaultHealRuntime = 28, isInvincible = 33,
                 suggestedContracts = 11, selectedContractMission = 13 }

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

-- IMPORTANTE: pedirle algo a un objeto vacio cierra el juego y pcall no lo evita.
local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function nombre(objeto)
    if not valido(objeto) then return nil end
    return intenta(function() return objeto:GetFName():ToString() end)
end

function red.estado_partida()
    local m = buscar_mundo()
    local gs = valido(m) and intenta(function() return m.GameState end)
    return valido(gs) and gs or nil
end

-- true = anfitrion o en solitario, false = invitado, nil = aun no se sabe
function red.soy_anfitrion()
    local gs = red.estado_partida()
    return gs and intenta(function() return gs:HasAuthority() end)
end

---------------------------------------------------------------------------
-- Jugadores
---------------------------------------------------------------------------
-- Todos los personajes, tambien los caidos
function red.personajes()
    local lista = {}
    for _, j in pairs(FindAllOf("BP_Player_C") or {}) do
        if valido(j) then table.insert(lista, j) end
    end
    return lista
end

function red.es_local(j)
    return valido(j) and intenta(function() return j:IsLocallyControlled() end) == true
end

-- El personaje de este PC
function red.jugador()
    local todos = red.personajes()
    for _, j in ipairs(todos) do
        if red.es_local(j) then return j end
    end
    -- Con un solo personaje es el nuestro, salvo que el juego diga lo contrario
    if #todos == 1 and intenta(function() return todos[1]:IsLocallyControlled() end) ~= false then return todos[1] end
    return nil
end

-- Los que siguen en pie
function red.vivos()
    local caidos = {}
    local gs = red.estado_partida()
    local lista = gs and intenta(function() return gs.deadPlayerStates end)
    local total = lista and intenta(function() return #lista end)
    for i = 1, type(total) == "number" and total or 0 do
        local n = nombre(intenta(function() return lista[i] end))
        if n then caidos[n] = true end
    end
    local vivos = {}
    for _, j in ipairs(red.personajes()) do
        local n = nombre(intenta(function() return j.PlayerState end))
        if not (n and caidos[n]) then table.insert(vivos, j) end
    end
    return vivos
end

function red.permitido()
    return COOPERATIVO or #red.personajes() <= 1
end

---------------------------------------------------------------------------
-- Envio
---------------------------------------------------------------------------
-- El juego solo reenvia un dato si se le dice que ha cambiado
function red.enviar(objeto, dato)
    if #red.personajes() <= 1 or not valido(objeto) then return end
    local ayuda = StaticFindObject("/Script/Engine.Default__NetPushModelHelpers")
    intenta(function() objeto:FlushNetDormancy() end)
    if valido(ayuda) then
        intenta(function() ayuda:MarkPropertyDirtyFromRepIndex(objeto, PUESTO[dato], FName(dato)) end)
    end
end

-- Escribe el codigo de un jinete. jinete.id = 1..4, poder = 0..6, senales = suma de las de arriba
function red.firmar(jinete, poder, senales)
    local codigo = BASE + jinete.id * 1000 + poder * 100 + senales
    if jinete.firma == codigo then return end
    local v = intenta(function() return jinete.actor.defaultHealRuntime end)
    if type(v) ~= "number" then return end
    intenta(function() jinete.actor.defaultHealRuntime = math.floor(v) + codigo / 1000000 end)
    jinete.firma = codigo
    red.enviar(jinete.actor, "defaultHealRuntime")
end

function red.borrar_firma(jinete)
    local v = valido(jinete.actor) and intenta(function() return jinete.actor.defaultHealRuntime end)
    if not jinete.firma or type(v) ~= "number" then return end
    intenta(function() jinete.actor.defaultHealRuntime = math.floor(v) + 0.0 end)
    jinete.firma = nil
    red.enviar(jinete.actor, "defaultHealRuntime")
end

-- Devuelve jinete, poder y senales, o nil si es un Horseman normal
function red.leer(actor)
    local v = valido(actor) and intenta(function() return actor.defaultHealRuntime end)
    if type(v) ~= "number" then return nil end
    local codigo = math.floor((v - math.floor(v)) * 1000000 + 0.5) - BASE
    local id, poder, senales = codigo // 1000, codigo % 1000 // 100, codigo % 100
    if id < 1 or id > 4 or poder > #red.PODERES or senales > 15 then return nil end
    return id, poder, senales
end

return red
