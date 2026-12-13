local animation = pr_lib.load('client.modules.animation')
local pedTypes = pr_lib.load('client.data.ped_types')
local preview = { id = 0, props = {} }

---Finish an emote preview
function preview.finish()
    for i = 1, #preview.props do
        local entity = preview.props[i].entity

        if DoesEntityExist(entity) then
            DeleteEntity(entity)
        end
    end

    if preview.ped and DoesEntityExist(preview.ped) then DeleteEntity(preview.ped) end
    preview.ped, preview.props = nil, {}
end

---Create the preview ped
---@param previewModel? number
function preview.createPreviewPed(previewModel)
    local ped

    if previewModel then
        local coords = GetEntityCoords(pr_lib.cache.ped)

        pr_lib.requestModel(previewModel)

        ped = CreatePed(0, previewModel, coords.x, coords.y, coords.z, 0.0, false, false)

        SetModelAsNoLongerNeeded(previewModel)
    else
        ped = ClonePed(pr_lib.cache.ped, false, false, true)
    end

    SetEntityCollision(ped, false, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityAlpha(ped, 254, false)

    local buffers = {}

    CreateThread(function()
        while DoesEntityExist(ped) do
            Wait(0)

            local worldVector, normalVector = GetWorldCoordFromScreenCoord(0.65, 0.65)
            local buffer = worldVector + normalVector * 4.0
            local camRot = GetGameplayCamRot(2)

            buffers[#buffers + 1] = buffer

            if #buffers > 5 then
                buffers = Utils.filterTable(buffers, function(_, index)
                    return index ~= 1
                end)
            end

            local previewCoords = vec3(0.0, 0.0, 0.0)

            for i = 1, #buffers do
                previewCoords = previewCoords + buffers[i]
            end

            previewCoords = previewCoords / #buffers

            SetEntityCoords(ped, previewCoords.x, previewCoords.y, previewCoords.z)
            SetEntityRotation(ped, camRot.x * -1, 0.0, camRot.z + 180.0, 2, false)
        end
    end)

    return ped
end

---Preview an emote
---@param data table
function preview.showEmote(data)
    if PlayerState.isLimited then return end
    if data.NSFW and Config.enableNSFWEmotes == 'limited' and not PlayerState.allowNSFWEmotes then
        Utils.notify('error', locale('nsfw_limited'))
        return
    end

    preview.id = preview.id + 1
    local previewId = preview.id
    preview.finish()

    local dictionaryName, animationName = animation.pick(data)
    if not animation.request(dictionaryName) then
        if previewId == preview.id then Utils.notify('error', locale('not_valid_emote')) end
        return
    end

    if previewId ~= preview.id then
        RemoveAnimDict(dictionaryName)
        return
    end

    local previewModel
    if data.PedTypes and #data.PedTypes > 0 then
        local allowed = pedTypes[data.PedTypes[math.random(#data.PedTypes)]]
        if allowed and #allowed > 0 then previewModel = allowed[math.random(#allowed)] end
    end

    local ok, ped = pcall(preview.createPreviewPed, previewModel)
    if not ok or not ped or ped == 0 or previewId ~= preview.id then
        if ok and ped and ped ~= 0 then DeleteEntity(ped) end
        RemoveAnimDict(dictionaryName)
        return
    end
    preview.ped = ped
    local duration, movementFlag = nil, 0

    local options = data.Options

    if options then
        duration = options.Duration

        if options.Delay then Wait(options.Delay) end
        if previewId ~= preview.id then
            RemoveAnimDict(dictionaryName)
            return
        end
        if options.Flags then
            movementFlag = options.Flags.Stuck and 50 or options.Flags.Move and 51 or options.Flags.Loop and 1 or movementFlag
        end

        if options.Props then
            for i = 1, #options.Props do
                local prop = options.Props[i]
                local previewProp = {
                    hash = joaat(prop.Name),
                    bone = prop.Bone,
                    placement = prop.Placement,
                    variant = prop.Variant,
                    hasPtfx = (options and options.Ptfx and options.Ptfx.AttachToProp)
                }

                local requested, model = pcall(pr_lib.requestModel, previewProp.hash)
                if not requested or not model or previewId ~= preview.id then
                    if requested and model then SetModelAsNoLongerNeeded(previewProp.hash) end
                    RemoveAnimDict(dictionaryName)
                    if previewId == preview.id then preview.finish() end
                    return
                end
                local previewCoords = GetEntityCoords(ped)
                local object = CreateObject(previewProp.hash, previewCoords.x, previewCoords.y, previewCoords.z, false, false, false)
                SetEntityCollision(object, false, true)
                AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, previewProp.bone), previewProp.placement[1].x, previewProp.placement[1].y, previewProp.placement[1].z, previewProp.placement[2].x, previewProp.placement[2].y, previewProp.placement[2].z, true, true, false, true, 1, true)
                SetEntityAlpha(object, 254, false)
                SetModelAsNoLongerNeeded(previewProp.hash)

                preview.props[i] = {
                    entity = object,
                    hasPtfx = previewProp.hasPtfx
                }
            end
        end
    end

    TaskPlayAnim(ped, dictionaryName, animationName, 2.0, 2.0, duration or -1, movementFlag, 0, false, false, false)
    RemoveAnimDict(dictionaryName)

    local secondary = options and options.SecondaryEmote
    if secondary and animation.request(secondary.Dictionary, 1000) then
        if previewId == preview.id then
            TaskPlayAnim(ped, secondary.Dictionary, secondary.Animation, 2.0, 2.0, secondary.Duration or -1, 51, 0, false, false, false)
        end
        RemoveAnimDict(secondary.Dictionary)
    end

    Wait(5000)

    if previewId == preview.id then
        preview.finish()
    end
end

return preview
