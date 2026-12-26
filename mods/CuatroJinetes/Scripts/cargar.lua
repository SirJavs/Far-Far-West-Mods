-- Devuelve un recurso del juego y lo carga si aun no esta en memoria.
-- paquete: ruta sin extension. nombre: opcional, si no coincide con el archivo.

local function valido(objeto)
    local ok, si = pcall(function() return objeto ~= nil and objeto:IsValid() end)
    return ok and si == true
end

return function(paquete, nombre)
    nombre = nombre or paquete:match("([^/]+)$")
    local completo = paquete .. "." .. nombre

    local objeto = StaticFindObject(completo)
    if valido(objeto) then return objeto end

    pcall(function()
        local ayuda = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")
        if not valido(ayuda) then return end
        objeto = ayuda:GetAsset({ PackageName = FName(paquete), AssetName = FName(nombre) })
    end)
    if valido(objeto) then return objeto end

    pcall(function() LoadAsset(completo) end)
    objeto = StaticFindObject(completo)
    if valido(objeto) then return objeto end
    return nil
end
