-- Charge ParaSimNative_Test.miz depuis l'état gui (net.load_mission), chemin construit sur place
return net.dostring_in('gui', [[
  local path = lfs.writedir() .. 'Missions/ParaSimNative_Test.miz'
  local attr = lfs.attributes(path)
  if not attr then return 'fichier introuvable : ' .. path end
  local ok, e = pcall(net.load_mission, path)
  return 'load_mission(' .. path .. ') -> ' .. tostring(ok) .. ' | ' .. tostring(e)
]])
