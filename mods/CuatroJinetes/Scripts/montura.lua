-- Cambia el caballo de un jinete por otro animal del juego.
--
-- El Horseman es una sola malla (jinete + caballo). El truco: se ocultan los huesos
-- del caballo y se engancha debajo otro animal con su propia animacion.
-- El caballo solo se oculta cuando el animal nuevo ya esta en su sitio.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local cargar = require("cargar")

local montura = {}

local PRE = "[CuatroJinetes] [montura] "

-- Movimiento (se puede retocar)
local PASO_MS = 33              -- cada cuanto se actualiza (33 = 30 veces por segundo)
local ANDAR = 350               -- velocidad a la que anda del todo
local CORRER = 1700             -- velocidad a la que corre del todo
local CARGA_MAXIMA = 0.8        -- 1.0 = animacion de carga completa; menos = trote
local SUAVIDAD = 3.5            -- cuanto tarda en cambiar de ritmo (menos = mas lento)
local REBOTE = 0.5              -- cuanto acompana el lomo el vaiven del jinete
local INCLINACION = 5           -- grados maximos al girar
local CABECEO = 3               -- grados maximos al arrancar o frenar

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

-- IMPORTANTE: pedirle algo a un objeto vacio cierra el juego y pcall no lo evita.
-- Todo objeto que devuelva el juego pasa por valido() antes de usarse.
local function nombre(objeto)
    if not valido(objeto) then return nil end
    return intenta(function() return objeto:GetFName():ToString() end)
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
local function limita(v, minimo, maximo) return math.max(minimo, math.min(maximo, v)) end

local function mezcla(a, b, f) return a + (b - a) * f end

-- Reproduce una animacion suelta
local function animar(m, cual, repetir)
    if m.animacion ~= cual and m.animaciones[cual] then
        m.malla:PlayAnimation(m.animaciones[cual], repetir)
        m.animacion = cual
    end
end

-- En la mezcla del juego, cada animacion ocupa un punto. Busca los de quieto, andar y correr.
local function puntos_mezcla(asset)
    local datos = intenta(function() return asset.SampleData end)
    local total = datos and intenta(function() return #datos end) or 0
    local p, notas = {}, {}
    for i = 1, total do
        local n = nombre(intenta(function() return datos[i].Animation end))
        local v = vector(function() return datos[i].SampleValue end)
        if n and v then
            table.insert(notas, string.format("%s=(%.0f, %.0f)", n, v.X, v.Y))
            if not contiene(n, { "left", "right", "back" }) then
                if contiene(n, { "idle" }) then p.quieto = p.quieto or v
                elseif contiene(n, { "walk" }) then p.andar = p.andar or v
                elseif contiene(n, { "run", "sprint" }) then
                    -- Si hay varias (correr, esprintar), la mas rapida
                    local lejos = math.abs(v.X) + math.abs(v.Y)
                    if not p.correr or lejos > math.abs(p.correr.X) + math.abs(p.correr.Y) then p.correr = v end
                end
            end
        end
    end
    log("Mezcla: " .. (#notas > 0 and table.concat(notas, ", ") or "no puedo leer sus puntos"))
    if not p.quieto or not p.correr then return nil end
    if not p.andar then
        p.andar = { X = mezcla(p.quieto.X, p.correr.X, 0.4), Y = mezcla(p.quieto.Y, p.correr.Y, 0.4), Z = 0.0 }
    end
    -- Si el eje es la velocidad real del animal, basta con darle la del jinete
    local recorrido = math.max(math.abs(p.correr.X - p.quieto.X), math.abs(p.correr.Y - p.quieto.Y))
    if recorrido >= 800 then p.velocidad = recorrido end
    return p
end

local function mover_mezcla(m, desde, hasta, f)
    local punto_nuevo = { X = mezcla(desde.X, hasta.X, f), Y = mezcla(desde.Y, hasta.Y, f), Z = 0.0 }
    local instancia = intenta(function() return m.malla:GetAnimInstance() end)
    if not valido(instancia) then return false end
    return intenta(function() instancia:SetBlendSpacePosition(punto_nuevo) return true end)
        or intenta(function() instancia:SetBlendSpaceInput(punto_nuevo) return true end)
        or false
end

local function empezar_mezcla(m)
    if not m.puntos then return false end
    m.malla:PlayAnimation(m.mezcla, true)
    m.animacion = "mezcla"
    return mover_mezcla(m, m.puntos.quieto, m.puntos.andar, 0)
end

-- Coloca el animal con el lomo a la altura y en el sitio del lomo del caballo.
-- Los que vuelan (datos.vuela) no pisan el suelo: tras aplicar su escala, se suben
-- o bajan para que el lomo siga a la altura del jinete.
local function encajar(m, malla, datos, tamano, modelo)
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
    if #lomo == 0 and cabeza and cola then lomo = { cabeza, cola } end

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
    -- Sin huesos reconocibles, el lomo se estima con el tamano del modelo
    local caja = #lomo == 0 and intenta(function()
        local l = modelo:GetBounds()
        return { X = l.Origin.X, Y = l.Origin.Y, Z = l.Origin.Z + l.BoxExtent.Z * 0.3 }
    end)
    if caja and type(caja.Z) == "number" and suelo then
        log("Lomo estimado por el tamano del modelo")
    else
        caja = nil
    end
    local function medir_lomo(escala_actual)
        if #lomo > 0 then return media(m.malla, lomo) end
        return caja and { X = suelo.X, Y = suelo.Y, Z = suelo.Z + caja.Z * escala_actual } or nil
    end

    local altura = medir_lomo(1.0)
    if suelo and lomo_caballo and altura and altura.Z - suelo.Z > 5 and lomo_caballo.Z - suelo.Z > 5 then
        escala = (lomo_caballo.Z - suelo.Z) / (altura.Z - suelo.Z)
        if escala < 0.2 or escala > 9 then escala = tamano end
    else
        log("AVISO: no puedo comparar los cuerpos; uso el tamano del jinete")
    end
    escala = escala * (datos.escala or 1.0)
    m.actor:SetActorScale3D({ X = escala, Y = escala, Z = escala })
    m.recto = giro == 0

    altura = medir_lomo(escala)
    if suelo and lomo_caballo and altura then
        local destino = {
            X = suelo.X + lomo_caballo.X - altura.X,
            Y = suelo.Y + lomo_caballo.Y - altura.Y,
            Z = suelo.Z + (datos.subir or 0) * tamano + (datos.vuela and lomo_caballo.Z - altura.Z or 0),
        }
        if not intenta(function() m.actor:K2_SetActorLocation(destino, false, {}, true) return true end) then
            log("AVISO: no he podido centrar la montura")
        end
    end
    log(string.format("Encaje: escala=%.2f, giro=%.0f, lomo caballo=%.0f, lomo montura=%.0f", escala, giro,
        lomo_caballo and suelo and lomo_caballo.Z - suelo.Z or -1, altura and suelo and altura.Z - suelo.Z or -1))
end

-- Cambia los materiales del animal: los de ojos y luces por uno que brilla, y el resto
-- por el del cuerpo. Las copias se hacen despues, al tenir, asi que no afecta a otros.
local function vestir_animal(m, datos)
    if not datos.cuerpo then return end
    local cuerpo = cargar(datos.cuerpo)
    local brillo = datos.ojos and cargar(datos.ojos)
    if not cuerpo then log("AVISO: no encuentro " .. datos.cuerpo) return end
    local total = intenta(function() return m.malla:GetNumMaterials() end)
    if type(total) ~= "number" then return end
    local notas = {}
    for i = 0, math.min(total, 12) - 1 do
        local n = nombre(intenta(function() return m.malla:GetMaterial(i) end)) or "?"
        local luce = brillo and contiene(n, { "eye", "emit", "emis", "light", "glow", "lamp", "glass" })
        intenta(function() m.malla:SetMaterial(i, luce and brillo or cuerpo) end)
        table.insert(notas, n .. (luce and " -> brillo" or " -> cuerpo"))
    end
    log("Materiales: " .. table.concat(notas, ", "))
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
    if datos.mezcla then
        m.mezcla = cargar(datos.mezcla)
        if m.mezcla then m.puntos = puntos_mezcla(m.mezcla) end
    end

    local pos = vector(function() return malla:K2_GetComponentLocation() end)
    local r = malla:K2_GetComponentRotation()
    local actor = jinete.actor:GetWorld():SpawnActor(clase, pos, { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll })
    if not valido(actor) then log("AVISO: no he podido crear la montura") return nil end
    m.actor = actor

    local ok, fallo = pcall(function()
        m.malla = actor.SkeletalMeshComponent
        assert(valido(m.malla), "la montura no tiene cuerpo")
        m.malla:SetCollisionEnabled(0)
        if not intenta(function() m.malla:SetSkeletalMeshAsset(modelo) return true end) then
            m.malla:SetSkeletalMesh(modelo, true)
        end
        vestir_animal(m, datos)
        encajar(m, malla, datos, jinete.datos.tamano, modelo)
        if not empezar_mezcla(m) then
            m.puntos, m.animacion = nil, nil
            log("AVISO: no puedo usar la mezcla; uso animaciones sueltas")
            animar(m, "quieto", true)
        end
        -- 1 = conservar la posicion actual en el mundo
        actor:K2_AttachToComponent(malla, FName("None"), 1, 1, 1, false)
        assert(ocultar_caballo(malla), "no se ha podido ocultar el caballo")
        m.base = vector(function() return m.malla.RelativeLocation end)
    end)
    if not ok then
        log("ERROR: " .. tostring(fallo) .. "; se queda el caballo")
        intenta(function() actor:K2_DestroyActor() end)
        return nil
    end
    log(jinete.datos.nombre .. ": montura lista")
    return m
end

---------------------------------------------------------------------------
-- Movimiento
---------------------------------------------------------------------------
-- Ritmo de las patas: acompana a la velocidad sin acelerarse demasiado
local function ritmo(m, rapidez)
    local objetivo = 1.0
    if m.puntos and m.puntos.velocidad then
        objetivo = limita(rapidez / (m.puntos.velocidad * CARGA_MAXIMA), 1.0, 1.3)
    elseif rapidez > 30 then
        objetivo = rapidez < ANDAR and limita(rapidez / ANDAR, 0.7, 1.0)
            or mezcla(1.0, 1.25, limita((rapidez - ANDAR) / (CORRER - ANDAR), 0, 1))
    end
    if math.abs(objetivo - (m.ritmo or 0)) > 0.03 then
        intenta(function() m.malla:SetPlayRate(objetivo) end)
        m.ritmo = objetivo
    end
end

local function patas(m, rapidez)
    if m.puntos then
        local p = m.puntos
        if p.velocidad then
            mover_mezcla(m, p.quieto, p.correr, limita(rapidez / p.velocidad, 0, CARGA_MAXIMA))
        elseif rapidez < ANDAR then
            mover_mezcla(m, p.quieto, p.andar, rapidez / ANDAR)
        else
            mover_mezcla(m, p.andar, p.correr,
                limita((rapidez - ANDAR) / (CORRER - ANDAR), 0, 1) * CARGA_MAXIMA)
        end
    elseif rapidez < 40 then
        animar(m, "quieto", true)
    elseif rapidez < 1100 then
        animar(m, "andar", true)
    else
        animar(m, "correr", true)
    end
    ritmo(m, rapidez)
end

-- Cuando el jinete ataca parado, el animal se encabrita con el
local function gesto(jinete, m, ahora)
    if m.gesto_hasta then
        if ahora < m.gesto_hasta then return true end
        m.gesto_hasta, m.rapidez, m.ritmo = nil, 0, nil
        if m.puntos then empezar_mezcla(m) end
        return false
    end
    local n = nombre(intenta(function() return jinete.actor:GetCurrentMontage() end))
    local ataca = n ~= nil and contiene(n, { "attack" })
    local empieza = ataca and n ~= m.ultimo_ataque
    m.ultimo_ataque = ataca and n or nil
    if not empieza or m.rapidez > ANDAR or not m.animaciones.gesto then return false end

    local dura = intenta(function() return m.animaciones.gesto:GetPlayLength() end)
    if type(dura) ~= "number" or dura <= 0 or dura > 6 then dura = 1.5 end
    animar(m, "gesto", false)
    intenta(function() m.malla:SetPlayRate(1.0) end)
    m.gesto_hasta = ahora + dura
    return true
end

-- Peso del cuerpo: el lomo acompana al jinete, se inclina al girar y cabecea al arrancar
local function cuerpo(jinete, m, dt, aceleracion)
    if not m.base then return end
    local malla = jinete.actor.Mesh
    if not valido(malla) then return end
    local cadera = punto(malla, "DEF_Pelvis")
    local suelo = vector(function() return malla:K2_GetComponentLocation() end)
    local sube = 0
    if cadera and suelo then
        local altura = cadera.Z - suelo.Z
        m.altura_media = mezcla(m.altura_media or altura, altura, limita(dt * 1.5, 0, 1))
        local tope = 14 * jinete.datos.tamano
        sube = limita((altura - m.altura_media) * REBOTE, -tope * 0.4, tope)
    end

    local yaw = intenta(function() return jinete.actor:K2_GetActorRotation().Yaw end)
    local giro = 0
    if type(yaw) == "number" then
        if m.yaw then giro = ((yaw - m.yaw + 540) % 360 - 180) / dt end
        m.yaw = yaw
    end
    local f = limita(dt * 5, 0, 1)
    local rapido = limita(m.rapidez / 800, 0, 1)
    m.lado = mezcla(m.lado or 0, limita(giro * 0.05, -INCLINACION, INCLINACION) * rapido, f)
    m.morro = mezcla(m.morro or 0, limita(-aceleracion * 0.003, -CABECEO, CABECEO), f)

    m.sube = mezcla(m.sube or 0, sube, limita(dt * 14, 0, 1))
    -- La malla mira hacia su eje Y: inclinarse de lado es Pitch y cabecear es Roll
    local inclina = m.recto and { Pitch = m.lado, Yaw = 0.0, Roll = m.morro } or nil
    intenta(function()
        m.actor:K2_SetActorRelativeLocation({ X = m.base.X, Y = m.base.Y, Z = m.base.Z + m.sube / m.escala_padre },
            false, {}, true)
    end)
    if inclina then
        intenta(function() m.actor:K2_SetActorRelativeRotation(inclina, false, {}, true) end)
    end
end

local function nombre_mundo()
    local mundo = buscar_mundo()
    return valido(mundo) and intenta(function() return mundo:GetFullName() end) or nil
end

-- Un paso de movimiento. Devuelve false cuando la montura ya no existe.
local function avanzar(jinete, m)
    if jinete.montura ~= m or nombre_mundo() ~= m.mundo then return false end
    if not jinete.actor or not valido(jinete.actor) or not valido(m.actor) or not valido(m.malla) then return false end

    local ahora = os.clock()
    local dt = limita(ahora - (m.reloj or ahora - PASO_MS / 1000), 0.005, 0.2)
    m.reloj = ahora

    local v = vector(function() return jinete.actor:GetVelocity() end)
    local real = v and math.sqrt(v.X * v.X + v.Y * v.Y) or 0
    local antes = m.rapidez
    m.rapidez = mezcla(antes, real, 1 - math.exp(-dt * SUAVIDAD))
    m.maxima = math.max(m.maxima or 0, real)

    if not gesto(jinete, m, ahora) then patas(m, m.rapidez) end
    cuerpo(jinete, m, dt, (m.rapidez - antes) / dt)
    return true
end

-- Empieza a mover la montura. Se llama cuando jinete.montura ya esta puesta.
function montura.mover(jinete)
    local m = jinete.montura
    m.mundo, m.rapidez = nombre_mundo(), 0
    -- El desplazamiento es relativo a la malla del jinete, que puede estar escalada
    local malla = jinete.actor.Mesh
    local e = valido(malla) and vector(function() return malla:K2_GetComponentScale() end)
    m.escala_padre = e and e.Z > 0.01 and e.Z or 1.0

    local fallos, id = 0, nil
    local function paso()
        local ok, sigue = pcall(avanzar, jinete, m)
        if not ok then
            fallos = fallos + 1
            if fallos == 1 then log("ERROR al mover: " .. tostring(sigue)) end
        end
        if fallos > 5 or (ok and not sigue) then
            log(string.format("%s: fin del movimiento, velocidad maxima=%.0f", jinete.datos.nombre, m.maxima or 0))
            if id then CancelDelayedAction(id) end
            return true
        end
        return false
    end
    id = LoopInGameThreadWithDelay(PASO_MS, paso)
end

-- Si el juego esconde al jinete (por ejemplo, al teletransportarse), tambien al animal
function montura.actualizar(jinete)
    local m = jinete.montura
    if not m or not valido(m.actor) then return end
    local oculto = intenta(function() return jinete.actor.bHidden end) == true
    if oculto ~= (m.oculto or false) then
        intenta(function() m.actor:SetActorHiddenInGame(oculto) end)
        m.oculto = oculto
    end
end

return montura
