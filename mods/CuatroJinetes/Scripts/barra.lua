-- Barras de vida de los jinetes en lo alto de la pantalla: la misma que usa el juego para sus
-- jefes, una por jinete. Muerte la lleva a tamano normal y los otros tres debajo, mas pequenas.
-- La de Muerte se ve apagada mientras es invencible. Cada PC pinta las suyas.

local buscar_mundo = require("mundo")
local cargar = require("cargar")

local barra = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
local ACTIVADAS = true
local PAQUETE = "/Game/Interfaces/Boss/UI_Lifebar_Boss"
-- Sitio de cada una: x e y respecto a donde la pone el juego (pantalla de 1920 x 1080), y tamano
local SITIO = {
    [4] = { x = 0, y = 0, escala = 1.0 },           -- Muerte
    [1] = { x = -395, y = 139, escala = 0.62 },     -- Peste
    [2] = { x = 0, y = 139, escala = 0.62 },        -- Guerra
    [3] = { x = 395, y = 139, escala = 0.62 },      -- Hambre
}
local APAGADA, ENCENDIDA = 1, 0

---------------------------------------------------------------------------
local puestas = {}              -- numero de jinete -> barra
local fallos = 0

local function log(texto) print("[CuatroJinetes] [barra] " .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

-- IMPORTANTE: pedirle algo a un objeto vacio cierra el juego y pcall no lo evita.
local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function poner(jinete, tope)
    local clase = cargar(PAQUETE, "UI_Lifebar_Boss_C")
    local fabrica = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local mundo = buscar_mundo()
    if not valido(clase) or not valido(fabrica) or not valido(mundo) then return nil, "no encuentro la barra del juego" end
    local ok, w = pcall(function() return fabrica:Create(mundo, clase, nil) end)
    if not ok or not valido(w) then return nil, "no se crea: " .. tostring(w) end

    local s, c = SITIO[jinete.id], jinete.datos.luz
    local color = { R = c.R + 0.0, G = c.G + 0.0, B = c.B + 0.0, A = 1.0 }
    -- La barra los lee al salir a la pantalla
    intenta(function() w.color = color end)
    intenta(function() w.bossMaxHealth = tope + 0.0 end)
    intenta(function() w.currentBossHealth = tope + 0.0 end)
    local fuera, fallo = pcall(function() w:AddToViewport(0) end)
    if not fuera then return nil, tostring(fallo) end
    intenta(function() w:SetRenderTransformPivot({ X = 0.5, Y = 0.0 }) end)
    intenta(function()
        w:SetRenderTransform({ Translation = { X = s.x + 0.0, Y = s.y + 0.0 }, Scale = { X = s.escala, Y = s.escala },
            Shear = { X = 0.0, Y = 0.0 }, Angle = 0.0 })
    end)
    local texto = intenta(function() return w.Text_BossName end)
    if valido(texto) then intenta(function() texto:SetText(FText(jinete.datos.nombre)) end) end
    log(string.format("Barra de %s puesta, vida maxima=%.0f (la barra dice %s)", jinete.datos.nombre, tope,
        tostring(intenta(function() return w.bossMaxHealth end))))
    return { w = w, tope = tope, vida = tope }
end

-- Crea la barra si hace falta y la pone al dia. tope: la vida con la que empezo.
function barra.actualizar(jinete, vida, tope, invencible)
    if not ACTIVADAS or not SITIO[jinete.id] or fallos >= 3 then return end
    if type(vida) ~= "number" or type(tope) ~= "number" or tope <= 0 then return end
    local b = puestas[jinete.id]
    if b and not valido(b.w) then b = nil puestas[jinete.id] = nil end
    if not b then
        local fallo
        b, fallo = poner(jinete, tope)
        if not b then
            fallos = fallos + 1
            log("AVISO: " .. tostring(fallo))
            return
        end
        puestas[jinete.id] = b
    end
    if tope > b.tope + 0.5 then
        b.tope, b.vida = tope, nil
        intenta(function() b.w.bossMaxHealth = tope + 0.0 end)
    end
    if not b.vida or math.abs(vida - b.vida) > 0.5 then
        b.vida = vida
        intenta(function() b.w:F_UpdateBossHealth(math.max(0, vida) + 0.0) end)
    end
    local estado = invencible and APAGADA or ENCENDIDA
    if estado ~= (b.estado or ENCENDIDA) then
        intenta(function() b.w:F_SetBossBarStatus(estado) end)
    end
    b.estado = estado
end

-- Se vacia y se va con la animacion del juego
function barra.quitar(jinete)
    local b = puestas[jinete.id]
    puestas[jinete.id] = nil
    if not b or not valido(b.w) then return end
    intenta(function() b.w:F_UpdateBossHealth(0.0) end)
    intenta(function() b.w:F_RemoveBossBar() end)
end

function barra.quitar_todas()
    for id in pairs(SITIO) do barra.quitar({ id = id }) end
end

-- Al cambiar de mapa el juego ya las ha borrado
function barra.olvidar() puestas = {} end

return barra
