--NOTE: "Up", "Down", "Left", "Right" are definitions of input group. Go to "ReplicatedStorage" -> "Modules" -> "Utilities" -> "KeybindGroup" to see how they look

local Abilities = {	
	{
		AbilityName = "Sword";
		AbilityKeybind = "E";
		AbilityControllerKeybind = "DPadUp";
		AbilityInputPattern = {
			{Keyboard = "Z", Controller = "ButtonB"},
			"Down",
			"Right",
			{Keyboard = "X", Controller = "ButtonA"},
		};
		AbilityCooldown = 5;
		
		AbilityCheck = function(Player, Tool, MouseHit)
			return true
		end;
		
		AbilityServerFunc = function(Player, Tool, MouseHit)
			--warn(MouseHit)
		end;
	};
};

return Abilities