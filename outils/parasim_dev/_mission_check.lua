mission = 
{
	["groundControl"] = 
	{
		["passwords"] = 
		{
			["artillery_commander"] = {},
			["instructor"] = {},
			["observer"] = {},
			["forward_observer"] = {},
		}, -- end of ["passwords"]
		["roles"] = 
		{
			["artillery_commander"] = 
			{
				["neutrals"] = 0,
				["blue"] = 0,
				["red"] = 0,
			}, -- end of ["artillery_commander"]
			["instructor"] = 
			{
				["neutrals"] = 0,
				["blue"] = 0,
				["red"] = 0,
			}, -- end of ["instructor"]
			["observer"] = 
			{
				["neutrals"] = 0,
				["blue"] = 0,
				["red"] = 0,
			}, -- end of ["observer"]
			["forward_observer"] = 
			{
				["neutrals"] = 0,
				["blue"] = 0,
				["red"] = 0,
			}, -- end of ["forward_observer"]
		}, -- end of ["roles"]
		["isPilotControlVehicles"] = false,
	}, -- end of ["groundControl"]
	["requiredModules"] = {},
	["date"] = 
	{
		["Day"] = 21,
		["Year"] = 2016,
		["Month"] = 6,
	}, -- end of ["date"]
	["trig"] = 
	{
		["actions"] = 
		{
			[1] = "a_do_script_file(getValueResourceByKey(\"ResKey_Action_6\"));a_do_script(\"if require then dcsBridge = { host = '127.0.0.1', port = 7777 } trigger.action.outText('[ParaSim] require OK : chargement de dcs-bridge', 10) else trigger.action.outText('[ParaSim] require absent : MissionScripting.lua est sanitized, dcs-bridge inactif', 60) env.warning('[ParaSim] require absent, dcs-bridge not loaded') end\");a_do_script_file(getValueResourceByKey(\"ResKey_Action_7\"));",
		}, -- end of ["actions"]
		["events"] = {},
		["custom"] = {},
		["func"] = {},
		["flag"] = 
		{
			[1] = true,
		}, -- end of ["flag"]
		["conditions"] = 
		{
			[1] = "return(true)",
		}, -- end of ["conditions"]
		["customStartup"] = {},
		["funcStartup"] = 
		{
			[1] = "if mission.trig.conditions[1]() then mission.trig.actions[1]() end",
		}, -- end of ["funcStartup"]
	}, -- end of ["trig"]
	["maxDictId"] = 7,
	["result"] = 
	{
		["offline"] = 
		{
			["conditions"] = {},
			["actions"] = {},
			["func"] = {},
		}, -- end of ["offline"]
		["total"] = 0,
		["blue"] = 
		{
			["conditions"] = {},
			["actions"] = {},
			["func"] = {},
		}, -- end of ["blue"]
		["red"] = 
		{
			["conditions"] = {},
			["actions"] = {},
			["func"] = {},
		}, -- end of ["red"]
	}, -- end of ["result"]
	["pictureFileNameN"] = {},
	["descriptionBlueTask"] = "DictKey_descriptionBlueTask_3",
	["pictureFileNameServer"] = {},
	["weather"] = 
	{
		["atmosphere_type"] = 0,
		["wind"] = 
		{
			["at8000"] = 
			{
				["speed"] = 12,
				["dir"] = 270,
			}, -- end of ["at8000"]
			["at2000"] = 
			{
				["speed"] = 8,
				["dir"] = 270,
			}, -- end of ["at2000"]
			["atGround"] = 
			{
				["speed"] = 5,
				["dir"] = 270,
			}, -- end of ["atGround"]
		}, -- end of ["wind"]
		["enable_fog"] = false,
		["dust_density"] = 0,
		["halo"] = 
		{
			["preset"] = "auto",
		}, -- end of ["halo"]
		["enable_dust"] = false,
		["season"] = 
		{
			["temperature"] = 20,
		}, -- end of ["season"]
		["type_weather"] = 0,
		["qnh"] = 760,
		["cyclones"] = {},
		["name"] = "Winter, clean sky",
		["fog"] = 
		{
			["thickness"] = 0,
			["visibility"] = 0,
		}, -- end of ["fog"]
		["groundTurbulence"] = 0,
		["modifiedTime"] = false,
		["visibility"] = 
		{
			["distance"] = 80000,
		}, -- end of ["visibility"]
		["clouds"] = 
		{
			["thickness"] = 200,
			["density"] = 0,
			["preset"] = "Preset2",
			["base"] = 2500,
			["iprecptns"] = 0,
		}, -- end of ["clouds"]
	}, -- end of ["weather"]
	["theatre"] = "Caucasus",
	["triggers"] = 
	{
		["zones"] = {},
	}, -- end of ["triggers"]
	["map"] = 
	{
		["centerY"] = 618958.13416948,
		["zoom"] = 9867.880176808,
		["centerX"] = -356534.90028832,
	}, -- end of ["map"]
	["coalitions"] = 
	{
		["neutrals"] = 
		{
			[1] = 91,
			[2] = 75,
			[3] = 7,
			[4] = 70,
			[5] = 42,
			[6] = 83,
			[7] = 23,
			[8] = 65,
			[9] = 86,
			[10] = 64,
			[11] = 25,
			[12] = 63,
			[13] = 84,
			[14] = 76,
			[15] = 29,
			[16] = 30,
			[17] = 78,
			[18] = 87,
			[19] = 31,
			[20] = 61,
			[21] = 32,
			[22] = 33,
			[23] = 60,
			[24] = 17,
			[25] = 35,
			[26] = 36,
			[27] = 59,
			[28] = 71,
			[29] = 79,
			[30] = 58,
			[31] = 57,
			[32] = 55,
			[33] = 56,
			[34] = 88,
			[35] = 73,
			[36] = 39,
			[37] = 54,
			[38] = 77,
			[39] = 89,
			[40] = 72,
			[41] = 41,
			[42] = 69,
			[43] = 44,
			[44] = 85,
			[45] = 53,
			[46] = 22,
			[47] = 52,
			[48] = 66,
			[49] = 51,
			[50] = 82,
			[51] = 68,
			[52] = 49,
			[53] = 50,
			[54] = 48,
			[55] = 67,
			[56] = 74,
			[57] = 90,
			[58] = 62,
		}, -- end of ["neutrals"]
		["blue"] = 
		{
			[1] = 6,
			[2] = 21,
			[3] = 11,
			[4] = 8,
			[5] = 80,
			[6] = 45,
			[7] = 28,
			[8] = 13,
			[9] = 9,
			[10] = 5,
			[11] = 16,
			[12] = 15,
			[13] = 20,
			[14] = 12,
			[15] = 10,
			[16] = 40,
			[17] = 4,
			[18] = 26,
			[19] = 46,
			[20] = 3,
			[21] = 1,
			[22] = 2,
		}, -- end of ["blue"]
		["red"] = 
		{
			[1] = 18,
			[2] = 24,
			[3] = 27,
			[4] = 81,
			[5] = 38,
			[6] = 34,
			[7] = 37,
			[8] = 19,
			[9] = 0,
			[10] = 43,
			[11] = 47,
		}, -- end of ["red"]
	}, -- end of ["coalitions"]
	["descriptionText"] = "DictKey_descriptionText_1",
	["pictureFileNameR"] = {},
	["goals"] = {},
	["descriptionNeutralsTask"] = "DictKey_descriptionNeutralsTask_4",
	["descriptionRedTask"] = "DictKey_descriptionRedTask_2",
	["pictureFileNameB"] = {},
	["coalition"] = 
	{
		["neutrals"] = 
		{
			["bullseye"] = 
			{
				["y"] = 0,
				["x"] = 0,
			}, -- end of ["bullseye"]
			["nav_points"] = {},
			["name"] = "neutrals",
			["country"] = {},
		}, -- end of ["neutrals"]
		["blue"] = 
		{
			["bullseye"] = 
			{
				["y"] = 617414,
				["x"] = -291014,
			}, -- end of ["bullseye"]
			["nav_points"] = {},
			["name"] = "blue",
			["country"] = {},
		}, -- end of ["blue"]
		["red"] = 
		{
			["bullseye"] = 
			{
				["y"] = 371700,
				["x"] = 11557,
			}, -- end of ["bullseye"]
			["nav_points"] = {},
			["name"] = "red",
			["country"] = {},
		}, -- end of ["red"]
	}, -- end of ["coalition"]
	["sortie"] = "DictKey_sortie_5",
	["version"] = 22,
	["trigrules"] = 
	{
		[1] = 
		{
			["rules"] = {},
			["comment"] = "Trigger 1727121560",
			["eventlist"] = "",
			["predicate"] = "triggerStart",
			["actions"] = 
			{
				[1] = 
				{
					["predicate"] = "a_do_script_file",
					["file"] = "ResKey_Action_6",
				}, -- end of [1]
				[2] = 
				{
					["text"] = "if witchcraft then\
    witchcraft.start(_G)\
end",
					["predicate"] = "a_do_script",
				}, -- end of [2]
			}, -- end of ["actions"]
		}, -- end of [1]
	}, -- end of ["trigrules"]
	["currentKey"] = 76,
	["failures"] = {},
	["forcedOptions"] = {},
	["start_time"] = 28800,
} -- end of mission
