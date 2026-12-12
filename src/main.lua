function love.load()
  GRID_X = 300
  GRID_Y = 200

  N_VEL = 9
  TAU = 0.6
  WIND_SPEED = 0.2

  PPC = 2 -- Pixels Per Cell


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
  for i = 0, GRID_X + 1 do
    LATTICE_NODES[i] = {}
    for j = 0, GRID_Y + 1 do
      LATTICE_NODES[i][j] = {
        C  = WEIGHTS["C" ],
        N  = WEIGHTS["N" ],
        NE = WEIGHTS["NE"],
        E  = WEIGHTS["E" ],
        SE = WEIGHTS["SE"],
        S  = WEIGHTS["S" ],
        SW = WEIGHTS["SW"],
        W  = WEIGHTS["W" ],
        NW = WEIGHTS["NW"],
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
  for i = 0, GRID_X + 1 do
    COLLISION_NODES[i] = {}
    for j = 0, GRID_Y + 1 do
      COLLISION_NODES[i][j] = {}
      for k = 1, N_VEL do
        COLLISION_NODES[i][j][DIR[k]] = 0
      end
    end
  end

  love.window.setMode(GRID_X * PPC, GRID_Y * PPC)
  love.window.setTitle("LBM CFD")
end

function love.update()
  collision()
  streaming()
  boundary_conditions()
end

function love.draw()
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      local u = get_velocity(LATTICE_NODES[i][j])
      local speed = math.sqrt(u.x^2 + u.y^2)
      local g = math.min(speed * PPC, 1)
      love.graphics.setColor(g, g, 1 - g)      -- blue = slow, red = fast
      love.graphics.rectangle("fill", (i-1)*PPC, (j-1)*PPC, PPC, PPC)
    end
  end
end

function get_density(node)
  local density = 0

  for i = 1, N_VEL do
    density = density + node[DIR[i]]
  end
  return density
end

function get_velocity(node)
  local density = get_density(node)
  local ux = 0
  local uy = 0

  for i = 1, N_VEL do
    ux = ux + VEL[DIR[i]].x * node[DIR[i]]
    uy = uy + VEL[DIR[i]].y * node[DIR[i]]
  end
  return {x = ux / density, y = uy / density}
end

function equilibrium(node)
  local equilibriums = {}
  local density = get_density(node)
  local velocity = get_velocity(node)

  for i = 1, N_VEL do
    equilibriums[DIR[i]] = WEIGHTS[DIR[i]] * density * (1 + (VEL[DIR[i]].x * velocity.x + VEL[DIR[i]].y * velocity.y) / SPEED_OF_SOUND_SQUARED
                      + (VEL[DIR[i]].x * velocity.x + VEL[DIR[i]].y * velocity.y)^2 / (2*SPEED_OF_SOUND_SQUARED^2)
                      - (velocity.x * velocity.x + velocity.y * velocity.y) / (2*SPEED_OF_SOUND_SQUARED))
  end

  return equilibriums
end

function collision()
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      local equilibrium = equilibrium(LATTICE_NODES[i][j])
      for k = 1, N_VEL do
        COLLISION_NODES[i][j][DIR[k]] = LATTICE_NODES[i][j][DIR[k]] - (LATTICE_NODES[i][j][DIR[k]] - equilibrium[DIR[k]])/TAU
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
        LATTICE_NODES[ti][tj][DIR[k]] = COLLISION_NODES[i][j][DIR[k]]
      end
    end
  end
end

function boundary_conditions()
  for i = 1, GRID_Y do
    LATTICE_NODES[1][i]["NE"] = WIND_SPEED
    LATTICE_NODES[1][i]["E"] = WIND_SPEED
    LATTICE_NODES[1][i]["SE"] = WIND_SPEED

    LATTICE_NODES[GRID_X + 1][i]["NE"] = LATTICE_NODES[GRID_X][i]["NE"]
    LATTICE_NODES[GRID_X + 1][i]["E"] = LATTICE_NODES[GRID_X][i]["E"]
    LATTICE_NODES[GRID_X + 1][i]["SE"] = LATTICE_NODES[GRID_X][i]["SE"]
  end
end
