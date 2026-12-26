-- Stations. door: where firefighters go on and off duty. bays: where the truck appears (x, y, z, heading); a bay with a vehicle on it is
-- skipped. The duty point of El Burro Heights is the game's own; the other places come from a public fire job. Check them in game.
Config.Stations = {
    { name = 'El Burro Heights', door = vector3(1193.96, -1467.44, 34.86),
        bays = { vector4(1196.8, -1453.2, 34.9, 1.0), vector4(1201.0, -1453.2, 34.9, 1.0), vector4(1205.2, -1453.2, 34.9, 1.0) } },
    { name = 'Davis', door = vector3(198.0, -1646.0, 29.8),
        bays = { vector4(214.2, -1634.7, 29.3, 320.0), vector4(208.7, -1647.6, 29.8, 320.0) } },
    { name = 'Paleto Bay', door = vector3(-379.0, 6118.0, 31.85),
        bays = { vector4(-375.2, 6126.1, 31.4, 45.0), vector4(-371.6, 6129.1, 31.4, 45.0) } },
}

-- Houses that burn: the ten of the game's own firefighter job. alarm: the fire alarm on the front wall; the flames are put on the walls
-- around it. truck: where the fire truck can stand. door, out: the way in, and where people come out. inside: a room below.
Config.Houses = {
    { alarm = vector3(-125.62, 6557.32, 33.08), truck = vector3(-116.10, 6542.01, 29.5), door = vector3(-122.74, 6561.67, 29.5), out = vector4(-107.64, 6570.79, 29.5, 102.6), inside = 'small' },
    { alarm = vector3(1680.07, 4685.90, 45.18), truck = vector3(1689.07, 4672.24, 43.1), door = vector3(1682.48, 4689.08, 43.5), out = vector4(1707.16, 4689.43, 42.9, 12.3), inside = 'small' },
    { alarm = vector3(746.79, 4183.86, 43.18), truck = vector3(727.12, 4178.66, 40.8), door = vector3(750.18, 4184.39, 41.5), out = vector4(742.92, 4188.07, 40.7, 44.2), inside = 'small' },
    { alarm = vector3(1044.96, 2663.35, 41.90) },
    { alarm = vector3(-3078.69, 659.20, 15.23), truck = vector3(-3076.43, 675.10, 13.7), door = vector3(-3075.39, 655.28, 11.6), out = vector4(-3071.72, 660.02, 10.9, 257.9), inside = 'small' },
    { alarm = vector3(-1123.80, 582.38, 108.16), truck = vector3(-1100.45, 580.14, 102.9), door = vector3(-1107.93, 594.46, 104.9), out = vector4(-1097.22, 595.08, 103.1, 297.5), inside = 'medium' },
    { alarm = vector3(863.45, -582.79, 59.94), truck = vector3(891.87, -573.22, 57.3), door = vector3(861.84, -583.91, 58.6), out = vector4(872.97, -580.84, 57.3, 248.8), inside = 'medium' },
    { alarm = vector3(478.84, -1735.45, 30.36), truck = vector3(503.18, -1748.74, 28.7), door = vector3(479.56, -1735.44, 29.6), out = vector4(480.00, -1745.26, 28.8, 61.0), inside = 'small' },
    { alarm = vector3(-690.95, -991.24, 24.46) },
    { alarm = vector3(232.98, 71.15, 94.34) },
}

-- Rooms of the game. Every fire gets its own world, so homes that use the same room are not disturbed.
Config.Rooms = {
    small = { door = vector4(266.20, -1007.03, -101.0, 6.0), person = vector4(259.65, -999.11, -99.0, 300.0),
        smoke = vector3(261.38, -1001.05, -99.63), effect = 'scr_man_oj_fire_smoke_studio' },
    medium = { door = vector4(346.51, -1012.30, -99.2, 0.0), person = vector4(339.44, -997.42, -99.2, 275.0),
        smoke = vector3(345.11, -998.76, -100.2), effect = 'scr_man_oj_fire_smoke_apart' },
}

-- Cats: where the fire truck stands in the game's own job. The game looks for a low roof around it.
Config.CatSpots = {
    vector4(-121.70, 6292.31, 31.4, 305.7), vector4(2942.55, 4316.83, 52.1, 290.9), vector4(-1903.30, 2043.87, 140.7, 153.4),
    vector4(791.86, 583.30, 125.8, 220.0), vector4(-2296.43, 377.06, 174.5, 296.1), vector4(-1607.64, -1035.57, 13.1, 314.6),
    vector4(-646.16, -201.13, 37.6, 292.9), vector4(455.14, -811.39, 27.6, 182.6), vector4(1784.11, 3342.91, 40.9, 209.9),
    vector4(476.00, -1275.86, 29.6, 354.8),
}

Config.Wrecks = { 'blade', 'asea', 'jackal' } -- the burning cars; the game has flames made for these three
Config.People = { 'a_m_m_soucent_01', 'a_f_y_hipster_01', 'a_m_y_hipster_02', 'a_f_m_bevhills_01', 'a_m_m_farmer_01', 'a_f_y_business_01' }
Config.CatModel = 'a_c_cat_01'
Config.ValveModel = 'prop_gas_tank_01a'
Config.BinModel = 'prop_dumpster_01a'

-- Where cars, bins, spills and gas leaks are: x, y, z on the ground, heading. These are the places the game uses for its tow truck work.
Config.Spots = {
    vector4(1575.54, 6463.81, 23.93, 153.6), vector4(406.67, 6642.05, 27.33, 129.4),
    vector4(-201.31, 6462.19, 30.11, 241.0), vector4(-267.59, 6067.26, 30.47, 123.2),
    vector4(-676.63, 5776.22, 16.33, 66.2), vector4(-546.12, 5278.68, 73.14, 159.2),
    vector4(757.70, 4175.21, 39.71, 10.4), vector4(1367.97, 4386.02, 43.38, 174.4),
    vector4(-2292.19, 4258.33, 41.87, 236.0), vector4(3280.60, 5193.98, 17.68, 135.1),
    vector4(1933.28, 4647.56, 39.49, 133.4), vector4(2354.31, 4933.01, 41.52, 122.2),
    vector4(2866.79, 4412.72, 48.13, 26.2), vector4(3511.66, 3783.91, 28.93, 348.0),
    vector4(2779.48, 3482.66, 54.27, 246.6), vector4(2268.49, 3758.83, 37.41, 122.4),
    vector4(1708.25, 3752.30, 33.08, 229.6), vector4(951.11, 3615.40, 31.63, 90.8),
    vector4(366.63, 2632.02, 43.50, 35.4), vector4(878.87, 2879.78, 55.65, 161.0),
    vector4(1929.84, 3260.51, 44.73, 209.0), vector4(-1529.03, 1376.94, 124.23, 49.4),
    vector4(-389.69, 1193.95, 324.64, 96.4), vector4(219.15, 1256.58, 224.46, 193.8),
    vector4(-3138.75, 1086.60, 19.67, 81.6), vector4(-1905.79, 2012.89, 140.26, 271.4),
    vector4(1515.85, 772.26, 76.44, 24.6), vector4(2567.40, 328.05, 107.45, 360.0),
    vector4(2676.45, 1607.69, 23.50, 89.6), vector4(2547.18, 2613.10, 36.95, 199.8),
    vector4(843.49, 2199.95, 50.70, 359.8), vector4(201.19, 3027.92, 42.35, 96.0),
    vector4(355.67, 4415.74, 62.67, 27.5), vector4(1870.05, 2625.56, 44.67, 269.7),
    vector4(-1661.74, 3036.52, 30.82, 136.5), vector4(-2262.74, 3401.10, 31.30, 200.3),
    vector4(1691.36, 4972.12, 42.18, 96.3), vector4(3706.26, 4560.82, 23.54, 337.0),
    vector4(98.34, 6374.50, 30.23, 193.0), vector4(2485.11, 4125.45, 37.06, 336.0),
    vector4(97.07, 3616.91, 38.75, 228.4), vector4(1534.31, 1692.60, 108.94, 328.8),
    vector4(-1144.04, 2666.66, 17.10, 41.4), vector4(-1522.65, 4950.93, 60.98, 345.9),
    vector4(-3052.46, 599.94, 6.36, 108.0), vector4(-3031.59, 100.17, 10.62, 138.2),
    vector4(-2336.58, 271.44, 168.47, 24.2), vector4(-67.70, 894.80, 234.54, 294.4),
    vector4(618.97, 624.55, 127.91, 249.8), vector4(919.65, -78.54, 77.77, 57.2),
    vector4(2575.04, -365.84, 92.00, 269.4), vector4(-1593.83, -1013.02, 12.02, 72.6),
    vector4(-1387.71, -17.60, 52.45, 139.6), vector4(-2164.99, -386.31, 12.26, 260.6),
    vector4(-1545.58, 886.24, 180.34, 198.8), vector4(1041.75, -791.08, 56.99, 0.8),
    vector4(1191.64, -1571.00, 38.40, 0.8), vector4(770.05, -2974.72, 4.80, 295.2),
    vector4(591.98, -2636.68, 5.08, 89.8), vector4(138.69, -2535.04, 5.00, 24.8),
    vector4(-315.95, -2736.62, 5.00, 313.6), vector4(-265.38, -2088.69, 26.62, 108.8),
    vector4(-829.85, -2355.64, 13.57, 329.8), vector4(-967.55, -2696.58, 12.83, 149.0),
    vector4(-710.14, -1274.24, 4.00, 319.4), vector4(353.69, -1970.33, 23.42, 319.4),
    vector4(850.95, -1840.61, 28.08, 266.2), vector4(1440.08, -2611.36, 47.26, 344.4),
    vector4(1696.07, -1557.11, 111.63, 320.4), vector4(1115.43, -2392.82, 30.33, 53.4),
    vector4(-1019.02, -1526.08, 4.60, 34.8), vector4(-752.98, 373.46, 86.88, 1.0),
    vector4(-225.96, 312.38, 91.17, 345.4), vector4(-1503.19, -514.29, 31.81, 55.6),
    vector4(-222.35, -1692.62, 32.88, 180.8), vector4(455.24, -1695.94, 28.29, 139.8),
    vector4(689.76, -954.24, 22.49, 23.0), vector4(115.66, -1483.82, 28.14, 318.3),
    vector4(-742.09, -86.66, 36.51, 58.5), vector4(269.86, 69.13, 98.90, 159.5),
    vector4(393.50, -646.92, 27.50, 89.3), vector4(-185.54, -163.15, 42.62, 150.1),
    vector4(-730.29, -428.85, 34.39, 225.7), vector4(-1021.00, -891.42, 4.64, 225.7),
    vector4(-601.12, -902.36, 24.39, 225.8), vector4(-129.50, -766.94, 32.41, 278.2),
    vector4(-98.97, -1050.42, 26.41, 202.4), vector4(412.07, -1154.73, 28.29, 269.2),
    vector4(-1696.70, 60.17, 63.87, 342.8), vector4(160.60, 2233.76, 89.16, 19.5),
    vector4(517.75, -51.69, 87.86, 243.6), vector4(106.67, -446.40, 40.13, 101.0),
    vector4(-620.39, -1649.68, 24.83, 61.0), vector4(728.02, -1506.35, 18.84, 171.6),
    vector4(1219.27, -1201.51, 35.35, 194.4), vector4(-1681.61, 493.29, 127.88, 154.6),
    vector4(202.94, -3074.05, 4.78, 238.9), vector4(1267.33, -343.50, 68.08, 112.8),
    vector4(-1140.97, -215.70, 36.94, 82.2), vector4(-448.74, -457.67, 31.95, 350.4),
}
