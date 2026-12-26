-- Cambia el caballo de un jinete por otro animal del juego.
--
-- El Horseman es una sola malla (jinete + caballo). El truco: se ocultan los huesos
-- del caballo y se engancha debajo otro animal con su propia animacion.
-- El caballo solo se oculta cuando el animal nuevo ya esta en su sitio.

local cargar = require("cargar")

local montura = {}

local PRE = "[CuatroJinetes] [montura] "

local VELOCIDAD_ANDAR = 40      -- por debajo se considera parado
local VELOCIDAD_CORRER = 600

-- Huesos del Horseman
local JINETE = { "RootGrunt", "DEF_Pelvis", "DEF_Head", "DEF_Hand_L", "DEF_Hand_R", "DEF_Foot_L", "DEF_Foot_R", "Weapon" }
local CABALLO = {
    "COG", "Spine_01_B", "Spine_02_B", "DEF_Spine_01_B", "DEF_Spine_02_B", "DEF_Neck_B", "DEF_Head_B", "DEF_Mouth",
    "DEF_Hips", "DEF_Tail_01",
    "DEF_Leg_Front_L", "DEF_Shin_Front_L", "DEF_Foot_Front_L", "DEF_Toes_Front_L",
    "DEF_Leg_Front_R", "DEF_Shin_Front_R", "DEF_Foot_Front_R", "DEF_Toes_Front_R",
    "DEF_Leg_Back_L", "DEF_Shin_Back_L", "DEF_Foot_Back_L", "DEF_Toes_Back_L",
    "DEF_Leg_Back_R", "DEF_Shin_Back_R", "DEF_Foot_Back_R", "DEF_Toes_Back_R",
}

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local function log(texto) print(PRE .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function vector(fn)
    local v = intenta(fn)
    local t = v and intenta(function() return { X = v.X, Y = v.Y, Z = v.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function punto(malla, hueso)
    return vector(function() return malla:GetSocketLocation(FName(hueso)) end)
end

local function huesos(malla)
    local salida = {}
    local total = intenta(function() return malla:GetNumBones() end) or 0
    for i = 0, total - 1 do
        local n = intenta(function() return malla:GetBoneName(i):ToString() end)
        if n then table.insert(salida, n) end
    end
    return salida
end

local function contiene(texto, palabras)
    texto = texto:lower()
    for _, palabra in ipairs(palabras) do
        if texto:find(palabra, 1, true) then return true end
    end
    return false
end

local function media(malla, nombres)
    local s, n = { X = 0, Y = 0, Z = 0 }, 0
    for _, hueso in ipairs(nombres) do
        local p = punto(malla, hueso)
        if p then s.X, s.Y, s.Z, n = s.X + p.X, s.Y + p.Y, s.Z + p.Z, n + 1 end
    end
    if n == 0 then return nil end
    return { X = s.X / n, Y = s.Y / n, Z = s.Z / n }
end

local function rumbo(desde, hasta)
    if not desde or not hasta then return nil end
    local x, y = hasta.X - desde.X, hasta.Y - desde.Y
    if x * x + y * y < 25 then return nil end
    return math.deg(math.atan(y, x))
end

---------------------------------------------------------------------------
-- Ocultar el caballo original
---------------------------------------------------------------------------
-- Ocultar un hueso oculta tambien a sus hijos, asi que nunca se toca uno del
-- que cuelgue alguna parte del jinete.
local function ocultar_caballo(malla)
    local function padre(hueso)
        local p = intenta(function() return malla:GetParentBone(FName(hueso)):ToString() end)
        if p and p ~= "None" and p ~= "" and p ~= hueso then return p end
        return nil
    end

    local intocables = {}
    for _, hueso in ipairs(JINETE) do
        local actual = hueso
        for _ = 1, 60 do
            if not actual then break end
            intocables[actual] = true
            actual = padre(actual)
        end
    end

    local ocultos, saltados = {}, {}
    for _, hueso in ipairs(CABALLO) do
        if intocables[hueso] then
            table.insert(saltados, hueso)
        elseif intenta(function() malla:HideBoneByName(FName(hueso), 0) return true end) then
            table.insert(ocultos, hueso)
        end
    end
    log("Caballo: " .. #ocultos .. " huesos ocultos"
        .. (#saltados > 0 and ("; no se pueden ocultar: " .. table.concat(saltados, ", ")) or ""))
    return #ocultos > 0
end

---------------------------------------------------------------------------
-- Animal nuevo
---------------------------------------------------------------------------
local function animar(m, cual, ritmo)
    if m.animacion ~= cual and m.animaciones[cual] then
        m.malla:PlayAnimation(m.animaciones[cual], true)
        m.animacion = cual
    end
    intenta(function() m.malla:SetPlayRate(ritmo or 1.0) end)
end

-- Coloca el animal con el lomo a la altura y en el sitio del lomo del caballo
local function encajar(m, malla, datos, tamano)
    local suelo = vector(function() return malla:K2_GetComponentLocation() end)
    local lomo_caballo = media(malla, { "DEF_Spine_01_B", "DEF_Spine_02_B" })
    local todos = huesos(m.malla)
    log("Huesos de la montura (" .. #todos .. "): " .. table.concat(todos, ", "))

    local lomo, cabeza, cola = {}, nil, nil
    for _, h in ipairs(todos) do
        if contiene(h, { "spine", "chest", "torso", "body" }) and not contiene(h, { "ik", "target", "pole" }) then
            table.insert(lomo, h)
        end
        if not cabeza and contiene(h, { "head" }) then cabeza = h end
        if not cola and contiene(h, { "hip", "pelvis", "tail" }) then cola = h end
    end

    -- Que miren hacia el mismo lado
    local mira_caballo = rumbo(punto(malla, "DEF_Hips"), punto(malla, "DEF_Head_B"))
    local mira_animal = cabeza and cola and rumbo(punto(m.malla, cola), punto(m.malla, cabeza))
    local giro = datos.giro or 0
    if mira_caballo and mira_animal then
        local diferencia = (mira_caballo - mira_animal + 540) % 360 - 180
        giro = giro + math.floor(diferencia / 90 + 0.5) * 90
    end
    if giro ~= 0 then
        local r = malla:K2_GetComponentRotation()
        m.actor:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = r.Yaw + giro, Roll = r.Roll }, true)
    end

    local escala = tamano
    local altura = #lomo > 0 and media(m.malla, lomo)
    if suelo and lomo_caballo and altura and altura.Z - suelo.Z > 5 and lomo_caballo.Z - suelo.Z > 5 then
        escala = (lomo_caballo.Z - suelo.Z) / (altura.Z - suelo.Z)
        if escala < 0.3 or escala > 5 then escala = tamano end
    else
        log("AVISO: no puedo comparar los lomos; uso el tamano del jinete")
    end
    escala = escala * (datos.escala or 1.0)
    m.actor:SetActorScale3D({ X = escala, Y = escala, Z = escala })

    altura = #lomo > 0 and media(m.malla, lomo)
    if suelo and lomo_caballo and altura then
        local destino = {
            X = suelo.X + lomo_caballo.X - altura.X,
            Y = suelo.Y + lomo_caballo.Y - altura.Y,
            Z = suelo.Z + (datos.subir or 0) * tamano,
        }
        if not intenta(function() m.actor:K2_SetActorLocation(destino, false, {}, true) return true end) then
            log("AVISO: no he podido centrar la montura")
        end
    end
    log(string.format("Encaje: escala=%.2f, giro=%.0f, lomo caballo=%.0f, lomo montura=%.0f", escala, giro,
        lomo_caballo and suelo and lomo_caballo.Z - suelo.Z or -1, altura and suelo and altura.Z - suelo.Z or -1))
end

-- Devuelve la montura { actor, malla, ... } o nil si no se ha podido poner
function montura.poner(jinete, datos)
    local malla = intenta(function() return jinete.actor.Mesh end)
    local clase = StaticFindObject("/Script/Engine.SkeletalMeshActor")
    local modelo = cargar(datos.modelo)
    if not valido(malla) or not valido(clase) or not modelo then
        log("AVISO: falta el modelo de la montura; se queda el caballo")
        return nil
    end

    local m = { animaciones = {} }
    for cual, ruta in pairs(datos.animaciones) do
        m.animaciones[cual] = cargar(ruta)
        if not m.animaciones[cual] then log("AVISO: no encuentro " .. ruta) end
    end

    local pos = vector(function() return malla:K2_GetComponentLocation() end)
    local r = malla:K2_GetComponentRotation()
    local actor = jinete.actor:GetWorld():SpawnActor(clase, pos, { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll })
    if not valido(actor) then log("AVISO: no he podido crear la montura") return nil end
    m.actor = actor

    local ok, fallo = pcall(function()
        m.malla = actor.SkeletalMeshComponent
        m.malla:SetCollisionEnabled(0)
        if not intenta(function() m.malla:SetSkeletalMeshAsset(modelo) return true end) then
            m.malla:SetSkeletalMesh(modelo, true)
        end
        encajar(m, malla, datos, jinete.datos.tamano)
        animar(m, "quieto")
        -- 1 = conservar la posicion actual en el mundo
        actor:K2_AttachToComponent(malla, FName("None"), 1, 1, 1, false)
        assert(ocultar_caballo(malla), "no se ha podido ocultar el caballo")
    end)
    if not ok then
        log("ERROR: " .. tostring(fallo) .. "; se queda el caballo")
        intenta(function() actor:K2_DestroyActor() end)
        return nil
    end
    log(jinete.datos.nombre .. ": montura lista")
    return m
end

-- Elige la animacion segun la velocidad. Se llama en cada comprobacion del combate.
function montura.actualizar(jinete)
    local m = jinete.montura
    if not m or not valido(m.actor) or not valido(m.malla) then return end

    local v = vector(function() return jinete.actor:GetVelocity() end)
    if v then
        local rapidez = math.sqrt(v.X * v.X + v.Y * v.Y)
        if rapidez < VELOCIDAD_ANDAR then
            animar(m, "quieto")
        elseif rapidez < VELOCIDAD_CORRER then
            animar(m, "andar", math.max(0.7, rapidez / 300))
        else
            animar(m, "correr", math.min(1.8, math.max(0.8, rapidez / 1200)))
        end
    end

    -- Si el juego esconde al jinete (por ejemplo, al teletransportarse), tambien al animal
    local oculto = intenta(function() return jinete.actor.bHidden end) == true
    if oculto ~= (m.oculto or false) then
        intenta(function() m.actor:SetActorHiddenInGame(oculto) end)
        m.oculto = oculto
    end
end

return montura
