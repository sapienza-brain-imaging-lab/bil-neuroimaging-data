classdef And < ni.region.internal.LogicOp
	methods
		function this = And (region)
			this = this@ni.region.internal.LogicOp("and", region);
		end
	end
	
	methods (Access = protected)
		function [weight, value] = applyOperator (~, weight, value)
			weight = min(weight, [], 1);
			value = max(value, [], 1);
		end
	end
end