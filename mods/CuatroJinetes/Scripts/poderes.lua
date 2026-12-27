-- Poderes de los jinetes.
--
--   Peste   charcos de acido que te persiguen, y cuervos
--   Guerra  embestida que deja fuego; con poca vida se enfurece
--   Hambre  hambruna: cerca de el vas lento y te roba vida
--   Muerte  espectros; cuando se queda sola, la Siega (meteoritos y una onda que hay que saltar)
--
-- Solo uno usa su poder a la vez, y antes avisa: brilla mas durante un segundo.
-- Cuando cae un jinete, Muerte hereda una version debil de su poder.
-- Ademas, cada uno repite mas su ataque favorito de los que ya trae el Horseman.

local UEHelpers = require("UEHelpers")
local cargar = require("cargar")
local aspecto = require("aspecto")

local poderes = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
-- Pon false para desactivar una parte
local PODERES = true
local FAVORITOS = true
local HERENCIA = true

local DANO = 1.0                -- multiplica el dano de los poderes
local AVISO = 1.2               -- segundos de aviso antes de cada poder
local PAUSA = 5.0               -- segundos entre un poder y el siguiente
local PRIMERO = 6.0             -- segundos hasta el primer poder
local ALCANCE = 5000            -- 100 = 1 metro

-- De referencia: un meteorito del juego quita 7 y su explosion mas grande, 30
local ACIDO = { charcos = 4, debil = 2, cada = 0.75, radio = 230, dura = 8, dano = 2 }
local FUEGO = { radio = 180, dura = 5, dano = 2 }
local EMBESTIDA = { velocidad = 2600, dura = 1.0, choque = 230, dano = 12, debil = 6 }
local FURIA = { vida = 0.4, velocidad = 1.25, dano = 1.25 }
local HAMBRUNA = { radio = 900, dura = 8, debil = 4, lento = -180, dano = 2, cura = 0.02 }
local CRIAS = { cuervos = 2, espectros = 3, maximo = 4 }
local SIEGA = { meteoritos = 5, cada = 0.5, onda = 12 }

-- Ataques que ya trae el Horseman
local FAVORITO = { Peste = "F_Attack_Missiles", Guerra = "F_Attack_Strikes",
                   Hambre = "F_Attack_Teleport", Muerte = "F_Attack_Summon" }
local FAVORITO_CADA = { 9, 13 } -- segundos

local CLASES = {
    acido = "/Game/Spells/Puddles/BP_DamageArea_Acid",
    fuego = "/Game/Spells/Puddles/BP_DamageArea_Fire",
    meteorito = "/Game/Spells/Assets/Curse/BP_CurseMeteor",
    onda = "/Game/Spells/Assets/Shared/BP_Shockwave_Curse",
    cuervo = "/Game/Enemies/BP_Enemy_Cryptic_S_Raven",
    espectro = "/Game/Enemies/BP_Enemy_Cryptic_Ghost",
    dano = "/Game/Gamework/DamageTypes/BP_DamageType_Enemy",
}
local ELEMENTO = { normal = 0, acido = 7, fuego = 8 }

local CONSEJOS = {
    charcos = "Peste te persigue con acido: no te pares",
    cuervos = "Peste llama a sus cuervos",
    embestida = "Guerra va a embestir: apartate a un lado",
    hambruna = "Hambre te roba la vida: alejate de el",
    espectros = "Muerte levanta a sus espectros",
    siega = "La Siega: esquiva los circulos y salta la onda",
}

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local p = nil                   -- estado del combate en curso
local clases = {}               -- clases ya cargadas
local sin_favorito = {}         -- ataques que este juego no deja usar
local contado = {}              -- consejos que ya se han dado

local function log(texto) print("[CuatroJinetes] [poderes] " .. texto .. "\n") end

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
    if not valido(actor) then return nil end
    local l = intenta(function() return actor:K2_GetActorLocation() end)
    local t = l and intenta(function() return { X = l.X, Y = l.Y, Z = l.Z } end)
    if t and type(t.X) == "number" and type(t.Y) == "number" and type(t.Z) == "number" then return t end
    return nil
end

local function numero(objeto, dato)
    local v = intenta(function() return objeto[dato] end)
    return type(v) == "number" and v or nil
end

local function plano(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2) end

-- Distancia en el suelo del punto q al tramo a-b
local function a_tramo(q, a, b)
    local dx, dy = b.X - a.X, b.Y - a.Y
    local largo = dx * dx + dy * dy
    local t = largo > 0 and ((q.X - a.X) * dx + (q.Y - a.Y) * dy) / largo or 0
    t = math.max(0, math.min(1, t))
    return plano(q, { X = a.X + dx * t, Y = a.Y + dy * t })
end

local function clase(cual)
    if clases[cual] and valido(clases[cual]) then return clases[cual] end
    local paquete = CLASES[cual]
    clases[cual] = cargar(paquete, paquete:match("([^/]+)$") .. "_C")
    return clases[cual]
end

-- El jugador, solo si es un personaje vivo (al caer pasa a ser otra cosa)
local function jugador()
    local j = intenta(UEHelpers.GetPlayer)
    if not valido(j) then return nil end
    if nombre(intenta(function() return j:GetClass() end)) ~= "BP_Player_C" then return nil end
    return j
end

local function pies(actor)
    local l = lugar(actor)
    if not l then return nil end
    local capsula = intenta(function() return actor.CapsuleComponent end)
    local media = valido(capsula) and intenta(function() return capsula:GetScaledCapsuleHalfHeight() end)
    l.Z = l.Z - (type(media) == "number" and media or 90)
    return l
end

local function en_suelo(actor)
    local m = intenta(function() return actor.CharacterMovement end)
    return valido(m) and intenta(function() return m:IsMovingOnGround() end) == true
end

-- Crea un objeto del juego. Con dueno, su dano cuenta como suyo; sin dueno, no hace dano.
local function crear(cual, sitio, dueno, escala)
    local c = clase(cual)
    local m = intenta(UEHelpers.GetWorld)
    if not c or not valido(m) then return nil end
    local o = intenta(function() return m:SpawnActor(c, sitio, { Pitch = 0.0, Yaw = 0.0, Roll = 0.0 }) end)
    if not valido(o) then
        log("AVISO: no he podido crear " .. cual)
        return nil
    end
    if dueno and valido(dueno) then intenta(function() o:SetOwner(dueno) end) end
    if escala then intenta(function() o:SetActorScale3D({ X = escala, Y = escala, Z = escala }) end) end
    return o
end

local function quitar(objeto)
    if valido(objeto) then intenta(function() objeto:K2_DestroyActor() end) end
end

local function herir(causante, cantidad, elemento)
    local j, tipo = jugador(), clase("dano")
    local l = j and lugar(j)
    if not l or not tipo or not valido(causante) then return false end
    local ok, fallo = pcall(function()
        j:F_ServerDamages(cantidad * DANO, tipo, causante, elemento, FName("None"), l)
    end)
    if not ok and not contado.herir then
        contado.herir = true
        log("ERROR: no puedo hacer dano: " .. tostring(fallo))
    end
    return ok
end

local function consejo(cual)
    if contado[cual] then return end
    contado[cual] = true
    local j = jugador()
    local estado = j and intenta(function() return j.PlayerState end)
    if valido(estado) then intenta(function() estado:F_ShortMessage_Server(FText(CONSEJOS[cual])) end) end
end

local function vivo(jinete)
    return jinete ~= nil and not jinete.caido and jinete.listo and valido(jinete.actor)
end

---------------------------------------------------------------------------
-- Charcos y fuego del suelo
---------------------------------------------------------------------------
-- Los charcos del juego no danan al jugador: se usan como dibujo y el dano se hace aqui
local function poner_zona(cual, sitio, jinete, datos, espera)
    local o = crear(cual, sitio, nil, datos.radio / 128)
    if not o then return end
    table.insert(p.zonas, { objeto = o, sitio = sitio, radio = datos.radio, dano = datos.dano,
        elemento = ELEMENTO[cual], jinete = jinete, desde = p.ahora + espera, hasta = p.ahora + datos.dura })
end

local function revisar_zonas()
    for i = #p.zonas, 1, -1 do
        if p.ahora >= p.zonas[i].hasta then
            quitar(p.zonas[i].objeto)
            table.remove(p.zonas, i)
        end
    end
    if p.ahora < (p.proximo_dano or 0) then return end
    p.proximo_dano = p.ahora + 0.5
    local l = p.jugador and pies(p.jugador)
    if not l then return end
    for _, z in ipairs(p.zonas) do
        if p.ahora >= z.desde and plano(l, z.sitio) < z.radio and math.abs(l.Z - z.sitio.Z) < 120 then
            -- El dueno puede haber caido: vale cualquier jinete en pie
            local causante = vivo(z.jinete) and z.jinete.actor
            for _, otro in ipairs(p.jinetes) do
                if not causante and vivo(otro) then causante = otro.actor end
            end
            if causante then herir(causante, z.dano, z.elemento) end
            return              -- varios charcos juntos no suman
        end
    end
end

---------------------------------------------------------------------------
-- Cuervos y espectros
---------------------------------------------------------------------------
local function contar_crias()
    for i = #p.crias, 1, -1 do
        local c = p.crias[i]
        local vida = valido(c) and numero(c, "health")
        if not vida or vida <= 0 then table.remove(p.crias, i) end
    end
    return #p.crias
end

local function llamar(cual, cuantos, jinete, altura)
    local l = lugar(jinete.actor)
    if not l then return end
    cuantos = math.min(cuantos, CRIAS.maximo - contar_crias())
    for i = 1, cuantos do
        local a = 2 * math.pi * i / cuantos
        local o = crear(cual, { X = l.X + math.cos(a) * 450, Y = l.Y + math.sin(a) * 450, Z = l.Z + altura })
        if o then table.insert(p.crias, o) end
    end
end

---------------------------------------------------------------------------
-- Poderes: cada uno recibe el jinete y si es la version debil.
-- Devuelve una funcion que se repite hasta que da true, o nada si ya ha terminado.
---------------------------------------------------------------------------
local PODER = {}

function PODER.charcos(jinete, debil)
    local quedan, siguiente = debil and ACIDO.debil or ACIDO.charcos, p.ahora
    return function()
        if p.ahora >= siguiente and p.jugador and p.suelo then
            siguiente = p.ahora + ACIDO.cada
            quedan = quedan - 1
            poner_zona("acido", p.suelo, jinete, ACIDO, 1.0)
        end
        return quedan <= 0 or p.ahora > siguiente + 3
    end
end

function PODER.cuervos(jinete)
    llamar("cuervo", CRIAS.cuervos, jinete, 400)
end

function PODER.embestida(jinete, debil)
    local actor = jinete.actor
    local desde, hacia = lugar(actor), p.jugador and lugar(p.jugador)
    if not desde or not hacia then return end
    local d = plano(desde, hacia)
    if d < 1 then return end
    local dir = { X = (hacia.X - desde.X) / d, Y = (hacia.Y - desde.Y) / d }
    -- Se pasa un poco de largo, nunca mas
    local hasta = p.ahora + math.min(EMBESTIDA.dura, (d + 500) / EMBESTIDA.velocidad)
    local anterior, golpeado, sube = desde, false, 150.0
    local function empuja()
        intenta(function()
            actor:LaunchCharacter({ X = dir.X * EMBESTIDA.velocidad, Y = dir.Y * EMBESTIDA.velocidad, Z = sube }, true, true)
        end)
        sube = 40.0
    end
    empuja()
    return function()
        local aqui = lugar(actor)
        if not aqui then return true end
        local j = p.jugador and lugar(p.jugador)
        if j and not golpeado and math.abs(j.Z - aqui.Z) < 300
            and a_tramo(j, anterior, aqui) < EMBESTIDA.choque then
            golpeado = true
            herir(actor, debil and EMBESTIDA.debil or EMBESTIDA.dano, ELEMENTO.normal)
            intenta(function() p.jugador:LaunchCharacter({ X = dir.X * 700, Y = dir.Y * 700, Z = 350.0 }, true, true) end)
        end
        if not debil and plano(anterior, aqui) > 100 then
            poner_zona("fuego", pies(actor) or aqui, jinete, FUEGO, 0.5)
        end
        anterior = aqui
        if p.ahora >= hasta then
            log(string.format("Embestida: %.0f metros%s", plano(desde, aqui) / 100, golpeado and ", te ha dado" or ""))
            return true
        end
        empuja()
        return false
    end
end

-- La lentitud se suma al empezar y se resta al acabar, como hacen los efectos del juego
local function lentitud(poner)
    if poner and not p.lento and p.jugador then
        local j = p.jugador
        local ok, fallo = pcall(function() j:F_UpdateSpeed(HAMBRUNA.lento + 0.0) end)
        if ok then p.lento = j else log("ERROR: no puedo ralentizar: " .. tostring(fallo)) end
        log("Lentitud puesta: buffMoveSpeed=" .. tostring(numero(j, "buffMoveSpeed")))
    elseif not poner and p.lento then
        local j = p.lento
        p.lento = nil
        if valido(j) then
            intenta(function() j:F_UpdateSpeed(-HAMBRUNA.lento + 0.0) end)
            log("Lentitud quitada: buffMoveSpeed=" .. tostring(numero(j, "buffMoveSpeed")))
        end
    end
end

function PODER.hambruna(jinete, debil)
    local hasta = p.ahora + (debil and HAMBRUNA.debil or HAMBRUNA.dura)
    local muerde = p.ahora + 1
    aspecto.resplandor(jinete, HAMBRUNA.radio)
    return function()
        local a, b = lugar(jinete.actor), p.jugador and lugar(p.jugador)
        local cerca = a and b and plano(a, b) < HAMBRUNA.radio and math.abs(a.Z - b.Z) < 600
        if p.ahora >= hasta then return true end      -- parar_activo lo deja todo como estaba
        lentitud(cerca == true)
        if cerca and p.ahora >= muerde then
            muerde = p.ahora + 1
            if herir(jinete.actor, HAMBRUNA.dano, ELEMENTO.normal) and not debil then
                local vida, tope = numero(jinete.actor, "health"), jinete.vida_maxima
                if vida and tope and vida > 0 and vida < tope then
                    intenta(function() jinete.actor.health = math.min(tope, vida + tope * HAMBRUNA.cura) end)
                end
            end
        end
        return false
    end
end

function PODER.espectros(jinete)
    llamar("espectro", CRIAS.espectros, jinete, 60)
end

function PODER.siega(jinete)
    local quedan, siguiente, onda = SIEGA.meteoritos, p.ahora, p.ahora + 1.0
    return function()
        if quedan > 0 and p.ahora >= siguiente then
            siguiente = p.ahora + SIEGA.cada
            quedan = quedan - 1
            local s = p.jugador and p.suelo
            if s then
                -- Uno de cada dos va a por ti; los demas te cierran el paso
                local a, d = math.random() * 2 * math.pi, quedan % 2 == 0 and 0 or 550
                crear("meteorito", { X = s.X + math.cos(a) * d, Y = s.Y + math.sin(a) * d, Z = s.Z }, jinete.actor)
            end
        end
        if onda and p.ahora >= onda then
            onda = nil
            local s = pies(jinete.actor)
            local o = s and crear("onda", s, jinete.actor)
            if o and numero(o, "damages") then intenta(function() o.damages = SIEGA.onda * DANO end) end
        end
        return quedan <= 0 and not onda
    end
end

local PROPIOS = { Peste = { "charcos", "cuervos" }, Guerra = { "embestida" },
                  Hambre = { "hambruna" }, Muerte = { "espectros" } }
local HEREDADO = { Peste = "charcos", Guerra = "embestida", Hambre = "hambruna" }

---------------------------------------------------------------------------
-- Turnos
---------------------------------------------------------------------------
local function parar_activo()
    local a = p.activo
    p.activo = nil
    if not a then return end
    lentitud(false)
    if a.jinete.actor and valido(a.jinete.actor) then
        aspecto.avisar(a.jinete, false)
        aspecto.resplandor(a.jinete, nil)
    end
    p.proximo = p.ahora + PAUSA
end

-- Siguiente poder de un jinete, por orden. Muerte anade los heredados y, si esta sola, la Siega.
local function elegir_poder(jinete)
    local lista = {}
    for _, n in ipairs(PROPIOS[jinete.datos.nombre] or {}) do table.insert(lista, { n, false }) end
    if jinete.datos.invencible then
        if jinete.liberado then table.insert(lista, { "siega", false }) end
        for _, n in ipairs(p.herencia) do
            table.insert(lista, { n, true })
            if jinete.liberado then table.insert(lista, { "siega", false }) end
        end
    end
    if #lista == 0 then return nil end
    jinete.turno_poder = (jinete.turno_poder or 0) % #lista + 1
    local n, debil = lista[jinete.turno_poder][1], lista[jinete.turno_poder][2]
    -- Con el campo ya lleno de criaturas, pasa al siguiente
    if (n == "cuervos" or n == "espectros") and contar_crias() >= CRIAS.maximo and #lista > 1 then
        jinete.turno_poder = jinete.turno_poder % #lista + 1
        n, debil = lista[jinete.turno_poder][1], lista[jinete.turno_poder][2]
    end
    return n, debil
end

local function puede(jinete)
    if not vivo(jinete) or intenta(function() return jinete.actor.bHidden end) == true then return false end
    local a, b = lugar(jinete.actor), p.jugador and lugar(p.jugador)
    return a ~= nil and b ~= nil and plano(a, b) < ALCANCE
end

local function turno()
    for _ = 1, #p.jinetes do
        p.orden = p.orden % #p.jinetes + 1
        local jinete = p.jinetes[p.orden]
        if puede(jinete) then
            local n, debil = elegir_poder(jinete)
            if n then
                p.activo = { jinete = jinete, poder = n, debil = debil, empieza = p.ahora + AVISO }
                aspecto.avisar(jinete, true)
                if not debil then consejo(n) end
                log(jinete.datos.nombre .. " prepara " .. n .. (debil and " (heredado)" or ""))
                return
            end
        end
    end
    p.proximo = p.ahora + 1
end

local function revisar_activo()
    local a = p.activo
    if not vivo(a.jinete) or not p.jugador then parar_activo() return end
    if not a.lanzado then
        if p.ahora < a.empieza then return end
        a.lanzado = true
        aspecto.avisar(a.jinete, false)
        a.sigue = PODER[a.poder](a.jinete, a.debil)
        if not a.sigue then parar_activo() end
        return
    end
    if a.sigue() then parar_activo() end
end

---------------------------------------------------------------------------
-- Ataque favorito y furia
---------------------------------------------------------------------------
local function espera_favorito()
    return FAVORITO_CADA[1] + math.random() * (FAVORITO_CADA[2] - FAVORITO_CADA[1])
end

local function favorito(jinete)
    local n = FAVORITO[jinete.datos.nombre]
    if not n or sin_favorito[n] then return end
    jinete.proximo_favorito = jinete.proximo_favorito or p.ahora + espera_favorito()
    if p.ahora < jinete.proximo_favorito then return end
    if p.activo and p.activo.jinete == jinete then return end
    if not puede(jinete) then return end
    local a = jinete.actor
    -- Solo si ya te ha visto y no esta a mitad de otro ataque
    if not valido(intenta(function() return a.attackTarget end)) then return end
    if valido(intenta(function() return a:GetCurrentMontage() end)) then return end
    jinete.proximo_favorito = p.ahora + espera_favorito()
    local ok, fallo = pcall(function() a[n](a) end)
    if ok then
        if not contado[n] then log(jinete.datos.nombre .. " usa su ataque favorito: " .. n) end
        contado[n] = true
    else
        sin_favorito[n] = true
        log("AVISO: " .. n .. " no se puede usar asi: " .. tostring(fallo))
    end
end

local function furia(jinete)
    if jinete.furioso or jinete.datos.nombre ~= "Guerra" or not jinete.vida_maxima then return end
    local vida = numero(jinete.actor, "health")
    if not vida or vida <= 0 or vida > jinete.vida_maxima * FURIA.vida then return end
    jinete.furioso = true
    p.multiplica(jinete, "runSpeed", FURIA.velocidad)
    p.multiplica(jinete, "walkSpeed", FURIA.velocidad)
    p.multiplica(jinete, "damageBoost", FURIA.dano)
    aspecto.avivar(jinete, 1.8)
    log("Guerra se enfurece")
end

---------------------------------------------------------------------------
-- Funciones que usa main.lua
---------------------------------------------------------------------------
function poderes.empezar(jinetes, multiplica)
    p = { jinetes = jinetes, multiplica = multiplica, zonas = {}, crias = {}, herencia = {},
          ahora = os.clock(), orden = 0, proximo = os.clock() + PRIMERO }
    for cual in pairs(CLASES) do
        if not clase(cual) then log("AVISO: no encuentro " .. CLASES[cual]) end
    end
end

-- Una comprobacion (cuatro por segundo)
function poderes.paso()
    if not p or not PODERES then return end
    p.ahora = os.clock()
    p.jugador = jugador()
    if p.lento and p.jugador and nombre(p.lento) ~= nombre(p.jugador) then p.lento = nil end
    if p.jugador and (en_suelo(p.jugador) or not p.suelo) then p.suelo = pies(p.jugador) or p.suelo end

    revisar_zonas()
    for _, jinete in ipairs(p.jinetes) do
        if vivo(jinete) then
            furia(jinete)
            if FAVORITOS then favorito(jinete) end
        end
    end
    if p.activo then
        revisar_activo()
    elseif p.jugador and p.ahora >= p.proximo then
        turno()
    end
end

function poderes.ha_caido(jinete)
    if not p then return end
    if p.activo and p.activo.jinete == jinete then parar_activo() end
    local n = HEREDADO[jinete.datos.nombre]
    if HERENCIA and n then
        table.insert(p.herencia, n)
        log("Muerte hereda " .. n)
    end
end

-- Para probar: adelanta el siguiente poder
function poderes.adelantar()
    if p and not p.activo then p.proximo = 0 end
end

-- mismo_mapa = false: los objetos ya no existen y no se tocan
function poderes.terminar(mismo_mapa)
    if not p then return end
    if mismo_mapa then
        parar_activo()
        for _, z in ipairs(p.zonas) do quitar(z.objeto) end
        for _, c in ipairs(p.crias) do quitar(c) end
    end
    p = nil
end

return poderes
