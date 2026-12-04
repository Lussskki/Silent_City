-- Silent City: decorative lift shafts (drawn procedurally, pixel scale 2 in Godot)
local ROOT = "D:/Godot Games/silent-city-steam/"
math.randomseed(1337)
app.fs.makeAllDirectories(ROOT .. "art_source/lift_shafts_v1")

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function mix(a, b, t)
  return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end

-- palette (sampled from wooden_lift_pixel.png and cliff dirt tiles)
local OUT   = {20, 14, 16}
local WD    = {46, 28, 24}
local WM    = {81, 52, 43}
local WL    = {97, 63, 51}
local WH    = {124, 84, 64}
local BACK1 = {50, 32, 27}
local BACK2 = {56, 36, 30}
local SEAM  = {28, 18, 16}
local IRON  = {44, 48, 60}
local IRONL = {84, 92, 108}
local IROND = {26, 28, 36}
local BOLT  = {150, 156, 170}
local DIRT  = {62, 39, 33}
local DIRTL = {83, 54, 43}
local DIRTD = {43, 28, 27}
local DOUT  = {20, 18, 20}
local STONE = {74, 76, 72}
local STONEL= {117, 116, 102}
local FOG   = {7, 9, 16}
local GLOW  = {40, 110, 150}
local ICE   = {70, 170, 210}
local ICEL  = {170, 236, 250}
local ICED  = {32, 80, 120}

local function make(cfg)
  local W, H = cfg.w, cfg.h
  local px = {}
  local function set(x, y, c, a)
    if x < 0 or y < 0 or x >= W or y >= H then return end
    px[y * W + x] = { c[1], c[2], c[3], a or 255 }
  end
  local function get(x, y) return px[y * W + x] end

  local hx0, hx1, hy0, hy1 = cfg.hx0, cfg.hx1, 0, cfg.hy1
  local function inHole(x, y) return x >= hx0 and x < hx1 and y >= hy0 and y < hy1 end

  -- 1. back wall planks
  for y = hy0, hy1 - 1 do
    for x = hx0, hx1 - 1 do
      local k = math.floor((x - hx0) / 10)
      local c = (k % 2 == 0) and BACK1 or BACK2
      if (x - hx0) % 10 == 0 then c = SEAM end
      if math.random() < 0.035 then c = SEAM end
      set(x, y, c)
    end
  end
  -- plank end joints (short horizontal seams staggered)
  for k = 0, math.floor((hx1 - hx0) / 10) do
    local jy = (k * 37) % 60 + 8
    while jy < hy1 do
      for x = hx0 + k * 10 + 1, math.min(hx0 + k * 10 + 9, hx1 - 1) do set(x, jy, SEAM) end
      jy = jy + 60
    end
  end

  -- beam rows
  local beams = {}
  local by = cfg.firstBeam
  while by < hy1 - 10 do beams[#beams + 1] = by; by = by + cfg.beamGap end

  -- 2. diagonal braces in each bay (alternating), behind beams
  local function thickLine(x0, y0, x1, y1)
    local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0))
    for i = 0, n do
      local x = math.floor(x0 + (x1 - x0) * i / n + 0.5)
      local y = math.floor(y0 + (y1 - y0) * i / n + 0.5)
      for d = -3, 3 do
        local c = WM
        if d == -3 or d == 3 then c = OUT elseif d == -2 then c = WL elseif d == 2 then c = WD end
        if inHole(x, y + d) then set(x, y + d, c) end
      end
    end
  end
  for i = 1, #beams - 1 do
    local ya, yb = beams[i] + 7, beams[i + 1] - 1
    if i % 2 == 1 then thickLine(hx0 + 8, yb - 3, hx1 - 9, ya + 3)
    else thickLine(hx0 + 8, ya + 3, hx1 - 9, yb - 3) end
  end

  -- 3. cross beams
  local beamRows = { OUT, WH, WL, WL, WM, WM, WD, OUT }
  for _, y0 in ipairs(beams) do
    for r = 1, #beamRows do
      for x = hx0, hx1 - 1 do
        local c = beamRows[r]
        if r > 1 and r < #beamRows and math.random() < 0.06 then c = WD end
        set(x, y0 + r - 1, c)
      end
    end
    -- shadow under beam
    for x = hx0, hx1 - 1 do
      local p = get(x, y0 + 8)
      if p then set(x, y0 + 8, mix(p, FOG, 0.55)) end
    end
  end

  -- 4. side timbers
  local postRows = { OUT, WL, WH, WL, WM, WM, WD, OUT }
  local function post(x0, flip)
    for y = hy0, hy1 - 1 do
      for i = 1, 8 do
        local idx = flip and (9 - i) or i
        local c = postRows[idx]
        if idx > 1 and idx < 8 and (y * 7 + i * 3) % 23 == 0 then c = WD end
        set(x0 + i - 1, y, c)
      end
    end
  end
  post(hx0, false)
  post(hx1 - 8, true)

  -- 5. iron guide rails behind the chains, bolted to every beam
  for _, rx in ipairs(cfg.rails) do
    for y = hy0, hy1 - 1 do
      set(rx - 2, y, IROND); set(rx - 1, y, IRONL); set(rx, y, IRON); set(rx + 1, y, IRON); set(rx + 2, y, IROND)
    end
    for _, y0 in ipairs(beams) do
      for yy = y0 + 2, y0 + 5 do for xx = rx - 4, rx + 4 do set(xx, yy, IROND) end end
      set(rx - 3, y0 + 3, BOLT); set(rx + 3, y0 + 3, BOLT)
      set(rx - 3, y0 + 4, IRONL); set(rx + 3, y0 + 4, IRONL)
    end
  end

  -- 6. depth fog, top shadow, cave glow
  for y = hy0, hy1 - 1 do
    local t = clamp((y - cfg.fogStart) / (hy1 - cfg.fogStart), 0, 1)
    local f = clamp(t ^ 1.25 * cfg.fogMax, 0, 1)
    local top = clamp(1 - (y - hy0) / 14, 0, 1) * 0.6
    if cfg.fogUp then
      f = clamp((1 - y / hy1) ^ 1.4 * cfg.fogMax, 0, 1)
      top = clamp(1 - (hy1 - 1 - y) / 10, 0, 1) * 0.5
    end
    for x = hx0, hx1 - 1 do
      local p = get(x, y)
      if p then
        local c = mix(p, FOG, math.max(f, top))
        if cfg.glow then
          local g = clamp((y - (hy1 - 70)) / 70, 0, 1) ^ 2
          local cx = (hx0 + hx1) / 2
          local hz = 1 - clamp(math.abs(x - cx) / ((hx1 - hx0) * 0.6), 0, 1)
          c = mix(c, GLOW, g * (0.25 + 0.3 * hz))
        end
        set(x, y, c)
      end
    end
  end

  -- 7. cave hint: ice crystals and icicles at the bottom (outer shaft only)
  if cfg.glow then
    local function shard(bx, by2, w, h, lean)
      for yy = 0, h - 1 do
        local hw = math.floor((w / 2) * (yy / h) + 0.5)
        local cx = bx + math.floor(lean * (h - yy) / h + 0.5)
        for xx = -hw, hw do
          local c = ICE
          if xx == -hw then c = ICED elseif xx == hw then c = ICED elseif xx < 0 then c = ICEL end
          set(cx + xx, by2 - h + yy, c)
        end
        set(cx - hw - 1, by2 - h + yy, ICED); set(cx + hw + 1, by2 - h + yy, ICED)
      end
    end
    local base = hy1
    shard(hx0 + 14, base, 6, 14, 1); shard(hx0 + 22, base, 8, 22, -2); shard(hx0 + 31, base, 5, 11, 2)
    shard(hx1 - 16, base, 7, 18, -1); shard(hx1 - 26, base, 5, 12, 2); shard(hx1 - 9, base, 4, 9, -1)
    local cx = math.floor((hx0 + hx1) / 2)
    shard(cx - 6, base, 4, 8, 1); shard(cx + 4, base, 5, 12, -1); shard(cx + 13, base, 3, 6, 0)
    -- icicles under the last beam
    local lb = beams[#beams] + 8
    for x = hx0 + 10, hx1 - 10, 9 do
      local len = 3 + (x * 13) % 7
      for i = 0, len - 1 do
        set(x, lb + i, (i < len - 1) and ICE or ICEL)
        if i < len / 2 then set(x + 1, lb + i, ICED) end
      end
    end
  end

  -- 8. dirt walls and bottom lip (outer shaft only)
  if cfg.dirt then
    local tile = Image{ fromFile = ROOT .. "Sprites/Tiles/Tile (6).png" }
    local pc = app.pixelColor
    local function dirtColor(x, y)
      local v = tile:getPixel((x * 2 + 5) % 96 + 4, (y * 2 + 9) % 116 + 4)
      if pc.rgbaA(v) < 200 then return DIRT end
      return { pc.rgbaR(v), pc.rgbaG(v), pc.rgbaB(v) }
    end
    for y = 0, H - 1 do
      for x = 0, W - 1 do
        if not inHole(x, y) then
          local bottom = H - 4 + math.floor(2 * math.sin(x * 0.13) + math.sin(x * 0.31) + 0.5)
          if y <= bottom then
            local c = dirtColor(x, y)
            if y >= bottom - 1 then c = DOUT
            elseif y >= bottom - 8 then c = mix(c, DIRTD, 0.7) end
            set(x, y, c)
          end
        end
      end
    end
    -- outline around the hole mouth
    for y = 0, hy1 do
      set(hx0 - 1, y, DOUT); set(hx0 - 2, y, DOUT); set(hx1, y, DOUT); set(hx1 + 1, y, DOUT)
    end
    for x = hx0 - 2, hx1 + 1 do set(x, hy1, DOUT); set(x, hy1 + 1, DOUT) end
    -- dark speckles and a few stones
    local stones = { {8, 40}, {20, 120}, {12, 200}, {W - 12, 70}, {W - 22, 160}, {W - 10, 225}, {60, hy1 + 7}, {150, hy1 + 9}, {205, hy1 + 6} }
    for _, s in ipairs(stones) do
      local x, y = s[1], s[2]
      if not inHole(x, y) then
        for yy = -1, 1 do for xx = -2, 2 do set(x + xx, y + yy, STONE) end end
        set(x - 1, y - 1, STONEL); set(x, y - 1, STONEL)
        for xx = -2, 2 do set(x + xx, y + 2, DOUT) end
      end
    end
  end

  -- write sprite
  if cfg.bottomEdge then
    for x = 0, W - 1 do set(x, H - 1, OUT); set(x, H - 2, OUT) end
  end

  local spr = Sprite(W, H, ColorMode.RGB)
  local img = Image(W, H, ColorMode.RGB)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local p = px[y * W + x]
      if p then img:drawPixel(x, y, app.pixelColor.rgba(math.floor(p[1]), math.floor(p[2]), math.floor(p[3]), p[4])) end
    end
  end
  spr.cels[1].image = img
  spr.layers[1].name = "shaft"
  spr:saveAs(ROOT .. cfg.ase)
  spr:saveCopyAs(ROOT .. cfg.png)
  print("saved " .. cfg.png .. " " .. W .. "x" .. H)
  spr:close()
end

-- Outer Graveyard: shaft into the cave (world 5232..5768 x 878..1394)
make{ w = 268, h = 258, hx0 = 34, hx1 = 234, hy1 = 240, rails = {66, 201},
      firstBeam = 22, beamGap = 46, fogStart = 30, fogMax = 0.9, glow = true, dirt = true,
      ase = "art_source/lift_shafts_v1/lift_shaft_cave.aseprite",
      png = "Resources/Lifts/wooden_lift/lift_shaft_cave.png" }

-- Cemetery: plain wooden shaft behind the lift pit (world 128..480 x 784..1140)
make{ w = 196, h = 194, hx0 = 10, hx1 = 186, hy1 = 176, rails = {31, 164},
      firstBeam = 30, beamGap = 40, fogStart = 20, fogMax = 0.95, glow = false, dirt = true,
      ase = "art_source/lift_shafts_v1/lift_shaft_cemetery.aseprite",
      png = "Resources/Lifts/wooden_lift/lift_shaft_cemetery.png" }

make{ w = 128, h = 160, hx0 = 0, hx1 = 128, hy1 = 160, rails = {28, 99},
      firstBeam = 14, beamGap = 40, fogStart = 0, fogMax = 0.95, fogUp = true, glow = false, dirt = false,
      ase = "art_source/lift_shafts_v1/lift_shaft_road.aseprite",
      png = "Resources/Lifts/wooden_lift/lift_shaft_road.png" }
