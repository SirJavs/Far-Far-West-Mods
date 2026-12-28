-- Los Cuatro Jinetes como jefe final de una mision: la que lleva su cartel (ver cartel.lua).
--
-- Cada mision tiene una arena con un BP_BossSpawner que guarda que enemigo es el jefe.
-- Este modulo lo cambia por el Horseman. Cuando el juego lo saca, ese Horseman pasa a ser
-- Muerte (el jefe oficial) y main.lua anade a los otros tres. Al morir Muerte, el juego da
-- el jefe por derrotado y la mision termina como siempre.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local cargar = require("cargar")
local cartel = require("cartel")
local novedades = require("novedades")
local red = require("red")
local cliente = require("cliente")

local mision = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
local ACTIVADO = true
local SOLO_CON_CARTEL = true    -- false = sustituyen al jefe de todas las misiones
local INTERVALO_MS = 1000
local CERCA = 6000              -- distancia maxima entre la arena y el jefe recien salido
local ESPERA_FINAL = 15         -- segundos que se dan al juego para cerrar la mision

local PAQUETE = "/Game/Enemies/BP_Enemy_Cryptic_Horseman"
local HORSEMAN = "BP_Enemy_Cryptic_Horseman_C"

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local combate                   -- funciones que presta main.lua
local e = {}                    -- estado de la mision actual

local function log(texto) print("[CuatroJinetes] [mision] " .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

-- Pedirle algo a un objeto vacio cierra el juego: siempre se comprueba antes
local function nombre(objeto)
    if not valido(objeto) then return nil end
    return intenta(function() return objeto:GetFName():ToString() end)
end

local function clase_de(objeto)
    if not valido(objeto) then return nil end
    return nombre(intenta(function() return objeto:GetClass() end))
end

local function id(objeto)
    if not valido(objeto) then return nil end
    return intenta(function() return objeto:GetFullName() end)
end

local function lugar(actor)
    if not valido(actor) then return nil end
    local p = intenta(function() return actor:K2_GetActorLocation() end)
    local t = p and intenta(function() return { X = p.X, Y = p.Y, Z = p.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function distancia(a, b)
    if not a or not b then return math.huge end
    return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2)
end

local function nombre_mundo()
    return id(buscar_mundo())
end

local jugador = red.jugador

-- Mensaje en pantalla, el mismo que usa el juego para sus avisos
local function aviso(texto)
    local j = jugador()
    local estado = j and intenta(function() return j.PlayerState end)
    if valido(estado) then
        intenta(function() estado:F_ShortMessage_Server(FText(texto)) end)
    end
    log("Aviso: " .. texto)
end

---------------------------------------------------------------------------
-- Datos del generador de jefes
---------------------------------------------------------------------------
-- Lista sus datos una vez, buscando por tipo y no por nombre
local function estudiar(generador)
    local datos = { clases = {}, objetos = {}, logicos = {}, funciones = {} }
    local notas = {}
    local clase = intenta(function() return generador:GetClass() end)
    for _ = 1, 6 do
        if not valido(clase) then break end
        local n_clase = nombre(clase)
        if not n_clase or n_clase == "Actor" then break end
        intenta(function()
            clase:ForEachProperty(function(p)
                local n = intenta(function() return p:GetFName():ToString() end)
                local tipo = intenta(function() return p:GetClass():GetFName():ToString() end)
                if not n or not tipo then return end
                local valor = "-"
                if tipo == "ClassProperty" then
                    table.insert(datos.clases, n)
                    valor = nombre(intenta(function() return generador[n] end)) or "vacio"
                elseif tipo == "ObjectProperty" then
                    table.insert(datos.objetos, n)
                    valor = nombre(intenta(function() return generador[n] end)) or "vacio"
                elseif tipo == "BoolProperty" then
                    datos.logicos[n] = true
                    valor = tostring(intenta(function() return generador[n] end))
                end
                if n ~= "UberGraphFrame" then table.insert(notas, n .. ":" .. tipo .. "=" .. valor) end
            end)
        end)
        intenta(function()
            clase:ForEachFunction(function(f)
                local n = intenta(function() return f:GetFName():ToString() end)
                if n then datos.funciones[n] = true end
            end)
        end)
        local actual = clase
        clase = intenta(function() return actual:GetSuperStruct() end)
    end
    log("Datos de " .. (clase_de(generador) or "?") .. ": " .. table.concat(notas, ", "))
    local fs = {}
    for n in pairs(datos.funciones) do table.insert(fs, n) end
    table.sort(fs)
    log("Funciones: " .. table.concat(fs, ", "))
    return datos
end

local function logico(n)
    if not e.datos.logicos[n] then return nil end
    local v = intenta(function() return e.generador[n] end)
    if type(v) == "boolean" then return v end
    return nil
end

-- El dato que dice que enemigo es el jefe
local function dato_jefe()
    for _, n in ipairs(e.datos.clases) do
        local c = intenta(function() return e.generador[n] end)
        local nc = nombre(c)
        if nc and nc:find("^BP_Enemy") then return n, c, nc end
    end
    return nil
end

---------------------------------------------------------------------------
-- Fases
---------------------------------------------------------------------------
local function horsemen()
    local lista = {}
    for _, h in pairs(FindAllOf(HORSEMAN) or {}) do
        if valido(h) then table.insert(lista, h) end
    end
    return lista
end

local function buscar_generador()
    for _, g in pairs(FindAllOf("BP_BossSpawner_C") or {}) do
        if valido(g) then return g end
    end
    return nil
end

-- 1. Cambiar el jefe de la mision
local function preparar()
    local j = jugador()
    if not j or intenta(function() return j:HasAuthority() end) ~= true then return end
    local g = buscar_generador()
    if not g then return end

    e.generador = g
    if SOLO_CON_CARTEL and not cartel.es_su_mision() then
        e.fase = "fuera"
        log("Esta mision tiene otro jefe; no la toco")
        return
    end
    e.datos = estudiar(g)
    if not red.permitido() then
        e.fase = "fuera"
        log("Partida con mas jugadores; se queda el jefe original")
        return
    end
    if logico("bossSpawned") == true then
        e.fase = "fuera"
        log("El jefe de esta mision ya ha salido; no lo cambio")
        return
    end
    local n, original, n_original = dato_jefe()
    if not n then
        e.fase = "fuera"
        log("AVISO: no encuentro que enemigo es el jefe; se queda el original")
        return
    end
    local clase = cargar(PAQUETE, HORSEMAN)
    if not clase then
        e.fase = "fuera"
        log("AVISO: no puedo cargar el Horseman")
        return
    end
    intenta(function() g[n] = clase end)
    if nombre(intenta(function() return g[n] end)) ~= HORSEMAN then
        e.fase = "fuera"
        log("AVISO: el juego no acepta el cambio de jefe")
        return
    end
    e.dato, e.original, e.conocidos, e.fase = n, original, {}, "esperando"
    -- Los Horseman que ya hubiera son de la propia mision, no el jefe
    for _, h in ipairs(horsemen()) do
        local clave = id(h)
        if clave then e.conocidos[clave] = true end
    end
    log("Jefe final cambiado: " .. n_original .. " -> Los Cuatro Jinetes (dato " .. n .. ")")
end

local function restaurar(motivo)
    if valido(e.generador) and valido(e.original) then
        intenta(function() e.generador[e.dato] = e.original end)
    end
    e.fase = "fuera"
    log(motivo .. "; vuelve el jefe original")
end

-- El Horseman que ha sacado el generador
local function encontrar_jefe()
    for _, n in ipairs(e.datos.objetos) do
        local o = intenta(function() return e.generador[n] end)
        if clase_de(o) == HORSEMAN then return o end
    end
    local salido = logico("bossSpawned")
    local centro = lugar(e.generador)
    local mejor, mejor_d = nil, CERCA
    for _, h in ipairs(horsemen()) do
        local clave = id(h)
        if clave and not e.conocidos[clave] then
            if salido ~= false then
                local d = distancia(centro, lugar(h))
                if d < mejor_d then mejor, mejor_d = h, d end
            else
                e.conocidos[clave] = true       -- es un Horseman normal de la mision
            end
        end
    end
    return mejor
end

-- El plano de arma, el dinero y la carta los suelta el propio jefe al morir, si lleva esta marca.
-- El Horseman es un minijefe y no la trae. El juego se lo da a todos los jugadores.
local function dar_recompensa()
    if not valido(e.jefe) then return end
    if intenta(function() return e.jefe.shouldDropBlueprint end) == true then return end
    intenta(function() e.jefe.shouldDropBlueprint = true end)
    -- El mismo dinero que el jefe al que sustituye
    local modelo = valido(e.original) and intenta(function() return e.original:GetCDO() end)
    local dinero = valido(modelo) and intenta(function() return modelo.moneyToSpawnWithBlueprint end)
    if valido(dinero) then intenta(function() e.jefe.moneyToSpawnWithBlueprint = dinero end) end
    log(string.format("Recompensa: plano=%s, dinero=%s",
        tostring(intenta(function() return e.jefe.shouldDropBlueprint end)),
        nombre(intenta(function() return e.jefe.moneyToSpawnWithBlueprint end)) or "ninguno"))
end

-- 2. Esperar a que el juego saque al jefe
local function esperar()
    if not valido(e.generador) then
        e.fase = "fuera"
        log("La arena del jefe ya no existe")
        return
    end
    if not e.marcado then e.marcado = cartel.marcar() end
    if combate.en_marcha() then return end      -- combate de prueba con F5
    if logico("bossSpawned") ~= true and not red.permitido() then
        restaurar("Ha entrado otro jugador")
        return
    end
    if not e.avisado then
        local j = jugador()
        local mundo = j and intenta(function() return j:GetWorld() end)
        local gs = valido(mundo) and intenta(function() return mundo.GameState end)
        if valido(gs) and intenta(function() return gs.hasFinishedMainObjective end) == true then
            e.avisado = true
            aviso("Objetivo final: derrota a los Cuatro Jinetes")
        end
    end
    local jefe = encontrar_jefe()
    if not jefe then return end
    log("El juego ha sacado al jefe")
    e.jefe = jefe
    dar_recompensa()
    if combate.empezar_mision(jefe) then
        e.fase = "combate"
        aviso("Los Cuatro Jinetes han llegado")
    else
        e.fase = "fuera"
        log("AVISO: no he podido preparar el combate; queda un Horseman normal como jefe")
    end
end

-- 3. Comprobar que la mision se da por ganada
local function cerrar()
    if combate.en_marcha() then
        dar_recompensa()        -- por si el juego la ha quitado al iniciar su IA
        return
    end
    e.fin = e.fin or os.clock()
    if not combate.victoria() then
        e.fase = "fuera"
        return
    end
    if not valido(e.generador) or logico("bossKilled") ~= false then
        e.fase = "fuera"
        log("Mision: jefe derrotado (bossKilled=" .. tostring(valido(e.generador) and logico("bossKilled")) .. ")")
        aviso("Los Cuatro Jinetes han caido")
        return
    end
    if os.clock() - e.fin > ESPERA_FINAL then
        e.fase = "fuera"
        log("AVISO: el juego no ha dado al jefe por muerto; lo marco yo")
        intenta(function() e.generador.bossKilled = true end)
        if e.datos.funciones["OnRep_bossKilled"] then
            intenta(function() e.generador:OnRep_bossKilled() end)
        end
    end
end

local function paso()
    local mundo = nombre_mundo()
    if not mundo then return end
    intenta(cartel.paso)
    intenta(novedades.paso)
    if red.soy_anfitrion() == false then
        -- Invitado: el combate lo lleva el anfitrion; aqui solo se viste a los jinetes
        if mundo ~= e.mundo then e = { mundo = mundo } end
        if not e.marcado and cartel.es_su_mision() then e.marcado = cartel.marcar() end
        cliente.buscar()
        return
    end
    if mundo ~= e.mundo then e = { mundo = mundo, fase = "nuevo" } end
    -- Mision repetida en el mismo mapa: la arena anterior ya no existe y hay otra nueva
    if e.generador and not valido(e.generador) and not combate.en_marcha() and buscar_generador() then
        e = { mundo = mundo, fase = "nuevo" }
    end
    if e.fase == "nuevo" then preparar()
    elseif e.fase == "esperando" then esperar()
    elseif e.fase == "combate" then cerrar() end
end

---------------------------------------------------------------------------
-- Prueba rapida: lleva al jugador a la arena y activa al jefe
---------------------------------------------------------------------------
local function probar()
    if nombre_mundo() ~= e.mundo or e.fase ~= "esperando" or not valido(e.generador) then
        log("Prueba: aqui no hay un jefe preparado (fase: " .. tostring(e.fase) .. ")")
        return
    end
    local j, centro = jugador(), lugar(e.generador)
    if not j or not centro or combate.en_marcha() then return end
    if not red.permitido() then return end
    local este = e
    intenta(function()
        j:K2_TeleportTo({ X = centro.X + 1500, Y = centro.Y, Z = centro.Z + 400 }, { Pitch = 0.0, Yaw = 180.0, Roll = 0.0 })
    end)
    log("Prueba: te llevo a la arena; el jefe sale en 3 segundos")
    local tarea
    tarea = LoopInGameThreadWithDelay(3000, function()
        CancelDelayedAction(tarea)
        if e ~= este or e.fase ~= "esperando" or not valido(e.generador) then return end
        local ok, fallo = pcall(function() e.generador:F_Activate(0, 0, nil) end)
        log(ok and "Prueba: jefe activado" or ("ERROR al activar: " .. tostring(fallo)))
    end)
end

function mision.iniciar(funciones)
    combate = funciones
    if not ACTIVADO then return end
    math.randomseed(os.time())
    LoopInGameThreadWithDelay(INTERVALO_MS, function()
        local ok, fallo = pcall(paso)
        if not ok then
            log("ERROR: " .. tostring(fallo))
            e.fase = "fuera"
        end
    end)
    RegisterKeyBind(Key.F4, function()
        ExecuteInGameThread(function()
            local ok, fallo = pcall(probar)
            if not ok then log("ERROR: " .. tostring(fallo)) end
        end)
    end)
end

return mision
