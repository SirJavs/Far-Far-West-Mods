-- Avisa dentro del juego la primera vez que se entra con una version nueva del mod.
-- La descarga la hace el acceso directo del instalador, antes de abrir el juego.

local UEHelpers = require("UEHelpers")

local novedades = {}
local ESPERA = 6                -- segundos con el personaje en pie antes de avisar
local terminado, desde = false, nil

local function log(texto) print("[CuatroJinetes] " .. texto .. "\n") end

local function intenta(fn)
    local ok, resultado = pcall(fn)
    if ok then return resultado end
    return nil
end

local function valido(objeto)
    return objeto ~= nil and intenta(function() return objeto:IsValid() end) == true
end

local function carpeta_mod()
    local origen = intenta(function() return debug.getinfo(1, "S").source end) or ""
    local ruta = origen:gsub("^@", ""):gsub("/", "\\")
    return ruta:match("^(.*)\\[Ss]cripts\\[^\\]*$") or "ue4ss\\Mods\\CuatroJinetes"
end

local function leer(archivo)
    local f = io.open(carpeta_mod() .. "\\" .. archivo, "r")
    if not f then return nil end
    local texto = f:read("a") or ""
    f:close()
    return texto:match("%d+%.%d+%.%d+")
end

-- Se llama una vez por segundo
function novedades.paso()
    if terminado then return end
    local j = intenta(UEHelpers.GetPlayer)
    local estado = valido(j) and intenta(function() return j.PlayerState end)
    if not valido(estado) then desde = nil return end
    desde = desde or os.clock()
    if os.clock() - desde < ESPERA then return end

    terminado = true
    local version = leer("version.txt")
    if not version then return end
    log("Version " .. version)
    if leer("version_vista.txt") == version then return end
    intenta(function() estado:F_ShortMessage_Server(FText("Los Cuatro Jinetes: version " .. version .. " instalada")) end)
    intenta(function()
        local f = io.open(carpeta_mod() .. "\\version_vista.txt", "w")
        f:write(version)
        f:close()
    end)
end

return novedades
