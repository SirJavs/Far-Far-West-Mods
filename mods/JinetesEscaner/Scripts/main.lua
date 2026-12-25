-- JinetesEscaner: paso 0 del mod "Los Cuatro Jinetes" para Far Far West.
-- Solo LEE informacion del juego: no cambia nada ni toca la partida guardada.
--
-- Uso: con el Horseman a la vista (o lo mas cerca posible), pulsa F7.
-- Resultado: jinetes_escaneo.txt, en la carpeta Win64 del juego.

local TECLA = Key.F7
local ARCHIVO = "jinetes_escaneo.txt"

-- Clases que se listan aunque no sean personajes (generadores, jefes, etc.)
local PALABRAS = { "horse", "rider", "boss", "enemy", "spawn", "cryptic", "encounter", "wave" }

-- De estas propiedades se anota tambien el valor actual, si es un numero
local VALORES = { "health", "speed", "damage", "scale", "armor", "life", "hp" }

local TIPOS_NUMERICOS = {
    FloatProperty = true, DoubleProperty = true, IntProperty = true,
}

local ocupado = false

local function log(texto)
    print("[JinetesEscaner] " .. texto .. "\n")
end

-- Ejecuta una lectura; si el juego no la admite, devuelve nil sin parar el escaneo
local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function nombre(objeto)
    return intenta(function() return objeto:GetFName():ToString() end) or "?"
end

local function ruta(objeto)
    return intenta(function() return objeto:GetFullName() end) or "?"
end

local function contiene(texto, lista)
    texto = texto:lower()
    for _, palabra in ipairs(lista) do
        if texto:find(palabra, 1, true) then return true end
    end
    return false
end

-- Devuelve la clase y sus clases padre, de la mas concreta a la mas general
local function linaje(clase)
    local lista = {}
    local actual = clase
    while valido(actual) and #lista < 30 do
        table.insert(lista, actual)
        local hija = actual
        actual = intenta(function() return hija:GetSuperStruct() end)
    end
    return lista
end

local function nombres_linaje(lista)
    local nombres = {}
    for _, clase in ipairs(lista) do table.insert(nombres, nombre(clase)) end
    return nombres
end

local function es_personaje(nombres)
    for _, n in ipairs(nombres) do
        if n == "Pawn" then return true end
    end
    return false
end

-- Las clases propias de Unreal ya estan documentadas; no hace falta volcarlas
local function es_del_motor(ruta_clase)
    return ruta_clase:find("/Script/Engine.", 1, true) ~= nil
        or ruta_clase:find("/Script/CoreUObject.", 1, true) ~= nil
end

local function volcar_clase(clase, ejemplar, escribe)
    escribe("")
    escribe("## " .. ruta(clase))

    escribe("  Propiedades:")
    intenta(function()
        clase:ForEachProperty(function(propiedad)
            local n = nombre(propiedad)
            local tipo = intenta(function()
                return propiedad:GetClass():GetFName():ToString()
            end) or "?"
            local linea = "    " .. n .. " : " .. tipo
            if TIPOS_NUMERICOS[tipo] and contiene(n, VALORES) then
                local valor = intenta(function() return ejemplar[n] end)
                if type(valor) == "number" then
                    linea = linea .. " = " .. tostring(valor)
                end
            end
            escribe(linea)
        end)
    end)

    escribe("  Funciones:")
    intenta(function()
        clase:ForEachFunction(function(funcion)
            escribe("    " .. nombre(funcion))
        end)
    end)
end

local function escanear()
    local lineas = {}
    local function escribe(texto) table.insert(lineas, texto) end

    escribe("JinetesEscaner - " .. os.date("%Y-%m-%d %H:%M:%S"))

    -- 1. Personajes presentes ahora mismo, agrupados por clase
    local grupos, orden, total = {}, {}, 0
    for _, personaje in pairs(FindAllOf("Pawn") or {}) do
        if valido(personaje) then
            local clase = intenta(function() return personaje:GetClass() end)
            if valido(clase) then
                local clave = ruta(clase)
                if not grupos[clave] then
                    grupos[clave] = { clase = clase, ejemplar = personaje, cantidad = 0 }
                    table.insert(orden, clave)
                end
                grupos[clave].cantidad = grupos[clave].cantidad + 1
                total = total + 1
            end
        end
    end
    table.sort(orden)

    escribe("")
    escribe("=== 1. PERSONAJES PRESENTES (" .. total .. ") ===")
    for _, clave in ipairs(orden) do
        local grupo = grupos[clave]
        escribe(grupo.cantidad .. " x " .. clave)
        escribe("      hereda de: " .. table.concat(nombres_linaje(linaje(grupo.clase)), " > "))
    end

    -- 2. Clases cargadas en memoria, aunque no haya ninguna en pantalla
    local cargadas, vistas = {}, {}
    for _, clase in pairs(FindAllOf("BlueprintGeneratedClass") or {}) do
        if valido(clase) then
            local r = ruta(clase)
            if not vistas[r] then
                vistas[r] = true
                local personaje = es_personaje(nombres_linaje(linaje(clase)))
                if personaje or contiene(nombre(clase), PALABRAS) then
                    table.insert(cargadas, (personaje and "[personaje] " or "[otro]      ") .. r)
                end
            end
        end
    end
    table.sort(cargadas)

    escribe("")
    escribe("=== 2. CLASES CARGADAS DE INTERES (" .. #cargadas .. ") ===")
    for _, linea in ipairs(cargadas) do escribe(linea) end

    -- 3. Detalle de los personajes presentes y de sus clases padre
    escribe("")
    escribe("=== 3. DETALLE DE LOS PERSONAJES PRESENTES ===")
    local volcadas = {}
    for _, clave in ipairs(orden) do
        local grupo = grupos[clave]
        for _, clase in ipairs(linaje(grupo.clase)) do
            local r = ruta(clase)
            if not volcadas[r] and not es_del_motor(r) then
                volcadas[r] = true
                volcar_clase(clase, grupo.ejemplar, escribe)
            end
        end
    end

    local archivo, fallo = io.open(ARCHIVO, "a")
    if archivo then
        archivo:write(table.concat(lineas, "\n"), "\n\n", string.rep("#", 70), "\n\n")
        archivo:close()
        log("Listo: " .. total .. " personajes y " .. #cargadas .. " clases. Guardado en " .. ARCHIVO)
    else
        log("No he podido crear " .. ARCHIVO .. " (" .. tostring(fallo) .. "). Va todo a este log:")
        for _, linea in ipairs(lineas) do log(linea) end
    end
end

RegisterKeyBind(TECLA, function()
    if ocupado then return end
    ocupado = true
    ExecuteInGameThread(function()
        log("Escaneando...")
        local ok, fallo = pcall(escanear)
        if not ok then log("ERROR: " .. tostring(fallo)) end
        ocupado = false
    end)
end)

log("Cargado. Pulsa F7 cuando tengas al Horseman a la vista.")
