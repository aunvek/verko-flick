-- verko. / flick v1.0-beta
local source = game:HttpGet('https://raw.githubusercontent.com/aunvek/verko-flick/main/verko.lua')
local run, err = loadstring(source)
if type(run) ~= 'function' then error(err or 'verko/flick: compilation failed') end
return run()
