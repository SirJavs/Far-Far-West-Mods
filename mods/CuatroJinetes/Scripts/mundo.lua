-- El mundo actual, sin rebuscar en todo el juego.
-- UEHelpers.GetWorld busca al jugador entre todos los objetos cada vez que se le llama: eso
-- frena la partida si se hace muchas veces por segundo. La instancia del juego no cambia nunca,
-- asi que se busca una vez y se le pregunta a ella.

local UEHelpers = require("UEHelpers")

local instancia = nil

local function valido(objeto)
    local ok, si = pcall(function() return objeto ~= nil and objeto:IsValid() end)
    return ok and si == true
end

return function()
    if not valido(instancia) then
        local ok, i = pcall(function() return UEHelpers.GetGameInstance() end)
        instancia = ok and valido(i) and i or nil
    end
    if instancia then
        local ok, m = pcall(function() return instancia:GetWorld() end)
        if ok and valido(m) then return m end
    end
    local ok, m = pcall(UEHelpers.GetWorld)
    return ok and valido(m) and m or nil
end
