-- Aspecto de los jinetes: color del aura y del cuerpo, sombrero y efecto.
-- Usa solo piezas que ya vienen en el juego. Si algo falla, se anota en el log
-- y el combate sigue igual.

local cargar = require("cargar")
local montura = require("montura")

local aspecto = {}

aspecto.LUZ_VULNERABLE = { R = 1.0, G = 1.0, B = 1.0, A = 1.0 }

-- Pon false para desactivar una parte (por ejemplo, si el juego se cierra)
local TENIR = true
local SOMBREROS = true
local EFECTOS = true
local LUZ_SOMBREROS = true
local MONTURAS = true

-- Ancho del sombrero respecto a los hombros del jinete (1.0 = igual de ancho)
local ANCHO_SOMBRERO = 1.2

local PRE = "[CuatroJinetes] [aspecto] "
local anotado = {}              -- para no repetir los mismos datos en el log

-- Nombres habituales de parametros de color, por si el material no los declara
local CANDIDATOS = {
    "Color", "Colour", "Tint", "Main Color", "MainColor", "Base Color", "BaseColor",
    "Emissive", "EmissiveColor", "Emissive Color", "Emissive_Color", "Emit", "EmitColor", "Emit Color",
    "Glow", "GlowColor", "Glow Color", "Aura", "AuraColor", "Aura Color", "HaloColor", "Halo Color",
    "Fresnel", "FresnelColor", "Fresnel Color", "RimColor", "Rim Color", "GhostColor", "Ghost Color",
    "EyeColor", "Eye Color", "ColorA", "Color A", "Color_A", "ColorB", "Color B", "Color_B",
    "Color1", "Color2", "Color 1", "Color 2", "InnerColor", "OuterColor", "Particle Color",
}
local PALABRAS_BRILLO = { "emis", "emit", "glow", "aura", "halo", "fresnel", "rim", "ghost", "eye" }

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local function log(texto) print(PRE .. texto .. "\n") end

local function log_una_vez(clave, texto)
    if anotado[clave] then return end
    anotado[clave] = true
    log(texto)
end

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
    if not valido(objeto) then return "?" end
    return intenta(function() return objeto:GetFName():ToString() end) or "?"
end

local function clase_de(objeto)
    if not valido(objeto) then return "?" end
    return nombre(intenta(function() return objeto:GetClass() end))
end

local function contiene(texto, palabras)
    texto = texto:lower()
    for _, palabra in ipairs(palabras) do
        if texto:find(palabra, 1, true) then return true end
    end
    return false
end

-- Recorre un TArray o una tabla de objetos
local function lista(coleccion)
    local salida = {}
    if type(coleccion) == "table" then
        for _, e in pairs(coleccion) do table.insert(salida, e) end
    elseif coleccion ~= nil then
        local total = intenta(function() return #coleccion end) or 0
        for i = 1, total do
            local e = intenta(function() return coleccion[i] end)
            if e ~= nil then table.insert(salida, e) end
        end
    end
    for i, e in ipairs(salida) do
        if not valido(e) then
            local dentro = intenta(function() return e:get() end)
            if dentro ~= nil then salida[i] = dentro end
        end
    end
    return salida
end

-- Carga el primero que exista de una lista de paquetes (o de uno solo)
local function carga(paquetes)
    if type(paquetes) == "string" then paquetes = { paquetes } end
    for _, paquete in ipairs(paquetes) do
        local objeto = cargar(paquete)
        if objeto then return objeto end
        log("AVISO: no encuentro " .. paquete)
    end
    return nil
end

---------------------------------------------------------------------------
-- Color
---------------------------------------------------------------------------
local function a_tabla(color)
    if color == nil then return nil end
    local c = intenta(function() return { R = color.R, G = color.G, B = color.B, A = color.A } end)
    if c and type(c.R) == "number" and type(c.G) == "number" and type(c.B) == "number" then return c end
    return nil
end

local function texto_color(c)
    return string.format("(%.2f, %.2f, %.2f)", c.R, c.G, c.B)
end

-- El turquesa original: verde o azul claramente por encima del rojo
local function es_turquesa(c)
    local maximo = math.max(c.G, c.B)
    return maximo > 0.02 and c.R < maximo * 0.6
end

-- Colores declarados por el material y por sus padres
local function colores_declarados(material)
    local encontrados, orden = {}, {}
    local actual = material
    for _ = 1, 8 do
        if not valido(actual) then break end
        local valores = intenta(function() return actual.VectorParameterValues end)
        local total = valores and intenta(function() return #valores end) or 0
        for i = 1, total do
            local n = intenta(function() return valores[i].ParameterInfo.Name:ToString() end)
            local c = a_tabla(intenta(function() return valores[i].ParameterValue end))
            if n and c and not encontrados[n] then
                encontrados[n] = c
                table.insert(orden, n)
            end
        end
        local hijo = actual
        actual = intenta(function() return hijo.Parent end)
    end
    return encontrados, orden
end

local function pinta(tinte, color)
    local nuevo = {
        R = color.R * tinte.fuerza, G = color.G * tinte.fuerza, B = color.B * tinte.fuerza, A = tinte.alfa,
    }
    return intenta(function()
        tinte.material:SetVectorParameterValue(FName(tinte.parametro), nuevo)
        return true
    end) == true
end

-- Prepara una copia propia del material para no cambiar a los demas enemigos
local function copia_material(pieza, indice, material)
    if clase_de(material) == "MaterialInstanceDynamic" then return material end
    local copia = intenta(function()
        return pieza:CreateDynamicMaterialInstance(indice, material, FName("None"))
    end)
    if not valido(copia) then return nil end

    local puesto = intenta(function() return pieza:GetMaterial(indice) end)
    if not valido(puesto) or nombre(puesto) ~= nombre(copia) then
        -- Los "billboard" guardan el material en una lista propia
        intenta(function() pieza.Elements[indice + 1].Material = copia end)
        intenta(function() pieza:SetVisibility(false, false) end)
        intenta(function() pieza:SetVisibility(true, false) end)
        puesto = intenta(function() return pieza:GetMaterial(indice) end)
        if not valido(puesto) or nombre(puesto) ~= nombre(copia) then
            log_una_vez("nopuesto" .. nombre(pieza), "AVISO: " .. nombre(pieza) .. " no acepta el material nuevo")
            return nil
        end
    end
    return copia
end

-- Tine una pieza. Devuelve cuantos colores ha cambiado.
local function tenir_pieza(jinete, pieza, color)
    local cambiados = 0
    local total = intenta(function() return pieza:GetNumMaterials() end)
    if type(total) ~= "number" or total < 1 then total = 1 end

    for indice = 0, math.min(total, 8) - 1 do
        local material = intenta(function() return pieza:GetMaterial(indice) end)
        if valido(material) then
            local etiqueta = nombre(pieza) .. "[" .. indice .. "] " .. nombre(material)
            local declarados, orden = colores_declarados(material)
            local copia = copia_material(pieza, indice, material)

            if copia then
                for _, n in ipairs(CANDIDATOS) do
                    if not declarados[n] then
                        local c = a_tabla(intenta(function() return copia:K2_GetVectorParameterValue(FName(n)) end))
                        if c and (c.R + c.G + c.B) > 0.001 then
                            declarados[n] = c
                            table.insert(orden, n)
                        end
                    end
                end
            end

            local resumen = {}
            for _, n in ipairs(orden) do
                local c = declarados[n]
                local cambia = copia ~= nil and (es_turquesa(c)
                    or (contiene(n, PALABRAS_BRILLO) and math.max(c.R, c.G, c.B) > 0.02))
                table.insert(resumen, n .. "=" .. texto_color(c) .. (cambia and "*" or ""))
                if cambia then
                    local tinte = {
                        material = copia, parametro = n,
                        fuerza = math.max(c.R, c.G, c.B) * (jinete.datos.brillo or 1.0), alfa = c.A or 1.0,
                    }
                    if pinta(tinte, color) then
                        table.insert(jinete.tintes, tinte)
                        cambiados = cambiados + 1
                    end
                end
            end
            log_una_vez("mat" .. nombre(pieza) .. indice,
                etiqueta .. " (" .. clase_de(material) .. "): "
                .. (#resumen > 0 and table.concat(resumen, ", ") or "sin colores conocidos"))
        end
    end
    return cambiados
end

-- Agranda el halo que rodea al jinete
local function agrandar_aura(pieza, factor)
    local hecho = intenta(function()
        local e = pieza.Elements[1]
        local x, y = e.BaseSizeX, e.BaseSizeY
        if type(x) ~= "number" or type(y) ~= "number" or x <= 0 then return nil end
        e.BaseSizeX, e.BaseSizeY = x * factor, y * factor
        -- El juego solo relee el tamano al volver a mostrar la pieza
        pieza:SetVisibility(false, false)
        pieza:SetVisibility(true, false)
        return string.format("%.2f -> %.2f", x, pieza.Elements[1].BaseSizeX)
    end)
    log("Tamano del aura: " .. (hecho or "no lo puedo cambiar"))
end

local function piezas(actor)
    local salida = {}
    local clase = StaticFindObject("/Script/Engine.ActorComponent")
    if valido(clase) then
        salida = lista(intenta(function() return actor:K2_GetComponentsByClass(clase) end))
    end
    if #salida == 0 then
        for _, n in ipairs({ "Mesh", "MaterialBillboard" }) do
            local pieza = intenta(function() return actor[n] end)
            if valido(pieza) then table.insert(salida, pieza) end
        end
    end
    return salida
end

local function tenir(jinete, color)
    for _, pieza in ipairs(piezas(jinete.actor)) do
        if valido(pieza) then
            local clase = clase_de(pieza)
            log_una_vez("pieza" .. nombre(pieza), "Pieza: " .. nombre(pieza) .. " : " .. clase)
            if clase:find("Billboard", 1, true) then
                if tenir_pieza(jinete, pieza, color) == 0 then
                    -- Mejor sin aura que con el aura del color equivocado
                    intenta(function() pieza:SetVisibility(false, false) end)
                    log_una_vez("oculta" .. nombre(pieza), "No puedo tenir " .. nombre(pieza) .. "; la oculto")
                elseif jinete.datos.aura then
                    agrandar_aura(pieza, jinete.datos.aura)
                end
            elseif clase:find("MeshComponent", 1, true) then
                tenir_pieza(jinete, pieza, color)
            elseif clase:find("Niagara", 1, true) then
                for _, n in ipairs({ "Color", "User.Color" }) do
                    intenta(function() pieza:SetVariableLinearColor(FName(n), color) end)
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Sombrero
---------------------------------------------------------------------------
-- El caballo tambien tiene cabeza: la del jinete es la que esta mas alta
local function hueso_cabeza(malla)
    local total = intenta(function() return malla:GetNumBones() end) or 0
    local todos, mejor, mejor_pos = {}, nil, nil
    for i = 0, total - 1 do
        local hueso = intenta(function() return malla:GetBoneName(i) end)
        local texto = hueso and intenta(function() return hueso:ToString() end)
        if texto then
            table.insert(todos, texto)
            if contiene(texto, { "head", "skull" }) then
                local pos = intenta(function() return malla:GetSocketLocation(hueso) end)
                local z = pos and intenta(function() return pos.Z end)
                if type(z) == "number" and (not mejor or z > mejor_pos.Z) then
                    mejor, mejor_pos = texto, { X = pos.X, Y = pos.Y, Z = z }
                end
            end
        end
    end
    log_una_vez("huesos", "Huesos (" .. #todos .. "): " .. table.concat(todos, ", "))
    return mejor, mejor_pos
end

local function posicion(malla, hueso)
    local p = intenta(function() return malla:GetSocketLocation(FName(hueso)) end)
    local t = p and intenta(function() return { X = p.X, Y = p.Y, Z = p.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

-- Distancia entre los hombros: sirve de regla para cualquier tamano de jinete
local function ancho_hombros(malla, tamano)
    local a, b = posicion(malla, "DEF_Arm_L"), posicion(malla, "DEF_Arm_R")
    if a and b then
        local d = math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2)
        if d > 5 and d < 1000 then return d end
    end
    log_una_vez("hombros", "AVISO: no puedo medir los hombros; uso un ancho aproximado")
    return 45 * tamano
end

local function medidas(modelo)
    local m = intenta(function()
        local l = modelo:GetBounds()
        return { x = l.BoxExtent.X, y = l.BoxExtent.Y, z = l.BoxExtent.Z,
                 cx = l.Origin.X, cy = l.Origin.Y, cz = l.Origin.Z }
    end)
    if m and type(m.x) == "number" and type(m.y) == "number" and type(m.z) == "number"
        and type(m.cz) == "number" and math.max(m.x, m.y) > 0.1 then
        return m
    end
    return nil
end

local function sujetar(objeto, malla, hueso)
    -- 1 = conservar la posicion actual en el mundo
    objeto:K2_AttachToComponent(malla, FName(hueso), 1, 1, 1, false)
end

-- Luz enganchada a una malla. fuerza multiplica la de la luz original del jinete.
local function poner_lampara(jinete, malla, hueso, centro, radio, fuerza, color)
    local clase = StaticFindObject("/Script/Engine.PointLight")
    if not valido(clase) then return false end
    local lampara = jinete.actor:GetWorld():SpawnActor(clase, centro, { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 })
    if not valido(lampara) then return false end
    table.insert(jinete.extras, lampara)

    local luz = lampara.PointLightComponent
    if not valido(luz) then return false end
    luz:SetMobility(2)
    luz:SetCastShadows(false)
    luz:SetAttenuationRadius(radio)
    local luz_jinete = intenta(function() return jinete.actor.PointLight end)
    local original = valido(luz_jinete) and intenta(function() return luz_jinete.Intensity end)
    if type(original) == "number" and original > 0 then
        intenta(function() luz.IntensityUnits = luz_jinete.IntensityUnits end)
        luz:SetIntensity(original * fuerza)
    end
    luz:SetLightColor(color, true)
    sujetar(lampara, malla, hueso)
    return true
end

-- Luz pequena para que el sombrero se distinga de noche: mitad blanca, mitad de su color
local function poner_luz_sombrero(jinete, malla, hueso, centro, ancho)
    local c = jinete.datos.luz
    poner_lampara(jinete, malla, hueso, centro, ancho * 2.5, 1.0,
        { R = 0.5 + c.R / 2, G = 0.5 + c.G / 2, B = 0.5 + c.B / 2, A = 1.0 })
end

-- Una luz a cada lado de la montura, para que su cuerpo brille del color del jinete
local function iluminar_montura(jinete, fuerza)
    local cuerpo = jinete.montura.malla
    local pos = intenta(function() return cuerpo:K2_GetComponentLocation() end)
    local yaw = intenta(function() return jinete.actor:K2_GetActorRotation().Yaw end)
    if not pos or type(yaw) ~= "number" then return end
    local t, lado = jinete.datos.tamano, math.rad(yaw + 90)
    local puestas = 0
    for _, signo in ipairs({ -1, 1 }) do
        local centro = {
            X = pos.X + math.cos(lado) * 120 * t * signo,
            Y = pos.Y + math.sin(lado) * 120 * t * signo,
            Z = pos.Z + 130 * t,
        }
        if poner_lampara(jinete, cuerpo, "None", centro, 380 * t, fuerza, jinete.datos.luz) then
            puestas = puestas + 1
        end
    end
    log(jinete.datos.nombre .. ": " .. puestas .. " luces en la montura")
end

local function poner_sombrero(jinete, datos)
    local malla = intenta(function() return jinete.actor.Mesh end)
    if not valido(malla) then log("AVISO: no encuentro el cuerpo del jinete") return end

    local hueso, cabeza = hueso_cabeza(malla)
    if not hueso then
        log_una_vez("sincabeza", "AVISO: no encuentro el hueso de la cabeza; sin sombreros")
        return
    end
    local modelo = carga(datos.modelo)
    local clase = StaticFindObject("/Script/Engine.StaticMeshActor")
    if not modelo or not valido(clase) then return end

    local hombros = ancho_hombros(malla, jinete.datos.tamano)
    local ancho = hombros * ANCHO_SOMBRERO * (datos.escala or 1.0)
    local m = medidas(modelo)
    local escala, base = jinete.datos.tamano * 1.8, 0
    if m then
        escala = ancho / (2 * math.max(m.x, m.y))
        base = (m.cz - m.z) * escala        -- parte de abajo del sombrero
    end
    -- El borde inferior queda a media altura del craneo
    local z = cabeza.Z + hombros * (datos.subir or 0.4) - base

    local yaw = jinete.actor:K2_GetActorRotation().Yaw + (datos.giro or 0)
    local sombrero = jinete.actor:GetWorld():SpawnActor(clase,
        { X = cabeza.X, Y = cabeza.Y, Z = z }, { Pitch = 0.0, Yaw = yaw, Roll = 0.0 })
    if not valido(sombrero) then log("AVISO: no he podido crear el sombrero") return end

    table.insert(jinete.extras, sombrero)
    local parte = sombrero.StaticMeshComponent
    if not valido(parte) then log("AVISO: el sombrero no tiene cuerpo") return end
    parte:SetMobility(2)                -- movil: si no, no puede seguir a la cabeza
    parte:SetCollisionEnabled(0)        -- que no pare las balas
    parte:SetStaticMesh(modelo)
    sombrero:SetActorScale3D({ X = escala, Y = escala, Z = escala })
    sujetar(sombrero, malla, hueso)
    log(string.format("%s: sombrero %s, hombros=%.0f, medidas=%s, escala=%.2f", jinete.datos.nombre,
        nombre(modelo), hombros, m and string.format("%.0fx%.0fx%.0f", 2 * m.x, 2 * m.y, 2 * m.z) or "?", escala))

    if LUZ_SOMBREROS then
        poner_luz_sombrero(jinete, malla, hueso,
            { X = cabeza.X, Y = cabeza.Y, Z = cabeza.Z + hombros * 1.6 }, ancho)
    end
end

---------------------------------------------------------------------------
-- Efecto de particulas
---------------------------------------------------------------------------
local function poner_efecto(jinete, paquete)
    -- Con montura nueva, el efecto va en ella: el caballo original esta oculto
    local malla = jinete.montura and jinete.montura.malla
        or intenta(function() return jinete.actor.Mesh end)
    local sistema = carga(paquete)
    local biblioteca = StaticFindObject("/Script/Niagara.Default__NiagaraFunctionLibrary")
    if not valido(malla) or not sistema or not valido(biblioteca) then return end

    local cero = { X = 0.0, Y = 0.0, Z = 0.0 }
    -- 0 = posicion relativa; se destruye con el jinete
    local efecto = biblioteca:SpawnSystemAttached(sistema, malla, FName("None"), cero,
        { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 }, 0, true, true, 0, true)
    if valido(efecto) then
        jinete.efecto = efecto
        log(jinete.datos.nombre .. ": efecto " .. nombre(sistema))
    else
        log("AVISO: no he podido crear el efecto " .. nombre(sistema))
    end
end

---------------------------------------------------------------------------
-- Funciones que usa main.lua
---------------------------------------------------------------------------
local function paso(jinete, que, fn)
    local ok, fallo = pcall(fn)
    if not ok then log("ERROR en " .. que .. " de " .. jinete.datos.nombre .. ": " .. tostring(fallo)) end
end

function aspecto.luz(jinete, color)
    local luz = intenta(function() return jinete.actor.PointLight end)
    local hecho = valido(luz) and intenta(function() luz:SetLightColor(color, true) return true end)
    if not hecho then log("AVISO: no puedo cambiar la luz de " .. jinete.datos.nombre) end
end

function aspecto.vestir(jinete)
    local d = jinete.datos
    jinete.tintes, jinete.extras = {}, {}
    if TENIR then
        paso(jinete, "el color", function() tenir(jinete, d.luz) end)
        log(d.nombre .. ": " .. #jinete.tintes .. " colores cambiados")
    end
    if SOMBREROS and d.sombrero then
        paso(jinete, "el sombrero", function() poner_sombrero(jinete, d.sombrero) end)
    end
    if MONTURAS and d.montura then
        paso(jinete, "la montura", function()
            jinete.montura = montura.poner(jinete, d.montura)
            if jinete.montura then
                table.insert(jinete.extras, jinete.montura.actor)
                tenir_pieza(jinete, jinete.montura.malla, d.luz)
                if d.montura.luz then iluminar_montura(jinete, d.montura.luz) end
                montura.mover(jinete)
            end
        end)
    end
    if EFECTOS and d.efecto then
        paso(jinete, "el efecto", function() poner_efecto(jinete, d.efecto) end)
    end
end

-- Se llama en cada comprobacion del combate
function aspecto.actualizar(jinete)
    if jinete.montura then
        intenta(function() montura.actualizar(jinete) end)
    end
end

local function repintar(jinete)
    local c, k = jinete.color or jinete.datos.luz, (jinete.avivado or 1) * (jinete.avisando and 3 or 1)
    local fuerte = { R = c.R * k, G = c.G * k, B = c.B * k, A = c.A }
    for _, tinte in ipairs(jinete.tintes or {}) do
        if valido(tinte.material) then pinta(tinte, fuerte) end
    end
end

function aspecto.cambiar_color(jinete, color)
    jinete.color = color
    repintar(jinete)
end

-- Brilla mas mientras prepara un poder
function aspecto.avisar(jinete, si)
    if (jinete.avisando or false) == si then return end
    jinete.avisando = si
    repintar(jinete)
end

-- Brilla mas para siempre (la furia de Guerra)
function aspecto.avivar(jinete, fuerza)
    jinete.avivado = fuerza
    repintar(jinete)
end

-- Su luz inunda el suelo hasta ese radio; nil la deja como estaba
function aspecto.resplandor(jinete, radio)
    local luz = intenta(function() return jinete.actor.PointLight end)
    if not valido(luz) then return end
    if radio and not jinete.luz_original then
        local r, i = intenta(function() return luz.AttenuationRadius end), intenta(function() return luz.Intensity end)
        if type(r) ~= "number" or type(i) ~= "number" then return end
        jinete.luz_original = { radio = r, intensidad = i }
        intenta(function() luz:SetAttenuationRadius(radio + 0.0) end)
        intenta(function() luz:SetIntensity(i * 4) end)
    elseif not radio and jinete.luz_original then
        local o = jinete.luz_original
        jinete.luz_original = nil
        intenta(function() luz:SetAttenuationRadius(o.radio) end)
        intenta(function() luz:SetIntensity(o.intensidad) end)
    end
end

-- El sombrero y su luz son objetos aparte: hay que retirarlos cuando cae su jinete
function aspecto.desvestir(jinete)
    for _, objeto in ipairs(jinete.extras or {}) do
        if valido(objeto) then intenta(function() objeto:K2_DestroyActor() end) end
    end
    jinete.extras, jinete.montura, jinete.efecto, jinete.tintes = {}, nil, nil, {}
end

return aspecto
