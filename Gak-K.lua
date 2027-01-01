-- Gakuran-K  |  Matcha auto parry, lock, and overlay
-- Track walk: head = Animator+0x940, node = read(head), track = read(node+0x10), next = read(node)
-- AnimationId = string at pointer Animation+0xa8
-- Unload button on the menu or _G.GakuranKStop() stops. Insert toggles the menu. X locks a target.
-- Parry presses F. Auto parry toggle is = / +. Click Rebind on the Misc tab to change it.
-- Autoparry only reacts within 10 studs. Locked mode only reacts to the locked target.

local function svc(name)
    local ok, s = pcall(function() return game:GetService(name) end)
    if ok and s then return s end
    return game[name]
end

local Players = svc("Players")
if not Players or not Players.LocalPlayer then
    print("[Gakuran-K] waiting for the game to finish loading")
    task.spawn(function()
        local t0 = os.clock()
        while os.clock() - t0 < 30 do
            local p = svc("Players")
            if p and p.LocalPlayer then
                local src = readfile and readfile("Gakuran-K.lua")
                local fn = src and loadstring(src)
                if fn then
                    pcall(fn)
                else
                    warn("[Gakuran-K] reload failed after wait")
                end
                return
            end
            task.wait(0.25)
        end
        warn("[Gakuran-K] game is not loaded. Join Gakuran, then run the script again.")
    end)
    return
end

local HttpService = svc("HttpService")
local RunService  = svc("RunService")
local LocalPlayer = Players.LocalPlayer
local UIS         = svc("UserInputService")

if type(_G.GakuranKStop) == "function" then pcall(_G.GakuranKStop) end
if type(_G.gakukStop) == "function" then pcall(_G.gakukStop) end
if _G.__INSUI_PROBE and _G.__INSUI_PROBE.Destroy then
    pcall(function() _G.__INSUI_PROBE:Destroy() end)
    _G.__INSUI_PROBE = nil
end
if _G.__WabiSabi and _G.__WabiSabi.Destroy then
    pcall(function() _G.__WabiSabi:Destroy() end)
    _G.__WabiSabi = nil
end
if _G.WabiSabi and _G.WabiSabi.Destroy then
    pcall(function() _G.WabiSabi:Destroy() end)
end

local O = {
    animator_active = 0x940,
    track_anim = 0xa0, track_tp = 0xc0, track_speed = 0xbc, track_playing = 0xa68,
    anim_id = 0xa8,
}

do
    local ok, src = pcall(function()
        for _, url in ipairs({
            "https://raw.githubusercontent.com/shitpasteairoblox/DeepFishingChudGPTScript/refs/heads/main/Offsets%20(1).json",
            "https://raw.githubusercontent.com/shitpasteairoblox/DeepFishingChudGPTScript/refs/heads/main/Offsets.json",
        }) do
            local ok2, data = pcall(function()
                local d = HttpService:JSONDecode(game:HttpGet(url))
                return d.Offsets or d
            end)
            if ok2 and type(data) == "table" and next(data) then
                return data
            end
        end
    end)
    if ok and type(src) == "table" then
        local function g(...)
            local t = src
            for _, k in ipairs({...}) do
                t = type(t) == "table" and t[k] or nil
            end
            return t
        end
        O.anim_id         = g("Misc", "AnimationId") or O.anim_id
        O.animator_active = g("Animator", "ActiveAnimations") or O.animator_active
        O.track_tp        = g("AnimationTrack", "TimePosition") or O.track_tp
        O.track_speed     = g("AnimationTrack", "Speed") or O.track_speed
        O.track_playing   = g("AnimationTrack", "IsPlaying") or O.track_playing
        O.track_anim      = g("AnimationTrack", "Animation") or O.track_anim
    end
end

local CFG = {
    parry_enabled = true,
    parry_key = 70,
    parry_toggle_key = 61,
    parry_toggle_name = "= / +",
    key_file = "gakurank_keys.json",
    config_file = "gakurank_config.json",
    menu_snow = true,
    dodge_key = 81,
    heavy_key = 82,
    parry_range = 10,
    hold_time = 0.20,
    miss_chance = 0.00,
    facing_check = true,
    facing_dot = 0.10,
    release_m1 = true,
    auto_counter = false,
    counter_delay = 0.05,
    counter_styles = { Aikido = true, ["Wing Chun"] = true },
    lock_only = true, -- locked mode only reacts to the locked target
    lock_range = 80,
    esp_enabled = true,
    esp_names = true,
    esp_boxes = true,
    esp_health = true,
    esp_m2 = true,
    esp_max_dist = 120,
    auto_tune = true,
    auto_dodge = true,
    tune_file = "gakurank_tune.json",
}

local KEY_NAMES = {
    [8] = "Backspace", [9] = "Tab", [13] = "Enter", [19] = "Pause",
    [27] = "Esc", [32] = "Space", [39] = "'", [44] = ",", [45] = "-", [46] = ".", [47] = "/",
    [48] = "0", [49] = "1", [50] = "2", [51] = "3", [52] = "4",
    [53] = "5", [54] = "6", [55] = "7", [56] = "8", [57] = "9",
    [43] = "+", [59] = ";", [61] = "=", [270] = "Keypad+",
    [91] = "[", [92] = "\\", [93] = "]", [96] = "`",
    [127] = "Delete", [277] = "Insert", [278] = "Home", [279] = "End",
    [280] = "PageUp", [281] = "PageDown",
    [282] = "F1", [283] = "F2", [284] = "F3", [285] = "F4", [286] = "F5",
    [287] = "F6", [288] = "F7", [289] = "F8", [290] = "F9", [291] = "F10",
    [292] = "F11", [293] = "F12",
    [303] = "RightShift", [304] = "LeftShift", [305] = "RightCtrl", [306] = "LeftCtrl",
    [307] = "RightAlt", [308] = "LeftAlt",
}
for i = 65, 90 do
    KEY_NAMES[i] = string.char(i)
end
for i = 97, 122 do
    KEY_NAMES[i] = string.upper(string.char(i))
end
-- Current Matcha/gakuk binds used F6=285. Keep that default even if Roblox F-key numbers differ.
KEY_NAMES[285] = KEY_NAMES[285] or "F6"
if KEY_NAMES[285] == "F4" then
    KEY_NAMES[285] = "F6"
    KEY_NAMES[286] = "F7"
    KEY_NAMES[289] = "F8"
end

local NAME_TO_KEY = {}
for code, name in pairs(KEY_NAMES) do
    NAME_TO_KEY[string.lower(name)] = code
end
for i = 65, 90 do
    NAME_TO_KEY[string.lower(string.char(i))] = i
end
NAME_TO_KEY.f6 = 285
NAME_TO_KEY.f7 = 286
NAME_TO_KEY.f8 = 289

local function key_name(code)
    return KEY_NAMES[code] or ("Key " .. tostring(code))
end

local function name_to_key(name)
    if type(name) == "number" then return name end
    if type(name) ~= "string" or name == "" then return nil end
    local low = string.lower(name):gsub("%s+", "")
    if NAME_TO_KEY[low] then return NAME_TO_KEY[low] end
    if #low == 1 then return string.byte(string.upper(low)) end
    local n = tonumber(low)
    return n
end

local function save_config()
    local payload = HttpService:JSONEncode({
        parry_toggle_key = CFG.parry_toggle_key,
        parry_toggle_name = CFG.parry_toggle_name,
        parry_enabled = CFG.parry_enabled,
        facing_check = CFG.facing_check,
        release_m1 = CFG.release_m1,
        auto_tune = CFG.auto_tune,
        auto_dodge = CFG.auto_dodge,
        esp_enabled = CFG.esp_enabled,
        esp_names = CFG.esp_names,
        esp_boxes = CFG.esp_boxes,
        esp_health = CFG.esp_health,
        esp_m2 = CFG.esp_m2,
        menu_snow = CFG.menu_snow,
    })
    pcall(writefile, CFG.config_file, payload)
    pcall(writefile, CFG.key_file, payload)
end

local function save_keys()
    save_config()
end

local function apply_saved_config(data)
    if type(data) ~= "table" then return end
    local code = tonumber(data.parry_toggle_key) or name_to_key(data.parry_toggle_name)
    if code then
        CFG.parry_toggle_key = code
        CFG.parry_toggle_name = data.parry_toggle_name or key_name(code)
    end
    if data.parry_enabled ~= nil then CFG.parry_enabled = data.parry_enabled == true end
    if data.facing_check ~= nil then CFG.facing_check = data.facing_check == true end
    if data.release_m1 ~= nil then CFG.release_m1 = data.release_m1 == true end
    if data.auto_tune ~= nil then CFG.auto_tune = data.auto_tune == true end
    if data.auto_dodge ~= nil then CFG.auto_dodge = data.auto_dodge == true end
    if data.esp_enabled ~= nil then CFG.esp_enabled = data.esp_enabled == true end
    if data.esp_names ~= nil then CFG.esp_names = data.esp_names == true end
    if data.esp_boxes ~= nil then CFG.esp_boxes = data.esp_boxes == true end
    if data.esp_health ~= nil then CFG.esp_health = data.esp_health == true end
    if data.esp_m2 ~= nil then CFG.esp_m2 = data.esp_m2 == true end
    if data.menu_snow ~= nil then CFG.menu_snow = data.menu_snow == true end
end

if isfile and isfile(CFG.key_file) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CFG.key_file)) end)
    if ok then apply_saved_config(data) end
end
if isfile and isfile(CFG.config_file) then
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CFG.config_file)) end)
    if ok then apply_saved_config(data) end
end
-- Default auto parry toggle is = / +. Migrate old F6 / accidental 0 binds.
if CFG.parry_toggle_key == 0 or CFG.parry_toggle_key == 48 or CFG.parry_toggle_key == 285 then
    CFG.parry_toggle_key = 61
    CFG.parry_toggle_name = "= / +"
    save_keys()
end
if CFG.parry_toggle_key == 61 or CFG.parry_toggle_key == 43 or CFG.parry_toggle_key == 270 then
    CFG.parry_toggle_name = "= / +"
end

local binding_parry_toggle = false
local hud_dirty = true

local function set_parry_enabled(on)
    CFG.parry_enabled = on == true
    hud_dirty = true
end

local function apply_parry_toggle_key(code, name)
    code = tonumber(code)
    if not code then return false end
    if code == 277 or code == 289 or code == 0x2D or code == 0x77 or code == 119 then
        if notify then notify("Gakuran-K", "Insert and F8 stay reserved", 3) end
        return false
    end
    if code == 187 or code == 107 then
        code = 61
    end
    CFG.parry_toggle_key = code
    CFG.parry_toggle_name = key_name(code)
    if name and tostring(name) ~= "" and not string.find(tostring(name), "^Key ") then
        local pretty = tostring(name)
        if #pretty == 1 then pretty = string.upper(pretty) end
        if pretty ~= "" then CFG.parry_toggle_name = pretty end
    end
    if code == 61 or code == 43 or code == 270 or code == 187 or code == 107 then CFG.parry_toggle_name = "= / +" end
    if code == 285 then CFG.parry_toggle_name = "F6" end
    if code == 286 then CFG.parry_toggle_name = "F7" end
    save_keys()
    hud_dirty = true
    if notify then notify("Gakuran-K", "Auto parry toggle: " .. CFG.parry_toggle_name, 3) end
    print("[Gakuran-K] auto parry toggle = " .. CFG.parry_toggle_name .. " (" .. tostring(code) .. ")")
    return true
end


local O_ANIMS = {}
local function reg(style, id, name, rt, extra)
    O_ANIMS[id] = { Style = style, DisplayName = name, ReactionTime = rt }
    if extra then
        for k, v in pairs(extra) do
            O_ANIMS[id][k] = v
        end
    end
end
local function reg_all(style, entries, rt)
    for _, e in ipairs(entries) do
        reg(style, "rbxassetid://" .. e[1], e[2], e[3] or rt, e[4])
    end
end

reg_all("Karate", {
    { "136346659171696", "1stM1", 0.15 }, { "137514920199894", "2ndM1", 0.15 },
    { "72779501873271", "3rdM1", 0.15 }, { "127487637547915", "4thM1", 0.15 },
    { "116278224437295", "M2", 0.30, { Heavy = true } },
    { "84606073717547", "M2", 0.30, { Heavy = true } },
})
reg_all("Ali", {
    { "103211517133243", "1stM1", 0.12 }, { "88548871262625", "2ndM1", 0.17 },
    { "104356393941647", "3rdM1", 0.21 }, { "109925400698635", "4thM1", 0.11 },
    { "92831721340116", "M2", 0.30, { Heavy = true } },
    { "81488798354194", "M2Right", 0.30, { Heavy = true } },
    { "94098254966365", "M2", 0.22, { Heavy = true } },
})
reg_all("Basic", {
    { "100661797632126", "1stM1", 0.14 }, { "117315538657801", "2ndM1", 0.14 },
    { "83771012317903", "3rdM1", 0.14 }, { "129031831390386", "4thM1", 0.14 },
    { "80331331149375", "M2", 0.30, { Heavy = true } },
    { "89752409587909", "M2", 0.30, { Heavy = true } },
})
reg_all("Wrestling", {
    { "124808151650835", "1stM1", 0.15 }, { "79996486219181", "2ndM1", 0.15 },
    { "115207134396914", "3rdM1", 0.15 }, { "74020075116139", "4thM1", 0.15 },
    { "91419261625463", "M2", 0.16, { Heavy = true, ParryTime = 0.42 } },
    { "83352556099235", "M2", 0.16, { Heavy = true, ParryTime = 0.42 } },
})
reg_all("Muay Thai", {
    { "110917888708142", "1stM1", 0.10, { ParryTime = 0.08 } },
    { "136830198456192", "2ndM1", 0.10, { ParryTime = 0.08 } },
    { "103717575086418", "3rdM1", 0.10, { ParryTime = 0.08 } },
    { "90445272780399", "4thM1", 0.10, { ParryTime = 0.08 } },
    { "137299369381761", "M2", 0.30, { Heavy = true } },
    { "124394929276448", "M2", 0.30, { Heavy = true } },
})
reg_all("Boxing", {
    { "132913269853139", "1stM1", 0.17 }, { "76033376851583", "2ndM1", 0.17 },
    { "126463147281440", "3rdM1", 0.17 }, { "75666664304014", "4thM1", 0.17 },
    { "128921678079615", "M2", 0.30, { Heavy = true, ParryFunction = "boxing_m2" } },
    { "105797842508593", "M2", 0.30, { Heavy = true, ParryFunction = "boxing_m2" } },
})
reg_all("Hakari", {
    { "82855179231529", "MomentumM2", 0.15, { Heavy = true } },
    { "123215666398014", "1stM1", 0.15 }, { "100249628136368", "2ndM1", 0.17 },
    { "101160496635774", "3rdM1", 0.15 }, { "76458394174684", "4thM1", 0.21 },
    { "78127273702521", "M2", 0.19, { Heavy = true } },
    { "126612786608030", "1stM1", 0.10 }, { "113719263885794", "2ndM1", 0.10 },
    { "136305578634960", "3rdM1", 0.10 }, { "89039586375625", "4thM1", 0.10 },
    { "101619248052969", "M2", 0.10, { Heavy = true } },
    { "137954350192006", "MomentumM2", 0.15, { Heavy = true } },
    { "82076026376495", "M2", 0.19, { Heavy = true } },
})
reg_all("Capoeira", {
    { "91953931348325", "1stM1", 0.15 }, { "71582570861439", "1stM1", 0.15 },
    { "127465095270110", "2ndM1", 0.22 }, { "91757066701454", "2ndM1", 0.22 },
    { "79017113400162", "3rdM1", 0.16 }, { "114440706066705", "3rdM1", 0.16 },
    { "98872276178039", "4thM1", 0.16 }, { "99380833762687", "4thM1", 0.16 },
    { "74499278694296", "M2", 0.22, { Heavy = true } },
    { "118222870697008", "M2", 0.22, { Heavy = true } },
    { "101740002500802", "M2", 0.22, { Heavy = true } },
})
reg_all("Slugger", {
    { "78852386182257", "1stM1", 0.24 }, { "89706363973188", "2ndM1", 0.22 },
    { "127941398150401", "3rdM1", 0.22 }, { "97696355281722", "4thM1", 0.19 },
    { "86882821333237", "M2", 0.65, { Heavy = true } },
    { "106556117632916", "M2", 0.30, { Heavy = true } },
})
reg_all("Striker", {
    { "79224782278508", "1stM1", 0.10 }, { "74337052553355", "2ndM1", 0.10 },
    { "121264916189386", "3rdM1", 0.10 }, { "125556631043249", "4thM1", 0.10 },
    { "84849479349093", "4thM1", 0.10 }, { "128600830397859", "M2", 0.10, { Heavy = true } },
    { "132840225082238", "1stM1", 0.10 }, { "88761422474765", "2ndM1", 0.10 },
    { "98462236639320", "3rdM1", 0.10 }, { "122451562066756", "4thM1", 0.10 },
    { "140081617992374", "M2", 0.10, { Heavy = true } },
})
reg_all("Kure", {
    { "89598700542051", "1stM1", 0.16 }, { "84100769626105", "2ndM1", 0.16 },
    { "75725487794798", "3rdM1", 0.16 }, { "103586798765773", "4thM1", 0.16 },
    { "128246407698779", "M2", 0.10, { Heavy = true } },
    { "124941748009014", "M2", 0.10, { Heavy = true } },
})
reg_all("Lethwei", {
    { "126845586831338", "1stM1", 0.10 }, { "111506889308405", "2ndM1", 0.10 },
    { "93862547414782", "3rdM1", 0.10 }, { "81747456615347", "4thM1", 0.10 },
    { "98256190530845", "M2", 0.10, { Heavy = true } },
    { "116166206535235", "1stM1", 0.10 }, { "117697068286333", "2ndM1", 0.10 },
    { "119086594388448", "3rdM1", 0.10 }, { "139236183668690", "4thM1", 0.10 },
    { "111461245643580", "M2", 0.10, { Heavy = true } },
    { "100495393065612", "M2", 0.10, { Heavy = true } },
    { "98093690066880", "M2", 0.10, { Heavy = true } },
})
reg_all("Mishima", {
    { "122564675454774", "1stM1", 0.10 }, { "103143860489962", "1stM1", 0.10 },
    { "124288660244802", "2ndM1", 0.10 }, { "110185869183678", "2ndM1", 0.10 },
    { "116344736444569", "3rdM1", 0.10 }, { "109354190051977", "4thM1", 0.10 },
    { "113531813891302", "M2", 0.10, { Heavy = true } },
    { "74738813182005", "M2", 0.10, { Heavy = true } },
})
reg_all("Jin", {
    { "89404705737555", "1stM1", 0.16, { ParryTime = 0.26 } }, { "126407816250012", "2ndM1", 0.34, { ParryTime = 0.26 } },
    { "111599179234006", "3rdM1", 0.16, { ParryTime = 0.26 } }, { "115508221180588", "4thM1", 0.36, { ParryTime = 0.26 } },
    { "90986005545750", "M2", 0.10, { Heavy = true } },
    { "85984892267786", "M2", 0.10, { Heavy = true } },
})
reg_all("Dragon", {
    { "90632031214738", "1stM1", 0.10 }, { "129870265426519", "2ndM1", 0.10 },
    { "103119271372106", "3rdM1", 0.10 }, { "81350056849630", "4thM1", 0.10 },
    { "101059515516534", "M2", 0.10, { Heavy = true } },
    { "83293444964126", "M2", 0.10, { Heavy = true } },
})
reg_all("Perfect Copy", {
    { "89266206062347", "1stM1", 0.10 }, { "118618177788645", "2ndM1", 0.10 },
    { "92563642848078", "3rdM1", 0.10 }, { "129685126037621", "4thM1", 0.10 },
    { "84779382426562", "M2", 0.10, { Heavy = true } },
    { "78435737457559", "4thM1", 0.10 },
    { "72995999845327", "M2", 0.10, { Heavy = true } },
    { "126447278457028", "M2", 0.10, { Heavy = true } },
})
reg_all("Aikido", {
    { "101667835774312", "1stM1", 0.10 }, { "72100016327641", "2ndM1", 0.10 },
    { "86622096544948", "3rdM1", 0.10 }, { "116579071175823", "4thM1", 0.10 },
    { "113723231962801", "M2", 0.10, { Heavy = true, Counter = true } },
    { "106493533768156", "M2", 0.10, { Heavy = true, Counter = true } },
})
reg_all("Taijutsu", {
    { "112772003891760", "1stM1", 0.10 }, { "120968355159054", "2ndM1", 0.10 },
    { "134363734889174", "3rdM1", 0.10 }, { "140439623648569", "4thM1", 0.10 },
    { "70666956463595", "M2", 0.10, { Heavy = true } },
    { "71686229929747", "M2", 0.10, { Heavy = true } },
})
reg_all("Giovanna", {
    { "135716459366783", "1stM1", 0.10 }, { "128178940723536", "2ndM1", 0.10 },
    { "133339208745195", "3rdM1", 0.10 }, { "117772381560003", "3rdM1", 0.10 },
    { "129619149164145", "4thM1", 0.10 }, { "84500842912133", "M2", 0.10, { Heavy = true } },
})
reg_all("Hikaken", {
    { "109471728828625", "1stM1", 0.10 }, { "92152402802393", "2ndM1", 0.10 },
    { "139736320509560", "3rdM1", 0.10 }, { "80033824766939", "4thM1", 0.10 },
    { "94916233438251", "M2", 0.10, { Heavy = true } },
    { "140100437260475", "M2", 0.10, { Heavy = true } },
})
reg_all("Wing Chun", {
    { "135699957281468", "4thM1", 0.52 }, { "125237241325107", "M2", 0.06, { Heavy = true, Counter = true } },
    { "91164591354105", "M2", 0.06, { Heavy = true, Counter = true } },
    { "94976161225956", "1stM1", 0.16 }, { "130903067566077", "2ndM1", 0.16 },
    { "139503477666199", "3rdM1", 0.16 },
})
reg_all("Kyokushin", {
    { "123745954146403", "1stM1", 0.15 }, { "139691512657916", "2ndM1", 0.15 },
    { "114512282674579", "3rdM1", 0.20 }, { "130425467895214", "4thM1", 0.15 },
    { "80822959210741", "M2", 0.30, { Heavy = true } },
    { "101656083560350", "M2", 0.30, { Heavy = true } },
})
reg_all("CQC", {
    { "123745954146403", "1stM1", 0.10 },
    { "80051878176163", "1stM1", 0.12 }, { "112809686330315", "2ndM1", 0.12 },
    { "96690751054332", "3rdM1", 0.12 }, { "75394567475187", "4thM1", 0.12 },
    { "136636440521127", "M2", 0.12, { Heavy = true } },
})
reg_all("Jason", {
    { "82283056520077", "1stM1", 0.10 }, { "75200474410240", "2ndM1", 0.10 },
    { "123296684889576", "3rdM1", 0.10 }, { "135722461405541", "4thM1", 0.10 },
    { "84522026560534", "M2", 0.30, { Heavy = true } },
})
reg_all("Scarecrow", {
    { "139246007357357", "1stM1", 0.10 }, { "117642625192689", "2ndM1", 0.10 },
    { "95983866404215", "3rdM1", 0.10 }, { "128821858025718", "4thM1", 0.10 },
    { "123471654597927", "M2", 0.10, { Heavy = true } },
})
reg_all("Judo", {
    { "106243816164832", "1stM1", 0.10 }, { "115619549387590", "2ndM1", 0.10 },
    { "140259392794614", "3rdM1", 0.10 }, { "79217985977704", "4thM1", 0.10 },
    { "104832274278349", "M2", 0.10, { Heavy = true } },
})
reg_all("Savate", {
    { "94279787059258", "1stM1", 0.10 }, { "120379129794630", "2ndM1", 0.10 },
    { "138344861618456", "3rdM1", 0.10 }, { "90880050593124", "4thM1", 0.10 },
    { "71010390285245", "M2", 0.12, { Heavy = true } },
})
reg_all("Sanda", {
    { "74417314120912", "1stM1", 0.12 }, { "94135673610039", "2ndM1", 0.12 },
    { "108347857436973", "3rdM1", 0.12 }, { "114644752571053", "4thM1", 0.12 },
    { "77631049095693", "M2", 0.14, { Heavy = true } },
})
reg_all("JKD", {
    { "99401220920830", "1stM1", 0.12 }, { "131932319635050", "2ndM1", 0.12 },
    { "73462278472605", "3rdM1", 0.12 }, { "120833626355658", "4thM1", 0.12 },
    { "111338110567801", "M2", 0.14, { Heavy = true } },
})
reg_all("Niko", {
    { "77564064226379", "1stM1", 0.12 }, { "121016588958184", "2ndM1", 0.12 },
    { "139882561368131", "3rdM1", 0.12 }, { "86260706127646", "4thM1", 0.12 },
    { "106590751849269", "M2", 0.14, { Heavy = true } },
    { "84076430497473", "M2", 0.16, { Heavy = true } },
})
reg_all("Taekwondo", {
    { "110426908435012", "1stM1", 0.12 }, { "127510427843488", "2ndM1", 0.12 },
    { "114488544822098", "3rdM1", 0.12 }, { "81612363053071", "4thM1", 0.12 },
    { "139008725129787", "M2", 0.14, { Heavy = true } },
    { "82775414968342", "M2", 0.14, { Heavy = true } },
})
reg_all("Ryu", {
    { "89749221319778", "1stM1", 0.12 }, { "112331620334430", "2ndM1", 0.12 },
    { "81373523550212", "3rdM1", 0.12 }, { "140443516062692", "4thM1", 0.12 },
    { "107752287503360", "M2", 0.16, { Heavy = true } },
    { "95602173831106", "M2", 0.16, { Heavy = true } },
})
reg_all("Systema", {
    { "76045135315166", "1stM1", 0.12 }, { "83610050585769", "2ndM1", 0.12 },
    { "109017842170619", "3rdM1", 0.12 }, { "93070056502857", "4thM1", 0.12 },
    { "108186708485538", "M2", 0.16, { Heavy = true } },
})
reg_all("Bajiquan", {
    { "74986463267195", "1stM1", 0.12 }, { "134201967347102", "2ndM1", 0.12 },
    { "115088144954152", "3rdM1", 0.12 }, { "135899219350885", "4thM1", 0.12 },
    { "82317237873537", "M2", 0.14, { Heavy = true } },
})
reg_all("Dirty", {
    { "103700478141240", "1stM1", 0.12 }, { "118510042293256", "2ndM1", 0.12 },
    { "118794394917713", "3rdM1", 0.12 }, { "111738607113831", "4thM1", 0.12 },
    { "115667964172376", "M2", 0.14, { Heavy = true } },
})
reg_all("Senbonzakura", {
    { "126358896579477", "1stM1", 0.12 }, { "127267155580119", "2ndM1", 0.12 },
    { "91120009064764", "3rdM1", 0.12 }, { "93473540765727", "4thM1", 0.12 },
})
reg_all("Kickboxing", {
    { "127679697578124", "1stM1", 0.12 }, { "111648334200984", "2ndM1", 0.12 },
    { "109134308246065", "3rdM1", 0.12 }, { "123237866254734", "4thM1", 0.12 },
    { "119415047601579", "M2", 0.14, { Heavy = true } },
})
reg_all("Basic", {
    { "92684985820425", "1stM1", 0.14 }, { "83834151731370", "2ndM1", 0.14 },
    { "113414974237155", "3rdM1", 0.14 }, { "78072833143241", "4thM1", 0.14 },
    { "136127524776809", "M2", 0.30, { Heavy = true } },
})
-- Live Christmas / new styles from ReplicatedStorage.Animations.Combat
reg_all("Grinch", {
    { "134493814230697", "1stM1", 0.12 }, { "126672843191203", "2ndM1", 0.12 },
    { "104672356535202", "3rdM1", 0.12 }, { "129220257219808", "4thM1", 0.12 },
    { "73192501040513", "M2", 0.30, { Heavy = true } },
})
reg_all("Santa", {
    { "130997679035130", "1stM1", 0.12 }, { "102356687785257", "2ndM1", 0.12 },
    { "118459694691044", "3rdM1", 0.12 }, { "84912369544063", "4thM1", 0.12 },
    { "107739650756952", "M2", 0.30, { Heavy = true } },
})
reg_all("Hyoga", {
    { "139206768214496", "1stM1", 0.12 }, { "129020734841822", "2ndM1", 0.12 },
    { "138116754294271", "3rdM1", 0.12 }, { "114411300017160", "4thM1", 0.12 },
    { "133838614198966", "M2", 0.30, { Heavy = true } },
})
reg_all("Saiyan God", {
    { "91904955388896", "1stM1", 0.12 }, { "99517847962402", "2ndM1", 0.12 },
    { "117601578615127", "3rdM1", 0.12 }, { "112197776931233", "4thM1", 0.12 },
    { "93493780274258", "M2", 0.30, { Heavy = true } },
})
reg_all("Vergil", {
    { "93377889533701", "1stM1", 0.12 }, { "92604904366396", "2ndM1", 0.12 },
    { "82937874691127", "3rdM1", 0.12 }, { "112296659230766", "4thM1", 0.12 },
    { "99132693439505", "M2", 0.30, { Heavy = true } },
})
reg_all("CopyCat", {
    { "84055640813946", "1stM1", 0.12 }, { "95173956739250", "2ndM1", 0.12 },
    { "70530995058811", "3rdM1", 0.12 }, { "82940625976948", "4thM1", 0.12 },
    { "134804100456499", "M2", 0.30, { Heavy = true } },
})
-- Live folder IDs that did not match the older dump
reg_all("Hakari Other", {
    { "117925051452801", "1stM1", 0.12 }, { "122040023429227", "2ndM1", 0.12 },
    { "126306184412990", "3rdM1", 0.12 }, { "85805632651129", "4thM1", 0.12 },
    { "106589382211868", "MomentumM2", 0.15, { Heavy = true } },
    { "127394334888645", "M2", 0.19, { Heavy = true } },
})
reg_all("Judo", {
    { "131676325229431", "1stM1", 0.12 }, { "102601773653434", "2ndM1", 0.12 },
    { "107243109261247", "3rdM1", 0.12 }, { "140395542309510", "4thM1", 0.12 },
    { "105631504597837", "M2", 0.14, { Heavy = true } },
})
reg_all("Taekwondo", {
    { "127162724647231", "1stM1", 0.12 }, { "74741725976396", "2ndM1", 0.12 },
    { "120810373659991", "3rdM1", 0.12 }, { "88180036756573", "4thM1", 0.12 },
    { "116055164693814", "M2", 0.14, { Heavy = true } },
})
reg_all("Senbonzakura", {
    { "105229788987423", "M2", 0.14, { Heavy = true } },
})
reg_all("Kure", {
    { "83588777426626", "Crit", 0.16, { Heavy = true } },
})
reg_all("Kickboxing", {
    { "73880751005396", "M2", 0.14, { Heavy = true } },
})
reg_all("Awakened", {
    { "87893295833081", "AliM2Loop", 0.22, { Heavy = true } },
    { "74232243859810", "AliM2Full", 0.22, { Heavy = true } },
    { "74834652887624", "CQCM2", 0.14, { Heavy = true, ForceDodge = true } },
    { "113919630816370", "SystemaM2", 0.16, { Heavy = true } },
    { "139458993289546", "TaijutsuM2", 0.14, { Heavy = true } },
})
reg_all("Grapple", {
    { "123886678066843", "Attacker", 0.12 },
    { "127871355254284", "DirtyAttacker", 0.12 },
})
reg_all("Old Basic", {
    { "131902678621552", "1stM1", 0.14 }, { "108988070652996", "2ndM1", 0.14 },
    { "84092930802080", "3rdM1", 0.14 }, { "134565619158060", "4thM1", 0.14 },
    { "80149521981667", "M2", 0.30, { Heavy = true } },
})
reg_all("Old Boxing", {
    { "98496714314917", "1stM1", 0.17 }, { "120252561286566", "2ndM1", 0.17 },
    { "114464692977764", "3rdM1", 0.17 }, { "72269905619023", "4thM1", 0.17 },
    { "105266997424458", "M2", 0.30, { Heavy = true } },
})
reg_all("Old Bulky", {
    { "105888006247711", "1stM1", 0.15 }, { "102452037476179", "2ndM1", 0.15 },
    { "124645316807461", "3rdM1", 0.15 }, { "100782189781242", "4thM1", 0.15 },
    { "131749403865831", "M2", 0.30, { Heavy = true } },
})
reg_all("Old Hakari", {
    { "101860943119555", "1stM1", 0.15 }, { "109959537891550", "2ndM1", 0.17 },
    { "73581637544381", "3rdM1", 0.15 }, { "82435913983424", "4thM1", 0.21 },
    { "107257707590038", "M2", 0.19, { Heavy = true } },
})
reg_all("Old Karate", {
    { "101960772073787", "1stM1", 0.15 }, { "135682006014805", "2ndM1", 0.15 },
    { "91508475400034", "3rdM1", 0.15 }, { "105198695095753", "4thM1", 0.15 },
    { "105511076905952", "M2", 0.30, { Heavy = true } },
})
reg_all("Old Kure", {
    { "73821994854061", "1stM1", 0.16 }, { "133416659597791", "2ndM1", 0.16 },
    { "115285570982919", "3rdM1", 0.16 }, { "124840803989324", "4thM1", 0.16 },
    { "122707586206075", "M2", 0.14, { Heavy = true } },
})
reg_all("Old Wild", {
    { "118414683220423", "1stM1", 0.12 }, { "114456547090176", "2ndM1", 0.12 },
    { "124860596570601", "3rdM1", 0.12 }, { "90000271532614", "4thM1", 0.12 },
    { "138602350985912", "M2", 0.14, { Heavy = true } },
})
reg_all("Old Wing Chun", {
    { "88670483968926", "1stM1", 0.16 }, { "75015421983991", "2ndM1", 0.16 },
    { "79302395807412", "3rdM1", 0.16 }, { "111812786926051", "4thM1", 0.52 },
    { "118404411940213", "M2", 0.06, { Heavy = true, Counter = true } },
})

local function lookup(id)
    if not id then return nil end
    local hit = O_ANIMS[id] or O_ANIMS["rbxassetid://" .. tostring(id)] or O_ANIMS[tostring(id)]
    if hit then return hit end
    local num = string.match(tostring(id), "%d+")
    if num then
        return O_ANIMS["rbxassetid://" .. num] or O_ANIMS[num]
    end
    return nil
end

local function mr(t, a)
    if type(a) ~= "number" or a < 0x10000 then return nil end
    local ok, v = pcall(memory_read, t, a)
    return ok and v or nil
end
local function q(a) return mr("uintptr_t", a) end
local function fl(a) return mr("float", a) end
local function by(a) return mr("byte", a) end
local function st(a) return mr("string", a) end
local function valid(p) return type(p) == "number" and p > 0x10000 and p < 0x7FFFFFFFFFFF end

local function anim_digits(inst)
    if not inst or not inst.Address then return nil end
    local idPtr = q(inst.Address + 0xa8)
    local id = valid(idPtr) and st(idPtr) or nil
    return id and string.match(id, "%d+") or nil
end

local function heavy_anim_name(name)
    local n = string.lower(tostring(name or ""))
    if string.find(n, "ehit", 1, true) or string.find(n, "victim", 1, true) or string.find(n, "block", 1, true) then
        return false
    end
    if string.find(n, "miss", 1, true) or string.find(n, "success", 1, true) then
        return false
    end
    return string.find(n, "m2", 1, true) or string.find(n, "crit", 1, true)
end

local function m1_anim_name(name)
    local n = string.lower(tostring(name or ""))
    if string.find(n, "ehit", 1, true) or string.find(n, "victim", 1, true) or string.find(n, "block", 1, true) then
        return false
    end
    if string.find(n, "idle", 1, true) or string.find(n, "walk", 1, true) or string.find(n, "run", 1, true) then
        return false
    end
    return string.find(n, "m1", 1, true) ~= nil
end

local function scan_live_m2s()
    local roots = {}
    local rs = svc("ReplicatedStorage")
    local anims = rs and rs:FindFirstChild("Animations")
    if anims then
        roots[#roots + 1] = anims:FindFirstChild("Combat")
        roots[#roots + 1] = anims:FindFirstChild("Awakened")
        roots[#roots + 1] = anims:FindFirstChild("Reworks")
        roots[#roots + 1] = anims:FindFirstChild("BaseCombat")
    end
    local shared = rs and rs:FindFirstChild("Shared")
    local xmas = shared and shared:FindFirstChild("Christmas")
    local assets = xmas and xmas:FindFirstChild("XmasStyleAssets")
    local xanims = assets and assets:FindFirstChild("Animations")
    if xanims then
        roots[#roots + 1] = xanims
    end
    local added = 0
    for _, root in ipairs(roots) do
        if root then
            for _, folder in ipairs(root:GetChildren()) do
                for _, ch in ipairs(folder:GetChildren()) do
                    if ch.ClassName == "Animation" then
                        local id = anim_digits(ch)
                        if id and heavy_anim_name(ch.Name) then
                            if not lookup(id) then
                                reg(folder.Name, "rbxassetid://" .. id, "M2", 0.30, { Heavy = true })
                                added = added + 1
                            else
                                local info = lookup(id)
                                local label = info and string.lower(tostring(info.DisplayName or "")) or ""
                                if info and (info.Heavy or string.find(label, "m2", 1, true) or string.find(label, "crit", 1, true)) then
                                    info.Heavy = true
                                end
                            end
                        elseif id and m1_anim_name(ch.Name) and not lookup(id) then
                            local label = ch.Name
                            local rt = 0.12
                            if string.find(string.lower(label), "2nd", 1, true) or string.find(string.lower(label), "4th", 1, true) then
                                rt = 0.14
                            end
                            reg(folder.Name, "rbxassetid://" .. id, label, rt)
                            added = added + 1
                        end
                    end
                end
            end
        end
    end
    return added
end
local M2_SCANNED = scan_live_m2s()

-- Grab / CQC V2 crits ignore parry. Dodge these instead of holding F.
local FORCE_DODGE_IDS = {
    ["74834652887624"] = true, -- CQC V2 / awakened ring grab
    ["104832274278349"] = true, -- Judo M2
    ["105631504597837"] = true, -- Judo alt M2
    ["84779382426562"] = true, -- Perfect Copy M2
    ["72995999845327"] = true, -- Perfect Copy awakened M2
    ["84522026560534"] = true, -- Jason M2
    ["123471654597927"] = true, -- Scarecrow M2
}
local AWAKENED_DODGE_IDS = {
    ["74834652887624"] = true, -- CQC awakened M2
    ["124394929276448"] = true, -- Muay Thai awakened grab
    ["124941748009014"] = true, -- Kure awakened grab
    ["94098254966365"] = true, -- Ali awakened M2
    ["87893295833081"] = true, -- Ali awakened M2 loop
    ["74232243859810"] = true, -- Ali awakened M2 full
}
local FORCE_DODGE_STYLES = {
    judo = true, jason = true, scarecrow = true,
}
local GRINCH_M2 = "73192501040513"
local SANTA_M2 = "107739650756952"
local COAL_SPEED = 74
local SNOW_IMPACT = 0.70
local SNOW_RANGE = 9
local SNOW_CONE = 38
local SNOW_PACE = 1.1
local AWAKENED_DODGE_STYLES = {
    cqc = true, muaythai = true, kure = true, ali = true, perfectcopy = true,
}

local function anim_digits_id(id)
    return string.match(tostring(id or ""), "%d+")
end

local function is_awakened(character)
    local awk = character and character:GetAttribute("AwakenedStyle")
    return type(awk) == "string" and awk ~= ""
end

local function should_dodge(info, anim_id, character)
    if not CFG.auto_dodge then return false end
    local id = anim_digits_id(anim_id)
    if id and FORCE_DODGE_IDS[id] then return true end
    if id and AWAKENED_DODGE_IDS[id] and is_awakened(character) then return true end
    if not info or not info.Heavy then return false end
    local style = string.lower(tostring(info.Style or "")):gsub("[%s_%-]", "")
    if FORCE_DODGE_STYLES[style] then return true end
    if AWAKENED_DODGE_STYLES[style] and is_awakened(character) then return true end
    return false
end

local function get_animator(character)
    if not character or character.Address == 0 then return nil end
    local hum = character:FindFirstChild("Humanoid")
    if not hum then return nil end
    local anim = hum:FindFirstChild("Animator")
    return anim and anim.Address or nil
end

local anim_id_cache = {}
local anim_id_cache_at = 0
local function read_anim_id(track)
    local cached = anim_id_cache[track]
    if cached then return cached end
    local animPtr = q(track + O.track_anim)
    if not valid(animPtr) then return nil end
    local idPtr = q(animPtr + O.anim_id)
    local id = valid(idPtr) and st(idPtr) or nil
    if type(id) == "string" and string.match(id, "%d+") then
        anim_id_cache[track] = id
        return id
    end
    id = st(animPtr + O.anim_id)
    if type(id) == "string" and string.match(id, "%d+") then
        anim_id_cache[track] = id
        return id
    end
    return nil
end

local TRACK_BUF = {}
local TRACK_SEEN = {}
local function get_tracks(character, attacks_only)
    local aa = get_animator(character)
    if not aa then return TRACK_BUF, 0 end
    local head = q(aa + O.animator_active)
    if not valid(head) then return TRACK_BUF, 0 end
    local node = q(head)
    if not valid(node) or node == head then return TRACK_BUF, 0 end
    local n = 0
    for k in pairs(TRACK_SEEN) do TRACK_SEEN[k] = nil end
    while valid(node) and node ~= head and not TRACK_SEEN[node] and n < 50 do
        TRACK_SEEN[node] = true
        local track = q(node + 0x10)
        if valid(track) then
            local playing = by(track + O.track_playing)
            if playing == nil or playing ~= 0 then
                local id = read_anim_id(track)
                local info = id and lookup(id) or nil
                local aid = id and anim_digits_id(id)
                local grab = aid and (FORCE_DODGE_IDS[aid] or AWAKENED_DODGE_IDS[aid])
                if id and (not attacks_only or info or grab) then
                    n = n + 1
                    local row = TRACK_BUF[n]
                    if not row then
                        row = {}
                        TRACK_BUF[n] = row
                    end
                    row.Address = track
                    row.AnimationId = id
                    row.info = info
                    row.TimePosition = fl(track + O.track_tp) or 0
                    row.Speed = fl(track + O.track_speed) or 1
                end
            end
        end
        local nxt = q(node)
        if nxt == head then break end
        node = nxt
    end
    return TRACK_BUF, n
end

local running = true
local Stats = { parries = 0, hits = 0, misses = 0, counters = 0, seen = 0, dodges = 0 }
local last_event = "parry ready"
local drawings = {}
local connections = {}

local function keep(d)
    drawings[#drawings + 1] = d
    return d
end

local function press(k) return keypress(k) end
local function release(k) return keyrelease(k) end

local blocking = false
local block_until = 0
local block_gen = 0
local block_watch = false
local function BlockEnd(gen)
    if gen and gen ~= block_gen then return end
    if blocking then
        release(CFG.parry_key)
        blocking = false
    end
    block_until = 0
end
local last_block_press = 0
local function BlockStart(hold, cap, repress)
    hold = math.clamp(hold or CFG.hold_time, 0.12, cap or 0.34)
    if CFG.release_m1 then pcall(mouse1release) end
    local nowb = os.clock()
    local deadline = nowb + hold
    if deadline > block_until then
        block_until = deadline
    end
    -- A second track for the same swing must not release F and open a gap.
    if blocking and nowb - last_block_press < 0.08 then
        return
    end
    block_gen = block_gen + 1
    local gen = block_gen
    if repress and blocking then
        release(CFG.parry_key)
    end
    press(CFG.parry_key)
    last_block_press = nowb
    blocking = true
    if not block_watch then
        block_watch = true
        task.spawn(function()
            while running and blocking do
                local gen = block_gen
                local left = block_until - os.clock()
                if left <= 0 then
                    if gen == block_gen then
                        BlockEnd(gen)
                        break
                    end
                else
                    task.wait(left > 0.04 and 0.04 or left)
                end
            end
            block_watch = false
        end)
    end
end
local function HoldBlock(hold)
    hold = math.clamp(hold or 0.28, 0.12, 0.70)
    if CFG.release_m1 then pcall(mouse1release) end
    local deadline = os.clock() + hold
    if deadline > block_until then
        block_until = deadline
    end
    if not blocking then
        block_gen = block_gen + 1
        press(CFG.parry_key)
        blocking = true
    end
    if not block_watch then
        block_watch = true
        task.spawn(function()
            while running and blocking do
                local gen = block_gen
                local left = block_until - os.clock()
                if left <= 0 then
                    if gen == block_gen then
                        BlockEnd(gen)
                        break
                    end
                else
                    task.wait(left > 0.04 and 0.04 or left)
                end
            end
            block_watch = false
        end)
    end
end
local function Dodge()
    block_gen = block_gen + 1
    BlockEnd()
    press(CFG.dodge_key)
    release(CFG.dodge_key)
end
local last_dodge_at = 0
local function do_dodge(info)
    local me = LocalPlayer.Character
    if not me then
        local folder = workspace:FindFirstChild("Players")
        me = folder and folder:FindFirstChild(LocalPlayer.Name) or nil
    end
    local cd = me and me:GetAttribute("EvasiveCooldownRemaining")
    if type(cd) == "number" and cd > 0.05 then
        last_event = "dodge CD"
        print("[Gakuran-K] dodge CD")
        return
    end
    local now = os.clock()
    if now - last_dodge_at < 0.28 then return end
    last_dodge_at = now
    Dodge()
    Stats.dodges = (Stats.dodges or 0) + 1
    last_event = "DODGE " .. tostring(info and info.Style or "?") .. " " .. tostring(info and info.DisplayName or "crit")
    print("[Gakuran-K] " .. last_event)
end
local last_parry_tag, last_parry_at = "", 0
local function do_parry(info)
    if math.random() < CFG.miss_chance then
        Stats.misses = Stats.misses + 1
        last_event = "missed " .. info.Style .. " " .. info.DisplayName
        return
    end
    local tag = tostring(info.Style) .. "|" .. tostring(info.DisplayName)
    local nowp = os.clock()
    if tag == last_parry_tag and nowp - last_parry_at < 0.07 then
        return
    end
    last_parry_tag, last_parry_at = tag, nowp
    if info.Heavy then
        BlockStart(info.ParryTime or 0.32, 2.0, true)
    elseif info.ParryFunction == "boxing_m2" then
        task.spawn(function()
            task.wait(0.40)
            if running then BlockStart(0.27, 0.27, true) end
            task.wait(0.30)
            if running then Dodge() end
        end)
    else
        BlockStart(info.ParryTime or CFG.hold_time, 0.34, true)
    end
    Stats.parries = Stats.parries + 1
    last_event = "PARRY " .. info.Style .. " " .. info.DisplayName
    print("[Gakuran-K] " .. last_event)
end
local function do_counter(info)
    task.spawn(function()
        task.wait(CFG.counter_delay)
        if not running then return end
        press(CFG.heavy_key)
        release(CFG.heavy_key)
        Stats.counters = Stats.counters + 1
        last_event = "COUNTER " .. info.Style .. " " .. info.DisplayName
    end)
end

local Registry = {}
local nx = 0.018
local function qG(info, start)
    local ping = 0
    if type(GetPingValue) == "function" then
        local ok, p = pcall(GetPingValue)
        if ok and type(p) == "number" then ping = math.clamp(p / 1000, 0, 0.32) end
    end
    local rt = (info.ReactionTime or 0.10) - ping * 0.5
    if rt < 0.02 then rt = 0.02 end
    return start + rt, start + rt + (info.ParryTime or CFG.hold_time)
end
local function sx(addr, track, now, tp, info)
    local reg = Registry[addr]
    if not reg then
        local spd = math.abs(track.Speed or 1)
        if spd < 0.05 then spd = 1 end
        local start = now - math.max(tp, 0) / spd - nx
        local bs, be = qG(info, start)
        reg = {
            StartTime = start, Processed = false, BlockStart = bs, BlockExpire = be,
            AnimationId = track.AnimationId, DidALoop = false, LastExecuteTime = 0,
        }
        Registry[addr] = reg
    elseif tp + 0.02 < (reg.CurrentTrackTime or 0) then
        local spd = math.abs(track.Speed or 1)
        if spd < 0.05 then spd = 1 end
        local start = now - math.max(tp, 0) / spd - nx
        local bs, be = qG(info, start)
        reg.Processed, reg.DidALoop = false, true
        reg.MultiDone = false
        reg.MultiIndex = 1
        reg.BlockStart, reg.BlockExpire, reg.StartTime = bs, be, start
    end
    reg.CurrentClockTime, reg.CurrentTrackTime = now, tp
    return reg
end

local Tune = {}
if isfile and isfile(CFG.tune_file) then
    local ok, d = pcall(function() return HttpService:JSONDecode(readfile(CFG.tune_file)) end)
    if ok and type(d) == "table" then Tune = d end
end
local function tune_key(info, height)
    return info.Style .. "|" .. info.DisplayName .. "|" .. math.floor((height or 5) * 2) / 2
end
local function tune_learn(info, height, rt)
    if not CFG.auto_tune then return end
    local k = tune_key(info, height)
    local t = Tune[k]
    if type(t) ~= "table" then
        t = { ReactionTime = rt, samples = 1 }
        Tune[k] = t
    else
        t.samples = (tonumber(t.samples) or 1) + 1
        t.ReactionTime = (tonumber(t.ReactionTime) or rt) * 0.7 + rt * 0.3
    end
    if t.samples % 10 == 0 then
        pcall(writefile, CFG.tune_file, HttpService:JSONEncode(Tune))
    end
end
local function tune_lookup(info, height)
    local t = Tune[tune_key(info, height)]
    return t and t.ReactionTime or nil
end

local function facing_ok(my_root, enemy_root)
    if not CFG.facing_check then return true end
    local delta = enemy_root.Position - my_root.Position
    if delta.Magnitude < 0.01 then return true end
    local to_enemy = delta.Unit
    local i_face_them = my_root.CFrame.LookVector:Dot(to_enemy) >= CFG.facing_dot
    local they_face_me = enemy_root.CFrame.LookVector:Dot(-to_enemy) >= CFG.facing_dot
    return i_face_them or they_face_me
end

local function resolve_char(plr)
    local char = plr and plr.Character
    if char then return char end
    local folder = workspace:FindFirstChild("Players")
    return folder and plr and folder:FindFirstChild(plr.Name) or nil
end

local player_names = {}
local npc_refresh_at = 0
local npc_chars = {}
local function attr_pos(char)
    local cull = nil
    pcall(function() cull = char and char:GetAttribute("CullPos") end)
    if cull == nil then return nil end
    local x = cull.X or cull.x
    local y = cull.Y or cull.y
    local z = cull.Z or cull.z
    if type(x) == "number" and type(y) == "number" and type(z) == "number" then
        return Vector3.new(x, y, z)
    end
    return nil
end
local function combat_anchor(char)
    if not char then return nil, nil, nil end
    local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    local head = char:FindFirstChild("Head") or root
    local pos = root and root.Position or attr_pos(char)
    return root, head, pos
end
local function refresh_npcs(force)
    local now = os.clock()
    if not force and now - npc_refresh_at < 0.55 then return npc_chars end
    npc_refresh_at = now
    for k in pairs(player_names) do player_names[k] = nil end
    for _, plr in ipairs(Players:GetPlayers()) do
        player_names[plr.Name] = true
    end
    local out = {}
    local seen = {}
    local function add_model(model)
        if not model or model.ClassName ~= "Model" then return end
        if player_names[model.Name] then return end
        local addr = model.Address
        if not addr or addr == 0 or seen[addr] then return end
        local hum = model:FindFirstChild("Humanoid")
        if not hum or hum.Health <= 0 then return end
        local _, _, pos = combat_anchor(model)
        if not pos and model:GetAttribute("CanFight") ~= true then return end
        seen[addr] = true
        out[#out + 1] = model
    end
    local function scan_folder(folder, depth)
        if not folder or depth > 2 then return end
        local kids = folder:GetChildren()
        for i = 1, #kids do
            local ch = kids[i]
            if ch.ClassName == "Model" then
                add_model(ch)
            elseif ch.ClassName == "Folder" and depth < 2 then
                scan_folder(ch, depth + 1)
            end
        end
    end
    scan_folder(workspace:FindFirstChild("NPCs"), 1)
    npc_chars = out
    return out
end

local players_folder = nil
local body_cache = {}
local body_cache_at = 0
local near_chars = {}
local near_at = 0
local function refresh_bodies()
    local now = os.clock()
    if now - body_cache_at < 0.35 and body_cache_at > 0 then return end
    body_cache_at = now
    if not players_folder or not players_folder.Parent then
        players_folder = workspace:FindFirstChild("Players")
    end
    local live = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local id = plr.UserId
            live[id] = true
            local row = body_cache[id]
            local char = row and row.char
            if not char or not char.Parent then
                char = (players_folder and players_folder:FindFirstChild(plr.Name)) or plr.Character
            end
            local root = row and row.root
            local hum = row and row.hum
            local head = row and row.head
            if char and (not root or not root.Parent) then
                root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
            end
            if char and (not hum or not hum.Parent) then
                hum = char:FindFirstChild("Humanoid")
            end
            if char and (not head or not head.Parent) then
                head = char:FindFirstChild("Head") or root
            end
            body_cache[id] = { char = char, root = root, hum = hum, head = head, name = plr.Name }
        end
    end
    for id in pairs(body_cache) do
        if not live[id] then body_cache[id] = nil end
    end
end
local function refresh_near(my_pos)
    local now = os.clock()
    if now - near_at < 0.04 and near_at > 0 then return near_chars end
    near_at = now
    refresh_bodies()
    local out = {}
    for _, row in pairs(body_cache) do
        local root = row.root
        local hum = row.hum
        local char = row.char
        if char and root and hum then
            local pos = root.Position
            local hp = hum.Health
            if pos and hp and hp > 0 and (pos - my_pos).Magnitude <= 22 then
                out[#out + 1] = char
            end
        end
    end
    local npcs = refresh_npcs(false) or npc_chars
    for i = 1, #npcs do
        local char = npcs[i]
        local _, _, pos = combat_anchor(char)
        local hum = char and char:FindFirstChild("Humanoid")
        if char and pos and hum and hum.Health > 0 and (pos - my_pos).Magnitude <= 22 then
            out[#out + 1] = char
        end
    end
    near_chars = out
    return out
end

-- Live CombatConfig timings scanned from this server.
-- Hit wall time = (base delay + swing offset) / playback speed + 0.01 / speed.
local STYLE_HIT = {
    default = { m1 = 0.32, m2 = 0.30 },
    aikido = { m1 = 0.24, m2 = 0.571333, spd = 0.75, off = { 0.015, -0.042, -0.022, 0.031 } },
    ali = { m1 = 0.22, m2 = 0.53, off = { 0.0213, 0.15, 0.20, 0 }, sw = { 0.7246 }, am2 = 0.633 },
    bajiquan = { m1 = 0.32, m2 = 0.638, off = { 0, 0, 0, 0 } },
    basic = { m1 = 0.32, m2 = 0.605, off = { 0.07, 0.07, 0.07, 0.07 }, sw = { 1.15, 1.15, 1.15, 1.15 }, am2 = 0.408 },
    boxing = { m1 = 0.32, m2 = 0.43, off = { 0.0964, 0.0958, 0.0828, 0.0842 }, sw = { 1.1365, 1.1847, 1.1847, 1.0637 }, am2 = 0.39, amulti = { 0.39, 0.508, 0.61, 0.729, 0.898, 1.034 } },
    bulky = { m2 = 0.43 },
    byakuya = { m1 = 0.37, off = { 0, 0.013, 0.047, 0.08 } },
    capoeira = { m1 = 0.321, m2 = 0.36, off = { 0, 0, 0, 0.267 }, sw = { 0.92, 0.92, 0.92, 1 }, multi = { 0.36, 0.72 }, am2 = 0.325, amulti = { 0.325, 1.06, 1.485, 1.85 } },
    copycat = { m1 = 0.32, m2 = 0.405, off = { 0.035, -0.032, -0.0623, 0 }, sw = { [3] = 0.7739 } },
    cqc = { m1 = 0.40, m2 = 0.50, spd = 1.1, off = { -0.0292, -0.0292, -0.1268, 0.10 }, sw = { 0.927, 0.927, 0.7458 }, am2 = 1.6 },
    dirty = {},
    dragon = { m1 = 0.34, m2 = 0.655, off = { -0.0338, -0.0004, -0.05, -0.0338 }, sw = { 0.9006, 0.8708, nil, 0.9006 }, am2 = 0.655, sprint = 0.29, sprintdur = 0.69 },
    giovanna = { m1 = 0.27, m2 = 0.438, spd = 0.78, off = { -0.002, 0.008, -0.0605, 0.093 }, sw = { [3] = 0.8066 } },
    grinch = { m1 = 0.32, m2 = 0.70, off = { 0, 0, 0, 0 } },
    hakari = { m1 = 0.22, m2 = 0.35, off = { 0.1187, 0.16, 0.07, 0.3621 }, sw = { 0.9408, nil, nil, 1.4926 }, am2 = 0.446 },
    hikaken = { m1 = 0.23, m2 = 0.288, spd = 0.75, off = { -0.0051, -0.013, 0.036, 0.03 }, sw = { 0.9005, 1.0585, 1.0726, 0.9885 }, am2 = 0.254667, amulti = { 0.2547, 0.4547, 0.738 } },
    hyoga = { m1 = 0.30, off = { 0, 0, 0.03, 0.08 } },
    jason = { m1 = 0.36, m2 = 0.221, off = { -0.1345, -0.0857, -0.1187, -0.0357 }, sw = { 0.6247, 0.7257, 0.7246, 0.7288 } },
    jeetkunedo = { m1 = 0.32, m2 = 0.538, off = { 0, 0, 0, 0 } },
    jin = { m1 = 0.33, m2 = 0.28, spd = 1.15, off = { -0.024, 0.2072, -0.024, 0.3054 }, sw = { 0.7991, 0.9262, 0.7991, 1.059 }, multi = { 0.28, 0.771 }, am2 = 0.671 },
    judo = { m1 = 0.22, m2 = 0.188, off = { 0.001, 0.018, 0.108, -0.065 }, sw = { 0.59, 0.64, 1, 1 } },
    karate = { m1 = 0.27, m2 = 0.4875, off = { 0.0032, 0.075, 0.1996, 0.225 }, sw = { 0.8204, nil, 1.1181 }, am2 = 0.339, amulti = { 0.339, 0.644, 0.949, 1.322, 1.7 } },
    kickboxing = { m1 = 0.30, m2 = 0.30, off = { -0.0104, 0.054, 0.1386, 0.3214 }, sw = { 0.8697, nil, 0.9535, 0.9679 }, am2 = 0.283, amulti = { 0.283, 0.683, 1.2 } },
    kure = { m1 = 0.34, m2 = 0.405, off = { 0, 0.0782, 0.0464, 0.0299 }, sw = { nil, 1.23, 1.1365, 1.0879 }, am2 = 0.16 },
    kyokushin = { m1 = 0.25, m2 = 0.82, off = { 0.0714, 0.0077, 0.0714, 0.3206 }, sw = { 0.9652, 0.7739, 0.9652, 1.0374 }, am2 = 0.467, amulti = { 0.467, 0.95 } },
    lethwei = { m1 = 0.321, m2 = 0.421333, off = { 0, -0.091, 0, 0 }, am2 = 0.475, amulti = { 0.475, 1.251 } },
    mikey = { m1 = 0.39, m2 = 0.12, off = { 0.015, 0, -0.12, 0.20 } },
    mishima = { m1 = 0.22, m2 = 0.416667, off = { 0.0049, -0.0434, 0.12, 0.0865 }, sw = { 0.6754, 0.5303, nil, 0.8757 }, multi = { 0.4167, 0.95 }, am2 = 0.483333, amulti = { 0.4833, 1.4667 } },
    muaythai = { m1 = 0.32, m2 = 0.571, off = { -0.0623, 0.0342, -0.0468, -0.0304 }, sw = { 0.7739, 1.0637, 0.8204, 0.8697 }, am2 = 0.245 },
    niko = { m1 = 0.32, m2 = 0.338, off = { 0.001, 0.001, -0.01, 0.001 } },
    perfectcopy = { m1 = 0.22, m2 = 0.354667, spd = 0.85, off = { 0.068, -0.042, 0.018, 0.0049 }, sw = { [4] = 0.7946 }, am2 = 0.35 },
    ryu = { m1 = 0.24, m2 = 0.22, off = { 0.02, 0, 0.0339, 0.04 }, sw = { 0.716, 0.661, 0.7546, 0.771 }, multi = { 0.22, 0.34, 0.46, 0.58 }, am2 = 0.417 },
    saiyangod = { m1 = 0.39, m2 = 0.12, off = { 0.015, 0, -0.12, 0.20 } },
    sanda = { m1 = 0.321, m2 = 0.271, off = { 0, 0, 0, 0 }, sw = { 1, 0.85, 0.85, 1 } },
    santa = { m1 = 0.32, m2 = 0.70, off = { 0, 0, 0, 0 } },
    savate = { m1 = 0.27, m2 = 0.278, off = { 0.001, 0.018, 0.018, 0.001 }, sw = { 1, 1, 1, 1 } },
    scarecrow = { m1 = 0.30, m2 = 0.17, spd = 0.80, off = { -0.0256, 0.088, 0.071, 0.055 }, sw = { 0.8997, 1.19, 1.14 } },
    senbonzakura = { m1 = 0.30, off = { 0, 0, 0.02, 0.08 } },
    skygaolang = { m1 = 0.35, m2 = 0.45, off = { 0, 0, -0.12, -0.23 }, sw = { [4] = 0.58 }, am2 = 0.771 },
    slugger = { m1 = 0.20, m2 = 0.82, off = { 0.3205, 0.3192, 0.3679, 0.2678 }, sw = { 1.041, 1.1538, 1.262, 1.2643 }, am2 = 0.638 },
    soulscythe = { m1 = 0.25, off = { 0, 0, 0.03, 0.15 } },
    striker = { m1 = 0.35, m2 = 0.45, off = { 0, 0, -0.12, -0.23 }, sw = { [4] = 0.58 }, am2 = 0.771 },
    systema = { m1 = 0.24, m2 = 0.30, spd = 1.1, off = { 0.02, -0.0459, 0.0512, 0.1483 }, sw = { 0.655, 0.4887, 0.7341, 0.9785 }, multi = { 0.30, 0.45, 0.517, 0.60, 0.717 }, am2 = 0.36, amulti = { 0.36, 0.43, 0.76 } },
    taekwondo = { m1 = 0.323, m2 = 0.333, off = { 0, 0, 0, 0 }, sw = { 0.89, 0.89, 0.89, 0.89 }, multi = { 0.333, 0.917 }, am2 = 0.72 },
    taijutsu = { m1 = 0.28, m2 = 0.538, off = { -0.038, -0.0223, 0.068, -0.042 }, sw = { [2] = 0.7739 }, am2 = 0.204667 },
    variant = { m2 = 0.35 },
    vergil = { m1 = 0.33, off = { 0, -0.06, -0.03, -0.13 }, sw = { 0.90, 0.78, 0.85, 0.62 } },
    wild = { m2 = 0.525 },
    wingchun = { m1 = 0.30, m2 = 0.525, off = { 0.0697, 0.0542, 0.0378, 0.40 }, sw = { 1.1102, 1.0637, 1.0144, 1.10 } },
    wrestling = { m1 = 0.26, m2 = 0.30, off = { 0, 0.0296, 0.062, 0.0798 }, sw = { nil, 0.8697, 0.92, 0.8495 }, am2 = 0.333, step = 4, astep = 9 },
}

local function style_config(style)
    style = string.lower(tostring(style or "")):gsub("[%s_%-]", "")
    if STYLE_HIT[style] then return STYLE_HIT[style], style end
    local base = string.match(style, "^old(.+)$")
    if base and STYLE_HIT[base] then return STYLE_HIT[base], base end
    return STYLE_HIT.default, "default"
end

local function swing_index(display)
    local n = string.lower(tostring(display or ""))
    if string.find(n, "2nd", 1, true) then return 2 end
    if string.find(n, "3rd", 1, true) then return 3 end
    if string.find(n, "4th", 1, true) then return 4 end
    return 1
end

local function playback_speed(cfg, swing, live_speed, heavy)
    local live = math.abs(tonumber(live_speed) or 0)
    if live > 0.35 and live < 2.8 then
        return live
    end
    local spd = (cfg and cfg.spd) or 1
    if not heavy and cfg and cfg.sw then
        local swing_spd = cfg.sw[swing]
        if type(swing_spd) == "number" and swing_spd > 0.2 then
            spd = spd * swing_spd
        end
    end
    if spd < 0.35 then spd = 0.35 end
    return spd
end

local function wall_hit(delay, speed)
    delay = math.max(0, tonumber(delay) or 0.30)
    speed = math.max(0.35, tonumber(speed) or 1)
    return delay / speed + 0.01 / speed
end

local function press_at(hit)
    return math.clamp(hit - 0.055, 0.03, 1.35)
end

local function m1_timing(style, display, live_speed)
    local cfg = style_config(style)
    local swing = swing_index(display)
    local delay = (cfg.m1 or STYLE_HIT.default.m1) + ((cfg.off and cfg.off[swing]) or 0)
    local spd = playback_speed(cfg, swing, live_speed, false)
    local hit = wall_hit(delay, spd)
    return press_at(hit), 0.18, hit
end

local function m2_timing(style, character, live_speed)
    local cfg, style_name = style_config(style)
    local awakened = is_awakened(character)
    local multi = nil
    local delay = cfg.m2 or STYLE_HIT.default.m2
    if awakened then
        if cfg.amulti then multi = cfg.amulti end
        if cfg.am2 then delay = cfg.am2 end
    end
    if not multi and cfg.multi then multi = cfg.multi end
    if multi and multi[1] then delay = multi[1] end
    local sprinting = false
    if style_name == "dragon" and character and not awakened and cfg.sprint then
        pcall(function() sprinting = character:GetAttribute("Sprinting") == true end)
        if not sprinting then
            local root = character:FindFirstChild("HumanoidRootPart")
            local vel = root and root.Velocity
            if vel and vel.Magnitude >= 20 then sprinting = true end
        end
        if sprinting then
            delay = cfg.sprint
            multi = nil
        end
    end
    local spd = playback_speed(cfg, 1, live_speed, true)
    local hit = wall_hit(delay, spd)
    -- Live M2.MinWindup is 0.40. Fast crits are delayed up to that floor.
    local floor_extra = math.max(0, 0.40 - hit)
    hit = hit + floor_extra
    local last = hit
    local extra = nil
    if multi and #multi > 1 then
        extra = {}
        for i = 2, #multi do
            local later = wall_hit(multi[i], spd) + floor_extra
            extra[#extra + 1] = press_at(later)
            last = math.max(last, later)
        end
    end
    if sprinting and cfg.sprintdur then
        last = math.max(last, hit + cfg.sprintdur)
    end
    local hold = math.clamp(last - press_at(hit) + 0.16, 0.22, 2.0)
    if style_name == "wrestling" then
        hold = math.max(hold, 0.55)
    end
    return press_at(hit), hold, extra
end

local function m2_window(style)
    return m2_timing(style, nil, 1)
end

local function style_key(character)
    local style = ""
    pcall(function()
        local data = character and character:FindFirstChild("PlayerData")
        style = data and data:GetAttribute("CombatStyle") or ""
        if style == "" and character then
            style = character:GetAttribute("CombatStyle") or ""
        end
    end)
    style = string.lower(tostring(style or ""))
    style = style:gsub("animations$", ""):gsub("anims$", ""):gsub("style$", "")
    style = style:gsub("[%s_%-]", "")
    return style
end

local STYLE_RARITY = {
    basic = "Common", judo = "Common", oldbasic = "Common",
    karate = "Uncommon", muaythai = "Uncommon", slugger = "Uncommon",
    kickboxing = "Uncommon", taijutsu = "Uncommon", hikaken = "Uncommon",
    giovanna = "Uncommon", savate = "Uncommon", oldkarate = "Uncommon",
    oldbulky = "Uncommon", oldwild = "Uncommon", olddirty = "Uncommon",
    boxing = "Rare", striker = "Rare", lethwei = "Rare", aikido = "Rare",
    systema = "Rare", taekwondo = "Rare", sanda = "Rare", oldboxing = "Rare",
    wrestling = "Legendary", capoeira = "Legendary", kure = "Legendary",
    hakari = "Legendary", kyokushin = "Legendary", dragon = "Legendary",
    ryu = "Legendary", bajiquan = "Legendary", copycat = "Legendary",
    oldkure = "Legendary", oldhakari = "Legendary",
    ali = "Mythic", wingchun = "Mythic", cqc = "Mythic", mishima = "Mythic",
    jin = "Mythic", perfectcopy = "Mythic", niko = "Mythic",
    jeetkunedo = "Mythic", oldwingchun = "Mythic",
    jason = "Limited", scarecrow = "Limited", santa = "Limited", grinch = "Limited",
}
local RARITY_COLOR = {
    Common = Color3.fromRGB(255, 255, 255),
    Uncommon = Color3.fromRGB(70, 150, 255),
    Rare = Color3.fromRGB(175, 95, 255),
    Legendary = Color3.fromRGB(255, 150, 40),
    Mythic = Color3.fromRGB(140, 210, 255),
    Limited = Color3.fromRGB(255, 90, 70),
}

local function combat_style_name(character)
    local data = character and character:FindFirstChild("PlayerData")
    local style = nil
    pcall(function()
        style = data and data:GetAttribute("CombatStyle")
        if (type(style) ~= "string" or style == "") and character then
            style = character:GetAttribute("CombatStyle")
        end
    end)
    if type(style) ~= "string" or style == "" then
        return nil
    end
    return style
end

local function pretty_style(style)
    local s = tostring(style or "")
    if s == "" then return "?" end
    return (s:gsub("(%l)(%u)", "%1 %2"))
end

local function rarity_color(style)
    local key = string.lower(tostring(style or "")):gsub("[%s_%-]", "")
    local rarity = STYLE_RARITY[key] or "Common"
    return RARITY_COLOR[rarity] or RARITY_COLOR.Common
end

local M2_SECONDS = {
    karate = 8.5, jin = 9.5, wrestling = 10, wingchun = 7.5,
    capoeira = 12, kure = 12, muaythai = 7,
}
local M2State = {}
local function m2_duration(character)
    local key = style_key(character)
    return M2_SECONDS[key] or 7
end
local function m2_recovery(character)
    if not character then return 1, true, 0, 7 end
    local key = tostring(character.Address or character.Name or "?")
    local cooling = false
    pcall(function() cooling = character:GetAttribute("M2Cooldown") == true end)
    local duration = m2_duration(character)
    local state = M2State[key]
    local now = os.clock()
    if cooling then
        if not state or not state.cooling then
            M2State[key] = { cooling = true, started = now, duration = duration }
            state = M2State[key]
        end
        local dur = math.max(state.duration or duration, 0.1)
        local elapsed = now - (state.started or now)
        return math.clamp(elapsed / dur, 0, 1), false, math.max(0, dur - elapsed), dur, true
    end
    if state and state.cooling then
        local dur = math.max(state.duration or duration, 0.1)
        local elapsed = now - (state.started or now)
        if elapsed < dur then
            return math.clamp(elapsed / dur, 0, 1), false, math.max(0, dur - elapsed), dur
        end
    end
    M2State[key] = { cooling = false }
    return 1, true, 0, duration
end

local Lock = { userId = nil, name = nil, key = nil, npc = nil }
local coal_seen = {}
local coal_hit = {}
local santa_cast = {}
local last_xmas_parry = 0
local function npc_key(char)
    return char and ("npc:" .. tostring(char.Address)) or nil
end
local function xmas_parry(style, name, hold, repress)
    local now = os.clock()
    if now - last_xmas_parry < 0.05 and blocking and not repress then
        HoldBlock(hold)
        return
    end
    last_xmas_parry = now
    if repress then
        BlockStart(hold, 0.42, true)
    else
        HoldBlock(hold)
    end
    Stats.parries = Stats.parries + 1
    last_event = "PARRY " .. style .. " " .. name
    print("[Gakuran-K] " .. last_event)
    hud_dirty = true
end
local function xmas_ping()
    local ping = 0
    if type(GetPingValue) == "function" then
        local ok, p = pcall(GetPingValue)
        if ok and type(p) == "number" then ping = math.clamp(p / 1000, 0, 0.16) end
    end
    return ping
end
local function consider_santa_char(char, my_pos, key, now)
    if not char then return end
    local root, _, pos = combat_anchor(char)
    if not pos then return end
    local d = (pos - my_pos).Magnitude
    if d > SNOW_RANGE + 4 then return end
    local tracks, tn = get_tracks(char, true)
    local saw = false
    for i = 1, tn do
        local aid = string.match(tostring(tracks[i].AnimationId or ""), "%d+")
        if aid == SANTA_M2 then
            saw = true
            local spd = math.abs(tracks[i].Speed or 1)
            if spd < 0.45 or spd > 2.4 then spd = SNOW_PACE end
            local raw = tracks[i].TimePosition or 0
            local cast = santa_cast[key]
            if not cast or cast.done or now - cast.seen > 0.55 or raw + 0.08 < (cast.raw or 0) then
                cast = { start = now - math.max(raw, 0) / spd, fired = false, seen = now, raw = raw, done = false }
                santa_cast[key] = cast
            else
                cast.seen = now
                cast.raw = raw
            end
            local lead = 0.20 + xmas_ping()
            local anim_ready = raw >= (SNOW_IMPACT - lead * spd) and raw <= (SNOW_IMPACT + 0.10)
            local clock_ready = (now - cast.start) >= ((SNOW_IMPACT / spd) - lead) and (now - cast.start) <= ((SNOW_IMPACT / spd) + 0.12)
            local in_cone = d <= SNOW_RANGE + 1.5
            if in_cone and root and my_pos then
                local dx = my_pos.X - root.Position.X
                local dz = my_pos.Z - root.Position.Z
                local mag = math.sqrt(dx * dx + dz * dz)
                local look = root.CFrame.LookVector
                local lx, lz = look.X, look.Z
                local lmag = math.sqrt(lx * lx + lz * lz)
                if mag > 2.5 and lmag > 0.05 then
                    in_cone = ((dx / mag) * (lx / lmag) + (dz / mag) * (lz / lmag)) >= math.cos(math.rad(SNOW_CONE + 8))
                end
            end
            if in_cone and not cast.fired and (anim_ready or clock_ready) then
                cast.fired = true
                xmas_parry("Santa", "Snow", 0.36, true)
            elseif cast.fired and blocking and raw <= (SNOW_IMPACT + 0.16) then
                HoldBlock(0.16)
            end
        end
    end
    if not saw then
        local cast = santa_cast[key]
        if cast and now - (cast.seen or 0) > 0.20 then
            cast.done = true
        end
    end
end
local xmas_roster_at = 0
local santa_roster = {}
local grinch_near = false
local coal_live_until = 0
local function refresh_xmas_roster(my_pos)
    local now = os.clock()
    if now - xmas_roster_at < 0.80 and xmas_roster_at > 0 then return end
    xmas_roster_at = now
    for i = #santa_roster, 1, -1 do santa_roster[i] = nil end
    grinch_near = false
    refresh_bodies()
    for _, row in pairs(body_cache) do
        local char = row.char
        local root = row.root
        if char and root then
            local pos = root.Position
            if pos and (pos - my_pos).Magnitude <= 42 then
                local style = style_key(char)
                if style == "santa" then
                    santa_roster[#santa_roster + 1] = char
                elseif style == "grinch" then
                    grinch_near = true
                end
            end
        end
    end
    local npcs = refresh_npcs(false) or npc_chars
    for i = 1, #npcs do
        local char = npcs[i]
        local style = char and style_key(char) or ""
        if style == "santa" then
            santa_roster[#santa_roster + 1] = char
        elseif style == "grinch" and not grinch_near then
            local _, _, pos = combat_anchor(char)
            if pos and (pos - my_pos).Magnitude <= 42 then
                grinch_near = true
            end
        end
    end
end
local function scan_xmas_projectiles(my_pos, my_root)
    if not CFG.parry_enabled then return end
    local now = os.clock()
    refresh_xmas_roster(my_pos)
    local ping = xmas_ping()
    local scan_coal = grinch_near or now < coal_live_until
    local fx = scan_coal and workspace:FindFirstChild("FX") or nil
    local live_coal = {}
    local function consider_coal(part)
        if not part or part.Name ~= "GrinchCoal" then return end
        local addr = part.Address
        if not addr or addr == 0 then return end
        live_coal[addr] = true
        coal_live_until = now + 0.8
        local pos = part.Position
        if not pos then return end
        local dist = (pos - my_pos).Magnitude
        local prev = coal_seen[addr]
        local dropped = prev and (prev.dist - dist) or 0
        local closing_speed = nil
        if prev and now > prev.t then
            closing_speed = dropped / (now - prev.t)
        end
        coal_seen[addr] = { dist = dist, t = now, speed = closing_speed or (prev and prev.speed) }
        if dist > 28 then return end
        -- Coal flight is lerped for the first 0.08s, so the first sample can look slow.
        -- Confirm motion on the next sample, and parry immediately once it is already close.
        local incoming = dist <= 6.2 or (prev and dropped > 0.28 and dist <= 22)
        if not incoming then return end
        local speed = closing_speed or COAL_SPEED
        if speed < 30 or speed > 150 then speed = COAL_SPEED end
        local tti = dist / speed
        local lead = math.clamp(0.22 + ping, 0.20, 0.34)
        if dist <= 18 or tti <= lead then
            if not coal_hit[addr] then
                coal_hit[addr] = now
                xmas_parry("Grinch", "Coal", 0.36, true)
            elseif blocking and dist <= 8 then
                HoldBlock(0.16)
            end
        end
    end
    local function scan_folder(folder)
        if not folder then return end
        local kids = folder:GetChildren()
        for i = 1, #kids do
            local ch = kids[i]
            consider_coal(ch)
            if ch.Name == "ChristmasFx" then
                local nested = ch:GetChildren()
                for j = 1, #nested do consider_coal(nested[j]) end
            end
        end
    end
    if scan_coal then
        scan_folder(fx)
        consider_coal(workspace:FindFirstChild("GrinchCoal"))
        for addr, row in pairs(coal_seen) do
            if not live_coal[addr] or now - row.t > 0.8 then
                coal_seen[addr] = nil
                coal_hit[addr] = nil
            end
        end
    end
    for i = 1, #santa_roster do
        local char = santa_roster[i]
        if char then
            consider_santa_char(char, my_pos, char.Address or char.Name, now)
        end
    end
end
local screen_cache = {}
local screen_n = 0

local function is_locked_char(char)
    if not Lock.key or not char then return false end
    if Lock.npc or (type(Lock.key) == "string" and string.sub(tostring(Lock.key), 1, 4) == "npc:") then
        return npc_key(char) == Lock.key or (Lock.name ~= nil and char.Name == Lock.name)
    end
    return Lock.name ~= nil and char.Name == Lock.name
end

local function parry_range_for(char)
    return CFG.parry_range
end

local function can_react_to(char, dist)
    if type(dist) ~= "number" or dist > CFG.parry_range then
        return false
    end
    if Lock.key and not is_locked_char(char) then
        return false
    end
    return true
end

local function locked_player()
    if not Lock.key then return nil end
    local key = tostring(Lock.key)
    if Lock.npc or string.sub(key, 1, 4) == "npc:" then
        local list = refresh_npcs(false) or npc_chars
        for i = 1, #list do
            local char = list[i]
            if char and npc_key(char) == key then
                return char
            end
        end
        if Lock.name then
            for i = 1, #list do
                local char = list[i]
                if char and char.Name == Lock.name then
                    Lock.key = npc_key(char)
                    return char
                end
            end
            local folder = workspace:FindFirstChild("NPCs")
            local model = folder and folder:FindFirstChild(Lock.name)
            local hum = model and model:FindFirstChild("Humanoid")
            if model and hum and hum.Health > 0 then
                Lock.key = npc_key(model)
                return model
            end
        end
        return nil
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.UserId == Lock.userId or plr.UserId == Lock.key then return plr end
    end
    return nil
end

local function set_lock(target)
    if not target then
        Lock.userId, Lock.name, Lock.key, Lock.npc, Lock.miss = nil, nil, nil, nil, nil
        last_event = "lock cleared"
        hud_dirty = true
        print("[Gakuran-K] lock cleared")
        return
    end
    Lock.key = target.key
    Lock.name = target.name
    Lock.userId = target.userId
    Lock.npc = target.npc == true or (type(target.key) == "string" and string.sub(target.key, 1, 4) == "npc:")
    last_event = "LOCKED " .. tostring(target.name)
    hud_dirty = true
    print("[Gakuran-K] locked " .. tostring(target.name))
    if notify then notify("Gakuran-K", "Locked " .. tostring(target.name), 2) end
end

local function mouse_xy()
    local m = LocalPlayer:GetMouse()
    if not m then return nil, nil end
    return m.X, m.Y
end

local function pick_lock_target()
    local mx, my = mouse_xy()
    local cam = workspace.CurrentCamera
    local cx, cy = 960, 540
    if cam and cam.ViewportSize then
        cx, cy = cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5
    end
    local best, bestScore = nil, 1e9
    local list = screen_cache
    local count = screen_n or #list
    for i = 1, count do
        local t = list[i]
        if t and t.key ~= LocalPlayer.UserId and t.sx and t.sy then
            local dx = t.sx - (mx or cx)
            local dy = t.sy - (my or cy)
            local mouseDist = math.sqrt(dx * dx + dy * dy)
            local score = mouseDist + (t.dist or 0) * 0.15
            if mouseDist <= 220 or (mx == nil) then
                if score < bestScore then
                    bestScore = score
                    best = t
                end
            end
        end
    end
    if not best then
        for i = 1, count do
            local t = list[i]
            if t and t.key ~= LocalPlayer.UserId then
                local score = t.dist or 1e9
                if score < bestScore and score <= CFG.lock_range then
                    bestScore = score
                    best = t
                end
            end
        end
    end
    if not best then return nil end
    return best
end

local function toggle_lock()
    local target = pick_lock_target()
    if not target then
        last_event = "no target in view"
        return
    end
    if Lock.key == target.key then
        set_lock(nil)
    else
        set_lock(target)
    end
end

-- Clickable ImGui-style Drawing menu. Drawings are created once.
local menu_open = true
local last_menu_toggle = 0
local insert_down = false

local function mk_sq(filled, thick)
    local d = keep(Drawing.new("Square"))
    d.Filled = filled == true
    d.Thickness = thick or 1
    d.Outline = true
    d.Visible = false
    d.ZIndex = 22
    return d
end

local function mk_tx(size, center)
    local d = keep(Drawing.new("Text"))
    d.Size = size
    d.Center = center == true
    d.Outline = true
    d.Font = 2
    d.Visible = false
    d.ZIndex = 23
    return d
end

local hud = {
    x = 18, y = 78, w = 548, h = 416,
    rowx = 12, rowy = 72, roww = 318, rowh = 30,
    tab = 1, hover = 0, drag = false, dox = 0, doy = 0,
    cx = 96, cy = 150, soft = true, yaw = nil, pitch = nil,
    rows = {}, tabs = {}, tabtx = {}, snow = {}, flakes = {},
    bg = mk_sq(true, 1),
    border = mk_sq(false, 1),
    titlebg = mk_sq(true, 1),
    accent = mk_sq(true, 1),
    title = mk_tx(16, false),
    hint = mk_tx(12, false),
    close = mk_sq(true, 1),
    closetx = mk_tx(14, true),
    tabline = mk_sq(true, 1),
    foot = mk_tx(12, false),
    event = mk_tx(12, false),
    mark = mk_tx(13, false),
    picname = mk_tx(12, true),
    pic = keep(Drawing.new("Image")),
    picbg = mk_sq(true, 1),
    picframe = mk_sq(false, 1),
    cursor = keep(Drawing.new("Triangle")),
}
hud.cursor.Filled = true
hud.cursor.Visible = false
hud.cursor.ZIndex = 30
hud.cursor.Color = Color3.fromRGB(255, 255, 255)
hud.pic.Visible = false
hud.bg.ZIndex = 20
hud.border.ZIndex = 21
hud.titlebg.ZIndex = 21
hud.picbg.ZIndex = 21
hud.pic.ZIndex = 24
hud.picframe.ZIndex = 25
hud.pic_ok = false
pcall(function()
    if isfile and isfile("meimei.txt") and type(base64decode) == "function" then
        local raw = base64decode(readfile("meimei.txt"))
        if type(raw) == "string" and #raw > 32 then
            hud.pic.Data = raw
            hud.pic_ok = true
        end
    end
end)
for i = 1, 3 do
    hud.tabs[i] = mk_sq(true, 1)
    hud.tabtx[i] = mk_tx(13, true)
end
for i = 1, 8 do
    hud.rows[i] = {
        bg = mk_sq(true, 1),
        box = mk_sq(false, 1),
        fill = mk_sq(true, 1),
        label = mk_tx(14, false),
        value = mk_tx(13, false),
    }
end
for i = 1, 28 do
    local flake = keep(Drawing.new("Circle"))
    flake.Filled = true
    flake.NumSides = 8
    flake.Radius = (i % 4 == 0) and 2.2 or 1.3
    flake.Color = Color3.fromRGB(236, 236, 236)
    flake.Transparency = 0.42
    flake.Visible = false
    flake.ZIndex = 26
    hud.snow[i] = flake
    hud.flakes[i] = {
        x = 8 + (i * 53) % 520,
        y = 34 + (i * 31) % 340,
        spd = 0.9 + (i % 5) * 0.28,
        drift = ((i % 5) - 2) * 0.18,
    }
end

local mouse_down = false
local last_hud_sig = ""
hud.col = {
    win = Color3.fromRGB(8, 8, 8),
    titlebg = Color3.fromRGB(14, 14, 14),
    tab = Color3.fromRGB(28, 28, 28),
    tabon = Color3.fromRGB(62, 62, 62),
    row = Color3.fromRGB(16, 16, 16),
    hover = Color3.fromRGB(34, 34, 34),
    frame = Color3.fromRGB(168, 168, 168),
    check = Color3.fromRGB(245, 245, 245),
    text = Color3.fromRGB(246, 246, 246),
    dim = Color3.fromRGB(148, 148, 148),
    btn = Color3.fromRGB(28, 28, 28),
    unload = Color3.fromRGB(40, 40, 40),
    border = Color3.fromRGB(78, 78, 78),
    on = Color3.fromRGB(255, 255, 255),
    accent = Color3.fromRGB(220, 220, 220),
}

local function hud_hide_all()
    hud.bg.Visible = false
    hud.border.Visible = false
    hud.titlebg.Visible = false
    hud.title.Visible = false
    hud.hint.Visible = false
    hud.close.Visible = false
    hud.closetx.Visible = false
    hud.tabline.Visible = false
    hud.foot.Visible = false
    hud.event.Visible = false
    hud.cursor.Visible = false
    hud.accent.Visible = false
    hud.pic.Visible = false
    hud.picbg.Visible = false
    hud.picframe.Visible = false
    hud.picname.Visible = false
    for i = 1, 3 do
        hud.tabs[i].Visible = false
        hud.tabtx[i].Visible = false
    end
    for i = 1, 8 do
        local r = hud.rows[i]
        r.bg.Visible = false
        r.box.Visible = false
        r.fill.Visible = false
        r.label.Visible = false
        r.value.Visible = false
    end
    for i = 1, #hud.snow do
        hud.snow[i].Visible = false
    end
end

local function hud_items()
    if hud.tab == 2 then
        return {
            { kind = "check", label = "ESP", on = CFG.esp_enabled, key = "esp" },
            { kind = "check", label = "Names", on = CFG.esp_names, key = "names" },
            { kind = "check", label = "Boxes", on = CFG.esp_boxes, key = "boxes" },
            { kind = "check", label = "Health", on = CFG.esp_health, key = "health" },
            { kind = "check", label = "M2 cooldown", on = CFG.esp_m2, key = "m2" },
        }
    end
    if hud.tab == 3 then
        return {
            { kind = "info", label = "Parry key", value = CFG.parry_toggle_name or "=" },
            { kind = "button", label = binding_parry_toggle and "Press a new key" or "Change keybind", key = "rebind" },
            { kind = "check", label = "Snow", on = CFG.menu_snow, key = "snow" },
            { kind = "button", label = "Save config", key = "save" },
            { kind = "button", label = "Unload", key = "unload", danger = true },
        }
    end
    return {
        { kind = "check", label = "Auto parry", on = CFG.parry_enabled, key = "parry" },
        { kind = "check", label = "Facing check", on = CFG.facing_check, key = "face" },
        { kind = "check", label = "Auto dodge", on = CFG.auto_dodge, key = "dodge" },
        { kind = "check", label = "Auto tune", on = CFG.auto_tune, key = "tune" },
        { kind = "check", label = "Release M1", on = CFG.release_m1, key = "m1" },
        { kind = "button", label = Lock.name and ("Unlock  " .. Lock.name) or "Lock nearest", key = "lock" },
        { kind = "info", label = "Parry range", value = "10 studs" },
    }
end

local function hud_inside(x, y, rx, ry, rw, rh)
    return x and y and x >= rx and x <= rx + rw and y >= ry and y <= ry + rh
end

local function hud_refresh()
    local sig = table.concat({
        menu_open and "1" or "0",
        tostring(hud.tab),
        tostring(hud.hover),
        tostring(math.floor(hud.x)),
        tostring(math.floor(hud.y)),
        tostring(math.floor(hud.cx)),
        tostring(math.floor(hud.cy)),
        hud.soft and "1" or "0",
        CFG.parry_enabled and "1" or "0",
        CFG.esp_enabled and "1" or "0",
        CFG.esp_names and "1" or "0",
        CFG.esp_boxes and "1" or "0",
        CFG.esp_health and "1" or "0",
        CFG.esp_m2 and "1" or "0",
        CFG.facing_check and "1" or "0",
        CFG.auto_tune and "1" or "0",
        CFG.auto_dodge and "1" or "0",
        CFG.release_m1 and "1" or "0",
        CFG.parry_toggle_name or "",
        Lock.name or "",
        last_event or "",
        tostring(Stats.parries),
        tostring(Stats.seen),
        tostring(Stats.dodges or 0),
        binding_parry_toggle and "1" or "0",
        CFG.menu_snow and "1" or "0",
        hud.pic_ok and "1" or "0",
    }, "|")
    if not hud_dirty and sig == last_hud_sig then return end
    last_hud_sig = sig
    hud_dirty = false

    if not menu_open then
        hud_hide_all()
        hud.mark.Text = "GAKURAN-K   " .. (CFG.parry_enabled and "PARRY ON" or "PARRY OFF") .. "   " .. (Lock.name or "no lock")
        hud.mark.Position = Vector2.new(hud.x, hud.y)
        hud.mark.Color = hud.col.dim
        hud.mark.Visible = true
        return
    end
    hud.mark.Visible = false

    local x, y, w, h = hud.x, hud.y, hud.w, hud.h
    hud.bg.Position = Vector2.new(x, y)
    hud.bg.Size = Vector2.new(w, h)
    hud.bg.Color = hud.col.win
    hud.bg.Visible = true
    hud.border.Position = Vector2.new(x, y)
    hud.border.Size = Vector2.new(w, h)
    hud.border.Color = hud.col.border
    hud.border.Visible = true
    hud.titlebg.Position = Vector2.new(x, y)
    hud.titlebg.Size = Vector2.new(w, 34)
    hud.titlebg.Color = hud.col.titlebg
    hud.titlebg.Visible = true
    hud.accent.Position = Vector2.new(x, y + 33)
    hud.accent.Size = Vector2.new(w, 1)
    hud.accent.Color = hud.col.accent
    hud.accent.Visible = true
    hud.title.Text = "GAKURAN-K"
    hud.title.Position = Vector2.new(x + 12, y + 8)
    hud.title.Color = hud.col.text
    hud.title.Visible = true
    hud.hint.Text = "INSERT"
    hud.hint.Position = Vector2.new(x + w - 108, y + 10)
    hud.hint.Color = hud.col.dim
    hud.hint.Visible = true
    hud.close.Position = Vector2.new(x + w - 32, y + 6)
    hud.close.Size = Vector2.new(22, 22)
    hud.close.Color = Color3.fromRGB(48, 48, 48)
    hud.close.Visible = true
    hud.closetx.Text = "X"
    hud.closetx.Position = Vector2.new(x + w - 21, y + 17)
    hud.closetx.Color = hud.col.text
    hud.closetx.Visible = true

    local tabw = (w - 20) / 3
    local names = { "Combat", "Visuals", "Misc" }
    local active_tx = x + 10
    for i = 1, 3 do
        local tx = x + 10 + (i - 1) * tabw
        hud.tabs[i].Position = Vector2.new(tx, y + 40)
        hud.tabs[i].Size = Vector2.new(tabw - 6, 26)
        hud.tabs[i].Color = (hud.tab == i) and hud.col.tabon or hud.col.tab
        hud.tabs[i].Filled = true
        hud.tabs[i].Visible = true
        hud.tabtx[i].Text = names[i]
        hud.tabtx[i].Position = Vector2.new(tx + (tabw - 6) * 0.5, y + 53)
        hud.tabtx[i].Color = (hud.tab == i) and hud.col.text or hud.col.dim
        hud.tabtx[i].Visible = true
        if hud.tab == i then active_tx = tx end
    end
    hud.tabline.Position = Vector2.new(active_tx, y + 64)
    hud.tabline.Size = Vector2.new(tabw - 6, 2)
    hud.tabline.Color = hud.col.accent
    hud.tabline.Visible = true

    local items = hud_items()
    for i = 1, 8 do
        local r = hud.rows[i]
        local item = items[i]
        if not item then
            r.bg.Visible = false
            r.box.Visible = false
            r.fill.Visible = false
            r.label.Visible = false
            r.value.Visible = false
        else
            local ry = y + hud.rowy + (i - 1) * hud.rowh
            r.bg.Position = Vector2.new(x + hud.rowx, ry)
            r.bg.Size = Vector2.new(hud.roww, 26)
            r.bg.Color = (hud.hover == i) and hud.col.hover or ((item.kind == "button") and (item.danger and hud.col.unload or hud.col.btn) or hud.col.row)
            r.bg.Visible = true
            r.label.Text = item.label
            r.label.Position = Vector2.new(x + hud.rowx + (item.kind == "check" and 30 or 12), ry + 5)
            r.label.Color = (item.kind == "check" and not item.on) and hud.col.dim or hud.col.text
            r.label.Visible = true
            if item.kind == "check" then
                r.box.Position = Vector2.new(x + hud.rowx + 8, ry + 6)
                r.box.Size = Vector2.new(14, 14)
                r.box.Color = hud.col.frame
                r.box.Filled = false
                r.box.Visible = true
                r.fill.Position = Vector2.new(x + hud.rowx + 11, ry + 9)
                r.fill.Size = Vector2.new(8, 8)
                r.fill.Color = hud.col.check
                r.fill.Visible = item.on == true
                r.value.Visible = false
            elseif item.kind == "info" then
                r.box.Visible = false
                r.fill.Visible = false
                r.value.Text = item.value or ""
                r.value.Center = false
                r.value.Color = hud.col.dim
                r.value.Visible = true
                r.value.Position = Vector2.new(x + hud.rowx + hud.roww - 12 - (#tostring(item.value or "") * 7), ry + 5)
            else
                r.box.Visible = false
                r.fill.Visible = false
                r.value.Visible = false
            end
        end
    end

    local cardx, cardy, cardw, cardh = x + 342, y + 72, 194, 268
    hud.picbg.Position = Vector2.new(cardx, cardy)
    hud.picbg.Size = Vector2.new(cardw, cardh)
    hud.picbg.Color = hud.col.row
    hud.picbg.Visible = true
    local pw, ph = 168, 182
    local px, py = cardx + 13, cardy + 12
    hud.picframe.Position = Vector2.new(px, py)
    hud.picframe.Size = Vector2.new(pw, ph)
    hud.picframe.Color = hud.col.border
    hud.picframe.Visible = true
    if hud.pic_ok then
        hud.pic.Position = Vector2.new(px + 1, py + 1)
        hud.pic.Size = Vector2.new(pw - 2, ph - 2)
        hud.pic.Visible = true
    else
        hud.pic.Visible = false
    end
    hud.picname.Text = "MEIMEI"
    hud.picname.Position = Vector2.new(cardx + cardw * 0.5, py + ph + 14)
    hud.picname.Color = hud.col.text
    hud.picname.Visible = true

    hud.foot.Text = "seen " .. Stats.seen .. "     parry " .. Stats.parries .. "     dodge " .. tostring(Stats.dodges or 0)
    hud.foot.Position = Vector2.new(x + 14, y + h - 44)
    hud.foot.Color = hud.col.dim
    hud.foot.Visible = true
    hud.event.Text = last_event or ""
    hud.event.Position = Vector2.new(x + 14, y + h - 24)
    hud.event.Color = hud.col.dim
    hud.event.Visible = true

    if hud.soft then
        hud.cursor.PointA = Vector2.new(hud.cx, hud.cy)
        hud.cursor.PointB = Vector2.new(hud.cx, hud.cy + 16)
        hud.cursor.PointC = Vector2.new(hud.cx + 11, hud.cy + 11)
        hud.cursor.Visible = true
    else
        hud.cursor.Visible = false
    end
end

local function hud_snow_step()
    if not menu_open or not CFG.menu_snow then
        for i = 1, #hud.snow do
            hud.snow[i].Visible = false
        end
        return
    end
    local x, y, w, h = hud.x, hud.y, hud.w, hud.h
    for i = 1, #hud.snow do
        local flake = hud.flakes[i]
        flake.y = flake.y + flake.spd
        flake.x = flake.x + flake.drift
        if flake.y > h - 8 then
            flake.y = 36
            flake.x = 8 + ((i * 47) % (w - 16))
        end
        if flake.x < 4 then flake.x = w - 8 end
        if flake.x > w - 4 then flake.x = 6 end
        local draw = hud.snow[i]
        draw.Position = Vector2.new(x + flake.x, y + flake.y)
        draw.Visible = true
    end
end

local function mouse_pos()
    local mouse = LocalPlayer and LocalPlayer:GetMouse()
    if mouse and type(mouse.X) == "number" and type(mouse.Y) == "number" then
        return mouse.X, mouse.Y
    end
    return nil, nil
end

local function hud_poll_cursor()
    local mx, my = mouse_pos()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize
    local vw = vp and vp.X or 1920
    local vh = vp and vp.Y or 1080
    local locked = mx and my and math.abs(mx - vw * 0.5) < 4 and math.abs(my - vh * 0.5) < 4
    if mx and my and not locked then
        hud.cx, hud.cy = mx, my
        hud.soft = false
        hud.yaw, hud.pitch = nil, nil
        return
    end
    hud.soft = true
    if not menu_open or not cam then return end
    local lv = cam.CFrame.LookVector
    local yaw = math.atan2(lv.X, lv.Z)
    local pitch = math.asin(math.clamp(lv.Y, -1, 1))
    if hud.yaw then
        local dyaw = yaw - hud.yaw
        if dyaw > math.pi then dyaw = dyaw - math.pi * 2 end
        if dyaw < -math.pi then dyaw = dyaw + math.pi * 2 end
        local dpitch = pitch - hud.pitch
        if math.abs(dyaw) < 0.55 and math.abs(dpitch) < 0.55 then
            hud.cx = hud.cx + dyaw * 460
            hud.cy = hud.cy - dpitch * 460
        end
    end
    hud.yaw, hud.pitch = yaw, pitch
    if key_held then
        if key_held(0x25, 276) then hud.cx = hud.cx - 8 end
        if key_held(0x27, 275) then hud.cx = hud.cx + 8 end
        if key_held(0x26, 273) then hud.cy = hud.cy - 8 end
        if key_held(0x28, 274) then hud.cy = hud.cy + 8 end
    end
    if hud.cx < 0 then hud.cx = 0 end
    if hud.cy < 0 then hud.cy = 0 end
    if hud.cx > vw then hud.cx = vw end
    if hud.cy > vh then hud.cy = vh end
end

local function hud_apply(item)
    if not item then return end
    if item.key == "parry" then
        set_parry_enabled(not CFG.parry_enabled)
        last_event = CFG.parry_enabled and "parry ON" or "parry OFF"
    elseif item.key == "face" then
        CFG.facing_check = not CFG.facing_check
        last_event = CFG.facing_check and "facing ON" or "facing OFF"
    elseif item.key == "dodge" then
        CFG.auto_dodge = not CFG.auto_dodge
        last_event = CFG.auto_dodge and "auto dodge ON" or "auto dodge OFF"
    elseif item.key == "tune" then
        CFG.auto_tune = not CFG.auto_tune
        last_event = CFG.auto_tune and "auto tune ON" or "auto tune OFF"
    elseif item.key == "m1" then
        CFG.release_m1 = not CFG.release_m1
        save_keys()
        last_event = CFG.release_m1 and "M1 release ON" or "M1 release OFF"
        if notify then notify("Gakuran-K", last_event, 2) end
    elseif item.key == "lock" then
        toggle_lock()
    elseif item.key == "esp" then
        CFG.esp_enabled = not CFG.esp_enabled
        last_event = CFG.esp_enabled and "ESP ON" or "ESP OFF"
    elseif item.key == "names" then
        CFG.esp_names = not CFG.esp_names
    elseif item.key == "boxes" then
        CFG.esp_boxes = not CFG.esp_boxes
    elseif item.key == "health" then
        CFG.esp_health = not CFG.esp_health
    elseif item.key == "m2" then
        CFG.esp_m2 = not CFG.esp_m2
    elseif item.key == "snow" then
        CFG.menu_snow = not CFG.menu_snow
        last_event = CFG.menu_snow and "snow ON" or "snow OFF"
    elseif item.key == "save" then
        save_config()
        last_event = "config saved"
        if notify then notify("Gakuran-K", "Config saved", 2) end
    elseif item.key == "rebind" then
        binding_parry_toggle = true
        last_event = "press a new parry key"
    elseif item.key == "unload" then
        if type(_G.GakuranKStop) == "function" then _G.GakuranKStop() end
        return
    end
    if item.key ~= "rebind" and item.key ~= "lock" then
        save_config()
    end
    hud_dirty = true
end

local function hud_click(px, py)
    if not menu_open then return false end
    local x, y, w = hud.x, hud.y, hud.w
    if hud_inside(px, py, x + w - 32, y + 6, 22, 22) then
        menu_open = false
        hud_dirty = true
        return true
    end
    if hud_inside(px, py, x, y, w, 34) then
        hud.drag = true
        hud.dox = px - x
        hud.doy = py - y
        return true
    end
    local tabw = (w - 20) / 3
    for i = 1, 3 do
        local tx = x + 10 + (i - 1) * tabw
        if hud_inside(px, py, tx, y + 40, tabw - 6, 26) then
            hud.tab = i
            hud.hover = 0
            hud_dirty = true
            return true
        end
    end
    local items = hud_items()
    for i = 1, #items do
        local ry = y + hud.rowy + (i - 1) * hud.rowh
        if hud_inside(px, py, x + hud.rowx, ry, hud.roww, 26) then
            hud_apply(items[i])
            return true
        end
    end
    return hud_inside(px, py, x, y, w, hud.h)
end

local function hud_hover()
    local hover = 0
    if menu_open then
        local items = hud_items()
        for i = 1, #items do
            local ry = hud.y + hud.rowy + (i - 1) * hud.rowh
            if hud_inside(hud.cx, hud.cy, hud.x + hud.rowx, ry, hud.roww, 26) then
                hover = i
                break
            end
        end
    end
    if hover ~= hud.hover then
        hud.hover = hover
        hud_dirty = true
    end
end

local function toggle_menu()
    local now = os.clock()
    if now - last_menu_toggle < 0.22 then return end
    last_menu_toggle = now
    menu_open = not menu_open
    hud.drag = false
    hud_dirty = true
    hud_refresh()
end

_G.GakuranKMenuClick = function(px, py)
    if type(px) == "number" and type(py) == "number" then
        hud.cx, hud.cy = px, py
    end
    return hud_click(hud.cx, hud.cy)
end
_G.GakuranKMenuState = function()
    return menu_open, hud.x, hud.y, hud.cx, hud.cy, hud.tab, hud.soft, hud.drag
end

-- Matcha IsKeyDown / iskeypressed use Windows virtual-key codes.
-- InputBegan is unreliable here, so toggles are edge-polled.
local key_was = {}
local last_hotkey = 0

local function key_held(vk, rbx)
    if vk and type(iskeypressed) == "function" then
        local ok, down = pcall(iskeypressed, vk)
        if ok and down then return true end
    end
    if UIS and type(UIS.IsKeyDown) == "function" then
        if vk then
            local ok, down = pcall(function() return UIS:IsKeyDown(vk) end)
            if ok and down then return true end
        end
        if rbx and rbx ~= vk then
            local ok, down = pcall(function() return UIS:IsKeyDown(rbx) end)
            if ok and down then return true end
        end
    end
    return false
end

local function key_edge(id, down)
    local was = key_was[id] == true
    key_was[id] = down == true
    return down == true and not was
end

local function hotkey_ready()
    local now = os.clock()
    if now - last_hotkey < 0.16 then return false end
    last_hotkey = now
    return true
end

local function vk_to_store(vk)
    if vk == 0xBB or vk == 0x6B then return 61 end
    if vk == 0xBD then return 45 end
    if vk >= 0x30 and vk <= 0x39 then return vk end
    if vk >= 0x41 and vk <= 0x5A then return vk end
    if vk >= 0x70 and vk <= 0x7B then return vk + 170 end
    return vk
end

local function toggle_key_held()
    local k = CFG.parry_toggle_key
    if k == 61 or k == 43 or k == 270 or k == 187 or k == 107 then
        return key_held(0xBB, 61) or key_held(0x6B, 270) or key_held(nil, 43)
    end
    if k >= 65 and k <= 90 then
        return key_held(k, k) or key_held(nil, k + 32)
    end
    if k >= 97 and k <= 122 then
        return key_held(k - 32, k)
    end
    if k >= 48 and k <= 57 then
        return key_held(k, k)
    end
    if k >= 282 and k <= 293 then
        return key_held(k - 170, k)
    end
    if k >= 112 and k <= 123 then
        return key_held(k, k + 170)
    end
    return key_held(k, k)
end

local function do_release_toggle()
    CFG.release_m1 = not CFG.release_m1
    save_keys()
    last_event = CFG.release_m1 and "M1 release ON" or "M1 release OFF"
    hud_dirty = true
    if notify then notify("Gakuran-K", last_event, 2) end
end

local function do_parry_toggle()
    set_parry_enabled(not CFG.parry_enabled)
    last_event = CFG.parry_enabled and "parry ON" or "parry OFF"
    hud_dirty = true
end

task.spawn(function()
    while running do
        local okmenu, menuerr = pcall(function()
            hud_poll_cursor()
            if hud.drag then
                if mouse_down then
                    hud.x = hud.cx - hud.dox
                    hud.y = hud.cy - hud.doy
                    hud_dirty = true
                else
                    hud.drag = false
                end
            end
            local down = type(ismouse1pressed) == "function" and ismouse1pressed()
            if menu_open and down and not mouse_down and not binding_parry_toggle then
                hud_click(hud.cx, hud.cy)
            end
            mouse_down = down == true
            hud_hover()
            hud_refresh()
            hud_snow_step()
        end)
        if not okmenu then
            print("[Gakuran-K] menu error " .. tostring(menuerr))
        end
        task.wait(menu_open and 0.03 or 0.20)
    end
end)

task.spawn(function()
    while running do
        _G.GakuranKPoll = os.clock()
        local okpoll, pollerr = pcall(function()
        local insert_down_now = key_held(0x2D, 277)
        if key_edge("insert", insert_down_now) then
            toggle_menu()
        end
        insert_down = insert_down_now

        if binding_parry_toggle then
            if key_edge("esc", key_held(0x1B, 27)) then
                binding_parry_toggle = false
                last_event = "rebind cancelled"
                hud_dirty = true
            else
                for vk = 8, 254 do
                    if vk ~= 0x1B and vk ~= 0x2D and vk ~= 0x77 then
                        if key_edge("bind" .. vk, key_held(vk, nil)) then
                            local store = vk_to_store(vk)
                            if apply_parry_toggle_key(store, key_name(store)) then
                                binding_parry_toggle = false
                                last_event = "auto parry toggle  " .. CFG.parry_toggle_name
                                hud_dirty = true
                            end
                            break
                        end
                    else
                        key_was["bind" .. vk] = key_held(vk, nil)
                    end
                end
            end
        else
            if key_edge("lock", key_held(0x58, 120) or key_held(nil, 88)) and hotkey_ready() then
                toggle_lock()
            end
            if key_edge("minus", key_held(0xBD, 189) or key_held(nil, 95)) and hotkey_ready() then
                do_release_toggle()
            end
            if key_edge("parry", toggle_key_held()) and hotkey_ready() then
                do_parry_toggle()
            end
            if CFG.parry_toggle_key ~= 286 and CFG.parry_toggle_key ~= 118 then
                if key_edge("esp", key_held(0x76, 286) or key_held(nil, 288)) and hotkey_ready() then
                    CFG.esp_enabled = not CFG.esp_enabled
                    hud_dirty = true
                end
            end
        end
        end)
        if not okpoll then
            print("[Gakuran-K] key poll error " .. tostring(pollerr))
        end
        task.wait(0.06)
    end
end)

local function stop_all()
    if not running then return end
    running = false
    CFG.parry_enabled = false
    BlockEnd()
    for i = 1, #connections do
        pcall(function() connections[i]:Disconnect() end)
    end
    for i = 1, #drawings do
        pcall(function() drawings[i]:Remove() end)
    end
    drawings = {}
    print("[Gakuran-K] stopped")
    if notify then notify("Gakuran-K", "Stopped", 3) end
end
_G.GakuranKStop = stop_all
_G.GakuranKStats = Stats
_G.gakukStop = stop_all

-- ESP: reused drawings. Collector is slow, renderer only projects.
local POOL = 24
local targets = {}
local pool = {}
for i = 1, POOL do
    local box = mk_sq(false, 2)
    local style = mk_tx(12, true)
    local name = mk_tx(13, true)
    local hpbg = mk_sq(true, 1)
    local hpfill = mk_sq(true, 1)
    local hptext = mk_tx(12, true)
    local m2bg = mk_sq(true, 1)
    local m2fill = mk_sq(true, 1)
    pool[i] = {
        box = box, style = style, name = name,
        hpbg = hpbg, hpfill = hpfill, hptext = hptext,
        m2bg = m2bg, m2fill = m2fill,
        last = "", last_style = "", last_hp = "",
    }
end

for i = 1, 24 do
    screen_cache[i] = { userId = 0, name = "", dist = 0, sx = nil, sy = nil }
end

local function hide_slot(e)
    e.box.Visible = false
    e.style.Visible = false
    e.name.Visible = false
    e.hpbg.Visible = false
    e.hpfill.Visible = false
    e.hptext.Visible = false
    e.m2bg.Visible = false
    e.m2fill.Visible = false
end

local TARGET_POOL = {}
local function take_target(i)
    local t = TARGET_POOL[i]
    if not t then
        t = {}
        TARGET_POOL[i] = t
    end
    return t
end

local COL_BOX = Color3.fromRGB(214, 72, 58)
local COL_LOCK = Color3.fromRGB(232, 176, 92)
local COL_NAME = Color3.fromRGB(246, 236, 226)
local COL_HPBG = Color3.fromRGB(18, 14, 14)
local COL_HP = Color3.fromRGB(255, 255, 255)
local COL_M2BG = Color3.fromRGB(18, 14, 14)
local COL_M2_READY = Color3.fromRGB(255, 150, 40)
local COL_M2_CD = Color3.fromRGB(220, 48, 42)
local HEAD_OFF = Vector3.new(0, 0.7, 0)
local FOOT_OFF = Vector3.new(0, 3.2, 0)

task.spawn(function()
    while running do
        local n = 0
        local me = resolve_char(LocalPlayer)
        local my_root = me and me:FindFirstChild("HumanoidRootPart")
        if my_root then
            local my_pos = my_root.Position
            local maxd = math.min(90, math.max(CFG.esp_max_dist, CFG.lock_range))
            refresh_bodies()
            local me_char = resolve_char(LocalPlayer)
            local me_head = me_char and me_char:FindFirstChild("Head")
            local me_hum = me_char and me_char:FindFirstChild("Humanoid")
            if me_head and my_root and me_hum and me_hum.Health > 0 then
                n = n + 1
                local t = take_target(n)
                local hp = me_hum.Health
                local maxhp = math.max(me_hum.MaxHealth, 1)
                local style = combat_style_name(me_char)
                local frac, ready, remain, dur = m2_recovery(me_char)
                t.userId = LocalPlayer.UserId
                t.key = LocalPlayer.UserId
                t.npc = false
                t.name = LocalPlayer.Name
                t.head = me_head
                t.root = my_root
                t.hum = me_hum
                t.dist = 0
                t.hp = hp
                t.maxhp = maxhp
                t.self = true
                t.locked = false
                t.style = pretty_style(style)
                t.style_col = rarity_color(style)
                t.m2_frac = frac or 1
                t.m2_ready = ready ~= false
                t.m2_remain = remain or 0
                t.m2_dur = dur or 7
                t.label = LocalPlayer.Name
            end
            local ranked = {}
            for id, row in pairs(body_cache) do
                local root = row.root
                local hum = row.hum
                local head = row.head
                if root and hum and head and hum.Health > 0 then
                    local d = (root.Position - my_pos).Magnitude
                    if d <= maxd then
                        ranked[#ranked + 1] = { id = id, row = row, d = d }
                    end
                end
            end
            table.sort(ranked, function(a, b) return a.d < b.d end)
            local cap = math.min(#ranked, POOL - 1)
            for ri = 1, cap do
                local item = ranked[ri]
                local row = item.row
                local d = item.d
                local char = row.char
                local head = row.head
                local root = row.root
                local hum = row.hum
                if char and head and root and hum then
                        n = n + 1
                        local t = take_target(n)
                        local hp = hum.Health
                        local maxhp = math.max(hum.MaxHealth, 1)
                        local style = combat_style_name(char)
                        local frac, ready, remain, dur = m2_recovery(char)
                        local st = M2State[tostring(char.Name or "?")]
                        t.userId = item.id
                        t.key = item.id
                        t.npc = false
                        t.name = row.name or char.Name
                        t.head = head
                        t.root = root
                        t.hum = hum
                        t.dist = d
                        t.hp = hp
                        t.maxhp = maxhp
                        t.self = false
                        t.locked = Lock.key == item.id
                        t.style = pretty_style(style)
                        t.style_col = rarity_color(style)
                        t.m2_frac = frac or 1
                        t.m2_ready = ready ~= false
                        t.m2_remain = remain or 0
                        t.m2_dur = dur or 7
                        t.m2_started = st and st.started or nil
                        t.m2_cooling = st and st.cooling == true
                        local label = (row.name or char.Name) .. "  " .. math.floor(d)
                        if t.locked then label = "locked  " .. label end
                        t.label = label
                end
            end
            local npcs = refresh_npcs(false)
            for i = 1, #npcs do
                local char = npcs[i]
                local root, head, pos = combat_anchor(char)
                local hum = char and char:FindFirstChild("Humanoid")
                if pos and hum and hum.Health > 0 then
                    local d = (pos - my_pos).Magnitude
                    if d <= maxd and n < POOL then
                        n = n + 1
                        local t = take_target(n)
                        local key = npc_key(char)
                        local hp = hum.Health
                        local maxhp = math.max(hum.MaxHealth, 1)
                        local style = combat_style_name(char)
                        local frac, ready, remain, dur = m2_recovery(char)
                        local st = M2State[tostring(char.Address or char.Name or "?")]
                        t.userId = key
                        t.key = key
                        t.npc = true
                        t.name = char.Name
                        t.head = head
                        t.root = root
                        t.pos = pos
                        t.hum = hum
                        t.dist = d
                        t.hp = hp
                        t.maxhp = maxhp
                        t.self = false
                        t.locked = Lock.key == key or (Lock.npc and Lock.name == char.Name)
                        t.style = pretty_style(style or "NPC")
                        t.style_col = rarity_color(style)
                        t.m2_frac = frac or 1
                        t.m2_ready = ready ~= false
                        t.m2_remain = remain or 0
                        t.m2_dur = dur or 7
                        t.m2_started = st and st.started or nil
                        t.m2_cooling = st and st.cooling == true
                        local label = char.Name .. "  " .. math.floor(d)
                        if t.locked then label = "locked  " .. label end
                        t.label = label
                    end
                end
            end
        end
        for i = n + 1, #targets do targets[i] = nil end
        for i = 1, n do targets[i] = TARGET_POOL[i] end
        if Lock.key and not locked_player() then
            Lock.miss = (Lock.miss or 0) + 1
            if Lock.miss >= 4 then
                set_lock(nil)
            end
        elseif Lock.key then
            Lock.miss = 0
        end
        task.wait(0.55)
    end
end)

connections[#connections + 1] = UIS.InputBegan:Connect(function(input)
    if not running then return end
    local key = input and input.KeyCode
    if type(key) ~= "number" then
        key = tonumber(key)
        if not key and input and input.KeyCode then
            local ok, value = pcall(function() return input.KeyCode.Value end)
            if ok then key = tonumber(value) end
        end
    end
    if type(key) ~= "number" then return end
    local insert_held = type(iskeypressed) == "function" and iskeypressed(0x2D)
    local minus_held = type(iskeypressed) == "function" and iskeypressed(0xBD)
    if key == 277 or (key == 45 and insert_held and not minus_held) then
        toggle_menu()
        return
    end
    if binding_parry_toggle then
        if key == 27 or key == 0x1B then
            binding_parry_toggle = false
            last_event = "rebind cancelled"
            hud_dirty = true
            return
        end
        local store = key
        if key >= 0x70 and key <= 0x7B then store = key + 170 end
        if key == 0xBB or key == 0x6B then store = 61 end
        if apply_parry_toggle_key(store, key_name(store)) then
            binding_parry_toggle = false
            last_event = "auto parry toggle  " .. CFG.parry_toggle_name
            hud_dirty = true
        end
        return
    end
    if not hotkey_ready() then return end
    if key == 88 or key == 120 or key == 0x58 then
        toggle_lock()
        return
    end
    if key == 189 or key == 95 or key == 0xBD or (key == 45 and not insert_held) then
        do_release_toggle()
        return
    end
    local toggle_key = CFG.parry_toggle_key
    local letter_alias = (toggle_key >= 65 and toggle_key <= 90 and key == toggle_key + 32)
        or (toggle_key >= 97 and toggle_key <= 122 and key == toggle_key - 32)
    local equals_alias = (toggle_key == 61 or toggle_key == 43 or toggle_key == 270 or toggle_key == 187)
        and (key == 61 or key == 43 or key == 270 or key == 187 or key == 0xBB or key == 0x6B)
    if key == toggle_key or letter_alias or equals_alias then
        do_parry_toggle()
        return
    end
    if (key == 286 or key == 288 or key == 0x76) and CFG.parry_toggle_key ~= 286 then
        CFG.esp_enabled = not CFG.esp_enabled
        hud_dirty = true
        return
    end
end)

local combat_scan_at = 0
connections[#connections + 1] = RunService.Heartbeat:Connect(function()
    local okhb, hberr = pcall(function()
        if not running or (not CFG.parry_enabled and not CFG.auto_dodge) then return end
        local nowhb = os.clock()
        if nowhb - combat_scan_at < 0.02 then return end
        combat_scan_at = nowhb
        local me = resolve_char(LocalPlayer)
        local my_root = me and me:FindFirstChild("HumanoidRootPart")
        local my_hum = me and me:FindFirstChild("Humanoid")
        if not my_root or not my_hum or my_hum.Health <= 0 then return end
        local my_pos = my_root.Position
        local green = false
        local parry_shut = false
        pcall(function()
            green = me:GetAttribute("Greenzone") == true
            parry_shut = me:GetAttribute("ParryWindowDisabled") == true
                or me:GetAttribute("Grappling") == true
                or me:GetAttribute("GuardBroken") == true
                or me:GetAttribute("BlockCooldown") == true
        end)
        if green then
            if last_event ~= "greenzone: parry blocked" then
                last_event = "greenzone: parry blocked"
                hud_dirty = true
            end
        end
        scan_xmas_projectiles(my_pos, my_root)
        if os.clock() - anim_id_cache_at > 2.5 then
            anim_id_cache_at = os.clock()
            for k in pairs(anim_id_cache) do anim_id_cache[k] = nil end
        end
        local live = {}
        local fighters = refresh_near(my_pos)
        for fi = 1, #fighters do
                local char = fighters[fi]
                local root, _, pos = combat_anchor(char)
                local hum = char and char:FindFirstChild("Humanoid")
                if pos and hum and hum.Health > 0 then
                    local d = (pos - my_pos).Magnitude
                    local reach = parry_range_for(char)
                    local style_now = style_key(char)
                    if d <= math.max(18, reach) then
                        local tracks, tn = get_tracks(char, true)
                        local style = style_now
                        for i = 1, tn do
                            local track = tracks[i]
                            live[track.Address] = true
                            local now = os.clock()
                            local info = track.info
                            local use = info
                            if info and info.Heavy then
                                local mk = tostring(char.Address or char.Name or "?")
                                local st = M2State[mk]
                                if not st or not st.cooling then
                                    M2State[mk] = { cooling = true, started = os.clock(), duration = m2_duration(char) }
                                end
                                local delay, hold, extra = m2_timing(style, char, track.Speed)
                                use = {
                                    Style = info.Style,
                                    DisplayName = info.DisplayName,
                                    ReactionTime = delay,
                                    ParryTime = hold,
                                    Heavy = true,
                                    MultiHits = extra,
                                    ParryFunction = info.ParryFunction,
                                    Counter = info.Counter,
                                }
                            end
                            if use and not use.Heavy and info then
                                local rt, hold = m1_timing(style, info.DisplayName, track.Speed)
                                if rt then
                                    use = {
                                        Style = info.Style,
                                        DisplayName = info.DisplayName,
                                        ReactionTime = rt,
                                        ParryTime = hold,
                                        Heavy = false,
                                        ParryFunction = info.ParryFunction,
                                        Counter = info.Counter,
                                    }
                                end
                            end
                            local aid = string.match(tostring(track.AnimationId or ""), "%d+")
                            if aid == GRINCH_M2 or aid == SANTA_M2 then
                                use = nil
                            end
                            if aid == "113723231962801" then
                                local blocked = false
                                pcall(function() blocked = char:GetAttribute("Blocking") == true end)
                                if blocked then use = nil end
                            end
                            local dodge_this = should_dodge(use or info, track.AnimationId, char)
                            local react = can_react_to(char, d)
                            if dodge_this and react then
                                local dodge_info = use or info or { Style = style ~= "" and style or "Grab", DisplayName = "M2", Heavy = true }
                                local reg = sx(track.Address, track, now, track.TimePosition, dodge_info)
                                if not reg.Noted then
                                    reg.Noted = true
                                    Stats.seen = Stats.seen + 1
                                    last_event = "seen " .. tostring(dodge_info.Style) .. " " .. tostring(dodge_info.DisplayName)
                                    hud_dirty = true
                                end
                                if not reg.Processed then
                                    reg.Processed = true
                                    do_dodge(dodge_info)
                                    hud_dirty = true
                                end
                            elseif use and react then
                            local reg = sx(track.Address, track, now, track.TimePosition, use)
                            if not reg.Noted then
                                reg.Noted = true
                                Stats.seen = Stats.seen + 1
                                last_event = "seen " .. use.Style .. " " .. use.DisplayName
                                hud_dirty = true
                            end
                            local rt = use.ReactionTime or 0.10
                            if not reg.Processed and now >= reg.BlockStart - 0.001 and now <= reg.BlockExpire then
                                if use.Heavy or not root or facing_ok(my_root, root) then
                                    reg.Processed = true
                                    if green then
                                        last_event = "greenzone: parry blocked"
                                    elseif parry_shut and CFG.auto_dodge then
                                        do_dodge(use)
                                    elseif CFG.parry_enabled then
                                        if (not use.Heavy) and use.Counter and CFG.auto_counter and CFG.counter_styles[use.Style] then
                                            do_counter(use)
                                        else
                                            do_parry(use)
                                        end
                                    end
                                    if not use.Heavy and use.Style ~= "Jin" then
                                        pcall(tune_learn, use, root and root.Size.Y or 5, rt)
                                    end
                                    hud_dirty = true
                                end
                            elseif not reg.Processed and now > reg.BlockExpire then
                                reg.Processed = true
                            end
                            if use.MultiHits and not reg.MultiDone then
                                local ping = 0
                                if type(GetPingValue) == "function" then
                                    local okp, p = pcall(GetPingValue)
                                    if okp and type(p) == "number" then ping = math.clamp(p / 1000, 0, 0.32) end
                                end
                                reg.MultiIndex = reg.MultiIndex or 1
                                local hit_t = use.MultiHits[reg.MultiIndex]
                                if hit_t then
                                    local t2 = reg.StartTime + math.max(0.04, hit_t - ping * 0.5)
                                    if now >= t2 and now <= t2 + 0.16 then
                                        reg.MultiIndex = reg.MultiIndex + 1
                                        if CFG.parry_enabled then
                                            do_parry(use)
                                        end
                                        hud_dirty = true
                                    elseif now > t2 + 0.16 then
                                        reg.MultiIndex = reg.MultiIndex + 1
                                    end
                                end
                                if not use.MultiHits[reg.MultiIndex] then
                                    reg.MultiDone = true
                                end
                            end
                            end
                        end
                    end
                end
        end
        if CFG.auto_dodge then
            for fi = 1, #fighters do
                    local char = fighters[fi]
                    local root, _, pos = combat_anchor(char)
                    if char and pos and char:GetAttribute("CQCRingActive") == true then
                        local target = char:GetAttribute("CQCRingTarget")
                        local aimed = target == LocalPlayer.Name or target == me.Name
                        local d = (pos - my_pos).Magnitude
                        if aimed and can_react_to(char, d) then
                            do_dodge({ Style = "CQC", DisplayName = "V2 ring" })
                        end
                    end
            end
        end
        local sweep = os.clock()
        for addr, reg in pairs(Registry) do
            if live[addr] then
                reg.LostAt = nil
            else
                reg.LostAt = reg.LostAt or sweep
                if sweep - reg.LostAt > 0.12 then
                    Registry[addr] = nil
                end
            end
        end
    end)
    if not okhb then
        last_event = "parry error"
        warn("[Gakuran-K] " .. tostring(hberr))
    end
end)

local last_drawn = 0
connections[#connections + 1] = RunService.RenderStepped:Connect(function()
    if not running then return end
    local list = targets
    local n = 0
    local sc = 0
    local show = CFG.esp_enabled
    for i = 1, #list do
        local t = list[i]
        if t then
        local head = t.head
        local root = t.root
        local hp = (head and head.Position) or t.pos
        local rp = (root and root.Position) or t.pos
        if hp and rp then
                local top, v1 = WorldToScreen(hp + HEAD_OFF)
                local bot, v2 = WorldToScreen(rp - FOOT_OFF)
                sc = sc + 1
                local slot = screen_cache[sc]
                if not slot then
                    slot = { userId = 0, name = "", dist = 0, sx = nil, sy = nil }
                    screen_cache[sc] = slot
                end
                slot.userId = t.key or t.userId
                slot.key = t.key or t.userId
                slot.name = t.name
                slot.npc = t.npc == true
                slot.dist = t.dist
                slot.sx = top and top.X or nil
                slot.sy = top and top.Y or nil
                if (show or t.locked or t.self) and n < POOL and v1 and v2 then
                    n = n + 1
                    local e = pool[n]
                    local h = bot.Y - top.Y
                    if h < 8 then h = 8 end
                    local w = h * 0.5
                    local x = top.X - w * 0.5
                    local locked = t.locked
                    if (CFG.esp_boxes or locked) and not t.self then
                        e.box.Position = Vector2.new(x, top.Y)
                        e.box.Size = Vector2.new(w, h)
                        e.box.Color = locked and COL_LOCK or COL_BOX
                        e.box.Thickness = locked and 2 or 1
                        e.box.Visible = true
                    else
                        e.box.Visible = false
                    end
                    local style_text = t.style or "?"
                    if CFG.esp_names or locked or t.self then
                        if e.last_style ~= style_text then
                            e.style.Text = style_text
                            e.last_style = style_text
                        end
                        e.style.Position = Vector2.new(top.X, top.Y - 30)
                        e.style.Color = t.style_col or COL_NAME
                        e.style.Visible = true
                    else
                        e.style.Visible = false
                    end
                    if CFG.esp_names or locked then
                        local text = CFG.esp_names and t.label or "locked"
                        if e.last ~= text then
                            e.name.Text = text
                            e.last = text
                        end
                        e.name.Position = Vector2.new(top.X, top.Y - 15)
                        e.name.Color = locked and COL_LOCK or COL_NAME
                        e.name.Visible = true
                    else
                        e.name.Visible = false
                    end
                    local barW = math.max(36, w)
                    local barX = top.X - barW * 0.5
                    if CFG.esp_health then
                        local hp_now = t.hum and t.hum.Health or t.hp
                        local maxhp = math.max(t.hum and t.hum.MaxHealth or t.maxhp, 1)
                        local frac = math.clamp(hp_now / maxhp, 0, 1)
                        local hp_text = math.floor(hp_now + 0.5) .. "/" .. math.floor(maxhp + 0.5)
                        e.hpbg.Position = Vector2.new(barX, bot.Y + 3)
                        e.hpbg.Size = Vector2.new(barW, 4)
                        e.hpbg.Color = COL_HPBG
                        e.hpbg.Visible = true
                        e.hpfill.Position = Vector2.new(barX, bot.Y + 3)
                        e.hpfill.Size = Vector2.new(math.max(1, barW * frac), 4)
                        e.hpfill.Color = COL_HP
                        e.hpfill.Visible = frac > 0
                        if e.last_hp ~= hp_text then
                            e.hptext.Text = hp_text
                            e.last_hp = hp_text
                        end
                        e.hptext.Position = Vector2.new(top.X, bot.Y + 8)
                        e.hptext.Color = COL_HP
                        e.hptext.Visible = true
                    else
                        e.hpbg.Visible = false
                        e.hpfill.Visible = false
                        e.hptext.Visible = false
                    end
                    if CFG.esp_m2 then
                        local m2_frac = t.m2_frac or 1
                        local m2_ready = t.m2_ready ~= false
                        if t.m2_cooling and t.m2_started and t.m2_dur and t.m2_dur > 0 then
                            m2_frac = math.clamp((os.clock() - t.m2_started) / t.m2_dur, 0, 1)
                            m2_ready = false
                        end
                        if m2_ready then m2_frac = 1 end
                        local m2y = CFG.esp_health and (bot.Y + 22) or (bot.Y + 3)
                        e.m2bg.Position = Vector2.new(barX, m2y)
                        e.m2bg.Size = Vector2.new(barW, 4)
                        e.m2bg.Color = COL_M2BG
                        e.m2bg.Visible = true
                        e.m2fill.Position = Vector2.new(barX, m2y)
                        e.m2fill.Size = Vector2.new(math.max(1, barW * m2_frac), 4)
                        e.m2fill.Color = m2_ready and COL_M2_READY or COL_M2_CD
                        e.m2fill.Visible = m2_frac > 0
                    else
                        e.m2bg.Visible = false
                        e.m2fill.Visible = false
                    end
                end
        end
        end
    end
    screen_n = sc
    if n < last_drawn then
        for i = n + 1, last_drawn do hide_slot(pool[i]) end
    end
    last_drawn = n
end)

_G.GakuranKCfg = CFG
print("[Gakuran-K] loaded  menu  parry ON  dodge ON  10st  lock target only  " .. tostring(CFG.parry_toggle_name) .. " toggle  save config  unload  m2scan " .. tostring(M2_SCANNED))
if notify then notify("Gakuran-K", "Loaded. Insert opens the menu. Save config and Change keybind are in Misc.", 4) end
CFG.lock_only = true
last_event = "10 studs  lock target only"
hud_refresh()
