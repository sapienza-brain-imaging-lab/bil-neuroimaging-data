classdef Or < ni.region.internal.LogicOp
	methods
		function this = Or (region)
			this = this@ni.region.internal.LogicOp("or", region);
		end
	end
	
	methods (Access = protected)
		function [weight, value] = applyOperator (~, weight, value)
			weight = max(weight, [], 1);
			value = max(value, [], 1);
		end
	end
end