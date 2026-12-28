local M = {}

local function make_v1_update(drag, regen)
    return function(self, dt)
        self.vx = self.vx * (1 - drag * dt)
        self.x = self.x + self.vx * dt
        self.energy = self.energy + regen * dt
        self.ticks = self.ticks + 1
    end
end

local function make_v2_update(drag, regen, drain)
    return function(self, dt)
        self.vx = (self.vx + 1.5 * dt) * (1 - drag * dt)
        self.x = self.x + self.vx * dt
        self.energy = self.energy + regen * dt
        self.hp = math.max(0, self.hp - drain * dt)
        self.ticks = self.ticks + 1
    end
end

function M.create(count, rules)
    local entities = {}
    for i = 1, count do
        entities[i] = {
            hp = 100,
            energy = 50,
            x = i * 0.1,
            vx = 5 + (i % 7),
            ticks = 0,
            update = make_v1_update(rules.drag, rules.regen),
        }
    end
    return entities
end

function M.reload_v2(entities, rules)
    local migrated = {}
    for i = 1, #entities do
        local old = entities[i]
        migrated[i] = {
            hp = old.hp,
            energy = old.energy,
            x = old.x,
            vx = old.vx,
            ticks = old.ticks,
            update = make_v2_update(rules.drag, rules.regen, rules.drain),
        }
    end
    return migrated
end

function M.step(entities, dt)
    local sum = 0
    for i = 1, #entities do
        local e = entities[i]
        e:update(dt)
        sum = sum + e.x + e.hp + e.energy
    end
    return sum
end

return M
