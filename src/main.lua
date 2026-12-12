GRID_X = 300
GRID_Y = 200

N_VEL = 9
TAU = 0.53
WIND_SPEED = 0.15

PPC = 2 -- Pixels Per Cell
DRAW_RADIUS = 10

DIR = {
  "C",
  "N",
  "NE",
  "E",
  "SE",
  "S",
  "SW",
  "W",
  "NW",
}

WEIGHTS = {
  C  = 4/9,
  N  = 1/9,
  NE = 1/36,
  E  = 1/9,
  SE = 1/36,
  S  = 1/9,
  SW = 1/36,
  W  = 1/9,
  NW = 1/36,
}

LATTICE_NODES = {}
for i = 1, GRID_X do
  LATTICE_NODES[i] = {}
  for j = 0, GRID_Y + 1 do
    LATTICE_NODES[i][j]= {
      population = {
        C  = WEIGHTS["C" ],
        N  = WEIGHTS["N" ],
        NE = WEIGHTS["NE"],
        E  = WEIGHTS["E" ],
        SE = WEIGHTS["SE"],
        S  = WEIGHTS["S" ],
        SW = WEIGHTS["SW"],
        W  = WEIGHTS["W" ],
        NW = WEIGHTS["NW"],
      },
      is_solid = false
    }
  end
end


SPEED_OF_SOUND_SQUARED = 1/3

VEL = {
  C =  {x =  0, y =  0},
  N =  {x =  0, y =  1},
  NE = {x =  1, y =  1},
  E =  {x =  1, y =  0},
  SE = {x =  1, y = -1},
  S =  {x =  0, y = -1},
  SW = {x = -1, y = -1},
  W =  {x = -1, y =  0},
  NW = {x = -1, y =  1},
}

OPPOSITE_DIR = {
  C  = "C" ,
  N  = "S" ,
  NE = "SW",
  E  = "W" ,
  SE = "NW",
  S  = "N" ,
  SW = "NE",
  W  = "E" ,
  NW = "SE",
}

COLLISION_NODES = {}
for i = 1, GRID_X do
  COLLISION_NODES[i] = {}
  for j = 0, GRID_Y + 1 do
    COLLISION_NODES[i][j] = {
      population = {
        C  = WEIGHTS["C" ],
        N  = WEIGHTS["N" ],
        NE = WEIGHTS["NE"],
        E  = WEIGHTS["E" ],
        SE = WEIGHTS["SE"],
        S  = WEIGHTS["S" ],
        SW = WEIGHTS["SW"],
        W  = WEIGHTS["W" ],
        NW = WEIGHTS["NW"],
      },
      is_solid = false
    }
  end
end

function reset()
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      if(j == 0 or j > GRID_Y) then
        LATTICE_NODES[i][j].is_solid = true
      else
      LATTICE_NODES[i][j].population = set_flow(1, WIND_SPEED, 0)
      end
    end
  end
end

function set_flow(density, ux, uy)
  local eq = {}
  local uu = ux*ux + uy*uy
  for k = 1, N_VEL do
    local d = DIR[k]
    local cu = VEL[d].x * ux + VEL[d].y * uy
    eq[d] = WEIGHTS[d] * density * (1
            + cu / SPEED_OF_SOUND_SQUARED
            + cu^2 / (2 * SPEED_OF_SOUND_SQUARED^2)
            - uu / (2 * SPEED_OF_SOUND_SQUARED))
  end
  return eq
end

function love.load()
  love.window.setMode(GRID_X * PPC, GRID_Y * PPC)
  love.window.setTitle("LBM CFD")
  reset()
end

function love.update()
  user_input()
  collision()
  streaming()
  boundary_conditions()
end

function love.draw()
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      if(LATTICE_NODES[i][j].is_solid) then
        love.graphics.setColor(100, 100, 100)
        love.graphics.rectangle("fill", (i-1)*PPC, (j-1)*PPC, PPC, PPC)
      else
        local u = get_velocity(LATTICE_NODES[i][j])
        local speed = math.sqrt(u.x^2 + u.y^2)
        local g = math.min(speed * PPC, 1)
        love.graphics.setColor(g, g, 1 - g)
        love.graphics.rectangle("fill", (i-1)*PPC, (j-1)*PPC, PPC, PPC)
      end
    end
  end
end

function get_density(node)
  local density = 0

  for i = 1, N_VEL do
    density = density + node.population[DIR[i]]
  end
  return density
end

function get_velocity(node)
  local density = get_density(node)
  local ux = 0
  local uy = 0

  for i = 1, N_VEL do
    ux = ux + VEL[DIR[i]].x * node.population[DIR[i]]
    uy = uy + VEL[DIR[i]].y * node.population[DIR[i]]
  end
  return {x = ux / density, y = uy / density}
end

function equilibrium(node)
  local eq = {}
  local density = get_density(node)
  local velocity = get_velocity(node)

  local uu = velocity.x * velocity.x + velocity.y * velocity.y

  for k = 1, N_VEL do
    local weight = WEIGHTS[DIR[k]]
    local cu = VEL[DIR[k]].x * velocity.x + VEL[DIR[k]].y * velocity.y

    eq[DIR[k]] = weight * density * (1 + cu / SPEED_OF_SOUND_SQUARED
                          + cu^2 / (2*SPEED_OF_SOUND_SQUARED^2)
                          - uu / (2*SPEED_OF_SOUND_SQUARED))
  end

  return eq
end

function collision()
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      if not LATTICE_NODES[i][j].is_solid then
        local eq = equilibrium(LATTICE_NODES[i][j])
        for k = 1, N_VEL do
          local cp = COLLISION_NODES[i][j].population[DIR[k]]
          local lp = LATTICE_NODES[i][j].population[DIR[k]]

          cp = lp - (lp - eq[DIR[k]])/TAU

          COLLISION_NODES[i][j].population[DIR[k]] = cp
        end
      else
        for k = 1, N_VEL do
          COLLISION_NODES[i][j].population[DIR[k]] = LATTICE_NODES[i][j].population[DIR[k]]
        end
      end
    end
  end
end

function streaming()
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      for k = 1, N_VEL do
        local ti = i + VEL[DIR[k]].x
        local tj = j + VEL[DIR[k]].y
        if not (ti == 0 or ti == GRID_X + 1) then
          LATTICE_NODES[ti][tj].population[DIR[k]] = COLLISION_NODES[i][j].population[DIR[k]]
        end
      end
    end
  end
end

function boundary_conditions()
  for j = 1, GRID_Y do

    LATTICE_NODES[1][j].population = set_flow(1, WIND_SPEED, 0)

    LATTICE_NODES[GRID_X][j].population["NE"] = LATTICE_NODES[GRID_X - 1][j].population["NE"]
    LATTICE_NODES[GRID_X][j].population["E"] = LATTICE_NODES[GRID_X - 1][j].population["E"]
    LATTICE_NODES[GRID_X][j].population["SE"] = LATTICE_NODES[GRID_X - 1][j].population["SE"]
  end
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      local node = LATTICE_NODES[i][j]
      local p = node.population
      if(node.is_solid) then
        for k = 2, 5 do
          local d, o = DIR[k], OPPOSITE_DIR[DIR[k]]
          p[d], p[o] = p[o], p[d]
        end
      end
    end
  end
end

function user_input()
  local mx, my = love.mouse.getPosition()
  if(love.mouse.isDown(1)) then
    for i = 1, GRID_X do
      for j = 1, GRID_Y do
        if((i - mx / PPC)^2 + (j - my / PPC)^2 < DRAW_RADIUS^2) then
          LATTICE_NODES[i][j].is_solid = true
        end
      end
    end
  elseif(love.mouse.isDown(2)) then
    for i = 1, GRID_X do
      for j = 1, GRID_Y do
        if((i - mx / PPC )^2 + (j - my / PPC)^2 < DRAW_RADIUS^2) then
          LATTICE_NODES[i][j].is_solid = false
        end
      end
    end
  end
end

function love.keypressed(key)
    if key == "r" then
        reset()
    elseif key == "up" then
        WIND_SPEED = WIND_SPEED + 0.01
    elseif key == "down" then
        WIND_SPEED = WIND_SPEED - 0.01
    elseif key == "right" then
        TAU = TAU + 0.01
    elseif key == "left" then
        TAU = TAU - 0.01
    end
end

