-- Vector3 UI | Rounded panels and single-stroke neon outlines
-- Menu key: Delete by default. Change it in Settings.
-- CreateWindow accepts ShowConfigTab = false to omit the built-in settings tab.
-- Original library: https://github.com/autocr4cy/Vector3
local InputService=game:GetService('UserInputService');
local TextService=game:GetService('TextService');
local CoreGui=game:GetService('CoreGui');
local Teams=game:GetService('Teams');
local Players=game:GetService('Players');
local RunService=game:GetService('RunService')
local TweenService=game:GetService('TweenService');
local RenderStepped=RunService.RenderStepped;
local LocalPlayer=Players.LocalPlayer;
local Mouse=LocalPlayer:GetMouse();

local ProtectGui=protectgui or (syn and syn.protect_gui) or (function() end);

local Environment=(getgenv and getgenv()) or _G;
local ScreenGui=Instance.new('ScreenGui');
ScreenGui.Name='ReferenceUI';
ScreenGui.ResetOnSpawn=false;
ProtectGui(ScreenGui);

ScreenGui.ZIndexBehavior=Enum.ZIndexBehavior.Global;
if getgenv then
	ScreenGui.Parent=CoreGui;
else
	ScreenGui.Parent=LocalPlayer:WaitForChild("PlayerGui");
end;

local Toggles={};
local Options={};

Environment.Toggles=Toggles;
Environment.Options=Options;

local Library={
	Registry={}; RegistryMap={}; HudRegistry={}; FontColor=Color3.fromRGB(205, 205, 205);
	MainColor=Color3.fromRGB(43, 43, 43); BackgroundColor=Color3.fromRGB(34, 34, 34);
	AccentColor=Color3.fromRGB(246, 170, 214); OutlineColor=Color3.fromRGB(16, 16, 16);
	RiskColor=Color3.fromRGB(255, 50, 50),
	Black=Color3.new(0, 0, 0); Font=Enum.Font.GothamMedium,
	OpenedFrames={}; DependencyBoxes={}; Signals={}; ScreenGui=ScreenGui; GlowAnimation=true;
	GlowMode='Wave'; GlowEffects={}; NeonGlow=true; NeonStrokes=setmetatable({}, { __mode='k' });
	Keybinds={}; ShowKeybindList=true; Options=Options; Toggles=Toggles;
	CornersEnabled=true; Corners=setmetatable({}, { __mode='k' }); AnimationsEnabled=true; Logs={}; MenuSize=Vector2.new(500, 750);
};

-- Compute rainbow colors only when callers read them.
setmetatable(Library, { __index=function(_, Key)
	if Key == 'CurrentRainbowHue' or Key == 'CurrentRainbowColor' then
		local Hue=(os.clock() * 0.15) % 1;
		if Key == 'CurrentRainbowHue' then return Hue end; return Color3.fromHSV(Hue, 0.8, 1);
	end;
end });

local function GetPlayersString()
	local PlayerList=Players:GetPlayers();
	for i=1, #PlayerList do
		PlayerList[i]=PlayerList[i].Name;
	end;
	table.sort(PlayerList, function(str1, str2) return str1 < str2 end); return PlayerList;
end;

local function GetTeamsString()
	local TeamList=Teams:GetTeams();
	for i=1, #TeamList do
		TeamList[i]=TeamList[i].Name;
	end;
	table.sort(TeamList, function(str1, str2) return str1 < str2 end); return TeamList;
end;

function Library:SafeCallback(f, ...)
	if (not f) then
		return;
	end;
	if not Library.NotifyOnError then
		return f(...);
	end; local success, event=pcall(f, ...);
	if not success then
		local _, i=event:find(":%d+: ");
		if not i then
			return Library:Notify(event);
		end; return Library:Notify(event:sub(i + 1), 3);
	end;
end;

function Library:AttemptSave()
	if Library.SaveManager then
		Library.SaveManager:Save();
	end;
end;

local function UpdateBorderStroke(Object, Stroke)
	local Accent=Object.BorderColor3 == Library.AccentColor or Object.BorderColor3 == Library.AccentColorDark;
	Library.NeonStrokes[Stroke]=Accent and Object or nil; Stroke.Name=Accent and 'NeonGlow' or 'BorderStroke';
	Stroke.Thickness=Accent and Library.NeonGlow and 2 or 1;
	Stroke.Color=Accent and Library.NeonGlow and Object.BorderColor3:Lerp(Color3.new(1, 1, 1), 0.25) or Object.BorderColor3;
end;

function Library:Create(Class, Properties)
	local Object=type(Class) == 'string' and Instance.new(Class) or Class;
	for Property, Value in next, Properties do
		if Property ~= 'Parent' then Object[Property]=Value end;
	end;
	if Class == 'Frame' and Object.BackgroundTransparency < 1 then
		local Corner=Instance.new('UICorner'); Corner.CornerRadius=UDim.new(0, Library.CornersEnabled and 7 or 0);
		Library.Corners[Corner]=7; Corner.Parent=Object;
		if Object.BorderSizePixel > 0 then
			local Stroke=Instance.new('UIStroke'); Stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;
			Stroke.LineJoinMode=Enum.LineJoinMode.Round; Stroke.Thickness=Object.BorderSizePixel;
			UpdateBorderStroke(Object, Stroke); Object.BorderSizePixel=0; Stroke.Parent=Object;
			Stroke.Destroying:Connect(function() Library.NeonStrokes[Stroke]=nil end);
			Object:GetPropertyChangedSignal('BorderColor3'):Connect(function() UpdateBorderStroke(Object, Stroke) end);
		end;
	end;
	if Properties.Parent then Object.Parent=Properties.Parent end; return Object;
end;

function Library:SetCornersEnabled(Enabled)
	Library.CornersEnabled=not not Enabled;
	for Corner, Radius in pairs(Library.Corners) do
		Corner.CornerRadius=UDim.new(0, Library.CornersEnabled and Radius or 0);
	end;
end;

function Library:SetAnimationsEnabled(Enabled)
	Library.AnimationsEnabled=not not Enabled; Library:RefreshGlow();
end;

function Library:GetNeonSequence()
	local Color=Library.AccentColor; local Bright=Color:Lerp(Color3.new(1, 1, 1), 0.65);
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color),
		ColorSequenceKeypoint.new(0.4, Color),
		ColorSequenceKeypoint.new(0.5, Bright),
		ColorSequenceKeypoint.new(0.6, Color),
		ColorSequenceKeypoint.new(1, Color),
	});
end;

function Library:SetNeonGlow(Enabled)
	Library.NeonGlow=not not Enabled;
	if Library.Configs then Library.Configs.NeonGlow=Library.NeonGlow end;
	for Stroke, Object in pairs(Library.NeonStrokes) do UpdateBorderStroke(Object, Stroke) end;
	Library:RefreshGlow();
end;

function Library:RefreshGlow()
	for Outer, Effect in pairs(Library.GlowEffects) do
		if Effect.Tween then Effect.Tween:Cancel(); Effect.Tween=nil end;
		local Stroke, Gradient=Effect.Stroke, Effect.Gradient; Stroke.Thickness=Library.NeonGlow and 2 or 1;
		Stroke.Color=Library.AccentColor; Gradient.Color=Library:GetNeonSequence(); Gradient.Enabled=false;
		Gradient.Rotation=0; Gradient.Offset=Vector2.zero;
		if Library.NeonGlow then
			Stroke.Color=Color3.new(1, 1, 1); Gradient.Enabled=true;
		end;
		if Library.NeonGlow and Library.AnimationsEnabled and Library.GlowAnimation and Outer.Visible then
			if Library.GlowMode == 'Wave' then
				Effect.Tween=TweenService:Create(Gradient, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation=360 });
			else
				Gradient.Offset=Vector2.new(-1, 0);
				Effect.Tween=TweenService:Create(Gradient, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset=Vector2.new(1, 0) });
			end;
			Effect.Tween:Play();
		end;
	end;
end;


function Library:SetGlowAnimation(Enabled)
	Library.GlowAnimation=not not Enabled;
	Library:RefreshGlow();
end;

function Library:SetGlowMode(Mode)
	assert(Mode == 'Wave' or Mode == 'Flash', 'Glow mode must be Wave or Flash'); Library.GlowMode=Mode;
	Library:RefreshGlow();
end;

function Library:ApplyTextStroke(Inst)
	Inst.TextStrokeTransparency=1;
end;

function Library:CreateLabel(Properties, IsHud)
	local _Instance=Library:Create('TextLabel', {
		BackgroundTransparency=1; Font=Library.Font; TextColor3=Library.FontColor; TextSize=16;
		TextStrokeTransparency=1;
	});
	Library:ApplyTextStroke(_Instance);
	Library:AddToRegistry(_Instance, {
		TextColor3='FontColor';
	}, IsHud); return Library:Create(_Instance, Properties);
end;

function Library:MakeDraggable(Instance, Cutoff)
	Instance.Active=true;
	Instance.InputBegan:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 then
			local ObjPos=Vector2.new(
				Mouse.X - Instance.AbsolutePosition.X,
				Mouse.Y - Instance.AbsolutePosition.Y
			);
			if ObjPos.Y > (Cutoff or 40) then
				return;
			end;
			while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
				Instance.Position=UDim2.new(
					0,
					Mouse.X - ObjPos.X + (Instance.Size.X.Offset * Instance.AnchorPoint.X),
					0,
					Mouse.Y - ObjPos.Y + (Instance.Size.Y.Offset * Instance.AnchorPoint.Y)
				);
				RenderStepped:Wait();
			end;
		end;
	end)
end;

function Library:AddToolTip(InfoStr, HoverInstance)
	local X, Y=Library:GetTextBounds(InfoStr, Library.Font, 14); local Tooltip=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor,
		BorderColor3=Library.OutlineColor,
		Size=UDim2.fromOffset(X + 5, Y + 4),
		ZIndex=100,
		Parent=Library.ScreenGui,
		Visible=false,
	})
	local Label=Library:CreateLabel({
		Position=UDim2.fromOffset(3, 1),
		Size=UDim2.fromOffset(X, Y); TextSize=14; Text=InfoStr,
		TextColor3=Library.FontColor,
		TextXAlignment=Enum.TextXAlignment.Left; ZIndex=Tooltip.ZIndex + 1,
		Parent=Tooltip;
	});
	Library:AddToRegistry(Tooltip, {
		BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
	});
	Library:AddToRegistry(Label, {
		TextColor3='FontColor',
	}); local IsHovering=false
	HoverInstance.MouseEnter:Connect(function()
		if Library:MouseIsOverOpenedFrame() then
			return
		end
		IsHovering=true
		Tooltip.Position=UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
		Tooltip.Visible=true
		while IsHovering do
			RunService.Heartbeat:Wait()
			Tooltip.Position=UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
		end
	end)
	HoverInstance.MouseLeave:Connect(function()
		IsHovering=false
		Tooltip.Visible=false
	end)
end

function Library:OnHighlight(HighlightInstance, Object, Properties, PropertiesDefault)
	local Tween;
	local function Apply(Values)
		if Tween then Tween:Cancel(); Tween=nil end;
		local Reg=Library.RegistryMap[Object]; local Goals={};
		for Property, ColorIdx in pairs(Values) do
			local Value=Library[ColorIdx] or ColorIdx;
			if Reg and Reg.Properties[Property] then Reg.Properties[Property]=ColorIdx end;
			if Library.AnimationsEnabled and typeof(Value) == 'Color3' then Goals[Property]=Value
			else Object[Property]=Value end;
		end;
		if next(Goals) then
			Tween=TweenService:Create(Object, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), Goals); Tween:Play();
		end;
	end;
	HighlightInstance.MouseEnter:Connect(function() Apply(Properties) end);
	HighlightInstance.MouseLeave:Connect(function() Apply(PropertiesDefault) end);
end;

function Library:MouseIsOverOpenedFrame()
	for Frame, _ in next, Library.OpenedFrames do
		local AbsPos, AbsSize=Frame.AbsolutePosition, Frame.AbsoluteSize;
		if Mouse.X >= AbsPos.X and Mouse.X <= AbsPos.X + AbsSize.X
			and Mouse.Y >= AbsPos.Y and Mouse.Y <= AbsPos.Y + AbsSize.Y then
			return true;
		end;
	end;
end;

function Library:IsMouseOverFrame(Frame)
	local AbsPos, AbsSize=Frame.AbsolutePosition, Frame.AbsoluteSize;
	if Mouse.X >= AbsPos.X and Mouse.X <= AbsPos.X + AbsSize.X
		and Mouse.Y >= AbsPos.Y and Mouse.Y <= AbsPos.Y + AbsSize.Y then
		return true;
	end;
end;

function Library:UpdateDependencyBoxes()
	for _, Depbox in next, Library.DependencyBoxes do
		Depbox:Update();
	end;
end;

function Library:MapValue(Value, MinA, MaxA, MinB, MaxB)
	return (1 - ((Value - MinA) / (MaxA - MinA))) * MinB + ((Value - MinA) / (MaxA - MinA)) * MaxB;
end;

function Library:GetTextBounds(Text, Font, Size, Resolution)
	local Bounds=TextService:GetTextSize(Text, Size, Font, Resolution or Vector2.new(1920, 1080))
	return Bounds.X, Bounds.Y
end;

function Library:GetDarkerColor(Color)
	local H, S, V=Color3.toHSV(Color); return Color3.fromHSV(H, S, V / 1.5);
end;
Library.AccentColorDark=Library:GetDarkerColor(Library.AccentColor);

function Library:AddToRegistry(Instance, Properties, IsHud)
	local Idx=#Library.Registry + 1; local Data={
		Instance=Instance; Properties=Properties; Idx=Idx;
	};
	table.insert(Library.Registry, Data);
	Library.RegistryMap[Instance]=Data;
	if IsHud then
		table.insert(Library.HudRegistry, Data);
	end;
end;

function Library:RemoveFromRegistry(Instance)
	local Data=Library.RegistryMap[Instance];
	if Data then
		for Idx=#Library.Registry, 1, -1 do
			if Library.Registry[Idx] == Data then
				table.remove(Library.Registry, Idx);
			end;
		end;
		for Idx=#Library.HudRegistry, 1, -1 do
			if Library.HudRegistry[Idx] == Data then
				table.remove(Library.HudRegistry, Idx);
			end;
		end;
		Library.RegistryMap[Instance]=nil;
	end;
end;

function Library:UpdateColorsUsingRegistry()

	for Idx, Object in next, Library.Registry do
		for Property, ColorIdx in next, Object.Properties do
			if type(ColorIdx) == 'string' then
				Object.Instance[Property]=Library[ColorIdx];
			elseif type(ColorIdx) == 'function' then
				Object.Instance[Property]=ColorIdx()
			end
		end;
	end;
	Library:RefreshGlow();
end;

function Library:GiveSignal(Signal)
	table.insert(Library.Signals, Signal)
end

function Library:Unload()
	if Library.RGBConnection then Library.RGBConnection:Disconnect(); Library.RGBConnection=nil end;
	if Library.WatermarkConnection then Library.WatermarkConnection:Disconnect(); Library.WatermarkConnection=nil end;
	Library.WatermarkRunning=false;
	for Idx=#Library.Signals, 1, -1 do
		local Connection=table.remove(Library.Signals, Idx)
		Connection:Disconnect()
	end
	if Library.OnUnload then
		Library.OnUnload()
	end
	ScreenGui:Destroy()
end

function Library:OnUnload(Callback)
	Library.OnUnload=Callback
end

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(Instance)
	if Library.RegistryMap[Instance] then
		Library:RemoveFromRegistry(Instance);
	end;
end))

local BaseAddons={};

do
	local Funcs={};
	function Funcs:AddColorPicker(Idx, Info)
		local ToggleLabel=self.TextLabel;
		assert(Info.Default, 'AddColorPicker: Missing default value.'); local ColorPicker={
			Value=Info.Default; Transparency=Info.Transparency or 0; Type='ColorPicker';
			Title=type(Info.Title) == 'string' and Info.Title or 'Color picker',
			Callback=Info.Callback or function(Color) end;
		};
		function ColorPicker:SetHSVFromRGB(Color)
			local H, S, V=Color3.toHSV(Color); ColorPicker.Hue=H; ColorPicker.Sat=S; ColorPicker.Vib=V;
		end;
		ColorPicker:SetHSVFromRGB(ColorPicker.Value); local DisplayFrame=Library:Create('Frame', {
			BackgroundColor3=ColorPicker.Value; BorderColor3=Library:GetDarkerColor(ColorPicker.Value);
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(0, 28, 0, 14); ZIndex=6; Parent=ToggleLabel;
		}); local CheckerFrame=Library:Create('ImageLabel', {
			BorderSizePixel=0; Size=UDim2.new(0, 27, 0, 13); ZIndex=5;
			Image='http://www.roblox.com/asset/?id=12977615774'; Visible=not not Info.Transparency;
			Parent=DisplayFrame;
		}); local PickerFrameOuter=Library:Create('Frame', {
			Name='Color'; BackgroundColor3=Color3.new(1, 1, 1); BorderColor3=Color3.new(0, 0, 0);
			Position=UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 18),
			Size=UDim2.fromOffset(230, Info.Transparency and 271 or 253); Visible=false; ZIndex=15;
			Parent=ScreenGui,
		});
		DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
			PickerFrameOuter.Position=UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 18);
		end)
		local PickerFrameInner=Library:Create('Frame', {
			BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=16; Parent=PickerFrameOuter;
		}); local Highlight=Library:Create('Frame', {
			BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Size=UDim2.new(1, 0, 0, 2); ZIndex=17;
			Parent=PickerFrameInner;
		}); local SatVibMapOuter=Library:Create('Frame', {
			BorderColor3=Color3.new(0, 0, 0); Position=UDim2.new(0, 4, 0, 25); Size=UDim2.new(0, 200, 0, 200);
			ZIndex=17; Parent=PickerFrameInner;
		}); local SatVibMapInner=Library:Create('Frame', {
			BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=18; Parent=SatVibMapOuter;
		}); local SatVibMap=Library:Create('ImageLabel', {
			BorderSizePixel=0; Size=UDim2.new(1, 0, 1, 0); ZIndex=18; Image='rbxassetid://4155801252';
			Parent=SatVibMapInner;
		}); local CursorOuter=Library:Create('ImageLabel', {
			AnchorPoint=Vector2.new(0.5, 0.5); Size=UDim2.new(0, 6, 0, 6); BackgroundTransparency=1;
			Image='http://www.roblox.com/asset/?id=9619665977'; ImageColor3=Color3.new(0, 0, 0); ZIndex=19;
			Parent=SatVibMap;
		}); local CursorInner=Library:Create('ImageLabel', {
			Size=UDim2.new(0, CursorOuter.Size.X.Offset - 2, 0, CursorOuter.Size.Y.Offset - 2);
			Position=UDim2.new(0, 1, 0, 1); BackgroundTransparency=1;
			Image='http://www.roblox.com/asset/?id=9619665977'; ZIndex=20; Parent=CursorOuter;
		})
		local HueSelectorOuter=Library:Create('Frame', {
			BorderColor3=Color3.new(0, 0, 0); Position=UDim2.new(0, 208, 0, 25); Size=UDim2.new(0, 15, 0, 200);
			ZIndex=17; Parent=PickerFrameInner;
		}); local HueSelectorInner=Library:Create('Frame', {
			BackgroundColor3=Color3.new(1, 1, 1); BorderSizePixel=0; Size=UDim2.new(1, 0, 1, 0); ZIndex=18;
			Parent=HueSelectorOuter;
		}); local HueCursor=Library:Create('Frame', {
			BackgroundColor3=Color3.new(1, 1, 1); AnchorPoint=Vector2.new(0, 0.5);
			BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, 0, 0, 1); ZIndex=18; Parent=HueSelectorInner;
		}); local HueBoxOuter=Library:Create('Frame', {
			BorderColor3=Color3.new(0, 0, 0); Position=UDim2.fromOffset(4, 228),
			Size=UDim2.new(0.5, -6, 0, 20),
			ZIndex=18,
			Parent=PickerFrameInner;
		}); local HueBoxInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=18,
			Parent=HueBoxOuter;
		});
		Library:Create('UIGradient', {
			Color=ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
			}); Rotation=90; Parent=HueBoxInner;
		}); local HueBox=Library:Create('TextBox', {
			BackgroundTransparency=1; Position=UDim2.new(0, 5, 0, 0); Size=UDim2.new(1, -5, 1, 0);
			Font=Library.Font; PlaceholderColor3=Color3.fromRGB(190, 190, 190); PlaceholderText='Hex color',
			Text='#FFFFFF',
			TextColor3=Library.FontColor; TextSize=14; TextStrokeTransparency=1;
			TextXAlignment=Enum.TextXAlignment.Left; ZIndex=20,
			Parent=HueBoxInner;
		});
		Library:ApplyTextStroke(HueBox); local RgbBoxBase=Library:Create(HueBoxOuter:Clone(), {
			Position=UDim2.new(0.5, 2, 0, 228),
			Size=UDim2.new(0.5, -6, 0, 20),
			Parent=PickerFrameInner
		}); local RgbBox=Library:Create(RgbBoxBase.Frame:FindFirstChild('TextBox'), {
			Text='255, 255, 255',
			PlaceholderText='RGB color',
			TextColor3=Library.FontColor
		}); local TransparencyBoxOuter, TransparencyBoxInner, TransparencyCursor;
		if Info.Transparency then
			TransparencyBoxOuter=Library:Create('Frame', {
				BorderColor3=Color3.new(0, 0, 0); Position=UDim2.fromOffset(4, 251); Size=UDim2.new(1, -8, 0, 15);
				ZIndex=19; Parent=PickerFrameInner;
			}); TransparencyBoxInner=Library:Create('Frame', {
				BackgroundColor3=ColorPicker.Value; BorderColor3=Library.OutlineColor;
				BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=19;
				Parent=TransparencyBoxOuter;
			});
			Library:AddToRegistry(TransparencyBoxInner, { BorderColor3='OutlineColor' });
			Library:Create('ImageLabel', {
				BackgroundTransparency=1; Size=UDim2.new(1, 0, 1, 0);
				Image='http://www.roblox.com/asset/?id=12978095818'; ZIndex=20; Parent=TransparencyBoxInner;
			}); TransparencyCursor=Library:Create('Frame', {
				BackgroundColor3=Color3.new(1, 1, 1); AnchorPoint=Vector2.new(0.5, 0);
				BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(0, 1, 1, 0); ZIndex=21;
				Parent=TransparencyBoxInner;
			});
		end; local DisplayLabel=Library:CreateLabel({
			Size=UDim2.new(1, 0, 0, 14); Position=UDim2.fromOffset(5, 5); TextXAlignment=Enum.TextXAlignment.Left;
			TextSize=14;
			Text=ColorPicker.Title,--Info.Default;
			TextWrapped=false; ZIndex=16; Parent=PickerFrameInner;
		}); local ContextMenu={}
		do
			ContextMenu.Options={}
			ContextMenu.Container=Library:Create('Frame', {
				BorderColor3=Color3.new(),
				ZIndex=14,
				Visible=false,
				Parent=ScreenGui
			})
			ContextMenu.Inner=Library:Create('Frame', {
				BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
				BorderMode=Enum.BorderMode.Inset; Size=UDim2.fromScale(1, 1); ZIndex=15;
				Parent=ContextMenu.Container;
			});
			Library:Create('UIListLayout', {
				Name='Layout',
				FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder;
				Parent=ContextMenu.Inner;
			});
			Library:Create('UIPadding', {
				Name='Padding',
				PaddingLeft=UDim.new(0, 4),
				Parent=ContextMenu.Inner,
			}); local function updateMenuPosition()
				ContextMenu.Container.Position=UDim2.fromOffset(
					(DisplayFrame.AbsolutePosition.X + DisplayFrame.AbsoluteSize.X) + 4,
					DisplayFrame.AbsolutePosition.Y + 1
				)
			end
			local function updateMenuSize()
				local menuWidth=60
				for i, label in next, ContextMenu.Inner:GetChildren() do
					if label:IsA('TextLabel') then
						menuWidth=math.max(menuWidth, label.TextBounds.X)
					end
				end
				ContextMenu.Container.Size=UDim2.fromOffset(
					menuWidth + 8,
					ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
				)
			end
			DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(updateMenuPosition)
			ContextMenu.Inner.Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(updateMenuSize)
			task.spawn(updateMenuPosition)
			task.spawn(updateMenuSize)
			Library:AddToRegistry(ContextMenu.Inner, {
				BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
			});
			function ContextMenu:Show()
				self.Container.Visible=true
			end
			function ContextMenu:Hide()
				self.Container.Visible=false
			end
			function ContextMenu:AddOption(Str, Callback)
				if type(Callback) ~= 'function' then
					Callback=function() end
				end
				local Button=Library:CreateLabel({
					Active=false; Size=UDim2.new(1, 0, 0, 15); TextSize=13; Text=Str; ZIndex=16; Parent=self.Inner;
					TextXAlignment=Enum.TextXAlignment.Left,
				});
				Library:OnHighlight(Button, Button,
					{ TextColor3='AccentColor' },
					{ TextColor3='FontColor' }
				);
				Button.InputBegan:Connect(function(Input)
					if Input.UserInputType ~= Enum.UserInputType.MouseButton1 then
						return
					end
					Callback()
				end)
			end
			ContextMenu:AddOption('Copy color', function()
				Library.ColorClipboard=ColorPicker.Value
				Library:Notify('Copied color!', 2)
			end)
			ContextMenu:AddOption('Paste color', function()
				if not Library.ColorClipboard then
					return Library:Notify('You have not copied a color!', 2)
				end
				ColorPicker:SetValueRGB(Library.ColorClipboard)
			end)
			ContextMenu:AddOption('Copy HEX', function()
				pcall(setclipboard, ColorPicker.Value:ToHex())
				Library:Notify('Copied hex code to clipboard!', 2)
			end)
			ContextMenu:AddOption('Copy RGB', function()
				pcall(setclipboard, table.concat({ math.floor(ColorPicker.Value.R * 255), math.floor(ColorPicker.Value.G * 255), math.floor(ColorPicker.Value.B * 255) }, ', '))
				Library:Notify('Copied RGB values to clipboard!', 2)
			end)
		end
		Library:AddToRegistry(PickerFrameInner, { BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor'; });
		Library:AddToRegistry(Highlight, { BackgroundColor3='AccentColor'; });
		Library:AddToRegistry(SatVibMapInner, { BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor'; });
		Library:AddToRegistry(HueBoxInner, { BackgroundColor3='MainColor'; BorderColor3='OutlineColor'; });
		Library:AddToRegistry(RgbBoxBase.Frame, { BackgroundColor3='MainColor'; BorderColor3='OutlineColor'; });
		Library:AddToRegistry(RgbBox, { TextColor3='FontColor', });
		Library:AddToRegistry(HueBox, { TextColor3='FontColor', }); local SequenceTable={};
		for Hue=0, 1, 0.1 do
			table.insert(SequenceTable, ColorSequenceKeypoint.new(Hue, Color3.fromHSV(Hue, 1, 1)));
		end; local HueSelectorGradient=Library:Create('UIGradient', {
			Color=ColorSequence.new(SequenceTable); Rotation=90; Parent=HueSelectorInner;
		});
		HueBox.FocusLost:Connect(function(enter)
			if enter then
				local success, result=pcall(Color3.fromHex, HueBox.Text)
				if success and typeof(result) == 'Color3' then
					ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib=Color3.toHSV(result)
				end
			end
			ColorPicker:Display()
		end)
		RgbBox.FocusLost:Connect(function(enter)
			if enter then
				local r, g, b=RgbBox.Text:match('(%d+),%s*(%d+),%s*(%d+)')
				if r and g and b then
					ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib=Color3.toHSV(Color3.fromRGB(r, g, b))
				end
			end
			ColorPicker:Display()
		end)
		function ColorPicker:Display()
			ColorPicker.Value=Color3.fromHSV(ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib);
			SatVibMap.BackgroundColor3=Color3.fromHSV(ColorPicker.Hue, 1, 1);
			Library:Create(DisplayFrame, {
				BackgroundColor3=ColorPicker.Value; BackgroundTransparency=ColorPicker.Transparency;
				BorderColor3=Library:GetDarkerColor(ColorPicker.Value);
			});
			if TransparencyBoxInner then
				TransparencyBoxInner.BackgroundColor3=ColorPicker.Value;
				TransparencyCursor.Position=UDim2.new(1 - ColorPicker.Transparency, 0, 0, 0);
			end; CursorOuter.Position=UDim2.new(ColorPicker.Sat, 0, 1 - ColorPicker.Vib, 0);
			HueCursor.Position=UDim2.new(0, 0, ColorPicker.Hue, 0); HueBox.Text='#' .. ColorPicker.Value:ToHex()
			RgbBox.Text=table.concat({ math.floor(ColorPicker.Value.R * 255), math.floor(ColorPicker.Value.G * 255), math.floor(ColorPicker.Value.B * 255) }, ', ')
			Library:SafeCallback(ColorPicker.Callback, ColorPicker.Value);
			Library:SafeCallback(ColorPicker.Changed, ColorPicker.Value);
		end;
		function ColorPicker:OnChanged(Func)
			ColorPicker.Changed=Func;
			Func(ColorPicker.Value)
		end;
		function ColorPicker:Show()
			for Frame, Val in next, Library.OpenedFrames do
				if Frame.Name == 'Color' then
					Frame.Visible=false;
					Library.OpenedFrames[Frame]=nil;
				end;
			end; PickerFrameOuter.Visible=true;
			Library.OpenedFrames[PickerFrameOuter]=true;
		end;
		function ColorPicker:Hide()
			PickerFrameOuter.Visible=false;
			Library.OpenedFrames[PickerFrameOuter]=nil;
		end;
		function ColorPicker:SetValue(HSV, Transparency)
			local Color=Color3.fromHSV(HSV[1], HSV[2], HSV[3]); ColorPicker.Transparency=Transparency or 0;
			ColorPicker:SetHSVFromRGB(Color);
			ColorPicker:Display();
		end;
		function ColorPicker:SetValueRGB(Color, Transparency)
			ColorPicker.Transparency=Transparency or 0;
			ColorPicker:SetHSVFromRGB(Color);
			ColorPicker:Display();
		end;
		SatVibMap.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
					local MinX=SatVibMap.AbsolutePosition.X; local MaxX=MinX + SatVibMap.AbsoluteSize.X;
					local MouseX=math.clamp(Mouse.X, MinX, MaxX); local MinY=SatVibMap.AbsolutePosition.Y;
					local MaxY=MinY + SatVibMap.AbsoluteSize.Y; local MouseY=math.clamp(Mouse.Y, MinY, MaxY);
					ColorPicker.Sat=(MouseX - MinX) / (MaxX - MinX); ColorPicker.Vib=1 - ((MouseY - MinY) / (MaxY - MinY));
					ColorPicker:Display();
					RenderStepped:Wait();
				end;
				Library:AttemptSave();
			end;
		end);
		HueSelectorInner.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
					local MinY=HueSelectorInner.AbsolutePosition.Y; local MaxY=MinY + HueSelectorInner.AbsoluteSize.Y;
					local MouseY=math.clamp(Mouse.Y, MinY, MaxY); ColorPicker.Hue=((MouseY - MinY) / (MaxY - MinY));
					ColorPicker:Display();
					RenderStepped:Wait();
				end;
				Library:AttemptSave();
			end;
		end);
		DisplayFrame.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				if PickerFrameOuter.Visible then
					ColorPicker:Hide()
				else
					ContextMenu:Hide()
					ColorPicker:Show()
				end;
			elseif Input.UserInputType == Enum.UserInputType.MouseButton2 and not Library:MouseIsOverOpenedFrame() then
				ContextMenu:Show()
				ColorPicker:Hide()
			end
		end);
		if TransparencyBoxInner then
			TransparencyBoxInner.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
						local MinX=TransparencyBoxInner.AbsolutePosition.X;
						local MaxX=MinX + TransparencyBoxInner.AbsoluteSize.X; local MouseX=math.clamp(Mouse.X, MinX, MaxX);
						ColorPicker.Transparency=1 - ((MouseX - MinX) / (MaxX - MinX));
						ColorPicker:Display();
						RenderStepped:Wait();
					end;
					Library:AttemptSave();
				end;
			end);
		end;
		Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				local AbsPos, AbsSize=PickerFrameOuter.AbsolutePosition, PickerFrameOuter.AbsoluteSize;
				if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
					or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
					ColorPicker:Hide();
				end;
				if not Library:IsMouseOverFrame(ContextMenu.Container) then
					ContextMenu:Hide()
				end
			end;
			if Input.UserInputType == Enum.UserInputType.MouseButton2 and ContextMenu.Container.Visible then
				if not Library:IsMouseOverFrame(ContextMenu.Container) and not Library:IsMouseOverFrame(DisplayFrame) then
					ContextMenu:Hide()
				end
			end
		end))
		ColorPicker:Display(); ColorPicker.DisplayFrame=DisplayFrame
		Options[Idx]=ColorPicker; return self;
	end;
	function Funcs:AddKeyPicker(Idx, Info)
		local ParentObj=self; local ToggleLabel=self.TextLabel; local Container=self.Container;
		assert(Info.Default, 'AddKeyPicker: Missing default value.'); local KeyPicker={
			Value=Info.Default; Toggled=false;
			Mode=Info.Mode or 'Toggle'; -- Always, Toggle, Hold
			Type='KeyPicker'; Callback=Info.Callback or function(Value) end;
			ChangedCallback=Info.ChangedCallback or function(New) end; SyncToggleState=Info.SyncToggleState or false;
			Name=Info.Text or Idx; Toggle=Info.SyncToggleState and ParentObj or nil;
		};
		if KeyPicker.SyncToggleState then
			KeyPicker.Toggled=ParentObj.Value or false; KeyPicker.Mode='Toggle'; Info.Modes={ 'Toggle' }
			Info.Mode='Toggle'
		end
		local PickOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(0, 28, 0, 15);
			ZIndex=6; Parent=ToggleLabel;
		}); local PickInner=Library:Create('Frame', {
			BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=7; Parent=PickOuter;
		});
		Library:AddToRegistry(PickInner, {
			BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
		}); local DisplayLabel=Library:CreateLabel({
			Size=UDim2.new(1, 0, 1, 0); TextSize=13; Text=Info.Default; TextWrapped=true; ZIndex=8;
			Parent=PickInner;
		}); local ModeSelectOuter=Library:Create('Frame', {
			BorderColor3=Color3.new(0, 0, 0);
			Position=UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1);
			Size=UDim2.new(0, 60, 0, 45 + 2); Visible=false; ZIndex=14; Parent=ScreenGui;
		});
		ToggleLabel:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
			ModeSelectOuter.Position=UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1);
		end); local ModeSelectInner=Library:Create('Frame', {
			BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=15; Parent=ModeSelectOuter;
		});
		Library:AddToRegistry(ModeSelectInner, {
			BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
		});
		Library:Create('UIListLayout', {
			FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder;
			Parent=ModeSelectInner;
		}); local ContainerLabel=Library:CreateLabel({
			TextXAlignment=Enum.TextXAlignment.Left; Size=UDim2.new(1, 0, 0, 18); TextSize=13; Visible=false;
			ZIndex=110; Parent=Library.KeybindContainer;
		},  true); local Modes=Info.Modes or { 'Always', 'Toggle', 'Hold' }; local ModeButtons={};
		for Idx, Mode in next, Modes do
			local ModeButton={}; local Label=Library:CreateLabel({
				Active=false; Size=UDim2.new(1, 0, 0, 15); TextSize=13; Text=Mode; ZIndex=16;
				Parent=ModeSelectInner;
			});
			function ModeButton:Select()
				for _, Button in next, ModeButtons do
					Button:Deselect();
				end; KeyPicker.Mode=Mode; Label.TextColor3=Library.AccentColor;
				Library.RegistryMap[Label].Properties.TextColor3='AccentColor'; ModeSelectOuter.Visible=false;
			end;
			function ModeButton:Deselect()
				KeyPicker.Mode=nil; Label.TextColor3=Library.FontColor;
				Library.RegistryMap[Label].Properties.TextColor3='FontColor';
			end;
			Label.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 then
					ModeButton:Select();
					Library:AttemptSave();
				end;
			end);
			if Mode == KeyPicker.Mode then
				ModeButton:Select();
			end;
			ModeButtons[Mode]=ModeButton;
		end;
		function KeyPicker:Update()
			local State=KeyPicker:GetState();
			ContainerLabel.Text=string.format('[%s] %s (%s)', KeyPicker.Value, Info.Text, KeyPicker.Mode);
			ContainerLabel.Visible=KeyPicker.SyncToggleState and KeyPicker.Value ~= 'None' and not Info.NoUI;
			ContainerLabel.TextColor3=State and Library.AccentColor or Library.FontColor;
			Library.RegistryMap[ContainerLabel].Properties.TextColor3=State and 'AccentColor' or 'FontColor';
			local YSize=0
			local XSize=0
			for _, Label in next, Library.KeybindContainer:GetChildren() do
				if Label:IsA('TextLabel') and Label.Visible then
					YSize=YSize + 18;
					if (Label.TextBounds.X > XSize) then
						XSize=Label.TextBounds.X
					end
				end;
			end; Library.KeybindFrame.Size=UDim2.new(0, math.max(XSize + 10, 210), 0, YSize + 23)
			Library.KeybindFrame.Visible=Library.ShowKeybindList and YSize > 0;
		end;
		function KeyPicker:GetState()
			if KeyPicker.Mode == 'Always' then
				return true;
			elseif KeyPicker.Mode == 'Hold' then
				if KeyPicker.Value == 'None' then
					return false;
				end
				local Key=KeyPicker.Value;
				if Key == 'MouseButtonX1' or Key == 'MouseButtonX2' then return KeyPicker.Held == true end;
				if Key == 'MB1' or Key == 'MB2' then
					return Key == 'MB1' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
						or Key == 'MB2' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2);
				else
					return InputService:IsKeyDown(Enum.KeyCode[KeyPicker.Value]);
				end;
			else
				return KeyPicker.Toggled;
			end;
		end;
		function KeyPicker:SetValue(Data)
			local Key, Mode=Data[1], Data[2]; DisplayLabel.Text=Key; KeyPicker.Value=Key;
			ModeButtons[Mode]:Select();
			KeyPicker:Update();
		end;
		function KeyPicker:OnClick(Callback)
			KeyPicker.Clicked=Callback
		end
		function KeyPicker:OnChanged(Callback)
			KeyPicker.Changed=Callback
			Callback(KeyPicker.Value)
		end
		if ParentObj.Addons then
			table.insert(ParentObj.Addons, KeyPicker)
		end
		function KeyPicker:DoClick()
			if ParentObj.Type == 'Toggle' and KeyPicker.SyncToggleState then
				ParentObj:SetValue(not ParentObj.Value)
			end
			Library:SafeCallback(KeyPicker.Callback, KeyPicker.Toggled)
			Library:SafeCallback(KeyPicker.Clicked, KeyPicker.Toggled)
		end
		local Picking=false;
		PickOuter.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				if KeyPicker.Held then
					KeyPicker.Held=false; KeyPicker.HeldKey=nil;
					Library:SafeCallback(KeyPicker.Callback, false);
				end; Picking=true; Library.PickingKey=true; DisplayLabel.Text=''; local Break; local Text='';
				task.spawn(function()
					while (not Break) do
						if Text == '...' then
							Text='';
						end; Text=Text .. '.'; DisplayLabel.Text=Text;
						wait(0.4);
					end;
				end);
				wait(0.2); local Event; Event=InputService.InputBegan:Connect(function(Input)
					if Info.KeyboardOnly and Input.UserInputType ~= Enum.UserInputType.Keyboard then return end;
					local Key;
					if Input.UserInputType == Enum.UserInputType.Keyboard then
						Key=Input.KeyCode.Name;
					elseif Input.UserInputType == Enum.UserInputType.MouseButton1 then
						Key='MB1';
					elseif Input.UserInputType == Enum.UserInputType.MouseButton2 then
						Key='MB2';
					elseif Input.UserInputType.Name == 'MouseButtonX1' or Input.UserInputType.Name == 'MouseButtonX2' then
						Key=Input.UserInputType.Name;
					end; if not Key then return end; Break=true; Picking=false; Library.PickingKey=false; DisplayLabel.Text=Key; KeyPicker.Value=Key;
					KeyPicker:Update();
					Library:SafeCallback(KeyPicker.ChangedCallback, Input.KeyCode or Input.UserInputType)
					Library:SafeCallback(KeyPicker.Changed, Input.KeyCode or Input.UserInputType)
					Library:AttemptSave();
					Event:Disconnect();
				end);
			elseif Input.UserInputType == Enum.UserInputType.MouseButton2 and not Library:MouseIsOverOpenedFrame() then
				ModeSelectOuter.Visible=true;
			end;
		end); local function MatchesKey(Input, Key)
			if Key == 'MouseButtonX1' or Key == 'MouseButtonX2' then return Input.UserInputType.Name == Key end;
			if Key == 'MB1' then return Input.UserInputType == Enum.UserInputType.MouseButton1 end;
			if Key == 'MB2' then return Input.UserInputType == Enum.UserInputType.MouseButton2 end;
			return Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == Key;
		end;
		Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
			if Processed or Library.PickingKey or InputService:GetFocusedTextBox() then return end;
			if not Picking and KeyPicker.Mode == 'Hold' and not KeyPicker.Held and MatchesKey(Input, KeyPicker.Value) then
				KeyPicker.Held=true; KeyPicker.HeldKey=KeyPicker.Value;
				Library:SafeCallback(KeyPicker.Callback, true);
			end;
			if (not Picking) then
				if KeyPicker.Mode == 'Toggle' and MatchesKey(Input, KeyPicker.Value) then
					KeyPicker.Toggled=not KeyPicker.Toggled; KeyPicker:DoClick()
				end;
				KeyPicker:Update();
			end;
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				local AbsPos, AbsSize=ModeSelectOuter.AbsolutePosition, ModeSelectOuter.AbsoluteSize;
				if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
					or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
					ModeSelectOuter.Visible=false;
				end;
			end;
		end))
		Library:GiveSignal(InputService.InputEnded:Connect(function(Input)
			if KeyPicker.Held and MatchesKey(Input, KeyPicker.HeldKey) then
				KeyPicker.Held=false; KeyPicker.HeldKey=nil;
				Library:SafeCallback(KeyPicker.Callback, false);
			end;
			if (not Picking) then
				KeyPicker:Update();
			end;
		end))
		Library.Keybinds[Idx]=KeyPicker;
		KeyPicker:Update();
		Options[Idx]=KeyPicker; return self;
	end; BaseAddons.__index=Funcs; BaseAddons.__namecall=function(Table, Key, ...)
		return Funcs[Key](...);
	end;
end;

local BaseGroupbox={};

do
	local Funcs={};
	function Funcs:AddBlank(Size)
		local Groupbox=self; local Container=Groupbox.Container;
		Library:Create('Frame', {
			BackgroundTransparency=1; Size=UDim2.new(1, 0, 0, Size); ZIndex=1; Parent=Container;
		});
	end;
	function Funcs:AddLabel(Text, DoesWrap)
		local Label={}; local Groupbox=self; local Container=Groupbox.Container;
		local TextLabel=Library:CreateLabel({
			Size=UDim2.new(1, -4, 0, 15); TextSize=14; Text=Text; TextWrapped=DoesWrap or false,
			TextXAlignment=Enum.TextXAlignment.Left; ZIndex=5; Parent=Container;
		});
		if DoesWrap then
			local Y=select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
			TextLabel.Size=UDim2.new(1, -4, 0, Y)
		else
			Library:Create('UIListLayout', {
				Padding=UDim.new(0, 4); FillDirection=Enum.FillDirection.Horizontal;
				HorizontalAlignment=Enum.HorizontalAlignment.Right; SortOrder=Enum.SortOrder.LayoutOrder;
				Parent=TextLabel;
			});
		end
		Label.TextLabel=TextLabel; Label.Container=Container;
		function Label:SetText(Text)
			TextLabel.Text=Text
			if DoesWrap then
				local Y=select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
				TextLabel.Size=UDim2.new(1, -4, 0, Y)
			end
			Groupbox:Resize();
		end
		if (not DoesWrap) then
			setmetatable(Label, BaseAddons);
		end
		Groupbox:AddBlank(5);
		Groupbox:Resize(); return Label;
	end;
	function Funcs:AddButton(...)
		local Button={}; local function ProcessButtonParams(Class, Obj, ...)
			local Props=select(1, ...)
			if type(Props) == 'table' then
				Obj.Text=Props.Text
				Obj.Func=Props.Func
				Obj.DoubleClick=Props.DoubleClick
				Obj.Tooltip=Props.Tooltip
			else
				Obj.Text=select(1, ...)
				Obj.Func=select(2, ...)
			end
			assert(type(Obj.Func) == 'function', 'AddButton: `Func` callback is missing.');
		end
		ProcessButtonParams('Button', Button, ...)
		local Groupbox=self; local Container=Groupbox.Container; local function CreateBaseButton(Button)
			local Outer=Library:Create('Frame', {
				BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, -4, 0, 20);
				ZIndex=5;
			}); local Inner=Library:Create('Frame', {
				BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
				BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=Outer;
			}); local Label=Library:CreateLabel({
				Size=UDim2.new(1, 0, 1, 0); TextSize=14; Text=Button.Text; ZIndex=6; Parent=Inner;
			});
			Library:Create('UIGradient', {
				Color=ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
				}); Rotation=90; Parent=Inner;
			});
			Library:AddToRegistry(Outer, {
				BorderColor3='Black';
			});
			Library:AddToRegistry(Inner, {
				BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
			});
			Library:OnHighlight(Outer, Outer,
				{ BorderColor3='AccentColor' },
				{ BorderColor3='Black' }
			); return Outer, Inner, Label
		end
		local function InitEvents(Button)
			local function WaitForEvent(event, timeout, validator)
				local bindable=Instance.new('BindableEvent')
				local connection=event:Once(function(...)
					if type(validator) == 'function' and validator(...) then
						bindable:Fire(true)
					else
						bindable:Fire(false)
					end
				end)
				task.delay(timeout, function()
					connection:disconnect()
					bindable:Fire(false)
				end)
				return bindable.Event:Wait()
			end
			local function ValidateClick(Input)
				if Library:MouseIsOverOpenedFrame() then
					return false
				end
				if Input.UserInputType ~= Enum.UserInputType.MouseButton1 then
					return false
				end
				return true
			end
			Button.Outer.InputBegan:Connect(function(Input)
				if not ValidateClick(Input) then return end
				if Button.Locked then return end
				if Button.DoubleClick then
					Library:RemoveFromRegistry(Button.Label)
					Library:AddToRegistry(Button.Label, { TextColor3='AccentColor' })
					Button.Label.TextColor3=Library.AccentColor
					Button.Label.Text='Are you sure?'
					Button.Locked=true
					local clicked=WaitForEvent(Button.Outer.InputBegan, 0.5, ValidateClick)
					Library:RemoveFromRegistry(Button.Label)
					Library:AddToRegistry(Button.Label, { TextColor3='FontColor' })
					Button.Label.TextColor3=Library.FontColor
					Button.Label.Text=Button.Text
					task.defer(rawset, Button, 'Locked', false)
					if clicked then
						Library:SafeCallback(Button.Func)
					end
					return
				end
				Library:SafeCallback(Button.Func);
			end)
		end
		Button.Outer, Button.Inner, Button.Label=CreateBaseButton(Button)
		Button.Outer.Parent=Container
		InitEvents(Button)
		function Button:AddTooltip(tooltip)
			if type(tooltip) == 'string' then
				Library:AddToolTip(tooltip, self.Outer)
			end
			return self
		end
		function Button:AddButton(...)
			local SubButton={}
			ProcessButtonParams('SubButton', SubButton, ...)
			self.Outer.Size=UDim2.new(0.5, -2, 0, 20)
			SubButton.Outer, SubButton.Inner, SubButton.Label=CreateBaseButton(SubButton)
			SubButton.Outer.Position=UDim2.new(1, 3, 0, 0)
			SubButton.Outer.Size=UDim2.fromOffset(self.Outer.AbsoluteSize.X - 2, self.Outer.AbsoluteSize.Y)
			SubButton.Outer.Parent=self.Outer
			function SubButton:AddTooltip(tooltip)
				if type(tooltip) == 'string' then
					Library:AddToolTip(tooltip, self.Outer)
				end
				return SubButton
			end
			if type(SubButton.Tooltip) == 'string' then
				SubButton:AddTooltip(SubButton.Tooltip)
			end
			InitEvents(SubButton)
			return SubButton
		end
		if type(Button.Tooltip) == 'string' then
			Button:AddTooltip(Button.Tooltip)
		end
		Groupbox:AddBlank(5);
		Groupbox:Resize(); return Button;
	end;
	function Funcs:AddDivider()
		local Groupbox=self; local Container=self.Container
		local Divider={
			Type='Divider',
		}
		Groupbox:AddBlank(2); local DividerOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, -4, 0, 5);
			ZIndex=5; Parent=Container;
		}); local DividerInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=DividerOuter;
		});
		Library:AddToRegistry(DividerOuter, {
			BorderColor3='Black';
		});
		Library:AddToRegistry(DividerInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		});
		Groupbox:AddBlank(9);
		Groupbox:Resize();
	end
	function Funcs:AddInput(Idx, Info)
		assert(Info.Text, 'AddInput: Missing `Text` string.')
		local Textbox={
			Value=Info.Default or ''; Numeric=Info.Numeric or false; Finished=Info.Finished or false;
			Type='Input'; Callback=Info.Callback or function(Value) end;
		}; local Groupbox=self; local Container=Groupbox.Container; local InputLabel=Library:CreateLabel({
			Size=UDim2.new(1, 0, 0, 15); TextSize=14; Text=Info.Text; TextXAlignment=Enum.TextXAlignment.Left;
			ZIndex=5; Parent=Container;
		});
		Groupbox:AddBlank(1); local TextBoxOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, -4, 0, 20);
			ZIndex=5; Parent=Container;
		}); local TextBoxInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=TextBoxOuter;
		});
		Library:AddToRegistry(TextBoxInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		});
		Library:OnHighlight(TextBoxOuter, TextBoxOuter,
			{ BorderColor3='AccentColor' },
			{ BorderColor3='Black' }
		);
		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, TextBoxOuter)
		end
		Library:Create('UIGradient', {
			Color=ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
			}); Rotation=90; Parent=TextBoxInner;
		}); local Container=Library:Create('Frame', {
			BackgroundTransparency=1; ClipsDescendants=true; Position=UDim2.new(0, 5, 0, 0);
			Size=UDim2.new(1, -5, 1, 0); ZIndex=7; Parent=TextBoxInner;
		})
		local Box=Library:Create('TextBox', {
			BackgroundTransparency=1; Position=UDim2.fromOffset(0, 0),
			Size=UDim2.fromScale(5, 1),
			Font=Library.Font; PlaceholderColor3=Color3.fromRGB(190, 190, 190);
			PlaceholderText=Info.Placeholder or ''; Text=Info.Default or ''; TextColor3=Library.FontColor;
			TextSize=14; TextStrokeTransparency=1; TextXAlignment=Enum.TextXAlignment.Left; ZIndex=7;
			Parent=Container;
		});
		Library:ApplyTextStroke(Box);
		function Textbox:SetValue(Text)
			if Info.MaxLength and #Text > Info.MaxLength then
				Text=Text:sub(1, Info.MaxLength);
			end;
			if Textbox.Numeric then
				if (not tonumber(Text)) and Text:len() > 0 then
					Text=Textbox.Value
				end
			end
			Textbox.Value=Text; Box.Text=Text;
			Library:SafeCallback(Textbox.Callback, Textbox.Value);
			Library:SafeCallback(Textbox.Changed, Textbox.Value);
		end;
		if Textbox.Finished then
			Box.FocusLost:Connect(function(enter)
				if not enter then return end
				Textbox:SetValue(Box.Text);
				Library:AttemptSave();
			end)
		else
			Box:GetPropertyChangedSignal('Text'):Connect(function()
				Textbox:SetValue(Box.Text);
				Library:AttemptSave();
			end);
		end
		local function Update()
			local PADDING=2
			local reveal=Container.AbsoluteSize.X
			if not Box:IsFocused() or Box.TextBounds.X <= reveal - 2 * PADDING then
				Box.Position=UDim2.new(0, PADDING, 0, 0)
			else
				local cursor=Box.CursorPosition
				if cursor ~= -1 then
					local subtext=string.sub(Box.Text, 1, cursor-1)
					local width=TextService:GetTextSize(subtext, Box.TextSize, Box.Font, Vector2.new(math.huge, math.huge)).X
					local currentCursorPos=Box.Position.X.Offset + width
					if currentCursorPos < PADDING then
						Box.Position=UDim2.fromOffset(PADDING-width, 0)
					elseif currentCursorPos > reveal - PADDING - 1 then
						Box.Position=UDim2.fromOffset(reveal-width-PADDING-1, 0)
					end
				end
			end
		end
		task.spawn(Update)
		Box:GetPropertyChangedSignal('Text'):Connect(Update)
		Box:GetPropertyChangedSignal('CursorPosition'):Connect(Update)
		Box.FocusLost:Connect(Update)
		Box.Focused:Connect(Update)
		Library:AddToRegistry(Box, {
			TextColor3='FontColor';
		});
		function Textbox:OnChanged(Func)
			Textbox.Changed=Func;
			Func(Textbox.Value);
		end;
		Groupbox:AddBlank(5);
		Groupbox:Resize();
		Options[Idx]=Textbox; return Textbox;
	end;
	function Funcs:AddToggle(Idx, Info)
		assert(Info.Text, 'AddInput: Missing `Text` string.')
		local Toggle={
			Id=Idx; Value=Info.Default or false; Type='Toggle'; Callback=Info.Callback or function(Value) end;
			Addons={},
			Risky=Info.Risky,
		}; local Groupbox=self; local Container=Groupbox.Container; local ToggleOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(0, 13, 0, 13);
			ZIndex=5; Parent=Container;
		});
		Library:AddToRegistry(ToggleOuter, {
			BorderColor3='Black';
		}); local ToggleInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=ToggleOuter;
		});
		Library:AddToRegistry(ToggleInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		}); local ToggleLabel=Library:CreateLabel({
			Size=UDim2.new(0, 216, 1, 0); Position=UDim2.new(1, 6, 0, 0); TextSize=14; Text=Info.Text;
			TextXAlignment=Enum.TextXAlignment.Left; ZIndex=6; Parent=ToggleInner;
		});
		Library:Create('UIListLayout', {
			Padding=UDim.new(0, 4); FillDirection=Enum.FillDirection.Horizontal;
			HorizontalAlignment=Enum.HorizontalAlignment.Right; SortOrder=Enum.SortOrder.LayoutOrder;
			Parent=ToggleLabel;
		}); local ToggleRegion=Library:Create('Frame', {
			BackgroundTransparency=1; Size=UDim2.new(0, 170, 1, 0); ZIndex=8; Parent=ToggleOuter;
		});
		Library:OnHighlight(ToggleRegion, ToggleOuter,
			{ BorderColor3='AccentColor' },
			{ BorderColor3='Black' }
		);
		function Toggle:UpdateColors()
			Toggle:Display();
		end;
		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, ToggleRegion)
		end
		local ToggleTween; local Displayed=false;
		function Toggle:Display()
			local Color=Toggle.Value and Library.AccentColor or Library.MainColor;
			if ToggleTween then ToggleTween:Cancel(); ToggleTween=nil end;
			if Displayed and Library.AnimationsEnabled then
				ToggleTween=TweenService:Create(ToggleInner, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3=Color }); ToggleTween:Play();
			else ToggleInner.BackgroundColor3=Color end;
			Displayed=true; ToggleInner.BorderColor3=Toggle.Value and Library.AccentColorDark or Library.OutlineColor;
			Library.RegistryMap[ToggleInner].Properties.BackgroundColor3=Toggle.Value and 'AccentColor' or 'MainColor';
			Library.RegistryMap[ToggleInner].Properties.BorderColor3=Toggle.Value and 'AccentColorDark' or 'OutlineColor';
		end;
		function Toggle:OnChanged(Func)
			Toggle.Changed=Func;
			Func(Toggle.Value);
		end;
		function Toggle:SetValue(Bool)
			Bool=(not not Bool); Toggle.Value=Bool;
			Toggle:Display();
			for _, Addon in next, Toggle.Addons do
				if Addon.Type == 'KeyPicker' and Addon.SyncToggleState then
					Addon.Toggled=Bool
					Addon:Update()
				end
			end
			Library:SafeCallback(Toggle.Callback, Toggle.Value);
			Library:SafeCallback(Toggle.Changed, Toggle.Value);
			Library:UpdateDependencyBoxes();
		end;
		ToggleRegion.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				Toggle:SetValue(not Toggle.Value) -- Why was it not like this from the start?
				Library:AttemptSave();
			end;
		end);
		if Toggle.Risky then
			Library:RemoveFromRegistry(ToggleLabel)
			ToggleLabel.TextColor3=Library.RiskColor
			Library:AddToRegistry(ToggleLabel, { TextColor3='RiskColor' })
		end
		Toggle:Display();
		Groupbox:AddBlank(Info.BlankSize or 5 + 2);
		Groupbox:Resize(); Toggle.TextLabel=ToggleLabel; Toggle.Container=Container;
		setmetatable(Toggle, BaseAddons);
		Toggles[Idx]=Toggle;
		Library:UpdateDependencyBoxes(); return Toggle;
	end;
	function Funcs:AddSlider(Idx, Info)
		assert(Info.Default, 'AddSlider: Missing default value.');
		assert(Info.Text, 'AddSlider: Missing slider text.');
		assert(Info.Min, 'AddSlider: Missing minimum value.');
		assert(Info.Max, 'AddSlider: Missing maximum value.');
		assert(Info.Rounding, 'AddSlider: Missing rounding value.'); local Slider={
			Value=Info.Default; Min=Info.Min; Max=Info.Max; Rounding=Info.Rounding; MaxSize=1; Type='Slider';
			Callback=Info.Callback or function(Value) end;
		}; local Groupbox=self; local Container=Groupbox.Container;
		if not Info.Compact then
			Library:CreateLabel({
				Size=UDim2.new(1, 0, 0, 10); TextSize=14; Text=Info.Text; TextXAlignment=Enum.TextXAlignment.Left;
				TextYAlignment=Enum.TextYAlignment.Bottom; ZIndex=5; Parent=Container;
			});
			Groupbox:AddBlank(3);
		end
		local SliderOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, -4, 0, 13);
			ZIndex=5; Parent=Container;
		});
		Library:AddToRegistry(SliderOuter, {
			BorderColor3='Black';
		}); local SliderInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=SliderOuter;
		});
		Library:AddToRegistry(SliderInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		}); local Fill=Library:Create('Frame', {
			BackgroundColor3=Library.AccentColor; BorderColor3=Library.AccentColorDark; Size=UDim2.new(0, 0, 1, 0);
			ZIndex=7; Parent=SliderInner;
		});
		Library:AddToRegistry(Fill, {
			BackgroundColor3='AccentColor'; BorderColor3='AccentColorDark';
		}); local HideBorderRight=Library:Create('Frame', {
			BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Position=UDim2.new(1, 0, 0, 0);
			Size=UDim2.new(0, 1, 1, 0); ZIndex=8; Parent=Fill;
		});
		Library:AddToRegistry(HideBorderRight, {
			BackgroundColor3='AccentColor';
		}); local DisplayLabel=Library:CreateLabel({
			Size=UDim2.new(1, 0, 1, 0); TextSize=14; Text='Infinite'; ZIndex=9; Parent=SliderInner;
		});
		Library:OnHighlight(SliderOuter, SliderOuter,
			{ BorderColor3='AccentColor' },
			{ BorderColor3='Black' }
		);
		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, SliderOuter)
		end
		function Slider:UpdateColors()
			Fill.BackgroundColor3=Library.AccentColor; Fill.BorderColor3=Library.AccentColorDark;
		end;
		function Slider:Display()
			local Suffix=Info.Suffix or '';
			if Info.Compact then
				DisplayLabel.Text=Info.Text .. ': ' .. Slider.Value .. Suffix
			elseif Info.HideMax then
				DisplayLabel.Text=string.format('%s', Slider.Value .. Suffix)
			else
				DisplayLabel.Text=string.format('%s/%s', Slider.Value .. Suffix, Slider.Max .. Suffix);
			end
			local X=Slider.Max == Slider.Min and 0 or math.ceil(Library:MapValue(Slider.Value, Slider.Min, Slider.Max, 0, Slider.MaxSize));
			Fill.Size=UDim2.new(X / Slider.MaxSize, 0, 1, 0);
			HideBorderRight.Visible=not (X == Slider.MaxSize or X == 0);
		end;
		function Slider:OnChanged(Func)
			Slider.Changed=Func;
			Func(Slider.Value);
		end; local function Round(Value)
			if Slider.Rounding == 0 then
				return math.floor(Value);
			end; return tonumber(string.format('%.' .. Slider.Rounding .. 'f', Value))
		end;
		function Slider:GetValueFromXOffset(X)
			return Round(Library:MapValue(X, 0, Slider.MaxSize, Slider.Min, Slider.Max));
		end;
		function Slider:SetValue(Str)
			local Num=tonumber(Str);
			if (not Num) then
				return;
			end; Num=math.clamp(Num, Slider.Min, Slider.Max); Slider.Value=Num;
			Slider:Display();
			Library:SafeCallback(Slider.Callback, Slider.Value);
			Library:SafeCallback(Slider.Changed, Slider.Value);
		end;
		SliderInner.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				local mPos=Mouse.X; local gPos=Fill.Size.X.Scale * Slider.MaxSize;
				local Diff=mPos - (Fill.AbsolutePosition.X + gPos);
				while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
					local nMPos=Mouse.X; local nX=math.clamp(gPos + (nMPos - mPos) + Diff, 0, Slider.MaxSize);
					local nValue=Slider:GetValueFromXOffset(nX); local OldValue=Slider.Value; Slider.Value=nValue;
					Slider:Display();
					if nValue ~= OldValue then
						Library:SafeCallback(Slider.Callback, Slider.Value);
						Library:SafeCallback(Slider.Changed, Slider.Value);
					end;
					RenderStepped:Wait();
				end;
				Library:AttemptSave();
			end;
		end); Slider.MaxSize=math.max(1, SliderInner.AbsoluteSize.X);
		SliderInner:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			Slider.MaxSize=math.max(1, SliderInner.AbsoluteSize.X);
			Slider:Display();
		end);
		Slider:Display();
		Groupbox:AddBlank(Info.BlankSize or 6);
		Groupbox:Resize();
		Options[Idx]=Slider; return Slider;
	end;
	function Funcs:AddDropdown(Idx, Info)
		if Info.SpecialType == 'Player' then
			Info.Values=GetPlayersString(); Info.AllowNull=true;
		elseif Info.SpecialType == 'Team' then
			Info.Values=GetTeamsString(); Info.AllowNull=true;
		end;
		assert(Info.Values, 'AddDropdown: Missing dropdown value list.');
		assert(Info.AllowNull or Info.Default, 'AddDropdown: Missing default value. Pass `AllowNull` as true if this was intentional.')
		if (not Info.Text) then
			Info.Compact=true;
		end; local Dropdown={
			Values=Info.Values; Value=Info.Multi and {}; Multi=Info.Multi; Type='Dropdown';
			SpecialType=Info.SpecialType; -- can be either 'Player' or 'Team'
			Callback=Info.Callback or function(Value) end;
		}; local Groupbox=self; local Container=Groupbox.Container; local RelativeOffset=0;
		if not Info.Compact then
			local DropdownLabel=Library:CreateLabel({
				Size=UDim2.new(1, 0, 0, 10); TextSize=14; Text=Info.Text; TextXAlignment=Enum.TextXAlignment.Left;
				TextYAlignment=Enum.TextYAlignment.Bottom; ZIndex=5; Parent=Container;
			});
			Groupbox:AddBlank(3);
		end
		for _, Element in next, Container:GetChildren() do
			if not Element:IsA('UIListLayout') then
				RelativeOffset=RelativeOffset + Element.Size.Y.Offset;
			end;
		end; local DropdownOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(1, -4, 0, 20);
			ZIndex=5; Parent=Container;
		});
		Library:AddToRegistry(DropdownOuter, {
			BorderColor3='Black';
		}); local DropdownInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 1, 0); ZIndex=6; Parent=DropdownOuter;
		});
		Library:AddToRegistry(DropdownInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		});
		Library:Create('UIGradient', {
			Color=ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1))
			}); Rotation=90; Parent=DropdownInner;
		}); local DropdownArrow=Library:Create('ImageLabel', {
			AnchorPoint=Vector2.new(0, 0.5); BackgroundTransparency=1; Position=UDim2.new(1, -16, 0.5, 0);
			Size=UDim2.new(0, 12, 0, 12); Image='http://www.roblox.com/asset/?id=6282522798'; ZIndex=8;
			Parent=DropdownInner;
		}); local ItemList=Library:CreateLabel({
			Position=UDim2.new(0, 5, 0, 0); Size=UDim2.new(1, -5, 1, 0); TextSize=14;
			Text='--';
			TextXAlignment=Enum.TextXAlignment.Left; TextWrapped=true; ZIndex=7; Parent=DropdownInner;
		});
		Library:OnHighlight(DropdownOuter, DropdownOuter,
			{ BorderColor3='AccentColor' },
			{ BorderColor3='Black' }
		);
		if type(Info.Tooltip) == 'string' then
			Library:AddToolTip(Info.Tooltip, DropdownOuter)
		end
		local MAX_DROPDOWN_ITEMS=8; local ListOuter=Library:Create('Frame', {
			BackgroundColor3=Color3.new(0, 0, 0); BorderColor3=Color3.new(0, 0, 0); ZIndex=20; Visible=false;
			Parent=ScreenGui;
		}); local function RecalculateListPosition()
			ListOuter.Position=UDim2.fromOffset(DropdownOuter.AbsolutePosition.X, DropdownOuter.AbsolutePosition.Y + DropdownOuter.Size.Y.Offset + 1);
		end; local function RecalculateListSize(YSize)
			ListOuter.Size=UDim2.fromOffset(DropdownOuter.AbsoluteSize.X, YSize or (MAX_DROPDOWN_ITEMS * 20 + 2))
		end;
		RecalculateListPosition();
		RecalculateListSize();
		DropdownOuter:GetPropertyChangedSignal('AbsolutePosition'):Connect(RecalculateListPosition);
		local ListInner=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
			BorderMode=Enum.BorderMode.Inset; BorderSizePixel=0; Size=UDim2.new(1, 0, 1, 0); ZIndex=21;
			Parent=ListOuter;
		});
		Library:AddToRegistry(ListInner, {
			BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
		}); local Scrolling=Library:Create('ScrollingFrame', {
			BackgroundTransparency=1; BorderSizePixel=0; CanvasSize=UDim2.new(0, 0, 0, 0);
			Size=UDim2.new(1, 0, 1, 0); ZIndex=21; Parent=ListInner;
			TopImage='rbxasset://textures/ui/Scroll/scroll-middle.png',
			BottomImage='rbxasset://textures/ui/Scroll/scroll-middle.png',
			ScrollBarThickness=3,
			ScrollBarImageColor3=Library.AccentColor,
		});
		Library:AddToRegistry(Scrolling, {
			ScrollBarImageColor3='AccentColor'
		})
		Library:Create('UIListLayout', {
			Padding=UDim.new(0, 0); FillDirection=Enum.FillDirection.Vertical;
			SortOrder=Enum.SortOrder.LayoutOrder; Parent=Scrolling;
		});
		function Dropdown:Display()
			local Values=Dropdown.Values; local Str='';
			if Info.Multi then
				for Idx, Value in next, Values do
					if Dropdown.Value[Value] then
						Str=Str .. Value .. ', ';
					end;
				end; Str=Str:sub(1, #Str - 2);
			else
				Str=Dropdown.Value or '';
			end;
			ItemList.Text=(Str == '' and '--' or Str);
		end;
		function Dropdown:GetActiveValues()
			if Info.Multi then
				local T={};
				for Value, Bool in next, Dropdown.Value do
					table.insert(T, Value);
				end; return T;
			else
				return Dropdown.Value and 1 or 0;
			end;
		end;
		function Dropdown:BuildDropdownList()
			local Values=Dropdown.Values; local Buttons={};
			for _, Element in next, Scrolling:GetChildren() do
				if not Element:IsA('UIListLayout') then
					Element:Destroy();
				end;
			end; local Count=0;
			for Idx, Value in next, Values do
				local Table={}; Count=Count + 1; local Button=Library:Create('Frame', {
					BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor;
					BorderMode=Enum.BorderMode.Middle; Size=UDim2.new(1, -1, 0, 20); ZIndex=23; Active=true,
					Parent=Scrolling;
				});
				Library:AddToRegistry(Button, {
					BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
				}); local ButtonLabel=Library:CreateLabel({
					Active=false; Size=UDim2.new(1, -6, 1, 0); Position=UDim2.new(0, 6, 0, 0); TextSize=14;
					Text=Value; TextXAlignment=Enum.TextXAlignment.Left; ZIndex=25; Parent=Button;
				});
				Library:OnHighlight(Button, Button,
					{ BorderColor3='AccentColor', ZIndex=24 },
					{ BorderColor3='OutlineColor', ZIndex=23 }
				); local Selected;
				if Info.Multi then
					Selected=Dropdown.Value[Value];
				else
					Selected=Dropdown.Value == Value;
				end;
				function Table:UpdateButton()
					if Info.Multi then
						Selected=Dropdown.Value[Value];
					else
						Selected=Dropdown.Value == Value;
					end; ButtonLabel.TextColor3=Selected and Library.AccentColor or Library.FontColor;
					Library.RegistryMap[ButtonLabel].Properties.TextColor3=Selected and 'AccentColor' or 'FontColor';
				end;
				ButtonLabel.InputBegan:Connect(function(Input)
					if Input.UserInputType == Enum.UserInputType.MouseButton1 then
						local Try=not Selected;
						if Dropdown:GetActiveValues() == 1 and (not Try) and (not Info.AllowNull) then
						else
							if Info.Multi then
								Selected=Try;
								if Selected then
									Dropdown.Value[Value]=true;
								else
									Dropdown.Value[Value]=nil;
								end;
							else
								Selected=Try;
								if Selected then
									Dropdown.Value=Value;
								else
									Dropdown.Value=nil;
								end;
								for _, OtherButton in next, Buttons do
									OtherButton:UpdateButton();
								end;
							end;
							Table:UpdateButton();
							Dropdown:Display();
							Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
							Library:SafeCallback(Dropdown.Changed, Dropdown.Value);
							Library:AttemptSave();
						end;
					end;
				end);
				Table:UpdateButton();
				Dropdown:Display();
				Buttons[Button]=Table;
			end; Scrolling.CanvasSize=UDim2.fromOffset(0, (Count * 20) + 1);
			local Y=math.clamp(Count * 20, 0, MAX_DROPDOWN_ITEMS * 20) + 1;
			RecalculateListSize(Y);
		end;
		function Dropdown:SetValues(NewValues)
			if NewValues then
				Dropdown.Values=NewValues;
			end;
			Dropdown:BuildDropdownList();
		end;
		function Dropdown:OpenDropdown()
			ListOuter.Visible=true;
			Library.OpenedFrames[ListOuter]=true; DropdownArrow.Rotation=180;
		end;
		function Dropdown:CloseDropdown()
			ListOuter.Visible=false;
			Library.OpenedFrames[ListOuter]=nil; DropdownArrow.Rotation=0;
		end;
		function Dropdown:OnChanged(Func)
			Dropdown.Changed=Func;
			Func(Dropdown.Value);
		end;
		function Dropdown:SetValue(Val)
			if Dropdown.Multi then
				local nTable={};
				for Value, Bool in next, Val do
					if table.find(Dropdown.Values, Value) then
						nTable[Value]=true
					end;
				end; Dropdown.Value=nTable;
			else
				if (not Val) then
					Dropdown.Value=nil;
				elseif table.find(Dropdown.Values, Val) then
					Dropdown.Value=Val;
				end;
			end;
			Dropdown:BuildDropdownList();
			Library:SafeCallback(Dropdown.Callback, Dropdown.Value);
			Library:SafeCallback(Dropdown.Changed, Dropdown.Value);
		end;
		DropdownOuter.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
				if ListOuter.Visible then
					Dropdown:CloseDropdown();
				else
					Dropdown:OpenDropdown();
				end;
			end;
		end);
		InputService.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				local AbsPos, AbsSize=ListOuter.AbsolutePosition, ListOuter.AbsoluteSize;
				if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
					or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
					Dropdown:CloseDropdown();
				end;
			end;
		end);
		Dropdown:BuildDropdownList();
		Dropdown:Display(); local Defaults={}
		if type(Info.Default) == 'string' then
			local Idx=table.find(Dropdown.Values, Info.Default)
			if Idx then
				table.insert(Defaults, Idx)
			end
		elseif type(Info.Default) == 'table' then
			for _, Value in next, Info.Default do
				local Idx=table.find(Dropdown.Values, Value)
				if Idx then
					table.insert(Defaults, Idx)
				end
			end
		elseif type(Info.Default) == 'number' and Dropdown.Values[Info.Default] ~= nil then
			table.insert(Defaults, Info.Default)
		end
		if next(Defaults) then
			for i=1, #Defaults do
				local Index=Defaults[i]
				if Info.Multi then
					Dropdown.Value[Dropdown.Values[Index]]=true
				else
					Dropdown.Value=Dropdown.Values[Index];
				end
				if (not Info.Multi) then break end
			end
			Dropdown:BuildDropdownList();
			Dropdown:Display();
		end
		Groupbox:AddBlank(Info.BlankSize or 5);
		Groupbox:Resize();
		Options[Idx]=Dropdown; return Dropdown;
	end;
	function Funcs:AddDependencyBox()
		local Depbox={
			Dependencies={};
		}; local Groupbox=self; local Container=Groupbox.Container; local Holder=Library:Create('Frame', {
			BackgroundTransparency=1; Size=UDim2.new(1, 0, 0, 0); Visible=false; Parent=Container;
		}); local Frame=Library:Create('Frame', {
			BackgroundTransparency=1; Size=UDim2.new(1, 0, 1, 0); Visible=true; Parent=Holder;
		}); local Layout=Library:Create('UIListLayout', {
			FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder; Parent=Frame;
		});
		function Depbox:Resize()
			Holder.Size=UDim2.new(1, 0, 0, Layout.AbsoluteContentSize.Y);
			Groupbox:Resize();
		end;
		Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
			Depbox:Resize();
		end);
		Holder:GetPropertyChangedSignal('Visible'):Connect(function()
			Depbox:Resize();
		end);
		function Depbox:Update()
			for _, Dependency in next, Depbox.Dependencies do
				local Elem=Dependency[1]; local Value=Dependency[2];
				if Elem.Type == 'Toggle' and Elem.Value ~= Value then
					Holder.Visible=false;
					Depbox:Resize();
					return;
				end;
			end; Holder.Visible=true;
			Depbox:Resize();
		end;
		function Depbox:SetupDependencies(Dependencies)
			for _, Dependency in next, Dependencies do
				assert(type(Dependency) == 'table', 'SetupDependencies: Dependency is not of type `table`.');
				assert(Dependency[1], 'SetupDependencies: Dependency is missing element argument.');
				assert(Dependency[2] ~= nil, 'SetupDependencies: Dependency is missing value argument.');
			end; Depbox.Dependencies=Dependencies;
			Depbox:Update();
		end; Depbox.Container=Frame;
		setmetatable(Depbox, BaseGroupbox);
		table.insert(Library.DependencyBoxes, Depbox); return Depbox;
	end;
	function Funcs:AddTextbox(Idx, Info)
		return self:AddInput(Idx, Info);
	end;
	function Funcs:AddKeybind(Idx, Info)
		local Label=self:AddLabel(Info.Text or 'Keybind');
		Label:AddKeyPicker(Idx, Info); return Options[Idx];
	end;
	function Funcs:AddToggleWithKeybind(Idx, Info)
		local Toggle=self:AddToggle(Idx, Info);
		Toggle:AddKeyPicker(Idx .. '_Keybind', {
			Text=Info.Text, Default=Info.Keybind or 'None',
			Mode='Toggle', SyncToggleState=true,
		}); return Toggle;
	end;
	-- The feature bind never changes the toggle's value.
	function Funcs:AddToggleWithFeatureKeybind(Idx, Info)
		local Toggle, Bind, Active; local function FeatureState(Value)
			Value=not not Value;
			if Active == Value then return end; Active=Value;
			Library:SafeCallback(Info.OnFeatureKeybind, Value);
		end; local ToggleInfo=table.clone(Info); ToggleInfo.Callback=function(Value)
			if not Value and Active then
				FeatureState(false);
				if Bind then Bind.Toggled=false; Bind:Update() end;
			end;
			Library:SafeCallback(Info.Callback, Value);
		end; Toggle=self:AddToggle(Idx, ToggleInfo);
		if Info.FeatureKeybind then
			Toggle:AddKeyPicker(Idx .. '_FeatureKeybind', {
				Text=Info.Text .. ' feature', Default=Info.FeatureKeybind, Mode=Info.FeatureMode or 'Hold',
				Modes={ 'Hold', 'Toggle' },
				Callback=function(Value)
					if Toggle.Value then FeatureState(Value) elseif Bind then Bind.Toggled=false end;
				end,
			}); Bind=Options[Idx .. '_FeatureKeybind'];
		end; return Toggle;
	end; BaseGroupbox.__index=Funcs; BaseGroupbox.__namecall=function(Table, Key, ...)
		return Funcs[Key](...);
	end;
end;

do
	Library.NotificationArea=Library:Create('Frame', {
		BackgroundTransparency=1; Position=UDim2.new(0, 0, 0, 40); Size=UDim2.new(0, 300, 0, 200); ZIndex=100;
		Parent=ScreenGui;
	});
	Library:Create('UIListLayout', {
		Padding=UDim.new(0, 4); FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder;
		Parent=Library.NotificationArea;
	}); local WatermarkOuter=Library:Create('Frame', {
		BorderColor3=Color3.new(0, 0, 0); Position=UDim2.fromOffset(10, 10); Size=UDim2.new(0, 213, 0, 20);
		ZIndex=200; Visible=false; Parent=ScreenGui;
	}); local WatermarkInner=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor; BorderColor3=Library.AccentColor; BorderMode=Enum.BorderMode.Inset;
		Size=UDim2.new(1, 0, 1, 0); ZIndex=201; Parent=WatermarkOuter;
	});
	Library:AddToRegistry(WatermarkInner, {
		BorderColor3='AccentColor';
	}); local InnerFrame=Library:Create('Frame', {
		BackgroundColor3=Color3.new(1, 1, 1); BorderSizePixel=0; Position=UDim2.new(0, 1, 0, 1);
		Size=UDim2.new(1, -2, 1, -2); ZIndex=202; Parent=WatermarkInner;
	}); local Gradient=Library:Create('UIGradient', {
		Color=ColorSequence.new({
			ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
			ColorSequenceKeypoint.new(1, Library.MainColor),
		}); Rotation=-90; Parent=InnerFrame;
	});
	Library:AddToRegistry(Gradient, {
		Color=function()
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
				ColorSequenceKeypoint.new(1, Library.MainColor),
			});
		end
	}); local WatermarkLabel=Library:CreateLabel({
		Position=UDim2.new(0, 5, 0, 0); Size=UDim2.new(1, -4, 1, 0); TextSize=14;
		TextXAlignment=Enum.TextXAlignment.Left; ZIndex=203; Parent=InnerFrame;
	}); Library.Watermark=WatermarkOuter; Library.WatermarkText=WatermarkLabel;
	Library:MakeDraggable(Library.Watermark); local KeybindOuter=Library:Create('Frame', {
		AnchorPoint=Vector2.new(0, 0.5); BorderColor3=Color3.new(0, 0, 0); Position=UDim2.new(0, 10, 0.5, 0);
		Size=UDim2.new(0, 210, 0, 20); Visible=false; ZIndex=100; Parent=ScreenGui;
	}); local KeybindInner=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor; BorderMode=Enum.BorderMode.Inset;
		Size=UDim2.new(1, 0, 1, 0); ZIndex=101; Parent=KeybindOuter;
	});
	Library:AddToRegistry(KeybindInner, {
		BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
	}, true); local ColorFrame=Library:Create('Frame', {
		BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Size=UDim2.new(1, 0, 0, 2); ZIndex=102;
		Parent=KeybindInner;
	});
	Library:AddToRegistry(ColorFrame, {
		BackgroundColor3='AccentColor';
	}, true); local KeybindLabel=Library:CreateLabel({
		Size=UDim2.new(1, 0, 0, 20); Position=UDim2.fromOffset(5, 2),
		TextXAlignment=Enum.TextXAlignment.Left,
		Text='Toggle keybinds'; ZIndex=104; Parent=KeybindInner;
	}); local KeybindContainer=Library:Create('Frame', {
		BackgroundTransparency=1; Size=UDim2.new(1, 0, 1, -20); Position=UDim2.new(0, 0, 0, 20); ZIndex=1;
		Parent=KeybindInner;
	});
	Library:Create('UIListLayout', {
		FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder;
		Parent=KeybindContainer;
	});
	Library:Create('UIPadding', {
		PaddingLeft=UDim.new(0, 5),
		Parent=KeybindContainer,
	})
	Library.KeybindFrame=KeybindOuter; Library.KeybindContainer=KeybindContainer;
	Library:MakeDraggable(KeybindOuter);
end;

function Library:GetToggleKeybinds()
	local Result={};
	for Id, Bind in pairs(Library.Keybinds) do
		if Bind.SyncToggleState and Bind.Value and Bind.Value ~= 'None' then
			table.insert(Result, { Id=Id, Name=Bind.Name, Key=Bind.Value, Enabled=Bind.Toggle and Bind.Toggle.Value or false });
		end;
	end;
	table.sort(Result, function(A, B) return tostring(A.Name) < tostring(B.Name) end); return Result;
end;

function Library:SetKeybindListVisible(Visible)
	Library.ShowKeybindList=not not Visible; local Count=0;
	for _, Label in ipairs(Library.KeybindContainer:GetChildren()) do
		if Label:IsA('TextLabel') and Label.Visible then Count=Count + 1 end;
	end; Library.KeybindFrame.Visible=Library.ShowKeybindList and Count > 0;
end;

function Library:SetWatermarkVisibility(Bool)
	Library.WatermarkVisible=not not Bool; Library.Watermark.Visible=Bool;
end;

function Library:SetWatermark(Text)
	local X, Y=Library:GetTextBounds(Text, Library.Font, 14);
	Library.Watermark.Size=UDim2.new(0, X + 15, 0, (Y * 1.5) + 3);
	Library:SetWatermarkVisibility(true)
	Library.WatermarkText.Text=Text;
end;

function Library:Log(Message)
	if not Library.LogsEnabled then return end;
	table.insert(Library.Logs, { Time=os.date('!%H:%M:%S'), Message=tostring(Message) });
	if #Library.Logs > 100 then table.remove(Library.Logs, 1) end;
end;

function Library:GetLogs()
	return table.clone(Library.Logs);
end;

function Library:Notify(Text, Time)
	Library:Log(Text);
	local XSize, YSize=Library:GetTextBounds(Text, Library.Font, 14); YSize=YSize + 7
	local NotifyOuter=Library:Create('Frame', {
		BorderColor3=Color3.new(0, 0, 0); Position=UDim2.new(0, 100, 0, 10); Size=UDim2.new(0, 0, 0, YSize);
		ClipsDescendants=true; ZIndex=100; Parent=Library.NotificationArea;
	}); local NotifyInner=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor; BorderMode=Enum.BorderMode.Inset;
		Size=UDim2.new(1, 0, 1, 0); ZIndex=101; Parent=NotifyOuter;
	});
	Library:AddToRegistry(NotifyInner, {
		BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
	}, true); local InnerFrame=Library:Create('Frame', {
		BackgroundColor3=Color3.new(1, 1, 1); BorderSizePixel=0; Position=UDim2.new(0, 1, 0, 1);
		Size=UDim2.new(1, -2, 1, -2); ZIndex=102; Parent=NotifyInner;
	}); local Gradient=Library:Create('UIGradient', {
		Color=ColorSequence.new({
			ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
			ColorSequenceKeypoint.new(1, Library.MainColor),
		}); Rotation=-90; Parent=InnerFrame;
	});
	Library:AddToRegistry(Gradient, {
		Color=function()
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
				ColorSequenceKeypoint.new(1, Library.MainColor),
			});
		end
	}); local NotifyLabel=Library:CreateLabel({
		Position=UDim2.new(0, 4, 0, 0); Size=UDim2.new(1, -4, 1, 0); Text=Text;
		TextXAlignment=Enum.TextXAlignment.Left; TextSize=14; ZIndex=103; Parent=InnerFrame;
	}); local LeftColor=Library:Create('Frame', {
		BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Position=UDim2.new(0, -1, 0, -1);
		Size=UDim2.new(0, 3, 1, 2); ZIndex=104; Parent=NotifyOuter;
	});
	Library:AddToRegistry(LeftColor, {
		BackgroundColor3='AccentColor';
	}, true);
	pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 8 + 4, 0, YSize), 'Out', 'Quad', 0.4, true);
	task.spawn(function()
		wait(Time or 5);
		pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), 'Out', 'Quad', 0.4, true);
		wait(0.4);
		NotifyOuter:Destroy();
	end);
end;

-- Configuration storage defaults to a local file when file functions are available.
-- Otherwise profiles remain in memory. A custom storage adapter can be supplied.
local HttpService=game:GetService('HttpService');
local Stats=game:GetService('Stats');
local MarketplaceService=game:GetService('MarketplaceService');
local ConfigFile='Vector3UI-configs.json';
local Themes={
	Pink={ Accent=Color3.fromRGB(246, 170, 214), Main=Color3.fromRGB(43, 43, 43), Background=Color3.fromRGB(34, 34, 34) },
	Blue={ Accent=Color3.fromRGB(105, 180, 255), Main=Color3.fromRGB(36, 43, 55), Background=Color3.fromRGB(26, 32, 43) },
	Violet={ Accent=Color3.fromRGB(181, 140, 255), Main=Color3.fromRGB(44, 36, 57), Background=Color3.fromRGB(32, 26, 43) },
	Mint={ Accent=Color3.fromRGB(115, 225, 185), Main=Color3.fromRGB(34, 47, 43), Background=Color3.fromRGB(25, 35, 32) },
};
Library.Configs={ Profiles={}, Autoload=nil, Webhook='', Theme='Pink', AccentTheme='Pink', AccentColor=Library.AccentColor, Palette='Pink', RGB=false, NeonGlow=true };
Library.BaseAccentColor=Library.AccentColor;
Library.ConfigControls={};
local ReadConfig, WriteConfig;
if type(readfile) == 'function' and type(writefile) == 'function' then
	ReadConfig=function() return readfile(ConfigFile) end;
	WriteConfig=function(Data) writefile(ConfigFile, Data) end;
end;

local function ReadProfiles()
	if not ReadConfig then return end;
	local Ok, Data=pcall(function() return HttpService:JSONDecode(ReadConfig()) end);
	if Ok and type(Data) == 'table' and type(Data.Profiles) == 'table' then
		Library.Configs.Profiles=Data.Profiles; Library.Configs.Autoload=Data.Autoload;
	end;
end;

local function WriteProfiles()
	if not WriteConfig then return true, 'Saved for this session only' end; local Ok=pcall(function()
		WriteConfig(HttpService:JSONEncode({ Profiles=Library.Configs.Profiles, Autoload=Library.Configs.Autoload }));
	end); return Ok, Ok and 'Saved' or 'Could not write configuration';
end;

function Library:SetConfigStorage(Read, Write)
	assert(type(Read) == 'function' and type(Write) == 'function', 'Storage requires read and write functions');
	ReadConfig, WriteConfig=Read, Write;
	ReadProfiles();
end;

local function SetAccentBindings(Color)
	Library.AccentColor=Color; Library.AccentColorDark=Library:GetDarkerColor(Color);
	for _, Entry in ipairs(Library.Registry) do
		for Property, Name in pairs(Entry.Properties) do
			if Name == 'AccentColor' or Name == 'AccentColorDark' then
				Entry.Instance[Property]=Library[Name];
			end;
		end;
	end;
	for _, Effect in pairs(Library.GlowEffects) do
		Effect.Gradient.Color=Library:GetNeonSequence();
		if not Library.NeonGlow then Effect.Stroke.Color=Color end;
	end;
end;

function Library:SetAccentColor(Color, KeepTheme)
	assert(typeof(Color) == 'Color3', 'Expected a Color3'); Library.BaseAccentColor=Color;
	Library.Configs.AccentColor=Color;
	if not KeepTheme then Library.Configs.Theme='Custom'; Library.Configs.AccentTheme='Custom' end;
	if not Library.Configs.RGB then SetAccentBindings(Color) end;
end;

function Library:SetTheme(Name)
	local Theme=Themes[Name];
	assert(Theme, 'Unknown theme'); Library.Configs.Theme=Name; Library.Configs.AccentTheme=Name;
	Library.Configs.Palette=Name;
	Library.MainColor, Library.BackgroundColor=Theme.Main, Theme.Background;
	Library:SetAccentColor(Theme.Accent, true);
	Library:UpdateColorsUsingRegistry();
end;

function Library:SetRGBEnabled(Enabled)
	Enabled=not not Enabled; Library.Configs.RGB=Enabled;
	if Library.RGBConnection then Library.RGBConnection:Disconnect(); Library.RGBConnection=nil end;
	if not Enabled then SetAccentBindings(Library.BaseAccentColor); return end; local Elapsed=0;
	Library.RGBConnection=RunService.Heartbeat:Connect(function(Delta)
		Elapsed=Elapsed + Delta;
		if Elapsed < 0.05 then return end; Elapsed=0;
		SetAccentBindings(Color3.fromHSV((os.clock() * 0.12) % 1, 0.55, 1));
	end);
end;

local function PackControl(Control)
	local Value=Control.Value;
	if Control.Type == 'ColorPicker' then
		return { Type=Control.Type, Value={ Value.R, Value.G, Value.B }, Transparency=Control.Transparency };
	elseif Control.Type == 'KeyPicker' then
		return { Type=Control.Type, Value=Value, Mode=Control.Mode };
	end; return { Type=Control.Type, Value=Value };
end;

function Library:CreateConfig(Name, Overwrite)
	if type(Name) ~= 'string' or not Name:match('%S') then return false, 'Enter a config name' end;
	Name=Name:match('^%s*(.-)%s*$');
	if Library.Configs.Profiles[Name] and not Overwrite then return false, 'Config already exists' end;
	local Profile={
		Controls={}, Theme=Library.Configs.Theme, Palette=Library.Configs.Palette, Accent=Library.BaseAccentColor:ToHex(),
		RGB=Library.Configs.RGB, Webhook=Library.Configs.Webhook,
		GlowAnimation=Library.GlowAnimation, GlowMode=Library.GlowMode, NeonGlow=Library.NeonGlow,
		Corners=Library.CornersEnabled, Motion=Library.AnimationsEnabled, Watermark=Library.WatermarkVisible ~= false,
		MenuSize={ Library.MenuSize.X, Library.MenuSize.Y }, MenuKey=Library.ToggleKeybind and Library.ToggleKeybind.Value or 'Delete',
		KeybindList=Library.ShowKeybindList, Logs=Library.LogsEnabled == true, WebhookEnabled=Library.Configs.WebhookEnabled == true,
		ThemeColors={ MainColor=Library.MainColor:ToHex(), BackgroundColor=Library.BackgroundColor:ToHex(),
			FontColor=Library.FontColor:ToHex(), OutlineColor=Library.OutlineColor:ToHex(), Black=Library.Black:ToHex() },
	};
	for _, Collection in ipairs({ Toggles, Options }) do
		for Id, Control in pairs(Collection) do
			if type(Id) == 'string' and not Id:match('^__v3_') then
				Profile.Controls[Id]=PackControl(Control);
			end;
		end;
	end;
	Library.Configs.Profiles[Name]=Profile; local Ok, Message=WriteProfiles(); return Ok, Message, Name;
end;

local function ApplyControl(Control, Entry)
	if not Control or type(Entry) ~= 'table' or Control.Type ~= Entry.Type then return end;
	if Entry.Type == 'ColorPicker' and type(Entry.Value) == 'table' then
		Control:SetValueRGB(Color3.new(table.unpack(Entry.Value)), Entry.Transparency);
	elseif Entry.Type == 'KeyPicker' then
		Control:SetValue({ Entry.Value, Entry.Mode or 'Toggle' });
	elseif Control.SetValue then
		Control:SetValue(Entry.Value);
	end;
end;

function Library:SyncConfigControls()
	local C=Library.ConfigControls; Library.ApplyingConfig=true;
	if C.Theme then C.Theme:SetValue(Library.Configs.Theme) end;
	if C.Corners then C.Corners:SetValue(Library.CornersEnabled) end;
	if C.Motion then C.Motion:SetValue(Library.AnimationsEnabled) end;
	if C.Watermark then C.Watermark:SetValue(Library.WatermarkVisible ~= false) end;
	if C.Width then C.Width:SetValue(Library.MenuSize.X) end;
	if C.Height then C.Height:SetValue(Library.MenuSize.Y) end;
	if C.Logs then C.Logs:SetValue(Library.LogsEnabled == true) end;
	if C.WebhookEnabled then C.WebhookEnabled:SetValue(Library.Configs.WebhookEnabled == true) end;
	for Key, Picker in pairs(C.ThemePickers or {}) do Picker:SetValueRGB(Library[Key]) end;
	if C.Accent then C.Accent:SetValue('#' .. Library.BaseAccentColor:ToHex()) end;
	if C.Picker then C.Picker:SetValueRGB(Library.BaseAccentColor) end;
	if C.Neon then C.Neon:SetValue(Library.NeonGlow) end;
	if C.KeybindList then C.KeybindList:SetValue(Library.ShowKeybindList) end;
	if C.RGB then C.RGB:SetValue(Library.Configs.RGB) end;
	if C.Webhook then C.Webhook:SetValue(Library.Configs.Webhook) end;
	if C.Glow then C.Glow:SetValue(Library.GlowAnimation) end;
	if C.Mode then C.Mode:SetValue(Library.GlowMode) end; Library.ApplyingConfig=false;
end;

function Library:LoadConfig(Name)
	local Profile=Library.Configs.Profiles[Name];
	if type(Profile) ~= 'table' then return false, 'Config not found' end; Library.ApplyingConfig=true;
	Library:SetRGBEnabled(false);
	if Themes[Profile.Palette or Profile.Theme] then Library:SetTheme(Profile.Palette or Profile.Theme) end;
	if Profile.Theme == 'Custom' then Library.Configs.Theme='Custom'; Library.Configs.AccentTheme='Custom' end;
	if type(Profile.Accent) == 'string' then
		local Ok, Color=pcall(Color3.fromHex, Profile.Accent);
		if Ok then
			local WasRGB=Library.Configs.RGB; Library.Configs.RGB=false;
			Library:SetAccentColor(Color, true); Library.Configs.RGB=WasRGB;
		end;
	end; Library.Configs.Webhook=type(Profile.Webhook) == 'string' and Profile.Webhook or '';
	if type(Profile.ThemeColors) == 'table' then
		for Key, Hex in pairs(Profile.ThemeColors) do
			if (Key == 'MainColor' or Key == 'BackgroundColor' or Key == 'FontColor' or Key == 'OutlineColor' or Key == 'Black') and type(Hex) == 'string' then
				local Ok, Color=pcall(Color3.fromHex, Hex); if Ok then Library:SetThemeColor(Key, Color) end;
			end;
		end;
	end;
	Library:SetCornersEnabled(Profile.Corners ~= false); Library:SetAnimationsEnabled(Profile.Motion ~= false);
	Library:SetWatermarkVisibility(Profile.Watermark ~= false);
	if Profile.KeybindList ~= nil then Library:SetKeybindListVisible(Profile.KeybindList) end;
	Library.LogsEnabled=Profile.Logs == true; Library.Configs.WebhookEnabled=Profile.WebhookEnabled == true;
	if type(Profile.MenuSize) == 'table' and tonumber(Profile.MenuSize[1]) and tonumber(Profile.MenuSize[2]) then
		Library:SetMenuSize(tonumber(Profile.MenuSize[1]), tonumber(Profile.MenuSize[2]));
	end;
	if type(Profile.MenuKey) == 'string' and Enum.KeyCode[Profile.MenuKey] and Library.ConfigControls.MenuKey then
		Library.ConfigControls.MenuKey:SetValue({ Profile.MenuKey, 'Toggle' });
	end;
	Library:SetNeonGlow(Profile.NeonGlow ~= false);
	Library:SetGlowAnimation(Profile.GlowAnimation ~= false);
	if Profile.GlowMode == 'Wave' or Profile.GlowMode == 'Flash' then Library:SetGlowMode(Profile.GlowMode) end;
	Library:SetRGBEnabled(Profile.RGB == true); local Entries=Profile.Controls or {};
	-- Apply toggles before their linked keybinds.
	for _, IsKey in ipairs({ false, true }) do
		for Id, Entry in pairs(Entries) do
			if type(Entry) == 'table' and (Entry.Type == 'KeyPicker') == IsKey then
				pcall(ApplyControl, Toggles[Id] or Options[Id], Entry);
			end;
		end;
	end; Library.ApplyingConfig=false;
	Library:SyncConfigControls(); return true, 'Config loaded';
end;

function Library:SetAutoload(Name)
	if Name ~= nil and not Library.Configs.Profiles[Name] then return false, 'Config not found' end;
	Library.Configs.Autoload=Name; return WriteProfiles();
end;

function Library:LoadAutoloadConfig()
	if Library.Configs.Autoload then return Library:LoadConfig(Library.Configs.Autoload) end;
end;

local function ProfileNames()
	local Names={};
	for Name in pairs(Library.Configs.Profiles) do table.insert(Names, Name) end;
	table.sort(Names); return Names;
end;

function Library:SetMenuSize(Width, Height)
	Width=math.clamp(math.round(Width), 400, 1200)
	Height=math.clamp(math.round(Height), 350, 1100)
	Library.MenuSize=Vector2.new(Width, Height)
	if Library.WindowHolder then Library.WindowHolder.Size=UDim2.fromOffset(Width, Height) end
end

function Library:SetThemeColor(Key, Color)
	assert(Key == 'MainColor' or Key == 'BackgroundColor' or Key == 'FontColor'
		or Key == 'OutlineColor' or Key == 'Black', 'Unknown theme color')
	assert(typeof(Color) == 'Color3', 'Expected a Color3')
	Library[Key]=Color
	for _, Entry in ipairs(Library.Registry) do
		for Property, Name in pairs(Entry.Properties) do
			if Name == Key then Entry.Instance[Property]=Color end
		end
	end
end

function Library:DeleteConfig(Name)
	if not Name or not Library.Configs.Profiles[Name] then return false, 'Select a config' end
	Library.Configs.Profiles[Name]=nil
	if Library.Configs.Autoload == Name then Library.Configs.Autoload=nil end
	return WriteProfiles()
end

function Library:RefreshConfigs()
	ReadProfiles()
	return true, 'Config list refreshed'
end



local function BuildConfigTab(Window)
	local Tab=Window:AddTab('Settings'); Window.Tabs.Config=Tab;
	local Menu=Tab:AddLeftGroupbox('Menu'); local Appearance=Tab:AddLeftGroupbox('Theme');
	local Profiles=Tab:AddRightGroupbox('Config'); local Integrations=Tab:AddRightGroupbox('Extra'); local C=Library.ConfigControls;
	C.Corners=Menu:AddToggle('__v3_corners', { Text='Rounded corners', Default=Library.CornersEnabled,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetCornersEnabled(V) end end });
	C.Motion=Menu:AddToggle('__v3_motion', { Text='Smooth animations', Default=Library.AnimationsEnabled,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetAnimationsEnabled(V) end end });
	C.MenuKey=Menu:AddKeybind('__v3_menu_key', { Text='UI keybind', Default='Delete', Mode='Toggle', NoUI=true, KeyboardOnly=true });
	Library.ToggleKeybind=C.MenuKey;
	C.Watermark=Menu:AddToggle('__v3_watermark', { Text='Watermark', Default=Library.WatermarkVisible ~= false,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetWatermarkVisibility(V) end end });
	C.KeybindList=Menu:AddToggle('__v3_keylist', { Text='Keybinds list', Default=Library.ShowKeybindList,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetKeybindListVisible(V) end end });
	C.Width=Menu:AddSlider('__v3_width', { Text='Menu width', Default=math.clamp(Library.MenuSize.X, 400, 1200), Min=400, Max=1200, Rounding=0,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetMenuSize(V, Library.MenuSize.Y) end end });
	C.Height=Menu:AddSlider('__v3_height', { Text='Menu height', Default=math.clamp(Library.MenuSize.Y, 350, 1100), Min=350, Max=1100, Rounding=0,
		Callback=function(V) if not Library.ApplyingConfig then Library:SetMenuSize(Library.MenuSize.X, V) end end });
	Menu:AddButton('Unload UI', function() Library:Unload() end);
	local Name=Profiles:AddTextbox('__v3_name', { Text='Config name', Default='default' });
	local Selected=Profiles:AddDropdown('__v3_selected', { Text='Config', Values=ProfileNames(), AllowNull=true }); C.Selected=Selected;
	local function Report(Ok, Message)
		Library:Notify(Message or (Ok and 'Done' or 'Config action failed'), 3);
	end; local function SelectProfile(ProfileName)
		Selected:SetValues(ProfileNames());
		if ProfileName then Selected:SetValue(ProfileName) end;
	end;
	Profiles:AddButton('Create config', function()
		local Ok, Message, ProfileName=Library:CreateConfig(Name.Value);
		if Ok then SelectProfile(ProfileName) end;
		Report(Ok, Message);
	end);
	Profiles:AddButton('Save Config', function()
		local Ok, Message=Library:CreateConfig(Selected.Value, true);
		if Ok then SelectProfile(Selected.Value) end;
		Report(Ok, Message);
	end);
	Profiles:AddButton('Load Config', function() Report(Library:LoadConfig(Selected.Value)) end);
	Profiles:AddButton('Delete Config', function()
		local Ok, Message=Library:DeleteConfig(Selected.Value); if Ok then Selected:SetValue(nil); SelectProfile() end; Report(Ok, Message);
	end);
	Profiles:AddButton('Refresh Config List', function()
		local Ok, Message=Library:RefreshConfigs(); if Ok then Selected:SetValue(nil); SelectProfile() end; Report(Ok, Message);
	end);
	Profiles:AddButton('Set autoload', function()
		if not Selected.Value then Report(false, 'Select a config'); return end;
		Report(Library:SetAutoload(Selected.Value));
	end);
	Profiles:AddButton('Clear autoload', function() Report(Library:SetAutoload(nil)) end);
	C.Glow=Appearance:AddToggle('__v3_glow', {
		Text='Animate pink glow', Default=Library.GlowAnimation,
		Callback=function(Value) if not Library.ApplyingConfig then Library:SetGlowAnimation(Value) end end,
	}); C.Mode=Appearance:AddDropdown('__v3_mode', {
		Text='Glow animation', Values={ 'Wave', 'Flash' }, Default=Library.GlowMode,
		Callback=function(Value) if not Library.ApplyingConfig then Library:SetGlowMode(Value) end end,
	}); C.Theme=Appearance:AddDropdown('__v3_theme', {
		Text='Accent theme', Values={ 'Pink', 'Blue', 'Violet', 'Mint', 'Custom' }, Default=Library.Configs.Theme,
		Callback=function(Value)
			if Library.ApplyingConfig then return end;
			if Themes[Value] then Library:SetTheme(Value) else Library.Configs.Theme='Custom'; Library.Configs.AccentTheme='Custom' end;
				Library:SyncConfigControls();
		end,
	}); 	C.ThemePickers={};
	for _, Item in ipairs({
		{ 'MainColor', 'Light contrast' }, { 'BackgroundColor', 'Dark contrast' },
		{ 'FontColor', 'Contrast' }, { 'OutlineColor', 'Outline 1' }, { 'Black', 'Outline 2' },
	}) do
		local Key, Label=Item[1], Item[2]; local Swatch=Appearance:AddLabel(Label);
		local Id='__v3_theme_' .. Key;
		Swatch:AddColorPicker(Id, { Default=Library[Key], Title=Label, Callback=function(Color)
			if not Library.ApplyingConfig and C.ThemePickers[Key] then Library:SetThemeColor(Key, Color) end;
		end }); C.ThemePickers[Key]=Options[Id];
	end;
	local AccentLabel=Appearance:AddLabel('Accent color');
	AccentLabel:AddColorPicker('__v3_picker', {
		Default=Library.BaseAccentColor, Title='Accent color',
		Callback=function(Color)
			if Library.ApplyingConfig then return end;
				if not C.Picker or Color:ToHex() == Library.BaseAccentColor:ToHex() then return end;
			Library:SetAccentColor(Color);
				if C.Theme and C.Theme.Value ~= 'Custom' then
					Library.ApplyingConfig=true;
					C.Theme:SetValue('Custom'); Library.ApplyingConfig=false;
				end;
				if C.Accent then
					Library.ApplyingConfig=true;
					C.Accent:SetValue('#' .. Color:ToHex()); Library.ApplyingConfig=false;
				end;
			end,
	}); C.Picker=Options.__v3_picker; Library.Configs.ColorPicker=C.Picker;
	C.Neon=Appearance:AddToggle('__v3_neon', {
		Text='Neon glow outlines', Default=Library.NeonGlow,
		Callback=function(Value) if not Library.ApplyingConfig then Library:SetNeonGlow(Value) end end,
	}); C.Accent=Appearance:AddTextbox('__v3_accent', {
		Text='Accent hex (press Enter)', Default='#' .. Library.BaseAccentColor:ToHex(), Finished=true,
		Callback=function(Value)
			if Library.ApplyingConfig then return end; local Hex=Value:gsub('^#', '');
			if #Hex == 6 and Hex:match('^%x+$') then
				Library.Configs.Theme='Custom';
				Library:SetAccentColor(Color3.fromHex(Hex));
				Library:SyncConfigControls();
			else Library:Notify('Enter a six-digit hex color', 3) end;
		end,
	}); C.RGB=Appearance:AddToggle('__v3_rgb', {
		Text='RGB color cycle', Default=Library.Configs.RGB,
		Callback=function(Value) if not Library.ApplyingConfig then Library:SetRGBEnabled(Value) end end,
	}); 	Integrations:AddButton('Print logs', function()
		for _, Entry in ipairs(Library:GetLogs()) do print(Entry.Time, Entry.Message) end;
	end);
	C.Logs=Integrations:AddToggle('__v3_logs', { Text='Vector3 Logs', Default=Library.LogsEnabled == true,
		Callback=function(V) if not Library.ApplyingConfig then Library.LogsEnabled=V end end });
	C.WebhookEnabled=Integrations:AddToggle('__v3_webhook_enabled', { Text='Webhook enabled', Default=Library.Configs.WebhookEnabled == true,
		Callback=function(V) if not Library.ApplyingConfig then Library.Configs.WebhookEnabled=V end end });
	C.Webhook=Integrations:AddTextbox('__v3_webhook', {
		Text='Discord webhook URL', Default=Library.Configs.Webhook, Placeholder='https://discord.com/api/webhooks/...',
		Callback=function(Value) if not Library.ApplyingConfig then Library.Configs.Webhook=Value end end,
	}); return Tab;
end;

ReadProfiles();

function Library:StartStatusWatermark()
	if Library.WatermarkRunning then return end; Library.WatermarkRunning=true;
	Library.WatermarkGeneration=(Library.WatermarkGeneration or 0) + 1;
	local Generation=Library.WatermarkGeneration; local GameName=game.Name;
	local Frames, Elapsed, FPS=0, 0, 0;
	Library.WatermarkConnection=RunService.RenderStepped:Connect(function(Delta)
		Frames, Elapsed=Frames + 1, Elapsed + Delta;
		if Elapsed >= 1 then FPS, Frames, Elapsed=math.floor(Frames / Elapsed + 0.5), 0, 0 end;
	end);
	task.spawn(function()
		local Ok, Info=pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId, Enum.InfoType.Asset) end);
		if Ok and type(Info) == 'table' and type(Info.Name) == 'string' then GameName=Info.Name end;
	end);
	Library:SetWatermarkVisibility(true);
	task.spawn(function()
		while Library.WatermarkRunning and Library.WatermarkGeneration == Generation do
			local Ok, Ping=pcall(function() return Stats.Network.ServerStatsItem['Data Ping']:GetValue() end);
			local PingText=Ok and type(Ping) == 'number' and (math.floor(Ping + 0.5) .. ' ms') or 'N/A';
			local Text=string.format('Vector3 | %d FPS | %s | %s [%s] | %s', FPS, PingText, GameName, tostring(game.GameId), os.date('!%H:%M:%S') .. ' UTC');
			local X, Y=Library:GetTextBounds(Text, Library.Font, 14);
			Library.Watermark.Size=UDim2.fromOffset(X + 15, Y * 1.5 + 3); Library.WatermarkText.Text=Text;
			task.wait(1);
		end;
	end);
end;

function Library:StopStatusWatermark()
	Library.WatermarkRunning=false;
	if Library.WatermarkConnection then Library.WatermarkConnection:Disconnect(); Library.WatermarkConnection=nil end;
	Library:SetWatermarkVisibility(false);
end;



-- Optional, reusable interface controls. Game-specific behavior belongs in callbacks.
Library.StandardValues={}; Library.StandardControls={}; Library.StandardListeners={};

function Library:OnStandardChanged(Callback)
	assert(type(Callback) == 'function', 'Expected a callback');
	table.insert(Library.StandardListeners, Callback);
	return function()
		local Index=table.find(Library.StandardListeners, Callback);
		if Index then table.remove(Library.StandardListeners, Index) end;
	end;
end;

local function StandardChanged(Id, Value)
	Library.StandardValues[Id]=Value;
	for _, Callback in ipairs(Library.StandardListeners) do
		Library:SafeCallback(Callback, Id, Value);
	end;
end;

function Library:BuildStandardControls(Window)
	if Window.StandardControlsBuilt then return end;
	Window.StandardControlsBuilt=true;
	local function Tab(Name)
		return Window.Tabs[Name] or Window:AddTab(Name);
	end;
	local function Toggle(Box, Id, Text, Default, Key, Feature)
		local Info={ Text=Text, Default=Default == true, Callback=function(V) StandardChanged(Id, V) end };
		local Control;
		if Key and Feature then
			Info.FeatureKeybind=Key; Info.FeatureMode='Hold';
			Info.OnFeatureKeybind=function(V) StandardChanged(Id .. '_Active', V) end;
			Control=Box:AddToggleWithFeatureKeybind(Id, Info);
		elseif Key then
			Info.Keybind=Key; Control=Box:AddToggleWithKeybind(Id, Info);
		else Control=Box:AddToggle(Id, Info) end;
		Library.StandardControls[Id]=Control; Library.StandardValues[Id]=Control.Value;
		return Control;
	end;
	local function Drop(Box, Id, Text, Values, Multi, Default)
		local Control=Box:AddDropdown(Id, { Text=Text, Values=Values, Multi=Multi == true, AllowNull=#Values == 0,
			Default=Default or (Multi and {} or Values[1]),
			Callback=function(V) StandardChanged(Id, V) end });
		Library.StandardControls[Id]=Control; Library.StandardValues[Id]=Control.Value; return Control;
	end;
	local function Input(Box, Id, Text, Default)
		local Control=Box:AddTextbox(Id, { Text=Text, Default=Default or '', Finished=true,
			Callback=function(V) StandardChanged(Id, V) end });
		Library.StandardControls[Id]=Control; Library.StandardValues[Id]=Control.Value; return Control;
	end;
	local function Slider(Box, Id, Text, Min, Max, Default, Rounding)
		local Control=Box:AddSlider(Id, { Text=Text, Min=Min, Max=Max, Default=Default, Rounding=Rounding,
			Callback=function(V) StandardChanged(Id, V) end });
		Library.StandardControls[Id]=Control; Library.StandardValues[Id]=Control.Value; return Control;
	end;
	local function Color(Box, Id, Text, Default)
		local Label=Box:AddLabel(Text);
		Label:AddColorPicker(Id, { Default=Default, Callback=function(V) StandardChanged(Id, V) end });
		Library.StandardControls[Id]=Options[Id]; Library.StandardValues[Id]=Default;
	end;
	local function ColoredToggle(Box, Id, Text)
		local Control=Toggle(Box, Id, Text, false);
		Control:AddColorPicker(Id .. '_Color', { Default=Color3.fromRGB(246, 170, 214),
			Callback=function(V) StandardChanged(Id .. '_Color', V) end });
		Library.StandardValues[Id .. '_Color']=Color3.fromRGB(246, 170, 214);
	end;
	local Parts={ 'Head', 'UpperTorso', 'LowerTorso', 'HumanoidRootPart', 'LeftUpperArm', 'LeftLowerArm',
		'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand', 'LeftUpperLeg', 'LeftLowerLeg',
		'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot' };
	local Aim=Tab('Aiming'); local A=Aim:AddLeftGroupbox('Aim Assist');
	Toggle(A, 'AimEnabled', 'Enabled', false, 'F', true);
	Slider(A, 'AimFOV', 'FOV', 0, 1000, 100, 0); Input(A, 'AimPrediction', 'Prediction', '0');
	Toggle(A, 'AimResolver', 'Resolver'); Toggle(A, 'AimUnlock', 'Unlock on flag');
	Drop(A, 'AimFlags', 'Flags', { 'Knocked', 'Grabbed', 'Vehicle', 'Wall', 'Forcefield', 'Sit' }, true);
	Drop(A, 'AimPrimary', 'Primary Hitscan', Parts, false, 'Head');
	Toggle(A, 'AimClosestPoint', 'Closest Point');
	Drop(A, 'AimPriority', 'Hitscan Priority Type', { 'Closest Point', 'Closest Part', 'Primary', 'Randomized' });
	Drop(A, 'AimMethod', 'Method Type', { 'Camera', 'Mouse', 'Memory' });
	Toggle(A, 'AimSmoothing', 'Smoothing'); Input(A, 'AimSmoothingVelocity', 'Smoothing Velocity', '0');
	local S=Aim:AddRightGroupbox('Bullet Redirection');
	Toggle(S, 'SilentEnabled', 'Silent aim', false, 'G', false);
	Toggle(S, 'SilentUseKey', 'Use Key', false, 'H', true);
	Slider(S, 'SilentFOV', 'FOV', 0, 1000, 100, 0);
	Drop(S, 'SilentPredictionSystem', 'Prediction System', { 'Default' });
	Input(S, 'SilentPrediction', 'Prediction', '0');
	for _, Item in ipairs({ { 'SilentAutoPrediction', 'Auto Prediction' }, { 'SilentBypass', 'Bypass Aimviewer' },
		{ 'SilentAntiGround', 'Anti Ground Shots' }, { 'SilentResolver', 'Resolver' }, { 'SilentUnlock', 'Unlock on Flag' } }) do
		Toggle(S, Item[1], Item[2]);
	end;
	Drop(S, 'SilentFlags', 'Flags', { 'Knocked', 'Grabbed', 'Vehicle', 'Wall', 'Visible', 'Forcefield' }, true);
	Drop(S, 'SilentPrimary', 'Primary Hitscan', Parts, true, { 'Head' });
	Toggle(S, 'SilentClosestPoint', 'Closest Point');
	Drop(S, 'SilentHitscanType', 'Hitscan Type', { 'Closest Point', 'Closest Part', 'Default' });
	Drop(S, 'SilentRandomized', 'Hitscan Randomized', Parts, true);
	local T=Aim:AddRightGroupbox('Triggerbot');
	Toggle(T, 'TriggerEnabled', 'Triggerbot', false, 'T', true);
	Toggle(T, 'TriggerIgnoreKey', 'Ignore Key'); Toggle(T, 'TriggerInterval', 'Interval');
	Slider(T, 'TriggerIntervalValue', 'Value', 0, 1, 0, 2);
	Toggle(T, 'TriggerPredict', 'Predict'); Input(T, 'TriggerPrediction', 'Prediction', '0');
	Drop(T, 'TriggerKeyMode', 'Keybind Mode', { 'Hold', 'Toggle' });
	local TriggerBind=Options.TriggerEnabled_FeatureKeybind;
	Options.TriggerKeyMode:OnChanged(function(Mode) TriggerBind:SetValue({ TriggerBind.Value, Mode }) end);
	local MouseLabel=T:AddLabel('Mousebind');
	MouseLabel:AddKeyPicker('TriggerMouseBind', { Default='MB2', Mode='Toggle', Text='Triggerbot mouse',
		Modes={ 'Toggle' }, Callback=function(V) if Toggles.TriggerEnabled.Value then StandardChanged('TriggerMouseActive', V) end end });
	local MouseChoice=Drop(T, 'TriggerMouseButton', 'Mouse button', { 'MouseButtonX2', 'MouseButtonX1', 'Mouse2', 'Mouse1' }, false, 'Mouse2');
	local MouseNames={ Mouse1='MB1', Mouse2='MB2' };
	MouseChoice:OnChanged(function(V)
		Options.TriggerMouseBind:SetValue({ MouseNames[V] or V, 'Toggle' });
	end);
	Drop(T, 'TriggerHitscanType', 'Hitscan Type', { 'Closest Point', 'Closest Part', 'Default', 'Randomized' });
	Drop(T, 'TriggerRandomized', 'Randomized Hitscan', Parts, true);
	local Rage=Tab('Rage'); local RageBox=Rage:AddLeftGroupbox('Rage');
	RageBox:AddLabel('Rage settings');
	local RageOptions=Rage:AddRightGroupbox('Options'); RageOptions:AddLabel('Additional options');
	local Visual=Tab('Visuals'); local R=Visual:AddLeftGroupbox('Raid Awareness');
	Toggle(R, 'RaidEnabled', 'Enabled', false, 'J', true);
	for _, Item in ipairs({ { 'Box', 'Box' }, { 'Health', 'Health Bar' }, { 'Armor', 'Armor Bar' },
		{ 'Name', 'Name' }, { 'Skeleton', 'Skeleton' }, { 'Chams', 'Chams' }, { 'Tracer', 'Tracer' },
		{ 'Arrows', 'Arrows' }, { 'Points', 'Points' } }) do ColoredToggle(R, 'Raid' .. Item[1], Item[2]) end;
	local B=Visual:AddLeftGroupbox('Bullet Redirection');
	Toggle(B, 'VisualSilentFOV', 'FOV Circle'); Toggle(B, 'VisualSilentFilled', 'Filled');
	Slider(B, 'VisualSilentTransparency', 'Transparency', 0, 1, 0.5, 2);
	Slider(B, 'VisualSilentThickness', 'Thickness', 0, 1, 1, 2);
	Drop(B, 'VisualSilentType', 'FOV Type', { 'Circle', 'Square', 'Triangle', 'Box FOV' });
	Toggle(B, 'VisualSilentRGB', 'RGB');
	Color(B, 'VisualSilentNoTarget', 'Circle Color: No Target', Color3.fromRGB(246, 170, 214));
	Color(B, 'VisualSilentTarget', 'Circle Color: Has Target', Color3.fromRGB(255, 80, 100));
	Toggle(B, 'VisualSilentOutline', 'FOV Circle Outline');
	Drop(B, 'VisualSilentPosition', 'FOV Circle Position', { 'Mouse', 'Mobile' });
	ColoredToggle(B, 'VisualSnapline', 'Snapline'); Toggle(B, 'TargetGUIEnabled', 'Target GUI');
	Drop(B, 'TargetGUIPosition', 'Target GUI', { 'Middle', 'Bottom', 'Left Corner', 'Right Corner' });
	local function VisualFOV(Name, Prefix, HasColor, Outside)
		local Box=Visual:AddRightGroupbox(Name);
		if HasColor then ColoredToggle(Box, Prefix .. 'Circle', 'FOV Circle') else Toggle(Box, Prefix .. 'Circle', 'FOV Circle') end;
		Toggle(Box, Prefix .. 'Filled', 'Filled');
		Slider(Box, Prefix .. 'Transparency', 'Transparency', 0, 1, 0.5, 2);
		Slider(Box, Prefix .. 'Thickness', 'Thickness', 0, 1, 1, 2);
		Drop(Box, Prefix .. 'Type', 'FOV Type', { 'Circle', 'Square', 'Triangle' });
		Toggle(Box, Prefix .. 'RGB', 'RGB'); Toggle(Box, Prefix .. 'UseFOV', 'Use_Fov');
		if Outside then Toggle(Box, Prefix .. 'Outside', 'uisable_Outside_Fov') end;
	end;
	VisualFOV('Aim Assist', 'VisualAim', true, true); VisualFOV('Triggerbot', 'VisualTrigger', false, false);
	local Utility=Tab('Utility'); local Simple=Utility:AddLeftGroupbox('Simplicity');
	for _, Name in ipairs({ 'Rejoin', 'Join Another Server', 'Clear Dev Console' }) do
		Simple:AddButton(Name, function() StandardChanged('UtilityAction', Name) end);
	end;
	Toggle(Simple, 'DisableSit', 'Disable Sit');
	local Buy=Utility:AddLeftGroupbox('Autobuy'); Toggle(Buy, 'AutoBuy', 'Auto Buy');
	Drop(Buy, 'AutoBuyThings', 'Auto Buy Things', { 'Armor', 'Food', 'DB', 'Rev', 'Tac', 'Shotgun', 'Silencer',
		'Glock', 'Flintlock', 'Deagle', 'Rifle' }, true);
	local Inv=Utility:AddRightGroupbox('Inventory Organizer');
	local Sort=Drop(Inv, 'InventorySort', 'Sort', {}, true);
	local Inventory=Drop(Inv, 'InventoryTools', 'Inventory', {}, false, nil);
	local List={};
	local function UpdateSort() Sort:SetValues(List); Sort:SetValue({}); end;
	Inv:AddButton('Add to List', function()
		local V=Inventory.Value; if V and not table.find(List, V) then table.insert(List, V); UpdateSort() end;
	end);
	Inv:AddButton('Remove from List', function()
		local I=table.find(List, Inventory.Value); if I then table.remove(List, I); UpdateSort() end;
	end);
	Inv:AddButton('Refresh Dropdown', function() StandardChanged('RefreshInventory', true) end);
	Inv:AddButton('Clear List', function() table.clear(List); UpdateSort() end);
	Inv:AddButton('Remove Useless', function() StandardChanged('RemoveUseless', true) end);
	function Library:SetInventoryTools(Names)
		assert(type(Names) == 'table', 'Expected a list of tool names');
		Inventory:SetValues(Names); Inventory:SetValue(nil);
	end;
	if not Library.Configs.Profiles.Default then Library:CreateConfig('Default') end;
	local Selected=Library.ConfigControls.Selected;
	if Selected then Selected:SetValues(ProfileNames()); Selected:SetValue('Default') end;
end;

function Library:CreateWindow(...)
	local Arguments={ ... }
	local Config={ AnchorPoint=Vector2.zero }
	if type(...) == 'table' then
		Config=...;
	else
		Config.Title=Arguments[1]
		Config.AutoShow=Arguments[2] or false;
	end
	if type(Config.Title) ~= 'string' then Config.Title='No title' end
	if type(Config.TabPadding) ~= 'number' then Config.TabPadding=0 end
	if type(Config.MenuFadeTime) ~= 'number' then Config.MenuFadeTime=0.2 end
	if typeof(Config.Position) ~= 'UDim2' then Config.Position=UDim2.fromScale(0.5, 0.5); Config.AnchorPoint=Vector2.new(0.5, 0.5) end
	if typeof(Config.Size) ~= 'UDim2' then Config.Size=UDim2.fromOffset(500, 750) end;
	if Config.Center then
		Config.AnchorPoint=Vector2.new(0.5, 0.5)
		Config.Position=UDim2.fromScale(0.5, 0.5)
	end
	local Window={
		Tabs={};
	}; local Outer=Library:Create('Frame', {
		AnchorPoint=Config.AnchorPoint,
		BackgroundColor3=Color3.new(0, 0, 0); BorderSizePixel=0; Position=Config.Position,
		Size=Config.Size,
		Visible=false; ZIndex=1; Parent=ScreenGui;
	});
	Library.WindowHolder=Outer;
	Library.MenuSize=Vector2.new(Config.Size.X.Offset, Config.Size.Y.Offset);
	Library:MakeDraggable(Outer, 32); local Stroke=Instance.new('UIStroke'); Stroke.Name='NeonGlow';
	Stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border; Stroke.LineJoinMode=Enum.LineJoinMode.Round;
	Stroke.Parent=Outer; local Gradient=Instance.new('UIGradient'); Gradient.Parent=Stroke;
	local Effect={ Stroke=Stroke, Gradient=Gradient };
	Library.GlowEffects[Outer]=Effect;
	Outer:GetPropertyChangedSignal('Visible'):Connect(function() Library:RefreshGlow() end);
	Outer.Destroying:Connect(function()
		if Effect.Tween then Effect.Tween:Cancel() end;
		Library.GlowEffects[Outer]=nil;
	end);
	Library:RefreshGlow(); local Inner=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor; BorderColor3=Library.AccentColor; BorderSizePixel=0;
		Position=UDim2.new(0, 1, 0, 1); Size=UDim2.new(1, -2, 1, -2); ZIndex=1; Parent=Outer;
	});
	Library:AddToRegistry(Inner, {
		BackgroundColor3='MainColor'; BorderColor3='AccentColor';
	}); local WindowLabel=Library:CreateLabel({
		Position=UDim2.new(0, 12, 0, 0); Size=UDim2.new(0, 0, 0, 32); Text=Config.Title or ''; Font=Enum.Font.GothamBold;
		TextXAlignment=Enum.TextXAlignment.Left; ZIndex=1; Parent=Inner;
	}); local MainSectionOuter=Library:Create('Frame', {
		BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
		Position=UDim2.new(0, 6, 0, 32); Size=UDim2.new(1, -12, 1, -38); ZIndex=1; Parent=Inner;
	});
	Library:AddToRegistry(MainSectionOuter, {
		BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
	}); local MainSectionInner=Library:Create('Frame', {
		BackgroundColor3=Library.BackgroundColor; BorderColor3=Color3.new(0, 0, 0);
		BorderMode=Enum.BorderMode.Inset; Position=UDim2.new(0, 0, 0, 0); Size=UDim2.new(1, 0, 1, 0);
		ZIndex=1; Parent=MainSectionOuter;
	});
	Library:AddToRegistry(MainSectionInner, {
		BackgroundColor3='BackgroundColor';
	}); local TabArea=Library:Create('Frame', {
		BackgroundTransparency=1; Position=UDim2.new(0, 6, 0, 5); Size=UDim2.new(1, -12, 0, 29); ZIndex=1;
		Parent=MainSectionInner;
	}); local TabListLayout=Library:Create('UIListLayout', {
		Padding=UDim.new(0, Config.TabPadding > 0 and Config.TabPadding or 4); FillDirection=Enum.FillDirection.Horizontal;
		SortOrder=Enum.SortOrder.LayoutOrder; Parent=TabArea;
	}); local TabContainer=Library:Create('Frame', {
		BackgroundColor3=Library.MainColor; BorderColor3=Library.OutlineColor; Position=UDim2.new(0, 6, 0, 39);
		Size=UDim2.new(1, -12, 1, -45); ZIndex=2; Parent=MainSectionInner;
	});
	Library:AddToRegistry(TabContainer, {
		BackgroundColor3='MainColor'; BorderColor3='OutlineColor';
	});
	function Window:SetWindowTitle(Title)
		WindowLabel.Text=Title;
	end;
	function Window:AddTab(Name)
		if Window.Tabs[Name] then return Window.Tabs[Name] end; local Tab={
			Groupboxes={}; Tabboxes={};
		}; local TabButtonWidth=Library:GetTextBounds(Name, Library.Font, 14);
		local TabButton=Library:Create('Frame', {
			BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
			Size=UDim2.new(0, TabButtonWidth + 8 + 4, 1, 0); ZIndex=1; Parent=TabArea;
		});
		Library:AddToRegistry(TabButton, {
			BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
		}); local TabButtonLabel=Library:CreateLabel({
			Position=UDim2.new(0, 0, 0, 0); Size=UDim2.new(1, 0, 1, -1); Text=Name; TextSize=14; ZIndex=1; Parent=TabButton;
		}); local Blocker=Library:Create('Frame', {
			BackgroundColor3=Library.MainColor; BorderSizePixel=0; Position=UDim2.new(0, 0, 1, 0);
			Size=UDim2.new(1, 0, 0, 1); BackgroundTransparency=1; ZIndex=3; Parent=TabButton;
		});
		Library:AddToRegistry(Blocker, {
			BackgroundColor3='MainColor';
		}); local Indicator=Library:Create('Frame', {
			BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Visible=false;
			Position=UDim2.new(0, 5, 1, -3); Size=UDim2.new(1, -10, 0, 2); ZIndex=4; Parent=TabButton;
		}); Library:AddToRegistry(Indicator, { BackgroundColor3='AccentColor' }); local TabFrame=Library:Create('Frame', {
			Name='TabFrame',
			BackgroundTransparency=1; Position=UDim2.new(0, 0, 0, 0); Size=UDim2.new(1, 0, 1, 0); Visible=false;
			ZIndex=2; Parent=TabContainer;
		}); local LeftSide=Library:Create('ScrollingFrame', {
			BackgroundTransparency=1; BorderSizePixel=0; Position=UDim2.new(0, 8 - 1, 0, 8 - 1);
			Size=UDim2.new(0.5, -10, 1, -14); CanvasSize=UDim2.new(0, 0, 0, 0); BottomImage=''; TopImage='';
			ScrollBarThickness=0; ZIndex=2; Parent=TabFrame;
		}); local RightSide=Library:Create('ScrollingFrame', {
			BackgroundTransparency=1; BorderSizePixel=0; Position=UDim2.new(0.5, 4 + 1, 0, 8 - 1);
			Size=UDim2.new(0.5, -10, 1, -14); CanvasSize=UDim2.new(0, 0, 0, 0); BottomImage=''; TopImage='';
			ScrollBarThickness=0; ZIndex=2; Parent=TabFrame;
		});
		Library:Create('UIListLayout', {
			Padding=UDim.new(0, 6); FillDirection=Enum.FillDirection.Vertical;
			SortOrder=Enum.SortOrder.LayoutOrder; HorizontalAlignment=Enum.HorizontalAlignment.Center;
			Parent=LeftSide;
		});
		Library:Create('UIListLayout', {
			Padding=UDim.new(0, 8); FillDirection=Enum.FillDirection.Vertical;
			SortOrder=Enum.SortOrder.LayoutOrder; HorizontalAlignment=Enum.HorizontalAlignment.Center;
			Parent=RightSide;
		});
		for _, Side in next, { LeftSide, RightSide } do
			Side:WaitForChild('UIListLayout'):GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
				Side.CanvasSize=UDim2.fromOffset(0, Side.UIListLayout.AbsoluteContentSize.Y);
			end);
		end;
		local Selected=false; local TabTween; local HoverTween;
		local function Hover(Inside)
			if HoverTween then HoverTween:Cancel() end;
			local Base=Selected and Library.MainColor or Library.BackgroundColor;
			local Color=Inside and Base:Lerp(Library.AccentColor, 0.09) or Base;
			if not Library.AnimationsEnabled then TabButton.BackgroundColor3=Color; return end;
			HoverTween=TweenService:Create(TabButton, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3=Color }); HoverTween:Play();
		end;
		TabButton.MouseEnter:Connect(function() Hover(true) end);
		TabButton.MouseLeave:Connect(function() Hover(false) end);
		function Tab:ShowTab()
			for _, Tab in next, Window.Tabs do
				Tab:HideTab();
			end; Selected=true; Indicator.Visible=true; if HoverTween then HoverTween:Cancel() end; Blocker.BackgroundTransparency=0; TabButton.BackgroundColor3=Library.MainColor;
			Library.RegistryMap[TabButton].Properties.BackgroundColor3='MainColor'; TabFrame.Visible=true;
			if TabTween then TabTween:Cancel() end;
			if Library.AnimationsEnabled then
				TabFrame.Position=UDim2.fromOffset(0, 3);
				TabTween=TweenService:Create(TabFrame, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position=UDim2.fromOffset(0, 0) }); TabTween:Play();
			else TabFrame.Position=UDim2.fromOffset(0, 0) end;
		end;
		function Tab:HideTab()
			Selected=false; Indicator.Visible=false; if HoverTween then HoverTween:Cancel() end; if TabTween then TabTween:Cancel() end;
			Blocker.BackgroundTransparency=1; TabButton.BackgroundColor3=Library.BackgroundColor;
			Library.RegistryMap[TabButton].Properties.BackgroundColor3='BackgroundColor'; TabFrame.Visible=false;
		end;
		function Tab:SetLayoutOrder(Position)
			TabButton.LayoutOrder=Position;
			TabListLayout:ApplyLayout();
		end;
		function Tab:AddGroupbox(Info)
			local Groupbox={}; local BoxOuter=Library:Create('Frame', {
				BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
				BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 0, 24); ZIndex=2;
				Parent=Info.Side == 1 and LeftSide or RightSide;
			});
			Library:AddToRegistry(BoxOuter, {
				BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
			}); local BoxInner=Library:Create('Frame', {
				BackgroundColor3=Library.BackgroundColor; BorderColor3=Color3.new(0, 0, 0);
				Size=UDim2.new(1, -2, 1, -2); Position=UDim2.new(0, 1, 0, 1); ZIndex=4; Parent=BoxOuter;
			});
			Library:AddToRegistry(BoxInner, {
				BackgroundColor3='BackgroundColor';
			}); local Highlight=Library:Create('Frame', {
				BackgroundColor3=Library.AccentColor; BackgroundTransparency=0.55; BorderSizePixel=0; Position=UDim2.new(0, 6, 0, 9);
				Size=UDim2.new(1, -12, 0, 1); ZIndex=5; Parent=BoxInner;
			});
			Library:AddToRegistry(Highlight, { BackgroundColor3='AccentColor'; });
			local CaptionWidth=Library:GetTextBounds(Info.Name, Library.Font, 14);
			local GroupboxLabel=Library:CreateLabel({
				BackgroundTransparency=0; BackgroundColor3=Library.BackgroundColor;
				Size=UDim2.fromOffset(CaptionWidth + 6, 18); Position=UDim2.new(0, 10, 0, 1); TextSize=14;
				Text=Info.Name; TextXAlignment=Enum.TextXAlignment.Center; ZIndex=6; Parent=BoxInner;
			});
			Library:AddToRegistry(GroupboxLabel, { BackgroundColor3='BackgroundColor'; });
			local Container=Library:Create('Frame', {
				BackgroundTransparency=1; Position=UDim2.new(0, 4, 0, 20); Size=UDim2.new(1, -4, 1, -20); ZIndex=1;
				Parent=BoxInner;
			});
			Library:Create('UIListLayout', {
				FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder; Parent=Container;
			});
			function Groupbox:Resize()
				local Size=0;
				for _, Element in next, Groupbox.Container:GetChildren() do
					if (not Element:IsA('UIListLayout')) and Element.Visible then
						Size=Size + Element.Size.Y.Offset;
					end;
				end; BoxOuter.Size=UDim2.new(1, 0, 0, 20 + Size + 2 + 2);
			end; Groupbox.Container=Container;
			setmetatable(Groupbox, BaseGroupbox);
			Groupbox:AddBlank(3);
			Groupbox:Resize();
			Tab.Groupboxes[Info.Name]=Groupbox; return Groupbox;
		end;
		function Tab:AddLeftGroupbox(Name)
			return Tab:AddGroupbox({ Side=1; Name=Name; });
		end;
		function Tab:AddRightGroupbox(Name)
			return Tab:AddGroupbox({ Side=2; Name=Name; });
		end;
		function Tab:AddTabbox(Info)
			local Tabbox={
				Tabs={};
			}; local BoxOuter=Library:Create('Frame', {
				BackgroundColor3=Library.BackgroundColor; BorderColor3=Library.OutlineColor;
				BorderMode=Enum.BorderMode.Inset; Size=UDim2.new(1, 0, 0, 0); ZIndex=2;
				Parent=Info.Side == 1 and LeftSide or RightSide;
			});
			Library:AddToRegistry(BoxOuter, {
				BackgroundColor3='BackgroundColor'; BorderColor3='OutlineColor';
			}); local BoxInner=Library:Create('Frame', {
				BackgroundColor3=Library.BackgroundColor; BorderColor3=Color3.new(0, 0, 0);
				Size=UDim2.new(1, -2, 1, -2); Position=UDim2.new(0, 1, 0, 1); ZIndex=4; Parent=BoxOuter;
			});
			Library:AddToRegistry(BoxInner, {
				BackgroundColor3='BackgroundColor';
			}); local Highlight=Library:Create('Frame', {
				BackgroundColor3=Library.AccentColor; BorderSizePixel=0; Size=UDim2.new(1, 0, 0, 2); ZIndex=10;
				Parent=BoxInner;
			});
			Library:AddToRegistry(Highlight, {
				BackgroundColor3='AccentColor';
			}); local TabboxButtons=Library:Create('Frame', {
				BackgroundTransparency=1; Position=UDim2.new(0, 0, 0, 1); Size=UDim2.new(1, 0, 0, 18); ZIndex=5;
				Parent=BoxInner;
			});
			Library:Create('UIListLayout', {
				FillDirection=Enum.FillDirection.Horizontal; HorizontalAlignment=Enum.HorizontalAlignment.Left;
				SortOrder=Enum.SortOrder.LayoutOrder; Parent=TabboxButtons;
			});
			function Tabbox:AddTab(Name)
				local Tab={}; local Button=Library:Create('Frame', {
					BackgroundColor3=Library.MainColor; BorderColor3=Color3.new(0, 0, 0); Size=UDim2.new(0.5, 0, 1, 0);
					ZIndex=6; Parent=TabboxButtons;
				});
				Library:AddToRegistry(Button, {
					BackgroundColor3='MainColor';
				}); local ButtonLabel=Library:CreateLabel({
					Size=UDim2.new(1, 0, 1, 0); TextSize=14; Text=Name; TextXAlignment=Enum.TextXAlignment.Center;
					ZIndex=7; Parent=Button;
				}); local Block=Library:Create('Frame', {
					BackgroundColor3=Library.BackgroundColor; BorderSizePixel=0; Position=UDim2.new(0, 0, 1, 0);
					Size=UDim2.new(1, 0, 0, 1); Visible=false; ZIndex=9; Parent=Button;
				});
				Library:AddToRegistry(Block, {
					BackgroundColor3='BackgroundColor';
				}); local Container=Library:Create('Frame', {
					BackgroundTransparency=1; Position=UDim2.new(0, 4, 0, 20); Size=UDim2.new(1, -4, 1, -20); ZIndex=1;
					Visible=false; Parent=BoxInner;
				});
				Library:Create('UIListLayout', {
					FillDirection=Enum.FillDirection.Vertical; SortOrder=Enum.SortOrder.LayoutOrder; Parent=Container;
				});
				function Tab:Show()
					for _, Tab in next, Tabbox.Tabs do
						Tab:Hide();
					end; Container.Visible=true; Block.Visible=true; Button.BackgroundColor3=Library.BackgroundColor;
					Library.RegistryMap[Button].Properties.BackgroundColor3='BackgroundColor';
					Tab:Resize();
				end;
				function Tab:Hide()
					Container.Visible=false; Block.Visible=false; Button.BackgroundColor3=Library.MainColor;
					Library.RegistryMap[Button].Properties.BackgroundColor3='MainColor';
				end;
				function Tab:Resize()
					local TabCount=0;
					for _, Tab in next, Tabbox.Tabs do
						TabCount=TabCount + 1;
					end;
					for _, Button in next, TabboxButtons:GetChildren() do
						if not Button:IsA('UIListLayout') then
							Button.Size=UDim2.new(1 / TabCount, 0, 1, 0);
						end;
					end;
					if (not Container.Visible) then
						return;
					end; local Size=0;
					for _, Element in next, Tab.Container:GetChildren() do
						if (not Element:IsA('UIListLayout')) and Element.Visible then
							Size=Size + Element.Size.Y.Offset;
						end;
					end; BoxOuter.Size=UDim2.new(1, 0, 0, 20 + Size + 2 + 2);
				end;
				Button.InputBegan:Connect(function(Input)
					if Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
						Tab:Show();
						Tab:Resize();
					end;
				end); Tab.Container=Container;
				Tabbox.Tabs[Name]=Tab;
				setmetatable(Tab, BaseGroupbox);
				Tab:AddBlank(3);
				Tab:Resize();
				if #TabboxButtons:GetChildren() == 2 then
					Tab:Show();
				end; return Tab;
			end;
			Tab.Tabboxes[Info.Name or '']=Tabbox; return Tabbox;
		end;
		function Tab:AddLeftTabbox(Name)
			return Tab:AddTabbox({ Name=Name, Side=1; });
		end;
		function Tab:AddRightTabbox(Name)
			return Tab:AddTabbox({ Name=Name, Side=2; });
		end;
		TabButton.InputBegan:Connect(function(Input)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				Tab:ShowTab();
			end;
		end);
		if #TabContainer:GetChildren() == 1 or Window.ConfigOnly then
			Tab:ShowTab(); Window.ConfigOnly=false;
		end;
		Window.Tabs[Name]=Tab; return Tab;
	end; local ModalElement=Library:Create('TextButton', {
		BackgroundTransparency=1; Size=UDim2.new(0, 0, 0, 0); Visible=true; Text=''; Modal=false;
		Parent=ScreenGui;
	}); local TransparencyCache={}; local Toggled=false; local Fading=false;
	function Library:Toggle()
		if Fading then
			return;
		end; local FadeTime=Library.AnimationsEnabled and Config.MenuFadeTime or 0; Fading=true; Toggled=(not Toggled);
		ModalElement.Modal=Toggled;
		if Toggled then
			Outer.Visible=true;
		end;
		for _, Desc in next, Outer:GetDescendants() do
			local Properties={};
			if Desc:IsA('ImageLabel') then
				table.insert(Properties, 'ImageTransparency');
				table.insert(Properties, 'BackgroundTransparency');
			elseif Desc:IsA('TextLabel') or Desc:IsA('TextBox') then
				table.insert(Properties, 'TextTransparency');
			elseif Desc:IsA('Frame') or Desc:IsA('ScrollingFrame') then
				table.insert(Properties, 'BackgroundTransparency');
			elseif Desc:IsA('UIStroke') then
				table.insert(Properties, 'Transparency');
			end;
			if #Properties > 0 then
				local Cache=TransparencyCache[Desc];
				if not Cache then Cache={}; TransparencyCache[Desc]=Cache end; local Goals={};
				for _, Prop in ipairs(Properties) do
					if Cache[Prop] == nil then Cache[Prop]=Desc[Prop] end;
					if Cache[Prop] ~= 1 then Goals[Prop]=Toggled and Cache[Prop] or 1 end;
				end;
				if next(Goals) then
					TweenService:Create(Desc, TweenInfo.new(FadeTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), Goals):Play();
				end;
			end;
		end;
		task.wait(FadeTime); Outer.Visible=Toggled; Fading=false;
	end
	Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
		if Processed or Library.PickingKey or InputService:GetFocusedTextBox() then return end;
		if type(Library.ToggleKeybind) == 'table' and Library.ToggleKeybind.Type == 'KeyPicker' then
			if Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == Library.ToggleKeybind.Value then
				task.spawn(Library.Toggle)
			end
		elseif not Processed and (Input.KeyCode == Enum.KeyCode.Delete or Input.KeyCode == Enum.KeyCode.RightControl or Input.KeyCode == Enum.KeyCode.RightShift) then
			task.spawn(Library.Toggle)
		end
	end))
	if Config.StandardTabs ~= false then
		for _, Name in ipairs({ 'Aiming', 'Rage', 'Visuals', 'Utility' }) do Window:AddTab(Name) end;
	end;
	if Config.ShowConfigTab ~= false then
		BuildConfigTab(Window); Window.ConfigOnly=Config.StandardTabs == false;
		if Config.StandardTabs ~= false then Window.Tabs.Settings:ShowTab() end;
	end;
	if Config.StandardTabs ~= false and Config.StandardControls ~= false then Library:BuildStandardControls(Window) end;
	if not Library.AutoloadScheduled then
		Library.AutoloadScheduled=true;
		task.defer(function() Library:LoadAutoloadConfig() end);
	end; Window.Holder=Outer;
	if Config.AutoShow then task.spawn(Library.Toggle) end; return Window;
end;

local function OnPlayerChange()
	local PlayerList=GetPlayersString();
	for _, Value in next, Options do
		if Value.Type == 'Dropdown' and Value.SpecialType == 'Player' then
			Value:SetValues(PlayerList);
		end;
	end;
end;

Library:GiveSignal(Players.PlayerAdded:Connect(OnPlayerChange));
Library:GiveSignal(Players.PlayerRemoving:Connect(OnPlayerChange));

Library:StartStatusWatermark();
Environment.Library=Library
return Library
