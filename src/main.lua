GRID_X = 200
GRID_Y = 100

TAU = 0.6
WIND_SPEED = 0.10

PPC = 4 -- Pixels Per Cell
DRAW_RADIUS = 10
SPEED_OF_SOUND_SQUARED = 1/3

HEIGHT = 0

F_D = { x = 0, y = 0 }

WEIGHTS = {
  4/9,
  1/9,
  1/36,
  1/9,
  1/36,
  1/9,
  1/36,
  1/9,
  1/36,
}

GRID = {}
COLLISION = {}

for i = 1, GRID_X do
  GRID[i] = {}
  COLLISION[i] = {}
  for j = 0, GRID_Y + 1 do
    GRID[i][j] = {}
    COLLISION[i][j] = {}

    GRID[i][j].population = {}
    COLLISION[i][j].population = {}

    for k = 1, 9 do
     GRID[i][j].population[k] = WEIGHTS[k]
     COLLISION[i][j].population[k] = WEIGHTS[k]
    end

      GRID[i][j].is_solid = false
      COLLISION[i][j].is_solid = false
  end
end

VEL = {
  {x =  0, y =  0},
  {x =  0, y =  1},
  {x =  1, y =  1},
  {x =  1, y =  0},
  {x =  1, y = -1},
  {x =  0, y = -1},
  {x = -1, y = -1},
  {x = -1, y =  0},
  {x = -1, y =  1},
}

OP_DIR = {
  [2] = 6, -- N = S
  [3] = 7, -- NE = SW
  [4] = 8, -- E = W
  [5] = 9, -- SE = NW
}

function reset()
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      if(j == 0 or j > GRID_Y) then
        GRID[i][j].is_solid = true
      end
      GRID[i][j].population = set_flow(1, WIND_SPEED, 0)
    end
  end
end

function set_flow(density, ux, uy)
  local eq = {}
  local uu = ux*ux + uy*uy
  for k = 1, 9 do
    local cu = VEL[k].x * ux + VEL[k].y * uy
    eq[k] = WEIGHTS[k] * density * (1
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
      if(GRID[i][j].is_solid) then
        love.graphics.setColor(100, 100, 100)
        love.graphics.rectangle("fill", (i-1)*PPC, (j-1)*PPC, PPC, PPC)
      else
        local u = get_velocity(GRID[i][j])
        local speed = math.sqrt(u.x^2 + u.y^2)
        local g = math.min(speed * PPC, 1)
        love.graphics.setColor(g, g, 1 - g)
        love.graphics.rectangle("fill", (i-1)*PPC, (j-1)*PPC, PPC, PPC)
      end
    end
  end
  local Re = WIND_SPEED*HEIGHT / (SPEED_OF_SOUND_SQUARED*(TAU-0.5))
  local C_D = 2*F_D.x/(WIND_SPEED^2*HEIGHT)
  print("Wind speed:",WIND_SPEED,"tau:",TAU,"Re:",Re,"Height:",HEIGHT,"C_D",C_D,"Draw radius",DRAW_RADIUS,"Fx:",F_D.x,"Fy:",F_D.y)
end

function get_density(node)
  local density = 0

  for k = 1, 9 do
    density = density + node.population[k]
  end
  return density
end

function get_velocity(node)
  local density = get_density(node)
  local ux = 0
  local uy = 0

  for k = 1, 9 do
    ux = ux + VEL[k].x * node.population[k]
    uy = uy + VEL[k].y * node.population[k]
  end
  return {x = ux / density, y = uy / density}
end

function get_force()
  local Fx, Fy = 0, 0
  for i = 1, GRID_X do
    for j = 1, GRID_Y do
      if not GRID[i][j].is_solid then
        for k = 2, 9 do
          local ci, cj = VEL[k].x, VEL[k].y
          local ni, nj = ci + i, cj + j
          if 0 < ni and GRID_X >= ni and 0 < nj and nj <= GRID_Y and GRID[ni][nj].is_solid then
           Fx = Fx + 2 * COLLISION[i][j].population[k] * ci
           Fy = Fy + 2 * COLLISION[i][j].population[k] * cj
          end
        end
      end
    end
  end
  return { x = Fx, y = Fy }
end

function equilibrium(node)
  local eq = {}
  local density = get_density(node)
  local velocity = get_velocity(node)

  local uu = velocity.x * velocity.x + velocity.y * velocity.y

  for k = 1, 9 do
    local weight = WEIGHTS[k]
    local cu = VEL[k].x * velocity.x + VEL[k].y * velocity.y

    eq[k] = weight * density * (1 + cu / SPEED_OF_SOUND_SQUARED
                          + cu^2 / (2*SPEED_OF_SOUND_SQUARED^2)
                          - uu / (2*SPEED_OF_SOUND_SQUARED))
  end

  return eq
end

function collision()
  local heighest, lowest = 1, GRID_Y
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      if not GRID[i][j].is_solid then
        local eq = equilibrium(GRID[i][j])
        for k = 1, 9 do
          local cp = COLLISION[i][j].population[k]
          local lp = GRID[i][j].population[k]

          cp = lp - (lp - eq[k])/TAU

          COLLISION[i][j].population[k] = cp
        end
      else
        for k = 1, 9 do
          COLLISION[i][j].population[k] = GRID[i][j].population[k]
        end
        if j > heighest and j < GRID_Y + 1 then heighest = j end
        if j < lowest and j > 0 then lowest = j end
        HEIGHT = heighest - lowest
      end
    end
  end
  F_D = get_force()
end

function streaming()
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      for k = 1, 9 do
        local ti = i + VEL[k].x
        local tj = j + VEL[k].y
        if not (ti == 0 or ti == GRID_X + 1) and tj >= 0 and tj <= GRID_Y + 1 then
          GRID[ti][tj].population[k] = COLLISION[i][j].population[k]
        end
      end
    end
  end
end

function boundary_conditions()
  for j = 1, GRID_Y do

    GRID[1][j].population = set_flow(1, WIND_SPEED, 0)

    GRID[GRID_X][j].population[2] = GRID[GRID_X - 1][j].population[2]
    GRID[GRID_X][j].population[3] = GRID[GRID_X - 1][j].population[3]
    GRID[GRID_X][j].population[4] = GRID[GRID_X - 1][j].population[4]
  end
  for i = 1, GRID_X do
    for j = 0, GRID_Y + 1 do
      local node = GRID[i][j]
      local p = node.population
      if(node.is_solid) then
        for k = 2, 5 do
          local d, o = k, OP_DIR[k]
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
          GRID[i][j].is_solid = true
        end
      end
    end
  elseif(love.mouse.isDown(2)) then
    for i = 1, GRID_X do
      for j = 1, GRID_Y do
        if((i - mx / PPC )^2 + (j - my / PPC)^2 < DRAW_RADIUS^2) then
          GRID[i][j].is_solid = false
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

dy, dx = 0, 0

function love.wheelmoved(dx, dy)
  DRAW_RADIUS = DRAW_RADIUS + dy
end
