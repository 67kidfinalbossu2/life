local YIN_BUILD="YIN-A2D2-08"
print("[Yin Hub] "..YIN_BUILD)
local sources={
["ServerBrowser"]=[=====[
return function(scope)
 local api={Rows={},Busy=false,Status='Refresh to find high-bounty servers.',UpdatedAt=-math.huge,Found=0};local destroyed=false;local pending;local listeners={};local visited={};local retryAt=0
 local rs=game:GetService('ReplicatedStorage')
 local function emit()for fn in pairs(listeners)do pcall(fn)end end
 local function finite(n)return type(n)=='number'and n==n and n>=0 and n<math.huge end
 local function read(browser,page,active,deadline)
  if pending then return nil,'Server service is still responding.'end
  local token={};pending=token
  token.Thread=scope.Task.spawn(function()token.OK,token.Result=pcall(browser.InvokeServer,browser,page);token.Done=true;if pending==token then pending=nil end end)
  local began=os.clock()
  while not token.Done and not destroyed and active()and os.clock()<deadline and os.clock()-began<6 do scope.Task.wait(.1)end
  if token.Done then
   if token.OK and type(token.Result)=='table'then return token.Result end
   return nil,token.OK and'Bounty server data is unavailable.'or'Server scan failed. Please refresh.'
  end
  local cancelled=token.Thread and pcall(scope.Task.cancel,token.Thread)
  if cancelled and pending==token then pending=nil end
  retryAt=os.clock()+3
  return nil,'Server request timed out. Please refresh.'
 end
 function api.OnChanged(fn)listeners[fn]=true;return function()listeners[fn]=nil end end
 function api.Candidates()
  local out={};if os.clock()-api.UpdatedAt>45 then return out end
  for _,row in ipairs(api.Rows)do if not visited[row.Id]or os.clock()-visited[row.Id]>1800 then out[#out+1]=table.clone(row)end end
  return out
 end
 function api.MarkVisited(id)visited[id]=os.clock()end
 function api.Find(id)for _,row in ipairs(api.Candidates())do if row.Id==id then return row end end end
 function api.Scan(active)
  active=active or function()return true end
  if destroyed then return{}end
  if api.Busy then
   local began=os.clock();while api.Busy and not destroyed and active()and os.clock()-began<25 do scope.Task.wait(.1)end
   return api.Candidates()
  end
  if pending or os.clock()<retryAt then api.Status='Server service is still responding.';emit();return api.Candidates()end
  local browser=rs:FindFirstChild('__ServerBrowser')
  if not browser or not browser:IsA('RemoteFunction')then api.Status='Bounty server data is unavailable.';emit();return api.Candidates()end
  api.Busy=true;api.Error=nil;api.Found=0;local rows,seen={},{};local deadline=os.clock()+25;local scanError
  local ok,why=pcall(function()
   for page=1,100 do
    if destroyed or not active()or os.clock()>=deadline then break end
    api.Status='Scanning server pages';api.Page=page;emit()
    local data,reason=read(browser,page,active,deadline);if not data then scanError=reason;break end
    local entries=data.Servers or data.servers or data.data or data
    if type(entries)=='table'then for key,info in pairs(entries)do if type(info)=='table'then
     local id=info.Job or info.JobId or info.id or info.ID or key;local bounty=tonumber(info.Bounty or info.bounty)
     local count=tonumber(info.Count or info.playing or info.PlayerCount);if not count and type(info.Players)=='table'then count=#info.Players end
     local capacity=tonumber(info.Capacity or info.MaxPlayers or info.maxPlayers)
     local eligibleCount=count==nil or(finite(count)and count>0 and count%1==0)
     local eligibleCapacity=capacity==nil or(finite(capacity)and capacity>0 and(not count or count<capacity))
     if type(id)=='string'and id~=''and #id<=128 and id~=game.JobId and finite(bounty)and bounty>0 and eligibleCount and eligibleCapacity then
      local row=seen[id]
      if not row then row={Id=id};seen[id]=row;rows[#rows+1]=row end
      row.Bounty=bounty;row.Count=count;row.Capacity=capacity;row.Region=tostring(info.Region or info.region or'?'):sub(1,64)
     end
    end end end
    api.Found=#rows;scope.Task.wait(.03)
   end
  end)
  if not ok then scanError='Server scan failed. Please refresh.';api.Error=tostring(why):sub(1,180)end
  if not destroyed and active()then
   table.sort(rows,function(a,b)if a.Bounty~=b.Bounty then return a.Bounty>b.Bounty end;if(a.Count or 0)~=(b.Count or 0)then return(a.Count or 0)>(b.Count or 0)end;return a.Id<b.Id end)
   while #rows>200 do table.remove(rows)end
   api.Rows=rows;api.UpdatedAt=os.clock();api.Status=scanError or(#rows>0 and'Servers sorted by reported bounty.'or'No eligible bounty servers found.')
  end
  api.Busy=false;api.Page=nil;emit();return api.Candidates()
 end
 function api.ForHop(active)
  local rows=api.Candidates();if #rows>0 then return rows end
  if os.clock()-api.UpdatedAt<5 then return{}end
  return api.Scan(active)
 end
 function api.Refresh()if not destroyed and not api.Busy then scope.Task.spawn(api.Scan)end end
 function api.Destroy()destroyed=true;api.Busy=false;table.clear(listeners);table.clear(api.Rows)end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["ServerBrowserUI"]=[=====[
return function(scope,parent,service,adapter,locale,onResize)
 local U=UDim2.fromOffset;local C=Color3.fromRGB;local api={Width=874,Height=190,Active=false};local rows={};local destroyed=false
 local function t(s)return locale and locale.T(s)or s end
 local function new(kind,host,props)local o=scope:New(kind,host);for k,v in pairs(props)do o[k]=v end;return o end
 local function label(host,name,value,size)
  return new('TextLabel',host,{Name=name,Text=value,BackgroundTransparency=1,TextSize=size,FontFace=Font.new('rbxasset://fonts/families/Roboto.json'),TextColor3=C(233,233,233),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
 end
 local status
 local function button(host,name,value,callback)
  local b=new('TextButton',host,{Name=name,Text='',BackgroundColor3=C(24,24,24),BorderSizePixel=0,AutoButtonColor=false})
  new('UICorner',b,{CornerRadius=UDim.new(0,14)});new('UIStroke',b,{Color=C(75,75,75),Transparency=.4,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
  local l=label(b,'Title',value,17);l.Size=UDim2.fromScale(1,1);l.TextXAlignment=Enum.TextXAlignment.Center
  scope:Connect(b.Activated,function()if destroyed then return end;local ok,why=pcall(callback);if not ok then status.Text=tostring(why)end end)
  return b,l
 end
 status=label(parent,'ServerStatus','',17);status.TextColor3=C(155,155,155)
 local refresh,refreshLabel=button(parent,'RefreshServers',t('Refresh'),function()if service then service.Refresh()end end)
 local best,bestLabel=button(parent,'JoinBestServer',t('Join Best'),function()local list=service and service.Candidates()or{};assert(list[1],t('Refresh the server list before joining.'));adapter.JoinServer(list[1].Id)end)
 local function compact(n)if n>=1000000 then return string.format('%.2fM',n/1000000)elseif n>=1000 then return string.format('%.1fK',n/1000)end;return tostring(math.floor(n))end
 function api.Layout(width)
  api.Width=width;local phone=width<500
  refresh.Position=U(0,0);refresh.Size=U((width-12)/2,48);best.Position=U((width+12)/2,0);best.Size=refresh.Size
  status.Position=U(0,62);status.Size=U(width,phone and 58 or 40);status.TextWrapped=true;status.TextSize=phone and 14 or 17
  local base=phone and 134 or 118;local height=phone and 128 or 94
  for i,row in ipairs(rows)do
   row.Root.Position=U(0,base+(i-1)*(height+10));row.Root.Size=U(width,height)
   row.Title.Position=U(18,12);row.Title.Size=U(width-110,28);row.Title.TextSize=phone and 17 or 22
   row.Detail.Position=U(18,44);row.Detail.Size=U(width-36,24);row.Detail.TextSize=phone and 12 or 15
   row.Join.Position=U(width-92,12);row.Join.Size=U(76,36)
   row.Job.Position=U(18,phone and 86 or 69);row.Job.Size=U(width-36,20);row.Job.TextSize=12
  end
  api.Height=math.max(190,base+#rows*(height+10));if onResize then onResize(api.Height)end
 end
 local function render()
  if destroyed then return end
  refreshLabel.Text=t(service and service.Busy and'Scanning...'or'Refresh');bestLabel.Text=t('Join Best')
  status.Text=t(service and service.Status or'Bounty server data is unavailable.')..(service and service.Page and(' · '..service.Page..'/100 · '..tostring(service.Found or 0))or'')
  if service and service.Busy then return end
  for _,row in ipairs(rows)do row.Root:Destroy()end;table.clear(rows)
  for i,entry in ipairs(service and service.Candidates()or{})do
   local host=new('Frame',parent,{Name='Server_'..i,BackgroundColor3=C(17,17,17),BackgroundTransparency=.1,BorderSizePixel=0})
   new('UICorner',host,{CornerRadius=UDim.new(0,16)});new('UIStroke',host,{Color=C(65,65,65),Transparency=.4})
   local title=label(host,'Bounty',compact(entry.Bounty)..' '..t('Bounty'),20)
   local detail=label(host,'ServerDetails',t('Players')..': '..tostring(entry.Count or'?')..' · '..entry.Region,15);detail.TextColor3=C(155,155,155)
   local job=label(host,'ServerId',entry.Id,12);job.TextColor3=C(113,113,113)
   local join=button(host,'Join_'..i,t('Join'),function()adapter.JoinServer(entry.Id)end)
   rows[#rows+1]={Root=host,Title=title,Detail=detail,Job=job,Join=join}
  end
  api.Layout(api.Width)
 end
 function api.SetActive(value)api.Active=value==true;if api.Active then render();if service and not service.Busy and #service.Candidates()==0 then service.Refresh()end end end
 if service then local off=service.OnChanged(function()if api.Active then render()end end);scope.Hooks[#scope.Hooks+1]=off end
 if locale then local off=locale.OnChanged(function()if api.Active then render()end end);scope.Hooks[#scope.Hooks+1]=off end
 scope.Hooks[#scope.Hooks+1]=function()destroyed=true end
 render();return api
end
]=====],
["PilotHelmet"]=[=====[
return function(scope,onSpeed)
 local player=game:GetService('Players').LocalPlayer;local rs=game:GetService('ReplicatedStorage');local api={Busy=false,Equipped=false,Status='Waiting for inventory'};local destroyed=false;local last=-math.huge;local pendingRemote=false;local refreshQueued=false;local character;local dataLink;local toolLinks={}
 local function normalized(s)return tostring(s or''):lower():gsub('[^%a]','')end
 local function isHelmet(o)return o and normalized(o.Name)=='pilothelmet'end
 local function equipped()
  local char=player.Character;local data=player:FindFirstChild('Data');local accessory=data and data:FindFirstChild('LastAccessory')
  if accessory and normalized(accessory.Value)=='pilothelmet'then return true end
  for _,o in ipairs(char and char:GetChildren()or{})do if isHelmet(o)and not o:IsA('Tool')then return true end end
  return false
 end
 local function apply(force)local wearing=equipped();if force or api.Equipped~=wearing then api.Equipped=wearing;onSpeed(wearing and 330 or 200)end;return wearing end
 local function findTool()
  for _,host in pairs({player.Character,player:FindFirstChild('Backpack')})do for _,o in ipairs(host:GetChildren())do if isHelmet(o)and o:IsA('Tool')then return o end end end
 end
 local function request(remote,...)
  if pendingRemote then return nil,true end
  local token={};pendingRemote=token;local args=table.pack(...)
  token.Thread=scope.Task.spawn(function()token.OK,token.Result=pcall(remote.InvokeServer,remote,table.unpack(args,1,args.n));token.Done=true;if pendingRemote==token then pendingRemote=false end end)
  local at=os.clock();while not token.Done and not destroyed and os.clock()-at<4 do scope.Task.wait(.1)end
  if not token.Done then
   local cancelled=token.Thread and pcall(scope.Task.cancel,token.Thread)
   if cancelled and pendingRemote==token then pendingRemote=false end
   return nil,true
  end
  if token.OK then return token.Result,false end;return nil,false
 end
 function api.Refresh(force)
  force=force==true
  if destroyed then return end
  if api.Busy or pendingRemote then if force then refreshQueued=true end;return end
  if not force and os.clock()-last<10 then return end
  api.Busy=true;last=os.clock();local original=player.Character
  scope.Task.spawn(function()
   local function run()
    if apply(force)then api.Status='Pilot Helmet equipped';return end
    local remotes=rs:FindFirstChild('Remotes');local remote=remotes and remotes:FindFirstChild('CommF_')
    if not remote then api.Status='Inventory service unavailable';return end
    local inventory,timeout=request(remote,'getInventory');if timeout then api.Status='Inventory request timed out';return end
    if type(inventory)~='table'then api.Status='Inventory service unavailable';return end
    local owned=false
    local entries=type(inventory)=='table'and(inventory.Items or inventory.items or inventory)or{}
    for _,row in pairs(entries)do if type(row)=='table'and normalized(row.Name)=='pilothelmet'then owned=true;break end end
    if not owned and not findTool()then api.Status='Pilot Helmet not owned';return end
    if destroyed or player.Character~=original then return end
    for _=1,2 do
     if apply()then api.Status='Pilot Helmet equipped';return end
     local tool=findTool()
     if not tool then local _,timed=request(remote,'LoadItem','Pilot Helmet');if timed then api.Status='Helmet load timed out';return end;scope.Task.wait(.3);tool=findTool()end
     if destroyed or player.Character~=original then return end
     local hum=original and original:FindFirstChildOfClass('Humanoid')
     if tool and hum then pcall(function()hum:EquipTool(tool);tool:Activate()end)end
     local at=os.clock();while not destroyed and player.Character==original and os.clock()-at<2 do if apply()then api.Status='Pilot Helmet equipped';return end;scope.Task.wait(.1)end
    end
    api.Status='Helmet equip was not confirmed';apply()
   end
   local ok=pcall(run);if not ok then api.Status='Helmet check failed'end
   api.Busy=false
   if not destroyed and(player.Character~=original or refreshQueued)then refreshQueued=false;last=-math.huge;scope.Task.delay(.2,function()api.Refresh(true)end)end
  end)
 end
 local function bind(char)
  character=char;for _,link in ipairs(toolLinks)do link:Disconnect()end;table.clear(toolLinks)
  if not char then return end
  toolLinks[#toolLinks+1]=scope:Connect(char.ChildAdded,function()apply()end)
  toolLinks[#toolLinks+1]=scope:Connect(char.ChildRemoved,function()apply()end)
  local data=player:FindFirstChild('Data');local field=data and data:FindFirstChild('LastAccessory')
  if dataLink then dataLink:Disconnect();dataLink=nil end
  if field then dataLink=scope:Connect(field.Changed,function()apply()end)end
  apply();last=-math.huge;scope.Task.delay(1,api.Refresh)
 end
 scope:Connect(player.CharacterAdded,bind)
 scope.Hooks[#scope.Hooks+1]=function()destroyed=true;api.Busy=false end
 bind(player.Character)
 return api
end
]=====],
["OneShotRecovery"]=[=====[
return function(scope,engine)
 local api={Enabled=false};local link;local elapsed=0;local blockedTarget,blockedCharacter,blockedSince;local plane,planeAt=nil,0;local world=workspace
 local function clear()blockedTarget,blockedCharacter,blockedSince=nil,nil,nil end
 local function waterLevel(root,character)
  local now=os.clock()
  if now>=planeAt then plane=world:FindFirstChild('WaterBase-Plane',true);planeAt=now+2 end
  if plane and plane.Parent and plane:IsA('BasePart')then
   local size=plane.Size
   if typeof(size)=='Vector3' then
    local localPosition=plane.CFrame:PointToObjectSpace(root.Position)
    if math.abs(localPosition.X)<=size.X*.5 and math.abs(localPosition.Z)<=size.Z*.5 then return plane.Position.Y end
   end
  end
  if RaycastParams and type(world.Raycast)=='function'then
   local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances={character,game:GetService('Players').LocalPlayer.Character};params.IgnoreWater=false
   local ok,result=pcall(world.Raycast,world,root.Position+Vector3.new(0,150,0),Vector3.new(0,-150,0),params)
   if ok and result and result.Material==Enum.Material.Water then return result.Position.Y end
  end
 end
 local function step()
  local state=engine.State
  if not state.Running or(not state.YinPainMode and not engine.Settings.KitOneShot)or state.HealthRetreat or state.FlyingUp or state.WaitingToHop or state.HopQueued or state.TargetSuspended then clear();return end
  local target=state.Target;local shot;if state.YinPainMode then shot=state.YinPainShot else shot=state.YinKitShot end;local char=target and target.Character
  local root=char and char:FindFirstChild('HumanoidRootPart');local hum=char and char:FindFirstChildOfClass('Humanoid')
  local own=game:GetService('Players').LocalPlayer.Character;local ownRoot=own and own:FindFirstChild('HumanoidRootPart');local ownHum=own and own:FindFirstChildOfClass('Humanoid')
  if not shot or shot.Target~=target or shot.Character~=char or os.clock()-shot.At>12 or not root or not hum or hum.Health<=0 or not ownRoot or not ownHum or ownHum.Health<=0 then clear();return end
  local position=root.Position;local function sane(v)return v.X==v.X and v.Y==v.Y and v.Z==v.Z and math.abs(v.X)<1e7 and math.abs(v.Y)<1e7 and math.abs(v.Z)<1e7 end
  local displacement=shot.Position and(position-shot.Position).Magnitude or 0
  local sudden=not sane(position)or(displacement>120 and os.clock()-shot.At<2)
  local level=waterLevel(root,char)
  local underwater=level and position.Y<level-15
  if not sudden and not underwater then clear();return false end
  if engine.YinStopMovement then engine.YinStopMovement()end
  if sudden then blockedTarget,blockedCharacter,blockedSince=target,char,os.clock()-2 end
  if blockedTarget~=target or blockedCharacter~=char then blockedTarget,blockedCharacter,blockedSince=target,char,os.clock();return true end
  if os.clock()-blockedSince<.35 then return true end
  if state.Target~=target or not api.OnRecover then return end
  local ok=pcall(api.OnRecover,target)
  if ok then if state.YinPainMode then state.YinPainShot=nil else state.YinKitShot=nil end;clear();engine.Notify('One-shot target moved out of reach. Continuing the hunt.',false)
  else blockedSince=os.clock()end
  return true
 end
 function api.Check()if api.Enabled then return step()end;return false end
 function api.SetEnabled(value)
  value=value==true;if api.Enabled==value then return end
  api.Enabled=value;clear();elapsed=0
  if link then link:Disconnect();link=nil end
  if value then link=scope:Connect(game:GetService('RunService').Heartbeat,function(dt)elapsed+=dt;if elapsed<.25 then return end;elapsed=0;step()end)end
 end
 function api.Destroy()api.SetEnabled(false)end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["Pain"]=[=====[
return function(scope)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local PainOneShot = {
    Enabled = false,
    OneShot = true,
    MaxDistance = 60, 
    MaxCombo = 4,     
    TargetPlayers = true,
    TargetNPCs = false,
}

local maxVector = Vector3.new(9e30, 9e30, 9e30)
local combo = 1
local nextAt = 0
local lastAt = -math.huge
local connection = nil
local lastTool,lastCharacter,lastTarget


local function getPainFruit()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    
    
    for _, tool in pairs(char:GetChildren()) do
        if tool:IsA("Tool") then
            local name = tool.Name:lower()
            if name:find("pain", 1, true) or name:find("paw", 1, true) or (not PainOneShot.TargetProvider and tool:FindFirstChild("LeftClickRemote")) then
                return tool
            end
        end
    end
    
    
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp then
        for _, tool in pairs(bp:GetChildren()) do
            if tool:IsA("Tool") then
                local name = tool.Name:lower()
                if name:find("pain", 1, true) or name:find("paw", 1, true) or (not PainOneShot.TargetProvider and tool:FindFirstChild("LeftClickRemote")) then
                    if hum then pcall(function() hum:EquipTool(tool) end) end
                    return tool
                end
            end
        end
    end
    return nil
end


local function getNearestTarget()
    local char = LocalPlayer.Character
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    local bestTarget = nil
    local shortestDist = PainOneShot.MaxDistance

    
    if PainOneShot.TargetPlayers then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local tChar = player.Character
                local tHum = tChar:FindFirstChildOfClass("Humanoid")
                local tRoot = tChar:FindFirstChild("HumanoidRootPart")
                if tHum and tHum.Health > 0 and tRoot then
                    if not tChar:FindFirstChildOfClass("ForceField") then
                        local dist = (tRoot.Position - myRoot.Position).Magnitude
                        if dist < shortestDist then
                            shortestDist = dist
                            bestTarget = tRoot
                        end
                    end
                end
            end
        end
    end

    
    if not bestTarget and PainOneShot.TargetNPCs then
        local enemies = workspace:FindFirstChild("Enemies")
        if enemies then
            for _, npc in ipairs(enemies:GetChildren()) do
                local nHum = npc:FindFirstChildOfClass("Humanoid")
                local nRoot = npc:FindFirstChild("HumanoidRootPart")
                if nHum and nHum.Health > 0 and nRoot then
                    local dist = (nRoot.Position - myRoot.Position).Magnitude
                    if dist < shortestDist then
                        shortestDist = dist
                        bestTarget = nRoot
                    end
                end
            end
        end
    end

    return bestTarget
end


local function step()
    if not PainOneShot.Enabled then return end
    
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local myRoot = char and char:FindFirstChild("HumanoidRootPart")
    if not char or not hum or hum.Health <= 0 or not myRoot then return end

    
    local stun = char:FindFirstChild("Stun")
    local busy = char:FindFirstChild("Busy")
    if (stun and (tonumber(stun.Value) or 0) > 0) or (busy and busy.Value == true) or char:GetAttribute("Busy") == true then
        return
    end

    local chosenTarget
    if PainOneShot.TargetProvider then
        chosenTarget=PainOneShot.TargetProvider()
        if not chosenTarget then return end
    end
    local fruit = getPainFruit()
    if not fruit then return end

    local remote = fruit:FindFirstChild("LeftClickRemote") or fruit:FindFirstChild("ClickRemote")
    if not remote then return end

    local targetRoot = chosenTarget or getNearestTarget()
    if not targetRoot then return end
    if (targetRoot.Position-myRoot.Position).Magnitude>=PainOneShot.MaxDistance then return end

    if lastTool~=fruit or lastCharacter~=char or lastTarget~=targetRoot then combo=1;nextAt=0;lastAt=-math.huge;lastTool,lastCharacter,lastTarget=fruit,char,targetRoot end
    local now = tick()
    if now < nextAt then return end
    if now - lastAt > 1 then combo = 1 end
    if combo > PainOneShot.MaxCombo then combo = 1 end

    
    local dx = targetRoot.Position.X - myRoot.Position.X
    local dz = targetRoot.Position.Z - myRoot.Position.Z
    local length = math.sqrt(dx * dx + dz * dz)
    local direction = length > 0.001 and Vector3.new(dx / length, 0, dz / length) or Vector3.new(0, 0, -1)

    local firedCombo = combo
    local fireDirection = (firedCombo >= PainOneShot.MaxCombo) and maxVector or direction
    local cd = tonumber(char:GetAttribute("FruitTAPCooldown")) or 0
    local interval = (firedCombo >= PainOneShot.MaxCombo) and 0.45 or math.max(0.05, 0.18 - cd)

    lastAt = now
    nextAt = now + interval

    
    local attackPosition,attackOrigin=targetRoot.Position,myRoot.CFrame
    local first=pcall(function()remote:FireServer(maxVector, PainOneShot.MaxCombo, false)end)

    
    local second=pcall(function()remote:FireServer(fireDirection, firedCombo, true)end)
    if first and second and PainOneShot.OnHit then PainOneShot.OnHit(targetRoot.Parent,attackPosition,attackOrigin)end

    combo = (firedCombo < PainOneShot.MaxCombo) and (firedCombo + 1) or 1
end

function PainOneShot.Start()
    PainOneShot.Stop()
    PainOneShot.Enabled = true
    lastTool,lastCharacter,lastTarget=nil,nil,nil
    combo = 1
    nextAt = 0
    lastAt = -math.huge
    connection = scope:Connect(RunService.Heartbeat,function()
        pcall(step)
    end)
end

function PainOneShot.Stop()
    PainOneShot.Enabled = false
    if connection then
        connection:Disconnect()
        connection = nil
    end
end



scope.Hooks[#scope.Hooks+1]=PainOneShot.Stop
return PainOneShot
end
]=====],
["Performance"]=[=====[
return function(scope)
local Scope=scope;local task=scope.Task

local Players=game:GetService('Players')
local Workspace=game:GetService('Workspace')
local Lighting=game:GetService('Lighting')
local player=Players.LocalPlayer
local M={FFlags1Enabled=false,NoAnimEnabled=false,LastFlagResult={Supported=false,Requested=0,Accepted=0,Rejected=0,Verified=0}}
local snapshots,connections,pending={}, {}, {}
local version,queued,applying=0,false,false
local scanThread,flushThread
local savedFlags,previousCap={},nil
local function disconnect(list)
    for _,c in ipairs(list) do c:Disconnect() end;table.clear(list)
end
local function set(object,key,value)
    local ok,current=pcall(function() return object[key] end)
    if not ok or current==value then return end
    snapshots[object]=snapshots[object] or {}
    if not snapshots[object][key] then snapshots[object][key]={Before=current} end
    local entry=snapshots[object][key]
    local success=pcall(function() object[key]=value end)
    if success then entry.Applied=value end
end
local function protected(object)
    local node=object
    while node and node~=Workspace do
        if node:GetAttribute('WinterSoulOwned') then return true end
        if node:IsA('Model') and node:FindFirstChildOfClass('Humanoid') then return true end
        node=node.Parent
    end
    return false
end
local function optimize(object)
    if not object.Parent or protected(object) then return end
    if object:IsA('BasePart') then
        set(object,'Material',Enum.Material.SmoothPlastic);set(object,'Reflectance',0);set(object,'CastShadow',false)
    elseif object:IsA('Decal') or object:IsA('Texture') then set(object,'Transparency',1)
    elseif object:IsA('ParticleEmitter') or object:IsA('Trail') or object:IsA('Beam') or object:IsA('Smoke') or object:IsA('Fire') or object:IsA('Sparkles') then set(object,'Enabled',false) end
end
local function atmosphere()
    if applying or not M.FFlags1Enabled then return end;applying=true
    set(Lighting,'GlobalShadows',false)
    for _,effect in ipairs(Lighting:GetDescendants()) do
        if effect:GetAttribute('WinterSoulOwned') or effect.Name:find('WinterSoul',1,true) then continue end
        if effect:IsA('ColorCorrectionEffect') or effect:IsA('BlurEffect') or effect:IsA('BloomEffect') or effect:IsA('DepthOfFieldEffect') or effect:IsA('SunRaysEffect') then set(effect,'Enabled',false)
        elseif effect:IsA('Atmosphere') then set(effect,'Density',0);set(effect,'Haze',0);set(effect,'Glare',0) end
    end
    applying=false
end
local function flagRequests()
    local setter=type(setfflag)=='function' and setfflag
    local getter=type(getfflag)=='function' and getfflag
    local report={Supported=setter~=nil,Requested=0,Accepted=0,Rejected=0,Verified=0}
    if setter then
        for name,value in pairs({FFlagGlobalWindRendering='False',FIntFRMMinGrassDistance='0',FIntFRMMaxGrassDistance='0'}) do
            local oldOk,old=false,nil
            if getter then oldOk,old=pcall(getter,name) end
            report.Requested+=1
            if not oldOk then report.Rejected+=1;continue end
            local ok=pcall(setter,name,value)
            if ok then
                report.Accepted+=1
                if oldOk then savedFlags[name]={Before=old,Applied=value} end
                if getter then local readOk,read=pcall(getter,name);if readOk and tostring(read):lower()==value:lower() then report.Verified+=1 end end
            else report.Rejected+=1 end
        end
    end
    M.LastFlagResult=report
end
function M.SetFFlags1(enabled)
    enabled=enabled==true;if enabled==M.FFlags1Enabled then return end
    M.FFlags1Enabled=enabled;version+=1;local token=version
    if not enabled then
        disconnect(connections);queued=false;table.clear(pending)
        if scanThread then pcall(task.cancel,scanThread);scanThread=nil end
        if flushThread then pcall(task.cancel,flushThread);flushThread=nil end
        for object,properties in pairs(snapshots) do
            for property,record in pairs(properties) do pcall(function() if object[property]==record.Applied then object[property]=record.Before end end) end
        end
        table.clear(snapshots)
        if type(setfflag)=='function' then for name,record in pairs(savedFlags) do pcall(setfflag,name,tostring(record.Before)) end end
        table.clear(savedFlags)
        if M.LowEffectsEnabled then M.SetLowEffects(false);M.SetLowEffects(true)end
        if previousCap and type(setfpscap)=='function' then pcall(setfpscap,previousCap) end;previousCap=nil
        return
    end
    flagRequests()
    if type(setfpscap)=='function'and type(getfpscap)=='function'then
        local ok,current=pcall(getfpscap);if ok then previousCap=tonumber(current)end
        if previousCap then pcall(setfpscap,math.max(120,previousCap))end
    end
    atmosphere()
    local function flush()
        local count=0
        while M.FFlags1Enabled and version==token and next(pending) do
            local batch=pending;pending={}
            for object in pairs(batch) do
                if not M.FFlags1Enabled or version~=token then queued=false;return end
                optimize(object);count+=1;if count%200==0 then task.wait() end
            end
        end
        queued=false;flushThread=nil
    end
    connections[#connections+1]=Scope:Connect(Workspace.DescendantAdded,function(object)
        if object:GetAttribute('WinterSoulOwned') then return end
        pending[object]=true;if not queued then queued=true;flushThread=task.defer(flush) end
    end)
    connections[#connections+1]=Scope:Connect(Workspace.DescendantRemoving,function(object) snapshots[object]=nil;pending[object]=nil end)
    connections[#connections+1]=Scope:Connect(Lighting.DescendantAdded,atmosphere)
    connections[#connections+1]=Scope:Connect(Lighting:GetPropertyChangedSignal('GlobalShadows'),atmosphere)
    scanThread=task.spawn(function()
        local count=0
        for _,object in ipairs(Workspace:GetDescendants()) do
            if not M.FFlags1Enabled or version~=token then return end
            optimize(object);count+=1;if count%200==0 then task.wait() end
        end
    end)
end
function M.ApplyFastFFlags() M.SetFFlags1(true) end
local effectRecords,effectConnections={},{}
function M.SetLowEffects(value)
 value=value==true
 disconnect(effectConnections)
 if not value then
  for object,record in pairs(effectRecords)do
   pcall(function()
    if M.FFlags1Enabled then
     snapshots[object]=snapshots[object]or {};snapshots[object].Enabled=snapshots[object].Enabled or {Before=record,Applied=false}
    elseif object.Enabled==false then object.Enabled=record end
   end)
  end
  table.clear(effectRecords);M.LowEffectsEnabled=false;return
 end
 M.LowEffectsEnabled=true
 local function apply(object)
  if protected(object)or object.Name:find('WinterSoul',1,true)then return end
  if object:IsA('ParticleEmitter')or object:IsA('Trail')or object:IsA('Beam')or object:IsA('Smoke')or object:IsA('Fire')or object:IsA('Sparkles')or object:IsA('PostEffect')then
   pcall(function()if effectRecords[object]==nil then effectRecords[object]=object.Enabled end;object.Enabled=false end)
  end
 end
 for _,root in ipairs({Workspace,Lighting})do
  for _,object in ipairs(root:GetDescendants())do apply(object)end
  effectConnections[#effectConnections+1]=Scope:Connect(root.DescendantAdded,apply)
  effectConnections[#effectConnections+1]=Scope:Connect(root.DescendantRemoving,function(object)effectRecords[object]=nil end)
 end
end
function M.ApplyFlagJSON(text)
 assert(type(text)=='string'and #text<=32768,'Enter at most 32 KB of flag JSON.')
 local flags=game:GetService('HttpService'):JSONDecode(text)
 assert(type(flags)=='table','Expected a JSON object of flags.')
 local report={Supported=type(setfflag)=='function',Requested=0,Accepted=0,Rejected=0,Verified=0}
 for name,value in pairs(flags)do
  assert(type(name)=='string'and #name<=160 and name:match('^[%w_]+$'),'Invalid flag name.')
  assert(type(value)=='string'or type(value)=='number'or type(value)=='boolean','Flag values must be strings, numbers or booleans.')
 end
 for name,value in pairs(flags)do
  local textValue=tostring(value);report.Requested+=1
  if type(setfflag)~='function'then report.Rejected+=1;continue end
  local before,readable
  if type(getfflag)=='function'then readable,before=pcall(getfflag,name)end
  local ok=pcall(setfflag,name,textValue)
  if ok then
   report.Accepted+=1
   if readable then savedFlags[name]=savedFlags[name]or {Before=before};savedFlags[name].Applied=textValue end
   if type(getfflag)=='function'then local readOk,current=pcall(getfflag,name);if readOk and tostring(current):lower()==textValue:lower()then report.Verified+=1 end end
  else report.Rejected+=1 end
 end
 M.LastFlagResult=report;return report
end
function M.RestoreGraphics()
 M.SetLowEffects(false);M.SetFFlags1(false)
 if type(setfflag)=='function'then for name,record in pairs(savedFlags)do pcall(setfflag,name,tostring(record.Before))end end
 table.clear(savedFlags)
end
local destroyBeforeEffects=M.Destroy
function M.Destroy()M.RestoreGraphics();if destroyBeforeEffects then destroyBeforeEffects()end end

scope.Hooks[#scope.Hooks+1]=M.Destroy
return M
end
]=====],
["PlayerList"]=[=====[
return function(scope,parent,asset,locale,onResize)
 local players=game:GetService('Players');local me=players.LocalPlayer;local U=UDim2.fromOffset;local C=Color3.fromRGB
 local api={Active=false,Entries={},Height=90,Width=914};local generation=0;local timer;local destroyed=false;local thumbnails={}
 local function t(s)return locale and locale.T(s)or s end
 local function new(kind,host,props)local o=scope:New(kind,host);for k,v in pairs(props)do o[k]=v end;return o end
 local function label(host,name,value,x,y,w,h,size,color)
  return new('TextLabel',host,{Name=name,Text=value,Position=U(x,y),Size=U(w,h),BackgroundTransparency=1,TextSize=size,FontFace=Font.new('rbxasset://fonts/families/Roboto.json'),TextColor3=color or C(233,233,233),TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,TextTruncate=Enum.TextTruncate.AtEnd})
 end
 local empty=label(parent,'EmptyPlayers',t('No players available.'),24,0,800,72,19,C(150,150,150))
 local function value(who,folder,key)
  local data=who:FindFirstChild(folder);local field=data and data:FindFirstChild(key);return field and field.Value
 end
 local function compact(n)
  n=tonumber(n);if not n then return'—'end
  if n>=1000000 then return string.format('%.2fM',n/1000000)elseif n>=1000 then return string.format('%.1fK',n/1000)end;return tostring(math.floor(n))
 end
 local function root(character)return character and(character:FindFirstChild('HumanoidRootPart')or character:FindFirstChild('UpperTorso')or character:FindFirstChild('Torso'))end
 local function pvpStatus(who)
  local knownOn=false
  for _,host in pairs({who,who.Character,who:FindFirstChild('Data')})do if host then
   for _,name in ipairs({'PvpDisabled','PvPDisabled','PVPDisabled'})do
    local marker=host:FindFirstChild(name);local flag=host:GetAttribute(name)
    if marker and marker:IsA('BoolValue')then if marker.Value then return'PvP Off'end;knownOn=true end
    if flag==true then return'PvP Off'elseif flag==false then knownOn=true end
   end
   for _,name in ipairs({'PvpEnabled','PvPEnabled','PVPEnabled'})do
    local marker=host:FindFirstChild(name);local flag=host:GetAttribute(name)
    if marker and marker:IsA('BoolValue')then if not marker.Value then return'PvP Off'end;knownOn=true end
    if flag==false then return'PvP Off'elseif flag==true then knownOn=true end
   end
  end end
  if knownOn then return'PvP On'end
  if who==me then
   local gui=me:FindFirstChildOfClass('PlayerGui');local main=gui and gui:FindFirstChild('Main');local label=main and main:FindFirstChild('PvpDisabled')
   if label and label:IsA('GuiObject')then return label.Visible and'PvP Off'or'PvP On'end
  end
  return'PvP Unknown'
 end
 local function update(entry)
  local who=entry.Player;local char=who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid');local r,localRoot=root(char),root(me.Character)
  entry.PvP.Text=t(pvpStatus(who))
  entry.Name.Text=who.DisplayName~=''and who.DisplayName or who.Name;entry.Username.Text='@'..who.Name
  local team=who.Team and who.Team.Name or'—';local level=value(who,'Data','Level');local bounty=value(who,'leaderstats','Bounty/Honor')or value(who,'Data','Bounty')
  entry.Details.Text=t('Level')..' '..tostring(level or'—')..' · '..t(team)..' · '..t('Bounty')..' '..compact(bounty)
  local fruit=value(who,'Data','DevilFruit');local tool=char and char:FindFirstChildOfClass('Tool')
  entry.Loadout.Text=t('Fruit')..': '..tostring(fruit or'—')..' · '..t('Equipped')..': '..(tool and tool.Name or'—')
  local distance=r and localRoot and tostring(math.floor((r.Position-localRoot.Position).Magnitude))..' studs'or'—'
  entry.Health.Text=(hum and tostring(math.max(0,math.floor(hum.Health)))..' / '..tostring(math.floor(hum.MaxHealth))..' HP'or t('Respawning'))..' · '..distance
 end
 local function create(who)
  local card=new('Frame',parent,{Name='Player_'..who.UserId,BackgroundColor3=C(19,19,19),BackgroundTransparency=.12,BorderSizePixel=0})
  new('UICorner',card,{CornerRadius=UDim.new(0,18)});new('UIStroke',card,{Color=C(73,73,73),Transparency=.45,Thickness=1.2,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
  local avatar=new('ImageLabel',card,{Name='Avatar',Image=thumbnails[who.UserId]or asset('logo'),BackgroundTransparency=1,ScaleType=Enum.ScaleType.Crop});new('UICorner',avatar,{CornerRadius=UDim.new(1,0)})
  local entry={Player=who,Root=card,Avatar=avatar,PvP=label(card,'PvPStatus','',650,46,240,20,14,C(190,190,190)),Name=label(card,'DisplayName','',96,12,420,29,21),Username=label(card,'Username','',96,42,420,22,15,C(153,153,153)),Details=label(card,'Details','',96,69,690,24,16,C(173,173,173)),Loadout=label(card,'Loadout','',96,96,690,24,15,C(153,153,153)),Health=label(card,'Health','',650,18,240,24,15,C(184,184,184))}
  api.Entries[who]=entry
  if not thumbnails[who.UserId]then scope.Task.spawn(function()
   local ok,image=pcall(function()return players:GetUserThumbnailAsync(who.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)end)
   if ok and not destroyed and api.Entries[who]==entry then thumbnails[who.UserId]=image;avatar.Image=image end
  end)end
  return entry
 end
 function api.Layout(width)
  api.Width=width;local phone=width<500;local height=phone and 176 or 132;local ordered={}
  for _,entry in pairs(api.Entries)do ordered[#ordered+1]=entry end
  table.sort(ordered,function(a,b)return a.Player.Name:lower()<b.Player.Name:lower()end)
  for i,e in ipairs(ordered)do
   e.Root.Position=U(0,(i-1)*(height+12));e.Root.Size=U(width,height)
   e.Avatar.Position=U(18,16);e.Avatar.Size=U(phone and 54 or 60,phone and 54 or 60)
   e.Name.Position=U(phone and 88 or 96,12);e.Name.Size=U(width-(phone and 106 or 360),29);e.Name.TextSize=phone and 18 or 21
   e.Username.Position=U(phone and 88 or 96,42);e.Username.Size=U(width-(phone and 106 or 360),22)
   e.Details.Position=U(phone and 18 or 96,phone and 90 or 69);e.Details.Size=U(width-(phone and 36 or 120),24);e.Details.TextSize=phone and 14 or 16
   e.Loadout.Position=U(phone and 18 or 96,phone and 116 or 96);e.Loadout.Size=U(width-(phone and 36 or 120),24);e.Loadout.TextSize=phone and 13 or 15
   e.PvP.Position=U(phone and 88 or width-265,phone and 64 or 46);e.PvP.Size=U(phone and width-106 or 240,20);e.PvP.TextSize=phone and 12 or 14;e.PvP.TextXAlignment=phone and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
   e.Health.Position=U(phone and 18 or width-265,phone and 148 or 18);e.Health.Size=U(phone and width-36 or 240,20);e.Health.TextSize=phone and 12 or 15;e.Health.TextXAlignment=phone and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
  end
  empty.Visible=#ordered==0;empty.Size=U(width-48,72);empty.Text=t('No players available.')
  api.Height=math.max(90,#ordered*(height+12));if onResize then onResize(api.Height)end
 end
 local function render()
  if destroyed or not api.Active then return end
  local live={};for _,who in ipairs(players:GetPlayers())do live[who]=true;update(api.Entries[who]or create(who))end
  for who,e in pairs(api.Entries)do if not live[who]then e.Root:Destroy();api.Entries[who]=nil;thumbnails[who.UserId]=nil end end
  api.Layout(api.Width)
 end
 function api.SetActive(value)
  value=value==true;if destroyed or api.Active==value then return end
  api.Active=value;generation+=1;local token=generation
  if timer then pcall(scope.Task.cancel,timer);timer=nil end
  if not value then return end
  local function refresh()if destroyed or not api.Active or generation~=token then return end;render();timer=scope.Task.delay(1,refresh)end
  refresh()
 end
 if locale then local unsubscribe=locale.OnChanged(render);scope.Hooks[#scope.Hooks+1]=unsubscribe end
 scope:Connect(players.PlayerAdded,function()if api.Active then render()end end)
 scope:Connect(players.PlayerRemoving,function(who)
  local entry=api.Entries[who];if entry then entry.Root:Destroy();api.Entries[who]=nil;thumbnails[who.UserId]=nil;api.Layout(api.Width)end
 end)
 scope.Hooks[#scope.Hooks+1]=function()destroyed=true;api.Active=false;generation+=1;table.clear(api.Entries);table.clear(thumbnails)end
 return api
end
]=====],
["I18n"]=[=====[
local catalog={["Main"]={["es"]="Principal",["vi"]="Chính",["pt"]="Principal",["fr"]="Accueil"},
["Misc"]={["es"]="Extras",["vi"]="Tiện ích",["pt"]="Extras",["fr"]="Divers"},
["Settings"]={["es"]="Ajustes",["vi"]="Cài đặt",["pt"]="Configurações",["fr"]="Paramètres"},
["Credits"]={["es"]="Créditos",["vi"]="Ghi công",["pt"]="Créditos",["fr"]="Crédits"},
["Language"]={["es"]="Idioma",["vi"]="Ngôn ngữ",["pt"]="Idioma",["fr"]="Langue"},
["Player"]={["es"]="Jugador",["vi"]="Người chơi",["pt"]="Jogador",["fr"]="Joueur"},
["Search..."]={["es"]="Buscar...",["vi"]="Tìm kiếm...",["pt"]="Pesquisar...",["fr"]="Rechercher..."},
["Auto Bounty"]={["es"]="Caza automática",["vi"]="Săn tiền thưởng",["pt"]="Caça automática",["fr"]="Chasse automatique"},
["Auto Bounty • Fast • Reliable"]={["es"]="Caza automática • Rápida • Fiable",["vi"]="Săn tiền thưởng • Nhanh • Ổn định",["pt"]="Caça automática • Rápida • Confiável",["fr"]="Chasse automatique • Rapide • Fiable"},
["Combat and target controls"]={["es"]="Controles de combate y objetivos",["vi"]="Điều khiển chiến đấu và mục tiêu",["pt"]="Controles de combate e alvos",["fr"]="Commandes de combat et de ciblage"},
["Movement and saved preferences"]={["es"]="Movimiento y preferencias guardadas",["vi"]="Di chuyển và tùy chọn đã lưu",["pt"]="Movimento e preferências salvas",["fr"]="Déplacement et préférences enregistrées"},
["Made with care • By Darling"]={["es"]="Creado con cuidado • Por Darling",["vi"]="Được chăm chút • Bởi Darling",["pt"]="Feito com cuidado • Por Darling",["fr"]="Créé avec soin • Par Darling"},
["Automatically find and collect bounties."]={["es"]="Busca objetivos y consigue recompensas automáticamente.",["vi"]="Tự động tìm mục tiêu và nhận tiền thưởng.",["pt"]="Encontre alvos e ganhe recompensas automaticamente.",["fr"]="Trouvez des cibles et gagnez des primes automatiquement."},
["Bounties Collected"]={["es"]="Recompensas obtenidas",["vi"]="Tiền thưởng đã nhận",["pt"]="Recompensas obtidas",["fr"]="Primes obtenues"},
["Collected"]={["es"]="Ganado",["vi"]="Đã nhận",["pt"]="Ganhos",["fr"]="Gains"},
["Runtime"]={["es"]="Tiempo activo",["vi"]="Thời gian chạy",["pt"]="Tempo ativo",["fr"]="Durée"},
["Auto Settings"]={["es"]="Ajustes automáticos",["vi"]="Cài đặt tự động",["pt"]="Configurações automáticas",["fr"]="Réglages automatiques"},
["Resume automatically after server changes."]={["es"]="Reanuda automáticamente al cambiar de servidor.",["vi"]="Tự động tiếp tục khi đổi máy chủ.",["pt"]="Retome automaticamente ao trocar de servidor.",["fr"]="Reprendre automatiquement après un changement de serveur."},
["Server Hop"]={["es"]="Cambiar de servidor",["vi"]="Đổi máy chủ",["pt"]="Trocar de servidor",["fr"]="Changer de serveur"},
["Find a fresh server when targets run out."]={["es"]="Busca otro servidor cuando no queden objetivos.",["vi"]="Tìm máy chủ khác khi hết mục tiêu.",["pt"]="Encontre outro servidor quando acabarem os alvos.",["fr"]="Chercher un autre serveur lorsqu’il n’y a plus de cibles."},
["Auto Ken"]={["es"]="Ken automático",["vi"]="Tự động bật Ken",["pt"]="Ken automático",["fr"]="Ken automatique"},
["Enable observation while hunting."]={["es"]="Activa la observación durante la caza.",["vi"]="Bật Haki Quan Sát khi săn mục tiêu.",["pt"]="Ative a observação durante a caça.",["fr"]="Activer l’observation pendant la chasse."},
["Auto Haki"]={["es"]="Haki automático",["vi"]="Tự động bật Haki",["pt"]="Haki automático",["fr"]="Haki automatique"},
["Maintain armament during combat."]={["es"]="Mantiene el Haki de armamento en combate.",["vi"]="Duy trì Haki Vũ Trang khi chiến đấu.",["pt"]="Mantenha o Haki do Armamento no combate.",["fr"]="Maintenir le Haki de l’Armement au combat."},
["Auto V3"]={["es"]="V3 automática",["vi"]="Tự động dùng V3",["pt"]="V3 automática",["fr"]="V3 automatique"},
["Use the race skill during combat."]={["es"]="Usa la habilidad de raza durante el combate.",["vi"]="Dùng kỹ năng tộc khi chiến đấu.",["pt"]="Use a habilidade da raça durante o combate.",["fr"]="Utiliser la compétence de race au combat."},
["Auto V4"]={["es"]="V4 automática",["vi"]="Tự động dùng V4",["pt"]="V4 automática",["fr"]="V4 automatique"},
["Transform when charge is ready."]={["es"]="Se transforma cuando la carga está lista.",["vi"]="Biến hình khi đã tích đủ năng lượng.",["pt"]="Transforme-se quando a carga estiver pronta.",["fr"]="Se transformer dès que la charge est prête."},
["Kitsune One Shot"]={["es"]="One Shot de Kitsune",["vi"]="Kitsune hạ gục một đòn",["pt"]="One Shot de Kitsune",["fr"]="One Shot Kitsune"},
["Use the optional original combo."]={["es"]="Usa el combo original opcional.",["vi"]="Dùng chuỗi chiêu gốc tùy chọn.",["pt"]="Use o combo original opcional.",["fr"]="Utiliser le combo d’origine facultatif."},
["Player ESP"]={["es"]="ESP de jugadores",["vi"]="ESP người chơi",["pt"]="ESP de jogadores",["fr"]="ESP des joueurs"},
["Show players, health and distance."]={["es"]="Muestra jugadores, vida y distancia.",["vi"]="Hiển thị người chơi, máu và khoảng cách.",["pt"]="Mostre jogadores, vida e distância.",["fr"]="Afficher les joueurs, leur vie et leur distance."},
["Anti Seat"]={["es"]="Evitar asientos",["vi"]="Chống ngồi ghế",["pt"]="Evitar assentos",["fr"]="Éviter les sièges"},
["Avoid seats while hunting."]={["es"]="Evita sentarse durante la caza.",["vi"]="Tránh ngồi xuống khi săn mục tiêu.",["pt"]="Evite sentar durante a caça.",["fr"]="Éviter de s’asseoir pendant la chasse."},
["Boat Extraction"]={["es"]="Extracción con barco",["vi"]="Đưa mục tiêu ra bằng thuyền",["pt"]="Extração com barco",["fr"]="Extraction en bateau"},
["Use boats for safe-zone targets. Starts Off."]={["es"]="Usa barcos para objetivos en zona segura. Desactivado al inicio.",["vi"]="Dùng thuyền cho mục tiêu trong vùng an toàn. Mặc định tắt.",["pt"]="Use barcos para alvos na zona segura. Desativado por padrão.",["fr"]="Utiliser un bateau pour les cibles en zone sûre. Désactivé par défaut."},
["Anti Lava"]={["es"]="Protección contra lava",["vi"]="Chống dung nham",["pt"]="Proteção contra lava",["fr"]="Protection contre la lave"},
["Local lava contact and surface protection."]={["es"]="Protección local de contacto y superficie de lava.",["vi"]="Bảo vệ cục bộ khi tiếp xúc bề mặt dung nham.",["pt"]="Proteção local contra contato e superfície de lava.",["fr"]="Protection locale contre le contact avec la lave."},
["Walk on Water"]={["es"]="Caminar sobre el agua",["vi"]="Đi trên mặt nước",["pt"]="Andar sobre a água",["fr"]="Marcher sur l’eau"},
["Local support above the water surface."]={["es"]="Soporte local sobre la superficie del agua.",["vi"]="Tạo điểm tựa cục bộ trên mặt nước.",["pt"]="Apoio local acima da superfície da água.",["fr"]="Appui local au-dessus de la surface de l’eau."},
["No Camera Shake"]={["es"]="Sin sacudidas de cámara",["vi"]="Tắt rung camera",["pt"]="Sem tremor de câmera",["fr"]="Sans secousses de caméra"},
["Suppress native shake and camera offsets."]={["es"]="Reduce las sacudidas y desplazamientos de cámara.",["vi"]="Loại bỏ rung và độ lệch camera.",["pt"]="Reduza tremores e deslocamentos da câmera.",["fr"]="Supprimer les secousses et décalages de caméra."},
["Target Tracer"]={["es"]="Línea al objetivo",["vi"]="Đường chỉ mục tiêu",["pt"]="Linha até o alvo",["fr"]="Ligne vers la cible"},
["White line to the current selected target."]={["es"]="Línea blanca hacia el objetivo seleccionado.",["vi"]="Đường trắng đến mục tiêu đang chọn.",["pt"]="Linha branca até o alvo selecionado.",["fr"]="Ligne blanche vers la cible sélectionnée."},
["Skip Target"]={["es"]="Omitir objetivo",["vi"]="Bỏ qua mục tiêu",["pt"]="Pular alvo",["fr"]="Ignorer la cible"},
["Hop Server"]={["es"]="Cambiar de servidor",["vi"]="Đổi máy chủ",["pt"]="Trocar de servidor",["fr"]="Changer de serveur"},
["Join Team"]={["es"]="Equipo",["vi"]="Chọn phe",["pt"]="Equipe",["fr"]="Équipe"},
["Pirates"]={["es"]="Piratas",["vi"]="Hải tặc",["pt"]="Piratas",["fr"]="Pirates"},
["Marines"]={["es"]="Marines",["vi"]="Hải quân",["pt"]="Marinheiros",["fr"]="Marine"},
["Boat Type"]={["es"]="Tipo de barco",["vi"]="Loại thuyền",["pt"]="Tipo de barco",["fr"]="Type de bateau"},
["Travel Speed"]={["es"]="Velocidad de viaje",["vi"]="Tốc độ di chuyển",["pt"]="Velocidade de viagem",["fr"]="Vitesse de déplacement"},
["Minimum Target Level"]={["es"]="Nivel mínimo del objetivo",["vi"]="Cấp mục tiêu tối thiểu",["pt"]="Nível mínimo do alvo",["fr"]="Niveau minimum de la cible"},
["Minimum Bounty"]={["es"]="Recompensa mínima",["vi"]="Tiền thưởng tối thiểu",["pt"]="Recompensa mínima",["fr"]="Prime minimale"},
["Retreat Health"]={["es"]="Vida para escapar",["vi"]="Máu để rút lui",["pt"]="Vida para recuar",["fr"]="Vie déclenchant la retraite"},
["Return Health"]={["es"]="Vida para volver",["vi"]="Máu để quay lại",["pt"]="Vida para voltar",["fr"]="Vie nécessaire au retour"},
["Save Settings"]={["es"]="Guardar ajustes",["vi"]="Lưu cài đặt",["pt"]="Salvar configurações",["fr"]="Enregistrer les réglages"},
["Settings saved on this device."]={["es"]="Ajustes guardados en este dispositivo.",["vi"]="Đã lưu cài đặt trên thiết bị này.",["pt"]="Configurações salvas neste dispositivo.",["fr"]="Réglages enregistrés sur cet appareil."},
["Interface and Kit integration"]={["es"]="Interfaz e integración de Kitsune",["vi"]="Giao diện và tích hợp Kitsune",["pt"]="Interface e integração de Kitsune",["fr"]="Interface et intégration de Kitsune"},
["Original Kitsune combat and travel logic."]={["es"]="Lógica original de combate y viaje de Kitsune.",["vi"]="Giữ logic chiến đấu và di chuyển gốc của Kitsune.",["pt"]="Lógica original de combate e viagem de Kitsune.",["fr"]="Logique de combat et de déplacement Kitsune d’origine."},
["Ready"]={["es"]="Listo",["vi"]="Sẵn sàng",["pt"]="Pronto",["fr"]="Prêt"},
["Searching"]={["es"]="Buscando",["vi"]="Đang tìm",["pt"]="Procurando",["fr"]="Recherche"},
["Hopping"]={["es"]="Cambiando de servidor",["vi"]="Đang đổi máy chủ",["pt"]="Trocando de servidor",["fr"]="Changement de serveur"},
["Retreating"]={["es"]="Escapando",["vi"]="Đang rút lui",["pt"]="Recuando",["fr"]="Retraite"},
["Waiting for target"]={["es"]="Esperando al objetivo",["vi"]="Đang chờ mục tiêu",["pt"]="Aguardando o alvo",["fr"]="En attente de la cible"},
["Hunting {name}"]={["es"]="Cazando a {name}",["vi"]="Đang săn {name}",["pt"]="Caçando {name}",["fr"]="Chasse de {name}"},
["Boat"]={["es"]="Barco",["vi"]="Thuyền",["pt"]="Barco",["fr"]="Bateau"},
["Off"]={["es"]="Desactivado",["vi"]="Tắt",["pt"]="Desativado",["fr"]="Désactivé"},
["Hunt"]={["es"]="Cazando",["vi"]="Săn mục tiêu",["pt"]="Caçando",["fr"]="Chasse"},
["Extract"]={["es"]="Extrayendo",["vi"]="Đưa ra ngoài",["pt"]="Extraindo",["fr"]="Extraction"},
["Recover"]={["es"]="Recuperando vida",["vi"]="Hồi máu",["pt"]="Recuperando vida",["fr"]="Récupération de vie"},
["Respawn"]={["es"]="Reaparición",["vi"]="Hồi sinh",["pt"]="Renascimento",["fr"]="Réapparition"},
["Retry"]={["es"]="Reintentando",["vi"]="Thử lại",["pt"]="Tentando novamente",["fr"]="Nouvelle tentative"},
["Fallback"]={["es"]="Usando alternativa",["vi"]="Dùng phương án khác",["pt"]="Usando alternativa",["fr"]="Solution de secours"},
["Release"]={["es"]="Bajando del barco",["vi"]="Rời thuyền",["pt"]="Saindo do barco",["fr"]="Descente du bateau"},
["Empty"]={["es"]="Sin objetivos",["vi"]="Không có mục tiêu",["pt"]="Sem alvos",["fr"]="Aucune cible"},
["Hop"]={["es"]="Cambio de servidor",["vi"]="Đổi máy chủ",["pt"]="Troca de servidor",["fr"]="Changement de serveur"},
["Recovery"]={["es"]="Recuperando",["vi"]="Đang khôi phục",["pt"]="Recuperando",["fr"]="Rétablissement"},
["Choose"]={["es"]="Eligiendo objetivo",["vi"]="Chọn mục tiêu",["pt"]="Escolhendo alvo",["fr"]="Choix d’une cible"},
["LeaveBoat"]={["es"]="Saliendo del barco",["vi"]="Rời thuyền",["pt"]="Saindo do barco",["fr"]="Sortie du bateau"},
["ScoutDock"]={["es"]="Buscando muelle",["vi"]="Tìm bến thuyền",["pt"]="Procurando cais",["fr"]="Recherche d’un quai"},
["Dealer"]={["es"]="Yendo al vendedor",["vi"]="Đến người bán thuyền",["pt"]="Indo ao vendedor",["fr"]="Trajet vers le vendeur"},
["Purchase"]={["es"]="Comprando barco",["vi"]="Mua thuyền",["pt"]="Comprando barco",["fr"]="Achat d’un bateau"},
["Board"]={["es"]="Subiendo al barco",["vi"]="Lên thuyền",["pt"]="Entrando no barco",["fr"]="Embarquement"},
["Approach"]={["es"]="Acercándose",["vi"]="Đang tiếp cận",["pt"]="Aproximando",["fr"]="Approche"},
["Capture"]={["es"]="Recogiendo objetivo",["vi"]="Đón mục tiêu",["pt"]="Recolhendo alvo",["fr"]="Prise en charge"},
["Exit"]={["es"]="Saliendo de zona segura",["vi"]="Rời vùng an toàn",["pt"]="Saindo da zona segura",["fr"]="Sortie de la zone sûre"},
["Wait for your character to spawn."]={["es"]="Espera a que aparezca tu personaje.",["vi"]="Chờ nhân vật xuất hiện.",["pt"]="Espere seu personagem aparecer.",["fr"]="Attendez l’apparition de votre personnage."},
["This auto bounty requires Kitsune."]={["es"]="Esta caza automática requiere Kitsune.",["vi"]="Chế độ săn tiền thưởng này cần Kitsune.",["pt"]="Esta caça automática exige Kitsune.",["fr"]="Cette chasse automatique nécessite Kitsune."},
["There is no current target to skip."]={["es"]="No hay un objetivo que omitir.",["vi"]="Không có mục tiêu để bỏ qua.",["pt"]="Não há alvo para pular.",["fr"]="Aucune cible à ignorer."},
["Health recovered. Returning to the nearest target."]={["es"]="Vida recuperada. Volviendo al objetivo más cercano.",["vi"]="Đã hồi đủ máu. Quay lại mục tiêu gần nhất.",["pt"]="Vida recuperada. Voltando ao alvo mais próximo.",["fr"]="Vie récupérée. Retour vers la cible la plus proche."},
["Low health. Moving upward and away while scanning for targets."]={["es"]="Vida baja. Subiendo y alejándose mientras busca objetivos.",["vi"]="Máu thấp. Bay lên và tránh xa trong lúc tìm mục tiêu.",["pt"]="Vida baixa. Subindo e se afastando enquanto busca alvos.",["fr"]="Vie faible. Montée et éloignement pendant la recherche de cibles."},
["Auto Bounty STARTED"]={["es"]="Caza automática ACTIVADA",["vi"]="ĐÃ BẬT săn tiền thưởng",["pt"]="Caça automática ATIVADA",["fr"]="Chasse automatique ACTIVÉE"},
["Auto Bounty STOPPED"]={["es"]="Caza automática DETENIDA",["vi"]="ĐÃ DỪNG săn tiền thưởng",["pt"]="Caça automática PARADA",["fr"]="Chasse automatique ARRÊTÉE"},
["Recover health before changing servers."]={["es"]="Recupera vida antes de cambiar de servidor.",["vi"]="Hồi máu trước khi đổi máy chủ.",["pt"]="Recupere vida antes de trocar de servidor.",["fr"]="Récupérez votre vie avant de changer de serveur."},
["No kills for 5 minutes · changing server"]={["es"]="Sin bajas durante 5 minutos · cambiando de servidor",["vi"]="Không hạ gục ai trong 5 phút · đổi máy chủ",["pt"]="Sem abates por 5 minutos · trocando de servidor",["fr"]="Aucune élimination depuis 5 minutes · changement de serveur"},
["Server hop queued. Waiting for combat to end."]={["es"]="Cambio de servidor pendiente. Esperando a que termine el combate.",["vi"]="Đã lên lịch đổi máy chủ. Chờ hết giao tranh.",["pt"]="Troca de servidor na fila. Aguardando o fim do combate.",["fr"]="Changement de serveur en attente. Fin du combat requise."},
["Requesting a public server through Roblox matchmaking."]={["es"]="Buscando un servidor público mediante Roblox.",["vi"]="Đang tìm máy chủ công khai qua Roblox.",["pt"]="Buscando um servidor público pelo Roblox.",["fr"]="Recherche d’un serveur public via Roblox."},
["The teleport timed out. Trying another server."]={["es"]="El traslado agotó el tiempo. Probando otro servidor.",["vi"]="Dịch chuyển quá thời gian. Thử máy chủ khác.",["pt"]="O teleporte expirou. Tentando outro servidor.",["fr"]="Le téléport a expiré. Essai d’un autre serveur."},
["Teleport handoff received. Waiting for Roblox to move the session."]={["es"]="Traslado confirmado. Esperando a Roblox.",["vi"]="Đã nhận xác nhận dịch chuyển. Đang chờ Roblox.",["pt"]="Transferência confirmada. Aguardando o Roblox.",["fr"]="Transfert confirmé. En attente de Roblox."},
["Hunting PvP-enabled players outside safe zones"]={["es"]="Cazando jugadores con PvP activo fuera de zona segura",["vi"]="Săn người chơi bật PvP ngoài vùng an toàn",["pt"]="Caçando jogadores com PvP ativo fora da zona segura",["fr"]="Chasse des joueurs avec PvP actif hors des zones sûres"},
["Low health; escaping upward and away until return health"]={["es"]="Vida baja; escapando hasta recuperar la vida configurada",["vi"]="Máu thấp; rút lên cao và tránh xa đến khi hồi đủ máu",["pt"]="Vida baixa; recuando até recuperar a vida configurada",["fr"]="Vie faible ; retraite jusqu’au seuil de vie de retour"},
["Waiting for your character to respawn"]={["es"]="Esperando a que reaparezca tu personaje",["vi"]="Chờ nhân vật hồi sinh",["pt"]="Aguardando seu personagem renascer",["fr"]="En attente de la réapparition du personnage"},
["Hunt interrupted; restarting in 2s"]={["es"]="Caza interrumpida; reintentando en 2 s",["vi"]="Săn bị gián đoạn; thử lại sau 2 giây",["pt"]="Caça interrompida; reiniciando em 2 s",["fr"]="Chasse interrompue ; reprise dans 2 s"},
["Leaving the driver seat before resuming Kit"]={["es"]="Saliendo del asiento antes de reanudar Kitsune",["vi"]="Rời ghế lái trước khi tiếp tục Kitsune",["pt"]="Saindo do assento antes de retomar Kitsune",["fr"]="Sortie du siège avant de reprendre Kitsune"},
["Miracle unavailable; switching to Dinghy"]={["es"]="Miracle no disponible; cambiando a Dinghy",["vi"]="Không dùng được Miracle; chuyển sang Dinghy",["pt"]="Miracle indisponível; mudando para Dinghy",["fr"]="Miracle indisponible ; passage au Dinghy"},
["Checking players outside safe zones first"]={["es"]="Primero busca jugadores fuera de zona segura",["vi"]="Ưu tiên tìm người chơi ngoài vùng an toàn",["pt"]="Verificando primeiro jogadores fora da zona segura",["fr"]="Recherche prioritaire hors des zones sûres"},
["Requesting server hop"]={["es"]="Solicitando cambio de servidor",["vi"]="Đang yêu cầu đổi máy chủ",["pt"]="Solicitando troca de servidor",["fr"]="Demande de changement de serveur"},
["Boat extraction disabled"]={["es"]="Extracción con barco desactivada",["vi"]="Đã tắt đưa mục tiêu ra bằng thuyền",["pt"]="Extração com barco desativada",["fr"]="Extraction en bateau désactivée"},
["Automatic server hop cancelled; bounty remains enabled"]={["es"]="Cambio automático cancelado; la caza sigue activa",["vi"]="Đã hủy đổi máy chủ; vẫn tiếp tục săn",["pt"]="Troca automática cancelada; a caça continua ativa",["fr"]="Changement automatique annulé ; la chasse reste active"},
["Killed: {name}"]={["es"]="Eliminado: {name}",["vi"]="Đã hạ gục: {name}",["pt"]="Eliminado: {name}",["fr"]="Éliminé : {name}"},
["Skipped {name} for {seconds} seconds."]={["es"]="Se omitirá a {name} durante {seconds} segundos.",["vi"]="Bỏ qua {name} trong {seconds} giây.",["pt"]="Ignorando {name} por {seconds} segundos.",["fr"]="{name} ignoré pendant {seconds} secondes."},
["Joining another server. Attempt {attempt}."]={["es"]="Entrando a otro servidor. Intento {attempt}.",["vi"]="Đang vào máy chủ khác. Lần thử {attempt}.",["pt"]="Entrando em outro servidor. Tentativa {attempt}.",["fr"]="Connexion à un autre serveur. Tentative {attempt}."},
["Taking {name} 300 studs beyond the safe zone with {boat}"]={["es"]="Llevando a {name} 300 studs fuera de zona segura con {boat}",["vi"]="Đưa {name} ra xa vùng an toàn 300 stud bằng {boat}",["pt"]="Levando {name} 300 studs além da zona segura com {boat}",["fr"]="Transport de {name} à 300 studs de la zone sûre avec {boat}"},
["Retry 2/2"]={["es"]="Reintento 2/2",["vi"]="Thử lại 2/2",["pt"]="Nova tentativa 2/2",["fr"]="Nouvel essai 2/2"},
["Server change finished without a handoff; checking targets again"]={["es"]="El cambio no se completó; buscando objetivos otra vez",["vi"]="Chưa chuyển được máy chủ; kiểm tra lại mục tiêu",["pt"]="A troca não foi concluída; verificando alvos novamente",["fr"]="Changement non effectué ; nouvelle recherche de cibles"},
["Server hop was not acknowledged; retrying after 5s"]={["es"]="El servidor no respondió; reintentando en 5 s",["vi"]="Chưa xác nhận đổi máy chủ; thử lại sau 5 giây",["pt"]="Troca não confirmada; tentando em 5 s",["fr"]="Changement non confirmé ; nouvel essai dans 5 s"},
["An error occurred. Try again."]={["es"]="Ocurrió un error. Inténtalo de nuevo.",["vi"]="Đã xảy ra lỗi. Hãy thử lại.",["pt"]="Ocorreu um erro. Tente novamente.",["fr"]="Une erreur est survenue. Réessayez."},
["Your access key"]={["es"]="Tu clave de acceso",["vi"]="Khóa truy cập của bạn",["pt"]="Sua chave de acesso",["fr"]="Votre clé d’accès"},
["Paste your key"]={["es"]="Pega tu clave",["vi"]="Dán khóa của bạn",["pt"]="Cole sua chave",["fr"]="Collez votre clé"},
["Remember my key"]={["es"]="Recordar mi clave",["vi"]="Ghi nhớ khóa",["pt"]="Lembrar minha chave",["fr"]="Mémoriser ma clé"},
["Get Key"]={["es"]="Obtener clave",["vi"]="Lấy khóa",["pt"]="Obter chave",["fr"]="Obtenir une clé"},
["Verify Key"]={["es"]="Verificar clave",["vi"]="Kiểm tra khóa",["pt"]="Verificar chave",["fr"]="Vérifier la clé"},
["Verifying..."]={["es"]="Verificando...",["vi"]="Đang kiểm tra...",["pt"]="Verificando...",["fr"]="Vérification..."},
["Opening..."]={["es"]="Abriendo...",["vi"]="Đang mở...",["pt"]="Abrindo...",["fr"]="Ouverture..."},
["Enter your key to continue."]={["es"]="Introduce tu clave para continuar.",["vi"]="Nhập khóa để tiếp tục.",["pt"]="Insira sua chave para continuar.",["fr"]="Saisissez votre clé pour continuer."},
["Your key expired. Get a new key."]={["es"]="Tu clave caducó. Obtén una nueva.",["vi"]="Khóa đã hết hạn. Hãy lấy khóa mới.",["pt"]="Sua chave expirou. Obtenha outra.",["fr"]="Votre clé a expiré. Obtenez-en une nouvelle."},
["Access for this key has been revoked."]={["es"]="Se ha revocado el acceso de esta clave.",["vi"]="Quyền truy cập của khóa đã bị thu hồi.",["pt"]="O acesso desta chave foi revogado.",["fr"]="L’accès associé à cette clé a été révoqué."},
["This key belongs to another device. Reset its HWID on your key page."]={["es"]="Esta clave pertenece a otro dispositivo. Restablece su HWID en la página de claves.",["vi"]="Khóa thuộc thiết bị khác. Đặt lại HWID trên trang lấy khóa.",["pt"]="Esta chave pertence a outro dispositivo. Redefina o HWID na página da chave.",["fr"]="Cette clé est liée à un autre appareil. Réinitialisez son HWID sur la page des clés."},
["Key not found. Check it or get a new key."]={["es"]="Clave no encontrada. Revísala u obtén una nueva.",["vi"]="Không tìm thấy khóa. Kiểm tra hoặc lấy khóa mới.",["pt"]="Chave não encontrada. Confira ou obtenha outra.",["fr"]="Clé introuvable. Vérifiez-la ou obtenez-en une nouvelle."},
["Enter the key from your key page."]={["es"]="Introduce la clave de tu página de claves.",["vi"]="Nhập khóa từ trang lấy khóa.",["pt"]="Insira a chave da sua página de chaves.",["fr"]="Saisissez la clé fournie sur votre page de clés."},
["Your executor is not supported by Luarmor."]={["es"]="Tu ejecutor no es compatible con Luarmor.",["vi"]="Trình thực thi không được Luarmor hỗ trợ.",["pt"]="Seu executor não é compatível com Luarmor.",["fr"]="Votre exécuteur n’est pas pris en charge par Luarmor."},
["Verification could not be completed. Try again."]={["es"]="No se pudo completar la verificación. Inténtalo de nuevo.",["vi"]="Không thể hoàn tất xác minh. Hãy thử lại.",["pt"]="Não foi possível concluir a verificação. Tente novamente.",["fr"]="La vérification n’a pas abouti. Réessayez."},
["Check your device clock, then try again."]={["es"]="Revisa la hora de tu dispositivo e inténtalo de nuevo.",["vi"]="Kiểm tra đồng hồ thiết bị rồi thử lại.",["pt"]="Confira o relógio do dispositivo e tente novamente.",["fr"]="Vérifiez l’heure de votre appareil, puis réessayez."},
["The key service is unavailable. Try again shortly."]={["es"]="El servicio de claves no está disponible. Inténtalo en un momento.",["vi"]="Dịch vụ khóa tạm ngừng. Hãy thử lại sau ít phút.",["pt"]="O serviço de chaves está indisponível. Tente em instantes.",["fr"]="Le service de clés est indisponible. Réessayez bientôt."},
["Key link copied. Open it in your browser."]={["es"]="Enlace copiado. Ábrelo en tu navegador.",["vi"]="Đã sao chép liên kết. Mở bằng trình duyệt.",["pt"]="Link copiado. Abra no navegador.",["fr"]="Lien copié. Ouvrez-le dans votre navigateur."},
["Copy the link shown below and open it in your browser."]={["es"]="Copia el enlace de abajo y ábrelo en tu navegador.",["vi"]="Sao chép liên kết bên dưới và mở bằng trình duyệt.",["pt"]="Copie o link abaixo e abra no navegador.",["fr"]="Copiez le lien ci-dessous et ouvrez-le dans votre navigateur."},
["Verifying key..."]={["es"]="Verificando clave...",["vi"]="Đang kiểm tra khóa...",["pt"]="Verificando chave...",["fr"]="Vérification de la clé..."},
["Verification timed out. Try again."]={["es"]="La verificación agotó el tiempo. Inténtalo de nuevo.",["vi"]="Xác minh quá thời gian. Hãy thử lại.",["pt"]="A verificação expirou. Tente novamente.",["fr"]="La vérification a expiré. Réessayez."},
["Unable to reach verification. Try again."]={["es"]="No se pudo contactar con el servicio. Inténtalo de nuevo.",["vi"]="Không kết nối được dịch vụ xác minh. Hãy thử lại.",["pt"]="Não foi possível acessar a verificação. Tente novamente.",["fr"]="Impossible de joindre le service de vérification. Réessayez."},
["Verification failed. Try again later."]={["es"]="La verificación falló. Inténtalo más tarde.",["vi"]="Xác minh thất bại. Hãy thử lại sau.",["pt"]="A verificação falhou. Tente mais tarde.",["fr"]="La vérification a échoué. Réessayez plus tard."},
["Key verified. Preparing Yin..."]={["es"]="Clave verificada. Preparando Yin...",["vi"]="Khóa hợp lệ. Đang chuẩn bị Yin...",["pt"]="Chave verificada. Preparando Yin...",["fr"]="Clé vérifiée. Préparation de Yin..."},
["Your key is valid, but Yin could not download. Retry."]={["es"]="Tu clave es válida, pero no se pudo descargar Yin. Reinténtalo.",["vi"]="Khóa hợp lệ nhưng không tải được Yin. Hãy thử lại.",["pt"]="Sua chave é válida, mas não foi possível baixar Yin. Tente novamente.",["fr"]="Votre clé est valide, mais Yin n’a pas pu être téléchargé. Réessayez."},
["The protected loader could not start. Retry."]={["es"]="No se pudo iniciar el cargador protegido. Reinténtalo.",["vi"]="Không khởi động được trình tải được bảo vệ. Hãy thử lại.",["pt"]="Não foi possível iniciar o carregador protegido. Tente novamente.",["fr"]="Le chargeur protégé n’a pas pu démarrer. Réessayez."},
["Opening Yin Auto Bounty..."]={["es"]="Abriendo Yin Auto Bounty...",["vi"]="Đang mở Yin Auto Bounty...",["pt"]="Abrindo Yin Auto Bounty...",["fr"]="Ouverture de Yin Auto Bounty..."},
["The protected script reported an error. Retry or contact Yin Hub support."]={["es"]="El script protegido dio un error. Reinténtalo o contacta con el soporte de Yin Hub.",["vi"]="Script được bảo vệ gặp lỗi. Thử lại hoặc liên hệ hỗ trợ Yin Hub.",["pt"]="O script protegido apresentou um erro. Tente novamente ou contate o suporte do Yin Hub.",["fr"]="Le script protégé a signalé une erreur. Réessayez ou contactez le support Yin Hub."},
["Yin loaded."]={["es"]="Yin se ha cargado.",["vi"]="Đã tải Yin.",["pt"]="Yin carregado.",["fr"]="Yin est chargé."},
["No eligible players · boats on · changing server in 10s"]={["es"]="Sin objetivos válidos · barcos activados · cambio de servidor en 10 s",["vi"]="Không có mục tiêu hợp lệ · bật thuyền · đổi máy chủ sau 10 giây",["pt"]="Sem alvos válidos · barcos ativados · troca de servidor em 10 s",["fr"]="Aucune cible valide · bateaux activés · changement de serveur dans 10 s"},
["No eligible players · boats off · changing server in 10s"]={["es"]="Sin objetivos válidos · barcos desactivados · cambio de servidor en 10 s",["vi"]="Không có mục tiêu hợp lệ · tắt thuyền · đổi máy chủ sau 10 giây",["pt"]="Sem alvos válidos · barcos desativados · troca de servidor em 10 s",["fr"]="Aucune cible valide · bateaux désactivés · changement de serveur dans 10 s"},
["No eligible players · boats on · server hop off; continuing scan"]={["es"]="Sin objetivos válidos · barcos activados · cambio automático desactivado; sigue buscando",["vi"]="Không có mục tiêu hợp lệ · bật thuyền · tắt đổi máy chủ; tiếp tục tìm",["pt"]="Sem alvos válidos · barcos ativados · troca automática desativada; continuando busca",["fr"]="Aucune cible valide · bateaux activés · changement automatique désactivé ; recherche en cours"},
["No eligible players · boats off · server hop off; continuing scan"]={["es"]="Sin objetivos válidos · barcos desactivados · cambio automático desactivado; sigue buscando",["vi"]="Không có mục tiêu hợp lệ · tắt thuyền · tắt đổi máy chủ; tiếp tục tìm",["pt"]="Sem alvos válidos · barcos desativados · troca automática desativada; continuando busca",["fr"]="Aucune cible valide · bateaux désactivés · changement automatique désactivé ; recherche en cours"},
["Stopped by user"]={["es"]="Detenido por el usuario",["vi"]="Người dùng đã dừng",["pt"]="Interrompido pelo usuário",["fr"]="Arrêté par l’utilisateur"},
["Auto start is waiting for a spawned character. Enable bounty when ready."]={["es"]="El inicio automático espera a tu personaje. Activa la caza cuando esté listo.",["vi"]="Đang chờ nhân vật để tự khởi động. Bật săn tiền thưởng khi sẵn sàng.",["pt"]="O início automático aguarda seu personagem. Ative a caça quando estiver pronto.",["fr"]="Le démarrage automatique attend votre personnage. Activez la chasse dès qu’il est prêt."},
["The join service did not respond. No overlapping join request was sent."]={["es"]="El servicio no respondió. No se envió otra solicitud simultánea.",["vi"]="Dịch vụ vào máy chủ không phản hồi. Không gửi yêu cầu trùng lặp.",["pt"]="O serviço não respondeu. Nenhuma solicitação simultânea foi enviada.",["fr"]="Le service n’a pas répondu. Aucune demande simultanée n’a été envoyée."},
["Recovery will retry: {reason}"]={["es"]="Se reintentará la recuperación: {reason}",["vi"]="Sẽ thử khôi phục lại: {reason}",["pt"]="A recuperação tentará novamente: {reason}",["fr"]="Nouvelle tentative de rétablissement : {reason}"},
["Recovering in 3s · {reason}"]={["es"]="Recuperando en 3 s · {reason}",["vi"]="Khôi phục sau 3 giây · {reason}",["pt"]="Recuperando em 3 s · {reason}",["fr"]="Rétablissement dans 3 s · {reason}"},
["Retry 2/2 · {name} · {reason}"]={["es"]="Reintento 2/2 · {name} · {reason}",["vi"]="Thử lại 2/2 · {name} · {reason}",["pt"]="Nova tentativa 2/2 · {name} · {reason}",["fr"]="Nouvel essai 2/2 · {name} · {reason}"},
["Skipping {name} for 60s after two attempts · {reason}"]={["es"]="Omitiendo a {name} durante 60 s tras dos intentos · {reason}",["vi"]="Bỏ qua {name} trong 60 giây sau hai lần thử · {reason}",["pt"]="Ignorando {name} por 60 s após duas tentativas · {reason}",["fr"]="{name} ignoré pendant 60 s après deux essais · {reason}"},
["Waiting for passenger-seat replication"]={["es"]="Esperando la sincronización del asiento del pasajero",["vi"]="Chờ đồng bộ ghế hành khách",["pt"]="Aguardando a sincronização do assento do passageiro",["fr"]="En attente de la synchronisation du siège passager"},
["Boat reached the exit; waiting for replicated target movement"]={["es"]="El barco llegó a la salida; esperando la posición del objetivo",["vi"]="Thuyền đã đến điểm ra; chờ đồng bộ vị trí mục tiêu",["pt"]="O barco chegou à saída; aguardando a posição do alvo",["fr"]="Le bateau est arrivé ; attente de la synchronisation de la cible"},
["Target unavailable; choosing another"]={["es"]="Objetivo no disponible; buscando otro",["vi"]="Mục tiêu không khả dụng; chọn mục tiêu khác",["pt"]="Alvo indisponível; escolhendo outro",["fr"]="Cible indisponible ; choix d’une autre cible"},
["Target disabled PvP; choosing another"]={["es"]="El objetivo desactivó PvP; buscando otro",["vi"]="Mục tiêu đã tắt PvP; chọn mục tiêu khác",["pt"]="O alvo desativou PvP; escolhendo outro",["fr"]="La cible a désactivé le PvP ; choix d’une autre cible"},
["Passenger was not confirmed; choosing another"]={["es"]="Pasajero no confirmado; buscando otro",["vi"]="Chưa xác nhận hành khách; chọn mục tiêu khác",["pt"]="Passageiro não confirmado; escolhendo outro",["fr"]="Passager non confirmé ; choix d’une autre cible"},
["Player List"]={["es"]="Jugadores",["vi"]="Người chơi",["pt"]="Jogadores",["fr"]="Joueurs"},
["Players in this server"]={["es"]="Jugadores de este servidor",["vi"]="Người chơi trong máy chủ",["pt"]="Jogadores deste servidor",["fr"]="Joueurs de ce serveur"},
["Pain One Shot"]={["es"]="One Shot de Pain",["vi"]="Pain hạ gục một đòn",["pt"]="One Shot de Pain",["fr"]="One Shot Pain"},
["Standalone Pain combo; bounty logic unchanged."]={["es"]="Combo independiente de Pain; sin cambios a la caza.",["vi"]="Chuỗi chiêu Pain riêng; giữ nguyên logic săn.",["pt"]="Combo independente de Pain; lógica de caça mantida.",["fr"]="Combo Pain indépendant ; logique de chasse conservée."},
["Graphics Preset"]={["es"]="Ajuste de gráficos",["vi"]="Cấu hình đồ họa",["pt"]="Perfil gráfico",["fr"]="Préréglage graphique"},
["Reduce scenery detail and request supported FFlags."]={["es"]="Reduce el detalle y aplica FFlags compatibles.",["vi"]="Giảm chi tiết cảnh và áp dụng FFlags được hỗ trợ.",["pt"]="Reduz detalhes e aplica FFlags compatíveis.",["fr"]="Réduit les détails et applique les FFlags compatibles."},
["Low Effects"]={["es"]="Reducir efectos",["vi"]="Giảm hiệu ứng",["pt"]="Reduzir efeitos",["fr"]="Réduire les effets"},
["Reduce ambient particles and lighting effects."]={["es"]="Reduce partículas y efectos de iluminación.",["vi"]="Giảm hạt môi trường và hiệu ứng ánh sáng.",["pt"]="Reduz partículas e efeitos de iluminação.",["fr"]="Réduit les particules et effets d’éclairage."},
["No players available."]={["es"]="No hay jugadores disponibles.",["vi"]="Không có người chơi.",["pt"]="Nenhum jogador disponível.",["fr"]="Aucun joueur disponible."},
["Level"]={["es"]="Nivel",["vi"]="Cấp",["pt"]="Nível",["fr"]="Niveau"},
["Bounty"]={["es"]="Recompensa",["vi"]="Tiền thưởng",["pt"]="Recompensa",["fr"]="Prime"},
["Fruit"]={["es"]="Fruta",["vi"]="Trái ác quỷ",["pt"]="Fruta",["fr"]="Fruit"},
["Equipped"]={["es"]="Equipado",["vi"]="Đang trang bị",["pt"]="Equipado",["fr"]="Équipé"},
["Respawning"]={["es"]="Reapareciendo",["vi"]="Đang hồi sinh",["pt"]="Renascendo",["fr"]="Réapparition"},
["Use Pain's combo when Pain is equipped."]={["es"]="Usa el combo de Pain cuando esté equipada.",["vi"]="Dùng chuỗi chiêu Pain khi trang bị Pain.",["pt"]="Usa o combo de Pain quando ela está equipada.",["fr"]="Utilise le combo Pain lorsque Pain est équipé."},
["This auto bounty supports Kitsune or Pain."]={["es"]="Esta caza automática admite Kitsune o Pain.",["vi"]="Chế độ săn tiền thưởng này hỗ trợ Kitsune hoặc Pain.",["pt"]="Esta caça automática aceita Kitsune ou Pain.",["fr"]="Cette chasse automatique prend en charge Kitsune ou Pain."},
["PvP On"]={["es"]="PvP activado",["vi"]="PvP bật",["pt"]="PvP ativado",["fr"]="PvP activé"},
["PvP Off"]={["es"]="PvP desactivado",["vi"]="PvP tắt",["pt"]="PvP desativado",["fr"]="PvP désactivé"},
["PvP Unknown"]={["es"]="PvP desconocido",["vi"]="PvP chưa rõ",["pt"]="PvP desconhecido",["fr"]="PvP inconnu"},
["Target fell below the water and is out of reach. Moving to another target."]={["es"]="El objetivo cayó bajo el agua y está fuera de alcance. Buscando otro.",["vi"]="Mục tiêu rơi xuống dưới nước và ngoài tầm đánh. Chuyển mục tiêu.",["pt"]="O alvo caiu sob a água e está fora de alcance. Mudando de alvo.",["fr"]="La cible est sous l’eau et hors de portée. Changement de cible."},
["Luarmor rejected the script ID format."]={["es"]="Luarmor rechazó el formato del ID del script.",["vi"]="Luarmor từ chối định dạng ID script.",["pt"]="Luarmor rejeitou o formato do ID do script.",["fr"]="Luarmor a rejeté le format de l’identifiant du script."},
["Luarmor could not find this script for key verification."]={["es"]="Luarmor no encontró este script para verificar claves.",["vi"]="Luarmor không tìm thấy script này để xác minh khóa.",["pt"]="Luarmor não encontrou este script para verificar chaves.",["fr"]="Luarmor n’a pas trouvé ce script pour vérifier les clés."},
["Server Browser"]={["es"]="Explorador de servidores",["vi"]="Trình duyệt máy chủ",["pt"]="Lista de servidores",["fr"]="Navigateur de serveurs"},
["Find servers with higher reported bounty"]={["es"]="Busca servidores con más recompensa registrada",["vi"]="Tìm máy chủ có tiền thưởng được báo cáo cao hơn",["pt"]="Encontre servidores com mais recompensa informada",["fr"]="Trouver des serveurs avec davantage de primes signalées"},
["Use boats for safe-zone targets."]={["es"]="Usa barcos para objetivos en zona segura.",["vi"]="Dùng thuyền cho mục tiêu trong vùng an toàn.",["pt"]="Use barcos para alvos na zona segura.",["fr"]="Utiliser des bateaux pour les cibles en zone sûre."},
["Refresh"]={["es"]="Actualizar",["vi"]="Làm mới",["pt"]="Atualizar",["fr"]="Actualiser"},
["Join Best"]={["es"]="Unirse al mejor",["vi"]="Vào máy chủ tốt nhất",["pt"]="Entrar no melhor",["fr"]="Rejoindre le meilleur"},
["Join"]={["es"]="Unirse",["vi"]="Tham gia",["pt"]="Entrar",["fr"]="Rejoindre"},
["Scanning..."]={["es"]="Buscando...",["vi"]="Đang quét...",["pt"]="Buscando...",["fr"]="Recherche..."},
["Players"]={["es"]="Jugadores",["vi"]="Người chơi",["pt"]="Jogadores",["fr"]="Joueurs"},
["Refresh to find high-bounty servers."]={["es"]="Actualiza para buscar servidores con más recompensa.",["vi"]="Làm mới để tìm máy chủ có tiền thưởng cao.",["pt"]="Atualize para encontrar servidores com mais recompensa.",["fr"]="Actualisez pour trouver des serveurs avec davantage de primes."},
["Server service is still responding."]={["es"]="El servicio de servidores aún está respondiendo.",["vi"]="Dịch vụ máy chủ vẫn đang phản hồi.",["pt"]="O serviço de servidores ainda está respondendo.",["fr"]="Le service des serveurs répond encore."},
["Bounty server data is unavailable."]={["es"]="Los datos de recompensas por servidor no están disponibles.",["vi"]="Dữ liệu tiền thưởng máy chủ không khả dụng.",["pt"]="Os dados de recompensa dos servidores estão indisponíveis.",["fr"]="Les données de primes des serveurs sont indisponibles."},
["Scanning server pages"]={["es"]="Buscando páginas de servidores",["vi"]="Đang quét các trang máy chủ",["pt"]="Buscando páginas de servidores",["fr"]="Recherche des pages de serveurs"},
["Servers sorted by reported bounty."]={["es"]="Servidores ordenados por recompensa registrada.",["vi"]="Máy chủ được sắp theo tiền thưởng được báo cáo.",["pt"]="Servidores ordenados pela recompensa informada.",["fr"]="Serveurs classés par primes signalées."},
["No eligible bounty servers found."]={["es"]="No se encontraron servidores válidos con recompensas.",["vi"]="Không tìm thấy máy chủ tiền thưởng phù hợp.",["pt"]="Nenhum servidor de recompensa elegível encontrado.",["fr"]="Aucun serveur de primes admissible trouvé."},
["Refresh the server list before joining."]={["es"]="Actualiza la lista de servidores antes de unirte.",["vi"]="Làm mới danh sách máy chủ trước khi tham gia.",["pt"]="Atualize a lista de servidores antes de entrar.",["fr"]="Actualisez la liste des serveurs avant de rejoindre."},
["A server change is already queued."]={["es"]="Ya hay un cambio de servidor pendiente.",["vi"]="Đã có yêu cầu đổi máy chủ trong hàng đợi.",["pt"]="Uma troca de servidor já está na fila.",["fr"]="Un changement de serveur est déjà en attente."},
["The selected server is no longer eligible. Refresh the list."]={["es"]="El servidor elegido ya no es válido. Actualiza la lista.",["vi"]="Máy chủ đã chọn không còn phù hợp. Hãy làm mới danh sách.",["pt"]="O servidor selecionado não é mais elegível. Atualize a lista.",["fr"]="Le serveur sélectionné n’est plus admissible. Actualisez la liste."},
["One-shot target moved out of reach. Continuing the hunt."]={["es"]="El objetivo del One Shot quedó fuera de alcance. Continúa la caza.",["vi"]="Mục tiêu One Shot đã ra ngoài tầm đánh. Tiếp tục săn.",["pt"]="O alvo do One Shot saiu do alcance. Continuando a caça.",["fr"]="La cible du One Shot est hors de portée. La chasse continue."},
["Server scan failed. Please refresh."]={["es"]="La búsqueda falló. Actualiza la lista.",["vi"]="Quét máy chủ thất bại. Hãy làm mới.",["pt"]="A busca falhou. Atualize a lista.",["fr"]="La recherche a échoué. Actualisez la liste."},
["Server request timed out. Please refresh."]={["es"]="La solicitud tardó demasiado. Actualiza la lista.",["vi"]="Yêu cầu máy chủ hết thời gian chờ. Hãy làm mới.",["pt"]="A solicitação expirou. Atualize a lista.",["fr"]="La demande a expiré. Actualisez la liste."},
["No eligible ranked server is available. Retrying the bounty browser."]={["es"]="No hay servidores válidos en la lista. Se volverá a buscar.",["vi"]="Chưa có máy chủ phù hợp trong danh sách. Đang thử lại.",["pt"]="Nenhum servidor elegível na lista. Tentando buscar novamente.",["fr"]="Aucun serveur admissible dans la liste. Nouvelle recherche en cours."},
["Servers ranked by bounty"]={["es"]="Servidores por recompensa",["vi"]="Máy chủ xếp theo tiền thưởng",["pt"]="Servidores por recompensa",["fr"]="Serveurs classés par prime"}}
local languages={{Code='en',Name='English'},{Code='es',Name='Español'},{Code='vi',Name='Tiếng Việt'},{Code='pt',Name='Português'},{Code='fr',Name='Français'}}
local known={en=true,es=true,vi=true,pt=true,fr=true}
local patterns={
 {'^Recovery will retry: (.+)$','Recovery will retry: {reason}',{'reason'}},
 {'^Recovering in 3s · (.+)$','Recovering in 3s · {reason}',{'reason'}},
 {'^Retry 2/2 · (.-) · (.+)$','Retry 2/2 · {name} · {reason}',{'name','reason'}},
 {'^Skipping (.-) for 60s after two attempts · (.+)$','Skipping {name} for 60s after two attempts · {reason}',{'name','reason'}},
 {'^Hunting (.+)$','Hunting {name}',{'name'}},
 {'^Killed: (.+)$','Killed: {name}',{'name'}},
 {'^Skipped (.+) for (%d+) seconds%.$','Skipped {name} for {seconds} seconds.',{'name','seconds'}},
 {'^Joining another server%. Attempt (%d+)%.$','Joining another server. Attempt {attempt}.',{'attempt'}},
 {'^Taking (.+) 300 studs beyond the safe zone with (.+)$','Taking {name} 300 studs beyond the safe zone with {boat}',{'name','boat'}},
}
local api={Languages=languages,Catalog=catalog}
function api.new()
 local player=game:GetService('Players').LocalPlayer;local path='YinBounty-Language-'..tostring(player.UserId)..'.txt'
 local language='en';if type(readfile)=='function'then local ok,value=pcall(readfile,path);if ok and known[value]then language=value end end
 local self={Code=language,Languages=languages};local listeners={}
 function self.Set(code)
  assert(known[code],'Unsupported language');self.Code=code
  if type(writefile)=='function'then pcall(writefile,path,code)end
  for _,item in ipairs(listeners)do if item.Active then item.Fn(code)end end
 end
 function self.OnChanged(fn)local item={Active=true,Fn=fn};listeners[#listeners+1]=item;return function()item.Active=false end end
 function self.T(message,values)
  message=tostring(message or'');local entry=catalog[message];local value=entry and entry[self.Code]or message
  if values then value=value:gsub('{([%w_]+)}',function(k)return tostring(values[k]or'{'..k..'}')end)end
  return value
 end
 function self.Message(message)
  message=tostring(message or'');if self.Code=='en'then return message end
  if catalog[message]then return self.T(message)end
  local stage=message:match('^Boat: ([%a]+)$');if stage then return self.T('Boat')..': '..self.T(stage)end
  for _,rule in ipairs(patterns)do local matches=table.pack(message:match(rule[1]));if matches[1]then local vars={};for i,k in ipairs(rule[3])do vars[k]=k=='reason'and self.Message(matches[i])or matches[i]end;return self.T(rule[2],vars)end end
  local detail=message:match('^.-:%d+: (.+)$');if detail and catalog[detail]then return self.T(detail)end
  return message
 end
 return self
end
return api
]=====],
["Scope"]=[=====[
 
local Scope={};Scope.__index=Scope
local hiddenGuis=setmetatable({},{__mode="k"})
function Scope.new()
    local self=setmetatable({Connections={},Threads={},Objects={},Drawings={},Hooks={},ThreadByRef=setmetatable({},{__mode="k"}),Tweens={},Bound={},Destroyed=false},Scope)
    local tasks={wait=task.wait}
    tasks.cancel=function(thread)
        local token=self.ThreadByRef[thread];if token then self.Threads[token]=nil;self.ThreadByRef[thread]=nil end
        return task.cancel(thread)
    end
    local function schedule(mode,delay,fn,...)
        if self.Destroyed then return nil end
        local args=table.pack(...);local token={};self.Threads[token]=true
        local function run()
            if not self.Destroyed then
                local ok,err=pcall(fn,table.unpack(args,1,args.n));if not ok and not self.Destroyed then if self.OnError then pcall(self.OnError,err)end;warn('[Winter Soul feature] '..tostring(err)) end
            end
            self.Threads[token]=nil;if token.Thread then self.ThreadByRef[token.Thread]=nil end
        end
        if mode=='spawn' then token.Thread=task.spawn(run)
        elseif mode=='defer' then token.Thread=task.defer(run)
        else token.Thread=task.delay(delay,run) end
        if self.Threads[token] then self.ThreadByRef[token.Thread]=token end
        return token.Thread
    end
    tasks.spawn=function(fn,...) return schedule('spawn',0,fn,...) end
    tasks.defer=function(fn,...) return schedule('defer',0,fn,...) end
    tasks.delay=function(n,fn,...) return schedule('delay',n,fn,...) end
    self.Task=tasks
    self.TweenService={Create=function(_,object,info,properties)
        local t=game:GetService("TweenService"):Create(object,info,properties);self.Tweens[t]=true
        t.Completed:Once(function() self.Tweens[t]=nil end);return t
    end}
    return self
end
function Scope:Connect(signal,callback)
    assert(not self.Destroyed,'Feature has been destroyed')
    self.ConnectionAdds=(self.ConnectionAdds or 0)+1
    if self.ConnectionAdds%64==0 then for i=#self.Connections,1,-1 do if not self.Connections[i].Connected then table.remove(self.Connections,i) end end end
    local c=signal:Connect(function(...) if not self.Destroyed then return callback(...) end end)
    self.Connections[#self.Connections+1]=c;return c
end
function Scope:New(class,parent)
    assert(not self.Destroyed,'Feature has been destroyed')
    local object=Instance.new(class);if object:IsA("GuiObject")or class=="ScreenGui"then object.AutoLocalize=false end;object:SetAttribute("WinterSoulOwned",true);self.Objects[object]=true
    if class=='ScreenGui'and self.HideFirstScreen then object.Enabled=false;self.HideFirstScreen=false end
    object.Destroying:Once(function() self.Objects[object]=nil end)
    if parent then object.Parent=parent end
    return object
end
function Scope:BindToRenderStep(name,priority,callback)
    self.Bound[name]=true
    game:GetService("RunService"):BindToRenderStep(name,priority,function(...) if not self.Destroyed then callback(...) end end)
end
function Scope:UnbindFromRenderStep(name)
    self.Bound[name]=nil;game:GetService("RunService"):UnbindFromRenderStep(name)
end
function Scope:HideGui(gui)
    if self.Destroyed or gui.Name=='WinterSoul'or gui:GetAttribute('WinterSoulOwned')then return end
    local record=hiddenGuis[gui]
    if not record then record={Enabled=gui.Enabled,Owners={}};hiddenGuis[gui]=record end
    record.Owners[self]=true;self.HiddenGuis=self.HiddenGuis or {};self.HiddenGuis[gui]=true
    gui.Enabled=false
end
function Scope:ShowGui(gui)
    local record=hiddenGuis[gui]
    if not record or not record.Owners[self]then return end
    record.Owners[self]=nil
    if self.HiddenGuis then self.HiddenGuis[gui]=nil end
    if not next(record.Owners)then hiddenGuis[gui]=nil;pcall(function()gui.Enabled=record.Enabled end)end
end
function Scope:ReleaseGuis()
    for gui in pairs(self.HiddenGuis or{})do self:ShowGui(gui)end
end
function Scope:Destroy()
    if self.Destroyed then return end;self.Destroyed=true
    for name in pairs(self.Bound) do pcall(function() game:GetService("RunService"):UnbindFromRenderStep(name) end) end
    for t in pairs(table.clone(self.Tweens)) do pcall(function() t:Cancel() end) end
    for _,c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
    for token in pairs(self.Threads) do if token.Thread and token.Thread~=coroutine.running() then pcall(task.cancel,token.Thread) end end
    for object in pairs(self.Drawings) do pcall(function() if object.Remove then object:Remove() elseif object.Destroy then object:Destroy() end end) end
    for object in pairs(table.clone(self.Objects)) do pcall(function() object:Destroy() end) end
    for i=#self.Hooks,1,-1 do pcall(self.Hooks[i]) end
    self:ReleaseGuis()
    table.clear(self.Threads);table.clear(self.ThreadByRef);table.clear(self.Connections);table.clear(self.Objects);table.clear(self.Drawings);table.clear(self.Hooks);table.clear(self.Bound);table.clear(self.Tweens)
end
return Scope
]=====],
["Engine"]=[=====[
 
local function createBountyEngine()
local engineAlive=true
local cancelHealthRetreat
local resumeNearbyHunt
local refreshKitOneShot,stopKitOneShot
local combatSignalState,combatRemote,combatRemoteConnection
local userSkipped={}
local notificationSink
local logSink,lastLoggedTarget
local eventLogs={}
local function recordLog(kind,message)
message=tostring(message or ''):sub(1,400)
local previous=eventLogs[#eventLogs]
if previous and previous.Kind==kind and previous.Message==message and tick()-previous.At<3 then
previous.Count=previous.Count+1;previous.At=tick()
else
eventLogs[#eventLogs+1]={Kind=kind,Message=message,At=tick(),Count=1}
if #eventLogs>120 then table.remove(eventLogs,1)end
end
if logSink then pcall(logSink)end
end
local nativeTask=task
local engineTasks,engineConnections={},{}
local function ownedConnect(signal,callback)
local connection=Scope:Connect(signal,function(...)if engineAlive then return callback(...)end end)
engineConnections[#engineConnections+1]=connection;return connection
end
local task=setmetatable({},{__index=nativeTask})
for _,method in ipairs({'spawn','defer'})do task[method]=function(fn,...)
local thread=nativeTask[method](function(...)if engineAlive then return fn(...)end end,...)
engineTasks[#engineTasks+1]=thread;return thread
end end
task.delay=function(seconds,fn,...)
local thread=nativeTask.delay(seconds,function(...)if engineAlive then return fn(...)end end,...)
engineTasks[#engineTasks+1]=thread;return thread
end
local Players              = game:GetService("Players")
local RunService           = game:GetService("RunService")
local TweenService         = Scope.TweenService
local UserInputService     = game:GetService("UserInputService")
local ReplicatedStorage    = game:GetService("ReplicatedStorage")
local TeleportService      = game:GetService("TeleportService")
local StarterGui           = game:GetService("StarterGui")
local HttpService          = game:GetService("HttpService")
local VirtualInputManager  = game:GetService("VirtualInputManager")
local CollectionService    = game:GetService("CollectionService")
local Workspace            = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:FindFirstChildOfClass("PlayerGui")
local Remotes, CommF, CommE
local function refreshRemotes()
Remotes = ReplicatedStorage:FindFirstChild("Remotes")
CommF = Remotes and Remotes:FindFirstChild("CommF_")
CommE = Remotes and Remotes:FindFirstChild("CommE")
if combatRemote~=CommE then
if combatRemoteConnection then combatRemoteConnection:Disconnect();combatRemoteConnection=nil end
combatRemote=CommE;combatSignalState=nil
if CommE then combatRemoteConnection=ownedConnect(CommE.OnClientEvent,function(kind,value)
if kind=='InCombat'and type(value)=='boolean'then
combatSignalState=value
recordLog('Combat',value and'Combat active.'or'Combat cleared by the game.')
end
end)end
end
end
refreshRemotes()
ownedConnect(ReplicatedStorage.DescendantAdded, refreshRemotes)
ownedConnect(ReplicatedStorage.DescendantRemoving, function() task.defer(refreshRemotes) end)
local SESSION = tick()
local function isCurrentSession() return getgenv().AB_Session == SESSION end
getgenv().AB_Session = SESSION
local function Notify(text,isGood)
recordLog(isGood and 'Info' or 'Notice',tostring(text or ''))
if notificationSink then pcall(notificationSink,tostring(text or ''),isGood)end
end
local Settings = {
Team            = "Marines",
MinLevel        = 100,
MinBounty       = 1000000,
MaxDist         = 5000,
TeamCheck       = true,
SafeZoneCheck   = true,
FarSpeed        = 185,
NearSpeed       = 250,
FruitM1Enabled  = true,
FruitM1Interval = 0.1,
MeleeEnabled    = true,
MeleeInterval   = 0.1,
VoidVector      = Vector3.new(-1e38, -1e38, -1e38),
MeleeLock       = true,
TweenSpeed      = 185,
FlyUpHeight     = 30000,
CombatWaitMax   = 20,
HopMinPlayers   = 1,
HopMaxPlayers   = 12,
HopMaxAttempts  = 5,
HopCheckDelay   = 4,
NoTargetTimeout = 15,
AutoBuso        = true,
AutoV4          = true,
AutoInstinct    = false,
AutoV3          = true,
AutoPvPOnDeath  = true,
}
getgenv().AB_Settings = Settings
Settings.HealthRetreatEnabled = true
Settings.RetreatAtHP = 3000
Settings.ReturnAtHP = 5000
Settings.RetreatHeight = 1800
Settings.RetreatSpeed = 600
Settings.MaxDist = 30000
Settings.ESPEnabled = false
Settings.ESPNames = true
Settings.ESPHealth = true
Settings.ESPDistance = true
Settings.ESPOutline = true
Settings.ScanWholeServer = true
Settings.AutoServerHop = true
Settings.NoTargetTimeout = 5
Settings.HopCooldownSeconds = 45
Settings.IdleMinHeight = 500
Settings.IdleRiseDistance = 250
Settings.EmptyServerDelay = 0
Settings.HopAscentSpeed = 350
Settings.SkipTargetSeconds = 60
Settings.ResumeAfterHop = true
Settings.WebhookEnabled = false
Settings.WebhookURL = ''
Settings.WebhookInterval = 300
Settings.LowEffects = true
Settings.GraphicsFlags = true
Settings.AntiSeat = true
Settings.CloseRangeAttacks = true
Settings.KitOneShot = false
local runIntentPath='SweetBounty/resume-'..tostring(LocalPlayer.UserId)..'.txt'
local function writeRunIntent(enabled)
if not writefile then return end
pcall(function()
if makefolder then pcall(makefolder,'SweetBounty')end
writefile(runIntentPath,enabled and Settings.ResumeAfterHop and'1'or'0')
end)
end
local settingRanges = {
MinLevel={1,10000},MinBounty={0,1000000000},MaxDist={100,30000},
FarSpeed={50,700},NearSpeed={50,700},TweenSpeed={50,700},
FruitM1Interval={.05,2},MeleeInterval={.05,2},FlyUpHeight={500,30000},
CombatWaitMax={0,90},HopMinPlayers={1,12},HopMaxPlayers={1,12},
HopMaxAttempts={1,10},HopCheckDelay={2,30},NoTargetTimeout={0,300},HopCooldownSeconds={30,300},
RetreatAtHP={100,20000},ReturnAtHP={200,25000},RetreatHeight={500,10000},RetreatSpeed={200,900},IdleMinHeight={100,3000},IdleRiseDistance={50,1500},EmptyServerDelay={0,30},SkipTargetSeconds={5,300},HopAscentSpeed={50,700},WebhookInterval={60,3600}
}
local viewSettings = {PlayerSort='Nearest',PlayerSearch='',CompactNumbers=true,ShowDim=true}
local configPath = 'SweetBounty/config-'..tostring(LocalPlayer.UserId)..'.json'
local configSaveThread
local configStatus = {Loaded=false,Saved=false,Error=nil}
local function validSetting(key,value)
if key=='WebhookURL'then return type(value)=='string'and #value<=512 and(value==''or value:match('^https://discord%.com/api/webhooks/%d+/[%w_%-]+$')~=nil or value:match('^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+$')~=nil)end
if key=='Team'then return value=='Pirates'or value=='Marines'end
if type(Settings[key])=='boolean'then return type(value)=='boolean'end
local range=settingRanges[key]
return range and type(value)=='number'and value==value and math.abs(value)<math.huge
end
local function applySetting(key,value)
if not validSetting(key,value)then return false end
if settingRanges[key]then value=math.clamp(value,settingRanges[key][1],settingRanges[key][2])end
Settings[key]=value
return true
end
local function normalizeSettings()
Settings.ReturnAtHP=math.max(Settings.RetreatAtHP+100,Settings.ReturnAtHP)
Settings.HopMaxPlayers=math.max(Settings.HopMinPlayers,Settings.HopMaxPlayers)
end
local function loadConfig()
if not readfile then return end
for _,path in ipairs({configPath,configPath..'.bak'})do
local ok,decoded=pcall(function()return HttpService:JSONDecode(readfile(path))end)
if ok and type(decoded)=='table'and type(decoded.Settings)=='table'and tonumber(decoded.UserId)==LocalPlayer.UserId then
for key,value in pairs(decoded.Settings)do applySetting(key,value)end
if type(decoded.View)=='table'then for key,value in pairs(decoded.View)do if type(viewSettings[key])==type(value)then viewSettings[key]=value end end end
if(tonumber(decoded.Version)or 0)<3 then
if Settings.IdleMinHeight<=100 then Settings.IdleMinHeight=500 end
Settings.AutoServerHop=true
end
if(tonumber(decoded.Version)or 0)<4 then Settings.EmptyServerDelay=0 end
if(tonumber(decoded.Version)or 0)<5 and Settings.RetreatSpeed<=700 then Settings.RetreatSpeed=1200 end
if(tonumber(decoded.Version)or 0)<6 then Settings.MaxDist=30000;Settings.NoTargetTimeout=5 end
if(tonumber(decoded.Version)or 0)<7 and Settings.RetreatSpeed>=900 then Settings.RetreatSpeed=600 end
normalizeSettings();configStatus.Loaded=true;return
end
end
end
local function saveConfig(immediate)
if configSaveThread then pcall(task.cancel,configSaveThread);configSaveThread=nil end
local function write()
configSaveThread=nil
local ok,reason=pcall(function()
assert(type(writefile)=='function','This executor does not provide writefile')
if makefolder then pcall(makefolder,'SweetBounty')end
local values={}
for key,value in pairs(Settings)do if validSetting(key,value)then values[key]=value end end
local encoded=HttpService:JSONEncode({Version=7,UserId=LocalPlayer.UserId,Settings=values,View=viewSettings})
if readfile then
local had,previous=pcall(readfile,configPath)
if had and type(previous)=='string'then
local valid=pcall(function()assert(type(HttpService:JSONDecode(previous))=='table')end)
if valid then writefile(configPath..'.bak',previous)end
end
end
writefile(configPath,encoded)
end)
configStatus.Saved=ok;configStatus.Error=not ok and tostring(reason)or nil
return ok,reason
end
if immediate then return write()end
configSaveThread=task.delay(.3,write)
end
loadConfig()
Settings.MeleeInterval=.25  
local initialTeam=getgenv().WinterSoulKitInitialTeam
if initialTeam=='Pirates'or initialTeam=='Marines'then Settings.Team=initialTeam end
local STATE = {
Running          = false,
Target           = nil,
ManualTarget     = nil,
TweenObj         = nil,
PartTele         = nil,
PartTeleConn     = nil,
NoclipConn       = nil,
LastTargetAt     = 0,
ReachedTarget    = false,
Killed           = {},
Earned           = 0,
StartBounty      = 0,
MeleeLockConn    = nil,
LastMeleeSwap    = 0,
FruitThread      = nil,
MeleeThread      = nil,
LastMeleeSwing   = 0,
NoTargetSince    = nil,
FlyingUp         = false,
WaitingToHop     = false,
HopCooldown      = 0,
TweenTPCount     = 0,
}
local function getCurrentTeam()
if LocalPlayer.Team and LocalPlayer.Team.Name ~= "" then
return LocalPlayer.Team.Name
end
local d = LocalPlayer:FindFirstChild("Data")
local tv = d and d:FindFirstChild("Team")
if tv and tostring(tv.Value) ~= "" then return tostring(tv.Value) end
return nil
end
local function ensureTeam()
local cur = getCurrentTeam()
if cur == Settings.Team then return end
pcall(function()
ReplicatedStorage.Remotes.CommF_:InvokeServer("SetTeam", Settings.Team)
end)
end
task.spawn(function()
while task.wait(5) do pcall(ensureTeam) end
end)
ownedConnect(LocalPlayer.CharacterAdded,function()
task.wait(2)
pcall(ensureTeam)
end)
local function getPlayerBounty(p)
if not p then return 0 end
local ls = p:FindFirstChild("leaderstats")
if not ls then return 0 end
local b = ls:FindFirstChild("Bounty/Honor") or ls:FindFirstChild("Bounty") or ls:FindFirstChild("Honor")
return b and tonumber(b.Value) or 0
end
local function getPlayerLevel(p)
if not p then return 0 end
local lvl = 0
local d = p:FindFirstChild("Data")
if d and d:FindFirstChild("Level") then lvl = tonumber(d.Level.Value) or 0 end
if lvl <= 0 then
local ls = p:FindFirstChild("leaderstats")
if ls then
local l = ls:FindFirstChild("Level") or ls:FindFirstChild("Lvl")
if l then lvl = tonumber(l.Value) or 0 end
end
end
return lvl
end
local function isAlly(player)
if not player or player == LocalPlayer then return false end
local ok, isA = pcall(function()
local pg = LocalPlayer:FindFirstChild("PlayerGui")
local main = pg and pg:FindFirstChild("Main")
local allies = main and main:FindFirstChild("Allies")
local container = allies and allies:FindFirstChild("Container")
local list = container and container:FindFirstChild("Allies")
local scroll = list and list:FindFirstChild("ScrollingFrame")
if scroll and scroll:FindFirstChild(player.Name, true) then return true end
return false
end)
return ok and isA == true
end
local function isEnemy(player)
if not player or player == LocalPlayer then return false end
if isAlly(player) then return false end
local myTeam, tTeam = LocalPlayer.Team, player.Team
if myTeam and tTeam and myTeam.Name == "Marines" and tTeam.Name == "Marines" then
return false
end
return true
end
local function inSafeZone(p)
if not p then return false end
local ok, inZone = pcall(function()
local char = p.Character
if not char then return false end
if char:FindFirstChildOfClass("ForceField") then return true end
for _, attr in ipairs({"SafeZone", "InSafeZone", "SafeZoneShield"}) do
if char:GetAttribute(attr) == true then return true end
if p:GetAttribute(attr) == true then return true end
end
return false
end)
return ok and inZone == true
end
local function hasPvPEnabled(p)
if not p then return false end
local ok, on = pcall(function()
if p:GetAttribute("PvpDisabled") == true then return false end
local char = p.Character
if char and char:GetAttribute("PvpDisabled") == true then return false end
return true
end)
return ok and on == true
end
local function isTargetValid(p, maxDist)
if not p or p == LocalPlayer or not p.Character then return false end
local lvl = getPlayerLevel(p)
local bounty = getPlayerBounty(p)
if not (lvl >= Settings.MinLevel or bounty >= Settings.MinBounty) then return false end
local char = p.Character
local hum = char:FindFirstChildOfClass("Humanoid")
local hrp = char:FindFirstChild("HumanoidRootPart")
if not hum or hum.Health <= 0 or not hrp then return false end
if Settings.SafeZoneCheck then
if inSafeZone(p) then return false end
if not hasPvPEnabled(p) then return false end
end
if Settings.TeamCheck and not isEnemy(p) then return false end
local myChar = LocalPlayer.Character
local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
if not myHrp then return false end
local dist = (hrp.Position - myHrp.Position).Magnitude
if dist > (maxDist or Settings.MaxDist) then return false end
return true, dist, char, hrp
end
local validateTargetInRange=isTargetValid
isTargetValid=function(who,distance)
local skipUntil=userSkipped[who]
if skipUntil then
if tick()<skipUntil then return false end
userSkipped[who]=nil
end
local valid,_,char,root=validateTargetInRange(who,math.huge)
if not valid then return false end
local own=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
if not own then return false end
local dx,dz=root.Position.X-own.Position.X,root.Position.Z-own.Position.Z
local horizontal=math.sqrt(dx*dx+dz*dz)
if horizontal>math.min(30000,Settings.MaxDist,distance or Settings.MaxDist)then return false end
return true,horizontal,char,root
end
local function allPlayersKilled()
local totalEnemies = 0
local killedOrInvalid = 0
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LocalPlayer and isEnemy(p) then
totalEnemies = totalEnemies + 1
if STATE.Killed[p] or not isTargetValid(p, Settings.MaxDist) then
killedOrInvalid = killedOrInvalid + 1
end
end
end
if totalEnemies == 0 then return true end
return killedOrInvalid >= totalEnemies
end
local function inCombat()
local ok, result = pcall(function()
local pg = LocalPlayer:FindFirstChild("PlayerGui")
local main = pg and pg:FindFirstChild("Main")
local bList = main and main:FindFirstChild("BottomHUDList")
local ic = bList and bList:FindFirstChild("InCombat")
if ic and ic.Visible then
local text = string.lower(ic.Text or "")
if string.find(text, "risk") or string.find(text, "combat") then
return true
end
end
return false
end)
return ok and result == true
end
inCombat=function()
local char=LocalPlayer.Character
local native=char and char:GetAttribute('InCombat')
if type(native)=='boolean'then return native end
if type(combatSignalState)=='boolean'then return combatSignalState end
local pg=LocalPlayer:FindFirstChildOfClass('PlayerGui')
local main=pg and pg:FindFirstChild('Main')
local bottom=main and main:FindFirstChild('BottomHUDList')
local notice=bottom and bottom:FindFirstChild('InCombat')
if not notice or notice.Visible~=true then return false end
local parent=notice.Parent
while parent and parent~=pg do
if parent:IsA('GuiObject')and parent.Visible==false then return false end
if parent:IsA('ScreenGui')and parent.Enabled==false then return false end
parent=parent.Parent
end
return true
end
ownedConnect(LocalPlayer.CharacterAdded,function()combatSignalState=nil end)
local function cleanupMovement()
if STATE.PartTeleConn then pcall(function() STATE.PartTeleConn:Disconnect() end); STATE.PartTeleConn = nil end
if STATE.TweenObj then pcall(function() STATE.TweenObj:Cancel() end); STATE.TweenObj = nil end
if STATE.PartTele then pcall(function() STATE.PartTele:Destroy() end); STATE.PartTele = nil end
if STATE.NoclipConn then pcall(function() STATE.NoclipConn:Disconnect() end); STATE.NoclipConn = nil end
end
local function startNoclip()
if STATE.NoclipConn then return end
STATE.NoclipConn = ownedConnect(RunService.Stepped,function()
if not STATE.Running then return end
local char = LocalPlayer.Character
if char then
for _, p in ipairs(char:GetDescendants()) do
if p:IsA("BasePart") and p.CanCollide then
p.CanCollide = false
end
end
end
end)
end
local function TweenTo(targetCF)
if not STATE.Running then return end
local char = LocalPlayer.Character
if not char then return end
local hrp = char:FindFirstChild("HumanoidRootPart")
local hum = char:FindFirstChildOfClass("Humanoid")
if not hrp or not hum or hum.Health <= 0 then return end
if typeof(targetCF) ~= "CFrame" then return end
local distance = (targetCF.Position - hrp.Position).Magnitude
STATE.TweenTPCount = STATE.TweenTPCount + 1
startNoclip()
if distance <= 25 then
if STATE.TweenObj then pcall(function() STATE.TweenObj:Cancel() end); STATE.TweenObj = nil end
local speed = STATE.ReachedTarget and Settings.NearSpeed or Settings.FarSpeed
local newCF = hrp.CFrame:Lerp(targetCF, math.min(1, speed * 0.016 / math.max(distance, 0.001)))
hrp.CFrame = newCF
if STATE.PartTele and STATE.PartTele.Parent then STATE.PartTele.CFrame = newCF end
return
end
if not (STATE.PartTele and STATE.PartTele.Parent == char) then
local stale = char:FindFirstChild("PartTele")
if stale then stale:Destroy() end
if STATE.PartTeleConn then STATE.PartTeleConn:Disconnect(); STATE.PartTeleConn = nil end
local pt = Instance.new("Part")
pt.Size = Vector3.new(10, 1, 10)
pt.Name = "PartTele"
pt.Anchored = true
pt.Transparency = 1
pt.CanCollide = false
pt.CFrame = hrp.CFrame
pt.Parent = char
STATE.PartTele = pt
STATE.PartTeleConn = ownedConnect(pt:GetPropertyChangedSignal("CFrame"),function()
if STATE.Running and LocalPlayer.Character == char then
local h = char:FindFirstChild("HumanoidRootPart")
if h then
h.CFrame = pt.CFrame
h.AssemblyLinearVelocity = Vector3.zero
end
end
end)
end
local pt = STATE.PartTele
pt.Anchored = true
pt.CanCollide = false
if (pt.Position - hrp.Position).Magnitude > 40 then pt.CFrame = hrp.CFrame end
if STATE.TweenObj then pcall(function() STATE.TweenObj:Cancel() end) end
local speed = Settings.TweenSpeed
local duration = math.max(distance / speed, 0.05)
STATE.TweenObj = TweenService:Create(pt, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCF })
STATE.TweenObj:Play()
end
local function forceTPToPlayer(player)
if not player or not player.Character then return false end
local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
local tHrp = player.Character:FindFirstChild("HumanoidRootPart")
if not hrp or not tHrp then return false end
local targetCF = tHrp.CFrame * CFrame.new(0, 0, -3)
pcall(function()
hrp.Velocity = Vector3.zero
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end)
pcall(function()
hrp.CFrame = targetCF
end)
pcall(function()
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end)
return true
end
local function flyUp()
local char = LocalPlayer.Character
if not char then return end
local hrp = char:FindFirstChild("HumanoidRootPart")
if not hrp then return end
local targetPos = hrp.Position + Vector3.new(0, Settings.FlyUpHeight, 0)
local pt = STATE.PartTele
if not pt or not pt.Parent then
pt = Instance.new("Part")
pt.Size = Vector3.new(10, 1, 10)
pt.Name = "PartTele"
pt.Anchored = true
pt.Transparency = 1
pt.CanCollide = false
pt.CFrame = hrp.CFrame
pt.Parent = char
STATE.PartTele = pt
if STATE.PartTeleConn then STATE.PartTeleConn:Disconnect() end
STATE.PartTeleConn = ownedConnect(pt:GetPropertyChangedSignal("CFrame"),function()
if STATE.Running and LocalPlayer.Character == char then
local h = char:FindFirstChild("HumanoidRootPart")
if h then
h.CFrame = pt.CFrame
h.AssemblyLinearVelocity = Vector3.zero
end
end
end)
end
if STATE.TweenObj then pcall(function() STATE.TweenObj:Cancel() end) end
local duration = Settings.FlyUpHeight / Settings.FarSpeed
STATE.TweenObj = TweenService:Create(pt, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = CFrame.new(targetPos) })
STATE.TweenObj:Play()
print("[AB]  Flying up to " .. Settings.FlyUpHeight)
end
local MELEE_KEYWORDS = {
"godhuman", "electric claw", "superhuman", "dragon talon", "death step",
"sharkman karate", "combat", "black leg", "electro", "fishman karate",
"dragon breath", "sanguine", "claw"
}
local function isMeleeTool(tool)
if not tool or not tool:IsA("Tool") then return false end
if tool.ToolTip == "Melee" then return true end
local name = string.lower(tool.Name)
for _, kw in ipairs(MELEE_KEYWORDS) do
if string.find(name, kw) then return true end
end
return false
end
local function findMeleeTool()
local char = LocalPlayer.Character
local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
if char then
for _, t in ipairs(char:GetChildren()) do
if t:IsA("Tool") and isMeleeTool(t) then return t end
end
end
if bp then
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and isMeleeTool(t) then return t end
end
end
return nil
end
local function enforceMeleeLock()
if not Settings.MeleeLock or not STATE.Running then return end
local now = tick()
if now - STATE.LastMeleeSwap < 0.2 then return end
local char = LocalPlayer.Character
if not char then return end
local equipped = char:FindFirstChildOfClass("Tool")
if equipped and isMeleeTool(equipped) then return end
STATE.LastMeleeSwap = now
local melee = findMeleeTool()
if not melee then return end
local hum = char:FindFirstChildOfClass("Humanoid")
if hum then pcall(function() hum:EquipTool(melee) end) end
end
local function startMeleeLockWatcher()
if STATE.MeleeLockConn then return end
STATE.MeleeLockConn = ownedConnect(RunService.Heartbeat,function()
if not STATE.Running then return end
enforceMeleeLock()
end)
end
local function stopMeleeLockWatcher()
if STATE.MeleeLockConn then
pcall(function() STATE.MeleeLockConn:Disconnect() end)
STATE.MeleeLockConn = nil
end
end
local function getPlayerFruit()
local char = LocalPlayer.Character
if not char then return nil end
for _, tool in pairs(char:GetChildren()) do
if tool:IsA("Tool") and tool.ToolTip == "Blox Fruit" then return tool end
end
local bp = LocalPlayer:FindFirstChild("Backpack")
if bp then
for _, tool in pairs(bp:GetChildren()) do
if tool:IsA("Tool") and tool.ToolTip == "Blox Fruit" then return tool end
end
end
return nil
end
local function canAttackCurrentTarget()
if not Settings.CloseRangeAttacks then return true end
if not STATE.Running or STATE.HealthRetreat or STATE.FlyingUp or STATE.WaitingToHop then return false end
local target=STATE.Target
if not target or STATE.Killed[target]then return false end
local own=LocalPlayer.Character
local root=own and own:FindFirstChild('HumanoidRootPart')
local hum=own and own:FindFirstChildOfClass('Humanoid')
if not root or not hum or hum.Health<=0 then return false end
local valid,_,_,targetRoot=isTargetValid(target,Settings.MaxDist)
if not valid or not targetRoot then return false end
return(targetRoot.Position-root.Position).Magnitude<=60
end
local function startFruitFastAttack()
if STATE.FruitThread then task.cancel(STATE.FruitThread) end
STATE.FruitThread = task.spawn(function()
while STATE.Running do
task.wait(Settings.FruitM1Interval)
if not Settings.FruitM1Enabled then continue end
if STATE.FlyingUp or STATE.WaitingToHop then continue end
if Settings.CloseRangeAttacks and not canAttackCurrentTarget()then continue end
if Settings.KitOneShot then continue end
local fruit = getPlayerFruit()
if not fruit then continue end
local remote = fruit:FindFirstChild("LeftClickRemote")
if not remote then continue end
pcall(function()
remote:FireServer(Settings.VoidVector, 1, true)
end)
end
end)
end
local function stopFruitFastAttack()
if STATE.FruitThread then task.cancel(STATE.FruitThread); STATE.FruitThread = nil end
end
local Net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
local RegisterAttack = Net and Net:FindFirstChild("RE/RegisterAttack")
local RegisterHit    = Net and Net:FindFirstChild("RE/RegisterHit")
local function fireMeleeAttack(targetPlayer)
local char = LocalPlayer.Character
local myHrp = char and char:FindFirstChild("HumanoidRootPart")
if not myHrp then return end
local tool = char:FindFirstChildOfClass("Tool")
if tool then pcall(function() tool:Activate() end) end
if not RegisterAttack or not RegisterHit then return end
local hitList = {}
local t = targetPlayer
if t and t.Character then
local tChar = t.Character
local tHum = tChar:FindFirstChildOfClass("Humanoid")
local tPart = tChar:FindFirstChild("Head") or tChar:FindFirstChild("HumanoidRootPart")
if tHum and tHum.Health > 0 and tPart then
table.insert(hitList, {tChar, tPart})
end
end
if #hitList > 0 then
pcall(function()
RegisterAttack:FireServer(0)
RegisterHit:FireServer(hitList[1][2], hitList)
end)
end
end
local function startMeleeFastAttack()
if STATE.MeleeThread then task.cancel(STATE.MeleeThread) end
STATE.MeleeThread = task.spawn(function()
while STATE.Running do
task.wait(Settings.MeleeInterval)
if not Settings.MeleeEnabled then continue end
if STATE.FlyingUp or STATE.WaitingToHop then continue end
if Settings.CloseRangeAttacks and not canAttackCurrentTarget()then continue end
enforceMeleeLock()
local t = STATE.Target
if t then pcall(fireMeleeAttack, t) end
end
end)
end
local function stopMeleeFastAttack()
if STATE.MeleeThread then task.cancel(STATE.MeleeThread); STATE.MeleeThread = nil end
end
local function fireBuso()
if not Settings.AutoBuso then return end
local char = LocalPlayer.Character
if not char then return end
if char:FindFirstChild("HasBuso") or char:GetAttribute("HasBuso") == true then return end
if CommF then pcall(function() CommF:InvokeServer("Buso") end) end
end
local v4Last = 0
local function tryActivateV4()
if not Settings.AutoV4 then return false end
local now = tick()
if now - v4Last < 2 then return false end
local char = LocalPlayer.Character
if not char then return false end
local energy = char:FindFirstChild("RaceEnergy")
if not energy or (tonumber(energy.Value) or 0) < 1 then return false end
local trans = char:FindFirstChild("RaceTransformed")
if trans and trans.Value == true then return false end
v4Last = now
pcall(function() if CommE then CommE:FireServer("ActivateAwakening", true) end end)
if UserInputService.TouchEnabled~=true then
pcall(function()
VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
task.wait(0.05)
VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Y, false, game)
end)
end
return true
end
local instLast = 0
local function tryInstinct()
if not(STATE.Running or STATE.PassivesOwned)or not Settings.AutoInstinct then return false end
local char = LocalPlayer.Character
if not char then return false end
local hum = char:FindFirstChildOfClass("Humanoid")
if not hum or hum.Health <= 0 then return false end
if char:GetAttribute("Busy") == true then return false end
local now = tick()
if now - instLast < 1.5 then return false end
if CollectionService:HasTag(char, "Ken") then return false end
instLast = now
pcall(function() if CommE then CommE:FireServer("Ken", true) end end)
return true
end
local skillKeeper,lastBusoAttempt,busoPending=nil,-math.huge,false
local busoCharacter
local function busoActive(char)
local marker=char:FindFirstChild('HasBuso')
if char:GetAttribute('HasBuso')==true then return true end
if marker then return not marker:IsA('BoolValue')or marker.Value==true end
return false
end
fireBuso=function()
local char=LocalPlayer.Character
if char~=busoCharacter then busoCharacter=char;busoPending=false;lastBusoAttempt=-math.huge end
if not Settings.AutoBuso or busoPending or tick()-lastBusoAttempt<2 then return end
local hum=char and char:FindFirstChildOfClass('Humanoid')
if not hum or hum.Health<=0 or busoActive(char)or not CommF then return end
lastBusoAttempt=tick();busoPending=true
task.spawn(function()
local ok,reason=pcall(function()CommF:InvokeServer('Buso')end)
if busoCharacter==char then busoPending=false end
if not ok then recordLog('Haki','Auto Buso request failed: '..tostring(reason))end
end)
end
local kenGlobal,kenAttempt,kenKeyHeld=nil,-math.huge,false
local kenCharacter
local function observationManager()
if not kenGlobal then
local module=ReplicatedStorage:FindFirstChild('Global')
if module and module:IsA('ModuleScript')then
local ok,value=pcall(require,module)
if ok and type(value)=='table'then kenGlobal=value end
end
end
return kenGlobal and kenGlobal.OM
end
local function observationActive(manager,char)
if manager and type(manager.active)=='boolean'then return manager.active end
return char:GetAttribute('KenActive')==true or char:GetAttribute('ObservationActive')==true
end
local function releaseKenKey()
if kenKeyHeld then
kenKeyHeld=false
pcall(function()VirtualInputManager:SendKeyEvent(false,Enum.KeyCode.E,false,game)end)
end
end
tryInstinct=function()
if not(STATE.Running or STATE.PassivesOwned)or not Settings.AutoInstinct then return false end
local char=LocalPlayer.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
if not hum or hum.Health<=0 then return false end
local disabled=char:FindFirstChild('KenDisabled')
if char:GetAttribute('KenDisabled')==true or(disabled and(not disabled:IsA('BoolValue')or disabled.Value==true))then return false end
local manager=observationManager()
local fresh=kenCharacter~=char;kenCharacter=char
if fresh then kenAttempt=-math.huge end
if not fresh and observationActive(manager,char)then return true end
if tick()-kenAttempt<2 then return false end
kenAttempt=tick()
if manager and type(manager.setActive)=='function'and CommE then
local ok,reason=pcall(function()
manager.radius=0;manager:setActive(true);CommE:FireServer('Ken',true)
end)
recordLog('Haki',ok and'Ken enabled through the native observation manager.'or('Ken failed: '..tostring(reason)))
return ok
end
local pg=LocalPlayer:FindFirstChildOfClass('PlayerGui')
local mobile=pg and pg:FindFirstChild('MobileContextButtons')
local frame=mobile and mobile:FindFirstChild('ContextButtonFrame')
local button=frame and(frame:FindFirstChild('BoundActionKen')or frame:FindFirstChild('Instinct'))
if button and button:GetAttribute('Selected')==true then return true end
if button and firesignal then
local ok=pcall(firesignal,button.Activated)
if ok then recordLog('Haki','Ken activation sent through the native mobile button.');return true end
end
releaseKenKey()
if UserInputService.TouchEnabled==true then
local ok=CommE and pcall(function()CommE:FireServer('Ken',true)end)or false
recordLog('Haki',ok and'Ken activation sent without keyboard input.'or'Ken is waiting for the game remotes.')
return ok
end
local ok,reason=pcall(function()
VirtualInputManager:SendKeyEvent(true,Enum.KeyCode.E,false,game);kenKeyHeld=true
end)
if ok then task.delay(.08,releaseKenKey)end
if CommE then pcall(function()CommE:FireServer('Ken',true)end)end
recordLog('Haki',ok and'Ken activation sent through the native E input.'or('Ken input failed: '..tostring(reason)))
return ok
end
local previousV4Activation=tryActivateV4
tryActivateV4=function()
if not Settings.AutoV4 then return false end
local char=LocalPlayer.Character
local hum=char and char:FindFirstChildOfClass('Humanoid')
local energy=char and char:FindFirstChild('RaceEnergy')
local transformed=char and char:FindFirstChild('RaceTransformed')
if not hum or hum.Health<=0 or not energy or(tonumber(energy.Value)or 0)<1 or(transformed and transformed.Value==true)then return false end
if tick()-v4Last<2 then return false end
local events=ReplicatedStorage:FindFirstChild('Events')
local activation=events and events:FindFirstChild('ActivateRaceV4')
if activation and activation:IsA('BindableEvent')then
v4Last=tick()
local ok,reason=pcall(function()activation:Fire()end)
recordLog('V4',ok and'Native V4 activation requested.'or('V4 activation failed: '..tostring(reason)))
return ok
end
return previousV4Activation()
end
local originalV4Request=tryActivateV4
tryActivateV4=function()
if not STATE.Running then STATE.V4Status='Off';return false end
local requested=originalV4Request()
if requested then STATE.V4PriorityUntil=tick()+.25;STATE.V4Status='Activation requested'
else STATE.V4Status='Waiting for charge or original retry interval'end
return requested
end
local v3Gate=WinterSoulV3Gate or{NextAt=0}
local function tryActivateV3()
if not STATE.Running or not Settings.AutoV3 or not inCombat()then return false end
if(STATE.V4PriorityUntil or 0)>tick()then return false end
local char=LocalPlayer.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
if not hum or hum.Health<=0 or hum.Sit then return false end
local transformed=char:FindFirstChild('RaceTransformed');local busy=char:FindFirstChild('Busy');local stun=char:FindFirstChild('Stun')
if(transformed and transformed.Value)or char:GetAttribute('V3Active')or char:GetAttribute('AbilityActive')or char:GetAttribute('Busy')or(busy and busy:IsA('BoolValue')and busy.Value)or(stun and(tonumber(stun.Value)or 0)>0)then return false end
if os.clock()<(v3Gate.NextAt or 0)or not CommE then return false end
v3Gate.NextAt=os.clock()+1.5
return pcall(function()CommE:FireServer('ActivateAbility')end)
end
local function refreshSkillKeepers()
if skillKeeper then skillKeeper:Disconnect();skillKeeper=nil end
if not(STATE.Running or STATE.PassivesOwned)or(not Settings.AutoInstinct and not Settings.AutoBuso and not Settings.AutoV3 and not Settings.AutoV4)then return end
local elapsed=0
skillKeeper=ownedConnect(RunService.Heartbeat,function(dt)
elapsed=elapsed+dt;if elapsed<.5 then return end;elapsed=0
if Settings.AutoV4 and STATE.Running then pcall(tryActivateV4)end
if Settings.AutoV3 then pcall(tryActivateV3)end
if Settings.AutoInstinct then pcall(tryInstinct)end
if Settings.AutoBuso then fireBuso()end
end)
end
local v4Links={}
local function bindV4(character)
for _,link in ipairs(v4Links)do link:Disconnect()end;table.clear(v4Links)
if not character then return end
local function watch(item)
if item.Name=='RaceEnergy'or item.Name=='RaceTransformed'then
v4Links[#v4Links+1]=ownedConnect(item:GetPropertyChangedSignal('Value'),function()pcall(tryActivateV4)end)
pcall(tryActivateV4)
end
end
for _,item in ipairs(character:GetChildren())do watch(item)end
v4Links[#v4Links+1]=ownedConnect(character.ChildAdded,watch)
end
ownedConnect(LocalPlayer.CharacterAdded,bindV4)
ownedConnect(LocalPlayer.CharacterRemoving,function()bindV4(nil)end)
bindV4(LocalPlayer.Character)
refreshSkillKeepers()
local function enablePvP()
if not CommF then return false end
return pcall(function() CommF:InvokeServer("EnablePvp") end)
end
ownedConnect(LocalPlayer.CharacterAdded,function(newChar)
if not STATE.Running or not Settings.AutoPvPOnDeath then return end
task.spawn(function()
for i = 1, 8 do
task.wait(0.5)
if not STATE.Running then return end
local c = LocalPlayer.Character
if c == newChar then
local h = c:FindFirstChildOfClass("Humanoid")
if h and h.Health > 0 then
if enablePvP() then break end
end
end
end
end)
end)
local function findTarget()
if STATE.ManualTarget then
local ok, valid = pcall(isTargetValid, STATE.ManualTarget, Settings.MaxDist)
if ok and valid then
return STATE.ManualTarget, 0
else
STATE.ManualTarget = nil
end
end
local best, bd = nil, math.huge
for _, p in ipairs(Players:GetPlayers()) do
if p ~= LocalPlayer and not STATE.Killed[p] then
local ok, valid, d = pcall(isTargetValid, p, Settings.MaxDist)
if ok and valid and d < bd then best, bd = p, d end
end
end
return best, bd
end
local function skipTarget(killed)
local old = STATE.Target
STATE.Target = nil
STATE.ReachedTarget = false
STATE.ManualTarget = nil
if old and killed then
STATE.Killed[old] = true
Notify("Killed: " .. old.DisplayName, true)
end
end
local teleportBootstrapQueued=false
local coordinatorResumeEnabled=false
local coordinatorResumeSettings
local flatResumePath='WinterSoul-Kit-Resume-'..tostring(LocalPlayer.UserId)..'.json'
local nativeIntentWriter=writeRunIntent
writeRunIntent=function(enabled)
nativeIntentWriter(enabled)
local saved={};for key,value in pairs(Settings)do if type(value)=='number'or type(value)=='string'or type(value)=='boolean'then saved[key]=value end end
for key,value in pairs(coordinatorResumeSettings or{})do saved[key]=value end
local active=(enabled or coordinatorResumeEnabled)and saved.ResumeAfterHop==true
if type(writefile)=='function'then pcall(writefile,flatResumePath,HttpService:JSONEncode({Enabled=active,Settings=saved,UserId=LocalPlayer.UserId}))end
if active and type(PersistBountyProfile)=='function'then pcall(PersistBountyProfile,'Kit',true)end
end
local function queueTeleportResume()
saveConfig(true)
writeRunIntent(STATE.Running)
if teleportBootstrapQueued then return true end
local queue=queue_on_teleport or queueonteleport or(syn and syn.queue_on_teleport)or(fluxus and fluxus.queue_on_teleport)
if type(queue)~='function'then recordLog('Hop','Automatic reload requires teleport queue support.');return false end
if type(readfile)~='function'or type(writefile)~='function'then return false end
local script=string.format([[local e=(getgenv and getgenv())or _G
local parsed,data=pcall(function()return game:GetService('HttpService'):JSONDecode(readfile(%q))end)
if parsed and type(data)=='table'then
 if data.Enabled~=true then return end
 e.WinterSoulResumeBountyTeam=data.Settings and data.Settings.Team
else
 local ok,wanted=pcall(readfile,%q);if not ok or wanted~='1'then return end
 local okConfig,native=pcall(function()return game:GetService('HttpService'):JSONDecode(readfile(%q))end)
 if okConfig and type(native)=='table'and type(native.Settings)=='table'then e.WinterSoulResumeBountyTeam=native.Settings.Team end
end
e.WinterSoulResumeBounty=true
loadstring(game:HttpGet(%q))()]],flatResumePath,runIntentPath,configPath,WinterSoulBootstrapURL or'https://raw.githubusercontent.com/67kidfinalbossu2/jjjj/main/Loader.lua')
local ok,reason=pcall(queue,script)
if ok then teleportBootstrapQueued=true;recordLog('Hop','Sweet Bounty queued to reload and resume in the destination server.')
else recordLog('Hop','Could not queue automatic reload: '..tostring(reason))end
return ok
end
local hopVisited, hopFailure, hopStarted = {}, nil, false
local hopBusy, browserBusy = false, false
local hopGeneration=0
local function cancelServerHop()
hopGeneration=hopGeneration+1
if STATE.HopQueued then recordLog('Hop','Pending server hop cancelled.')end
STATE.HopQueued=false;STATE.WaitingToHop=false;STATE.FlyingUp=false
STATE.JoinRequested=false;STATE.ScanWhileHopping=nil
end
local expectedJob
local function releaseHop()
if not hopBusy then STATE.WaitingToHop,STATE.FlyingUp=STATE.HopQueued==true,false end
end
ownedConnect(TeleportService.TeleportInitFailed,function(who,result,message)
if who==LocalPlayer and expectedJob then hopStarted=false;hopFailure=tostring(message or result);recordLog('Hop','Teleport rejected: '..hopFailure);releaseHop()end
end)
ownedConnect(LocalPlayer.OnTeleport,function(status)
if not expectedJob then return end
recordLog('Hop','Teleport state: '..tostring(status))
if status==Enum.TeleportState.Failed then hopStarted=false;hopFailure='Teleport failed';releaseHop()
elseif status==Enum.TeleportState.RequestedFromServer or status==Enum.TeleportState.Started or status==Enum.TeleportState.WaitingForServer or status==Enum.TeleportState.InProgress then hopStarted=true end
end)
local function actualHop()
if hopBusy then return false end
hopBusy=true
hopStarted,hopFailure,expectedJob=false,nil,nil
local generation=hopGeneration
local wasRunning=STATE.Running
local function active()return engineAlive and generation==hopGeneration and isCurrentSession()and(not wasRunning or STATE.Running)end
local function waitForCombatEnd()
if inCombat()then
STATE.HopStatus='Waiting for combat to end'
Notify('Server hop queued. Waiting for combat to end.',false)
end
while active()and inCombat()do task.wait(.1)end
STATE.HopStatus='Combat cleared · sending join request'
return active()
end
local function invokeBrowser(browser,...)
if browserBusy then return false,'Server browser is still responding',true end
browserBusy=true
local args=table.pack(...)
recordLog('Hop',args[1]=='teleport'and('Native join request: '..tostring(args[2]))or('Reading native server page '..tostring(args[1])))
local done,ok,result=false,false,nil
task.spawn(function()
ok,result=pcall(function()return browser:InvokeServer(table.unpack(args,1,args.n))end)
done=true;browserBusy=false
if not ok or result==false then recordLog('Hop','Native browser response failed: '..tostring(result))end
end)
local began=tick()
while active()and not done and not hopStarted and tick()-began<8 do task.wait(.1)end
if hopStarted then return true,nil,false end
if not done then return false,'Server join service did not respond',true end
return ok and result~=false,result,false
end
local ok,outcome=pcall(function()
if not active()then return false end
queueTeleportResume()
local candidates,seen={},{}
local function add(id,count,capacity)
count,capacity=tonumber(count),tonumber(capacity)
if type(id)~='string'or id==''or id==game.JobId or seen[id]then return end
if count and(count<Settings.HopMinPlayers or count>Settings.HopMaxPlayers or(capacity and count>=capacity))then return end
if hopVisited[id]and tick()-hopVisited[id]<1800 then return end
seen[id]=true;candidates[#candidates+1]={Id=id,Count=count or 0}
end
local browser=ReplicatedStorage:FindFirstChild('__ServerBrowser')
recordLog('Hop',browser and'Native server browser found.'or'Native browser unavailable; public server API will be used.')
local pg=LocalPlayer:FindFirstChildOfClass('PlayerGui')
local screen=pg and pg:FindFirstChild('ServerBrowser')
local frame=screen and screen:FindFirstChild('Frame')
if frame then
local enabled,visible,position=screen.Enabled,frame.Visible,frame.Position
local scroll=frame:FindFirstChild('ScrollingFrame')
local canvas=scroll and scroll.CanvasPosition
pcall(function()
frame.Position=UDim2.new(2,0,0,0);frame.Visible=true;screen.Enabled=true
task.wait(.15)
local total=scroll and math.max(0,scroll.AbsoluteCanvasSize.Y-scroll.AbsoluteSize.Y)or 0
local stride=scroll and math.max(200,scroll.AbsoluteSize.Y*.9)or 400
for index=0,math.min(50,math.ceil(total/stride))do
if not active()then break end
if scroll then scroll.CanvasPosition=Vector2.new(0,math.min(total,index*stride))end
task.wait(.05)
for _,join in ipairs(screen:GetDescendants())do
if join:IsA('GuiButton')and join.Name=='Join'then
local label=join.Parent and join.Parent:FindFirstChild('TextLabel',true)
local count,max=label and label.Text:match('Players:%s*(%d+)%s*/%s*(%d+)')
add(join:GetAttribute('Job'),count,max)
end
end
if #candidates>=1 then break end
end
end)
pcall(function()screen.Enabled=enabled;frame.Visible=visible;frame.Position=position;if scroll then scroll.CanvasPosition=canvas end end)
end
if #candidates==0 and browser and browser:IsA('RemoteFunction')then
for page=1,15 do
if not active()then return false end
local good,data,pending=invokeBrowser(browser,page)
if good and type(data)=='table'then
for id,info in pairs(data)do if type(info)=='table'then add(info.Job or info.JobId or id,info.Count or info.playing,info.Capacity or info.MaxPlayers or info.maxPlayers)end end
end
if pending or #candidates>=1 then break end
task.wait(.1)
end
end
if #candidates==0 then
local cursor
for page=1,6 do
if not active()then return false end
local url='https://games.roblox.com/v1/games/'..game.PlaceId..'/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true'
if cursor then url=url..'&cursor='..HttpService:UrlEncode(cursor)end
local good,data=pcall(function()
local requestFn=request or http_request or(syn and syn.request)or(http and http.request)or(fluxus and fluxus.request)
local raw
if requestFn then
local response=requestFn({Url=url,Method='GET'})
assert(tonumber(response.StatusCode or response.Status)==200,'Server list request failed');raw=response.Body
else raw=game:HttpGet(url,true)end
return HttpService:JSONDecode(raw)
end)
if not good then recordLog('Hop','Public server list failed: '..tostring(data))end
if not good or type(data)~='table'then break end
for _,info in ipairs(data.data or{})do add(info.id,info.playing,info.maxPlayers)end
cursor=data.nextPageCursor
if #candidates>0 or type(cursor)~='string'or cursor==''then break end
task.wait(.3)
end
end
if #candidates==0 then
recordLog('Hop','No filtered destinations found. Using Roblox public matchmaking.')
if not active()then return false end
expectedJob='public-matchmaking';hopStarted,hopFailure=false,nil
if not waitForCombatEnd()then return false end
STATE.JoinRequested=true
Notify('Requesting a public server through Roblox matchmaking.',true)
local sent,reason=pcall(function()TeleportService:Teleport(game.PlaceId,LocalPlayer)end)
if not sent then Notify(reason,false);return false end
local began=tick()
while active()and not hopFailure and tick()-began<10 do if hopStarted then return true end;task.wait(.2)end
return false
end
table.sort(candidates,function(a,b)return a.Count>b.Count end)
recordLog('Hop',tostring(#candidates)..' eligible destinations found.')
for index=1,math.min(#candidates,Settings.HopMaxAttempts)do
if not active()then return false end
local candidate=candidates[index]
if not waitForCombatEnd()then return false end
hopVisited[candidate.Id]=tick();expectedJob=candidate.Id;hopStarted,hopFailure=false,nil
Notify('Joining another server. Attempt '..index..'.',true)
STATE.JoinRequested=true
if browser and not browserBusy then
local _,_,pending=invokeBrowser(browser,'teleport',candidate.Id)
if hopStarted then return true end
if pending then Notify('The join service did not respond. No overlapping join request was sent.',false);return false end
local began=tick()
while active()and not hopStarted and not hopFailure and tick()-began<.3 do task.wait(.05)end
end
if hopStarted then return true end
if not active()then return false end
if not waitForCombatEnd()then return false end
hopFailure=nil
local sent,reason=pcall(function()TeleportService:TeleportToPlaceInstance(game.PlaceId,candidate.Id,LocalPlayer)end)
if not sent then hopFailure=tostring(reason)end
local began=tick()
while active()and not hopFailure and tick()-began<10 do if hopStarted then return true end;task.wait(.2)end
Notify(hopFailure or 'The teleport timed out. Trying another server.',false)
task.wait(.75)
end
return false
end)
hopBusy=false
if not hopStarted and not browserBusy then STATE.JoinRequested=false end
if not ok then Notify(outcome,false);return false end
return outcome
end
local function smartHop(manual,scanDuringAscent)
if STATE.HopQueued or STATE.HealthRetreat then return end
if not STATE.Running and not manual then return end
if not manual and tick()-STATE.HopCooldown<Settings.HopCooldownSeconds then return end
STATE.HopCooldown=tick();STATE.HopQueued=true;STATE.WaitingToHop=true
STATE.ScanWhileHopping=scanDuringAscent~=false
STATE.HopStatus='Preparing server hop'
cleanupMovement()
recordLog('Hop','Hop queued. Continuous ascent remains active until teleport completes or you stop bounty.')
if inCombat()and STATE.Running then
local char=LocalPlayer.Character;local root=char and char:FindFirstChild('HumanoidRootPart')
if root then TweenTo(CFrame.new(root.Position.X,math.max(root.Position.Y,Settings.RetreatHeight),root.Position.Z))end
end
local generation=hopGeneration
task.spawn(function()
while engineAlive and isCurrentSession()and STATE.HopQueued and generation==hopGeneration do
STATE.WaitingToHop=true
local sent=actualHop()
if generation~=hopGeneration or not STATE.HopQueued then break end
if sent then
Notify('Teleport handoff received. Waiting for Roblox to move the session.',true)
local began=tick()
while engineAlive and STATE.HopQueued and generation==hopGeneration and not hopFailure and tick()-began<15 do task.wait(.5)end
if generation~=hopGeneration or not STATE.HopQueued then break end
if not hopFailure then recordLog('Hop','The old session is still active after the handoff. Retrying another destination.')end
end
if not engineAlive or generation~=hopGeneration or not STATE.HopQueued then break end
STATE.HopStatus='Retrying server hop · ascending'
recordLog('Hop','Retry in 3 seconds. Continuous ascent remains active.')
task.wait(3)
end
end)
return true
end
local function hopIfTargetsExhausted()
if not STATE.Running or not Settings.AutoServerHop or STATE.HopQueued then return false end
local excluded=0
for _,who in ipairs(Players:GetPlayers())do
if who~=LocalPlayer then
if STATE.Killed[who]or(userSkipped[who]and userSkipped[who]>tick())then
excluded=excluded+1
else
local ok,valid=pcall(isTargetValid,who,Settings.MaxDist)
if not ok or valid then return false end
end
end
end
if excluded==0 then return false end
STATE.Target=nil;STATE.ManualTarget=nil;STATE.NoTargetSince=nil
cancelHealthRetreat()
STATE.ScanStatus='No remaining targets · ascending and changing server'
recordLog('Hop','All remaining targets were skipped or defeated. Queuing a hop without the scan delay.')
return smartHop(true)==true
end
local function scanServerPlayers()
if not STATE.Running then STATE.NoTargetSince=nil;STATE.ScanStatus=nil;return end
if STATE.HopQueued or STATE.WaitingToHop then return end
local others=0
for _,who in ipairs(Players:GetPlayers())do if who~=LocalPlayer then others=others+1 end end
if others==0 then
STATE.Target=nil;STATE.ManualTarget=nil
if not Settings.AutoServerHop then STATE.ScanStatus='Empty server · automatic hop is off';return end
STATE.NoTargetSince=STATE.NoTargetSince or tick()
local left=math.max(0,Settings.EmptyServerDelay-(tick()-STATE.NoTargetSince))
STATE.ScanStatus='Empty server · hop in '..math.ceil(left)..'s'
if left<=0 then cancelHealthRetreat();smartHop(true)end
return
end
if hopIfTargetsExhausted()then return end
resumeNearbyHunt(true)
if STATE.Target then
local ok,valid=pcall(isTargetValid,STATE.Target,Settings.MaxDist)
if not ok or not valid or STATE.Killed[STATE.Target]then STATE.Target=nil;STATE.ManualTarget=nil end
end
local candidate=STATE.Target or findTarget()
if candidate then
if not STATE.HealthRetreat and not STATE.FlyingUp then
if STATE.Target~=candidate then STATE.ReachedTarget=false end
STATE.Target=candidate
end
STATE.PendingNearbyTarget=candidate;STATE.NoTargetSince=nil
STATE.ScanStatus=STATE.HealthRetreat and'Recovering health · nearby target found'or'Target acquired'
return
end
STATE.Target=nil;STATE.ManualTarget=nil
if not Settings.AutoServerHop then STATE.NoTargetSince=nil;STATE.ScanStatus='No eligible targets · automatic hop is off';return end
STATE.NoTargetSince=STATE.NoTargetSince or tick()
local left=math.max(0,Settings.NoTargetTimeout-(tick()-STATE.NoTargetSince))
STATE.ScanStatus='No eligible targets in '..math.floor(Settings.MaxDist)..' studs · hop in '..math.ceil(left)..'s'
if left<=0 then
cancelHealthRetreat()
if smartHop(true)then recordLog('Hop','No eligible target after scanning '..others..' players. Changing server.');STATE.NoTargetSince=nil end
end
end
local scanLastAt=-math.huge
local function protectedServerScan()
scanLastAt=tick()
local ok,reason=pcall(scanServerPlayers)
if not ok then
STATE.ScanStatus='Scan error · retrying'
recordLog('Error','Server scan: '..tostring(reason))
end
end
task.spawn(function()
while task.wait(1)do protectedServerScan()end
end)
ownedConnect(RunService.Heartbeat,function()
if STATE.Running and tick()-scanLastAt>=1.25 then protectedServerScan()end
end)
ownedConnect(Players.PlayerRemoving,function(leaving)
if leaving==LocalPlayer then return end
task.defer(function()
if not engineAlive or not STATE.Running or not Settings.AutoServerHop or STATE.HopQueued then return end
for _,who in ipairs(Players:GetPlayers())do if who~=LocalPlayer and who~=leaving then return end end
STATE.Target=nil;STATE.ManualTarget=nil;STATE.NoTargetSince=nil
cancelHealthRetreat();smartHop(true)
end)
end)
local retreatCharacter,retreatGoal,retreatHold,retreatNextAt
cancelHealthRetreat=function()
local wasRetreating=STATE.HealthRetreat
STATE.HealthRetreat=false
if retreatHold then retreatHold:Destroy();retreatHold=nil end
retreatCharacter,retreatGoal,retreatNextAt=nil,nil,nil
if wasRetreating then STATE.FlyingUp=false;cleanupMovement()end
end
local function retreatStep(root)
local nearest,nearestDistance=nil,math.huge
for _,who in ipairs(Players:GetPlayers())do
if who~=LocalPlayer and isEnemy(who)then
local char=who.Character;local part=char and char:FindFirstChild('HumanoidRootPart')
local hum=char and char:FindFirstChildOfClass('Humanoid')
if part and hum and hum.Health>0 then
local d=(part.Position-root.Position).Magnitude
if d<nearestDistance then nearest,nearestDistance=part,d end
end
end
end
local dx,dz=1,0
if nearest then
dx=root.Position.X-nearest.Position.X;dz=root.Position.Z-nearest.Position.Z
local length=math.sqrt(dx*dx+dz*dz)
if length>.01 then dx,dz=dx/length,dz/length else dx,dz=1,0 end
end
local duration=.25
local travel=Settings.RetreatSpeed*duration
local lateral=root.Position.Y<Settings.RetreatHeight and .35 or .5
retreatGoal=CFrame.new(root.Position.X+dx*travel*lateral,root.Position.Y+travel,root.Position.Z+dz*travel*lateral)
retreatNextAt=tick()+duration
if not STATE.PartTele or not STATE.PartTele.Parent then TweenTo(retreatGoal)end
if STATE.PartTele then
if STATE.TweenObj then STATE.TweenObj:Cancel()end
STATE.PartTele.CFrame=root.CFrame
STATE.TweenObj=TweenService:Create(STATE.PartTele,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=retreatGoal})
STATE.TweenObj:Play()
end
end
local function healthRetreatTick()
local char=LocalPlayer.Character
local hum=char and char:FindFirstChildOfClass('Humanoid')
local root=char and char:FindFirstChild('HumanoidRootPart')
if not STATE.Running or not Settings.HealthRetreatEnabled or not hum or not root or hum.Health<=0 then cancelHealthRetreat();return false end
if retreatCharacter and retreatCharacter~=char then cancelHealthRetreat()end
local low=math.min(Settings.RetreatAtHP,math.max(0,hum.MaxHealth-1))
local recovered=math.min(hum.MaxHealth,math.max(low+1,Settings.ReturnAtHP))
STATE.RecoveryGoal=recovered
if STATE.HealthRetreat then
if hum.Health>=recovered then
cancelHealthRetreat();Notify('Health recovered. Returning to the nearest target.',true);return false
end
root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
if tick()>=(retreatNextAt or 0)then retreatStep(root)end
return true
end
if STATE.FlyingUp or STATE.WaitingToHop or hum.Health>low then return false end
cleanupMovement()
STATE.HealthRetreat,STATE.FlyingUp=true,true
retreatCharacter=char
retreatHold=Instance.new('BodyVelocity')
retreatHold.Name='SweetBountyRetreatHold';retreatHold.MaxForce=Vector3.new(100000000,100000000,100000000);retreatHold.Velocity=Vector3.zero;retreatHold.Parent=root
retreatStep(root)
Notify('Low health. Moving upward and away while scanning for targets.',false)
return true
end
local airHold,airRoot,airMode,airLift,airGoal,hopLiftEnds
local function releaseAirHold()
if airHold then airHold:Destroy();airHold=nil end
if airLift then airLift:Cancel();airLift=nil end
airRoot,airMode,airGoal,hopLiftEnds=nil,nil,nil,nil
STATE.HoldingAir=false
end
local function updateAirHold()
local char=LocalPlayer.Character
local root=char and char:FindFirstChild('HumanoidRootPart')
local hum=char and char:FindFirstChildOfClass('Humanoid')
local waiting=STATE.WaitingToHop or STATE.FlyingUp
if not STATE.Running and not waiting then releaseAirHold();return end
if not root or not hum or hum.Health<=0 or STATE.HealthRetreat or(STATE.Target and not waiting)then releaseAirHold();return end
local mode=waiting and'Hop'or'Search'
if airRoot~=root then releaseAirHold()end
if not airHold then
airHold=Instance.new('BodyVelocity');airHold.Name='SweetBountyAirHold'
airHold.MaxForce=Vector3.new(100000000,100000000,100000000);airHold.Velocity=Vector3.zero;airHold.Parent=root
airRoot=root
end
if airMode~=mode then
airMode=mode
if airLift then airLift:Cancel();airLift=nil end
hopLiftEnds=nil
if mode=='Hop'then
if STATE.TweenObj then STATE.TweenObj:Cancel();STATE.TweenObj=nil end
if STATE.PartTele and STATE.PartTele.Parent then STATE.PartTele.CFrame=root.CFrame end
end
local height=math.max(Settings.IdleMinHeight,root.Position.Y+Settings.IdleRiseDistance)
if mode=='Hop'and inCombat()then height=math.max(height,Settings.RetreatHeight)end
if airGoal then height=math.max(height,airGoal.Position.Y)end
airGoal=CFrame.new(root.Position.X,height,root.Position.Z)
if mode=='Search'then
if STATE.TweenObj then STATE.TweenObj:Cancel();STATE.TweenObj=nil end
if STATE.PartTele and STATE.PartTele.Parent then STATE.PartTele.CFrame=root.CFrame end
recordLog('Movement','Holding position in the air while scanning players.')
else recordLog('Movement','Ascending continuously until the server changes.')end
end
root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
if mode=='Hop'then
if not airLift or tick()>=(hopLiftEnds or 0)then
if airLift then airLift:Cancel()end
local duration=.5
local goal=CFrame.new(root.Position.X,root.Position.Y+Settings.HopAscentSpeed*duration,root.Position.Z)
airLift=TweenService:Create(root,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=goal})
hopLiftEnds=tick()+duration;airLift:Play()
end
STATE.HoldingAir=true
return
end
if airGoal and root.Position.Y<airGoal.Position.Y-2 then
local goal=airGoal
if STATE.Running then TweenTo(goal)
elseif not airLift then
airLift=TweenService:Create(root,TweenInfo.new(math.max(.1,(goal.Position-root.Position).Magnitude/Settings.TweenSpeed),Enum.EasingStyle.Linear),{CFrame=goal})
airLift:Play()
end
end
STATE.HoldingAir=true
end
local pursuitScanAt=-math.huge
resumeNearbyHunt=function(force)
if not STATE.Running then return false end
if not force and tick()-pursuitScanAt<.5 then return false end
pursuitScanAt=tick()
STATE.PendingNearbyTarget=findTarget()
return false
end
local function mainLoop()
if not STATE.Running then return end
if STATE.FlyingUp or STATE.WaitingToHop then return end
local char = LocalPlayer.Character
local myHrp = char and char:FindFirstChild("HumanoidRootPart")
local myHum = char and char:FindFirstChildOfClass("Humanoid")
if not myHrp or not myHum or myHum.Health <= 0 then return end
if Settings.AutoBuso then fireBuso() end
if Settings.AutoV4 then pcall(tryActivateV4) end
if Settings.AutoInstinct then pcall(tryInstinct) end
local t = STATE.Target
if t then
local ok, valid = pcall(isTargetValid, t, Settings.MaxDist + 500)
if not ok or not valid then
skipTarget(false)
t = nil
end
end
if not t then
if tick() - STATE.LastTargetAt > 0.4 then
STATE.LastTargetAt = tick()
t = findTarget()
if t then STATE.Target = t; STATE.ReachedTarget = false end
end
end
if t and t.Character then
local tHrp = t.Character:FindFirstChild("HumanoidRootPart")
local tHum = t.Character:FindFirstChildOfClass("Humanoid")
if not tHrp or not tHum or tHum.Health <= 0 then
skipTarget(true)
return
end
local d = (tHrp.Position - myHrp.Position).Magnitude
if d <= 300 then STATE.ReachedTarget = true end
local goal
if d < 40 then
goal = tHrp.CFrame * CFrame.new(0, 0, -5)
elseif d < 120 then
goal = tHrp.CFrame * CFrame.new(0, 5, -10)
else
goal = CFrame.new(tHrp.Position.X, math.max(tHrp.Position.Y + 30, 60), tHrp.Position.Z)
end
TweenTo(goal)
if not t.Character or tHum.Health <= 0 then skipTarget(true) end
end
local myB = getPlayerBounty(LocalPlayer)
if myB > 0 and STATE.StartBounty > 0 then
STATE.Earned = myB - STATE.StartBounty
end
end
 
 
local waterGuardOwned,waterGuardRoot,waterGuardPart=false,nil,nil
local waterGuardLinks={};local waterGuardPhysics;local waterGuardBusy=false
local waterGuardFloor,waterGuardScan,waterGuardLog=8,0,-math.huge
local function clearWaterLinks()
 for _,link in ipairs(waterGuardLinks)do link:Disconnect()end;table.clear(waterGuardLinks)
 waterGuardRoot,waterGuardPart=nil,nil
end
local waterProbe=setmetatable({},{__mode='k'})
local function overWater(root,char)
 local now=os.clock();local cached=waterProbe[root]
 if cached and now<cached.Until and(root.Position-cached.Position).Magnitude<12 then return cached.Water end
 local unsafe=true
 pcall(function()
  local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances={char}
  local origin=Vector3.new(root.Position.X,waterGuardFloor+12,root.Position.Z)
  local result=workspace:Raycast(origin,Vector3.new(0,-36,0),params)
  if result and result.Material~=Enum.Material.Water and result.Instance.Name~='WaterBase-Plane'and result.Position.Y>=waterGuardFloor-10 and result.Normal.Y>.25 then unsafe=false end
 end)
 waterProbe[root]={Until=now+.25,Position=root.Position,Water=unsafe};return unsafe
end
local function protectKitWater()
 if not waterGuardOwned or not STATE.Running or waterGuardBusy then return end
 local char=LocalPlayer.Character;local root=char and char:FindFirstChild('HumanoidRootPart');local hum=char and char:FindFirstChildOfClass('Humanoid')
 if not root or not hum or hum.Health<=0 then return end
 if os.clock()>=waterGuardScan then
  waterGuardScan=os.clock()+2
  local water=workspace:FindFirstChild('WaterBase-Plane',true)
  waterGuardFloor=(water and water:IsA('BasePart')and water.Position.Y or 0)+8
 end
 local pt=STATE.PartTele
 if waterGuardRoot~=root or waterGuardPart~=pt then
  clearWaterLinks();waterGuardRoot,waterGuardPart=root,pt
  waterGuardLinks[#waterGuardLinks+1]=ownedConnect(root:GetPropertyChangedSignal('CFrame'),protectKitWater)
  if pt then waterGuardLinks[#waterGuardLinks+1]=ownedConnect(pt:GetPropertyChangedSignal('CFrame'),protectKitWater)end
 end
 waterGuardBusy=true;local corrected=false
 for _,part in pairs({root,pt})do if part and part.Parent and part.Position.Y<waterGuardFloor-7 and overWater(root,char)then
  part.CFrame=CFrame.new(part.Position.X,waterGuardFloor+.25,part.Position.Z)*part.CFrame.Rotation
  if part==root then part.AssemblyLinearVelocity=Vector3.zero end;corrected=true
 end end
 waterGuardBusy=false
 if corrected and os.clock()-waterGuardLog>3 then waterGuardLog=os.clock();recordLog('Water','Kept the original Kit tween above the water floor.')end
end
local function setKitWaterGuard(value)
 waterGuardOwned=value==true
 if waterGuardPhysics then waterGuardPhysics:Disconnect();waterGuardPhysics=nil end
 clearWaterLinks();table.clear(waterProbe)
 if waterGuardOwned then waterGuardScan=0;waterGuardPhysics=ownedConnect(RunService.PreSimulation or RunService.Stepped,protectKitWater);protectKitWater()end
end
 

 
 
local kitTargetBeforePolicy=isTargetValid
local kitTargetPolicy
isTargetValid=function(who,...)
 local valid,distance,char,root=kitTargetBeforePolicy(who,...)
 if not valid then return false end
 if kitTargetPolicy then
  local ok,allowed=pcall(kitTargetPolicy,who)
  if not ok or allowed~=true then return false end
 end
 return valid,distance,char,root
end
local function canKitBoard(who)
 if not who or who==LocalPlayer or not hasPvPEnabled(who)then return false end
 if userSkipped[who]and tick()<userSkipped[who]then return false end
 if Settings.TeamCheck and not isEnemy(who)then return false end
 if not(getPlayerLevel(who)>=Settings.MinLevel or getPlayerBounty(who)>=Settings.MinBounty)then return false end
 local char=who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid');local root=char and char:FindFirstChild('HumanoidRootPart')
 local own=LocalPlayer.Character and LocalPlayer.Character:FindFirstChild('HumanoidRootPart')
 if not hum or hum.Health<=0 or not root or not own or char:FindFirstChildOfClass('ForceField')then return false end
 local delta=root.Position-own.Position
 return Vector3.new(delta.X,0,delta.Z).Magnitude<=math.min(30000,Settings.MaxDist)
end
 

 
 
local recoveryTarget,recoveryAt
local function waitingForKitTarget()
 local who=STATE.Target
 if not STATE.Running or not who or not who.Parent or STATE.Killed[who]then
  recoveryTarget,recoveryAt=nil,nil;STATE.TargetSuspended=nil;return false
 end
 local char=who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
 if hum and hum.Health<=0 then recoveryTarget,recoveryAt=nil,nil;STATE.TargetSuspended=nil;return false end
 local temporary=char and char:FindFirstChild('TempSafeZone')
 local unavailable=not char or not char.Parent or not char:FindFirstChild('HumanoidRootPart')or not hum
 local transient=unavailable or(temporary and(not temporary:IsA('BoolValue')or temporary.Value==true))
 if not transient then recoveryTarget,recoveryAt=nil,nil;STATE.TargetSuspended=nil;return false end
 if recoveryTarget~=who then recoveryTarget,recoveryAt=who,tick();recordLog('Target','Waiting briefly for '..who.Name..' to return from a temporary state.')end
 if tick()-recoveryAt>=10 then STATE.TargetSuspended=nil;return false end
 STATE.TargetSuspended=true;STATE.NoTargetSince=nil
 STATE.ScanStatus='Waiting for target to reappear';cleanupMovement()
 return true
end
local kitMainBeforeRecovery,kitScanBeforeRecovery=mainLoop,scanServerPlayers
local kitValidateBeforeRecovery=isTargetValid
isTargetValid=function(who,...)
 if STATE.TargetSuspended and who==STATE.Target then return false end
 return kitValidateBeforeRecovery(who,...)
end
mainLoop=function()if waitingForKitTarget()then return end;return kitMainBeforeRecovery()end
scanServerPlayers=function()if waitingForKitTarget()then return end;return kitScanBeforeRecovery()end
 

 
 
 
local kitPostKillUntil,kitDeathLink,kitDeathHumanoid
local function resetKitPostKill()
    kitPostKillUntil=nil
    if kitDeathLink then kitDeathLink:Disconnect();kitDeathLink=nil end
    kitDeathHumanoid=nil
end
local function noteKitDeath(who)
    if not STATE.Running or STATE.HopQueued or STATE.Target~=who or STATE.Killed[who]then return end
    kitPostKillUntil=tick()+10
    skipTarget(true)
    STATE.NoTargetSince=tick()
    recordLog('Target','Target defeated. Searching for another player for 10 seconds.')
end
local function observeKitTargetDeath()
    local who=STATE.Target
    local hum=who and who.Character and who.Character:FindFirstChildOfClass('Humanoid')
    if hum~=kitDeathHumanoid then
        if kitDeathLink then kitDeathLink:Disconnect();kitDeathLink=nil end
        kitDeathHumanoid=hum
        if hum then kitDeathLink=ownedConnect(hum.Died,function()noteKitDeath(who)end)end
    end
    if hum and hum.Health<=0 then noteKitDeath(who)end
end
local originalKitExhaustionCheck=hopIfTargetsExhausted
hopIfTargetsExhausted=function()
    if kitPostKillUntil then return false end
    return originalKitExhaustionCheck()
end
local originalKitScan=scanServerPlayers
scanServerPlayers=function()
    observeKitTargetDeath()
    if STATE.Running and kitPostKillUntil and not STATE.HopQueued then
        if findTarget()then
            kitPostKillUntil=nil
        elseif Settings.AutoServerHop then
            STATE.NoTargetSince=kitPostKillUntil-10
            local left=math.max(0,kitPostKillUntil-tick())
            STATE.ScanStatus='Searching after kill · hop in '..math.ceil(left)..'s'
            if left<=0 then cancelHealthRetreat();smartHop(true)end
            return
        end
    end
    local result=originalKitScan()
    observeKitTargetDeath()
    return result
end
local originalKitMainLoop=mainLoop
mainLoop=function()
    observeKitTargetDeath()
    originalKitMainLoop()
    observeKitTargetDeath()
    if kitPostKillUntil and STATE.Target then
        local ok,valid=pcall(isTargetValid,STATE.Target,Settings.MaxDist)
        if ok and valid then kitPostKillUntil=nil;STATE.NoTargetSince=nil end
    end
    if kitPostKillUntil and Settings.AutoServerHop and tick()>=kitPostKillUntil and not STATE.HopQueued then scanServerPlayers()end
end
 

local antiSeat
local function stopAutoBounty()
if stopKitOneShot then stopKitOneShot()end
STATE.AfterKillRiseUntil=nil
writeRunIntent(false)
cancelHealthRetreat()
cancelServerHop()
releaseAirHold()
STATE.Running = false
resetKitPostKill()
if antiSeat then antiSeat.Refresh()end
refreshSkillKeepers();releaseKenKey()
STATE.Killed = {}
STATE.Target = nil
STATE.ManualTarget = nil
STATE.FlyingUp = false
STATE.WaitingToHop = false
cleanupMovement()
stopMeleeLockWatcher()
stopFruitFastAttack()
stopMeleeFastAttack()
Notify("Auto Bounty STOPPED", false)
if _G.AB_UpdateUI then _G.AB_UpdateUI() end
end
local function startAutoBounty()
writeRunIntent(true)
if STATE.Running then return end
STATE.Running = true
resetKitPostKill()
if antiSeat then antiSeat.Refresh()end
refreshSkillKeepers()
if Settings.AutoV4 then pcall(tryActivateV4)end
queueTeleportResume()
STATE.Killed = {}
STATE.Target = nil
STATE.FlyingUp = false
STATE.WaitingToHop = false
STATE.NoTargetSince = nil
STATE.TweenTPCount = 0
STATE.StartBounty = getPlayerBounty(LocalPlayer)
pcall(ensureTeam)
startMeleeLockWatcher()
startFruitFastAttack()
startMeleeFastAttack()
if refreshKitOneShot then refreshKitOneShot()end
Notify("Auto Bounty STARTED", true)
if _G.AB_UpdateUI then _G.AB_UpdateUI() end
end
local function toggleAutoBounty()
if STATE.Running then stopAutoBounty() else startAutoBounty() end
end
getgenv().AB_Start = startAutoBounty
getgenv().AB_Stop = stopAutoBounty
getgenv().AB_Toggle = toggleAutoBounty
ownedConnect(RunService.Heartbeat,function()
if not STATE.Running then updateAirHold();return end
if not isCurrentSession() then stopAutoBounty(); return end
local recovering=healthRetreatTick()
updateAirHold()
if not recovering then
local ok,reason=pcall(mainLoop)
if not ok then recordLog('Error','Movement or target scan: '..tostring(reason))end
end
updateAirHold()
if STATE.Target~=lastLoggedTarget then
lastLoggedTarget=STATE.Target
recordLog('Target',STATE.Target and('Hunting '..STATE.Target.Name)or'No target. Scanning players while holding in the air.')
end
end)
local sessionTracker=(function()
local path='SweetBounty/session-'..tostring(LocalPlayer.UserId)..'.json'
local session={Earned=0,Lost=0,Elapsed=0,Current=nil,Last=nil}
if getgenv().SweetBountyFromTeleport and readfile then
local ok,stored=pcall(function()return HttpService:JSONDecode(readfile(path))end)
if ok and type(stored)=='table'and stored.UserId==LocalPlayer.UserId then
if type(stored.Source)=='string'then session.Source=stored.Source end
for _,key in ipairs({'Earned','Lost','Elapsed','Current','Last'})do
local v=stored[key]
if type(v)=='number'and v==v and v>=0 and v<math.huge then session[key]=v end
end
end
end
local started=tick()
local elapsedBase=session.Elapsed
local savedAt=-math.huge
local dirty=true
local nextReport=tick()+Settings.WebhookInterval
local busy=false
local status=Settings.WebhookEnabled and(Settings.WebhookURL==''and'Add a Discord webhook URL'or'Report scheduled')or'Reports disabled'
local function duration(seconds)
seconds=math.max(0,math.floor(seconds))
return string.format('%02d:%02d:%02d',math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
end
local watched,watchConnection
local sample
sample=function()
session.Elapsed=elapsedBase+math.max(0,tick()-started)
local current,source,value
local marine=LocalPlayer.Team and LocalPlayer.Team.Name=='Marines'
local names=marine and{'Bounty/Honor','Honor','Bounty'}or{'Bounty/Honor','Bounty','Honor'}
for _,container in ipairs({'Data','leaderstats','Stats','Player'})do
local stats=container=='Player'and LocalPlayer or LocalPlayer:FindFirstChild(container)
if stats then
for _,name in ipairs(names)do
local item=stats:FindFirstChild(name)
local v=item and tonumber(item.Value)or tonumber(stats:GetAttribute(name))
if v and v>=0 and v<math.huge then current=v;source=container..'/'..name;value=item;break end
end
end
if current~=nil then break end
end
if value~=watched then
if watchConnection then watchConnection:Disconnect();watchConnection=nil end
watched=value
if value then watchConnection=ownedConnect(value:GetPropertyChangedSignal('Value'),function()sample()end)end
end
session.Ready=current~=nil
if current and current>=0 and current<math.huge then
if session.Last~=nil and(not session.Source or session.Source==source)and current~=session.Last then
local delta=current-session.Last
if delta>0 then session.Earned=session.Earned+delta else session.Lost=session.Lost-delta end
dirty=true
end
session.Last=current;session.Current=current;session.Source=source
end
return session
end
local function persist()
sample()
savedAt=tick();dirty=false
if not writefile then return end
local ok=pcall(function()
if makefolder then pcall(makefolder,'SweetBounty')end
writefile(path,HttpService:JSONEncode({UserId=LocalPlayer.UserId,Earned=session.Earned,Lost=session.Lost,Elapsed=session.Elapsed,Last=session.Last,Current=session.Current,Source=session.Source}))
end)
if not ok then dirty=true end
end
local function send()
if busy then return false,'A report is already being sent.'end
if Settings.WebhookURL==''then status='Add a Discord webhook URL';return false,status end
local requestFn=request or http_request or(syn and syn.request)or(http and http.request)
if type(requestFn)~='function'then status='Executor HTTP requests are unavailable';return false,status end
sample();busy=true;status='Sending report'
nextReport=tick()+Settings.WebhookInterval
task.spawn(function()
local net=session.Earned-session.Lost
local fields={
{name='Player',value=LocalPlayer.DisplayName..' (@'..LocalPlayer.Name..')',inline=false},
{name='Bounty / honor earned',value=tostring(math.floor(session.Earned)),inline=true},
{name='Bounty / honor lost',value=tostring(math.floor(session.Lost)),inline=true},
{name='Net change',value=(net>=0 and'+'or'')..tostring(math.floor(net)),inline=true},
{name='Current bounty / honor',value=session.Current and tostring(math.floor(session.Current))or'Unavailable',inline=true},
{name='Session time',value=duration(session.Elapsed),inline=true},
{name='Auto bounty',value=STATE.Running and'Running'or'Stopped',inline=true}
}
local ok,response=pcall(function()
return requestFn({Url=Settings.WebhookURL,Method='POST',Headers={['Content-Type']='application/json'},
Body=HttpService:JSONEncode({username='Sweet Bounty',allowed_mentions={parse={}},embeds={{title='Session report',color=13158600,fields=fields,footer={text='Sweet Bounty by Darling'}}}})})
end)
busy=false
local code=ok and type(response)=='table'and tonumber(response.StatusCode or response.Status)
if code and code>=200 and code<300 then
status='Last report sent successfully';recordLog('Webhook',status)
else
status=code and('Report failed (HTTP '..code..')')or'Report failed: executor request error'
if code==429 then nextReport=math.max(nextReport,tick()+60)end
recordLog('Webhook',status)
end
end)
return true,'Sending session report.'
end
local elapsed=0
sample();persist()
ownedConnect(LocalPlayer.DescendantAdded,function()sample()end)
ownedConnect(LocalPlayer.DescendantRemoving,function()task.defer(sample)end)
ownedConnect(RunService.Heartbeat,function(dt)
elapsed=elapsed+dt;if elapsed<1 then return end;elapsed=0
sample()
if tick()-savedAt>=30 or(dirty and tick()-savedAt>=3)then persist()end
if Settings.WebhookEnabled and tick()>=nextReport then
nextReport=tick()+Settings.WebhookInterval
send()
end
end)
ownedConnect(LocalPlayer.OnTeleport,function()persist()end)
return {
Get=sample,Save=persist,Send=send,Duration=duration,
Configure=function()
nextReport=tick()+Settings.WebhookInterval
status=Settings.WebhookEnabled and(Settings.WebhookURL==''and'Add a Discord webhook URL'or'Report scheduled')or'Reports disabled'
end,
Status=function()
return Settings.WebhookEnabled and(status..' · next in '..math.max(0,math.ceil(nextReport-tick()))..'s')or status
end
}
end)()
local performance=(function()
local lighting=game:GetService('Lighting')
local changed=setmetatable({},{__mode='k'})
local connections={}
local generation=0
local originals={}
local flagsStatus='Graphics flags disabled'
local flagValues={DFFlagTextureQualityOverrideEnabled='True',DFIntTextureQualityOverride='0',FIntFRMMinGrassDistance='0',FIntFRMMaxGrassDistance='0'}
local function restoreEffects()
generation=generation+1
for _,c in ipairs(connections)do c:Disconnect()end
table.clear(connections)
for object,properties in pairs(changed)do
for key,value in pairs(properties)do pcall(function()object[key]=value end)end
end
table.clear(changed)
end
local function lower(object)
local key
if object:IsA('ParticleEmitter')or object:IsA('Trail')or object:IsA('Beam')or object:IsA('Fire')or object:IsA('Smoke')or object:IsA('Sparkles')then key='Enabled'
elseif object:IsA('BloomEffect')or object:IsA('BlurEffect')or object:IsA('DepthOfFieldEffect')or object:IsA('SunRaysEffect')then key='Enabled'end
if not key then return end
pcall(function()
if not changed[object]then changed[object]={[key]=object[key]}end
object[key]=false
end)
end
local function effects(enabled)
restoreEffects()
if not enabled then return end
changed[lighting]={GlobalShadows=lighting.GlobalShadows}
pcall(function()lighting.GlobalShadows=false end)
local version=generation
for _,root in ipairs({Workspace,lighting})do
connections[#connections+1]=ownedConnect(root.DescendantAdded,lower)
task.spawn(function()
for index,object in ipairs(root:GetDescendants())do
if version~=generation or not engineAlive then return end
lower(object)
if index%150==0 then task.wait()end
end
end)
end
end
local function flags(enabled)
local setter=setfflag or set_fflag
local getter=getfflag or get_fflag
if type(setter)~='function'or type(getter)~='function'then
flagsStatus='Graphics flags unavailable: executor must support reading and writing flags'
return
end
if not enabled then
for key,value in pairs(originals)do pcall(setter,key,tostring(value))end
table.clear(originals);flagsStatus='Original graphics flags restored';return
end
local applied,skipped=0,0
for key,value in pairs(flagValues)do
local ok,before=pcall(getter,key)
if ok and before~=nil then
if originals[key]==nil then originals[key]=before end
local sent=pcall(setter,key,value)
local checked,after=pcall(getter,key)
if sent and checked and tostring(after):lower()==value:lower()then applied=applied+1 else skipped=skipped+1 end
else skipped=skipped+1 end
end
flagsStatus=applied..' graphics flags verified · '..skipped..' unsupported or unchanged'
recordLog('Performance',flagsStatus)
end
return {Effects=effects,Flags=flags,Status=function()return flagsStatus end,Destroy=function()restoreEffects();flags(false)end}
end)()
performance.Effects(Settings.LowEffects)
performance.Flags(Settings.GraphicsFlags)
antiSeat=(function()
local humanoid,previousState,childConnection,seatedConnection
local function detach()
if childConnection then childConnection:Disconnect();childConnection=nil end
if seatedConnection then seatedConnection:Disconnect();seatedConnection=nil end
if humanoid and previousState~=nil then
pcall(function()humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated,previousState)end)
end
humanoid,previousState=nil,nil
end
local function standUp()
if not STATE.Running or not Settings.AntiSeat or not humanoid or humanoid.Health<=0 then return end
if humanoid.Sit or humanoid:GetState()==Enum.HumanoidStateType.Seated then
humanoid.Sit=false
humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
end
end
local function bind(character)
detach()
if not STATE.Running or not Settings.AntiSeat or not character then return end
local function attach(item)
if humanoid or not item:IsA('Humanoid')then return end
humanoid=item
local ok,value=pcall(function()return item:GetStateEnabled(Enum.HumanoidStateType.Seated)end)
if ok then previousState=value end
item:SetStateEnabled(Enum.HumanoidStateType.Seated,false)
seatedConnection=ownedConnect(item.Seated,function(active)if active then standUp()end end)
standUp()
end
childConnection=ownedConnect(character.ChildAdded,attach)
local current=character:FindFirstChildOfClass('Humanoid')
if current then attach(current)end
end
ownedConnect(LocalPlayer.CharacterAdded,function(character)bind(character)end)
return {Refresh=function()bind(LocalPlayer.Character)end,Destroy=detach}
end)()
antiSeat.Refresh()
local kitOneShot=(function()
local connection
local combo,nextAt,lastAt=1,0,-math.huge
local lastTool,lastTarget,lastCharacter
local maxVector=Vector3.new(9e30,9e30,9e30)
local function reset()
combo,nextAt,lastAt=1,0,-math.huge
lastTool,lastTarget,lastCharacter=nil,nil,nil
end
local function stop()
if connection then connection:Disconnect();connection=nil end
reset();STATE.OneShotStatus='Off'
end
local function step()
if not STATE.Running or not Settings.KitOneShot then return end
if STATE.HealthRetreat or STATE.FlyingUp or STATE.WaitingToHop then STATE.OneShotStatus='Paused';return end
local target=STATE.Target
local char=LocalPlayer.Character
local hum=char and char:FindFirstChildOfClass('Humanoid')
local root=char and char:FindFirstChild('HumanoidRootPart')
if not target or not root or not hum or hum.Health<=0 then STATE.OneShotStatus='Waiting for target';return end
local valid,_,_,targetRoot=isTargetValid(target,Settings.MaxDist)
if not valid or STATE.Killed[target]or not targetRoot then STATE.OneShotStatus='Waiting for valid target';return end
if(targetRoot.Position-root.Position).Magnitude>60 then STATE.OneShotStatus='Approaching target';return end
local fruit=getPlayerFruit()
if not fruit or not fruit.Name:lower():find('kitsune',1,true)then STATE.OneShotStatus='Requires Kitsune';return end
local remote=fruit:FindFirstChild('LeftClickRemote')or fruit:FindFirstChild('ClickRemote')
if not remote then STATE.OneShotStatus='Waiting for fruit remote';return end
local stun=char:FindFirstChild('Stun')
local busy=char:FindFirstChild('Busy')
if(stun and(tonumber(stun.Value)or 0)>0)or(busy and busy.Value==true)or char:GetAttribute('Busy')==true then STATE.OneShotStatus='Waiting for stun or busy state';return end
if lastTool~=fruit or lastTarget~=target or lastCharacter~=char then
reset();lastTool,lastTarget,lastCharacter=fruit,target,char
end
local now=tick()
if now<nextAt then return end
if now-lastAt>1 then combo=1 end
local dx,dz=targetRoot.Position.X-root.Position.X,targetRoot.Position.Z-root.Position.Z
local length=math.sqrt(dx*dx+dz*dz)
local direction=length>.001 and Vector3.new(dx/length,0,dz/length)or Vector3.new(0,0,-1)
local firedCombo=combo
local fireDirection=firedCombo>=5 and maxVector or direction
local interval=firedCombo>=5 and .5 or math.max(.05,.2-(tonumber(char:GetAttribute('FruitTAPCooldown'))or 0))
lastAt=now;nextAt=now+interval
local first=pcall(function()remote:FireServer(maxVector,5,false)end)
local second=pcall(function()remote:FireServer(fireDirection,firedCombo,true)end)
combo=firedCombo<5 and firedCombo+1 or 1
STATE.OneShotStatus=first and second and('Kit combo '..firedCombo..'/5')or'Kit request failed'
end
local function refresh()
stop()
if not Settings.KitOneShot or not STATE.Running then return end
STATE.OneShotStatus='Waiting for target'
local elapsed=0
connection=ownedConnect(RunService.Heartbeat,function(dt)
elapsed=elapsed+dt;if elapsed<.05 then return end;elapsed=0
local ok,reason=pcall(step)
if not ok then STATE.OneShotStatus='Kit error';recordLog('Error','Kit mode: '..tostring(reason))end
end)
end
return {Refresh=refresh,Stop=stop}
end)()
refreshKitOneShot=kitOneShot.Refresh
stopKitOneShot=kitOneShot.Stop
local controller={Settings=Settings,State=STATE,Start=startAutoBounty,Stop=stopAutoBounty,Skip=function()skipTarget(false)end,Notify=Notify}
controller.TryV4=tryActivateV4
controller.TryV3=tryActivateV3
controller.PerformanceStatus=performance.Status
controller.CanAttack=canAttackCurrentTarget
controller.SetWaterGuard=setKitWaterGuard
controller.SetPassiveOwner=function(enabled)
STATE.PassivesOwned=enabled==true
kenAttempt,lastBusoAttempt=-math.huge,-math.huge
refreshSkillKeepers()
if enabled then fireBuso();pcall(tryInstinct);if Settings.AutoPvPOnDeath then task.spawn(enablePvP)end end
end
controller.SetCoordinatorResume=function(enabled,settings)
coordinatorResumeEnabled=enabled==true;coordinatorResumeSettings=enabled and table.clone(settings or Settings)or nil
writeRunIntent(STATE.Running)
if enabled then queueTeleportResume()end
end
controller.IsEligible=kitTargetBeforePolicy
controller.CanBoard=canKitBoard
controller.GetTargetFilter=function()return kitTargetPolicy end
controller.SetTargetFilter=function(fn)assert(fn==nil or type(fn)=='function','Expected a target filter');kitTargetPolicy=fn end
controller.GetSession=sessionTracker.Get
controller.FormatDuration=sessionTracker.Duration
controller.SendReport=sessionTracker.Send
controller.ReportStatus=sessionTracker.Status
controller.Skip=function()
local who=STATE.Target or STATE.ManualTarget
if not who then Notify('There is no current target to skip.',false);return end
userSkipped[who]=tick()+Settings.SkipTargetSeconds
skipTarget(false);cleanupMovement();STATE.NoTargetSince=nil
STATE.Target=findTarget();STATE.LastTargetAt=tick();STATE.ReachedTarget=false
Notify('Skipped '..who.DisplayName..' for '..Settings.SkipTargetSeconds..' seconds.',true)
if not STATE.Target then hopIfTargetsExhausted()end
return STATE.Target
end
controller.ConfigStatus=configStatus
controller.SaveConfig=function()return saveConfig(true)end
controller.OnNotify=function(fn)notificationSink=fn end
controller.GetLogs=function()return eventLogs end
controller.OnLog=function(fn)logSink=fn end
controller.ClearLogs=function()table.clear(eventLogs);if logSink then pcall(logSink)end end
controller.SetOption=function(key,value)
assert(applySetting(key,value),'Invalid setting: '..tostring(key))
if key=='WebhookEnabled'or key=='WebhookURL'or key=='WebhookInterval'then sessionTracker.Configure()end
if key=='LowEffects'then performance.Effects(value)end
if key=='GraphicsFlags'then performance.Flags(value)end
if key=='ResumeAfterHop'then writeRunIntent(STATE.Running)end
if key=='AntiSeat'then antiSeat.Refresh()end
if key=='KitOneShot'then kitOneShot.Refresh()end
if key=='AutoInstinct'or key=='AutoBuso'or key=='AutoV3'or key=='AutoV4'then refreshSkillKeepers()end
normalizeSettings();saveConfig();return Settings[key]
end
controller.DisableKen=function()
Settings.AutoInstinct=false;refreshSkillKeepers();releaseKenKey()
local manager=observationManager()
if manager and type(manager.setActive)=='function'then pcall(function()manager:setActive(false)end)end
if CommE then pcall(function()CommE:FireServer('Ken',false)end)end
saveConfig()
end
controller.GetView=function()return viewSettings end
controller.SetView=function(key,value)
if type(viewSettings[key])~=type(value)then return end
if type(value)=='string'then value=value:sub(1,80)end
viewSettings[key]=value;saveConfig()
end
controller.SetTeam=function(name)
controller.SetOption('Team',name)
task.spawn(function()pcall(ensureTeam)end)
end
function controller.Select(who)userSkipped[who]=nil;STATE.ManualTarget=who;return forceTPToPlayer(who)end
function controller.Hop()
if STATE.HealthRetreat then Notify('Recover health before changing servers.',false);return end
smartHop(true,false)
end
function controller.Destroy()
if not engineAlive then return end
sessionTracker.Save()
performance.Destroy()
antiSeat.Destroy()
saveConfig(true)
stopAutoBounty();engineAlive=false
releaseKenKey()
for _,connection in ipairs(engineConnections)do pcall(function()connection:Disconnect()end)end
for _,thread in ipairs(engineTasks)do if thread~=coroutine.running()then pcall(nativeTask.cancel,thread)end end
if getgenv().AB_Session==SESSION then
getgenv().AB_Session=nil;getgenv().AB_Start=nil;getgenv().AB_Stop=nil;getgenv().AB_Toggle=nil
if getgenv().AB_Settings==Settings then getgenv().AB_Settings=nil end
end
end
return controller
end
return createBountyEngine()
]=====],
["App"]=[=====[
 
return function(engine,scope,session,options)
 options=options or{};local player=game:GetService('Players').LocalPlayer;local api={};local activeAt,elapsed=nil,0;local destroyed=false
 local intent='YinBounty-ui-'..player.UserId..'.json';local uiPrefs={GraphicsPreset=false,LowEffects=false,Enabled=false,BoatEnabled=true,BoatType='Dinghy',AntiLava=true,WalkOnWater=true,NoCameraShake=true,TargetTracer=true};local notifying;local helpers
 if type(readfile)=='function'then pcall(function()local raw=readfile(intent);assert(#raw<16384);local saved=game:GetService('HttpService'):JSONDecode(raw);if saved.UserId==player.UserId then
  uiPrefs.Enabled=saved.Enabled==true;if type(saved.BoatEnabled)=='boolean'then uiPrefs.BoatEnabled=saved.BoatEnabled end;uiPrefs.BoatType=saved.BoatType=='Miracle'and'Miracle'or'Dinghy'
  for _,key in ipairs({'GraphicsPreset','LowEffects','AntiLava','WalkOnWater','NoCameraShake','TargetTracer'})do if type(saved[key])=='boolean'then uiPrefs[key]=saved[key]end end
  for key,value in pairs(saved.Overrides or{})do if type(value)=='boolean'and type(engine.Settings[key])=='boolean'then engine.Settings[key]=value end end
 end end)end
 local function enabled()return engine.State.Running==true or(helpers and helpers.Coordinator.Active==true)or false end
 local function save()
  engine.SaveConfig()
  local overrides=helpers and helpers.Coordinator.Active and helpers.Coordinator.GetUserSettings()or{}
  if type(writefile)=='function'then pcall(writefile,intent,game:GetService('HttpService'):JSONEncode({Version=7,GraphicsPreset=uiPrefs.GraphicsPreset,LowEffects=uiPrefs.LowEffects,TargetTracer=uiPrefs.TargetTracer,NoCameraShake=uiPrefs.NoCameraShake,AntiLava=uiPrefs.AntiLava,WalkOnWater=uiPrefs.WalkOnWater,UserId=player.UserId,Enabled=enabled(),BoatEnabled=uiPrefs.BoatEnabled,BoatType=uiPrefs.BoatType,Overrides=overrides}))end
 end
 local lastKillAt,nextWatchHop,lastEarned=nil,0,0
 local pendingSave
 local function scheduleSave()
  if pendingSave then return end
  pendingSave=scope.Task.delay(.3,function()pendingSave=nil;if not destroyed then save()end end)
 end
 local function fruitMode()
  local function identify(name)
   name=tostring(name or''):lower()
   if name:find('pain',1,true)or name:find('paw',1,true)then return'Pain'end
   if name:find('kitsune',1,true)then return'Kitsune'end
  end
  local char=player.Character;local bag=player:FindFirstChild('Backpack')
  for _,container in pairs({char,bag})do for _,tool in ipairs(container and container:GetChildren()or{})do
   if tool:IsA('Tool')and(tool.ToolTip=='Blox Fruit'or tool:FindFirstChild('LeftClickRemote')or tool:FindFirstChild('ClickRemote'))then local mode=identify(tool.Name);if mode then return mode end end
  end end
  local data=player:FindFirstChild('Data');local value=data and data:FindFirstChild('DevilFruit');return identify(value and value.Value)
 end
 engine.ResolveFruit=fruitMode
 local function validate()
  local c=player.Character;local h=c and c:FindFirstChildOfClass('Humanoid');local root=c and c:FindFirstChild('HumanoidRootPart')
  assert(h and h.Health>0 and root,'Wait for your character to spawn.')
  local mode=fruitMode();assert(mode,'This auto bounty supports Kitsune or Pain.');return mode
 end
 local function syncPain()
  if options.Recovery then options.Recovery.SetEnabled(enabled())end
  if not options.Pain then return end
  local wanted=enabled()and engine.State.YinPainMode==true
  if wanted then
   options.Pain.OnHit=function(character,position,origin)
    local state=engine.State;local target=state.Target
    if state.Running and state.YinPainMode and target and target.Character==character then state.YinPainShot={Target=target,Character=character,At=os.clock(),Position=position,Origin=origin}end
   end
   options.Pain.TargetProvider=function()
    local state=engine.State
    if not state.Running or state.HealthRetreat or state.FlyingUp or state.WaitingToHop or state.HopQueued or state.TargetSuspended then return nil end
    if not engine.CanAttack()then return nil end
    local target=state.Target;return target and target.Character and target.Character:FindFirstChild('HumanoidRootPart')
   end
   if not options.Pain.Enabled then options.Pain.Start()end
  else options.Pain.Stop();options.Pain.TargetProvider=nil;options.Pain.OnHit=nil end
 end
 local function boats()
  if not helpers then
   helpers=assert(options.GetBoats,'Boat helpers are unavailable')()
   helpers.Coordinator.Configure(engine,helpers.Workflow)
   helpers.Coordinator.OnStatus=function(message)if notifying then notifying(message)end end
  end
  return helpers
 end
 local function stop()
  if helpers and helpers.Coordinator.Active then helpers.Coordinator.Stop('Stopped by user')else engine.Stop()end
 end
 local function start()
  local mode=validate();engine.State.YinPainMode=mode=='Pain'
  if options.Helmet then options.Helmet.Refresh(true)end
  engine.SetOption('HealthRetreatEnabled',true);engine.SetOption('MeleeInterval',.25);engine.SetOption('AutoInstinct',true);engine.SetOption('AutoBuso',true)
  if uiPrefs.BoatEnabled then
   local h=boats();h.Coordinator.PreferredBoat=uiPrefs.BoatType;h.Coordinator.SetBoatEnabled(true);h.Coordinator.SetServerHop(engine.Settings.AutoServerHop)
   local ok,why=h.Coordinator.CanStart();assert(ok,why);h.Coordinator.Start()
  else engine.Start()end
  syncPain()
  if not activeAt then activeAt=os.clock()end
  if not lastKillAt then lastKillAt=os.clock();lastEarned=tonumber(engine.GetSession().Earned)or 0;nextWatchHop=0 end
 end
 function api.Set(key,value)
  assert(not destroyed,'Yin Auto Bounty is closed')
  if key=='Language'then assert(options.I18n,'Language settings unavailable').Set(value);return
  elseif key=='Enabled'then
   if value then start()else stop();lastKillAt=nil;nextWatchHop=0;if activeAt then elapsed+=os.clock()-activeAt;activeAt=nil end end
  elseif key=='BoatEnabled'then
   local running=enabled();local previous=uiPrefs.BoatEnabled
   if running and value then local h=boats();local ok,why=h.Coordinator.CanStart();assert(ok,why)end
   if running then stop()end;uiPrefs.BoatEnabled=value==true
   if running then local ok,why=pcall(start);if not ok then uiPrefs.BoatEnabled=previous;pcall(start);error(why,0)end end
  elseif key=='PainEnabled'then
   syncPain();return true
  elseif key=='GraphicsPreset'or key=='LowEffects'then
   assert(options.Performance,'Performance module unavailable');if key=='GraphicsPreset'then options.Performance.SetFFlags1(value)else options.Performance.SetLowEffects(value)end;uiPrefs[key]=value==true
  elseif key=='BoatType'then
   assert(value=='Dinghy'or value=='Miracle','Choose Dinghy or Miracle');uiPrefs.BoatType=value;if helpers then helpers.Coordinator.PreferredBoat=value end
  elseif key=='TargetTracer'then uiPrefs.TargetTracer=value==true;if options.Tracer then options.Tracer.SetEnabled(uiPrefs.TargetTracer)end
  elseif key=='NoCameraShake'then uiPrefs.NoCameraShake=value==true;if options.NoShake then options.NoShake.SetEnabled(uiPrefs.NoCameraShake)end
  elseif key=='AntiLava'or key=='WalkOnWater'then uiPrefs[key]=value==true;if options.Protection then options.Protection.SetEnabled(key,uiPrefs[key])end
  elseif key=='ESPEnabled'then engine.SetOption(key,value);if options.ESP then options.ESP.SetEnabled(value)end
  elseif key=='Team'then engine.SetTeam(value)
  elseif helpers and helpers.Coordinator.Active then helpers.Coordinator.SetPreference(key,value)
  else engine.SetOption(key,value)end
  syncPain()
  if type(value)=='number'then scheduleSave()else save()end
 end
 function api.Snapshot()
  local out={Language=options.I18n and options.I18n.Code or'en'};for key,value in pairs(engine.Settings)do out[key]=value end
  if helpers and helpers.Coordinator.Active then for key,value in pairs(helpers.Coordinator.GetUserSettings())do out[key]=value end end
  out.BountyFruit=fruitMode();out.PainEnabled=out.BountyFruit=='Pain';out.GraphicsPreset=uiPrefs.GraphicsPreset;out.LowEffects=uiPrefs.LowEffects
  out.Enabled=enabled();out.BoatEnabled=uiPrefs.BoatEnabled;out.BoatType=uiPrefs.BoatType;out.AntiLava=uiPrefs.AntiLava;out.WalkOnWater=uiPrefs.WalkOnWater;out.NoCameraShake=uiPrefs.NoCameraShake;out.TargetTracer=uiPrefs.TargetTracer
  local stats=engine.GetSession();local earned=math.max(0,tonumber(stats.Earned)or 0)
  if earned>=1000000 then out.Collected=string.format('%.2fM',earned/1000000)elseif earned>=1000 then out.Collected=string.format('%.1fK',earned/1000)else out.Collected=tostring(math.floor(earned))end
  local seconds=math.floor(elapsed+(activeAt and(os.clock()-activeAt)or 0));out.Runtime=seconds>=3600 and string.format('%dh %dm',math.floor(seconds/3600),math.floor(seconds%3600/60))or(seconds>=60 and(math.floor(seconds/60)..'m')or(seconds==0 and'0m'or(seconds..'s')))
  local s=engine.State
  out.Phase=s.HopQueued and'Hopping'or(s.HealthRetreat and'Retreating'or(s.TargetSuspended and'Waiting for target'or(s.Target and('Hunting '..s.Target.Name)or(out.Enabled and'Searching'or'Ready'))))
  if helpers and helpers.Coordinator.Active and helpers.Coordinator.Phase~='Hunt'and not s.HealthRetreat then out.Phase='Boat: '..(helpers.Workflow.Active and helpers.Workflow.Phase or helpers.Coordinator.Phase)end
  return out
 end
 function api.Action(action)
  if action=='skip'then if helpers and helpers.Coordinator.Active then helpers.Coordinator.Skip()else engine.Skip()end
  elseif action=='hop'then save();if helpers and helpers.Coordinator.Active then helpers.Coordinator.Hop('Requesting server hop')else engine.Hop()end
  elseif action=='save'then save()
  elseif action=='close'then api.Destroy()end
 end
 function api.JoinServer(id)
  assert(options.Servers and options.Servers.Find(id),'Refresh the server list before joining.')
  assert(not engine.State.HealthRetreat,'Recover health before changing servers.')
  assert(not engine.State.HopQueued and not engine.State.JoinRequested,'A server change is already queued.')
  engine.State.YinHopJob=id;api.Action('hop')
 end
 function api.OnNotify(fn)notifying=fn end
 engine.OnNotify(function(message)
  if enabled()and tostring(message):sub(1,8)=='Killed: 'then lastKillAt=os.clock();nextWatchHop=0 end
  if notifying then notifying(message)end
 end)
 local function watchProgress()
  if destroyed then return end
  if enabled()and lastKillAt then
   local now=os.clock();local earned=tonumber(engine.GetSession().Earned)or lastEarned
   if earned>lastEarned then lastKillAt=now;nextWatchHop=0 end;lastEarned=earned
   local char=player.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
   if now-lastKillAt>=300 and now>=nextWatchHop and hum and hum.Health>0 and not engine.State.HealthRetreat and not(helpers and helpers.Coordinator.Active and helpers.Coordinator.Phase=='Recover')and not engine.State.HopQueued and not engine.State.JoinRequested then
    nextWatchHop=now+30
    if notifying then notifying('No kills for 5 minutes · changing server')end
    local ok,why=pcall(api.Action,'hop');if not ok and notifying then notifying('Server hop retry in 30s: '..tostring(why))end
   end
  end
  scope.Task.delay(1,watchProgress)
 end
 scope.Task.delay(1,watchProgress)
 function api.Destroy()
  if destroyed then return end;save();destroyed=true
  if helpers then helpers.Coordinator.Destroy();helpers.Workflow.Destroy()end
  if options.Pain then options.Pain.Stop()end
  if options.Recovery then options.Recovery.Destroy()end
  if options.Performance then options.Performance.Destroy()end
  if options.ESP then options.ESP.Destroy()end
  if options.Protection then options.Protection.Destroy()end
  if options.NoShake then options.NoShake.Destroy()end
  if options.Tracer then options.Tracer.Destroy()end
  engine.Destroy();scope:Destroy()
 end
 function api.Resume()
  local wanted=session.YinBountyResume==true or(uiPrefs.Enabled and engine.Settings.ResumeAfterHop)
  session.YinBountyResume=nil;if not wanted then return end
  scope.Task.spawn(function()
   for _=1,100 do if destroyed then return end
    local c=player.Character;local h=c and c:FindFirstChildOfClass('Humanoid');local root=c and c:FindFirstChild('HumanoidRootPart')
    if h and h.Health>0 and root then local ok,why=pcall(api.Set,'Enabled',true);if not ok and notifying then notifying(why)end;return end
    scope.Task.wait(.2)
   end
   if notifying then notifying('Auto start is waiting for a spawned character. Enable bounty when ready.')end
  end)
 end
 if options.Recovery then options.Recovery.OnRecover=function()api.Action('skip')end end
 if options.Pain then options.Pain.Stop()end
 if options.Performance then options.Performance.SetFFlags1(uiPrefs.GraphicsPreset);options.Performance.SetLowEffects(uiPrefs.LowEffects)end
 if options.Tracer then options.Tracer.SetEnabled(uiPrefs.TargetTracer)end
 if options.NoShake then options.NoShake.SetEnabled(uiPrefs.NoCameraShake)end
 if options.Protection then options.Protection.Configure({AntiLava=uiPrefs.AntiLava,WalkOnWater=uiPrefs.WalkOnWater})end
 if options.ESP then options.ESP.SetEnabled(engine.Settings.ESPEnabled==true)end
 return api
end
]=====],
["UI"]=[=====[
 
return function(scope,adapter,asset,options)
 options=options or{};local locale=options.I18n;local bindings={}
 local function t(s)return locale and locale.T(s)or s end
 local function message(s)return locale and locale.Message(s)or tostring(s)end
 local player=game:GetService('Players').LocalPlayer
 local input=game:GetService('UserInputService');local camera=workspace.CurrentCamera
 local C=Color3.fromRGB;local U=UDim2.fromOffset;local V=Vector2.new
 local api={Page='Main',Controls={},Pages={},Minimized=false,Destroyed=false,StartupPending=true,Options=options};local white=C(238,238,238);local muted=C(151,151,151)
 local gui=scope:New('ScreenGui',player:WaitForChild('PlayerGui'));gui.Name='YinAutoBounty';gui.IgnoreGuiInset=true;gui.ResetOnSpawn=false;gui.DisplayOrder=75;gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;api.Gui=gui
 local function new(kind,parent,props)local o=scope:New(kind,parent);for k,v in pairs(props or{})do o[k]=v end;return o end
 local function round(o,r)new('UICorner',o,{CornerRadius=UDim.new(0,r)})end
 local function border(o,alpha,thickness)return new('UIStroke',o,{Color=C(89,89,89),Thickness=thickness or 1.3,Transparency=alpha or .35,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})end
 local function tween(o,props,t)
  if api.Destroyed then return end
  local tw=scope.TweenService:Create(o,TweenInfo.new(t or .2,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),props);tw:Play();return tw
 end
 local function frame(parent,name,x,y,w,h,r,trans)
  local o=new('Frame',parent,{Name=name,Position=U(x,y),Size=U(w,h),BackgroundColor3=C(18,18,18),BackgroundTransparency=trans or .17,BorderSizePixel=0});if r then round(o,r)end;return o
 end
 local function surface(parent,name,x,y,w,h,r)
  local o=frame(parent,name,x,y,w,h,r,.12);border(o,.34)
  new('UIGradient',o,{Rotation=30,Color=ColorSequence.new({ColorSequenceKeypoint.new(0,C(230,230,230)),ColorSequenceKeypoint.new(1,C(130,130,130))})});return o
 end
 local function text(parent,name,value,x,y,w,h,size,bold,color)
  local o=new('TextLabel',parent,{Name=name,Text=name=='PlayerName'and value or t(value),Position=U(x,y),Size=U(w,h),BackgroundTransparency=1,BorderSizePixel=0,TextColor3=color or white,TextSize=size or 22,FontFace=Font.new('rbxasset://fonts/families/Roboto.json',bold and Enum.FontWeight.Medium or Enum.FontWeight.Regular),TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,TextTruncate=Enum.TextTruncate.AtEnd})
  if not({PlayerName=true,CollectedValue=true,RuntimeValue=true,PillStatus=true,Notice=true,Value=true,PageTitle=true,PageSubtitle=true,CollectedLabel=true})[name]then bindings[#bindings+1]={Object=o,Source=value}end
  return o
 end
 local function icon(parent,name,x,y,size,alpha)
  return new('ImageLabel',parent,{Name='Icon_'..name,Position=U(x,y),Size=U(size,size),BackgroundTransparency=1,Image=asset(name),ImageTransparency=alpha or 0,ScaleType=Enum.ScaleType.Fit})
 end
 local function button(parent,name,x,y,w,h,callback)
  local o=new('TextButton',parent,{Name=name,Position=U(x,y),Size=U(w,h),BackgroundTransparency=1,Text='',AutoButtonColor=false,BorderSizePixel=0})
  scope:Connect(o.Activated,function()if not api.Destroyed then callback()end end);return o
 end
 local function toast(message)
  if api.Destroyed then return end;api.ToastVersion=(api.ToastVersion or 0)+1;local v=api.ToastVersion
  api.LastNotice=tostring(message);api.Notice.Text=(locale and locale.Message(message)or tostring(message)):sub(1,160);api.Notice.Visible=true;tween(api.Notice,{TextTransparency=0},.14)
  scope.Task.delay(4,function()if not api.Destroyed and api.ToastVersion==v then tween(api.Notice,{TextTransparency=1},.2)end end)
 end
 api.Notify=toast
 local main=new('CanvasGroup',gui,{Name='YinWindow',Size=U(1426,756),Position=UDim2.fromScale(.5,.52),AnchorPoint=V(.5,.5),BackgroundColor3=C(7,7,7),BackgroundTransparency=.075,GroupTransparency=0,ClipsDescendants=true,BorderSizePixel=0});round(main,25);border(main,.45,1.4);api.Main=main
 local scale=new('UIScale',main,{Scale=1});api.Scale=scale
 new('UIGradient',main,{Rotation=22,Color=ColorSequence.new({ColorSequenceKeypoint.new(0,C(230,230,230)),ColorSequenceKeypoint.new(1,C(160,160,160))})})
 local sidebar=frame(main,'Sidebar',0,0,372,756,nil,1);local divider=frame(main,'SidebarDivider',371,0,1,756,nil,.6);divider.BackgroundColor3=C(57,57,57)
 local logo=icon(sidebar,'logo',42,34,78);local brand=text(sidebar,'Brand','Yin Auto Bounty',145,39,218,36,26,true);text(sidebar,'Byline','By Darling',145,77,218,27,21,false,muted)
 local profile=surface(sidebar,'Account',22,630,326,98,21);local avatar=icon(profile,'logo',20,16,66);round(avatar,33)
 local profileName=text(profile,'PlayerName',player.DisplayName,104,19,176,30,23,false);local profileSub=text(profile,'Membership','Player',104,51,176,24,19,false,muted);icon(profile,'chevron',281,37,22,.38)
 scope.Task.spawn(function()local ok,url=pcall(function()return game:GetService('Players'):GetUserThumbnailAsync(player.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)end);if ok and not api.Destroyed then avatar.Image=url end end)
 local mobileBrand=frame(main,'MobileBrand',0,0,400,74,nil,1);local mobileLogo=icon(mobileBrand,'logo',18,17,46);local mobileName=text(mobileBrand,'MobileTitle','Yin Auto Bounty',77,17,190,27,21,true);text(mobileBrand,'MobileByline','By Darling',77,44,190,20,14,false,muted)
 local header=frame(main,'Header',403,0,994,119,nil,1);local home=icon(header,'home',7,29,50,.05);local heading=text(header,'PageTitle','Main',79,25,360,46,36,true);local subtitle=text(header,'PageSubtitle','Auto Bounty • Fast • Reliable',79,72,420,30,22,false,muted)
 local searchBox=surface(header,'Search',549,27,318,68,22);local searchIcon=icon(searchBox,'search',21,19,29,.38)
 local search=new('TextBox',searchBox,{Name='SearchInput',Position=U(66,0),Size=U(232,68),BackgroundTransparency=1,Text='',PlaceholderText=t('Search...'),PlaceholderColor3=C(112,112,112),TextColor3=white,TextSize=22,FontFace=Font.new('rbxasset://fonts/families/Roboto.json'),TextXAlignment=Enum.TextXAlignment.Left,ClearTextOnFocus=false,TextTruncate=Enum.TextTruncate.AtEnd})
 local close,minimize
 close=button(header,'Close',952,36,44,44,function()api:Destroy()end);icon(close,'x',9,9,26,.1)
 minimize=button(header,'Minimize',888,36,44,44,function()api:SetMinimized(true)end);icon(minimize,'minus',8,8,28,.1)
 local body=new('ScrollingFrame',main,{Name='ContentScroll',Position=U(403,121),Size=U(994,611),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=U(0,611),ScrollingDirection=Enum.ScrollingDirection.Y,ScrollingEnabled=true,Active=true,ScrollBarThickness=2,ScrollBarImageColor3=C(100,100,100),ClipsDescendants=true});api.Body=body
 api.Notice=text(main,'Notice','',403,735,970,20,14,false,muted);api.Notice.TextTransparency=1
 local tabOrder={'Main','Misc','Player List','Server Browser','Settings'}
 local nav={};local mobileNav=new('ScrollingFrame',main,{Name='MobileNav',Position=U(16,78),Size=U(360,44),CanvasSize=U(0,44),ScrollingDirection=Enum.ScrollingDirection.X,ScrollingEnabled=true,Active=true,ScrollBarThickness=2,BackgroundTransparency=1,BorderSizePixel=0,ClipsDescendants=true})
 local pageInfo={['Server Browser']={'refresh','Servers ranked by bounty'},Main={'home','Auto Bounty • Fast • Reliable'},Misc={'misc','Combat and target controls'},Settings={'settings','Movement and saved preferences'},['Player List']={'info','Players in this server'}}
 for i,name in ipairs(tabOrder)do
  local b=button(sidebar,'Nav_'..name,22,158+(i-1)*76,326,74,function()api:SelectPage(name)end);round(b,19)
  local stroke=border(b,.9);local im=icon(b,({Main='crosshair',Misc='misc',Settings='settings',['Player List']='info',['Server Browser']='refresh'})[name],35,17,39,.5);local label=text(b,'TabTitle',name,111,15,200,44,25,false,muted)
  local bar=frame(b,'ActiveLine',1,11,2,52,1,0);bar.BackgroundColor3=white;bar.Visible=false
  local mb=button(mobileNav,'MobileNav_'..name,0,0,80,44,function()api:SelectPage(name)end);round(mb,13);local ml=text(mb,'Title',name,0,0,80,44,14,true,muted);ml.TextXAlignment=Enum.TextXAlignment.Center
  nav[name]={Button=b,Icon=im,Label=label,Line=bar,Border=stroke,Mobile=mb,MobileLabel=ml}
  scope:Connect(b.MouseEnter,function()if api.Page~=name then tween(b,{BackgroundTransparency=.8},.15)end end)
  scope:Connect(b.MouseLeave,function()if api.Page~=name then tween(b,{BackgroundTransparency=1},.15)end end)
 end
 local pages={};for name in pairs(pageInfo)do pages[name]=new('Frame',body,{Name=name,Size=U(994,611),BackgroundTransparency=1,Visible=name=='Main'});api.Pages[name]=pages[name]end
 local function makeSwitch(parent,key,x,y,w,h)
  local b=button(parent,'Toggle_'..key,x,y,w or 94,h or 58,function()
   local c=api.Controls[key];if c then c:Set(not c.Value)end
  end)
  local track=frame(b,'Track',3,7,(w or 94)-6,(h or 58)-14,30,.7);local outline=border(track,.27,2.3)
  local knob=frame(track,'Knob',5,5,(h or 58)-24,(h or 58)-24,30,.01);knob.BackgroundColor3=C(228,228,228);border(knob,.3,1)
  local c={Value=false,Button=b,Track=track,Knob=knob,Key=key}
  function c:Paint()
   local tw=track.Size.X.Offset;local kw=knob.Size.X.Offset
   tween(knob,{Position=U(self.Value and tw-kw-5 or 5,5)},.18)
   tween(track,{BackgroundColor3=self.Value and C(44,44,44)or C(10,10,10)},.18);outline.Transparency=self.Value and .17 or .37
  end
  function c:Set(value,silent)
   local previous=self.Value;self.Value=value==true;self:Paint()
   if not silent then local ok,why=pcall(adapter.Set,key,self.Value);if not ok then self.Value=previous;self:Paint();toast(why)end end
  end
  api.Controls[key]=c;return c
 end
 local hero=surface(pages.Main,'BountyHero',0,0,994,159,22);local heroIcon=surface(hero,'HeroIcon',26,28,106,106,27);icon(heroIcon,'crosshair',23,23,60)
 local heroTitle=text(hero,'HeroTitle','Auto Bounty',156,41,650,46,30,true);local heroSub=text(hero,'HeroSubtitle','Automatically find and collect bounties.',156,88,650,34,22,false,muted)
 local master=makeSwitch(hero,'Enabled',877,44,96,62)
 local collected=surface(pages.Main,'Collected',0,181,486,162,22);icon(collected,'chart',30,31,34,.3);local collectedLabel=text(collected,'CollectedLabel','Bounties Collected',97,31,330,38,22,false,muted)
 local total=text(collected,'CollectedValue','0',28,78,360,66,52,true)
 local bars={};for i,height in ipairs({25,41,56,72,89})do bars[i]=frame(collected,'ChartBar',329+(i-1)*24,137-height,16,height,3,.72-(i-1)*.055);bars[i].BackgroundColor3=C(92,92,92)end
 local runtime=surface(pages.Main,'Runtime',508,181,486,162,22);icon(runtime,'clock',29,31,35,.28);local runtimeLabel=text(runtime,'RuntimeLabel','Runtime',97,31,320,38,22,false,muted);local elapsed=text(runtime,'RuntimeValue','0m',28,78,330,66,52,true);local clockArt=icon(runtime,'clock',365,48,100,.82)
 local settings=surface(pages.Main,'AutoSettings',0,374,994,237,22);icon(settings,'zap',29,22,32,.28);local settingsTitle=text(settings,'SectionTitle','Auto Settings',85,19,700,42,25,true)
 local rows={}
 local function row(parent,page,key,label,description,y,symbol)
  local r=surface(parent,'Row_'..key,18,y,958,78,18);local title=text(r,'Label',label,symbol and 79 or 24,9,700,29,20,false)
  local desc=text(r,'Description',description,symbol and 79 or 24,39,720,26,18,false,muted)
  if symbol then icon(r,symbol,26,24,29,.28)end
  local sw=makeSwitch(r,key,869,11,76,54)
  local item={Root=r,Title=title,Description=desc,Switch=sw,Symbol=symbol,Key=key,Page=page,SourceLabel=label,SourceDescription=description,Text=(t(label)..' '..t(description)):lower()};rows[#rows+1]=item;return item
 end
 local resume=row(settings,'Main','ResumeAfterHop','Auto Bounty','Resume automatically after server changes.',68)
 local hop=row(settings,'Main','AutoServerHop','Server Hop','Find a fresh server when targets run out.',150,'refresh')
 local misc=pages.Misc;local miscRows={}
 for i,entry in ipairs({{'GraphicsPreset','Graphics Preset','Reduce scenery detail and request supported FFlags.'},{'LowEffects','Low Effects','Reduce ambient particles and lighting effects.'},{'AutoInstinct','Auto Ken','Enable observation while hunting.'},{'AutoBuso','Auto Haki','Maintain armament during combat.'},{'AutoV3','Auto V3','Use the race skill during combat.'},{'AutoV4','Auto V4','Transform when charge is ready.'},{'KitOneShot','Kitsune One Shot','Use the optional original combo.'},{'ESPEnabled','Player ESP','Show players, health and distance.'},{'AntiSeat','Anti Seat','Avoid seats while hunting.'},{'BoatEnabled','Boat Extraction','Use boats for safe-zone targets.'},{'AntiLava','Anti Lava','Local lava contact and surface protection.'},{'WalkOnWater','Walk on Water','Local support above the water surface.'},{'NoCameraShake','No Camera Shake','Suppress native shake and camera offsets.'},{'TargetTracer','Target Tracer','White line to the current selected target.'}})do miscRows[#miscRows+1]=row(misc,'Misc',entry[1],entry[2],entry[3],86+(i-1)*90);miscRows[#miscRows].Root.Position=U(0,86+(i-1)*90)end
 local function action(parent,name,x,y,w,callback)
  local b=surface(parent,'Action_'..name,x,y,w,54,15);local hit=button(b,'Button_'..name,0,0,w,54,function()local ok,why=pcall(callback);if not ok then toast(why)end end);local l=text(hit,'Title',name,16,0,w-32,54,19,true);l.TextXAlignment=Enum.TextXAlignment.Center;return b
 end
 local skip=action(misc,'Skip Target',0,1356,480,function()adapter.Action('skip')end);local changeServer=action(misc,'Hop Server',500,1356,494,function()adapter.Action('hop')end)
 local prefRows={};local settingsPage=pages.Settings
 local language=surface(misc,'Language',0,0,994,72,18);text(language,'Title','Language',24,0,650,72,22,false)
 local languageValue=text(language,'Value','English',700,0,262,72,21,true);languageValue.TextXAlignment=Enum.TextXAlignment.Right
 button(language,'ChangeLanguage',0,0,994,72,function()
  if not locale then return end
  local nextIndex=1;for i,item in ipairs(locale.Languages)do if item.Code==locale.Code then nextIndex=i%#locale.Languages+1;break end end
  local ok,why=pcall(adapter.Set,'Language',locale.Languages[nextIndex].Code);if not ok then toast(why)end;api:Sync()
 end)
 local team=surface(settingsPage,'Team',0,0,994,72,18);text(team,'Title','Join Team',24,0,650,72,22,false)
 local teamValue=text(team,'Value','Pirates',700,0,262,72,21,true);teamValue.TextXAlignment=Enum.TextXAlignment.Right
 button(team,'ChangeTeam',0,0,994,72,function()local v=adapter.Snapshot().Team=='Pirates'and'Marines'or'Pirates';local ok,why=pcall(adapter.Set,'Team',v);if ok then teamValue.Text=t(v)else toast(why)end end)
 local boatChoice=surface(settingsPage,'BoatChoice',0,86,994,72,18);text(boatChoice,'Title','Boat Type',24,0,650,72,22,false)
 local boatValue=text(boatChoice,'Value','Dinghy',700,0,262,72,21,true);boatValue.TextXAlignment=Enum.TextXAlignment.Right
 button(boatChoice,'ChangeBoat',0,0,994,72,function()local v=boatValue.Text=='Dinghy'and'Miracle'or'Dinghy';local ok,why=pcall(adapter.Set,'BoatType',v);if ok then boatValue.Text=v else toast(why)end end)
 local function slider(key,label,min,max,step,y)
  local r=surface(settingsPage,'Setting_'..key,0,y,994,98,18);text(r,'Label',label,24,10,720,32,21,false);local val=text(r,'Value','0',760,10,210,32,20,true);val.TextXAlignment=Enum.TextXAlignment.Right
  local track=frame(r,'Track',26,66,942,12,6,.4);track.BackgroundColor3=C(90,90,90);local fill=frame(track,'Fill',0,0,0,12,6,.1);fill.BackgroundColor3=white
  local thumb=frame(track,'Thumb',0,-7,26,26,13,0);thumb.BackgroundColor3=white
  local hit=button(r,'Slider_'..key,24,48,946,42,function()end);hit:SetAttribute('YinSlider',key)
  local item={Root=r,Track=track,Fill=fill,Thumb=thumb,Value=0,Label=val,Key=key,Min=min,Max=max,Step=step}
  function item:Set(n,silent)
   self.Value=math.clamp(math.floor((tonumber(n)or min)/step+.5)*step,min,max);val.Text=tostring(self.Value)
   local ratio=(self.Value-min)/(max-min);fill.Size=UDim2.new(ratio,0,0,track.Size.Y.Offset);thumb.Position=UDim2.new(ratio,-thumb.Size.X.Offset/2,0,-(thumb.Size.Y.Offset-track.Size.Y.Offset)/2)
   if not silent then local ok,why=pcall(adapter.Set,key,self.Value);if not ok then toast(why)end end
  end
  function item:Ratio(ratio)self:Set(min+math.clamp(ratio,0,1)*(max-min))end
  scope:Connect(hit.InputBegan,function(event)if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then api.DragSlider=item;local p=event.Position;item:Ratio((p.X-hit.AbsolutePosition.X)/math.max(1,hit.AbsoluteSize.X))end end)
  item.Hit=hit;prefRows[#prefRows+1]=item;api.Controls[key]=item;return item
 end
 for i,s in ipairs({{'TweenSpeed','Travel Speed',50,700,5},{'MinLevel','Minimum Target Level',1,2800,1},{'MinBounty','Minimum Bounty',0,30000000,100000},{'RetreatAtHP','Retreat Health',100,15000,100},{'ReturnAtHP','Return Health',200,15000,100}})do slider(s[1],s[2],s[3],s[4],s[5],172+(i-1)*110)end
 local save=action(settingsPage,'Save Settings',0,740,994,function()adapter.Action('save');toast('Settings saved on this device.')end)
 local playerListHeight=90
 local playerList
 if options.PlayerListFactory then
  playerList=options.PlayerListFactory(scope,pages['Player List'],asset,locale,function(height)
   playerListHeight=height
   if api.Page=='Player List' then pages['Player List'].Size=U(api.Body.Size.X.Offset,height);api.Body.CanvasSize=U(0,height)end
  end)
 end
 api.PlayerList=playerList
 local serverHeight=190
 local serverUI
 if options.ServerBrowserFactory then serverUI=options.ServerBrowserFactory(scope,pages['Server Browser'],options.Servers,adapter,locale,function(height)serverHeight=height;if api.Page=='Server Browser'then pages['Server Browser'].Size=U(api.Body.Size.X.Offset,height);api.Body.CanvasSize=U(0,height)end end)end
 api.ServerBrowser=serverUI
 local pill=new('CanvasGroup',gui,{Name='StatusPill',Size=U(284,42),BackgroundColor3=C(12,12,12),BackgroundTransparency=.06,BorderSizePixel=0,Visible=false,GroupTransparency=0});round(pill,21);border(pill,.34);local pillScale=new('UIScale',pill,{Scale=1});pill.AnchorPoint=V(.5,0);pill.Position=UDim2.new(.5,0,0,18);pill.ZIndex=90;icon(pill,'logo',8,7,28);text(pill,'PillBrand','Yin Hub',44,0,74,42,14,true)
 local dot=frame(pill,'StatusDot',123,17,7,7,4,0);dot.BackgroundColor3=C(197,197,197);local pillText=text(pill,'PillStatus','Ready • 0m',140,0,133,42,13,false,muted)
 button(pill,'Restore or minimize',0,0,284,42,function()api:SetMinimized(not api.Minimized)end);api.Pill=pill
 function api:SetMinimized(value)
  if self.Destroyed or self.Minimized==(value==true)then return end;self.Minimized=value==true;self.Motion=(self.Motion or 0)+1;local version=self.Motion
  self.StartupPending=false;self.IntroVersion=(self.IntroVersion or 0)+1
  if self.Intro then self.Intro.Visible=false end
  if playerList then playerList.SetActive(not self.Minimized and self.Page=='Player List')end
  if serverUI then serverUI.SetActive(not self.Minimized and self.Page=='Server Browser')end
  pill.Visible=self.Minimized
  if self.Minimized then pill.GroupTransparency=1;pillScale.Scale=.94;tween(pill,{GroupTransparency=0},.22);tween(pillScale,{Scale=1},.28); tween(main,{GroupTransparency=1},.18);tween(main,{Position=self.Center+UDim2.fromOffset(0,-10)},.2);scope.Task.delay(.2,function()if not self.Destroyed and version==self.Motion then main.Visible=false end end)
  else self.Dragged=false;main.Position=self.Center+UDim2.fromOffset(0,10);main.Visible=true;main.GroupTransparency=1;scale.Scale=self.BaseScale;tween(main,{GroupTransparency=0,Position=self.Center},.25)end
 end
 function api:Sync()
  local snapshot=adapter.Snapshot()
  if locale and self.Language~=locale.Code then
   self.Language=locale.Code
   for _,binding in ipairs(bindings)do binding.Object.Text=t(binding.Source)end
   for _,r in ipairs(rows)do r.Text=(t(r.SourceLabel)..' '..t(r.SourceDescription)):lower()end
   search.PlaceholderText=t('Search...');heading.Text=t(self.Page);subtitle.Text=t(pageInfo[self.Page][2])
   if self.LastNotice then self.Notice.Text=message(self.LastNotice):sub(1,160)end
   if self.Layout then self:Layout()end
  end
  if locale then for _,item in ipairs(locale.Languages)do if item.Code==locale.Code then languageValue.Text=item.Name;break end end end
  for key,c in pairs(self.Controls)do local v=snapshot[key];if v~=nil and c.Value~=v then c:Set(v,true)end end
  teamValue.Text=t(snapshot.Team or'Pirates');boatValue.Text=snapshot.BoatType or'Dinghy'
  total.Text=tostring(snapshot.Collected or 0);elapsed.Text=snapshot.Runtime or'0m';pillText.Text=message(snapshot.Phase or'Ready')..' • '..(snapshot.Runtime or'0m')
  dot.BackgroundColor3=snapshot.Enabled and C(225,225,225)or C(111,111,111)
 end
 local function visibleRows()
  local query=search.Text:lower();for _,r in ipairs(rows)do r.Root.Visible=query==''or r.Text:find(query,1,true)~=nil end
 end
 function api:SelectPage(name)
  if not pages[name]then return end;self.Page=name;if serverUI then serverUI.SetActive(name=='Server Browser'and not self.Minimized)end;if playerList then playerList.SetActive(name=='Player List'and not self.Minimized)end;body.CanvasPosition=V(0,0)
  for page,p in pairs(pages)do p.Visible=page==name end
  for page,n in pairs(nav)do local active=page==name;n.Button.BackgroundColor3=C(40,40,40);n.Button.BackgroundTransparency=active and .24 or 1;n.Border.Transparency=active and .7 or 1;n.Label.TextColor3=active and white or muted;n.Icon.ImageTransparency=active and .03 or .5;n.Line.Visible=active;n.Mobile.BackgroundColor3=C(45,45,45);n.Mobile.BackgroundTransparency=active and .2 or 1;n.MobileLabel.TextColor3=active and white or muted end
  heading.Text=t(name);subtitle.Text=t(pageInfo[name][2]);home.Image=asset(pageInfo[name][1]);if self.Layout then self:Layout()end
  scope.Task.defer(function()if not self.Destroyed and self.Page==name then body.CanvasPosition=V(0,0)end end)
  local p=pages[name];p.Position=U(0,7);tween(p,{Position=U(0,0)},.19);visibleRows()
 end
 scope:Connect(search:GetPropertyChangedSignal('Text'),function()
  local q=search.Text:lower();if q~=''then for _,r in ipairs(rows)do if r.Text:find(q,1,true)then if api.Page~=r.Page then api:SelectPage(r.Page)end;break end end end;visibleRows()
 end)
 scope:Connect(search.Focused,function()tween(searchBox,{BackgroundTransparency=0},.15)end);scope:Connect(search.FocusLost,function()tween(searchBox,{BackgroundTransparency=.12},.15)end)
 function api:Layout()
  local vp=camera.ViewportSize;local touch=input.TouchEnabled==true;local landscape=touch and vp.X>vp.Y*1.2 and vp.Y<650;local mobile=(vp.X<760 or(touch and vp.X<1100))and not landscape;self.Mobile=mobile;self.Landscape=landscape
  local width,height=landscape and 860 or 980,landscape and 540 or 756;self.BaseScale=math.min(vp.X*.77/1246,vp.Y*.84/756,1)
  if mobile then width=math.min(340,vp.X-48);height=math.min(800,vp.Y-32);self.BaseScale=1 end
  local center=mobile and UDim2.fromScale(.5,.5)or UDim2.new(.5,12,.52,0)
  if landscape then local top=54;local available=math.max(220,vp.Y-top-12);self.BaseScale=math.min(vp.X*.9/width,available*.96/height,1);center=UDim2.fromOffset(vp.X/2,top+available/2)end
  self.Center=center
  main.Size=U(width,height);if not self.Dragged then main.Position=center end;scale.Scale=self.BaseScale;sidebar.Visible=not mobile;divider.Visible=not mobile;mobileBrand.Visible=mobile;mobileNav.Visible=mobile
  sidebar.Size=U(landscape and 200 or 260,height);divider.Position=U(landscape and 199 or 259,0);divider.Size=U(1,height)
  logo.Position=U(landscape and 18 or 22,34);logo.Size=U(landscape and 42 or 54,landscape and 42 or 54)
  brand.Position=U(landscape and 68 or 92,landscape and 34 or 39);brand.Size=U(landscape and 126 or 160,36);brand.TextSize=landscape and 16 or 20
  local byline=sidebar:FindFirstChild('Byline');byline.Position=U(landscape and 68 or 92,landscape and 68 or 77);byline.TextSize=landscape and 16 or 18
  profile.Position=U(22,height-(landscape and 104 or 126));profile.Size=U(landscape and 156 or 216,landscape and 82 or 98)
  avatar.Size=U(landscape and 42 or 54,landscape and 42 or 54);avatar.Position=U(landscape and 12 or 20,16)
  profileName.Position=U(landscape and 64 or 84,landscape and 12 or 19);profileName.Size=U(landscape and 82 or 120,30);profileName.TextSize=landscape and 17 or 20
  profileSub.Position=U(landscape and 64 or 84,landscape and 43 or 51);profileSub.Size=U(landscape and 82 or 120,24);profileSub.TextSize=landscape and 17 or 19;profile:FindFirstChild('Icon_chevron').Visible=false
  for i,name in ipairs(tabOrder)do local n=nav[name];n.Button.Position=U(22,(landscape and 130 or 158)+(i-1)*(landscape and 50 or 76));n.Button.Size=U(landscape and 156 or 216,landscape and 46 or 74);n.Icon.Position=U(landscape and 14 or 25,landscape and 7 or 17);n.Icon.Size=U(landscape and 32 or 39,landscape and 32 or 39);n.Label.Position=U(landscape and 56 or 73,landscape and 1 or 15);n.Label.Size=U(landscape and 94 or 134,44);n.Label.TextSize=landscape and 16 or 19;n.Line.Size=U(2,landscape and 30 or 52)end
  local cw=mobile and width-32 or(landscape and 610 or 664);local ox=mobile and 16 or(landscape and 226 or 290);local by=mobile and 234 or(landscape and 98 or 121);local bh=height-by-(mobile and 14 or 24)
  header.Position=U(mobile and 0 or ox,mobile and 128 or 0);header.Size=U(mobile and width or cw,mobile and 96 or(landscape and 95 or 119))
  heading.Position=U(mobile and 59 or(landscape and 53 or 62),mobile and 1 or(landscape and 12 or 25));heading.Size=U(mobile and width-85 or 220,46);heading.TextSize=mobile and 25 or(landscape and 26 or 28);subtitle.Visible=not mobile;subtitle.Position=U(landscape and 53 or 62,landscape and 52 or 72);subtitle.TextSize=landscape and 16 or 18;subtitle.Size=U(landscape and 190 or math.min(240,cw-440),30)
  home.Position=U(mobile and 20 or 7,mobile and 7 or(landscape and 17 or 29));home.Size=U(mobile and 27 or(landscape and 38 or 50),mobile and 27 or(landscape and 38 or 50))
  close.Parent=mobile and mobileBrand or header;minimize.Parent=mobile and mobileBrand or header
  close.Position=U(mobile and width-49 or cw-42,mobile and 17 or(landscape and 25 or 36));minimize.Position=U(mobile and width-91 or cw-106,mobile and 17 or(landscape and 25 or 36));close.Size=U(38,44);minimize.Size=U(38,44)
  mobileBrand.Size=U(width,74);mobileName.TextSize=width<300 and 14 or(width<340 and 17 or 21);mobileName.Size=U(width-176,27)
  mobileNav.Size=U(width-32,44);for i,name in ipairs(tabOrder)do local n=nav[name];local nw=math.max(92,(width-32-24)/5);n.Mobile.Position=U((i-1)*(nw+6),0);n.Mobile.Size=U(nw,44);n.MobileLabel.Size=U(nw,44);n.MobileLabel.TextSize=mobile and 12 or 14 end;mobileNav.CanvasSize=U(#tabOrder*98-6,44)
  searchBox.Position=U(mobile and 16 or(landscape and cw-365 or cw-375),mobile and 48 or(landscape and 20 or 27));searchBox.Size=U(mobile and cw or(landscape and 245 or 264),mobile and 48 or(landscape and 58 or 68));search.Position=U(mobile and 50 or 66,0);search.Size=U(mobile and cw-66 or(landscape and 169 or 188),mobile and 48 or(landscape and 58 or 68));search.TextSize=mobile and 17 or 22;searchIcon.Position=U(mobile and 15 or 21,mobile and 12 or(landscape and 14 or 19));searchIcon.Size=U(mobile and 24 or 29,mobile and 24 or 29)
  body.Position=U(ox,by);body.Size=U(cw,bh);for name,p in pairs(pages)do p.Size=U(cw,({Main=mobile and 583 or(landscape and 519 or 611),Misc=1426,Settings=810,['Player List']=playerListHeight,['Server Browser']=serverHeight})[name])end
  hero.Size=U(cw,mobile and 156 or(landscape and 125 or 159));heroIcon.Position=U(mobile and 16 or 26,mobile and 19 or 28);heroIcon.Size=U(mobile and 64 or 106,mobile and 64 or 106);local hi=heroIcon:FindFirstChild('Icon_crosshair');hi.Position=U(mobile and 12 or 23,mobile and 12 or 23);hi.Size=U(mobile and 40 or 60,mobile and 40 or 60)
  heroTitle.Position=U(mobile and 96 or 156,mobile and 17 or 41);heroTitle.Size=U(mobile and cw-112 or cw-270,42);heroTitle.TextSize=mobile and(cw<270 and 20 or 23)or 30
  heroSub.Position=U(mobile and 96 or 156,mobile and 54 or 88);heroSub.Size=U(mobile and cw-113 or cw-270,mobile and 36 or 34);heroSub.TextSize=mobile and 12 or 22;heroSub.TextWrapped=mobile
  master.Button.Position=U(mobile and cw-104 or cw-117,mobile and 93 or(landscape and 32 or 44))
  if landscape then
   heroIcon.Position=U(18,22);heroIcon.Size=U(80,80);hi.Position=U(16,16);hi.Size=U(48,48)
   heroTitle.Position=U(122,18);heroTitle.Size=U(cw-250,40);heroTitle.TextSize=28
   heroSub.Position=U(122,62);heroSub.Size=U(cw-245,34);heroSub.TextSize=20
  end
  local sw=(cw-(mobile and 12 or 22))/2;local sy=mobile and 171 or(landscape and 140 or 181)
  collected.Position=U(0,sy);runtime.Position=U(sw+(mobile and 12 or 22),sy);collected.Size=U(sw,mobile and 132 or(landscape and 125 or 162));runtime.Size=collected.Size
  collectedLabel.Text=t(mobile and'Collected'or'Bounties Collected');collectedLabel.Position=U(mobile and 42 or 97,mobile and 18 or 31);runtimeLabel.Position=collectedLabel.Position;collectedLabel.TextSize=mobile and(sw<150 and 12 or 15)or 22;runtimeLabel.TextSize=collectedLabel.TextSize;collectedLabel.Size=U(sw-(mobile and 52 or 65),32);runtimeLabel.Size=collectedLabel.Size
  for _,card in ipairs({collected,runtime})do for _,i in ipairs(card:GetChildren())do if i:IsA('ImageLabel')then if i~=clockArt then i.Position=U(mobile and 18 or 30,mobile and 21 or 31);i.Size=U(mobile and 24 or 34,mobile and 24 or 34)end end end end
  total.Position=U(mobile and 19 or 28,mobile and 62 or 78);elapsed.Position=total.Position;total.TextSize=mobile and(sw<150 and 26 or 36)or 52;elapsed.TextSize=total.TextSize;total.Size=U(sw-35,56);elapsed.Size=total.Size
  clockArt.Position=U(sw-(mobile and 60 or 121),mobile and 65 or 48);clockArt.Size=U(mobile and 48 or 100,mobile and 48 or 100)
  for i,b in ipairs(bars)do local hh=mobile and 10+i*7 or({25,41,56,72,89})[i];b.Size=U(mobile and 7 or 16,hh);b.Position=U(sw-(mobile and 65 or 157)+(i-1)*(mobile and 10 or 24),(mobile and 110 or 137)-hh)end
  if landscape then
   total.Position=U(28,61);elapsed.Position=total.Position;total.TextSize=42;elapsed.TextSize=42
   clockArt.Position=U(sw-101,30);clockArt.Size=U(80,80)
   for i,b in ipairs(bars)do local hh=12+i*10;b.Size=U(12,hh);b.Position=U(sw-120+(i-1)*18,110-hh)end
  end
  settings.Position=U(0,mobile and 319 or(landscape and 282 or 374));settings.Size=U(cw,mobile and 264 or 237);settingsTitle.Position=U(mobile and 64 or 85,19);settingsTitle.TextSize=mobile and 22 or 25
  for _,r in ipairs(rows)do
   local y=r.Root.Position.Y.Offset
   if r.Page=='Main'then y=r.Key=='ResumeAfterHop'and 68 or(mobile and 162 or 150);r.Root.Position=U(mobile and 12 or 18,y);r.Root.Size=U(cw-(mobile and 24 or 36),mobile and 88 or 78)
   else r.Root.Size=U(cw,mobile and 88 or 78)end
   local rw=r.Root.Size.X.Offset;local tx=r.Symbol and(mobile and 52 or 79)or(mobile and 15 or 24)
   r.Title.Position=U(tx,mobile and 5 or 9);r.Title.Size=U(math.max(75,rw-tx-90),mobile and 32 or 29);r.Title.TextSize=mobile and 15 or 20;r.Title.TextWrapped=mobile
   r.Description.Position=U(tx,38);r.Description.Size=U(math.max(75,rw-tx-90),mobile and 42 or 26);r.Description.TextWrapped=mobile;r.Description.TextSize=mobile and 13 or 18
   if r.Symbol then local im=r.Root:FindFirstChild('Icon_'..r.Symbol);im.Position=U(mobile and 14 or 26,mobile and 27 or 24);im.Size=U(mobile and 25 or 29,mobile and 25 or 29)end
   r.Switch.Button.Position=U(rw-88,mobile and 16 or 11)
  end
  language.Size=U(cw,72);languageValue.Position=U(cw-180,0);languageValue.Size=U(156,72);languageValue.TextSize=mobile and 17 or 21;language:FindFirstChild('ChangeLanguage').Size=U(cw,72);language:FindFirstChild('Title').Size=U(cw-200,72)
  team:FindFirstChild('Title').Size=U(cw-175,72)
  team.Size=U(cw,72);teamValue.Position=U(cw-142,0);teamValue.Size=U(116,72);team:FindFirstChild('ChangeTeam').Size=U(cw,72)
  boatChoice.Size=U(cw,72);boatValue.Position=U(cw-142,0);boatValue.Size=U(116,72);boatChoice:FindFirstChild('ChangeBoat').Size=U(cw,72);boatChoice:FindFirstChild('Title').Size=U(cw-175,72)
  for _,r in ipairs(prefRows)do r.Root.Size=U(cw,98);r.Label.Position=U(cw-134,10);r.Label.Size=U(110,32);r.Root:FindFirstChild('Label').Size=U(cw-155,32);r.Root:FindFirstChild('Label').TextSize=mobile and 15 or 21;r.Root:FindFirstChild('Label').TextWrapped=mobile;r.Track.Size=U(cw-52,self.Landscape and 24 or 12);r.Fill.Size=UDim2.new(r.Fill.Size.X.Scale,0,0,r.Track.Size.Y.Offset);r.Thumb.Size=U(self.Landscape and 40 or 26,self.Landscape and 40 or 26);r.Thumb.Position=UDim2.new(r.Thumb.Position.X.Scale,-r.Thumb.Size.X.Offset/2,0,-(r.Thumb.Size.Y.Offset-r.Track.Size.Y.Offset)/2);r.Hit.Position=U(24,self.Landscape and 0 or 48);r.Hit.Size=U(cw-48,self.Landscape and 98 or 48)end
  skip.Position=U(0,1356);skip.Size=U((cw-12)/2,54);changeServer.Position=U((cw+12)/2,1356);changeServer.Size=skip.Size
  for _,b in ipairs({skip,changeServer,save})do local hit=b:FindFirstChildWhichIsA('TextButton');hit.Size=UDim2.fromScale(1,1);local title=hit:FindFirstChild('Title');title.Size=UDim2.new(1,-32,1,0)end;save.Size=U(cw,54)
  if playerList then playerList.Layout(cw)end
  if serverUI then serverUI.Layout(cw)end
  local heights={Main=mobile and 583 or(landscape and 519 or 611),Misc=1426,Settings=810,['Player List']=playerListHeight,['Server Browser']=serverHeight};body.CanvasSize=U(0,heights[self.Page])
  api.Notice.Position=U(ox,height-23);api.Notice.Size=U(cw,20)
  pill.Position=UDim2.new(.5,0,0,(mobile and vp.X<600)and 80 or 18);pill.Size=U(math.min(284,vp.X-32),42);pill.Visible=self.Minimized
 end
 local drag
 local function beginDrag(event)
  if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then drag={Start=V(event.Position.X,event.Position.Y),Position=main.Position}end
 end
 scope:Connect(heading.InputBegan,beginDrag);scope:Connect(brand.InputBegan,beginDrag);scope:Connect(mobileName.InputBegan,beginDrag)
 scope:Connect(input.InputChanged,function(event)
  if api.DragSlider and(event.UserInputType==Enum.UserInputType.MouseMovement or event.UserInputType==Enum.UserInputType.Touch)then local h=api.DragSlider.Hit;api.DragSlider:Ratio((event.Position.X-h.AbsolutePosition.X)/math.max(1,h.AbsoluteSize.X))
  elseif drag and(event.UserInputType==Enum.UserInputType.MouseMovement or event.UserInputType==Enum.UserInputType.Touch)then api.Dragged=true;local delta=V(event.Position.X,event.Position.Y)-drag.Start;local vp=camera.ViewportSize;main.Position=UDim2.fromOffset(math.clamp(drag.Position.X.Scale*vp.X+drag.Position.X.Offset+delta.X,main.Size.X.Offset*api.BaseScale/2,vp.X-main.Size.X.Offset*api.BaseScale/2),math.clamp(drag.Position.Y.Scale*vp.Y+drag.Position.Y.Offset+delta.Y,main.Size.Y.Offset*api.BaseScale/2,vp.Y-main.Size.Y.Offset*api.BaseScale/2))end
 end)
 scope:Connect(input.InputEnded,function(event)if event.UserInputType==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.Touch then drag=nil;api.DragSlider=nil end end)
 scope:Connect(camera:GetPropertyChangedSignal('ViewportSize'),function()api:Layout()end)
 function api:Destroy()if self.Destroyed then return end;self.Destroyed=true;pcall(adapter.Action,'close');scope:Destroy()end
 local intro=new('CanvasGroup',gui,{Name='StartupLogo',Size=U(230,132),Position=UDim2.fromScale(.5,.5),AnchorPoint=V(.5,.5),BackgroundColor3=C(9,9,9),BackgroundTransparency=.03,GroupTransparency=1,BorderSizePixel=0});round(intro,24);border(intro,.5)
 local introScale=new('UIScale',intro,{Scale=.94});icon(intro,'logo',89,16,52);local introTitle=text(intro,'IntroTitle','Yin Auto Bounty',12,78,206,27,20,true);introTitle.TextXAlignment=Enum.TextXAlignment.Center
 local introAuthor=text(intro,'IntroAuthor','By Darling',12,107,206,18,12,false,muted);introAuthor.TextXAlignment=Enum.TextXAlignment.Center;api.Intro=intro
 api:Layout();api:SelectPage('Main');api:Sync();main.Visible=false;pill.Visible=false
 tween(intro,{GroupTransparency=0},.2);tween(introScale,{Scale=1},.36)
 scope.Task.delay(.55,function()if api.Destroyed or not api.StartupPending then return end;tween(intro,{GroupTransparency=1},.18)end)
 scope.Task.delay(.75,function()
  if api.Destroyed or not api.StartupPending then return end
  intro.Visible=false;main.Visible=true;main.GroupTransparency=1;scale.Scale=api.BaseScale;main.Position=api.Center+UDim2.fromOffset(0,10);tween(main,{GroupTransparency=0,Position=api.Center},.28)
  scope.Task.delay(1.78,function()if not api.Destroyed and api.StartupPending and not api.Minimized then api:SetMinimized(true)end end)
 end)
 if locale then local unsubscribe=locale.OnChanged(function()if not api.Destroyed then api:Sync()end end);scope.Hooks[#scope.Hooks+1]=unsubscribe end
 local function update()if api.Destroyed then return end;api:Sync();scope.Task.delay(1,update)end;scope.Task.delay(1,update)
 scope.Hooks[#scope.Hooks+1]=function()api.Destroyed=true end
 return api
end
]=====],
["ESP"]=[=====[
 
return function(scope,getTarget)
 local players=game:GetService('Players');local own=players.LocalPlayer;local run=game:GetService('RunService')
 local api={Enabled=false,Entries={},Range=0};local links={};local updateLink
 local function disconnect()
  for _,link in ipairs(links)do link:Disconnect()end;table.clear(links)
  if updateLink then updateLink:Disconnect();updateLink=nil end
 end
 local function remove(who)
  local item=api.Entries[who];if not item then return end
  if item.Highlight then item.Highlight:Destroy()end;if item.Gui then item.Gui:Destroy()end;api.Entries[who]=nil
 end
 local function root(char)return char and(char:FindFirstChild('HumanoidRootPart')or char:FindFirstChild('UpperTorso')or char:FindFirstChild('Torso')or char:FindFirstChild('Head')or char.PrimaryPart)end
 local function refresh()
  if not api.Enabled then return end
  local ownRoot=root(own.Character);local target=getTarget and getTarget()
  for _,who in ipairs(players:GetPlayers())do if who~=own then
   local char=who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid');local part=root(char);local entry=api.Entries[who]
   if entry and(entry.Character~=char or not char or not part or not hum or hum.Health<=0)then remove(who);entry=nil end
   if char and part and hum and hum.Health>0 then
    if not entry then
     local hl=scope:New('Highlight',char);hl.Name='YinPlayerOutline';hl.Adornee=char;hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop;hl.FillColor=Color3.fromRGB(255,255,255);hl.FillTransparency=.95;hl.OutlineColor=Color3.fromRGB(230,230,230);hl.OutlineTransparency=.12
     local gui=scope:New('BillboardGui',own:WaitForChild('PlayerGui'));gui.Name='YinPlayerLabel';gui.AlwaysOnTop=true;gui.LightInfluence=0;gui.Size=UDim2.fromOffset(190,48);gui.StudsOffsetWorldSpace=Vector3.new(0,3.2,0);gui.MaxDistance=1000000
     local label=scope:New('TextLabel',gui);label.Name='PlayerInfo';label.BackgroundTransparency=1;label.Size=UDim2.fromScale(1,1);label.TextSize=13;label.Font=Enum.Font.GothamMedium;label.TextColor3=Color3.new(1,1,1);label.TextStrokeTransparency=.35;label.TextWrapped=true
     entry={Character=char,Highlight=hl,Gui=gui,Label=label};api.Entries[who]=entry
    end
    local distance=ownRoot and(part.Position-ownRoot.Position).Magnitude or 0;local visible=api.Range<=0 or distance<=api.Range
    entry.Gui.Adornee=char:FindFirstChild('Head')or part;entry.Gui.Enabled=visible;entry.Highlight.Enabled=visible
    local selected=target==who;entry.Highlight.OutlineTransparency=selected and 0 or .2;entry.Highlight.FillTransparency=selected and .87 or .96
    entry.Label.Text=(selected and'› 'or'')..(who.DisplayName or who.Name)..'\n'..math.floor(hum.Health)..' HP · '..math.floor(distance)..' studs'
   end
  end end
 end
 function api.SetEnabled(value)
  api.Enabled=value==true;disconnect()
  for who in pairs(api.Entries)do remove(who)end
  if not api.Enabled then return end
  links[#links+1]=scope:Connect(players.PlayerRemoving,remove)
  links[#links+1]=scope:Connect(players.PlayerAdded,function()refresh()end)
  local elapsed=0;updateLink=scope:Connect(run.Heartbeat,function(dt)elapsed+=dt;if elapsed<.25 then return end;elapsed=0;refresh()end)
  refresh()
 end
 function api.Destroy()api.SetEnabled(false)end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["Tracer"]=[=====[
 
return function(scope,getTarget)
 local run=game:GetService('RunService');local player=game:GetService('Players').LocalPlayer
 local api={Enabled=false};local polling,render;local gui,line,dot
 local function hide()
  if gui then gui.Enabled=false end
  if render then render:Disconnect();render=nil end
 end
 local function root()
  local who=getTarget();local char=who and who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid')
  if not char or not char.Parent or not hum or hum.Health<=0 then return end
  return char:FindFirstChild('HumanoidRootPart')or char:FindFirstChild('UpperTorso')or char:FindFirstChild('Head')
 end
 local function create()
  if gui then return end
  gui=scope:New('ScreenGui',player:WaitForChild('PlayerGui'));gui.Name='YinTargetTracer';gui.ResetOnSpawn=false;gui.IgnoreGuiInset=true;gui.DisplayOrder=60;gui.Enabled=false
  line=scope:New('Frame',gui);line.Name='TargetLine';line.AnchorPoint=Vector2.new(.5,.5);line.BackgroundColor3=Color3.new(1,1,1);line.BackgroundTransparency=.25;line.BorderSizePixel=0;line.Active=false
  dot=scope:New('Frame',gui);dot.Name='TargetPoint';dot.AnchorPoint=Vector2.new(.5,.5);dot.Size=UDim2.fromOffset(5,5);dot.BackgroundColor3=Color3.new(1,1,1);dot.BorderSizePixel=0;dot.Active=false
  local corner=scope:New('UICorner',dot);corner.CornerRadius=UDim.new(1,0)
  api.Gui,api.Line,api.Point=gui,line,dot
 end
 local function draw()
  if not api.Enabled then hide();return end
  local target=root();local camera=workspace.CurrentCamera
  if not target or not camera or type(camera.WorldToViewportPoint)~='function'then hide();return end
  local vp=camera.ViewportSize;if vp.X<40 or vp.Y<40 then hide();return end
  create();local point,visible=camera:WorldToViewportPoint(target.Position)
  local endpoint=Vector2.new(point.X,point.Y);local center=vp*.5
  if not visible or point.Z<=0 then
   local direction=endpoint-center;if point.Z<=0 then direction=-direction end
   if direction.Magnitude<.001 then direction=Vector2.new(0,-1)end;direction=direction.Unit
   local scale=math.min((center.X-18)/math.max(.001,math.abs(direction.X)),(center.Y-18)/math.max(.001,math.abs(direction.Y)))
   endpoint=center+direction*scale
  end
  local origin=Vector2.new(vp.X*.5,vp.Y*.92);local delta=endpoint-origin
  line.Position=UDim2.fromOffset((origin.X+endpoint.X)*.5,(origin.Y+endpoint.Y)*.5);line.Size=UDim2.fromOffset(math.max(1,delta.Magnitude),2);line.Rotation=math.deg(math.atan2(delta.Y,delta.X))
  dot.Position=UDim2.fromOffset(endpoint.X,endpoint.Y);gui.Enabled=true
 end
 local function refresh()
  if not api.Enabled or not root()then hide();return end
  draw()
  if gui and gui.Enabled and not render then render=scope:Connect(run.RenderStepped,draw)end
 end
 function api.SetEnabled(value)
  value=value==true;if api.Enabled==value then return end;api.Enabled=value
  if polling then polling:Disconnect();polling=nil end;hide()
  if value then
   local elapsed=0;polling=scope:Connect(run.Heartbeat,function(dt)elapsed+=dt;if elapsed<.2 then return end;elapsed=0;refresh()end)
   refresh()
  end
 end
 function api.Destroy()api.SetEnabled(false);if gui then gui:Destroy();gui=nil end end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["Protection"]=[=====[
 
return function(scope)
 local world=workspace;local run=game:GetService('RunService');local players=game:GetService('Players');local player=players.LocalPlayer
 local api={Flags={AntiLava=false,WalkOnWater=false}};local hazards={};local water;local support;local links={};local correcting=false;local watchedRoot;local rootLink
 local queryAt,queryPosition,queryTop,queryKind=0,nil,nil,nil
 local function discardSupport()if support then support:Destroy();support=nil end end
 local function restore(part)
  local old=hazards[part];if not old then return end
  if part.Parent then pcall(function()part.CanTouch=old.CanTouch end)end;hazards[part]=nil
 end
 local function lava(part)
  if not part:IsA('BasePart')or part:GetAttribute('WinterSoulOwned')then return false end
  local found=false;local object=part
  while object and object~=world do
   if object:IsA('Tool')or object:FindFirstChildOfClass('Humanoid')then return false end
   local name=object.Name:lower()
   if name:find('effect',1,true)then return false end
   if name:find('lava',1,true)or name:find('magmapool',1,true)then found=true end
   object=object.Parent
  end
  return found
 end
 local function observe(part)
  if part.Name=='WaterBase-Plane'and part:IsA('BasePart')then water=part end
  if api.Flags.AntiLava and lava(part)and not hazards[part]then hazards[part]={CanTouch=part.CanTouch};pcall(function()part.CanTouch=false end)end
 end
 local function flatTop(part,position)
  if not part or not part.Parent then return end
  local size=part.Size;if typeof(size)~='Vector3'then return end
  local p=part.CFrame:PointToObjectSpace(Vector3.new(position.X,part.Position.Y,position.Z))
  if math.abs(p.X)<=size.X*.5 and math.abs(p.Z)<=size.Z*.5 and part.CFrame.UpVector.Y>.98 then return part.Position.Y+size.Y*.5 end
 end
 local function surface(root,char)
  local result
  if RaycastParams and type(world.Raycast)=='function'then
   local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;local ignore={char};if support then ignore[#ignore+1]=support end
   local boats=world:FindFirstChild('Boats');if boats then ignore[#ignore+1]=boats end
   params.FilterDescendantsInstances=ignore;params.IgnoreWater=false
   local ok,value=pcall(world.Raycast,world,Vector3.new(root.Position.X,math.max(root.Position.Y+4,water and water.Parent and water.Position.Y+12 or root.Position.Y+4),root.Position.Z),Vector3.new(0,-80,0),params)
   if ok then result=value end
  end
  if result then
   local part=result.Instance
   if api.Flags.AntiLava and hazards[part]then return result.Position.Y+1,'Lava'end
   if api.Flags.WalkOnWater and(result.Material==Enum.Material.Water or(part and part.Name=='WaterBase-Plane'))then return(water and water.Parent and water.Position.Y or result.Position.Y)+4,'Water'end
    
   if api.Flags.WalkOnWater and water and water.Parent and flatTop(water,root.Position)and result.Position.Y<water.Position.Y+1 then return water.Position.Y+4,'Water'end
   return nil
  end
  local height,kind
  if api.Flags.WalkOnWater and water and water.Parent and flatTop(water,root.Position)then height=water.Position.Y+4;kind='Water'end
  if api.Flags.AntiLava then
   for part in pairs(hazards)do
    local top=flatTop(part,root.Position)
    if top and root.Position.Y>=top-1 and(not height or top+1>height)then height=top+1;kind='Lava'end
   end
  end
  return height,kind
 end
 local function unwatch()
  if rootLink then rootLink:Disconnect();rootLink=nil end;watchedRoot=nil
 end
 local function update()
  local c=player.Character;local hum=c and c:FindFirstChildOfClass('Humanoid');local root=c and c:FindFirstChild('HumanoidRootPart')
  if not root or not hum or hum.Health<=0 then unwatch();discardSupport();return end
  if watchedRoot~=root then
   unwatch();watchedRoot=root
   rootLink=scope:Connect(root:GetPropertyChangedSignal('CFrame'),function()
    if not correcting and player.Character==c and root.Position.Y<(water and water.Parent and water.Position.Y+9 or 10)then update()end
   end)
  end
  for part in pairs(hazards)do if not part.Parent then hazards[part]=nil elseif part.CanTouch then pcall(function()part.CanTouch=false end)end end
  if hum.SeatPart then discardSupport();return end
  if not queryPosition or(root.Position-queryPosition).Magnitude>8 or os.clock()>=queryAt then
   queryTop,queryKind=surface(root,c);queryPosition=root.Position;queryAt=os.clock()+.1
  end
  local top,kind=queryTop,queryKind
  if not top or root.Position.Y>top+60 then discardSupport();return end
  if not support then
   support=scope:New('Part',world);support.Name='YinTerrainSupport';support.Anchored=true;support.Transparency=1;support.Size=Vector3.new(24,1,24);support.CanCollide=true;support.CanTouch=false;support.CanQuery=false
  end
  support.CFrame=CFrame.new(root.Position.X,top-.5,root.Position.Z)
  local rootSize=typeof(root.Size)=='Vector3'and root.Size.Y*.5 or 1
  local clearance=math.max(2.5,(tonumber(hum.HipHeight)or 2)+rootSize)
  if root.Position.Y<top+clearance-.5 then
   correcting=true
   root.CFrame=CFrame.new(root.Position.X,top+clearance,root.Position.Z)*root.CFrame.Rotation
   local v=root.AssemblyLinearVelocity or Vector3.zero;root.AssemblyLinearVelocity=Vector3.new(v.X,math.max(0,v.Y),v.Z)
   correcting=false
  end
 end
 local function detach()
  for _,link in ipairs(links)do link:Disconnect()end;table.clear(links);unwatch();discardSupport();queryAt=0;queryPosition=nil;queryTop=nil;queryKind=nil
 end
 local function refresh()
  detach()
  if not api.Flags.AntiLava then for part in pairs(hazards)do restore(part)end end
  if not api.Flags.AntiLava and not api.Flags.WalkOnWater then water=nil;return end
  for _,part in ipairs(world:GetDescendants())do observe(part)end
  links[#links+1]=scope:Connect(world.DescendantAdded,observe)
  links[#links+1]=scope:Connect(world.DescendantRemoving,function(part)if hazards[part]then restore(part)end;if part==water then water=nil end end)
  links[#links+1]=scope:Connect(run.PreSimulation or run.Stepped,update)
  update()
 end
 function api.Configure(flags)
  for _,key in ipairs({'AntiLava','WalkOnWater'})do if type(flags[key])=='boolean'then api.Flags[key]=flags[key]end end
  refresh()
 end
 function api.SetEnabled(key,value)
  assert(key=='AntiLava'or key=='WalkOnWater','Unknown terrain protection')
  api.Flags[key]=value==true;refresh()
 end
 function api.Destroy()
  api.Flags.AntiLava=false;api.Flags.WalkOnWater=false;detach()
  for part in pairs(hazards)do restore(part)end;water=nil
 end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["NoShake"]=[=====[
 
return function(scope)
 local rs=game:GetService('ReplicatedStorage');local run=game:GetService('RunService');local player=game:GetService('Players').LocalPlayer
 local api={Enabled=false};local links={};local records={};local pending={};local generation=0;local humanoid;local childLink
 local function releaseHumanoid()
  local old=humanoid;humanoid=nil;if not old then return end
  if old.Link then old.Link:Disconnect()end
  if old.Humanoid.Parent then pcall(function()old.Humanoid.CameraOffset=old.Offset end)end
 end
 local function bindHumanoid(hum)
  if humanoid and humanoid.Humanoid==hum then return end;releaseHumanoid()
  if not hum or not api.Enabled then return end
  local record={Humanoid=hum,Offset=hum.CameraOffset or Vector3.zero};humanoid=record;local writing=false
  local function clear()
   if writing or not api.Enabled or humanoid~=record then return end
   if hum.CameraOffset~=Vector3.zero then writing=true;hum.CameraOffset=Vector3.zero;writing=false end
  end
  record.Link=scope:Connect(hum:GetPropertyChangedSignal('CameraOffset'),clear);clear()
 end
 local function bindCharacter(char)
  if childLink then childLink:Disconnect();childLink=nil end;releaseHumanoid()
  if not char then return end
  childLink=scope:Connect(char.ChildAdded,function(child)if child:IsA('Humanoid')then bindHumanoid(child)end end)
  bindHumanoid(char:FindFirstChildOfClass('Humanoid'))
 end
 local function running(shaker)
  if type(shaker.IsRunning)=='function'then local ok,value=pcall(shaker.IsRunning,shaker);if ok and type(value)=='boolean'then return value end end
  for _,key in ipairs({'_running','Running','_isRunning'})do if type(shaker[key])=='boolean'then return shaker[key]end end
 end
 local function stop(record)
  if running(record.Shaker)~=false then pcall(record.Shaker.Stop,record.Shaker)end
 end
 local function discover()
  local util=rs:FindFirstChild('Util');local module=util and util:FindFirstChild('CameraShaker')
  if not module or not module:IsA('ModuleScript')or records[module]or pending[module]then return end
  local token=generation;pending[module]=token
  scope.Task.spawn(function()
   local ok,shaker=pcall(require,module);pending[module]=nil
   if not api.Enabled or token~=generation or not ok or type(shaker)~='table'or type(shaker.Stop)~='function'then return end
   local record={Shaker=shaker,WasRunning=running(shaker)};records[module]=record;stop(record)
  end)
 end
 function api.SetEnabled(value)
  value=value==true;if api.Enabled==value then return end;api.Enabled=value;generation+=1
  for _,link in ipairs(links)do link:Disconnect()end;table.clear(links)
  if childLink then childLink:Disconnect();childLink=nil end;releaseHumanoid()
  if not value then
   for module,record in pairs(records)do
    if module.Parent and record.WasRunning==true and type(record.Shaker.Start)=='function'then pcall(record.Shaker.Start,record.Shaker)end
   end
   table.clear(records);return
  end
  bindCharacter(player.Character);discover()
  links[#links+1]=scope:Connect(player.CharacterAdded,bindCharacter)
  links[#links+1]=scope:Connect(rs.DescendantAdded,function(child)if child.Name=='CameraShaker'then discover()end end)
  local elapsed=0;links[#links+1]=scope:Connect(run.Heartbeat,function(dt)
   elapsed+=dt;if elapsed<.5 then return end;elapsed=0;discover()
   for module,record in pairs(records)do if module.Parent then stop(record)else records[module]=nil end end
  end)
 end
 function api.Destroy()api.SetEnabled(false)end
 scope.Hooks[#scope.Hooks+1]=api.Destroy
 return api
end
]=====],
["BoatWorkflow"]=[=====[
 
 
local player=game:GetService('Players').LocalPlayer;local players=game:GetService('Players')
local rs=game:GetService('ReplicatedStorage');local run=game:GetService('RunService')
local api={Active=false,Phase='Off',Status='Ready',BoatType='Dinghy',Mode='Most populated safe zone',Speed=250,Completed=0}
local link,tween,operation,purchasePending;local nextPurchase=0;local generation=0
local exitDistance=300
local dockDiscoveryRadius=650
local function waterFloor()
 local water=workspace:FindFirstChild('WaterBase-Plane',true)
 return(water and water:IsA('BasePart')and water.Position.Y or 0)+8
end
local function status(text)if api.Status==text then return end;api.Status=text;if api.OnStatus then api.OnStatus(text)end end
local function body(who)
 local c=who and who.Character;local h=c and c:FindFirstChildOfClass('Humanoid');local r=c and c:FindFirstChild('HumanoidRootPart')
 if h and h.Health>0 and r then return c,h,r end
end
local function normalized(value)return tostring(value):lower():gsub('[^%w]','')end
local function boatName(name)
 if name=='Dinghy'or name=='Miracle'or name=='Beast Hunter'then return name end
 local team=player.Team and player.Team.Name=='Marines'and'Marine'or'Pirate'
 return team..name:gsub('%s','')
end
local function folder()return workspace:FindFirstChild('Boats')or workspace:FindFirstChild('Ships')end
local function driver(boat)return boat and boat:FindFirstChildWhichIsA('VehicleSeat',true)end
local function owner(boat)
 local value=boat:GetAttribute('Owner');local object=boat:FindFirstChild('Owner')
 if object and object:IsA('ValueBase')then value=object.Value end
 return value
end
local function belongs(value)return value==player or value==player.Name or value==player.UserId or tostring(value)==tostring(player.UserId)end
local function ownedBoat(anchor)
 local _,h,root=body(player);local boats=folder();anchor=anchor or(root and root.Position)
 local best,distance
 for _,boat in ipairs(boats and boats:GetChildren()or{})do
  local seat=driver(boat);local selected=not(api.StrictBoatType or api.BoatType=='Beast Hunter')or normalized(boat.Name)==normalized(boatName(api.BoatType))
  if selected and boat:IsA('Model')and seat and(not seat.Occupant or seat.Occupant==h)and(belongs(owner(boat))or(h and h.SeatPart and h.SeatPart:IsDescendantOf(boat)))then
   if h and h.SeatPart==seat then return boat end
   local delta=anchor and seat.Position-anchor;local d=delta and Vector3.new(delta.X,0,delta.Z).Magnitude or math.huge
   if d<=1300 and(not distance or d<distance)then best,distance=boat,d end
  end
 end
 return best
end
 
 
 
local seas={[2753915549]=1,[85211729168715]=1,[4442272183]=2,[79091703265657]=2,[7449423635]=3,[100117331123089]=3}
local docks={
 [1]={{'Starter dock',Vector3.new(980,17,1429)},{'Marine dock',Vector3.new(-2566,7,2045)},{'Middle Town coast',Vector3.new(-690,16,1582)},{'Pirate Village coast',Vector3.new(-1181,6,3804)}},
 [2]={{'Sea 2 dock',Vector3.new(-4513.901,16.764,-2658.821)},{'Kingdom of Rose coast',Vector3.new(-11,29,2772)},{'Green Zone coast',Vector3.new(-2449,16,-3211)},{'Hot and Cold coast',Vector3.new(-6128,16,-5040)}},
 [3]={{'Tiki dock',Vector3.new(-16927.451,9.086,433.864)},{'Port Town coast',Vector3.new(-290,17,5344)},{'Castle coast',Vector3.new(-5085,315,-3156)},{'Haunted Castle coast',Vector3.new(-9517,143,5535)}},
}
local rememberedDocks={}
local function horizontalDistance(a,b)local d=a-b;return Vector3.new(d.X,0,d.Z).Magnitude end
local function luxuryBoat()return api.BoatType=='Miracle'or api.BoatType=='Guardian'or api.BoatType=='Lantern'end
local function dealers()
 local npcs=workspace:FindFirstChild('NPCs');local found={};local luxury=luxuryBoat()
 for _,npc in ipairs(npcs and npcs:GetChildren()or{})do
  local name=normalized(npc.Name);local r=npc:FindFirstChild('HumanoidRootPart')or npc.PrimaryPart or npc:FindFirstChild('Head')
  if r and name:find('boatdealer',1,true)and(luxury==(name:find('luxury',1,true)~=nil))then
   local point={npc.Name,r.Position,Luxury=luxury,Root=r};found[#found+1]=point
   rememberedDocks[tostring(r.Position)]={npc.Name,r.Position,Luxury=luxury}
  end
 end
 return found
end
local function dealer(anchor,near)
 local _,_,root=body(player);if not root then return end;anchor=anchor or root.Position
 local best,distance
 for _,point in ipairs(dealers())do
  if not near or horizontalDistance(point[2],near)<=dockDiscoveryRadius then
   local d=horizontalDistance(point[2],anchor);if not distance or d<distance then best,distance=point,d end
  end
 end
 if best then return best.Root.Parent,best.Root end
end
local function nextDock(op,root)
 local points=dealers();local luxury=luxuryBoat();local anchor=op.RouteAnchor or root.Position
 local function failed(position)
  for _,visited in ipairs(op.FailedDocks or{})do if horizontalDistance(position,visited)<=dockDiscoveryRadius then return true end end
  return op.DocksVisited[tostring(position)]==true
 end
 local function add(point)
  if point.Luxury~=nil and point.Luxury~=luxury then return end
   
  for _,known in ipairs(points)do if horizontalDistance(known[2],point[2])<=dockDiscoveryRadius then return end end
  points[#points+1]=point
 end
 for _,point in ipairs(docks[seas[game.PlaceId]]or{})do add(point)end
 for _,point in pairs(rememberedDocks)do add(point)end
 local chosen,distance
 for _,point in ipairs(points)do
  local d=horizontalDistance(point[2],anchor)
  local localRoute=not op.PrimaryDock or horizontalDistance(point[2],op.PrimaryDock)<=dockDiscoveryRadius*2
  if localRoute and not failed(point[2])and(not distance or d<distance)then chosen,distance=point,d end
 end
 return chosen
end
local function rejectDock(op)
 if not op.Dock then return end
 op.DocksVisited[tostring(op.Dock[2])]=true;op.FailedDocks=op.FailedDocks or{};op.FailedDocks[#op.FailedDocks+1]=op.Dock[2]
end
local function zoneAt(position)
 local origin=workspace:FindFirstChild('_WorldOrigin');local zones=origin and origin:FindFirstChild('SafeZones')
 for _,zone in ipairs(zones and zones:GetChildren()or{})do
  if zone:IsA('BasePart')then
   local mesh=zone:FindFirstChildOfClass('SpecialMesh');local radius=(mesh and mesh.Scale.X or zone.Size.X)*.5
   if(position-zone.Position).Magnitude<=radius then return zone,radius end
  end
 end
end
local function pvpEnabled(who)
 for _,object in pairs({who,who and who.Character})do if object then
  for _,name in ipairs({'PvpDisabled','PvPDisabled'})do
   local marker=object:FindFirstChild(name)
   if object:GetAttribute(name)==true or(marker and marker:IsA('BoolValue')and marker.Value==true)then return false end
  end
  for _,name in ipairs({'PvpEnabled','PvPEnabled'})do if object:GetAttribute(name)==false then return false end end
 end end
 return true
end
local function eligible(who)
 if not pvpEnabled(who)then return false end
 if api.TargetFilter then local ok,value=pcall(api.TargetFilter,who);return ok and value==true end
 return true
end
api.IsPvPEnabled=pvpEnabled;api.ZoneAt=zoneAt
local function pickTarget(op)
 local _,_,own=body(player);local groups={};local nearest,bestZone,bestRadius;local bestCount,bestDistance=0,math.huge
 for _,who in ipairs(players:GetPlayers())do
  if who~=player and eligible(who)and not op.Tried[who]and(api.Mode~='Selected player'or who.Name==api.Target)then
   local _,_,root=body(who);local zone,radius;if root then zone,radius=zoneAt(root.Position)end
   if zone then
    local group=groups[zone]or{Count=0,Players={},Radius=radius};groups[zone]=group;group.Count+=1;group.Players[#group.Players+1]=who
   end
  end
 end
 for zone,group in pairs(groups)do
  local distance=(zone.Position-own.Position).Magnitude
  if group.Count>bestCount or(group.Count==bestCount and distance<bestDistance)then bestZone,bestRadius,bestCount,bestDistance=zone,group.Radius,group.Count,distance;nearest=group.Players[1]end
 end
 return nearest,bestZone,bestRadius,bestCount
end
local function restore(op,final)
 if op.MoverLink then op.MoverLink:Disconnect();op.MoverLink=nil end
 if final and op.SeatingOriginal~=nil and op.Humanoid then pcall(op.Humanoid.SetStateEnabled,op.Humanoid,Enum.HumanoidStateType.Seated,op.SeatingOriginal);op.SeatingOriginal=nil end
 for _,connection in ipairs(op.NoclipLinks or{})do connection:Disconnect()end
 op.NoclipLinks,op.NoclipParts=nil,nil
 if op.TravelHold then op.TravelHold:Destroy();op.TravelHold=nil end
 if op.BoatHold then op.BoatHold:Destroy();op.BoatHold=nil end
 if op.BoatGyro then op.BoatGyro:Destroy();op.BoatGyro=nil end
 for object,properties in pairs(op.Saved or{})do
  if object.Parent then for key,value in pairs(properties)do pcall(function()object[key]=value end)end end
 end
 if op.Hull and op.Hull.Parent then op.Hull.AssemblyLinearVelocity=Vector3.zero;op.Hull.AssemblyAngularVelocity=Vector3.zero end
end
function api.Stop(reason)
 generation+=1
 if link then link:Disconnect();link=nil end;if tween then tween:Cancel();tween=nil end
 local op=operation;operation=nil;api.Active=false
 if op then api.LastPhase=op.Phase end
 api.Phase='Off'
 if op then restore(op,true)end
 status(reason or'Stopped')
end
local applyNoclip
local function phase(op,name,text,timeout)
  
 if tween then tween:Cancel();tween=nil end;op.Goal=nil
 op.Phase=name;op.Deadline=os.clock()+(timeout or 10)
 api.Phase=name
 op.ProgressPosition=nil;op.ProgressAt=nil
 if op.Humanoid and op.SeatingOriginal~=nil then
  local travelling=name=='LeaveBoat'or name=='ScoutDock'or name=='Dealer'or name=='Purchase'
  pcall(op.Humanoid.SetStateEnabled,op.Humanoid,Enum.HumanoidStateType.Seated,not travelling)
 end
 if applyNoclip and op.NoclipParts then applyNoclip(op)end
 status(text)
end
local function moveRoot(op,root,goal)
 goal=CFrame.new(goal.Position.X,math.max(op.WaterFloor+4,goal.Position.Y),goal.Position.Z)*goal.Rotation
 if(root.Position-goal.Position).Magnitude<=8 then if tween then tween:Cancel();tween=nil end;return true end
 if not tween or tween.PlaybackState~=Enum.PlaybackState.Playing or op.Goal~=goal then
  if tween then tween:Cancel()end;op.Goal=goal
  tween=Scope.TweenService:Create(root,TweenInfo.new(math.max(.05,(goal.Position-root.Position).Magnitude/api.Speed),Enum.EasingStyle.Linear),{CFrame=goal});tween:Play()
 end
 return false
end
local function align(op,part,cf)
 local pivot=op.Boat:GetPivot();local offset=pivot:ToObjectSpace(part.CFrame).Position
 local position=cf.Position-op.TravelRotation:VectorToWorldSpace(offset)
 local goal=CFrame.new(position)*op.TravelRotation
 local function height(seat)return goal:PointToWorldSpace(pivot:ToObjectSpace(seat.CFrame).Position).Y end
 local lowest=math.min(height(op.Driver),height(part))
 if op.Passenger then lowest=math.min(lowest,height(op.Passenger))end
 for _,passenger in ipairs(op.Captured)do lowest=math.min(lowest,height(passenger.Seat))end
 if lowest<op.WaterFloor then goal=CFrame.new(position+Vector3.new(0,op.WaterFloor+.25-lowest,0))*op.TravelRotation end
 op.Boat:PivotTo(goal)
 if op.BoatHold then op.BoatHold.Position=op.Hull.Position end
 if op.BoatGyro then op.BoatGyro.CFrame=op.Hull.CFrame.Rotation end
end
local function progress(op,position,remaining)
 if remaining<=8 or not op.ProgressPosition or(position-op.ProgressPosition).Magnitude>=2 then
  op.ProgressPosition=position;op.ProgressAt=os.clock();return
 end
 assert(os.clock()-op.ProgressAt<5,'Boat movement stalled; check collisions and boat ownership before retrying.')
end
local protectBoat
local function prepareBoat(op,boat)
 local seat=driver(boat);assert(seat,'The boat has no driver seat.')
 op.Boat,op.Driver,op.Hull=boat,seat,boat.PrimaryPart or seat.AssemblyRootPart or seat
 local pivot=boat:GetPivot();local look=seat.CFrame.LookVector;local flat=Vector3.new(look.X,0,look.Z)
 op.TravelRotation=CFrame.lookAt(Vector3.zero,flat.Magnitude>.001 and flat.Unit or Vector3.new(0,0,-1)).Rotation*pivot:ToObjectSpace(seat.CFrame).Rotation:Inverse()
 op.WaterFloor=waterFloor()
 protectBoat(op);align(op,seat,seat.CFrame)
 phase(op,'Board','Boarding '..boat.Name,8)
end
local function save(op,object,key,value)
 op.Saved[object]=op.Saved[object]or{}
 if op.Saved[object][key]==nil then op.Saved[object][key]=object[key]end
 object[key]=value
end
applyNoclip=function(op)
 for object,values in pairs(op.NativeMovers or{})do if object.Parent then for key,value in pairs(values)do if object[key]~=value then save(op,object,key,value)end end end end
 for part in pairs(op.NoclipParts or{})do
  if not part.Parent then op.NoclipParts[part]=nil;continue end
   
  local capture=op.Phase=='Capture'and part==op.Passenger and not op.Reserved[part]
  if part.CanCollide then save(op,part,'CanCollide',false)end
  if part:IsA('Seat')or part:IsA('VehicleSeat')then
   local touch=capture or part==op.Driver or op.Reserved[part]==true
   if part.CanTouch~=touch then save(op,part,'CanTouch',touch)end
  end
 end
end
local function trackNoclip(op,model)
 if not model then return end
 if not op.NoclipParts then
  op.NoclipParts={};op.NoclipLinks={};op.NoclipModels={}
  op.NoclipLinks[#op.NoclipLinks+1]=Scope:Connect(run.PreSimulation or run.Stepped,function()
   if operation==op then
    applyNoclip(op)
    if os.clock()>=(op.NextWaterCheck or 0)then op.NextWaterCheck=os.clock()+1;op.WaterFloor=math.max(op.WaterFloor,waterFloor())end
    if op.Hull then op.Hull.AssemblyLinearVelocity=Vector3.zero;op.Hull.AssemblyAngularVelocity=Vector3.zero end
    if op.BoatHold and(op.Driver.CFrame.UpVector.Y<.98 or op.Driver.Position.Y<op.WaterFloor or(op.Passenger and op.Passenger.Position.Y<op.WaterFloor))then align(op,op.Driver,op.Driver.CFrame)end
   end
  end)
 end
 if op.NoclipModels[model]then return end;op.NoclipModels[model]=true
 local function remember(part)
  if not part:IsA('BasePart')then return end
  op.NoclipParts[part]=true;op.Saved[part]=op.Saved[part]or{}
  if op.Saved[part].CanCollide==nil then op.Saved[part].CanCollide=part.CanCollide end
  if(part:IsA('Seat')or part:IsA('VehicleSeat'))and op.Saved[part].CanTouch==nil then op.Saved[part].CanTouch=part.CanTouch end
 end
 local function add(object)remember(object);applyNoclip(op)end
 for _,part in ipairs(model:GetDescendants())do remember(part)end
 op.NoclipLinks[#op.NoclipLinks+1]=Scope:Connect(model.DescendantAdded,add)
 applyNoclip(op)
end
protectBoat=function(op)
 op.NativeMovers=op.NativeMovers or{}
 local function mover(object)
  if object:GetAttribute('WinterSoulOwned')or object==op.BoatHold or object==op.BoatGyro then return end
  local values
  if object:IsA('BodyPosition')or object:IsA('BodyVelocity')then values={MaxForce=Vector3.zero}
  elseif object:IsA('BodyGyro')then values={MaxTorque=Vector3.zero}
  elseif object:IsA('BodyForce')or object:IsA('BodyThrust')then values={Force=Vector3.zero}
  elseif object:IsA('LinearVelocity')or object:IsA('VectorForce')or object:IsA('AlignPosition')or object:IsA('AlignOrientation')then values={Enabled=false}end
  if values then op.NativeMovers[object]=values;for key,value in pairs(values)do save(op,object,key,value)end end
 end
 for _,object in ipairs(op.Boat:GetDescendants())do mover(object)end
 if not op.MoverLink then op.MoverLink=Scope:Connect(op.Boat.DescendantAdded,mover);op.NoclipLinks=op.NoclipLinks or{} end
 if not op.BoatHold then
  op.BoatHold=Scope:New('BodyPosition',op.Hull);op.BoatHold.Name='WinterBoatWaterHold';op.BoatHold.MaxForce=Vector3.new(1e9,1e9,1e9);op.BoatHold.P=60000;op.BoatHold.D=2000;op.BoatHold.Position=op.Hull.Position
  op.BoatGyro=Scope:New('BodyGyro',op.Hull);op.BoatGyro.Name='WinterBoatUpright';op.BoatGyro.MaxTorque=Vector3.new(1e9,1e9,1e9);op.BoatGyro.P=90000;op.BoatGyro.D=2000;op.BoatGyro.CFrame=op.Hull.CFrame.Rotation
 end
 trackNoclip(op,op.Boat);trackNoclip(op,player.Character)
end
local function travelHold(op,root)
 if not op.TravelHold then
  local hold=Scope:New('BodyVelocity');hold.Name='WinterBoatDealerHold';hold.MaxForce=Vector3.new(1e8,1e8,1e8);hold.Velocity=Vector3.zero;hold.Parent=root;op.TravelHold=hold
 end
 trackNoclip(op,player.Character)
end
local function seekDealer(op,root)
 local point=nextDock(op,root);assert(point,'The nearby dock is unavailable; cancelling this route instead of travelling to a distant island.')
 op.PrimaryDock=op.PrimaryDock or point[2];op.Dock=point;op.DockArrivedAt=nil;op.Dealer=nil
 if point.Root and point.Root.Parent then
  op.Dealer=point.Root
  phase(op,'Dealer','Travelling to '..point[1]..' nearest the pickup zone',math.max(30,(root.Position-point.Root.Position).Magnitude/api.Speed+15))
 else
  phase(op,'ScoutDock','Travelling to '..point[1]..' near the pickup zone to load its dealer',math.max(30,(root.Position-point[2]).Magnitude/api.Speed+20))
 end
end
local function depart(op)
 local passenger=op.Captured[#op.Captured];assert(passenger,'No passenger was confirmed.')
 op.Target,op.Passenger=passenger.Player,passenger.Seat
 local _,_,root=body(passenger.Player);local position=root and root.Position or passenger.Seat.Position
 local away=position-op.Zone.Position;away=Vector3.new(away.X,0,away.Z);if away.Magnitude<1 then away=Vector3.new(1,0,0)end
 local span=0;for _,p in ipairs(op.Captured)do span=math.max(span,(p.Seat.Position-passenger.Seat.Position).Magnitude)end
 op.ExitDirection=away.Unit
 op.Exit=op.Zone.Position+away.Unit*(op.Radius+exitDistance+span);op.Exit=Vector3.new(op.Exit.X,math.max(20,position.Y,op.Zone.Position.Y),op.Exit.Z)
 phase(op,'Exit','Transporting confirmed passengers '..exitDistance..' studs beyond the zone',math.max(30,(op.Exit-passenger.Seat.Position).Magnitude/math.min(api.Speed,80)+15))
end
local function freeSeat(op,position)
 local best,distance
 for _,seat in ipairs(op.Boat:GetDescendants())do
  if(seat:IsA('Seat')or seat:IsA('VehicleSeat'))and seat~=op.Driver and not seat.Occupant and not op.Reserved[seat]then
   local d=position and(seat.Position-position).Magnitude or 0
   if not distance or d<distance then best,distance=seat,d end
  end
 end
 return best
end
local function attach(op,who,zone,radius)
 local _,_,targetRoot=body(who);local seat=freeSeat(op,targetRoot and targetRoot.Position)
 assert(seat,'Choose a boat with a free passenger seat.')
 op.Target,op.Zone,op.Radius,op.Passenger=who,zone,radius,seat;op.Tried[who]=true;op.ConfirmedAt=nil
 save(op,seat,'Disabled',false);save(op,seat,'CanTouch',true);save(op,seat,'CanCollide',false);save(op,seat,'CollisionGroup','Default')
 phase(op,'Approach','Travelling to '..who.Name,150)
 trackNoclip(op,op.Boat);trackNoclip(op,player.Character)
end
local function nextPickup(op)
 if api.MaxPassengers and #op.Captured>=api.MaxPassengers then depart(op);return end
 if freeSeat(op)then
  local candidate,distance
  for _,who in ipairs(players:GetPlayers())do
   if who~=player and eligible(who)and not op.Tried[who]and(api.Mode~='Selected player'or who.Name==api.Target)then
    local _,_,root=body(who)
    if root and zoneAt(root.Position)==op.Zone then
     local d=(root.Position-op.Passenger.Position).Magnitude
     if not distance or d<distance then candidate,distance=who,d end
    end
   end
  end
  if candidate then attach(op,candidate,op.Zone,op.Radius);return end
 end
 depart(op)
end
local function step(op,dt)
 local _,hum,root=body(player);assert(root and hum,'Your character is unavailable.')
 assert(player.Character==op.Character,'Your character changed; boat travel was cancelled.')
 assert(os.clock()<=op.Deadline,'Timed out: '..api.Status)
 if op.PickupTarget and(op.Phase=='LeaveBoat'or op.Phase=='ScoutDock'or op.Phase=='Dealer'or op.Phase=='Purchase'or op.Phase=='Board')then
  local c,_,r=body(op.PickupTarget)
  if c~=op.PickupCharacter or not r or not eligible(op.PickupTarget)or zoneAt(r.Position)~=op.PickupZone then api.Stop('Pickup target left the safe zone or became unavailable; route cancelled');return end
 end
 if root.Position.Y<op.WaterFloor then
  if op.Boat and hum.SeatPart==op.Driver then align(op,op.Driver,op.Driver.CFrame)
  else
   if tween then tween:Cancel();tween=nil end
   root.CFrame=CFrame.new(root.Position.X,op.WaterFloor+4,root.Position.Z)*root.CFrame.Rotation
   root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
  end
  if root.Position.Y<op.WaterFloor-3 then
   hum.Sit=false;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping)
   root.CFrame=CFrame.new(root.Position.X,op.WaterFloor+12,root.Position.Z)
   root.AssemblyLinearVelocity=Vector3.zero
   error('Driver seat replication pulled the character underwater; recovered and stopped boat travel.')
  end
 end
 if hum.SeatPart and hum.SeatPart~=op.Driver then
  hum.Sit=false
  if os.clock()>=(op.NextUnseat or 0)then op.NextUnseat=os.clock()+.25;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping)end
  if tween then tween:Cancel();tween=nil end
  status('Leaving an unrelated seat before boat travel');return
 end
 if op.Phase=='LeaveBoat'then
  if not hum.SeatPart then
   if op.PendingBoat and op.PendingBoat.Parent then prepareBoat(op,op.PendingBoat)else seekDealer(op,root)end
  elseif os.clock()>=(op.NextUnseat or 0)then op.NextUnseat=os.clock()+.5;hum.Sit=false;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping)end
 elseif op.Phase=='ScoutDock'then
  travelHold(op,root)
  local _,live=dealer(op.RouteAnchor,op.Dock[2])
  if live then op.Dealer=live;phase(op,'Dealer','Boat dealer loaded; approaching the dock',math.max(30,(root.Position-live.Position).Magnitude/api.Speed+15));return end
  if moveRoot(op,root,CFrame.new(op.Dock[2]+Vector3.new(0,3,0)))then
   op.DockArrivedAt=op.DockArrivedAt or os.clock()
   status('Loading the boat dealer at '..op.Dock[1])
   if not op.StreamPending and os.clock()>=(op.NextStream or 0)and type(player.RequestStreamAroundAsync)=='function'then
    op.StreamPending=true;op.NextStream=os.clock()+3;local position=op.Dock[2]
    Scope.Task.spawn(function()pcall(player.RequestStreamAroundAsync,player,position,3);if operation==op then op.StreamPending=nil end end)
   end
   if os.clock()-op.DockArrivedAt>=5 then rejectDock(op);seekDealer(op,root)end
  end
 elseif op.Phase=='Dealer'then
  travelHold(op,root)
  if not op.Dealer.Parent then rejectDock(op);seekDealer(op,root);return end
  if moveRoot(op,root,op.Dealer.CFrame*CFrame.new(0,0,5))then
   local remotes=rs:FindFirstChild('Remotes');local comm=remotes and remotes:FindFirstChild('CommF_');assert(comm,'Boat purchase remote unavailable.')
   phase(op,'Purchase','Requesting '..op.RequestedType,18);local transaction={BoatType=op.RequestedType};purchasePending=transaction;op.PurchaseToken=transaction;nextPurchase=os.clock()+3
   Scope.Task.spawn(function()
    if operation~=op then if purchasePending==transaction then purchasePending=nil end;return end
    local ok,result=pcall(comm.InvokeServer,comm,'BuyBoat',op.RequestedType);transaction.Done=true;transaction.OK=ok;transaction.Result=result
    if purchasePending==transaction then purchasePending=nil end
    if operation==op then op.PurchaseDone=true;op.PurchaseOK=ok;op.PurchaseResult=result end
   end)
  end
 elseif op.Phase=='Purchase'then
   
  local boat=ownedBoat(op.Dealer and op.Dealer.Position or root.Position)
  if boat then prepareBoat(op,boat);return end
  if not op.PurchaseDone then return end
  assert(op.PurchaseOK,'Boat request failed: '..tostring(op.PurchaseResult))
  if not boat then local boats=folder();for _,model in ipairs(boats and boats:GetChildren()or{})do
   local seat=driver(model);local who=owner(model)
   if not op.Before[model]and seat and not seat.Occupant and normalized(model.Name)==normalized(op.RequestedType)and who and belongs(who)and(seat.Position-root.Position).Magnitude<400 then boat=model;break end
  end end
  if boat then prepareBoat(op,boat)end
  if not boat then
   local result=op.PurchaseResult
   local declined=result==false or(type(result)=='table'and(result.Success==false or result.success==false or result.Error~=nil or result.error~=nil))
   local response=tostring(type(result)=='table'and(result.Message or result.message or result.Error or result.error)or result):lower()
   assert(not declined and not(response:find('insufficient',1,true)or response:find('do not own',1,true)or response:find('cannot afford',1,true)or response:find('not owned',1,true)or response:find('robux',1,true)or response:find('gamepass',1,true)or response:find('not enough',1,true)),'Boat purchase declined: '..response)
  end
  if not boat and type(op.PurchaseResult)=='string'then status('Waiting for '..op.RequestedType..': '..op.PurchaseResult)end
 elseif op.Phase=='Board'then
  assert(op.Boat.Parent and op.Driver.Parent,'Boat disappeared.')
  assert(not op.Driver.Occupant or op.Driver.Occupant==hum,'The boat driver seat is occupied.')
  if hum.SeatPart==op.Driver and op.Driver.Occupant==hum then
   if op.TravelHold then op.TravelHold:Destroy();op.TravelHold=nil end
   phase(op,'Choose','Finding a populated safe zone',5);return
  end
  travelHold(op,root)
  trackNoclip(op,player.Character)
  if moveRoot(op,root,op.Driver.CFrame*CFrame.new(0,2,0))then op.Driver:Sit(hum)end
 elseif op.Phase=='Choose'then
  local who,zone,radius,count=pickTarget(op);op.Candidates=count
  if not who then api.Stop('Finished: '..api.Completed..' confirmed zone exits; no remaining eligible player in a detected safe zone');return end
  attach(op,who,zone,radius)
 else
  assert(op.Boat.Parent and hum.SeatPart==op.Driver and op.Driver.Occupant==hum,'Driver seat was lost; stopping.')
  assert(root.Position.Y>=op.WaterFloor-25,'Driver fell below the water guard; boat travel stopped.')
  local _,targetHum,targetRoot=body(op.Target)
  for _,passenger in ipairs(op.Captured)do
   assert(pvpEnabled(passenger.Player),'A passenger disabled PvP; boat movement stopped.')
   assert(passenger.Player.Character==passenger.Character and passenger.Humanoid.Health>0,'A passenger changed character; boat movement stopped.')
   local weld=passenger.Seat:FindFirstChild('SeatWeld')
   local linked=passenger.Seat.Occupant==passenger.Humanoid and(passenger.Humanoid.SeatPart==passenger.Seat or(weld and weld.Part1 and weld.Part1:IsDescendantOf(passenger.Character)))
   if not linked then
    passenger.LostAt=passenger.LostAt or os.clock()
    op.Hull.AssemblyLinearVelocity=Vector3.zero;op.Hull.AssemblyAngularVelocity=Vector3.zero
    assert(os.clock()-passenger.LostAt<.5,'Passenger seat attachment was lost; boat movement stopped.')
    status('Waiting for passenger-seat replication');return
   else passenger.LostAt=nil end
  end
  if not targetRoot then
   if #op.Captured>0 and op.Phase~='Exit'then nextPickup(op)else phase(op,'Choose','Target unavailable; choosing another',5)end
   return
  end
  local seat=op.Passenger;assert(seat.Parent,'Passenger seat disappeared.')
  if not eligible(op.Target)then
   if #op.Captured>0 then nextPickup(op)else phase(op,'Choose','Target disabled PvP; choosing another',5)end
   return
  end
  if op.Phase=='Approach'then
   local desired=targetRoot.CFrame*CFrame.new(0,-.6,0)
   if #op.Captured>0 then desired=CFrame.new(desired.Position)*seat.CFrame.Rotation end
   local delta=desired.Position-seat.Position;local speed=#op.Captured>0 and math.min(api.Speed,80)or api.Speed
   progress(op,seat.Position,delta.Magnitude)
   local position=delta.Magnitude<.01 and desired.Position or seat.Position+delta.Unit*math.min(delta.Magnitude,speed*dt)
   align(op,seat,CFrame.new(position)*desired.Rotation)
   if delta.Magnitude<20 then phase(op,'Capture','Waiting for passenger-seat confirmation: '..op.Target.Name,5)end
  elseif op.Phase=='Capture'then
   local actual=targetHum.SeatPart
   if actual and actual~=op.Driver and actual:IsDescendantOf(op.Boat)and not op.Reserved[actual]and(actual:IsA('Seat')or actual:IsA('VehicleSeat'))then
    seat=actual;op.Passenger=actual;applyNoclip(op)
   end
   local weld=seat:FindFirstChild('SeatWeld')
   local attached=seat.Occupant==targetHum and(targetHum.SeatPart==seat or(weld and(weld.Part1==targetRoot or(weld.Part1 and weld.Part1:IsDescendantOf(op.Target.Character)))))
   if attached then
    op.ConfirmedAt=op.ConfirmedAt or os.clock()
    if os.clock()-op.ConfirmedAt>=.4 then
     op.Reserved[seat]=true;op.Captured[#op.Captured+1]={Player=op.Target,Character=op.Target.Character,Seat=seat,Humanoid=targetHum}
     trackNoclip(op,op.Target.Character)
     nextPickup(op)
    end
   else
    op.ConfirmedAt=nil
    local desired=targetRoot.CFrame*CFrame.new(0,-.6,0)
    if #op.Captured>0 then desired=CFrame.new(desired.Position)*seat.CFrame.Rotation end
    align(op,seat,desired)
    if firetouchinterest and os.clock()>=(op.NextTouch or 0)then op.NextTouch=os.clock()+.3;pcall(firetouchinterest,seat,targetRoot,0);pcall(firetouchinterest,seat,targetRoot,1)end
    if op.Deadline-os.clock()<.2 then
     if #op.Captured>0 then nextPickup(op)else phase(op,'Choose','Passenger was not confirmed; choosing another',5)end
    end
   end
  elseif op.Phase=='Exit'then
   local attached=0;for _,passenger in ipairs(op.Captured)do if passenger.Seat.Occupant==passenger.Humanoid or passenger.Humanoid.SeatPart==passenger.Seat then attached+=1 end end
   assert(attached==#op.Captured,'A passenger detached before the zone exit; boat stopped.')
   local delta=op.Exit-seat.Position
   progress(op,seat.Position,delta.Magnitude)
   if delta.Magnitude>3 then align(op,seat,CFrame.new(seat.Position+delta.Unit*math.min(delta.Magnitude,math.min(api.Speed,80)*dt))*seat.CFrame.Rotation)
   else
    local exited=0;for _,passenger in ipairs(op.Captured)do
     local _,_,r=body(passenger.Player)
     if r then local d=r.Position-op.Zone.Position;if Vector3.new(d.X,0,d.Z).Magnitude>=op.Radius+exitDistance-3 and not zoneAt(r.Position)then exited+=1 end end
    end
    if exited==#op.Captured then
     api.Completed=exited;api.LastPassengers={};for _,passenger in ipairs(op.Captured)do api.LastPassengers[#api.LastPassengers+1]=passenger.Player end
     api.Stop('Confirmed '..exited..' passengers transported '..exitDistance..' studs beyond the zone, of '..tostring(op.Candidates or exited)..' eligible players.');return
    end
    status('Boat reached the exit; waiting for replicated target movement')
   end
  end
  op.Hull.AssemblyLinearVelocity=Vector3.zero;op.Hull.AssemblyAngularVelocity=Vector3.zero
 end
end
function api.CanStart(ignoreTarget)
 local _,hum,root=body(player);if not root or not hum then return false,'Wait for your character.'end
 if purchasePending and not ownedBoat()then return false,'A boat purchase is still pending; no duplicate purchase will be sent.'end
 if not ownedBoat()and os.clock()<nextPurchase then return false,'Waiting for the boat purchase cooldown.'end
 if not ignoreTarget and api.Mode=='Selected player'then
  local target;for _,who in ipairs(players:GetPlayers())do if who.Name==api.Target then target=who;break end end
  local _,_,r=body(target)
  if not target or not r or not eligible(target)or not zoneAt(r.Position)then return false,'Choose a living PvP-enabled player inside a safe zone.'end
 end
 if not ownedBoat()and not dealer()and not docks[seas[game.PlaceId]]then return false,'Select a team in a supported Blox Fruits sea first.'end
 return true
end
function api.Start()
 assert(not api.Active,'A boat workflow is already active.');local ok,why=api.CanStart();assert(ok,why)
 generation+=1;local op={Generation=generation,Character=player.Character,RequestedType=boatName(api.BoatType),Before={},Tried={},Saved={},Captured={},Reserved={},DocksVisited={},WaterFloor=waterFloor()};operation=op;api.Active=true;api.Completed=0;api.LastPassengers={}
 for _,boat in ipairs(folder()and folder():GetChildren()or{})do op.Before[boat]=true end
 local _,hum,root=body(player)
 local target,zone=pickTarget(op)
 op.PickupTarget=target;op.PickupCharacter=target and target.Character;op.PickupZone=zone;op.RouteAnchor=zone and zone.Position or root.Position
 local boat=ownedBoat(op.RouteAnchor)
 op.Humanoid=hum
 local stateOK,seating=pcall(hum.GetStateEnabled,hum,Enum.HumanoidStateType.Seated)
 if stateOK then op.SeatingOriginal=seating end
 if hum.SeatPart and(not boat or not hum.SeatPart:IsDescendantOf(boat))then op.PendingBoat=boat;phase(op,'LeaveBoat','Leaving the previous boat before boarding',5)
 elseif boat then prepareBoat(op,boat)else seekDealer(op,root)end
 local elapsed=0;link=Scope:Connect(run.Heartbeat,function(dt)
  elapsed+=dt;if elapsed<.05 then return end;local delta=math.min(elapsed,.1);elapsed=0
  local success,reason=pcall(step,op,delta);if not success then api.Stop(tostring(reason))end
 end)
end
api.Destroy=function()api.Stop('Closed')end;Scope.Hooks[#Scope.Hooks+1]=api.Destroy
return api
]=====],
["BoatCoordinator"]=[=====[
 
local players=game:GetService('Players');local player=players.LocalPlayer
local run=game:GetService('RunService')
local api={Active=false,Phase='Off',Status='Ready',Extractions=0,PreferredBoat='Dinghy',ServerHop=true,BoatEnabled=false}
local kit,boat,connection,session
local waiting
local healthLink,healthHumanoid
local combatSignal
local combatBound=false
local function status(phase,text)
 api.Phase=phase;if api.Status==text then return end;api.Status=text
 if api.OnStatus then pcall(api.OnStatus,text,phase)end
end
local function body(who)
 local char=who and who.Character;local hum=char and char:FindFirstChildOfClass('Humanoid');local root=char and char:FindFirstChild('HumanoidRootPart')
 if char and hum and hum.Health>0 and root then return char,hum,root end
end
local function healthLimits(hum)
 local maximum=math.max(1,tonumber(hum.MaxHealth)or hum.Health)
 local low=math.min(tonumber(kit.Settings.RetreatAtHP)or 3000,math.max(0,maximum-1))
 local recovered=math.min(maximum,math.max(low+1,tonumber(kit.Settings.ReturnAtHP)or 5000))
 return low,recovered
end
local function releaseWaiting()
 local old=waiting;waiting=nil;if not old then return end
 if old.Link then old.Link:Disconnect()end
 if old.Tween then old.Tween:Cancel()end
 if old.Hold then old.Hold:Destroy()end
 if old.Seated~=nil and old.Humanoid and old.Humanoid.Parent then pcall(old.Humanoid.SetStateEnabled,old.Humanoid,Enum.HumanoidStateType.Seated,old.Seated)end
end
local waitingPhases={Empty=true,Retry=true,Fallback=true,Recovery=true,Recover=true,Respawn=true,Choose=true}
local function updateWaiting()
 if not api.Active or not waitingPhases[api.Phase]or kit.State.Running or boat.Active then releaseWaiting();return end
 local char,hum,root=body(player)
 if not root then releaseWaiting();return end
 if waiting and waiting.Root~=root then releaseWaiting()end
 if not waiting then
  local water=workspace:FindFirstChild('WaterBase-Plane',true);local surface=water and water:IsA('BasePart')and water.Position.Y or 0
  local height=math.max(root.Position.Y+30,surface+38)
  waiting={Root=root,Humanoid=hum,Height=height}
  local ok,value=pcall(hum.GetStateEnabled,hum,Enum.HumanoidStateType.Seated);if ok then waiting.Seated=value end
  pcall(hum.SetStateEnabled,hum,Enum.HumanoidStateType.Seated,false)
  waiting.Hold=Scope:New('BodyVelocity',root);waiting.Hold.Name='YinBoatSearchHold';waiting.Hold.MaxForce=Vector3.new(1e8,1e8,1e8);waiting.Hold.Velocity=Vector3.zero
  local current=waiting;local correcting=false
  current.Link=Scope:Connect(root:GetPropertyChangedSignal('CFrame'),function()
   if waiting~=current or correcting or not api.Active or root.Position.Y>=surface+8 or hum.SeatPart then return end
   correcting=true
   if current.Tween then current.Tween:Cancel();current.Tween=nil end;current.LiftEnds=nil
   root.CFrame=CFrame.new(root.Position.X,current.Height,root.Position.Z)*root.CFrame.Rotation;root.AssemblyLinearVelocity=Vector3.zero
   correcting=false
  end)
 end
 if hum.SeatPart then hum.Sit=false;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping);return end
 root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
 local w=waiting
 if root.Position.Y<w.Height-2 and(not w.Tween or os.clock()>=(w.LiftEnds or 0))then
  if w.Tween then w.Tween:Cancel()end
  local goal=CFrame.new(root.Position.X,w.Height,root.Position.Z)*root.CFrame.Rotation
  local duration=math.clamp((goal.Position-root.Position).Magnitude/math.max(50,tonumber(kit.Settings.TweenSpeed)or 185),.2,2)
  w.Tween=Scope.TweenService:Create(root,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=goal});w.LiftEnds=os.clock()+duration;w.Tween:Play()
 end
end
function api.Configure(k,b)
 assert(not api.Active,'Stop the Kit + boat test before reconfiguring it.')
 kit,boat=k,b
 if not combatBound then
  combatBound=true
  local remotes=game:GetService('ReplicatedStorage'):FindFirstChild('Remotes');local comm=remotes and remotes:FindFirstChild('CommE')
  if comm then Scope:Connect(comm.OnClientEvent,function(kind,value)if kind=='InCombat'and type(value)=='boolean'then combatSignal=value end end)end
  Scope:Connect(player.CharacterAdded,function()combatSignal=nil end)
 end
end
function api.CanStart()
 if not kit or not boat or not kit.SetTargetFilter or not kit.IsEligible or not kit.CanBoard then return false,'Kit + boat modules are unavailable.'end
 local data=player:FindFirstChild('Data');local fruit=data and data:FindFirstChild('DevilFruit')
 local mode=kit.ResolveFruit and kit.ResolveFruit()
 if not mode and(not fruit or not tostring(fruit.Value):lower():find('kitsune',1,true))then return false,'This auto bounty supports Kitsune or Pain.'end
 if not body(player)then return false,'Wait for your character.'end
 return true  
end
function api.Stop(reason)
 if healthLink then healthLink:Disconnect();healthLink=nil end;healthHumanoid=nil
 releaseWaiting()
 if connection then connection:Disconnect();connection=nil end
 local old=session;session=nil;api.Active=false
 local errors={}
 local function cleanup(label,fn,...)
  local ok,why=pcall(fn,...);if not ok then errors[#errors+1]=label..': '..tostring(why)end
 end
 if old then
  if kit.SetCoordinatorResume then cleanup('Resume cleanup',kit.SetCoordinatorResume,false)end
  if kit.SetPassiveOwner then cleanup('Haki cleanup',kit.SetPassiveOwner,false)end
  if kit.SetWaterGuard then cleanup('Water guard',kit.SetWaterGuard,false)end
  cleanup('Boat cleanup',boat.Stop,'Kit + boat stopped');cleanup('Kit cleanup',kit.Stop)
  cleanup('Target filter',kit.SetTargetFilter,old.Filter)
  for name,value in pairs(old.KitSettings)do kit.Settings[name]=value end
  for _,name in ipairs({'BoatType','Mode','Target','MaxPassengers','TargetFilter','StrictBoatType','Speed'})do boat[name]=old.BoatSettings[name]end
  if kit.SaveConfig then pcall(kit.SaveConfig)end
 end
 local message=reason or'Stopped'
 if #errors>0 then message=message..' · Cleanup warning: '..table.concat(errors,'; ')end
 status('Off',message)
 if old and api.OnStopped then pcall(api.OnStopped,api.Status)end
end
local function combatFlag(who)
 local c=who and who.Character
 for _,object in pairs({c,who})do if object then
  local value=object:GetAttribute('InCombat');if type(value)=='boolean'then return value end
  local marker=object:FindFirstChild('InCombat');if marker and marker:IsA('BoolValue')then return marker.Value end
 end end
 if who==player then return combatSignal end
end
local function trackFight(s)
 local who=kit.State.Target;local char,hum,root=body(who);local _,_,own=body(player)
 if not root or not own or(root.Position-own.Position).Magnitude>90 then return end
 s.Pursuit=who
 local record=s.Fights[who]
 if not record or record.Character~=char then
  if boat.ZoneAt(root.Position)then return end
  record={Character=char,Health=hum.Health};s.Fights[who]=record
 end
 if hum.Health<record.Health then record.DamageAt=os.clock()end;record.Health=hum.Health
end
function api.CanContinueCombat(who)
 local s=session;if not api.Active or not s then return false end
 local record=s.Fights[who];local char,hum=body(who)
 if not record or record.Character~=char or not char or char:FindFirstChildOfClass('ForceField')or char:GetAttribute('SafeZoneShield')==true or who:GetAttribute('SafeZoneShield')==true or not boat.IsPvPEnabled(who)then return false end
 local enemyFlag=combatFlag(who);if enemyFlag==false then return false end
 if enemyFlag==true then return true end
 if s.Pursuit~=who then return false end
 local ownFlag=combatFlag(player);if ownFlag==false then return false end
 return ownFlag==true or(record.DamageAt~=nil and os.clock()-record.DamageAt<=30)
end
local function allowed(s,who,outside)
 local char,_,root=body(who)
 if not char or who==player or s.Done[who]==char or not boat.IsPvPEnabled(who)then return false end
 if outside then return(not boat.ZoneAt(root.Position)or api.CanContinueCombat(who))and kit.IsEligible(who)==true end
 return api.BoatEnabled and not api.CanContinueCombat(who)and(not s.Skipped[who]or s.Skipped[who]<=os.clock())and s.Attempted[who]~=char and boat.ZoneAt(root.Position)~=nil and kit.CanBoard(who)==true
end
local function nearest(s,outside)
 local _,_,root=body(player);local best,distance
 for _,who in ipairs(players:GetPlayers())do
  if allowed(s,who,outside)then
   local _,_,target=body(who);local d=(root.Position-target.Position).Magnitude
   if not distance or d<distance then best,distance=who,d end
  end
 end
 return best
end
local function hunt(s,preferred)
 releaseWaiting()
 s.EmptyAt=nil;s.Target=nil
 kit.Start()
 if preferred and allowed(s,preferred,true)then kit.State.ManualTarget=preferred end
 status('Hunt','Hunting PvP-enabled players outside safe zones')
end
local function extract(s,who)
 releaseWaiting()
 s.Target=who;s.TargetCharacter=who.Character
 local attempt=s.Attempts[who];if not attempt or attempt.Character~=who.Character then attempt={Character=who.Character,Count=0};s.Attempts[who]=attempt end;attempt.Count+=1
 if not s.FallbackBoat then s.BoatType=api.PreferredBoat end
 boat.Speed=math.clamp(tonumber(kit.Settings.TweenSpeed)or 185,50,700)
 boat.BoatType=s.BoatType;boat.StrictBoatType=true;boat.Mode='Selected player';boat.Target=who.Name;boat.MaxPassengers=1
 boat.TargetFilter=function(candidate)return api.Active and session==s and candidate==s.Target and boat.IsPvPEnabled(candidate)and kit.CanBoard(candidate)end
 local ok,why=pcall(boat.Start)
 if not ok then boat.Stop(tostring(why))end
 status('Extract','Taking '..who.Name..' 300 studs beyond the safe zone with '..s.BoatType)
end
local function recover(s)
 if api.Phase~='Recover'then
  releaseWaiting()
  if s.Target then s.Attempted[s.Target]=nil end
  boat.Stop('Low health; travel handed to retreat')
  status('Recover','Low health; escaping upward and away until return health')
 end
 local _,hum=body(player);if not hum then return end
 if hum.SeatPart then
  kit.Stop();hum.Sit=false;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping);return
 end
 if not kit.State.Running then kit.Start()end
 if kit.HealthRetreatTick then kit.HealthRetreatTick(true)end
end
local function watchHealth(s,hum)
 if healthHumanoid==hum then return end
 if healthLink then healthLink:Disconnect();healthLink=nil end;healthHumanoid=hum
 if not hum then return end
 healthLink=Scope:Connect(hum:GetPropertyChangedSignal('Health'),function()
  if not api.Active or session~=s or hum.Health<=0 or kit.Settings.HealthRetreatEnabled==false then return end
  local low=healthLimits(hum)
  if hum.Health<=low then
   local ok,why=pcall(recover,s)
   if not ok then status('Recovery','Recovery will retry: '..tostring(why):sub(1,120))end
  end
 end)
end
local function choose(s)
 local _,hum=body(player);if hum and kit.Settings.HealthRetreatEnabled~=false then local low=healthLimits(hum);if hum.Health<=low then recover(s);return end end
 local outside=nearest(s,true)
 if outside then hunt(s,outside);return end
 local who=nearest(s,false)
 if not who then
  if api.ServerHop then s.HopAt=os.clock()+10;status('Empty','No eligible players · boats '..(api.BoatEnabled and'on'or'off')..' · changing server in 10s')
  else s.HopAt=nil;status('Empty','No eligible players · boats '..(api.BoatEnabled and'on'or'off')..' · server hop off; continuing scan')end
  return
 end
 kit.Stop()
 extract(s,who)
end
local function tick(s)
 local char,hum=body(player)
 watchHealth(s,hum)
 if not char or char~=s.Character then
  if api.Phase~='Respawn' then boat.Stop('Waiting for respawn');kit.Stop();s.Target=nil;s.EmptyAt=nil;s.Failures=0;status('Respawn','Waiting for your character to respawn')end
  if not char then s.ReadyAt=nil;return end
  s.Character=char;s.ReadyAt=os.clock()+.5
 end
 if api.Phase=='Respawn'then
  s.ReadyAt=s.ReadyAt or os.clock()+.5
  if os.clock()<s.ReadyAt then return end
  local low,recovered=healthLimits(hum)
  if kit.Settings.HealthRetreatEnabled~=false and hum.Health<=low then recover(s);return end
  if hum.Health<recovered then return end
  local ok=api.CanStart();if not ok then return end
  s.Attempted={};s.BoatType=api.PreferredBoat
  kit.Settings.AutoBuso=true;kit.Settings.AutoInstinct=true
  if kit.SetPassiveOwner then kit.SetPassiveOwner(true)end
  choose(s);return
 end
 if api.Phase=='Recover'then
  local _,recovered=healthLimits(hum)
  if hum.Health>=recovered then kit.Stop();choose(s)else recover(s)end
  return
 end
 local low=healthLimits(hum)
 if kit.State.HealthRetreat or(kit.Settings.HealthRetreatEnabled~=false and hum.Health<=low)then recover(s);return end
 if api.Phase=='Hunt'then
  trackFight(s)
  if not kit.State.Running then s.RetryAt=os.clock()+2;status('Recovery','Hunt interrupted; restarting in 2s');return end
  for who,killed in pairs(kit.State.Killed or{})do if killed then s.Done[who]=who.Character end end
   
  if nearest(s,true)or kit.State.TargetSuspended then s.EmptyAt=nil;return end
  s.EmptyAt=s.EmptyAt or os.clock()
  if os.clock()-s.EmptyAt>=1 then kit.Stop();choose(s)end
 elseif api.Phase=='Extract'then
  if boat.Active then
   return  
  end
  if boat.Completed==1 and boat.LastPassengers and boat.LastPassengers[1]==s.Target then
   api.Extractions+=1;s.Failures=0;s.WaitUntil=os.clock()+10;s.Attempted[s.Target]=s.TargetCharacter
   status('Release','Leaving the driver seat before resuming Kit')
  else
   local phase=boat.LastPhase
   local unavailable=not phase or phase=='LeaveBoat'or phase=='ScoutDock'or phase=='Dealer'or phase=='Purchase'or phase=='Board'or tostring(boat.Status):find('free passenger seat',1,true)
   if s.BoatType=='Miracle'and unavailable and s.Target and s.Target.Character==s.TargetCharacter and boat.IsPvPEnabled(s.Target)then
    s.BoatType='Dinghy';s.FallbackBoat=true;boat.BoatType='Dinghy';s.FallbackUntil=os.clock()+20
    status('Fallback','Miracle unavailable; switching to Dinghy');return
   end
   s.Failures+=1
   local attempt=s.Target and s.Attempts[s.Target]
   if s.Target and s.Target.Character==s.TargetCharacter and boat.IsPvPEnabled(s.Target)and attempt and attempt.Count<2 then
    s.RetryAt=os.clock()+1.5;s.RetryDeadline=os.clock()+20
    status('Retry','Retry 2/2 · '..s.Target.Name..' · '..tostring(boat.Status));return
   end
   if s.Target then s.Skipped[s.Target]=os.clock()+60 end
   status('Choose','Skipping '..tostring(s.Target and s.Target.Name or 'target')..' for 60s after two attempts · '..tostring(boat.Status));choose(s)
  end
 elseif api.Phase=='Retry'then
  if not api.BoatEnabled or not s.Target or s.Target.Character~=s.TargetCharacter or not body(s.Target)or not boat.IsPvPEnabled(s.Target)then choose(s);return end
  if allowed(s,s.Target,true)then hunt(s,s.Target);return end
  if os.clock()>=s.RetryAt then
   local ready=boat.CanStart()
   if ready then extract(s,s.Target)
   elseif os.clock()>=s.RetryDeadline then s.Skipped[s.Target]=os.clock()+60;choose(s)end
  end
 elseif api.Phase=='Fallback'then
  if not s.Target or s.Target.Character~=s.TargetCharacter or not body(s.Target)or not boat.IsPvPEnabled(s.Target)then choose(s);return end
  if allowed(s,s.Target,true)then hunt(s,s.Target);return end
  local ok=boat.CanStart()
  if ok then extract(s,s.Target)
  elseif os.clock()>=s.FallbackUntil then s.Skipped[s.Target]=os.clock()+60;choose(s)end
 elseif api.Phase=='Release'then
  if hum.SeatPart then
   hum.Sit=false
   if os.clock()>=(s.NextUnseat or 0)then s.NextUnseat=os.clock()+.25;pcall(hum.ChangeState,hum,Enum.HumanoidStateType.Jumping)end
   assert(os.clock()<s.WaitUntil,'Could not leave the driver seat; no attack was started.')
   return
  end
   
  if s.Target and s.Target.Character==s.TargetCharacter and allowed(s,s.Target,true)then hunt(s,s.Target)
  elseif os.clock()>=s.WaitUntil then choose(s)end
 elseif api.Phase=='Empty'then
  if nearest(s,true)or nearest(s,false)then choose(s)
  elseif api.ServerHop and s.HopAt and os.clock()>=s.HopAt then
   api.Hop('No eligible targets · requesting original Kit server hop')
  end
 elseif api.Phase=='Hop'then
  if kit.State.HopQueued==false and not kit.State.JoinRequested then s.RetryAt=os.clock()+5;status('Recovery','Server change finished without a handoff; checking targets again');return end
  if os.clock()>=s.HopDeadline then kit.Stop();s.RetryAt=os.clock()+5;status('Recovery','Server hop was not acknowledged; retrying after 5s')end
 elseif api.Phase=='Recovery'then if os.clock()>=(s.RetryAt or 0)then choose(s)end
 elseif api.Phase=='Choose'then choose(s)end
end
function api.Start()
 assert(not api.Active,'Kit + boat is already running.')
 local ok,why=api.CanStart();assert(ok,why)
 local s={Character=player.Character,Done={},Attempted={},Attempts={},Skipped={},Fights={},Failures=0,BoatType=api.PreferredBoat,KitSettings={},BoatSettings={},Filter=kit.GetTargetFilter()}
 for _,name in ipairs({'AutoServerHop','ResumeAfterHop','SafeZoneCheck','AutoBuso','AutoInstinct'})do s.KitSettings[name]=kit.Settings[name]end
 for _,name in ipairs({'BoatType','Mode','Target','MaxPassengers','TargetFilter','StrictBoatType','Speed'})do s.BoatSettings[name]=boat[name]end
 session=s;api.Active=true;api.Extractions=0
 local success,reason=pcall(function()
  if kit.SetCoordinatorResume then kit.SetCoordinatorResume(true,s.KitSettings)end
  if kit.SetWaterGuard then kit.SetWaterGuard(true)end
  kit.Stop();boat.Stop('Movement handed to Kit + boat')
  kit.Settings.AutoServerHop=false;kit.Settings.ResumeAfterHop=false;kit.Settings.SafeZoneCheck=true
  kit.Settings.AutoBuso=true;kit.Settings.AutoInstinct=true
  if kit.SetPassiveOwner then kit.SetPassiveOwner(true)end
  kit.SetTargetFilter(function(who)return session==s and api.Active and allowed(s,who,true)and(not s.Filter or s.Filter(who)==true)end)
  local _,hum=body(player);watchHealth(s,hum)
  status('Choose','Checking players outside safe zones first');choose(s);updateWaiting()
 end)
 if not success then api.Stop(tostring(reason));error(reason)end
 if not api.Active then return end
 local elapsed=0;connection=Scope:Connect(run.Heartbeat,function(dt)
  elapsed+=dt;if elapsed<.2 then return end;elapsed=0
  local healthy,message=pcall(function()tick(s);updateWaiting()end);if not healthy and api.Active then pcall(boat.Stop,'Recovering workflow');pcall(kit.Stop);s.RetryAt=os.clock()+3;status('Recovery','Recovering in 3s · '..tostring(message):sub(1,180));pcall(updateWaiting)end
 end)
end
function api.Hop(reason)
 if not api.Active or not session or api.Phase=='Recover'or kit.State.HealthRetreat or api.Phase=='Hop'or kit.State.HopQueued or kit.State.JoinRequested then return false end
 local s=session
 releaseWaiting();boat.Stop(reason or'Changing server');kit.Settings.AutoServerHop=true;kit.Settings.ResumeAfterHop=s.KitSettings.ResumeAfterHop
 kit.Start();kit.Hop();s.HopDeadline=os.clock()+math.clamp(30+(tonumber(kit.Settings.HopMaxAttempts)or 5)*20,60,240)
 status('Hop',reason or'Requesting server hop');return true
end
function api.Skip()
 if not session or api.Phase=='Hunt'then return kit.Skip()end
 local s=session;local who=s.Target
 if who then s.Skipped[who]=os.clock()+60 end
 boat.Stop('Target skipped by user');s.Target=nil;choose(s)
end
function api.SetBoatEnabled(value)api.BoatEnabled=value==true;if session and not value and(api.Phase=='Extract'or api.Phase=='Retry'or api.Phase=='Fallback')then boat.Stop('Boat extraction disabled');status('Choose','Boat extraction disabled')end end
function api.SetServerHop(value)
 api.ServerHop=value==true
 if session then
  session.KitSettings.AutoServerHop=api.ServerHop
  if kit.SetCoordinatorResume then kit.SetCoordinatorResume(true,session.KitSettings)end
  if api.Phase=='Empty'then session.HopAt=api.ServerHop and os.clock()+10 or nil
  elseif not api.ServerHop and api.Phase=='Hop'then kit.Stop();kit.Settings.AutoServerHop=false;session.RetryAt=os.clock()+.2;status('Recovery','Automatic server hop cancelled; bounty remains enabled')end
 end
end
function api.GetTarget()
 if not api.Active or not session or api.Phase=='Empty'or api.Phase=='Hop'or api.Phase=='Respawn'then return end
 return kit.State.Target or session.Target
end
function api.GetUserSettings()
 local out={};if session then for key,value in pairs(session.KitSettings)do out[key]=value end end;out.AutoServerHop=api.ServerHop;return out
end
function api.SetPreference(key,value)
 if key=='AutoServerHop'then api.SetServerHop(value);return end
 if session and session.KitSettings[key]~=nil then
  session.KitSettings[key]=value
   
  if key~='ResumeAfterHop'and key~='SafeZoneCheck'then kit.SetOption(key,value)end
  if kit.SetCoordinatorResume then kit.SetCoordinatorResume(true,session.KitSettings)end
 else kit.SetOption(key,value)end
end
api.Destroy=function()api.Stop('Closed')end;Scope.Hooks[#Scope.Hooks+1]=api.Destroy
return api
]=====],
["Assets"]={["chart"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAAE00lEQVR4nO3dTWhcdRSG8fe2VUyCWk0VXQiC2g+Li5psFKHEbEUJFaUrF0UFEaSCbtS4jhshrrpy58rqUqRSUSgFC6JSKTVE/FhoE1pqqYXS1sfF3JQQEjsz99yZ6z3vD7pJMyfnP/OQTNNkrmRmZmZm6RTDXsAk4GZJT0h6XNKDkkYlLUk6LemL","oihODXE9qwswCrwD/Ml/+wZ4Ztj7WiBgAvj5Bg/8WoeB24a9u1UETAGXenzwV3wH3DHsM1ifgO3AhT4f/BVfApuHfRbrEVAAxys++CteH/Z5rEfATNCDD3CWgOcDmyIOZl17OXDWnZL2VR3iAAYEGJH0ZPDYp6oOcACD84ikm4JnPlp1gAMYnHuaONMBDM4tTZzpAJJzAMk5gOQcQHIOIDkHkJwDSM4BJOcAknMAyTmA5BxAcg4gOQeQnANILlUA","wBhwAPgEWASulH8Wy7cdAMaGvacFA7YAB4FzXfy07bnyfbcE7/Bc4E8EXxe5YysB48DRPu7bo8B44B6NDKDVXwKA2yUdkTTVx82nJB0pZ7RWqwOQdEjSngq33yPpw6BdGqm1AQBPS3o+YNRMOauVWhuApNmGzmqUVgYAPCxpInDkRDmzdVoZgOJ/BUvq74lk47U1gF01zPRngP+ROl5Bo5WvytHWAEK/i1fjzKFrawDWJQeQnANIzgEk5wCScwDJ","OYDkHEByDiA5B5CcA0jOASTnAJJzAMnV/l+cwL2Sdki6S9IlSYuSfiqK4p+6P7bdWC0BAFslvSjpBUm713mXZeBTSfNFUfxYxw7WnfAvAcB+dS539p7Wf/ClzmeDlyR9D3xA56XUbQhCAwDmJH0k6e4ub7JZ0quSvga2Re5i3QkLAJiV9GafN5+U9Jk/EwxeSADAXknvVhwzKWkuYB3rQeUAgELS+xGzJL3S1l/AaKqIB21a1X4Bc7XNkl4LmmVd","iAjg2YAZq+0D/A2qAYm4ox8LmLHauKSHgmfaBiICuD9gxiBm2joiArg1YMZavkL2gEQEUATMGMRMW4efbCXnAJJzAMk5gOQcQHIOIDkHkJwDSM4BJOcAknMAyTmA5BxAcg4gOQeQnANIzgEk5wCScwDJOYDkHEByDiA5B5CcA0jOASTnAJJzAMk5gOQcQHIOIDkHkJwDSM4BJOcAknMAyUUEQMCM6JneqUsRAVwImLHWXxVv7526FBHArwEzomfW","sdNvFW//S8QSa1TdKSSA4wEzVjsraaHijOidImYuqHO2SJXPGRHAxwEzVjsccD2hryQtRyxTWi5n9q080+GYda6Lvu97BxTAt8S4GvVy8cDbQTsBvBW00w7gStBOP9CUF9UG9gLXAg41H7jTGLAQsNMCMBa413zATtfoXKSjOYDZioc6QfAlY4BJ4GKFnS4Ck8E7jZRnrWI2cqcwwFyfBzpBTReNAqaB833sdB6YrmmnbfQfQbMvqwPsB850eZir","DOCyccBO4FgPd/IxYGfNO42UZ7/a5U5n6FySr/mArcAbwMkNDrMEHAI2uq5gHTsVwAzwOXB5nZ0ul383Q+c6SIPaa3d5XyxtcF+dLO/LrXV8/NoPSgMvHUvnSd0uSfeVb/pd0qmiKP4e4k6bJG2X9ICkUXX+6Xm6KIo/hrWTmZmZmZmZmZmZtcW/1yXuSjGrUD8AAAAASUVORK5CYII="}),["check"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAACfUlEQVR4nO3cPWpUYRSA4XPVzsYyVeIPWYCFINZuQRLFvbgBK8EduIHA7MDSxlqRi52NaKWCA69FEtBonLm/33fnvE+XYpiT+577kzBMhCRJkiRJkiRJkiRJkiRJkhavKT2A/g+4GhEPIuJORHyOiNdN03wtO5VmATwEPvCnb8Az4Erp+TQh4Aj4","yeVelp5RE9ki/rn7pWfVyDrEB3hRel6NqGN8gNXQ9/RBohLAUUS8iohrHV72ZaJxNKceZ/65p6Vn10AD4r8FulwtVJsB8Vtgv/T8GgB41DP+R+B26fk1gPETM35ixk/M+IkZPzHjJ2b8xIyfmPETM35ixk/M+IkZPzHjJ2b8xIyfmPETM35ixk/M+IkZPzHjJ2b8xIyfmPETM/5EgOulZ9gEOO4ZvwVulp6/OsAN4Dnw6exAfQdOgLulZ7vI+CMD","9oB3lxy0H5x+IUIVjD8BYLXh4K2B4wrmNP7YgMMtD2LRJTD+RIAnHQ7mmgJfdcKwp/1bc8+7KMDjjgd11iUw/sTY/hZwcQkmvx3gZX8ebH4InH0JjD8jTv8MbGtZAuMXAOzz97ddb7sEoz0T4D2/nNJLYPwKlFoC41dk7iUwfoXmWgLjV2zqJTD+Aky1BMZfkLGXwPgLNNYSGH/Bhi6B8XcAcED/fxuve7yuBQ5K/976Df2vBF155tdqhiUwfu3o","fzvYpMXL/jIw/pXAM39pRlwC4y/VCEtg/KWj/zNBi/f83dDjSuCZv2s6LIHxdxWbbwde9ncdp582/tdHzlfAXun5lqYpPUBfwGFE3Dv78U3TNO9LziNJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiSN5he2MYqQod2trAAAAABJRU5ErkJggg=="}),["chevron"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAACHUlEQVR4nO3cP0pcYRhG8ecLVkLAMpW6BSFYZwemtEil23EN7sEdpBayASEkacR6CrEIORajjQni/aNf5r7nVw5ceOE5xcwUN5EkSZIkSZIkSZIkSUvTeh8wBvAhyUmSw4ePLpOct9Zu+l2lNwEcASv+tgI+975Prwg4AO7+Mf6j38Bx7zv1SoCL","Z8Y3giUDGnD7ggCMYImA7ReObwRLBVwbQWHA2cAAjGBJgB3gyggKA3aB7yMj+NL7fs3ACGQEMgLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxAMQLFCBQjUIxASYA94MfICHyt7RJMiGDF+qXXXb3rfcCma639SvIpyc+Bj75Pcjr3PUMZwAwmRPBx9mMGMoD5kOTPiGe62up9wBIA","e0m+Jtkf+Oi32Y/R29r0L4GaYML4/gzcdPhHUF2OX5jjF+b4hTl+YY5fmOMX5viFOX5hjl+Y4xfm+IU5fmGOX5jjF+b4hTl+YY5fmOMX5viFOX5hjl+Y4xfm+IU5fmGOX5jjF+b4hTl+YY5fmOMX5viFOX5hjl+Y4xcG7ABXI8c/7n2/JgLOHL8w4NrxiwK2Hb8woAG3jl8YcOH4hQEHwJ3jFwYcsX7P7lMrfP3qYK33AWOwfsnySZLDh48uk5y3","1m76XSVJkiRJkiRJkiRJkvR/uAfaJxrTxsKmzwAAAABJRU5ErkJggg=="}),["clock"]=table.concat({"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"}),["crosshair"]=table.concat({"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"}),["home"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAAFUUlEQVR4nO3dva8UVRzG8WeIcCVIgrFRJBYmVJCABSQWAg1WVloQGy34AxAaWwoLG4kWVDTGAJGCxkCiFQbUwpdoAlY3MTFBgcQIwaBIAl+LnSU3crl3Xs7ZM7O/55NQkLt75rw8d2d+Z2FGMjMzM7NwqtIdKAXYKmlX/dfvqqpaLNkfmxFgM3CO","R50DNpfun2UEbAN+XWbxp34Hdpbup2UA7ANurrD4U7eBV0v31xICXgf+abD4U/8Cb5butyUAHAbut1j8qfvA4dL9t46ACni/w8L/30fAmtLjsRaAdcDpBIs/dRZYX3pc1gCwCfgy4eJPfQM8U3p8tgJgC3A5w+JPXQa2lB6nLYPVa/xUvFcwNDSv8VPxXsFQAAeAux0X8jLdTxl3gQOlxx8acIhuNT7ABSYXjBuBLzq28QA4WnoewqF/jX8WeHJJ","e33LRu8VzEquxWISqqM92vVeQW70q/EfAO82OEaf04r3CnJh8j3+jx0XptWXO7T/8mipn4EXcs5FOPSr8W8Cezsc82Xgj47H9F5BKvSr8X/rsxD0C573Cvqi30fxFRJ8FDPDU48tQYIaP2FfvFcwKySu8RP2y3sFuQ19kvFeQT7MoMZP2FfvFaTECC+08F5BGhSo8RP23XsFfVCwxk84Bu8VdMEAavxUGOEprCgGVOOngvcKVsdAa/xUGHgZW1SU","ycF7BY9iRDV+KnivYILAF0hE3ytgxDV+KkTdK2AOavxUiLZXwBzV+KkQ5VQIHGHOavxUmFwMX+g4N/eBI6XH8FjAGuBYx8EBfAoslB5HbsBCPdaujjG0crge1Jm5GlRG9P9lOcNQflnoV+OHvg0L3W9fQz3nZU+X9P//+MeLDmAAgOM95q/3/Qo6f+wC2yR9LWl7j+P7xozS8z3eu13St/QomTsFANgn6StJfcu1p3q+fx5s6Pn+5yRdpONeQesA","AG9I+lzS3JZrI7RR0mf12rTSKgDAS5JOSRrGFagttSDpVL1GjbX9BDgqL/6QLWiyRo01DgBQSdrfskM2e/vrtWqkzSfA+vqPDVurdWocgKqq/pZ0rUuPbKau1WvVSNtrgNMNXnNL0smW7drqTmoyt6tpskYPtQ3Ae5JWerTKVUmvSLrUsl1b3SVN5vbqCq9Z1GSNGmsVgKqqbknaI+n8Mj8+L2lXVVVX2rRpzdVzu0uPn/899Ro19kSHTlyX9BoD","eOgSsE79d9L6ulNV1b1ZHSz1/LcOwJKOLGrl00EWdYnzlqR3JA3in40BP0n6UNInVVUxi2Ommv9RfQdfL/4JSR9rIItf26lJn060qcGHYFQBkPS2pIOlO7GCg5r0cTTGFoBDpTvQwBj6+NBoAlBf8O0o3Y8GdtR9HYXRBECTq/0xnF8rla9MGhtTACwDByA4ByA4ByC4zjuBA/eimn1z1sYmSb8kbrO4eQ3AraqqbqZsEGaywztzPgUE5wAE5wAE","5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAE5wAEV/oeQWuBpxu+ts2DKjdluKdPruOv7dCXZEoHYK+kPzO0W/puXqWP35hPAcE5AME5AME5AMHlCsBfmdqN7HaORnMF4PtM7Ub2Q45GswSgfqTZcg83tG7O53ouY7ZHsADP","SrooaWuuYwSxqMkTQa/naDzbRWDd4d2SPpB0I9dx5tgNTeZud67Fl2b4ECZgg6TRPE2rsHtVVd0p3QkzMzMzMzMzMzObF/8BuVhwVrvTxo8AAAAASUVORK5CYII="}),["info"]=table.concat({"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"}),["logo"]=table.concat({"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"}),["minus"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAABKUlEQVR4nO3YIU5DQRSG0X8wYCpwrABPAqIbwCJRVWyk20GCZA0QPCvAITCtGkRrUITOfUDDOQv48jJzkzczCQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABQr00R7b0fT9H971prb+XNqlDv/SzJMsllkqOqLp+skjwkWbbWniuCJQPQe79K","cpvksKLHl9ZJrltrd6Oh4QHovZ8keUkyG23xLe9JTltrryORg4IPuYnN/w2zbNZ+SMUAXBQ02M35aKBiAHpBg90Mr33FADwWNNjN02jAIXB//Y1D4PYDFtlcTfgZ6ySL0c1Pan4B2d5H50nus3msYBqrbNZ4XvEGkHgK3itTPAUDAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFP4ABkVL6MpeAdTAAAAAElFTkSuQmCC"}),["misc"]=table.concat({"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"}),["refresh"]=table.concat({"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"}),["search"]=table.concat({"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"}),["settings"]=table.concat({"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"}),["x"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAADn0lEQVR4nO3cQU7bQBjF8c/AAag4ArdAYceafRecJYdBomqvgcQtcgRUVtmg6nVhWy2BgMcz45nP8/+to/iz37OTCdhmAAAAAAAAAAAAAAAAAAAAcK/LvQFJp2Z2ZWaXZvZsZo9d173k3q5Hks7N7NrMLsxsZ2ZPXdf9KTtVBEk3knZ6ay9pK+mk","9Hy1kHQyHJP9wbHaSbopPd8sQ/ivOu5huDo0TdLpcCyOeXVXAklnH5z5lODAhPD/vxKclZ53MkmbCTvVdAkCwh9tcsyR63P4MuC1383svqUSDPt6b/2+TxVyTCfLVYDfga9vpgQzwzcLP6blSDrX+2+0zX8czLjsj/bql4h+qF/WzLHKEkSEL0nb0vMHU7+2nbvDqypBZPgP8vqbybDj9zN3/Jc8LX2OiDwGP90fg5ZL0Hz4oxZLQPgHWioB4R/R","QgkI/wtrLgHhT7TGEhB+oDWVgPBnWkMJCD+S5xIQfiIeS0D4iXkqAeFn4qEEhJ9ZzSUg/IXUWALCX1hNJSD8QmooAeEXVrIEhF+JEiUg/MosWQLCr9QSJSD8yuUsAeE7kaMEhO9MyhIQvlMpSkD4zin+rhvuXvJOcWfxHJz5tVmwBIRfqwVKQPi1y1gCwvciQwkI35uEJSB8rxS3RJQaWOr5fPJEmJhHrZ7ZAo/TRQYJPwKquAMJARKGTwm8yRA+","JfAiY/iUoHYLhE8JarVg+JSgNuLPwe1Sgn/miHwPrgSlpAg/0XtRgqWlDD/Re1KCpeQIP9F7U4LccoafaBuUIJclwk+0LUqQ2pLhJ9omJUilRPiJtk0JYpUMP9EMlGCuGsJPNAslCFVT+IlmogRT1Rh+otkowVdqDj/RjJTgGA/hJ5qVEhzyFH6imSnByGP4iWanBJ7DT7QP7ZZgDeGPKEGgNYU/ogQTrTH8ESX4wprDH1GCI1oIf0QJDrQU/ogS","DFoMf9R8CVoOf9RsCSSdiLtuzCzJ3Uv+HuQhaUv4/0SWYFt6/iCSziXtCf+tiBLsJZ2Xnn8ySbeE/7GIEtzmmCfXZ8u3wNf/MLO7rutiHujkwrCPd9bvc4jQY1qOpA1n/udmXAk2pWeeTP1t1zvC/1xACXbythyUdCPplfA/N6EEr5JuSs85y1CCwyvBXv0S0d/aNhP1v5ls9X7ltMsdfvanYA5n+ZWZXZrZs5k9dl33knu7Hqlf6l2b2YWZ7czs","qYUvxgAAAAAAAAAAAAAAAAAAAIj0F+uwVFh6I7jsAAAAAElFTkSuQmCC"}),["zap"]=table.concat({"iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAABmJLR0QA/wD/AP+gvaeTAAAFQElEQVR4nO3cvYtcVRzG8e8xCyKCb2gX4ljb+EoKtUlAMNhoE0WxE8GAqOQfUNRCO8GkjpUvhRaClVZpNEUstDBGBA02ASOiEJXsYzEz4bqZ3Tkzc8/LPff5lMtw75k9v9xnfueXWTAzMzMzMzMzM7P2hdILqJGkw8BtO378cwjhqxLrsYwkHZG0","rWu9U3ptKVxXegE1kbQfOMXiJ+P5zMvJwgUwI2kL+AC4fZeXNFkANiPp7QWP/a4DpddoieyR+3OXJflp2SJJ+yVdXPKv/9vS60xl1FUdkftzzeb/qAsAeAt4KOJ1P6ReiGUWkftdL5Rer/UoMve7DpVes/VE0pak0ytsvuQWsB1a3u/v5BawFVot9+eabQFhRF2A9j7n30uzLSCMpAAU3+8v0nQLOIoCIL7fX6TpJ0Dz1sz9LreAQ6XV+/1F3AIO","kdbr93dqvgVs+c1tkvtz50MI230sxjLS5rk/92np95Jac08Ard/vL9J0CwiNFYA26/cXab4FbKoA6Cf3u5p/AjSjx9zvar4FbOKbQbPcP0t/j36Ay8CNrXcBg4+ABLk/92Prmw8NFAD95/7cKPJ/0AUg6QhwPNHlm+8AYMAF0HO/v4gLoFYJc7/LEVCxVLnfNYoCGFwbOMv9z0i79lG0gDCwJ0CG3J8bRQsIAyqATLk/N4rHPwyoAMiT+3Oj6ABg","IAWQuN9fZDQFUP2HwETn/EOzDTweQvi87wtX/QTInPs1ezPF5kPlBUDe3K/Vl8BrqS5ebQRk6vdrdwG4L4RwMdUNqvzlOvcB+Bc4FEI4nfIm1UWAc/+q46k3HyosAJz7AB+FEN7NcaOqIsC5D0xPIR8IIfyR42bV/KKd+wD8BRwMIXyX64ZVRIBz/6pjOTcfKikAnPsAJ0MIp3LftHgEOPcBOAM8EkL4O/eNi/7SnfsAXALuDyH8VOLmxSLAuQ9M","hzzPlNp8KPsZwLmfcMgTq0gEOPeB6ZDn0RDClZKLyL4Bzn0gw5AnVtYIcO4D0yHP0zVsPuT/DODczzTkiZUtApz7wHTIc7T0IrqybIZzH4BzwIO5hjyxkkeAcx+YDnmerG3zIc9nAOc+vJh7yBMraQQ49wE4EUI4VnoRu0m2Mc59oOCQJ1aSCHDuA9Mhz9GaNx9gK9F1DwO/Ah8nuv46DgAHM91rG3i25JDHdpD0cs9/Q3Avr5d+v7Fq+R9BOdyZ","6T5Jv8nTtzEVwCTDPS4AT5We8K3CBdCfqoY8sVwA/alqyGMdkm5O/KHvw9LvcV1jeQLclfDa54DnE14/qbEUwCTRdasd8sRyAWym2iFPrLEUQIozgBMhhPcTXDersRTApOfrnQFe7fmaRbgAVjeIIU8sF8Bqin+Tx1bU8xnAYIY8NiPpnp42/wtJ+0q/n76NIQImPVxjcEOeWC6A5QY55Ik1hgLY9AzAQ54hk/TJBrk/2CGPzUg6u+bmfy/pptLr","tw1JurTG5v8p6e7Sa7cNSbplzX/9z5Veu/VA0r1rbP57pddtPZH0xIqb/7Wk60uvO6fW28DJCq9tasgTq/UCiD0DGO2Qp/UCmES+7o3Sf67NEpD0TUTuNznkMUDS70s2/xdJd5RepyUg6dYlm/+PpIdLr9MS0fIzgJdKr9ES0t5nAB7yzLTcBUx2+fmgv8nTt5YLYNEZwOC/ydO3lgtgsuBng/8mj0XStWcAHvKMif5/BjC6Ic+o7TgD+E1Syq+H","W206ZwBXJD1Wej2WWecMYDB/rct6JOkVecgTpdU2cB+NfpPHIki6ofQazMzMzMzMzMzMzOrxHxqa7WHRAJYrAAAAAElFTkSuQmCC"})}}
local boot=[=====[
local sources,boot=...
local session=(getgenv and getgenv())or _G
if session.YinBountyApp and session.YinBountyApp.Destroy then session.YinBountyApp:Destroy()end
local function compile(source,name,environment)
 assert(type(source)=='string','Yin startup: missing source for '..name)
 local ok,fn,why=pcall(loadstring,source,name);assert(ok and type(fn)=='function','Yin startup ['..name..']: '..tostring(ok and why or fn));if environment then assert(type(setfenv)=='function','Yin startup ['..name..']: setfenv is unavailable');setfenv(fn,environment)end;return fn
end
local Scope=compile(sources.Scope,'YinScope')()
local uiScope,engineScope,espScope,protectionScope,cameraScope,tracerScope=Scope.new(),Scope.new(),Scope.new(),Scope.new(),Scope.new(),Scope.new()
local boatScopes={}
local serverScope=Scope.new()
local servers=compile(sources.ServerBrowser,'YinServerBrowser')()(serverScope)
local function recreate()
 local function serialize(value)
  if type(value)=='table'then local items={};for key,item in pairs(value)do items[#items+1]='['..string.format('%q',key)..']='..serialize(item)end;return'{'..table.concat(items,',')..'}'end
  return string.format('%q',value)
 end
 local entries={};for name,value in pairs(sources)do entries[#entries+1]='['..string.format('%q',name)..']='..serialize(value)end
 return'local sources={'..table.concat(entries,',')..'}\nlocal boot='..string.format('%q',boot)..'\nreturn loadstring(boot,"YinBoot")(sources,boot)'
end
local protected=session.YinProtectedEntry
local protectedMode=type(protected)=='table'and protected.ScriptId=='a2d2bc1c361b27a51b1361b266a66dc7'
local protectedCache=protectedMode and type(protected.CachePath)=='string'and protected.CachePath or nil
local cache=protectedMode and(protectedCache or'YinBounty-Key-Loader.lua')or'YinBounty/loader.lua'
if type(makefolder)=='function'then pcall(makefolder,'YinBounty')end
if not protectedMode and type(writefile)=='function'then pcall(writefile,cache,recreate())end
local function decode(value)
 local alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
 local lookup={};for i=1,#alphabet do lookup[alphabet:byte(i)]=i-1 end
 local out={}
 for i=1,#value,4 do local a,b,c,d=value:byte(i,i+3);local n=(lookup[a]or 0)*262144+(lookup[b]or 0)*4096+(lookup[c]or 0)*64+(lookup[d]or 0)
 out[#out+1]=string.char(math.floor(n/65536)%256);if c~=61 then out[#out+1]=string.char(math.floor(n/256)%256)end;if d~=61 then out[#out+1]=string.char(n%256)end end
 return table.concat(out)
end
 
local assets=type(sources.Assets)=='table'and sources.Assets or{}
local loaded={};local getAsset=getcustomasset or getsynasset
if type(makefolder)=='function'then pcall(makefolder,'YinBounty/assets')end
local function asset(name)
 if loaded[name]then return loaded[name]end
 local configured=session.YinBountyConfig and session.YinBountyConfig.Images
 if configured and configured[name]then loaded[name]=configured[name];return loaded[name]end
 if type(writefile)=='function'and type(getAsset)=='function'and type(assets[name])=='string'then
  local binary
  for _,path in ipairs({'YinBounty/assets/'..name..'-v1.png','YinBounty-Asset-'..name..'-v1.png'})do
   local ok,value=pcall(function()
    if type(isfile)~='function'or not isfile(path)then binary=binary or decode(assets[name]);assert(binary:sub(1,8)=='\137PNG\r\n\26\n','Invalid icon bytes');writefile(path,binary)end
    return getAsset(path)
   end)
   if ok and type(value)=='string'then loaded[name]=value;return value end
  end
 end
 return''
end
local private={WinterSoulKitInitialTeam=session.YinBountyResumeTeam,YinBountyFromTeleport=session.YinBountyResume==true}
session.YinBountyResumeTeam=nil
local boatHelpers
assert(type(getfenv)=='function','Yin startup: getfenv is unavailable')
local original=getfenv()
local env=setmetatable({Instance={new=function(kind,parent)return engineScope:New(kind,parent)end},Scope=engineScope,task=engineScope.Task,_G=private,getgenv=function()return private end,WinterSoulBootstrapURL=cache,YinServerVisited=servers.MarkVisited,YinServerCandidates=function(active)return servers.ForHop(active)end,YinOneShotGuard=function()return session.YinBountyApp and session.YinBountyApp.Recovery and session.YinBountyApp.Recovery.Check()end,YinResumeAvailable=not protectedMode or protectedCache~=nil,YinContinueCombat=function(who)return boatHelpers and boatHelpers.Coordinator.CanContinueCombat(who)==true or false end}, {__index=original})
local function namespaced(fn)
 if type(fn)~='function'then return end
 return function(path,...)return fn(path:gsub('^SweetBounty','YinBounty'):gsub('^WinterSoul%-Kit','YinBounty-Kit'),...)end
end
for _,name in ipairs({'readfile','writefile','isfile','makefolder'})do env[name]=namespaced(original[name])end
 
local engineSource=sources.Engine:gsub('SweetBounty','YinBounty'):gsub('WinterSoul%-Kit','YinBounty-Kit'):gsub('e%.WinterSoulResumeBountyTeam','e.YinBountyResumeTeam'):gsub('e%.WinterSoulResumeBounty','e.YinBountyResume')
engineSource=engineSource:gsub('if inSafeZone%(p%) then return false end','if inSafeZone(p) and not(type(YinContinueCombat)=="function" and YinContinueCombat(p)) then return false end')
engineSource=engineSource:gsub('loadstring%(game:HttpGet%(%%q%)%)%(%)','loadstring(readfile(%%q))()')
 
 
local function replaceEngine(from,to)
 local rewritten,count=engineSource:gsub(from:gsub('(%W)','%%%1'),function()return to end)
 assert(count>0,'Yin startup: retreat compatibility patch did not match')
 engineSource=rewritten
end
replaceEngine([==[local function queueTeleportResume()]==],[==[local function queueTeleportResume()
if YinResumeAvailable==false then recordLog('Hop','Your executor could not save the key loader. Run Yin again after joining.');return false end]==])
replaceEngine([==[local function healthRetreatTick()]==],[==[local function healthRetreatTick(force)]==])
replaceEngine([==[if STATE.FlyingUp or STATE.WaitingToHop or hum.Health>low then return false end]==],[==[if hum.Health>low and not(force and hum.Health<recovered)then return false end
cancelServerHop()]==])
replaceEngine([==[if STATE.HopQueued or STATE.WaitingToHop then return end]==],[==[if STATE.HopQueued or STATE.WaitingToHop or STATE.HealthRetreat then return end]==])
replaceEngine([==[if not STATE.Running or not Settings.AutoServerHop or STATE.HopQueued then return false end]==],[==[if not STATE.Running or not Settings.AutoServerHop or STATE.HopQueued or STATE.HealthRetreat then return false end]==])
replaceEngine([==[cancelHealthRetreat();smartHop(true)]==],[==[if not STATE.HealthRetreat then smartHop(true)end ]==])
replaceEngine([==[controller.TryV4=tryActivateV4]==],[==[controller.YinStopMovement=cleanupMovement
controller.HealthRetreatTick=healthRetreatTick
controller.TryV4=tryActivateV4]==])
replaceEngine([==[local temporary=char and char:FindFirstChild('TempSafeZone')]==],[==[local temporary=(char and char:FindFirstChild('TempSafeZone'))or who:FindFirstChild('TempSafeZone')]==])
replaceEngine([==[local transient=unavailable or(temporary and(not temporary:IsA('BoolValue')or temporary.Value==true))]==],[==[local transient=unavailable or(temporary and(not temporary:IsA('BoolValue')or temporary.Value==true))or(char and char:GetAttribute('TempSafeZone')==true)or who:GetAttribute('TempSafeZone')==true or(char and char:GetAttribute('DimensionSpawned')==true and char:GetAttribute('DimensionCancel')==false)]==])
replaceEngine([==[if tick()-recoveryAt>=10 then STATE.TargetSuspended=nil;return false end]==],[==[if tick()-recoveryAt>=180 then STATE.TargetSuspended=nil;STATE.Target=nil;STATE.ManualTarget=nil;recoveryTarget,recoveryAt=nil,nil;if not STATE.HealthRetreat then cleanupMovement()end;recordLog('Target','Portal target unavailable for 180s; resuming search');return false end]==])
replaceEngine([==[STATE.TargetSuspended=true;STATE.NoTargetSince=nil
 STATE.ScanStatus='Waiting for target to reappear';cleanupMovement()]==],[==[local first=STATE.TargetSuspended~=true;STATE.TargetSuspended=true;STATE.NoTargetSince=nil
 STATE.ScanStatus='Waiting for Portal target to return';if first and not STATE.HealthRetreat then cleanupMovement()end]==])
replaceEngine([==[(STATE.Target and not waiting)]==],[==[(STATE.Target and not waiting and not STATE.TargetSuspended)]==])
replaceEngine([==[if now - v4Last < 2 then return false end]==],[==[if now - v4Last < .25 then return false end]==])
replaceEngine([==[if tick()-v4Last<2 then return false end]==],[==[if tick()-v4Last<.25 then return false end]==])
replaceEngine([==[if not STATE.Running then STATE.V4Status='Off';return false end]==],[==[if not(STATE.Running or STATE.PassivesOwned)then STATE.V4Status='Off';return false end]==])
replaceEngine([==[if Settings.AutoV4 and STATE.Running then pcall(tryActivateV4)end]==],[==[if Settings.AutoV4 then pcall(tryActivateV4)end]==])
replaceEngine([==[if not Settings.FruitM1Enabled then continue end]==],[==[if not Settings.FruitM1Enabled or STATE.YinPainMode then continue end]==])
replaceEngine([==[if not Settings.MeleeEnabled then continue end]==],[==[if not Settings.MeleeEnabled or STATE.YinPainMode then continue end]==])
replaceEngine([==[local function enforceMeleeLock()]==],[==[local function enforceMeleeLock()
if STATE.YinPainMode then return end]==])
replaceEngine([==[if not STATE.Running or not Settings.KitOneShot then return end]==],[==[if not STATE.Running or not Settings.KitOneShot or STATE.YinPainMode then return end]==])
replaceEngine([==[performance.Effects(Settings.LowEffects)
performance.Flags(Settings.GraphicsFlags)]==],[==[Settings.LowEffects=false;Settings.GraphicsFlags=false
performance.Effects(false)
performance.Flags(false)]==])
replaceEngine([==[combo=firedCombo<5 and firedCombo+1 or 1]==],[==[combo=firedCombo<5 and firedCombo+1 or 1
if first and second then STATE.YinKitShot={Target=target,Character=target.Character,At=os.clock(),Position=attackPosition,Origin=attackOrigin}end]==])
replaceEngine("TweenSpeed      = 185,","TweenSpeed      = 200,")
replaceEngine("Settings.ESPEnabled = false","Settings.ESPEnabled = true")
replaceEngine("local function mainLoop()","local function mainLoop()\nif type(YinOneShotGuard)=='function'and YinOneShotGuard()then return end")
replaceEngine("local function add(id,count,capacity)","local function add(id,count,capacity,bounty)")
replaceEngine("seen[id]=true;candidates[#candidates+1]={Id=id,Count=count or 0}","seen[id]=true;candidates[#candidates+1]={Id=id,Count=count or 0,Bounty=tonumber(bounty)or 0}")
replaceEngine("if frame then\nlocal enabled,visible,position=screen.Enabled,frame.Visible,frame.Position","local selectedJob=STATE.YinHopJob;STATE.YinHopJob=nil\nif selectedJob then add(selectedJob)elseif type(YinServerCandidates)=='function'then\nlocal ranked=YinServerCandidates(active);for _,row in ipairs(ranked)do add(row.Id,row.Count,row.Capacity,row.Bounty)end\nend\nif frame and #candidates==0 and not selectedJob and type(YinServerCandidates)~='function'then\nlocal enabled,visible,position=screen.Enabled,frame.Visible,frame.Position")
replaceEngine("if #candidates==0 and browser and browser:IsA('RemoteFunction')then","if #candidates==0 and not selectedJob and type(YinServerCandidates)~='function'and browser and browser:IsA('RemoteFunction')then")
replaceEngine("table.sort(candidates,function(a,b)return a.Count>b.Count end)","table.sort(candidates,function(a,b)if a.Bounty~=b.Bounty then return a.Bounty>b.Bounty end;return a.Count>b.Count end)")
replaceEngine("local first=pcall(function()remote:FireServer(maxVector,5,false)end)","local attackPosition,attackOrigin=targetRoot.Position,root.CFrame\nlocal first=pcall(function()remote:FireServer(maxVector,5,false)end)")
replaceEngine("if #candidates==0 then\nlocal cursor","if #candidates==0 and not selectedJob then\nlocal cursor")
replaceEngine("if #candidates==0 then\nrecordLog('Hop','No filtered destinations found. Using Roblox public matchmaking.')","if #candidates==0 then\nif selectedJob then Notify('The selected server is no longer eligible. Refresh the list.',false);return false end\nrecordLog('Hop','No filtered destinations found. Using Roblox public matchmaking.')")
replaceEngine("hopVisited[candidate.Id]=tick();expectedJob=candidate.Id;hopStarted,hopFailure=false,nil","hopVisited[candidate.Id]=tick();if type(YinServerVisited)=='function'then YinServerVisited(candidate.Id)end;expectedJob=candidate.Id;hopStarted,hopFailure=false,nil")
replaceEngine("if #candidates==0 and not selectedJob then\nlocal cursor","if #candidates==0 and not selectedJob and type(YinServerCandidates)=='function'then Notify('No eligible ranked server is available. Retrying the bounty browser.',false);return false end\nif #candidates==0 and not selectedJob then\nlocal cursor")
replaceEngine("recordLog('Hop',tostring(#candidates)..' eligible destinations found.')","recordLog('Hop',tostring(#candidates)..' ranked destinations found; highest reported bounty first.')")
local engine=compile(engineSource,'YinOriginalKit',env)()
local function currentTarget()
 if boatHelpers and boatHelpers.Coordinator.Active then return boatHelpers.Coordinator.GetTarget()end
 return engine.State.Target
end
local esp=compile(sources.ESP,'YinESP')()(espScope,currentTarget)
local tracer=compile(sources.Tracer,'YinTracer')()(tracerScope,currentTarget)
local protection=compile(sources.Protection,'YinProtection')()(protectionScope)
local noShake=compile(sources.NoShake,'YinNoShake')()(cameraScope)
local function getBoats()
 if boatHelpers then return boatHelpers end
 local function module(name)
  local owned=Scope.new();boatScopes[#boatScopes+1]=owned
  local environment=setmetatable({Scope=owned,task=owned.Task,Instance={new=function(kind,parent)return owned:New(kind,parent)end},_G=private,getgenv=function()return private end},{__index=original})
  return compile(sources[name],'Yin'..name,environment)()
 end
 local ok,result=pcall(function()return{Workflow=module('BoatWorkflow'),Coordinator=module('BoatCoordinator')}end)
 if not ok then for _,owned in ipairs(boatScopes)do owned:Destroy()end;table.clear(boatScopes);error(result,0)end
 boatHelpers=result;return boatHelpers
end
local painScope,performanceScope,recoveryScope=Scope.new(),Scope.new(),Scope.new()
local recovery=compile(sources.OneShotRecovery,'YinOneShotRecovery')()(recoveryScope,engine)
local pain=compile(sources.Pain,'YinPain')()(painScope)
local performance=compile(sources.Performance,'YinPerformance')()(performanceScope)
local i18n=compile(sources.I18n,'YinLanguages')().new()
if engine.Settings.TweenSpeed==185 or engine.Settings.TweenSpeed==330 then engine.SetOption('TweenSpeed',200)end
local helmetScope=Scope.new()
local helmet=compile(sources.PilotHelmet,'YinPilotHelmet')()(helmetScope,function(speed)if boatHelpers and boatHelpers.Coordinator.Active then boatHelpers.Coordinator.SetPreference('TweenSpeed',speed)else engine.SetOption('TweenSpeed',speed)end end)
local adapter=compile(sources.App,'YinAdapter')()(engine,engineScope,session,{Servers=servers,Helmet=helmet,Recovery=recovery,Pain=pain,Performance=performance,I18n=i18n,ESP=esp,Tracer=tracer,Protection=protection,NoShake=noShake,GetBoats=getBoats})
local uiOptions=table.clone(session.YinBountyConfig or{});uiOptions.I18n=i18n;uiOptions.PlayerListFactory=compile(sources.PlayerList,'YinPlayerList')()
uiOptions.ServerBrowserFactory=compile(sources.ServerBrowserUI,'YinServerBrowserUI')();uiOptions.Servers=servers
local ui=compile(sources.UI,'YinUI')()(uiScope,adapter,asset,uiOptions)
adapter.OnNotify(function(message)ui.Notify(message)end)
uiScope.Hooks[#uiScope.Hooks+1]=function()adapter.Destroy();serverScope:Destroy();helmetScope:Destroy();recoveryScope:Destroy();painScope:Destroy();performanceScope:Destroy();espScope:Destroy();protectionScope:Destroy();cameraScope:Destroy();tracerScope:Destroy();for _,owned in ipairs(boatScopes)do owned:Destroy()end;if session.YinBountyApp==ui then session.YinBountyApp=nil end end
ui.Servers=servers;ui.Helmet=helmet;ui.Recovery=recovery;ui.Pain=pain;ui.Performance=performance;ui.Engine=engine;ui.Adapter=adapter;ui.ESP=esp;ui.Protection=protection;ui.NoShake=noShake;ui.Tracer=tracer;ui.GetBoatHelpers=function()return boatHelpers end
session.YinBountyApp=ui
if protectedMode and type(protected.OnReady)=='function'then pcall(protected.OnReady,ui)end
adapter.Resume()
return ui
]=====]
local yinCompiler=loadstring
if type(yinCompiler)~='function'and type(getgenv)=='function'then yinCompiler=getgenv().loadstring end
assert(type(yinCompiler)=='function','[YIN-A2D2-08] loadstring is unavailable in this execution environment')
local yinCompiled,yinEntry,yinCompileError=pcall(yinCompiler,boot,'YinBoot')
assert(yinCompiled and type(yinEntry)=='function','[YIN-A2D2-08] bootstrap compile failed: '..tostring(yinCompiled and yinCompileError or yinEntry))
local yinStarted,yinResult=pcall(yinEntry,sources,boot)
if not yinStarted then error('[YIN-A2D2-08] startup failed: '..tostring(yinResult),0)end
return yinResult
