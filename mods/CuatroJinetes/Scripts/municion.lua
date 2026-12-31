-- Municion durante el combate: las cajas del propio juego. Solo la reparte el anfitrion y la ven
-- todos. Sueltan cajas los jinetes al perder vida y al caer; ademas llega una de reserva si pasa
-- mucho rato sin ninguna, y otra junto a quien se este quedando seco.

local buscar_mundo = require("mundo")
local cargar = require("cargar")
local red = require("red")
local efectos = require("efectos")

local municion = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
local ACTIVADA = true
local TRAMOS = { 0.66, 0.33 }                   -- al bajar de esta parte de su vida
local TRAMOS_MUERTE = { 0.80, 0.60, 0.40, 0.20 }
local RESERVA = 70              -- segundos sin cajas nuevas hasta que llega una tanda de reserva
local POCA = 0.25               -- parte de la municion con la que se considera que vas seco
local OTRA_VEZ = 40             -- segundos entre dos ayudas al mismo jugador
local LEJOS = 4000              -- si el jinete esta mas lejos, las cajas caen junto a un jugador
local MAXIMO = 5                -- cajas por jugador a la vez; las mas viejas se retiran

local CAJA = { { "/Game/GPE/Assets/BP_AmmoBox_Throw", "BP_AmmoBox_Throw_C" }, { "/Game/GPE/BP_AmmoBox", "BP_AmmoBox_C" } }
local CAJA_HECHIZOS = { { "/Game/GPE/Assets/BP_AmmoBox_Spell_Throw", "BP_AmmoBox_Spell_Throw_C" }, { "/Game/GPE/BP_AmmoBox_Spell", "BP_AmmoBox_Spell_C" } }

-- Nombres completos de los datos del juego (0.4.0.2)
local ARMAS = { "datasWepA_24_C099A0F04138D662182F8D9C94DCA8C6", "datasWepB_25_EE50A5DA4381738DA8C10CB8353016D9" }
local TOTAL = "currentTotalAmmos_17_DDF8963D42826C9B6D9A9E92E9563632"

---------------------------------------------------------------------------
local m = nil                   -- estado del combate en curso
local estudiada = false

local function log(texto) print("[CuatroJinetes] [municion] " .. texto .. "\n") end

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

local function lugar(actor)
    local l = valido(actor) and intenta(function() return actor:K2_GetActorLocation() end)
    local t = l and intenta(function() return { X = l.X, Y = l.Y, Z = l.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function plano(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end

local function clase(lista)
    for _, c in ipairs(lista) do
        local k = cargar(c[1], c[2])
        if valido(k) then return k end
    end
    return nil
end

-- Una vez: apunta los datos de la caja, para saber cuanto da
local function estudiar(caja)
    if estudiada then return end
    estudiada = true
    local notas = {}
    local c = intenta(function() return caja:GetClass() end)
    for _ = 1, 3 do
        if not valido(c) or nombre(c) == "Actor" then break end
        intenta(function()
            c:ForEachProperty(function(p)
                local n = intenta(function() return p:GetFName():ToString() end)
                local v = n and n ~= "UberGraphFrame" and intenta(function() return caja[n] end)
                if type(v) == "number" or type(v) == "boolean" then notas[#notas + 1] = n .. "=" .. tostring(v) end
            end)
        end)
        local actual = c
        c = intenta(function() return actual:GetSuperStruct() end)
    end
    log("Datos de la caja " .. (nombre(intenta(function() return caja:GetClass() end)) or "?") .. ": " .. table.concat(notas, ", "))
end

local function crear(lista, sitio)
    local c, mundo = clase(lista), buscar_mundo()
    if not c or not valido(mundo) then return false end
    local giro = { Pitch = 0.0, Yaw = math.random(0, 359) + 0.0, Roll = 0.0 }
    local o = intenta(function() return mundo:SpawnActor(c, sitio, giro) end)
    if not valido(o) then return false end
    table.insert(m.cajas, o)
    estudiar(o)
    return true
end

-- Quita las mas viejas si se acumulan
local function ordenar()
    for i = #m.cajas, 1, -1 do
        if not valido(m.cajas[i]) then table.remove(m.cajas, i) end
    end
    while #m.cajas > MAXIMO * math.max(1, #m.gente) do
        local o = table.remove(m.cajas, 1)
        intenta(function() o:K2_DestroyActor() end)
    end
end

-- Una tanda alrededor de un sitio
local function soltar(centro, balas, hechizos, motivo)
    local hechas, total = 0, balas + hechizos
    local desde = math.random() * 2 * math.pi
    for i = 1, total do
        local a = desde + 2 * math.pi * i / total
        local sitio = { X = centro.X + math.cos(a) * 130, Y = centro.Y + math.sin(a) * 130, Z = centro.Z + 120 }
        if crear(i <= balas and CAJA or CAJA_HECHIZOS, sitio) then hechas = hechas + 1 end
    end
    m.ultima = m.ahora
    log(string.format("%s: %d cajas de %d; municion de cada uno: %s", motivo, hechas, total, m.cuanta or "?"))
    if hechas == 0 then
        m.fallos = (m.fallos or 0) + 1
        if m.fallos >= 3 then log("AVISO: no puedo crear cajas de municion") m.apagada = true end
    end
    ordenar()
    return hechas > 0
end

-- Municion total de un jugador, o nil si no se sabe
local function municion_de(jugador)
    local e = intenta(function() return jugador.PlayerState end)
    if not valido(e) then return nil end
    local suma
    for _, arma in ipairs(ARMAS) do
        local v = intenta(function() return e.playerRuntimeStats[arma][TOTAL] end)
        if type(v) == "number" then suma = (suma or 0) + v end
    end
    return suma
end

-- Una vez por segundo: quien juega y cuanto le queda
local function mirar_gente()
    if m.ahora < (m.proxima or 0) then return end
    m.proxima = m.ahora + 1
    m.gente = {}
    local t = {}
    for _, j in ipairs(red.vivos()) do
        local n, l = nombre(j), lugar(j)
        if n and l then
            local tiene = municion_de(j)
            if tiene then m.tope[n] = math.max(m.tope[n] or 0, tiene) end
            table.insert(m.gente, { nombre = n, lugar = l, tiene = tiene, tope = m.tope[n] })
            t[#t + 1] = tiene and string.format("%d/%d", tiene, m.tope[n]) or "?"
        end
    end
    m.cuanta = table.concat(t, " ")
end

local function cerca_de(l)
    local mejor, d = nil, math.huge
    for _, g in ipairs(m.gente) do
        local x = plano(g.lugar, l)
        if x < d then mejor, d = g, x end
    end
    return mejor, d
end

-- Donde caen: con el jinete, o junto al jugador mas cercano si se ha ido lejos
local function sitio_de(jinete)
    local l = lugar(jinete.actor) or jinete.ultimo_sitio
    if not l then return m.gente[1] and m.gente[1].lugar end
    local g, d = cerca_de(l)
    if g and d > LEJOS then return g.lugar end
    return l
end

local function tanda(jinete, motivo)
    local l = sitio_de(jinete)
    if not l then return end
    local n = math.max(1, #m.gente)
    if soltar(l, n, math.ceil(n / 2), motivo) and not m.avisado then
        m.avisado = true
        efectos.aviso("Los jinetes sueltan cajas de balas: recogedlas")
    end
end

---------------------------------------------------------------------------
-- Funciones que usa main.lua
---------------------------------------------------------------------------
function municion.empezar()
    if not ACTIVADA then return end
    m = { ahora = os.clock(), ultima = os.clock(), cajas = {}, gente = {}, tope = {}, ayudado = {} }
end

function municion.paso(jinetes)
    if not m or m.apagada then return end
    m.ahora = os.clock()
    mirar_gente()
    if #m.gente == 0 then return end
    if not m.empezado then
        -- Se llega al jefe con lo que ha sobrado de la mision
        m.empezado = true
        local g = m.gente[1]
        soltar({ X = g.lugar.X, Y = g.lugar.Y, Z = g.lugar.Z }, #m.gente, math.ceil(#m.gente / 2), "Al empezar")
    end
    for _, jinete in ipairs(jinetes) do
        if jinete.listo and not jinete.caido and jinete.vida_maxima and valido(jinete.actor) then
            jinete.ultimo_sitio = lugar(jinete.actor) or jinete.ultimo_sitio
            local v = intenta(function() return jinete.actor.health end)
            local tramos = jinete.datos.invencible and TRAMOS_MUERTE or TRAMOS
            local toca = (jinete.tramo or 0) + 1
            if type(v) == "number" and v > 0 and tramos[toca] and v <= jinete.vida_maxima * tramos[toca] then
                -- Si de un golpe pasa varios tramos, cuenta como uno
                while tramos[toca + 1] and v <= jinete.vida_maxima * tramos[toca + 1] do toca = toca + 1 end
                jinete.tramo = toca
                tanda(jinete, jinete.datos.nombre .. " suelta municion")
            end
        end
    end
    for _, g in ipairs(m.gente) do
        if g.tiene and g.tope and g.tope > 0 and g.tiene <= g.tope * POCA
            and m.ahora - (m.ayudado[g.nombre] or -OTRA_VEZ) >= OTRA_VEZ then
            m.ayudado[g.nombre] = m.ahora
            soltar(g.lugar, 1, 0, "A alguien le queda poca")
        end
    end
    if m.ahora - m.ultima >= RESERVA then
        local g = m.gente[math.random(#m.gente)]
        soltar(g.lugar, #m.gente, 0, "Reserva")
    end
end

function municion.ha_caido(jinete)
    -- Muerte cae la ultima: ya no hace falta
    if not m or m.apagada or #m.gente == 0 or jinete.datos.invencible then return end
    tanda({ ultimo_sitio = jinete.ultimo_sitio }, jinete.datos.nombre .. " deja municion al caer")
end

-- recoger: se cancela el combate y las cajas se van con el. Si no, se quedan para quien las quiera.
function municion.terminar(recoger)
    if m and recoger then
        for _, o in ipairs(m.cajas) do
            if valido(o) then intenta(function() o:K2_DestroyActor() end) end
        end
    end
    m = nil
end

return municion
