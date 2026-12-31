-- Lado de los invitados: reconoce a los jinetes que lleva el anfitrion y los viste igual.
-- Aqui no se decide nada del combate: solo aspecto, consejos y la lentitud de Hambre.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local red = require("red")
local efectos = require("efectos")
local aspecto = require("aspecto")
local barra = require("barra")
local JINETES = require("fichas")

local cliente = {}

local HORSEMAN = "BP_Enemy_Cryptic_Horseman_C"
local INTERVALO_MS = 250
local SIN_CODIGO = 8            -- comprobaciones sin codigo antes de dejar de tratarlo como jinete

local vistos = {}               -- clave del Horseman -> jinete
local tarea, mundo_actual, yo = nil, nil, nil

local function log(texto) print("[CuatroJinetes] [invitado] " .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

-- IMPORTANTE: pedirle algo a un objeto vacio cierra el juego y pcall no lo evita.
local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function lugar(actor)
    local l = valido(actor) and intenta(function() return actor:K2_GetActorLocation() end)
    local t = l and intenta(function() return { X = l.X, Y = l.Y, Z = l.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function nombre_mundo()
    local m = buscar_mundo()
    return valido(m) and intenta(function() return m:GetFullName() end) or nil
end

local function soltar(clave, jinete, tocar)
    vistos[clave] = nil
    if not tocar then return end
    barra.quitar(jinete)
    if jinete.resplandece and valido(jinete.actor) then aspecto.resplandor(jinete, nil) end
    aspecto.desvestir(jinete)
end

local function parar()
    if tarea then CancelDelayedAction(tarea) end
    tarea = nil
end

-- Copia en este PC lo que el anfitrion dice que hace el jinete. Devuelve true si esta frenando.
local function seguir(jinete, poder, senales, yo)
    local function hay(cual) return senales & cual ~= 0 end
    local n = red.PODERES[poder]
    aspecto.avisar(jinete, hay(red.AVISA))
    if hay(red.AVISA) and n then efectos.consejo(n) end
    if hay(red.VULNERABLE) and not jinete.liberado then
        jinete.liberado = true
        aspecto.luz(jinete, aspecto.LUZ_VULNERABLE)
        aspecto.cambiar_color(jinete, aspecto.LUZ_VULNERABLE)
    end
    if hay(red.FURIOSO) and not jinete.furioso then
        jinete.furioso = true
        aspecto.avivar(jinete, 1.8)
    end
    local hambruna = n == "hambruna" and hay(red.ACTIVO)
    if hambruna ~= (jinete.resplandece or false) then
        jinete.resplandece = hambruna
        aspecto.resplandor(jinete, hambruna and efectos.HAMBRUNA_RADIO or nil)
    end
    local a, b = hambruna and lugar(jinete.actor), yo and lugar(yo)
    return a and b and math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) < efectos.HAMBRUNA_RADIO
        and math.abs(a.Z - b.Z) < 600 or false
end

local function paso()
    if nombre_mundo() ~= mundo_actual then
        -- Todo lo del mapa anterior ya no existe
        vistos = {}
        efectos.olvidar()
        barra.olvidar()
        parar()
        return
    end
    local frena = false
    for clave, jinete in pairs(vistos) do
        local vida = valido(jinete.actor) and intenta(function() return jinete.actor.health end)
        if type(vida) ~= "number" or vida <= 0 then
            log(jinete.datos.nombre .. " ha caido")
            soltar(clave, jinete, true)
        else
            local id, poder, senales = red.leer(jinete.actor)
            if id == jinete.id then
                jinete.sin_codigo = 0
                frena = seguir(jinete, poder, senales, yo) or frena
                aspecto.actualizar(jinete)
                -- La mayor vida que se le ha visto; la maxima llega con el codigo en los decimales
                local maxima = intenta(function() return jinete.actor.defaultHealRuntime end)
                jinete.vida_maxima = math.max(jinete.vida_maxima or 0, vida, type(maxima) == "number" and math.floor(maxima) or 0)
                barra.actualizar(jinete, vida, jinete.vida_maxima, jinete.datos.invencible and not jinete.liberado)
            else
                jinete.sin_codigo = jinete.sin_codigo + 1
                if jinete.sin_codigo > SIN_CODIGO then soltar(clave, jinete, true) end
            end
        end
    end
    efectos.lentitud(frena, yo)
    if next(vistos) == nil then parar() end
end

-- Se llama una vez por segundo: busca jinetes nuevos
function cliente.buscar()
    local mundo = nombre_mundo()
    if not mundo then return end
    if mundo ~= mundo_actual then
        vistos, mundo_actual = {}, mundo
        efectos.olvidar()
        barra.olvidar()
    end
    yo = red.jugador()
    for _, h in pairs(FindAllOf(HORSEMAN) or {}) do
        local clave = valido(h) and intenta(function() return h:GetFullName() end)
        local id = clave and not vistos[clave] and red.leer(h)
        local vida = id and intenta(function() return h.health end)
        if type(vida) == "number" and vida > 0 then
            local jinete = { id = id, datos = JINETES[id], actor = h, sin_codigo = 0 }
            vistos[clave] = jinete
            log("Reconozco a " .. jinete.datos.nombre)
            local t = jinete.datos.tamano
            intenta(function() h:SetActorScale3D({ X = t, Y = t, Z = t }) end)
            aspecto.luz(jinete, jinete.datos.luz)
            aspecto.vestir(jinete)
        end
    end
    if next(vistos) and not tarea then
        tarea = LoopInGameThreadWithDelay(INTERVALO_MS, function()
            local ok, fallo = pcall(paso)
            if not ok then log("ERROR: " .. tostring(fallo)) end
        end)
    end
end

return cliente
