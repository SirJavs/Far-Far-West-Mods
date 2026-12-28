-- Toma el mando de un jinete: para la IA del Horseman, que es la que lanza sus ataques de
-- siempre, y se encarga de moverlo, girarlo y animarlo. Solo lo usa el anfitrion.

local cargar = require("cargar")

local mando = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
local QUITAR_IA = true          -- false = vuelven los ataques normales del Horseman
local PASEO = { 2.5, 4.0 }      -- segundos entre un cambio de rumbo y el siguiente
local PERSIGUE = { Hambre = true }      -- va a por ti en lugar de rodearte
local CERCA = 450               -- a esta distancia deja de acercarse

local CARPETA = "/Game/Enemies/Assets/Cryptic/CrypticHorseman/"
-- Animaciones del Horseman y el sonido que las acompana
local GESTOS = {
    encabrita = { "AM_Cryptic_Horseman_AttackB", "S_Horseman_Strike" },
    lanza = { "AM_Cryptic_Horseman_AttackC", "S_Horseman_SummonMissile" },
    invoca = { "AM_Cryptic_Horseman_AttackA", "S_Horseman_Summon" },
}

---------------------------------------------------------------------------
local cargados, avisado = {}, {}

local function log(texto) print("[CuatroJinetes] [mando] " .. texto .. "\n") end

local function una_vez(clave, texto)
    if avisado[clave] then return end
    avisado[clave] = true
    log(texto)
end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

-- IMPORTANTE: pedirle algo a un objeto vacio cierra el juego y pcall no lo evita.
local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function pieza(jinete, cual)
    local c = valido(jinete.actor) and intenta(function() return jinete.actor[cual] end)
    return valido(c) and c or nil
end

local function recurso(paquete)
    if not valido(cargados[paquete]) then cargados[paquete] = cargar(paquete, paquete:match("([^/]+)$")) end
    return valido(cargados[paquete]) and cargados[paquete] or nil
end

local function plano(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end

---------------------------------------------------------------------------
-- IA
---------------------------------------------------------------------------
-- El juego la vuelve a encender por su cuenta (al descongelarse, por ejemplo): se revisa siempre
function mando.tomar(jinete)
    if not QUITAR_IA then return end
    local ia = pieza(jinete, "StateTree")
    if not ia then una_vez("ia", "AVISO: no encuentro la IA del Horseman; conserva sus ataques") return end
    if jinete.sin_ia and intenta(function() return ia:IsRunning() end) ~= true then return end
    local ok, fallo = pcall(function() ia:StopLogic("jinetes") end)
    if not ok then
        ok = pcall(function() ia:SetComponentTickEnabled(false) end)
        una_vez("parar", "AVISO: no puedo parar la IA del todo: " .. tostring(fallo))
    end
    if ok and not jinete.sin_ia then
        jinete.sin_ia = true
        log(jinete.datos.nombre .. ": IA parada, en marcha=" .. tostring(intenta(function() return ia:IsRunning() end)))
    end
end

function mando.soltar(jinete)
    if not jinete.sin_ia then return end
    jinete.sin_ia = nil
    local ia = pieza(jinete, "StateTree")
    if not ia then return end
    intenta(function() ia:SetComponentTickEnabled(true) end)
    intenta(function() ia:StartLogic() end)
end

---------------------------------------------------------------------------
-- Movimiento
---------------------------------------------------------------------------
-- El juego duerme el movimiento de los enemigos parados: hay que despertarlo antes de moverlos
local function despertar(jinete)
    local c = pieza(jinete, "AC_Enemy_Optimize")
    if c then intenta(function() c:F_StartMovement(1.0) end) end
end

function mando.ir_a(jinete, sitio)
    local a = jinete.actor
    local control = valido(a) and intenta(function() return a:GetController() end)
    local ayuda = StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary")
    if not valido(control) or not valido(ayuda) then
        una_vez("ir", "AVISO: no puedo guiar a los jinetes")
        return false
    end
    despertar(jinete)
    return pcall(function() ayuda:SimpleMoveToLocation(control, sitio) end)
end

-- g: jugador al que presta atencion, con .actor y .lugar. sitio: donde esta el jinete.
function mando.mover(jinete, g, sitio, ahora)
    if not jinete.sin_ia or not valido(g.actor) then return end
    if ahora < (jinete.quieto or 0) then return end

    -- La IA era la que elegia a quien mirar
    if jinete.mira ~= g.nombre then
        if pcall(function() jinete.actor:F_SetAttackTarget(g.actor) end) then jinete.mira = g.nombre end
    end
    if ahora < (jinete.proximo_paseo or 0) then return end
    pcall(function() jinete.actor:F_Run() end)
    if PERSIGUE[jinete.datos.nombre] then
        jinete.proximo_paseo = ahora + 0.75
        if plano(sitio, g.lugar) > CERCA then mando.ir_a(jinete, g.suelo or g.lugar) end
        return
    end
    jinete.proximo_paseo = ahora + PASEO[1] + math.random() * (PASEO[2] - PASEO[1])
    local ok, fallo = pcall(function() jinete.actor:F_WalkAround() end)
    if not ok then una_vez("paseo", "AVISO: no pueden rodearte: " .. tostring(fallo)) end
end

-- Se queda en el sitio unos segundos, para atacar
function mando.parar(jinete, ahora, segundos)
    if not jinete.sin_ia then return end
    jinete.quieto = ahora + segundos
    jinete.proximo_paseo = 0
    pcall(function() jinete.actor:F_StopAllMovementsBruteForce() end)
end

-- Velocidad de la embestida. Con nil vuelve la suya.
function mando.velocidad(jinete, valor)
    local m = pieza(jinete, "CharacterMovement")
    if not m then return end
    if valor then
        jinete.aceleracion = jinete.aceleracion or intenta(function() return m.MaxAcceleration end)
        intenta(function() m.MaxWalkSpeed = valor end)
        intenta(function() m.MaxAcceleration = valor * 6 end)
    else
        if type(jinete.aceleracion) == "number" then intenta(function() m.MaxAcceleration = jinete.aceleracion end) end
        jinete.aceleracion = nil
        pcall(function() jinete.actor:F_Run() end)
    end
end

-- Plan B de la embestida, si no ha conseguido arrancar
function mando.empujar(jinete, dir, valor)
    despertar(jinete)
    pcall(function()
        jinete.actor:LaunchCharacter({ X = dir.X * valor, Y = dir.Y * valor, Z = 150.0 }, true, true)
    end)
end

---------------------------------------------------------------------------
-- Gestos
---------------------------------------------------------------------------
-- Se ven y se oyen en todos los PC
function mando.gesto(jinete, cual)
    local g = GESTOS[cual]
    local animacion = recurso(CARPETA .. g[1])
    if not animacion then una_vez(cual, "AVISO: no encuentro " .. g[1]) return end
    pcall(function() jinete.actor:F_RotateToTargetOverTime(0.25, 0.25) end)
    local sonido, alcance = recurso(CARPETA .. g[2]), recurso("/Game/Sound/Attenuators/SA_VeryLarge")
    local ok, fallo = pcall(function() jinete.actor:F_Montage_Multicast(animacion, 1.0, sonido, alcance, 1.0) end)
    if not ok then una_vez("gesto", "AVISO: no puedo animar a los jinetes: " .. tostring(fallo)) end
end

function mando.preparar()
    for _, g in pairs(GESTOS) do
        recurso(CARPETA .. g[1])
        recurso(CARPETA .. g[2])
    end
end

return mando
