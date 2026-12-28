-- Ataques de los jinetes. Sustituyen a los del Horseman (ver mando.lua).
--
-- Cada uno repite sus ataques propios y, por turnos, usa un poder mas fuerte:
--   Peste   ataques: reventon (acido que estalla a tus pies) y estela (deja acido al pasar)
--           poderes: charcos que te persiguen, y cuervos
--   Guerra  ataques: embestida, y pisoton si estas cerca
--           poder: lluvia de fuego. Con poca vida se enfurece
--   Hambre  ataque: acecho (aparece a tu lado y muerde)
--           poder: hambruna, cerca de el vas lento y te roba vida
--   Muerte  ataques: guadana (tres lineas de rayos) y tumba (un anillo de rayos que se cierra)
--           poderes: espectros y, cuando se queda sola, la Siega
--
-- Solo uno usa su poder a la vez, y antes avisa: brilla mas durante un segundo.
-- Cuando cae un jinete, Muerte hereda una version debil de su poder.
-- Con varios jugadores lo decide todo el anfitrion: los ataques se reparten entre todos.

local UEHelpers = require("UEHelpers")
local buscar_mundo = require("mundo")
local cargar = require("cargar")
local aspecto = require("aspecto")
local red = require("red")
local efectos = require("efectos")
local mando = require("mando")

local poderes = {}

---------------------------------------------------------------------------
-- Ajustes
---------------------------------------------------------------------------
-- Pon false para desactivar una parte
local PODERES = true
local ATAQUES = true
local HERENCIA = true

local DANO = 1.0                -- multiplica el dano de los poderes
local AVISO = 1.2               -- segundos de aviso antes de cada poder
local PAUSA = { 4.0, 3.5, 3.0, 2.5 }   -- segundos entre poderes, segun cuantos seais
local PRIMERO = 5.0             -- segundos hasta el primer poder
local ALCANCE = 5000            -- 100 = 1 metro

-- De referencia: un meteorito del juego quita 7 y su explosion mas grande, 30
-- extra: cuantos mas por cada jugador a partir del segundo
local ACIDO = { charcos = 4, extra = 2, debil = 2, cada = 0.75, radio = 230, dura = 8, dano = 2 }
local FUEGO = { radio = 180, dura = 5, dano = 2 }
local EMBESTIDA = { velocidad = 2600, dura = 1.6, choque = 230, dano = 12, debil = 6 }
local FURIA = { vida = 0.4, velocidad = 1.25, dano = 1.25 }
local HAMBRUNA = { radio = efectos.HAMBRUNA_RADIO, dura = 7, debil = 4, dano = 2, cura = 0.02 }
local CRIAS = { cuervos = 2, espectros = 3, maximo = 4, extra = 1 }
local SIEGA = { meteoritos = 5, extra = 3, cada = 0.5 }

local LLUVIA = { cuantos = 7, extra = 4, cada = 0.45 }

-- Ataques propios: segundos entre uno y otro, y se multiplican segun cuantos seais
local CADA = { Peste = 5.0, Guerra = 5.5, Hambre = 6.5, Muerte = 5.5 }
local RITMO = { 1.2, 1.1, 1.0, 0.9 }
local SEPARACION = 0.9          -- segundos minimos entre los ataques de dos jinetes
local MARCA = 1.1               -- segundos desde que se ve la marca hasta que estalla
local ACECHO = { radio = 380, dano = 6, cura = 0.03 }

-- Explosiones del juego: 2 metros y 15 de dano
local ESTALLIDO = { acido = "explosionAcid1_noPuddles", fuego = "explosionFire1_noPuddles" }

local CLASES = {
    acido = "/Game/Spells/Puddles/BP_DamageArea_Acid",
    fuego = "/Game/Spells/Puddles/BP_DamageArea_Fire",
    meteorito = "/Game/Spells/Assets/Curse/BP_CurseMeteor",
    onda = "/Game/Spells/Assets/Shared/BP_Shockwave_Curse",
    rayo = "/Game/Spells/Assets/Curse/BP_LightningStrike_Curse",
    cuervo = "/Game/Enemies/BP_Enemy_Cryptic_S_Raven",
    espectro = "/Game/Enemies/BP_Enemy_Cryptic_Ghost",
    dano = "/Game/Gamework/DamageTypes/BP_DamageType_Enemy",
}
local ELEMENTO = { normal = 0, acido = 7, fuego = 8 }

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
local p = nil                   -- estado del combate en curso
local clases = {}               -- clases ya cargadas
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

local function pies(actor)
    local l = lugar(actor)
    if not l then return nil end
    local capsula = intenta(function() return actor.CapsuleComponent end)
    local media = valido(capsula) and intenta(function() return capsula:GetScaledCapsuleHalfHeight() end)
    l.Z = l.Z - (type(media) == "number" and media or 90)
    return l
end

local function en_suelo(jugador)
    -- El movimiento de los invitados lo calcula su PC, que manda este dato
    if not jugador.propio then
        local dicho = intenta(function() return jugador.actor.clientMovingOnGround end)
        if type(dicho) == "boolean" then return dicho end
    end
    local m = intenta(function() return jugador.actor.CharacterMovement end)
    return valido(m) and intenta(function() return m:IsMovingOnGround() end) == true
end

-- Jugadores en pie, con el sitio que pisan. La lista se renueva una vez por segundo.
local function actualizar_gente()
    if p.ahora >= (p.proxima_lista or 0) then
        p.proxima_lista = p.ahora + 1
        local antes = {}
        for _, g in ipairs(p.gente) do antes[g.nombre] = g end
        p.gente = {}
        for _, j in ipairs(red.vivos()) do
            local n = nombre(j)
            if n then
                table.insert(p.gente, { nombre = n, actor = j, propio = red.es_local(j) or #red.personajes() == 1,
                    suelo = antes[n] and antes[n].suelo })
            end
        end
    end
    for i = #p.gente, 1, -1 do
        local g = p.gente[i]
        g.lugar = lugar(g.actor)
        if not g.lugar then
            table.remove(p.gente, i)
        elseif not g.suelo or en_suelo(g) then
            g.suelo = pies(g.actor) or g.suelo
        end
    end
end

-- Los que ese jinete puede alcanzar
local function a_tiro(jinete)
    local a, lista = lugar(jinete.actor), {}
    for _, g in ipairs(p.gente) do
        if a and g.lugar and plano(a, g.lugar) < ALCANCE then table.insert(lista, g) end
    end
    return lista
end

-- Va rotando para que no le toque siempre al mismo
local function siguiente_objetivo(jinete)
    local lista = a_tiro(jinete)
    if #lista == 0 then return nil end
    p.rueda = p.rueda + 1
    return lista[p.rueda % #lista + 1]
end

local function de_mas() return math.max(0, #p.gente - 1) end

-- Crea un objeto del juego. Con dueno, su dano cuenta como suyo; sin dueno, no hace dano.
local function crear(cual, sitio, dueno, escala)
    local c = clase(cual)
    local m = buscar_mundo()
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

local function herir(jugador, causante, cantidad, elemento)
    local tipo, l = clase("dano"), lugar(jugador.actor)
    if not l or not tipo or not valido(causante) then return false end
    local ok, fallo = pcall(function()
        jugador.actor:F_ServerDamages(cantidad * DANO, tipo, causante, elemento, FName("None"), l)
    end)
    if not ok and not contado.herir then
        contado.herir = true
        log("ERROR: no puedo hacer dano: " .. tostring(fallo))
    end
    return ok
end

local function vivo(jinete)
    return jinete ~= nil and not jinete.caido and jinete.listo and valido(jinete.actor)
end

local function sanar(jinete, parte)
    local vida, tope = numero(jinete.actor, "health"), jinete.vida_maxima
    if not vida or not tope or vida <= 0 or vida >= tope then return end
    intenta(function() jinete.actor.health = math.min(tope, vida + tope * parte) end)
    red.enviar(jinete.actor, "health")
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
    for _, g in ipairs(p.gente) do
        local l = pies(g.actor)
        for _, z in ipairs(l and p.zonas or {}) do
            if p.ahora >= z.desde and plano(l, z.sitio) < z.radio and math.abs(l.Z - z.sitio.Z) < 120 then
                -- El dueno puede haber caido: vale cualquier jinete en pie
                local causante = vivo(z.jinete) and z.jinete.actor
                for _, otro in ipairs(p.jinetes) do
                    if not causante and vivo(otro) then causante = otro.actor end
                end
                if causante then herir(g, causante, z.dano, z.elemento) end
                break           -- varios charcos juntos no suman
            end
        end
    end
end

---------------------------------------------------------------------------
-- Marcas que estallan, y rayos
---------------------------------------------------------------------------
-- El charco es el aviso; al estallar, el juego pone la explosion y el dano
local function marcar(cual, sitio, jinete, espera)
    local o = crear(cual, sitio, nil, 200 / 128)
    table.insert(p.marcas, { objeto = o, cual = cual, sitio = sitio, jinete = jinete, cuando = p.ahora + (espera or MARCA) })
end

local function revisar_marcas()
    for i = #p.marcas, 1, -1 do
        local m = p.marcas[i]
        if p.ahora >= m.cuando then
            table.remove(p.marcas, i)
            quitar(m.objeto)
            local yo = vivo(m.jinete) and red.jugador()
            local estado = yo and intenta(function() return yo.PlayerState end)
            if valido(estado) then
                local ok, fallo = pcall(function()
                    estado:F_Explosion_Server(FName(ESTALLIDO[m.cual]), m.sitio, m.jinete.actor)
                end)
                if not ok and not contado.estallido then
                    contado.estallido = true
                    log("ERROR: las marcas no estallan: " .. tostring(fallo))
                end
            end
        end
    end
end

local function rayo(sitio, jinete) crear("rayo", sitio, jinete.actor) end

local function alrededor(centro, radio, angulo)
    return { X = centro.X + math.cos(angulo) * radio, Y = centro.Y + math.sin(angulo) * radio, Z = centro.Z }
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
    cuantos = math.min(cuantos, CRIAS.maximo + de_mas() * CRIAS.extra - contar_crias())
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
    local quedan = debil and ACIDO.debil or ACIDO.charcos + de_mas() * ACIDO.extra
    local cada, siguiente = ACIDO.cada / math.max(1, #p.gente), p.ahora
    local fin = p.ahora + 8
    return function()
        if p.ahora >= siguiente then
            local g = siguiente_objetivo(jinete)
            if g and g.suelo then
                siguiente = p.ahora + cada
                quedan = quedan - 1
                poner_zona("acido", g.suelo, jinete, ACIDO, 1.0)
            end
        end
        return quedan <= 0 or p.ahora > fin
    end
end

function PODER.cuervos(jinete)
    mando.gesto(jinete, "invoca")
    llamar("cuervo", CRIAS.cuervos + de_mas() * CRIAS.extra, jinete, 400)
end

function PODER.embestida(jinete, debil)
    local actor = jinete.actor
    local victima = siguiente_objetivo(jinete)
    local desde, hacia = lugar(actor), victima and victima.lugar
    if not desde or not hacia then return end
    local d = plano(desde, hacia)
    if d < 1 then return end
    local dir = { X = (hacia.X - desde.X) / d, Y = (hacia.Y - desde.Y) / d }
    -- Se pasa un poco de largo, nunca mas
    local pasado = d + 700
    local meta = { X = desde.X + dir.X * pasado, Y = desde.Y + dir.Y * pasado, Z = (victima.suelo or hacia).Z }
    local hasta = p.ahora + math.min(EMBESTIDA.dura, pasado / EMBESTIDA.velocidad + 0.4)
    local empieza, anterior, golpeados, total, plan_b = p.ahora, desde, {}, 0, false
    jinete.quieto = hasta + 0.3     -- que nadie le cambie el rumbo
    mando.velocidad(jinete, EMBESTIDA.velocidad)
    mando.ir_a(jinete, meta)
    return function()
        local aqui = lugar(actor)
        if not aqui then return true end
        for _, g in ipairs(p.gente) do
            if not golpeados[g.nombre] and math.abs(g.lugar.Z - aqui.Z) < 300 and plano(anterior, aqui) > 50
                and a_tramo(g.lugar, anterior, aqui) < EMBESTIDA.choque then
                golpeados[g.nombre], total = true, total + 1
                herir(g, actor, debil and EMBESTIDA.debil or EMBESTIDA.dano, ELEMENTO.normal)
                -- A los invitados los mueve su propio PC: el empujon solo sirve para el anfitrion
                if g.propio then
                    intenta(function() g.actor:LaunchCharacter({ X = dir.X * 700, Y = dir.Y * 700, Z = 350.0 }, true, true) end)
                end
            end
        end
        if not debil and plano(anterior, aqui) > 100 then
            poner_zona("fuego", pies(actor) or aqui, jinete, FUEGO, 0.5)
        end
        anterior = aqui
        if p.ahora >= hasta or plano(desde, aqui) >= pasado - 150 then
            mando.velocidad(jinete, nil)
            log(string.format("Embestida: %.0f metros de %.0f, golpeados: %d%s", plano(desde, aqui) / 100, pasado / 100,
                total, plan_b and " (con empujon)" or ""))
            return true
        end
        -- Si no ha arrancado andando, a empujones
        if plan_b or (p.ahora - empieza >= 0.5 and plano(desde, aqui) < 150) then
            plan_b = true
            mando.empujar(jinete, dir, EMBESTIDA.velocidad)
        end
        return false
    end
end

function PODER.lluvia(jinete)
    local quedan, siguiente = LLUVIA.cuantos + de_mas() * LLUVIA.extra, p.ahora
    local cada, fin = LLUVIA.cada / math.max(1, #p.gente), p.ahora + 8
    mando.gesto(jinete, "encabrita")
    return function()
        while quedan > 0 and p.ahora >= siguiente do
            siguiente = siguiente + cada
            quedan = quedan - 1
            local g = siguiente_objetivo(jinete)
            if g and g.suelo then
                marcar("fuego", alrededor(g.suelo, math.random() < 0.4 and 0 or 250 + math.random() * 350,
                    math.random() * 2 * math.pi), jinete)
            end
        end
        return quedan <= 0 or p.ahora > fin
    end
end

function PODER.hambruna(jinete, debil)
    local hasta = p.ahora + (debil and HAMBRUNA.debil or HAMBRUNA.dura)
    local muerde = p.ahora + 1
    aspecto.resplandor(jinete, HAMBRUNA.radio)
    return function()
        local a = lugar(jinete.actor)
        if not a or p.ahora >= hasta then return true end      -- parar_activo lo deja todo como estaba
        local toca, mordidos, frena, yo = p.ahora >= muerde, 0, false, nil
        if toca then muerde = p.ahora + 1 end
        for _, g in ipairs(p.gente) do
            if g.propio then yo = g.actor end
            if plano(a, g.lugar) < HAMBRUNA.radio and math.abs(a.Z - g.lugar.Z) < 600 then
                if g.propio then frena = true end       -- a los demas los frena su propio PC
                if toca and herir(g, jinete.actor, HAMBRUNA.dano, ELEMENTO.normal) then mordidos = mordidos + 1 end
            end
        end
        efectos.lentitud(frena, yo)
        if mordidos > 0 and not debil then sanar(jinete, HAMBRUNA.cura) end
        return false
    end
end

function PODER.espectros(jinete)
    mando.gesto(jinete, "invoca")
    llamar("espectro", CRIAS.espectros + de_mas() * CRIAS.extra, jinete, 60)
end

function PODER.siega(jinete)
    local quedan, siguiente, onda = SIEGA.meteoritos + de_mas() * SIEGA.extra, p.ahora, p.ahora + 1.0
    local cada = SIEGA.cada / math.max(1, #p.gente)
    return function()
        if quedan > 0 and p.ahora >= siguiente then
            siguiente = p.ahora + cada
            quedan = quedan - 1
            local g = siguiente_objetivo(jinete)
            local s = g and g.suelo
            if s then
                -- Casi la mitad van a por alguien; los demas cierran el paso
                local a, d = math.random() * 2 * math.pi, math.random() < 0.45 and 0 or 550
                crear("meteorito", { X = s.X + math.cos(a) * d, Y = s.Y + math.sin(a) * d, Z = s.Z }, jinete.actor)
            end
        end
        if onda and p.ahora >= onda then
            onda = nil
            local s = pies(jinete.actor)
            if s then crear("onda", s, jinete.actor) end
        end
        return quedan <= 0 and not onda
    end
end

---------------------------------------------------------------------------
-- Ataques propios: igual que los poderes, pero frecuentes y sin turno
---------------------------------------------------------------------------
local ATAQUE = {}

function ATAQUE.reventon(jinete, g)
    if not g.suelo then return end
    mando.gesto(jinete, "lanza")
    local a = math.random() * math.pi
    marcar("acido", g.suelo, jinete)
    marcar("acido", alrededor(g.suelo, 380, a), jinete, MARCA + 0.25)
    marcar("acido", alrededor(g.suelo, 380, a + math.pi), jinete, MARCA + 0.25)
end

function ATAQUE.estela(jinete)
    local fin, ultimo = p.ahora + 4, nil
    return function()
        local s = pies(jinete.actor)
        if s and (not ultimo or plano(s, ultimo) > 300) then
            ultimo = s
            poner_zona("acido", s, jinete, ACIDO, 0.5)
        end
        return p.ahora >= fin
    end
end

-- Se encabrita y brilla un momento antes de salir
function ATAQUE.embestida(jinete)
    local sale, corre = p.ahora + 0.8, nil
    mando.parar(jinete, p.ahora, 0.8)
    mando.gesto(jinete, "encabrita")
    aspecto.avisar(jinete, true)
    return function()
        if not corre then
            if p.ahora < sale then return false end
            aspecto.avisar(jinete, false)
            corre = PODER.embestida(jinete, false)
            return corre == nil
        end
        return corre()
    end
end

function ATAQUE.pisoton(jinete)
    local s = pies(jinete.actor)
    if not s then return end
    mando.parar(jinete, p.ahora, 1.4)
    mando.gesto(jinete, "encabrita")
    for i = 1, 6 do marcar("fuego", alrededor(s, 420, i * math.pi / 3), jinete, 1.0) end
end

-- Usa la desaparicion del Horseman, que ya trae su animacion, y muerde al llegar
function ATAQUE.acecho(jinete)
    local a = jinete.actor
    if not pcall(function() a:F_Attack_Teleport() end) then return end
    -- Tarda segundo y medio en aparecer; despues te persigue un momento
    local llega = p.ahora + 1.8
    jinete.quieto = llega
    return function()
        if p.ahora < llega then return false end
        local s, mordidos = lugar(a), 0
        for _, g in ipairs(s and p.gente or {}) do
            if plano(s, g.lugar) < ACECHO.radio and math.abs(s.Z - g.lugar.Z) < 300
                and herir(g, a, ACECHO.dano, ELEMENTO.normal) then mordidos = mordidos + 1 end
        end
        if mordidos > 0 then sanar(jinete, ACECHO.cura * mordidos) end
        return mordidos > 0 or p.ahora > llega + 2.5
    end
end

function ATAQUE.guadana(jinete, g)
    local s = pies(jinete.actor)
    if not s then return end
    local rumbo, paso_actual = math.atan(g.lugar.Y - s.Y, g.lugar.X - s.X), 1
    mando.parar(jinete, p.ahora, 1.5)
    mando.gesto(jinete, "encabrita")
    return function()
        for _ = 1, 2 do
            paso_actual = paso_actual + 1
            for _, abre in ipairs({ -0.35, 0, 0.35 }) do
                local r = alrededor(s, paso_actual * 270, rumbo + abre)
                r.Z = (g.suelo or s).Z
                rayo(r, jinete)
            end
        end
        return paso_actual >= 9
    end
end

function ATAQUE.tumba(jinete, g)
    if not g.suelo then return end
    local centro, vuelta = g.suelo, 0
    mando.gesto(jinete, "lanza")
    return function()
        vuelta = vuelta + 1
        if vuelta == 1 then
            for i = 1, 8 do rayo(alrededor(centro, 620, i * math.pi / 4), jinete) end
        elseif vuelta == 3 then
            for i = 1, 5 do rayo(alrededor(centro, 330, i * 2 * math.pi / 5), jinete) end
        elseif vuelta == 5 then
            rayo(centro, jinete)
            return true
        end
        return false
    end
end

-- Elige segun lo cerca que este
local function elegir_ataque(jinete, distancia)
    local n = jinete.datos.nombre
    jinete.alterna = not jinete.alterna
    if n == "Peste" then return jinete.alterna and "reventon" or "estela" end
    if n == "Guerra" then return distancia < 600 and "pisoton" or "embestida" end
    if n == "Hambre" then return "acecho" end
    return jinete.alterna and "guadana" or "tumba"
end

local function atacar(jinete)
    local a = jinete.ataque
    if a then
        local ok, fin = pcall(a.sigue)
        if not ok then log("ERROR en " .. a.nombre .. ": " .. tostring(fin)) end
        if not ok or fin then
            jinete.ataque = nil
            aspecto.avisar(jinete, false)
        end
        return
    end
    local ocupado = p.activo and p.activo.jinete == jinete
    local lista = a_tiro(jinete)
    if ocupado or #lista == 0 or p.ahora < jinete.proximo_ataque or p.ahora < p.hueco then return end
    if intenta(function() return jinete.actor.bHidden end) == true then return end
    if intenta(function() return jinete.actor.isFrozen end) == true then return end

    local g = siguiente_objetivo(jinete)
    local n = elegir_ataque(jinete, plano(lugar(jinete.actor), g.lugar))
    local ritmo = RITMO[math.max(1, math.min(#p.gente, #RITMO))] * (jinete.furioso and 0.7 or 1)
    jinete.proximo_ataque = p.ahora + (CADA[jinete.datos.nombre] or 6) * ritmo * (0.85 + math.random() * 0.3)
    p.hueco = p.ahora + SEPARACION
    p.cuenta[n] = (p.cuenta[n] or 0) + 1
    local ok, sigue = pcall(ATAQUE[n], jinete, g)
    if not ok then log("ERROR en " .. n .. ": " .. tostring(sigue)) end
    if ok and sigue then jinete.ataque = { nombre = n, sigue = sigue } end
end

local PROPIOS = { Peste = { "charcos", "cuervos" }, Guerra = { "lluvia" },
                  Hambre = { "hambruna" }, Muerte = { "espectros" } }
local HEREDADO = { Peste = "charcos", Guerra = "embestida", Hambre = "hambruna" }

---------------------------------------------------------------------------
-- Turnos
---------------------------------------------------------------------------
local function parar_activo()
    local a = p.activo
    p.activo = nil
    if not a then return end
    efectos.lentitud(false)
    if a.jinete.actor and valido(a.jinete.actor) then
        aspecto.avisar(a.jinete, false)
        aspecto.resplandor(a.jinete, nil)
    end
    p.proximo = p.ahora + PAUSA[math.max(1, math.min(#p.gente, #PAUSA))]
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
    if (n == "cuervos" or n == "espectros") and contar_crias() >= CRIAS.maximo + de_mas() * CRIAS.extra and #lista > 1 then
        jinete.turno_poder = jinete.turno_poder % #lista + 1
        n, debil = lista[jinete.turno_poder][1], lista[jinete.turno_poder][2]
    end
    return n, debil
end

local function puede(jinete)
    if not vivo(jinete) or jinete.ataque or intenta(function() return jinete.actor.bHidden end) == true then return false end
    return #a_tiro(jinete) > 0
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
                if not debil then efectos.consejo(n) end
                log(jinete.datos.nombre .. " prepara " .. n .. (debil and " (heredado)" or ""))
                return
            end
        end
    end
    p.proximo = p.ahora + 1
end

local function revisar_activo()
    local a = p.activo
    if not vivo(a.jinete) or #p.gente == 0 then parar_activo() return end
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
-- Furia y movimiento
---------------------------------------------------------------------------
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

-- Cada uno se fija en el jugador mas cercano y se mueve alrededor de el
local function guiar(jinete)
    mando.tomar(jinete)
    local a, cerca, distancia = lugar(jinete.actor), nil, math.huge
    for _, g in ipairs(a and p.gente or {}) do
        local d = plano(a, g.lugar)
        -- No cambia de objetivo por unos pocos metros
        if g.nombre == jinete.mira then d = d - 600 end
        if d < distancia then cerca, distancia = g, d end
    end
    if cerca then mando.mover(jinete, cerca, a, p.ahora) end
end

---------------------------------------------------------------------------
-- Funciones que usa main.lua
---------------------------------------------------------------------------
function poderes.empezar(jinetes, multiplica)
    p = { jinetes = jinetes, multiplica = multiplica, zonas = {}, marcas = {}, crias = {}, herencia = {}, gente = {}, cuenta = {}, rueda = 0, hueco = 0,
          ahora = os.clock(), orden = 0, proximo = os.clock() + PRIMERO }
    for cual in pairs(CLASES) do
        if not clase(cual) then log("AVISO: no encuentro " .. CLASES[cual]) end
    end
    mando.preparar()
    for i, jinete in ipairs(jinetes) do jinete.proximo_ataque = p.ahora + 2 + i end
end

-- Una comprobacion (cuatro por segundo)
function poderes.paso()
    if not p or not PODERES then return end
    p.ahora = os.clock()
    actualizar_gente()

    revisar_zonas()
    revisar_marcas()
    for _, jinete in ipairs(p.jinetes) do
        if vivo(jinete) then
            furia(jinete)
            if ATAQUES then
                guiar(jinete)
                atacar(jinete)
            end
        end
    end
    if p.activo then
        revisar_activo()
    elseif #p.gente > 0 and p.ahora >= p.proximo then
        turno()
    end
end

function poderes.ha_caido(jinete)
    if not p then return end
    jinete.ataque = nil
    if p.activo and p.activo.jinete == jinete then parar_activo() end
    local n = HEREDADO[jinete.datos.nombre]
    if HERENCIA and n then
        table.insert(p.herencia, n)
        log("Muerte hereda " .. n)
    end
end

-- Para contarselo a los demas PC: numero del poder y senales
local INDICE = {}
for i, n in ipairs(red.PODERES) do INDICE[n] = i end
function poderes.que_hace(jinete)
    local a = p and p.activo
    if not a or a.jinete ~= jinete then return 0, jinete.avisando and red.AVISA or 0 end
    return INDICE[a.poder], a.lanzado and red.ACTIVO or red.AVISA
end

-- Para probar: adelanta el siguiente poder
function poderes.adelantar()
    if p and not p.activo then p.proximo = 0 end
end

-- mismo_mapa = false: los objetos ya no existen y no se tocan
function poderes.terminar(mismo_mapa)
    if not p then return end
    local cuenta = {}
    for n, veces in pairs(p.cuenta) do table.insert(cuenta, n .. "=" .. veces) end
    log("Ataques usados: " .. table.concat(cuenta, ", "))
    if mismo_mapa then
        parar_activo()
        for _, m in ipairs(p.marcas) do quitar(m.objeto) end
        for _, jinete in ipairs(p.jinetes) do
            if vivo(jinete) then mando.soltar(jinete) end
        end
        for _, z in ipairs(p.zonas) do quitar(z.objeto) end
        for _, c in ipairs(p.crias) do quitar(c) end
    else
        efectos.olvidar()
    end
    p = nil
end

return poderes
