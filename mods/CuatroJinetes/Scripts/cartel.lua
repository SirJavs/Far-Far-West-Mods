-- Cartel de SE BUSCA de Los Cuatro Jinetes en el mapa de misiones.
--
-- Cada jefe tiene una ficha (BP_Area_Boss_...) con su nombre, dibujos, color y arena, y cada
-- contrato guarda que ficha usa. El juego trae fichas de jefes que aun no aparecen en ninguna
-- mision: aqui se rellena una con los datos de los jinetes y se cuelga en un contrato.
-- Las fichas de los jefes normales no se tocan.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local cargar = require("cargar")
local red = require("red")

local cartel = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
local NOMBRE = "Los Cuatro Jinetes"
local COLOR = { R = 1.0, G = 0.03, B = 0.02, A = 1.0 }
local PROBABILIDAD = 1.0        -- 1.0 = siempre hay un contrato de los jinetes en el mapa

local CARPETA = "/Game/Objectives/Assets/"
local FICHA = "BP_Area_Boss_Zurker_Tentatrix"           -- sin estrenar en el juego
local MODELO = "BP_Area_Boss_Cryptic_Necromancer"       -- de aqui salen el bando y la arena
local JEFE = "boss_88_9AF37E54492C989D4E77729BCDE33441"
local NUMERO = "missionRandomId_98_B5ED9F364DDED93E4FB014971E51A010"

cartel.CLASE = FICHA .. "_C"

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local e = { intentos = 0 }

local function log(texto) print("[CuatroJinetes] [cartel] " .. texto .. "\n") end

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

local function texto_de(valor)
    if type(valor) == "string" then return valor end
    return valor ~= nil and intenta(function() return valor:ToString() end) or nil
end

local function mundo()
    local m = buscar_mundo()
    return valido(m) and m or nil
end

local function estado_partida()
    local m = mundo()
    local gs = m and intenta(function() return m.GameState end)
    return valido(gs) and gs or nil
end

---------------------------------------------------------------------------
-- Dibujos
---------------------------------------------------------------------------
local function carpeta_mod()
    local origen = intenta(function() return debug.getinfo(1, "S").source end) or ""
    local ruta = origen:gsub("^@", ""):gsub("/", "\\")
    return ruta:match("^(.*)\\[Ss]cripts\\[^\\]*$")
end

local function dibujo(archivo)
    local m = mundo()
    local biblioteca = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    if not m or not valido(biblioteca) then return nil end
    local rutas = { "ue4ss\\Mods\\CuatroJinetes\\imagenes\\" .. archivo }
    local base = carpeta_mod()
    if base then table.insert(rutas, 1, base .. "\\imagenes\\" .. archivo) end
    for _, ruta in ipairs(rutas) do
        local existe = io.open(ruta, "rb")
        if existe then
            existe:close()
            local t = intenta(function() return biblioteca:ImportFileAsTexture2D(m, ruta) end)
            if valido(t) then return t end
            log("AVISO: el juego no ha podido cargar " .. ruta)
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Ficha
---------------------------------------------------------------------------
local function defecto(n)
    local o = StaticFindObject(CARPETA .. n .. ".Default__" .. n .. "_C")
    return valido(o) and o or nil
end

local function arena(ficha)
    return ficha and texto_de(intenta(function() return ficha.levelName end))
end

-- Rellena la ficha si hace falta. Devuelve la clase, o nil si no se puede.
local function vestir_ficha()
    local clase = cargar(CARPETA .. FICHA, FICHA .. "_C")
    local clase_modelo = cargar(CARPETA .. MODELO, MODELO .. "_C")
    local ficha, modelo = defecto(FICHA), defecto(MODELO)
    if not clase or not clase_modelo or not ficha or not modelo then return nil end

    local nivel = arena(modelo)
    if not nivel or nivel == "" then return nil end
    if arena(ficha) == nivel and e.vestida then return clase end

    intenta(function() ficha.levelName = nivel end)
    if arena(ficha) ~= nivel then
        log("AVISO: el juego no acepta cambios en la ficha")
        return nil
    end
    for _, dato in ipairs({ "armyType", "showOnContract", "bossSoundUi" }) do
        local v = intenta(function() return modelo[dato] end)
        if type(v) == "number" or type(v) == "boolean" or valido(v) then intenta(function() ficha[dato] = v end) end
    end
    local grande = dibujo("cartel.png") or intenta(function() return modelo.objectiveIcon end)
    local chico = dibujo("mapa.png") or intenta(function() return modelo.mapIcon end)
    if valido(grande) then intenta(function() ficha.objectiveIcon = grande end) end
    if valido(chico) then intenta(function() ficha.mapIcon = chico end) end
    intenta(function() ficha.objectiveColor = COLOR end)
    intenta(function() ficha.name = FText(NOMBRE) end)
    e.vestida, e.arena = true, nivel
    log(string.format("Ficha lista: nombre=%s, arena=%s, dibujo=%s, icono=%s",
        texto_de(intenta(function() return ficha.name end)) or "?", arena(ficha) or "?",
        nombre(grande) or "?", nombre(chico) or "?"))
    return clase
end

---------------------------------------------------------------------------
-- Contratos del mapa
---------------------------------------------------------------------------
local function gestor()
    for _, g in pairs(FindAllOf("BP_Manager_Contracts_C") or {}) do
        if valido(g) then return g end
    end
    return nil
end

local function poner_jefe(contrato, clase)
    intenta(function() contrato[JEFE] = clase end)
    return nombre(intenta(function() return contrato[JEFE] end)) == nombre(clase)
end

local function refrescar(g)
    intenta(function() g:F_RefreshWithDelay() end)
end

-- Entre mapas, el juego de un invitado descarta la ficha y la volveria a cargar sin rellenar,
-- justo cuando la necesita para la arena. Se guarda en un hueco del motor que nadie usa.
local function conservar(clase)
    local motor = FindFirstOf("GameEngine")
    if not valido(motor) then log("AVISO: no puedo conservar la ficha entre mapas") return end
    if valido(intenta(function() return motor.GameSingleton end)) then
        log("AVISO: el hueco para conservar la ficha ya esta ocupado")
        return
    end
    intenta(function() motor.GameSingleton = clase end)
    log("Ficha conservada entre mapas: " .. tostring(valido(intenta(function() return motor.GameSingleton end))))
end

local function colgar(g)
    if intenta(function() return g:HasAuthority() end) ~= true then
        -- Invitado: el contrato llega del anfitrion, pero la ficha la rellena cada PC
        local clase = not e.vestida and vestir_ficha()
        if clase then
            conservar(clase)
            refrescar(g)
        end
        return
    end
    local lista = intenta(function() return g.suggestedContracts end)
    local n = lista and intenta(function() return #lista end)
    if type(n) ~= "number" or n < 1 then return end

    local contratos, firma, nuestro = {}, {}, nil
    for i = 1, n do
        local c = intenta(function() return lista[i] end)
        local num = c and intenta(function() return c[NUMERO] end)
        if type(num) ~= "number" then return end
        contratos[i] = { i = i, dato = c, num = num, jefe = intenta(function() return c[JEFE] end) }
        table.insert(firma, num)
        if nombre(contratos[i].jefe) == cartel.CLASE then nuestro = contratos[i] end
    end
    firma = table.concat(firma, ",")

    if not red.permitido() then
        -- Con el cooperativo desactivado vuelve el jefe original del contrato
        if nuestro and e.elegido == nuestro.i and valido(e.original) then
            if poner_jefe(nuestro.dato, e.original) then
                log("Hay mas jugadores: retiro el cartel")
                red.enviar(g, "suggestedContracts")
                refrescar(g)
            end
        end
        return
    end
    if nuestro then return end

    if firma ~= e.firma then            -- contratos nuevos: decidir una vez
        e.firma, e.elegido = firma, nil
        if math.random() <= PROBABILIDAD then e.elegido = math.random(n) end
    end
    if not e.elegido or e.intentos > 20 then return end

    local clase = vestir_ficha()
    if not clase then
        e.intentos = e.intentos + 1
        if e.intentos == 5 then log("AVISO: no encuentro las fichas de los jefes") end
        return
    end
    local c = contratos[e.elegido]
    local original = c.jefe
    local n_original = nombre(original)
    if not poner_jefe(c.dato, clase) then
        e.intentos = 99
        log("AVISO: el juego no acepta el cartel")
        return
    end
    e.original = original
    red.enviar(g, "suggestedContracts")
    log("Cartel colgado en el lugar de " .. (n_original or "?"))
    -- Si ese contrato ya estaba elegido, la copia elegida tambien cambia
    local elegido = intenta(function() return g.selectedContractMission end)
    if elegido and intenta(function() return elegido[NUMERO] end) == c.num
        and nombre(intenta(function() return elegido[JEFE] end)) == n_original then
        poner_jefe(elegido, clase)
        red.enviar(g, "selectedContractMission")
    end
    refrescar(g)
end

---------------------------------------------------------------------------
-- En la mision
---------------------------------------------------------------------------
-- true si la mision actual es la del cartel
function cartel.es_su_mision()
    local gs = estado_partida()
    local m = gs and intenta(function() return gs.activeMission end)
    return m ~= nil and nombre(intenta(function() return m[JEFE] end)) == cartel.CLASE
end

-- Pone el icono de los jinetes en el marcador del jefe. Devuelve true cuando esta puesto.
function cartel.marcar()
    local marcadores = FindAllOf("BP_ObjectivePing_Boss_C")
    if not marcadores then return false end
    -- Aqui va el emblema sin marco: el cartel es solo para el mapa de misiones
    local ficha = defecto(FICHA)
    local icono = dibujo("marcador.png") or (ficha and intenta(function() return ficha.mapIcon end))
    if not valido(icono) then return true end
    local hecho = false
    for _, p in pairs(marcadores) do
        if valido(p) then
            intenta(function() p.icon = icono end)
            local pieza = intenta(function() return p.Widget end)
            local w = valido(pieza) and intenta(function() return pieza:GetWidget() end)
            local logo = valido(w) and intenta(function() return w.Image_Logo end)
            if valido(logo) then
                hecho = intenta(function() logo:SetBrushFromTexture(icono, false) return true end) == true
            end
        end
    end
    return hecho
end

-- Se llama una vez por segundo
function cartel.paso()
    -- La ficha debe seguir vestida antes de que la mision cargue la arena
    if e.vestida then
        local ficha = defecto(FICHA)
        if ficha and arena(ficha) ~= e.arena then vestir_ficha() end
    end
    local g = gestor()
    if g then colgar(g) end
end

return cartel
