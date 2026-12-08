-- Cash for driving: the faster you go, the more each second pays, and it climbs faster
-- than the speed does (100 km/h pays 10 a second, 180 pays about 30).

local Economy = {}

Economy.MinKmh = 25 -- below this, nothing
Economy.At100 = 10 -- cash a second at 100 km/h
Economy.Curve = 1.85 -- how steeply it climbs with speed
Economy.MaxKmh = 320 -- anything faster pays as this (and anything much faster is ignored)

function Economy.PerSecond(kmh)
	if kmh < Economy.MinKmh then
		return 0
	end
	kmh = math.min(kmh, Economy.MaxKmh)
	return Economy.At100 * (kmh / 100) ^ Economy.Curve
end

return Economy
