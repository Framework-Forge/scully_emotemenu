local animation = {}

local function validClip(dict, clip)
    return type(dict) == 'string' and dict ~= '' and type(clip) == 'string' and clip ~= ''
        and DoesAnimDictExist(dict)
end

local function availableVariants(data)
    local variants = {}
    if type(data.Dictionary) ~= 'table' or type(data.Animation) ~= 'table' then return variants end
    for i = 1, #data.Animation do
        if validClip(data.Dictionary[i], data.Animation[i]) then variants[#variants + 1] = i end
    end
    return variants
end

function animation.available(data)
    return data.Scenario ~= nil or validClip(data.Dictionary, data.Animation)
        or #availableVariants(data) > 0
end

function animation.pick(data)
    if validClip(data.Dictionary, data.Animation) then return data.Dictionary, data.Animation end
    local variants = availableVariants(data)
    if #variants == 0 then return end
    local index = variants[math.random(#variants)]
    return data.Dictionary[index], data.Animation[index]
end

function animation.request(dict, timeout)
    if not dict then return false end
    local ok, loaded = pcall(pr_lib.requestAnimDict, dict, timeout)
    return ok and loaded ~= nil and loaded ~= false
end

return animation
