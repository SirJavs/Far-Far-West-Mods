-- Lo que cada PC aplica a su propio jugador: la lentitud de Hambre y los consejos en pantalla.
-- Lo usan el anfitrion (poderes.lua) y los invitados (cliente.lua).

local red = require("red")

local efectos = {}

efectos.HAMBRUNA_RADIO = 900    -- 100 = 1 metro
local LENTO = -180.0

local CONSEJOS = {
    charcos = "Peste os persigue con acido: no te pares",
    cuervos = "Peste llama a sus cuervos",
    embestida = "Guerra va a embestir: apartate a un lado",
    hambruna = "Hambre te roba la vida: alejate de el",
    lluvia = "Llueve fuego: sal de las marcas",
    espectros = "Muerte levanta a sus espectros",
    siega = "La Siega: esquiva los circulos y salta la onda",
}

local lento = nil               -- personaje al que se le ha bajado la velocidad
local contado = {}

local function log(texto) print("[CuatroJinetes] [efectos] " .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function nombre(objeto)
    if not valido(objeto) then return nil end
    return intenta(function() return objeto:GetFName():ToString() end)
end

function efectos.aviso(texto)
    local j = red.jugador()
    local estado = j and intenta(function() return j.PlayerState end)
    if valido(estado) then intenta(function() estado:F_ShortMessage_Server(FText(texto)) end) end
end

function efectos.consejo(poder)
    if contado[poder] or not CONSEJOS[poder] then return end
    contado[poder] = true
    efectos.aviso(CONSEJOS[poder])
end

-- La lentitud se suma al empezar y se resta al acabar, como hacen los efectos del juego.
-- j: el personaje de este PC.
function efectos.lentitud(poner, j)
    -- Si ha reaparecido, el personaje nuevo no arrastra nada
    if lento and valido(j) and nombre(lento) ~= nombre(j) then lento = nil end
    if poner and not lento and valido(j) then
        local ok, fallo = pcall(function() j:F_UpdateSpeed(LENTO) end)
        if ok then lento = j else log("ERROR: no puedo ralentizar: " .. tostring(fallo)) end
        log("Lentitud puesta: buffMoveSpeed=" .. tostring(intenta(function() return j.buffMoveSpeed end)))
    elseif not poner and lento then
        local antes = lento
        lento = nil
        if valido(antes) then
            intenta(function() antes:F_UpdateSpeed(-LENTO) end)
            log("Lentitud quitada: buffMoveSpeed=" .. tostring(intenta(function() return antes.buffMoveSpeed end)))
        end
    end
end

-- Al cambiar de mapa el personaje ya no existe: no se toca
function efectos.olvidar() lento = nil end

return efectos
