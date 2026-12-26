-- JinetesPrueba: paso 1 del mod "Los Cuatro Jinetes" para Far Far West.
--
--   F8  hace aparecer un Horseman delante de ti
--   F6  retira los que haya creado este mod (nunca los del juego)
--
-- Todo queda anotado en ue4ss/UE4SS.log con la etiqueta [JinetesPrueba].

local UEHelpers = require("UEHelpers")

local PAQUETE = "/Game/Enemies/BP_Enemy_Cryptic_Horseman"
local CLASE = PAQUETE .. ".BP_Enemy_Cryptic_Horseman_C"

local DISTANCIA = 1200      -- a que distancia aparece (100 = 1 metro)
local ALTURA = 250          -- aparece algo elevado para no quedar bajo el suelo
local MAXIMO = 4            -- tope de jinetes creados a la vez
local SOLO_EN_SOLITARIO = true

local creados = {}
local ocupado = false

local function log(texto)
    print("[JinetesPrueba] " .. texto .. "\n")
end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

-- Ejecuta fn en el hilo del juego y anota cualquier error en el log
local function en_juego(fn)
    ExecuteInGameThread(function()
        local ok, fallo = pcall(fn)
        if not ok then log("ERROR: " .. tostring(fallo)) end
    end)
end

local function limpiar_lista()
    local vivos = {}
    for _, jinete in ipairs(creados) do
        if valido(jinete) then table.insert(vivos, jinete) end
    end
    creados = vivos
end

local function contar_jugadores()
    local total = 0
    for _, jugador in pairs(FindAllOf("BP_Player_C") or {}) do
        if valido(jugador) then total = total + 1 end
    end
    return total
end

local function obtener_clase()
    local clase = StaticFindObject(CLASE)
    if not valido(clase) then
        log("El Horseman no estaba en memoria; lo cargo")
        intenta(function()
            local ayuda = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")
            if not valido(ayuda) then return end
            ayuda:GetAsset({ PackageName = FName(PAQUETE), AssetName = FName("BP_Enemy_Cryptic_Horseman_C") })
        end)
        clase = StaticFindObject(CLASE)
    end
    return clase
end

local function informe(jinete, momento)
    if not valido(jinete) then
        log(momento .. ": el jinete ya no existe")
        return
    end
    local function lee(propiedad)
        return tostring(intenta(function() return jinete[propiedad] end))
    end
    local pos = intenta(function() return jinete:K2_GetActorLocation() end)
    log(string.format(
        "%s: vida=%s, IA iniciada=%s, estado=%s, controlador=%s, jefe=%s, posicion=%s",
        momento, lee("health"), lee("isAiStarted"), lee("aiState"),
        tostring(valido(intenta(function() return jinete.Controller end))), lee("isBoss"),
        pos and string.format("%.0f, %.0f, %.0f", pos.X, pos.Y, pos.Z) or "?"))
end

local function aparecer()
    limpiar_lista()
    if #creados >= MAXIMO then
        log("Ya hay " .. MAXIMO .. " jinetes de prueba. Pulsa F6 para retirarlos.")
        return
    end

    local jugador = UEHelpers.GetPlayer()
    if not valido(jugador) or jugador:GetClass():GetFName():ToString() ~= "BP_Player_C" then
        log("No encuentro a tu personaje. Entra en una mision y vuelve a probar.")
        return
    end
    if not jugador:HasAuthority() then
        log("No eres el anfitrion de la partida; no hago nada.")
        return
    end
    if SOLO_EN_SOLITARIO and contar_jugadores() > 1 then
        log("Hay mas jugadores en la partida; esta prueba es solo para jugar en solitario.")
        return
    end

    local clase = obtener_clase()
    if not valido(clase) then
        log("No he podido cargar el Horseman.")
        return
    end

    local pos = jugador:K2_GetActorLocation()
    local giro = jugador:K2_GetActorRotation()
    local rumbo = math.rad(giro.Yaw)
    local destino = {
        X = pos.X + math.cos(rumbo) * DISTANCIA,
        Y = pos.Y + math.sin(rumbo) * DISTANCIA,
        Z = pos.Z + ALTURA,
    }
    -- Mirando hacia el jugador
    local orientacion = { Pitch = 0.0, Yaw = giro.Yaw + 180.0, Roll = 0.0 }

    local jinete = jugador:GetWorld():SpawnActor(clase, destino, orientacion)
    if not valido(jinete) then
        log("El juego no ha dejado crear el Horseman en ese punto. Prueba en un sitio despejado.")
        return
    end
    table.insert(creados, jinete)

    -- Sin controlador, un enemigo se queda quieto
    if not valido(jinete.Controller) then
        log("Ha aparecido sin controlador; le asigno uno")
        jinete:SpawnDefaultController()
    end

    informe(jinete, "Recien creado")
    for _, segundos in ipairs({ 3, 10 }) do
        ExecuteWithDelay(segundos * 1000, function()
            en_juego(function() informe(jinete, "A los " .. segundos .. " s") end)
        end)
    end
end

local function retirar()
    limpiar_lista()
    local total = #creados
    for _, jinete in ipairs(creados) do
        intenta(function() jinete:K2_DestroyActor() end)
    end
    creados = {}
    log("Retirados " .. total .. " jinetes de prueba")
end

RegisterKeyBind(Key.F8, function()
    if ocupado then return end
    ocupado = true
    ExecuteInGameThread(function()
        local ok, fallo = pcall(aparecer)
        if not ok then log("ERROR: " .. tostring(fallo)) end
        ocupado = false
    end)
end)

RegisterKeyBind(Key.F6, function() en_juego(retirar) end)

log("Cargado. F8 = aparece un Horseman, F6 = retirar los creados.")
